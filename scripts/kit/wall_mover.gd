class_name WallMover
extends WalkMover
## A fighter that walks (WalkMover), and where its arena has a round wall that goes up (RisingWall with a radius; docs/boss_kit.md, 5q) lives on that: it runs round it, away from you when you
## get near, and does its moves from up there. Only its leaps take it off (to a PERCH: another place on the wall), and you: opened, or cut by
## your blade up there, it drops onto the nearest LAND spot. Off that wall it only stands and falls. It runs as high as you are (RisingWall.floor_y).

const FROM_WALL := 0.75     ## its middle is this far from the wall, metres
const HOLDS := 2.2          ## this near to its place at the wall it holds on
const CLIMBS := 90.0        ## how soon it's at full speed up or down the wall, metres a second each second
const FAR_OUT := 18.0       ## you're this far from the middle: you could be coming along the wall
const STARTS := 34.0        ## how soon it's at full speed, metres a second each second
const LEANS := 5.0          ## how fast it leans over, radians a second
const WAVE := 11.0     ## (up and down once every 2 pi times this, metres along the wall)
const UNDER := 4.0      ## (opened off the wall: ground this close under it, and it just lies down there)
const DROPS := 24.0         ## knocked off it comes down about this fast, metres a second
const DROPS_TO := 28.0      ## ...onto ground at most this far off, metres...
const LOOKS := 0.12         ## it looks for a free way to you this often, seconds
const SOON: Array[float] = [0.2, 0.6, 1.1]   ## ...from where it'll be this much later...
const HIGHER: Array[float] = [0.0, 7.0, -7.0, 14.0, -14.0]   ## ...at its usual height, or this much over or under it
const ROOM := 1.2           ## its cuts have this much room on both sides, metres
const AT_YOU := 1.2         ## what it looks at: this far over your feet, metres
const NOT_OVER := 2.0       ## ...and at most this much higher than it is

@export_group("On the wall")
## It runs round the wall as fast as it would on a floor (its stats: Walk Speed, Keep Up With You). While it winds up and cuts it goes on at
## this share of that speed: that's when you catch it. 0 = it stops to cut, 1 = it never slows down.
@export_range(0.0, 1.0, 0.05) var run_cutting := 0.75
## How high over you it runs, metres (it goes by where you stand or hang, not by your jumps, and never higher than this over the highest ground). With something between you and it there it runs higher or lower, wherever it has a free way to you.
@export_range(0.0, 40.0, 0.5) var height := 7.0
## You go up or down: it comes after you along the wall this fast at most, metres a second. Less = you can drop away from under it for a while.
@export_range(5.0, 80.0, 1.0) var follows := 40.0
## It goes up and down by this much as it runs, metres.
@export_range(0.0, 10.0, 0.1) var weaves := 1.5
## You're on the wall or near it, this close to it (metres along the wall): it runs away from you. 0 = it doesn't care where you are.
@export_range(0.0, 120.0, 1.0) var runs_from_you := 30.0
## It turns round and runs the other way about this often, seconds. 0 = never.
@export_range(0.0, 30.0, 0.5) var turns_back := 6.0
## How far it leans out from the wall as it runs, degrees: 90 = straight out of it. Only a look.
@export_range(0.0, 90.0, 1.0) var lean := 50.0
## ...and while it winds up and cuts. Less = you see its whole body from below.
@export_range(0.0, 90.0, 1.0) var lean_cutting := 22.0

@export_group("The line it cuts")
## Its blade drags through the wall as it runs and leaves a bright line, which goes up with the wall. It never hurts.
@export var line := true
## Seconds the line stays.
@export_range(0.1, 10.0, 0.1) var line_lasts := 2.6
## How bright it is.
@export_range(0.0, 10.0, 0.1) var line_bright := 2.2
## The light at its blade. 0 = none.
@export_range(0.0, 20.0, 0.1) var line_light := 4.0
## What its blade throws out of the wall.
@export var sparks: SparkLook

