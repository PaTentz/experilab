class_name CrybabyMover
extends Mover
## How a crybaby gets around: it sits. Its floor cried wet, it flaps off in a high arc to a dry place, far too heavy for its wings (as the wind-up of its move
## for that is over: Flies In), and comes down by itself. A blade, a fist or enough shots bring it down on the way: it drops like a stone, cracks the floor and lies there on its back.

enum Way { SITS, FLIES, DROPS }

@export_group("To a dry place")
## The move it flies off in: it takes off as that one's wind-up is over (its animation calls recover()). Nothing dry anywhere: it stays.
@export var flies_in := &"flutter"
## The nearest place it flies to, metres from where it sits.
@export_range(4.0, 80.0, 0.5) var from_far := 20.0
## The furthest. More = it's further away from you again after each flight. (You further off than that: it flies all the way to you, and that takes it longer.)
@export_range(4.0, 80.0, 0.5) var to_far := 30.0
## Nothing dry that far off (a small hall): it takes a place nearer by, but no nearer than this, metres.
@export_range(2.0, 40.0, 0.5) var at_least := 8.0
## It doesn't come down nearer to you than this, metres.
@export_range(0.0, 40.0, 0.5) var clear_of_you := 7.0
## It likes a place about this far from you, metres. Less = it lands closer.
@export_range(2.0, 60.0, 0.5) var likes := 15.0
## You get further off than this, metres: it stops crying and comes after you, without wiping its nose first. More = it cries on with you far away.
@export_range(10.0, 200.0, 1.0) var cries_until := 30.0

@export_group("Its flight")
## Seconds it's in the air. More = more time to bring it down. (Longer when it has to go further than To Far.)
@export_range(0.5, 8.0, 0.05) var time := 2.5
## How high its feet get, metres over the straight way there. More = harder to reach with the sword.
@export_range(1.0, 20.0, 0.1) var high := 5.6
## How far it sways from side to side on the way, metres.
@export_range(0.0, 5.0, 0.05) var sways := 0.8
## How much it sinks and heaves itself up again with its wings, metres.
@export_range(0.0, 2.0, 0.05) var heaves := 0.28
## The sound of its wings, over and over while it flies.
@export var flap_sound: SoundDef
## Seconds from one of those to the next.
@export_range(0.05, 2.0, 0.01) var flap_every := 0.23
## The sound of it sitting down hard at the end.
@export var thump_sound: SoundDef
## How much that shakes your view, right beside it (less further off, none from 25 m on). 0 = not at all.
@export_range(0.0, 1.0, 0.05) var thump_shake := 0.3

@export_group("Brought down")
## This much damage from your shots in one flight brings it down (10 = one pistol shot). A blade, a fist, an explosion and its own tear sent back always do.
@export_range(1.0, 200.0, 0.5) var shots_needed := 15.0
## How fast it drops, metres per second per second. More = like a heavier stone.
@export_range(10.0, 200.0, 1.0) var drops := 62.0
## How much of its speed over the floor it keeps as it drops: 0 = straight down, 1 = all of it.
@export_range(0.0, 1.0, 0.05) var goes_on := 0.35
## Seconds it lies there open, once it's on the floor. More = more time for you. (Thrown over where it sits by its own tear, sent back on time: Opens For.)
@export_range(0.5, 12.0, 0.1) var lies_for := 3.5
## The sound of it hitting the floor.
@export var crash_sound: SoundDef
## How much that shakes your view, right beside it (less further off, none from 25 m on). 0 = not at all.
@export_range(0.0, 1.0, 0.05) var crash_shake := 0.6
## The cracks it leaves in the floor. Only the look. Empty = none.
@export var crash_cracks: FloorBreakLook
## How they are drawn. Empty = as those of your slam.
@export var crash_ink: Material
## How far they go, metres.
@export_range(0.5, 12.0, 0.1) var crash_reach := 4.2
## The bits of floor and marble that jump up there. Empty = none.
@export var crash_bits: SparkLook