var on := false             ## it's on the wall now
var way := 1.0              ## which way round: 1 = to its left as you see it from the middle... -1 = the other way
var _fast := 0.0            # (metres a second along the wall, with its sign)
var _climbs := 0.0          # (metres a second up the wall)
var _went := 0.0
var _darts := 0.0            # (a step aside: at least this fast, at once)
var _turn_in := 3.0
var _lift := 0.0            # (this much over or under its usual height, for a free way to you)
var _look_in := 0.0
var _held_at := -10         # (the tick it last held on)
var _leaning := 0.0
var _rig: Node3D
var _shape: CollisionShape3D
var _shape_rest := Transform3D.IDENTITY
var _wall: RisingWall
var _wall_of := 0           # (which of its arena's places that one is in)
var _line: WallLine
var _spark := 0.0
var _ran := 0.0             # (seconds it has run since it last cut or turned: its blade is down at the wall again)
var _tip := Vector3.ZERO    # (where its blade cuts, evened out: from its middle)


## The round wall where it is now, or null: it walks.
func wall_of(f: Fighter) -> RisingWall:
	if f != null and f.arena != null and is_instance_valid(f.arena) and _wall_of != f.arena.place:
		_wall_of = f.arena.place
		_wall = RisingWall.round_in(f.arena)
	return _wall if is_instance_valid(_wall) else null


func _ring(w: RisingWall) -> float:
	return w.radius - FROM_WALL


func hold(f: CharacterBody3D, delta: float) -> void:
	var who := f as Fighter
	var w := wall_of(who) if who != null else null
	if w == null or who.is_down() or who.leaping() or not _at_it(who, w):
		on = false
		super.hold(f, delta)
		return
	if not on:
		on = true
		_fast = 0.0
		_climbs = 0.0
	_held_at = Engine.get_physics_frames()
	if delta <= 0.0:
		return
	var off := who.global_position - w.global_position
	var at := atan2(off.x, off.z)
	var cutting := _cutting(who)
	var free := not cutting and _choose_way(who, w, at, delta)   # (it may turn round as it likes)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOKS
		_find_you(who, w, at, free or cutting)
	var share := 0.0
	if who.brain_on and who.situation != &"idle":
		share = run_cutting if cutting else 1.0
	_fast = move_toward(_fast, way * who.top_speed(who.def.walk_speed) * share, STARTS * delta)
	if _darts > 0.0:
		_fast = way * maxf(_darts, absf(_fast))
	_went += absf(_fast) * delta
	at += _fast * delta / _ring(w)
	var to_go := w.floor_y - w.global_position.y + height + _lift + sin(_went / WAVE) * weaves - off.y
	_climbs = move_toward(_climbs, clampf(to_go * 5.0, -follows, follows), CLIMBS * delta)
	f.velocity = (Vector3(sin(at) * _ring(w), off.y + _climbs * delta, cos(at) * _ring(w)) - off) / delta


func _cutting(who: Fighter) -> bool:
	return who.situation == &"move" and who.stage != Fighter.Stage.RECOVER


func _at_it(who: Fighter, w: RisingWall) -> bool:
	var off := who.global_position - w.global_position
	return absf(Vector2(off.x, off.z).length() - _ring(w)) < HOLDS


# Away from you if you're near along the wall, else on as it goes, and back now and then.
# (Whether it's free to: not when it runs from you.)
func _choose_way(who: Fighter, w: RisingWall, at: float, delta: float) -> bool:
	if who.target != null and is_instance_valid(who.target):
		var you := who.target.global_position - w.global_position
		var off := angle_difference(atan2(you.x, you.z), at)
		if Vector2(you.x, you.z).length() > FAR_OUT and absf(off) * _ring(w) < runs_from_you:
			way = 1.0 if off >= 0.0 else -1.0
			return false
	_turn_in -= delta
	if _turn_in <= 0.0 and turns_back > 0.0:
		_turn_in = turns_back * who.rng.randf_range(0.5, 1.5)
		way = -way
	return true