const TRIES := 26            ## places it looks at before it stays where it is
const TALL := 4.2            ## room it needs over a place, metres
const WIDE := 1.3            ## ...and round it
const PARTS := 6             ## ...and looks at its arc in this many straight bits
const SHAKES_TO := 25.0      ## its landing shakes your view from this near, metres
const OFF_ITS_WAY := 1.6     ## this far off its arc (metres)...
const HELD_FOR := 0.35       ## ...for this long (seconds), something is in its way: it comes down there
const FAR_DOWN := 40.0
const EASES := 0.55          ## how much its way over the floor starts and ends slowly: 0 = the same speed all along

var now := Way.SITS
var place := Vector3.ZERO    ## where it flies to
var brought_down := 0        ## how often you did (tests)
var _f: Fighter
var _from := Vector3.ZERO
var _t := 0.0                # seconds it has been flying
var _takes := 2.5            # ...and how many this flight takes
var _since := 0.0            # when it got to where it sits (Fighter.clock)
var _hurt := 0.0             # what your shots did to it on this flight
var _held := 0.0
var _flap_in := 0.0
var _side := 1.0
var _tried := false          # (in this move) it looked for a dry place
var _pose_due := false
var _theirs := false         # online: a friend's game runs it (or did until a tick ago)
var _comes_down := false     # ...and there it's on the floor already: here you see that in a moment


func _ready() -> void:
	_f = get_parent() as Fighter
	if _f != null:
		_f.move_started.connect(func(_id: StringName) -> void: _tried = false)
		_f.hit_taken.connect(_hit)


# Online, one a friend's game runs: it's where they say, and does what they say (shows). Its wings and how it comes down are worked out here.
func _physics_process(delta: float) -> void:
	if _f == null or _f.strings == null or _f.health.is_dead:
		return
	_theirs = true
	if now == Way.FLIES:
		_flaps(_f, delta)
	elif _comes_down and _f.velocity.y > -1.0:
		_comes_down = false
		_lands(_f)


## (Online, for the friends' games: FighterStrings) What it does, and its way through the air: from where, to where, for how long, swaying to which side first.
func tells() -> Array:
	return [now, Transform3D(Basis.IDENTITY, _from), Transform3D(Basis.IDENTITY, place), _takes, _side]


func shows(what: Array) -> void:
	if not NetLink.fits(what, [TYPE_INT, TYPE_TRANSFORM3D, TYPE_TRANSFORM3D, NetLink.NUMBER, NetLink.NUMBER]) or not (what[1] as Transform3D).is_finite() or not (what[2] as Transform3D).is_finite():
		return
	var was := now
	now = clampi(what[0], 0, Way.DROPS) as Way
	_from = (what[1] as Transform3D).origin
	place = (what[2] as Transform3D).origin
	_takes = maxf(float(what[3]), 0.1)
	_side = clampf(float(what[4]), -1.0, 1.0)
	if now != was:
		_since = _f.clock
		_comes_down = now == Way.SITS
		_theirs = true   # (it may be one you run: you started again, and it goes on from where it comes in)
		_pose_due = true


# ---------------------------------------------------------------- up

func _flies_off(f: Fighter) -> void:
	var to := _dry_place(f)
	if to == Vector3.INF:
		f.break_off()   # (its body is about to hang in the air already: it sits again)
		return
	place = to
	_from = f.global_position
	_takes = time * sqrt(maxf(Vector2(to.x - _from.x, to.z - _from.z).length() / maxf(to_far, 1.0), 1.0))
	_t = 0.0
	_hurt = 0.0
	_held = 0.0
	_flap_in = 0.0
	_side = 1.0 if f.rng.randf() < 0.5 else -1.0
	_becomes(f, Way.FLIES)
	f.took_off.emit()


# A dry floor with room for it, that it can fly to: of the first few it finds, the one it likes best (it sees you from there, about as far off as it likes). INF: none.
func _dry_place(f: Fighter) -> Vector3:
	var wet := f.get_tree().get_nodes_in_group(EnemyThing.GROUP).filter(func(n: Node) -> bool: return n is Spread)
	var here := f.global_position
	var you := f.target.global_position + _your_way(f) * time * 0.5 if is_instance_valid(f.target) else Vector3.INF
	var ranges := [[here, from_far, maxf(to_far, from_far)], [here, minf(at_least, from_far), from_far]]   # [round what, from how far, to how far]
	if you != Vector3.INF and Vector2(you.x - here.x, you.z - here.z).length() > to_far:
		ranges.push_front([Vector3(you.x, f.target.global_position.y, you.z), clear_of_you, likes * 1.5])
	for r: Array in ranges:
		var best := Vector3.INF
		var best_is := -INF
		var found := 0
		for i in TRIES:
			var way := Vector3.FORWARD.rotated(Vector3.UP, f.rng.randf() * TAU)
			var at := _floor_at(f, (r[0] as Vector3) + way * f.rng.randf_range(r[1], r[2]))
			if at == Vector3.INF or not _dry(wet, at):
				continue
			var good := f.rng.randf() * 0.6
			if you != Vector3.INF:
				var d := Vector2(at.x - you.x, at.z - you.z).length()
				if d < clear_of_you:
					continue
				good -= absf(d - likes) / 10.0
				if LevelRay.blocked(f, f.get_world_3d().direct_space_state, at + Vector3.UP * 2.6, you + Vector3.UP * 1.2):
					good -= 3.0
			if good <= best_is or not _free(f, at):
				continue
			found += 1
			best_is = good
			best = at
			if found >= 4:
				break
		if best != Vector3.INF:
			return best
	return Vector3.INF


# Which way you go over the floor and how fast: it comes down where you'll be, more or less, not where you were.
func _your_way(f: Fighter) -> Vector3:
	var v: Variant = f.target.get("velocity")
	return Vector3(v.x, 0.0, v.z).limit_length(20.0) if v is Vector3 else Vector3.ZERO


func _floor_at(f: Fighter, at: Vector3) -> Vector3:
	var hit := LevelRay.hit(f, f.get_world_3d().direct_space_state, at + Vector3.UP * 4.0, at + Vector3.DOWN * 8.0)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.9:
		return Vector3.INF
	var l := Liquid.under(hit["position"], 0.1)
	return Vector3.INF if l != null and Liquid.affects(f, l) and (l.keeps_walkers_out() or l.kind.hurts()) else hit["position"]


func _dry(wet: Array, at: Vector3) -> bool:
	for s: Spread in wet:
		if Vector2(at.x - s.global_position.x, at.z - s.global_position.z).length() < s.def.reach + WIDE + 0.5:
			return false
	return true