# It runs where it has a free way to you: on as it goes if that's free, else the other way round, higher or lower; nothing free near: to the nearest
# place round the wall that is.
func _find_you(who: Fighter, w: RisingWall, at: float, may_turn: bool) -> void:
	if who.target == null or not is_instance_valid(who.target):
		return
	var aim := _aim(who)
	var low := w.floor_y + height + AT_YOU
	var fast := maxf(absf(_fast), who.top_speed(who.def.walk_speed) * run_cutting) / _ring(w)
	var best := -INF
	var to := Vector2(way, _lift)
	for side: float in ([way, -way] if may_turn else [way]):
		for up: float in HIGHER:
			var open := 0
			for t in SOON:
				open += int(_open(who, w, at + side * fast * t, low + up, aim))
			var good := open * 2.0 - float(side != way) * 1.5 - absf(up - _lift) * 0.06 - absf(up) * 0.06
			if open > 0 and good > best:
				best = good
				to = Vector2(side, up)
			if side == way and up == _lift and open == SOON.size() and up == 0.0:
				_lift = up
				return
	if best == -INF:
		for k in range(1, 13):
			for side: float in [way, -way]:
				for up: float in HIGHER:
					if best == -INF and _open(who, w, at + side * k * TAU / 24.0, low + up, aim):
						best = 0.0
						to = Vector2(side, up)
	if best > -INF:
		if may_turn:
			way = to.x
		_lift = to.y


# Where its cuts go: at you, or over you by what the one it's sending goes over you (a wheel).
func _aim(who: Fighter) -> Vector3:
	var up := AT_YOU
	if who.move != null and not who.move.volleys.is_empty() and who.move.volleys[0] != null:
		up = who.move.volleys[0].aim_up
	return Foresight.at(who.target, 0.5) + Vector3.UP * up


func _open(who: Fighter, w: RisingWall, at: float, y: float, aim: Vector3) -> bool:
	return _free_way(who, w.global_position * Vector3(1, 0, 1) + Vector3(sin(at) * (_ring(w) - 0.5), y, cos(at) * (_ring(w) - 0.5)), aim)


## In there its cuts only go where nothing is in the way: from `from` to where this one meets you (or to `there`), with a little room at its sides.
func clear_shot(f: CharacterBody3D, v: VolleyDef, from: Vector3, there := Vector3.INF) -> bool:
	var who := f as Fighter
	if who == null or wall_of(who) == null or who.target == null or not is_instance_valid(who.target):
		return true
	return _free_way(who, from, there if there != Vector3.INF else from + Volley.lead(v, from, who.target))


func _free_way(who: Fighter, from: Vector3, to: Vector3) -> bool:
	var space := who.get_world_3d().direct_space_state
	var way_to := to - from
	var side := way_to.cross(Vector3.UP).normalized() * ROOM
	var start := from + way_to.limit_length(1.0)
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		if _blocked(space, who, start + off, to + off):
			return false
	var you := who.target.global_position + Vector3.UP * AT_YOU   # (a wheel goes over you, its rim gets you)
	return to.y - you.y < 2.0 or not _blocked(space, who, to, you)


func _blocked(space: PhysicsDirectSpaceState3D, who: Fighter, a: Vector3, b: Vector3) -> bool:
	var skip: Array[RID] = [who.get_rid(), _wall.get_rid()]
	if who.target is CollisionObject3D:
		skip.append((who.target as CollisionObject3D).get_rid())
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, skip)).is_empty()


## A step aside is one along the wall; a step at you isn't one it takes from up there.
func steps(f: CharacterBody3D, step: Vector2, delta: float) -> bool:
	if not on:
		return false
	if step.y != 0.0:
		way = signf(step.y)
		_darts = absf(step.y)
	hold(f, delta)
	_darts = 0.0
	return true


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	if wall_of(f as Fighter) == null:
		super.drive(f, goal, speed, delta)
	else:
		hold(f, delta)


func walks() -> bool:
	return _wall == null


func keep_going(f: CharacterBody3D, delta: float) -> bool:
	return _wall == null and super.keep_going(f, delta)


func airborne(f: CharacterBody3D) -> bool:
	return not on and super.airborne(f)


func settled(f: CharacterBody3D) -> bool:
	return on or _wall == null or f.is_on_floor()


func distance(f: CharacterBody3D, to: Vector3) -> float:
	return f.global_position.distance_to(to) if on or wall_of(f as Fighter) != null else super.distance(f, to)   # (ground at every height in there: what's far under it is far)


## Running, it looks where it's going.
func faces(_f: CharacterBody3D) -> float:
	if not on or absf(_fast) < 1.0:
		return NAN
	var v := runs_at(_f)
	return atan2(-v.x, -v.z)