# Room there to sit, floor all round, and nothing in the way of the arc.
func _free(f: Fighter, at: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	if LevelRay.blocked(f, space, at + Vector3.UP * 0.4, at + Vector3.UP * TALL):
		return false
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		if LevelRay.blocked(f, space, at + Vector3.UP, at + Vector3.UP + way * WIDE) or LevelRay.hit(f, space, at + way * WIDE + Vector3.UP * 0.6, at + way * WIDE + Vector3.DOWN * 0.8).is_empty():
			return false
	var beside := (at - f.global_position).cross(Vector3.UP).normalized() * (sways + WIDE)
	for side: float in [0.0, 1.0, -1.0]:
		for up: float in [0.4, TALL]:
			var last := f.global_position + Vector3.UP * up
			for i in PARTS:
				var s := (i + 1.0) / PARTS
				var next := f.global_position.lerp(at, s) + Vector3.UP * (up + high * 4.0 * s * (1.0 - s)) + beside * side * sin(PI * s)
				if LevelRay.blocked(f, space, last, next):
					return false
				last = next
	return true


# ---------------------------------------------------------------- its ticks

func drive(f: Fighter, _goal: Vector3, _speed: float, delta: float) -> void:
	_go(f, delta)


func hold(f: Fighter, delta: float) -> void:
	_go(f, delta)


func fall(f: Fighter, delta: float) -> void:
	_go(f, delta)


func keep_going(f: Fighter, delta: float) -> bool:
	if now == Way.SITS:
		return false
	_go(f, delta)
	return true


func _go(f: Fighter, delta: float) -> void:
	if _theirs:   # (it's yours from now on, and goes on from where it is. Whether that's on the floor it only knows after this tick)
		_theirs = false
		_comes_down = false
		_t = _so_far(f.global_position) * _takes
		_hurt = 0.0
		_held = 0.0
		f.velocity = Vector3.ZERO
		return
	_shows(f)
	if f.is_down():
		_since = f.clock
	match now:
		Way.SITS:
			f.velocity.x = move_toward(f.velocity.x, 0.0, 40.0 * delta)
			f.velocity.z = move_toward(f.velocity.z, 0.0, 40.0 * delta)
			super.fall(f, delta)
			if f.move != null and not _tried:
				_moves_on(f)
		Way.FLIES:
			_fly(f, delta)
		Way.DROPS:
			f.velocity.y -= drops * delta
			if f.is_on_floor():
				_sits_down(f)


# In a move: is it time to leave?
func _moves_on(f: Fighter) -> void:
	var far := is_instance_valid(f.target) and f.target.global_position.distance_to(f.global_position) > cries_until
	if f.move.id != flies_in:
		if far:
			_tried = true
			f.break_off.call_deferred()
		return
	if not f.is_on_floor() or not (far or f.stage == Fighter.Stage.RECOVER):
		return
	_tried = true
	if far:
		f.break_off()
	_flies_off(f)


func _fly(f: Fighter, delta: float) -> void:
	if f.is_down():   # (its own tear sent back on time: FighterDef.opens_for)
		bring_down()
		return
	if f.situation == &"held" or f.situation == &"broken":   # (frozen, or pushed too far)
		_drop(f)
		return
	_t += delta
	_flaps(f, delta)
	var s := _t / maxf(_takes, 0.1)
	if (s > 0.55 and f.is_on_floor()) or s > 1.6:
		_sits_down(f)
		return
	var want := _on_its_way(s)
	var off := want - f.global_position
	_held = _held + delta if off.length() > OFF_ITS_WAY else 0.0
	if _held > HELD_FOR:
		_drop(f)
		return
	f.velocity = (off / maxf(delta, 0.001)).limit_length(45.0)


func _flaps(f: Fighter, delta: float) -> void:
	_flap_in -= delta
	if _flap_in <= 0.0:
		_flap_in += flap_every
		Sfx.play_def(flap_sound, f.global_position + Vector3.UP * 2.0, 1.0, f.rng.randf_range(0.92, 1.1))


# Where it is on its arc: s from 0 (it takes off) to 1 (it's there). Past that it goes on down, till it meets the floor.
func _on_its_way(s: float) -> Vector3:
	var at := _from.lerp(place, _along(s)) + Vector3.UP * high * 4.0 * s * (1.0 - s)
	var up_there := sin(PI * clampf(s, 0.0, 1.0))
	var side := (place - _from).cross(Vector3.UP).normalized()
	return at + (side * _side * sin(s * TAU * 1.5) * sways + Vector3.UP * sin(_t * 9.5) * heaves) * up_there


# The share of its way over the floor it has behind it then.
func _along(s: float) -> float:
	return lerpf(s, smoothstep(0.0, 1.0, s), EASES) if s < 1.0 else 1.0


# ...and the other way round: `s` when it's at `at`.
func _so_far(at: Vector3) -> float:
	var way := (place - _from) * Vector3(1, 0, 1)
	var gone := (at - _from).dot(way) / maxf(way.length_squared(), 0.01)
	var s := 0.0
	while s < 1.0 and _along(s) < gone:
		s += 0.002
	return s


# It's on the floor again: by itself, or brought down.
func _sits_down(f: Fighter) -> void:
	f.velocity = Vector3.ZERO
	_becomes(f, Way.SITS)
	_lands(f)


func _lands(f: Fighter) -> void:
	f.landed.emit()
	var hard := f.is_down()
	_heard(f, crash_sound if hard else thump_sound, crash_shake if hard else thump_shake)
	if hard and crash_cracks != null:
		var broke := Fx.break_floor(f.global_position + Vector3.UP * 0.2, crash_reach, Color.BLACK, 1.0, crash_cracks, crash_bits)
		if broke != null and crash_ink != null:
			_draws(broke)


# ---------------------------------------------------------------- brought down

func _hit(hit: HitInfo, _r: HitResult) -> void:
	if hit.soft or hit.kind == &"hazard" or hit.kind == &"condition" or _f.health.is_dead or _f.strings != null:   # (strings: the friend's game that runs it brings it down)
		return
	var own := hit.kind == &"parry" and not hit.has("melee")   # (its own tear, sent back)
	if now == Way.SITS and own and not _f.is_down():
		_f.flinch()
	if now != Way.FLIES or hit.has("sent well"):   # (sent back on time: it's down on its next tick by itself)
		return
	_hurt += hit.amount
	if own or hit.has("melee") or hit.has("slam") or hit.has("explosive") or _hurt >= shots_needed:
		bring_down()


## You got it in the air: down it goes, and lies there.
func bring_down() -> void:
	if now != Way.FLIES:
		return
	brought_down += 1
	_drop(_f)
	_f.knock_down(_falls_for(_f) + lies_for)


func _drop(f: Fighter) -> void:
	var over := Vector3(f.velocity.x, 0.0, f.velocity.z) * goes_on
	var falls := _falls_for(f)
	if LevelRay.hit(f, f.get_world_3d().direct_space_state, f.global_position + over * falls + Vector3.UP, f.global_position + over * falls + Vector3.DOWN * FAR_DOWN).is_empty():   # (over a hole: it still makes the edge)
		var edge := _from if f.global_position.distance_to(_from) < f.global_position.distance_to(place) else place
		over = (edge - f.global_position) / maxf(falls, 0.2)
	f.velocity = Vector3(over.x, minf(f.velocity.y, 0.0), over.z)
	_becomes(f, Way.DROPS)


# Seconds until it's on the floor, dropping from where it is.
func _falls_for(f: Fighter) -> float:
	var hit := LevelRay.hit(f, f.get_world_3d().direct_space_state, f.global_position + Vector3.UP * 0.5, f.global_position + Vector3.DOWN * FAR_DOWN)
	var h: float = f.global_position.y - ((hit["position"] as Vector3).y if not hit.is_empty() else minf(_from.y, place.y))
	var down := maxf(-f.velocity.y, 0.0)
	return (sqrt(down * down + 2.0 * drops * maxf(h, 0.0)) - down) / drops


# Those cracks in ink: they shoot out, stay, and close again from the ends in, with the game's own (whose time it has).
func _draws(broke: FloorBreak) -> void:
	broke.texture_albedo = null
	broke.texture_normal = null
	broke.texture_emission = null
	var box := BoxMesh.new()
	box.size = Vector3(broke.reach * 2.0, 0.14, broke.reach * 2.0)
	var ink := MeshInstance3D.new()
	ink.mesh = box
	ink.material_override = crash_ink
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	broke.add_child(ink)
	ink.set_instance_shader_parameter(&"wide", broke.reach * 2.0)
	var opens := func(much: float) -> void: ink.set_instance_shader_parameter(&"open", much)
	var tw := ink.create_tween()
	tw.tween_method(opens, 0.1, 1.0, maxf(crash_cracks.grow_time, 0.01))
	tw.tween_interval(crash_cracks.stay)
	tw.tween_method(opens, 1.0, 0.0, crash_cracks.fade_out)


func _heard(f: Fighter, sound: SoundDef, shake: float) -> void:
	Sfx.play_def(sound, f.global_position + Vector3.UP)
	var cam := f.get_viewport().get_camera_3d()
	if cam != null and shake > 0.0:
		Fx.shake(shake * clampf(1.0 - cam.global_position.distance_to(f.global_position) / SHAKES_TO, 0.0, 1.0))


func _becomes(f: Fighter, to: Way) -> void:
	now = to
	_tried = false
	_since = f.clock
	_pose_due = true
	_shows(f)


# In a move the move shows it, down its falling does; else its body sits, or flies, as it does now.
func _shows(f: Fighter) -> void:
	if _pose_due and f.move == null and not f.is_down() and f.situation in [&"idle", &"home", &"fight"]:
		_pose_due = false
		f.stand_pose()


# ---------------------------------------------------------------- what others ask

func flies_at() -> float:
	return high if now == Way.FLIES else 0.0


## In the air it does nothing else.
func settled(f: Fighter) -> bool:
	return now == Way.SITS and f.is_on_floor()


func allows(f: Fighter, _m: MoveDef) -> bool:
	return settled(f)


func airborne(f: Fighter) -> bool:
	return now == Way.DROPS or (now == Way.SITS and super.airborne(f))


func can_rest(f: Fighter) -> bool:
	return now == Way.SITS and super.can_rest(f)


func pose() -> StringName:
	return &"fly" if now == Way.FLIES else &"RESET"


## How long it has been sitting there.
func been(f: Fighter) -> float:
	return f.clock - _since


func placed(f: Fighter) -> void:
	_becomes(f, Way.SITS)