func runs_at(f: CharacterBody3D) -> Vector3:
	if not on or _wall == null:
		return Vector3.ZERO
	var off := f.global_position - _wall.global_position
	return Vector3(off.z, 0.0, -off.x).normalized() * _fast + Vector3.UP * _climbs


## Your blade or your fist got to it up there: that takes it off the wall.
func comes_off(_f: CharacterBody3D, hit: HitInfo) -> bool:
	return on and hit.has("melee")


## Down from the wall (or out of the air, nothing under it) onto the nearest piece of ground that isn't over it: seconds until it lies there. None
## near: it hangs in the air where it is (FallingFloor).
func knocked_off(f: CharacterBody3D) -> float:
	var who := f as Fighter
	if who.arena == null or wall_of(who) == null or not on and not FighterLeaps.level_hit(who, who.get_world_3d().direct_space_state, who.global_position + Vector3.UP, who.global_position + Vector3.DOWN * UNDER).is_empty():
		return 0.0
	on = false
	var to := who.arena.pick_spot(ArenaSpot.Kind.LAND, who.global_position, "nearest", who, null, func(s: ArenaSpot) -> bool:
		return s.global_position.y <= who.global_position.y + NOT_OVER and s.global_position.distance_to(who.global_position) <= DROPS_TO)
	if to == null:
		return 0.0
	var t := clampf(who.global_position.distance_to(to.global_position) / DROPS, 0.5, 1.4)
	who.drops_to(to, t, 1.5)
	return t


# ---------------------------------------------------------------- only what you see

func _physics_process(delta: float) -> void:
	var who := get_parent() as Fighter
	if who == null:
		return
	if on and Engine.get_physics_frames() - _held_at > 2:
		on = false
	if _rig == null:
		_rig = who.get_node_or_null("Body/Rig") as Node3D
		_shape = who.get_node_or_null("Shape") as CollisionShape3D
		if _shape != null:
			_shape_rest = _shape.transform
	var want := deg_to_rad(lean_cutting if _cutting(who) else lean) if on else 0.0
	if want == 0.0 and _leaning == 0.0:
		return
	_leaning = move_toward(_leaning, want, LEANS * delta)
	var axis := Vector3.RIGHT
	if _wall != null and is_instance_valid(_wall):
		var inward := (_wall.global_position - who.global_position) * Vector3(1, 0, 1)
		axis = (who.global_basis.orthonormalized().inverse() * Vector3.UP.cross(inward.normalized())).normalized()
	if axis.length() < 0.5:
		return
	var b := Basis(axis, _leaning)
	if _rig != null:
		_rig.basis = b
	if _shape != null:
		_shape.transform = Transform3D(b) * _shape_rest
	_scrape(who, delta)


func _scrape(who: Fighter, delta: float) -> void:
	_ran = _ran + delta if on and not _cutting(who) and absf(_fast) > 4.0 else 0.0
	var cuts := line and _ran > 0.35
	if _line == null:
		if not cuts:
			return
		_line = WallLine.new()
		_line.wall = _wall
		who.get_parent().add_child(_line)
	_line.lasts = line_lasts
	_line.bright = line_bright
	_line.light = line_light
	if not cuts:
		_line.lifts()
		return
	var tip := who.get_node_or_null("Body/Rig/Blade/Tip") as Node3D
	var off := tip.global_position - who.global_position if tip != null else Vector3.ZERO
	_tip = off if _line.fresh() else _tip.lerp(off, 1.0 - exp(-5.0 * delta))   # (its steps don't show in the line)
	var at := who.global_position + _tip
	_line.cuts(at)
	_spark -= delta
	if sparks != null and _spark <= 0.0:
		_spark = 0.05
		var out := (at - _wall.global_position) * Vector3(1, 0, 1)
		out = out.normalized()
		Fx.spray(sparks, _wall.global_position + out * (_wall.radius - 0.15) + Vector3.UP * (at.y - _wall.global_position.y), -out - runs_at(who).normalized() * 0.8 + Vector3.UP * 0.6, [Color.WHITE])


func _exit_tree() -> void:
	if _line != null and is_instance_valid(_line):
		_line.queue_free()
