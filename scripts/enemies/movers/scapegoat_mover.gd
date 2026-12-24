class_name ScapegoatMover
extends WalkMover
## How a Scapegoat gets around: upright and slowly, always to where the others are between you and it. Come near and it drops on all fours and
## gallops off to where there's most room; then it stands up again and needs a moment before it can do that once more: there you have it.

@export_group("Behind the others")
## How far behind the others it stands, seen from you, metres. More = harder to get to.
@export_range(0.0, 40.0, 0.5) var stands_behind := 9.0
## It walks away from you as long as you're nearer than this, metres.
@export_range(0.0, 60.0, 0.5) var keeps_off := 18.0
## The others got further than this from it: it gallops after them, metres. (Too far off, it takes nothing for them any more: Reach.)
@export_range(5.0, 200.0, 1.0) var follows_from := 30.0
@export_group("When you come for it")
## You're this near, metres: it runs. More = sooner, 0 = it never runs.
@export_range(0.0, 60.0, 0.5) var bolts_at := 10.0
## How fast it gallops, metres per second. (You run 15.) More = only a dash or a gun gets it as it runs.
@export_range(1.0, 60.0, 0.5) var gallops := 14.0
## How soon it gallops that fast, metres per second every second. Less = you catch it as it sets off.
@export_range(1.0, 200.0, 1.0) var gallop_accel := 48.0
## How hard it brakes as it stands up, metres per second every second. Less = it skids on further.
@export_range(1.0, 200.0, 1.0) var brakes := 30.0
## For how long it gallops, seconds.
@export_range(0.1, 10.0, 0.1) var bolts_for := 1.8
## It stands again: for so many seconds it can't run. More = more time to kill it, 0 = it runs again at once.
@export_range(0.0, 20.0, 0.1) var breather := 2.6
## How long it takes to drop on all fours, seconds.
@export_range(0.05, 3.0, 0.05) var drops_in := 0.28
## How long it takes to stand up again, seconds.
@export_range(0.05, 5.0, 0.05) var gets_up_in := 0.9
## Knocked over, it slides on and slows by this much, metres per second every second. Less = further.
@export_range(1.0, 80.0, 0.5) var slides := 14.0

const WAYS := 16             # it looks this many ways round for the one to run
const STUCK_FOR := 0.35      # it runs and gets nowhere for this long: it stands up (seconds)
const LOOKS := 0.3           # where to stand is worked out this often (seconds)
const WORTH_IT := 4.0        # for less than this it doesn't gallop after the others (metres)
const DEEP := 40.0           # it looks this far down for the floor under the others (metres)
const STEP := 1.0            # it feels for the floor ahead of it this many metres at a time
const FROM_WALLS := 1.5      # it runs no nearer to a wall than this (metres)

var on_all_fours := false
var _f: Fighter
var _bears: ScapegoatBears
var _runs := 0.0             # seconds it still gallops
var _breath := 0.0           # seconds until it can run again
var _to := Vector3.ZERO      # where it runs to
var _stuck := 0.0
var _place := Vector3.INF    # where it wants to stand
var _far := 0.0              # how far the others are from it (the middle of them)
var _look_in := 0.0


func lab_needs() -> Dictionary:
	var out := {}
	for setting: String in ["bolts_for", "breather"]:
		out[setting] = {"bolts_at": [LabKnobs.SOME]}
	return out


## Settings of its own beside it (Fighter.lab_parts).
func lab_parts() -> Array:
	var b := get_node_or_null("../Bears")
	return [["takes for others", b]] if b != null else []


func _ready() -> void:
	_f = get_parent() as Fighter
	_bears = get_node_or_null("../Bears") as ScapegoatBears


## (Online, for the friends' games: FighterStrings) Whether it gallops.
func tells() -> Array:
	return [on_all_fours]


func shows(what: Array) -> void:
	if not NetLink.fits(what, [TYPE_BOOL]) or what[0] == on_all_fours:
		return
	on_all_fours = what[0]
	if on_all_fours:
		_rings()


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if f.situation == &"fight" and f.target != null and is_instance_valid(f.target):
		_about(f, delta)
	else:
		_stands_up()
		super(f, goal, speed, delta)


## (In a fight too: what its Fighter calls standing at its distance from you.)
func hold(f: Fighter, delta: float) -> void:
	if f.situation == &"fight" and f.target != null and is_instance_valid(f.target) and f.brain_on:
		_about(f, delta)
		return
	if f.is_down() or f.health.is_dead:
		_stands_up()
	_stop(f, slides if f.is_down() or f.health.is_dead else accel, delta)


func keep_going(_f_: Fighter, _delta: float) -> bool:
	return false


## Not up or down to your floor: it stays with the others, wherever its way leads.
func walks() -> bool:
	return false


func placed(_f_: Fighter) -> void:
	_runs = 0.0
	on_all_fours = false
	_place = Vector3.INF


func _stop(f: Fighter, how: float, delta: float) -> void:
	_want = Vector3.ZERO
	f.velocity.x = move_toward(f.velocity.x, 0.0, how * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, how * delta)
	fall(f, delta)


func _about(f: Fighter, delta: float) -> void:
	var you := f.target.global_position
	var d := distance(f, you)
	var flat := absf(you.y - f.global_position.y) < 6.0
	if _runs > 0.0:
		_gallop(f, delta)
		return
	if on_all_fours:   # (a friend's game ran it till now, and there it was galloping)
		_stands_up()
	_breath = maxf(_breath - delta, 0.0)
	if _speed(f) > maxf(f.def.walk_speed * f.pace(), 1.0) * 1.5:   # (from its gallop to a stop)
		_stop(f, brakes, delta)
		return
	if flat and d < bolts_at and _breath <= 0.0:
		_run_to(f, _way_out(f, you))
		return
	_look_in -= delta
	if _look_in <= 0.0 or _place == Vector3.INF:
		_look_in = LOOKS
		_far = 0.0
		_place = _behind_them(f, you)
		if _breath <= 0.0 and _far > follows_from and distance(f, _place) > WORTH_IT:   # (left behind: after them)
			_run_to(f, _place)
			return
	if distance(f, _place) < 0.8:
		_stop(f, accel, delta)
	else:
		super.drive(f, _place, f.def.walk_speed * f.pace(), delta)


func _run_to(f: Fighter, at: Vector3) -> void:
	_to = _where_it_can(f, at)
	_runs = minf(bolts_for, distance(f, _to) / maxf(gallops, 0.1) + 0.4)
	_stuck = 0.0
	on_all_fours = true
	_rings()


# The nearest to there that its way through the level leads to. (Right at an edge none does: it would stop short on the ramp up to it.)
static func _where_it_can(f: Fighter, at: Vector3) -> Vector3:
	var map := f.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return at
	var near := NavigationServer3D.map_get_closest_point(map, at)
	return near if near.distance_to(at) < 3.0 else at


# Its bell, as it sets off.
func _rings() -> void:
	var rig := _f.get_node_or_null("Body/Rig") as ScapegoatRig
	if rig != null:
		rig.ring(0.7)
	if _bears != null:
		Sfx.play_def(_bears.bell_sound, _f.global_position + Vector3.UP * 3.0)


func _gallop(f: Fighter, delta: float) -> void:
	_runs -= delta
	var slow := accel
	accel = gallop_accel
	super.drive(f, _to, gallops * f.pace(), delta)
	accel = slow
	_stuck = _stuck + delta if Vector2(f.get_real_velocity().x, f.get_real_velocity().z).length() < 2.0 else 0.0
	var skids := _speed(f) * _speed(f) / (2.0 * brakes) + 0.6   # (how far it still goes once it stops galloping)
	if _runs <= 0.0 or distance(f, _to) < skids or _stuck > STUCK_FOR or (f.is_on_floor() and not _floor_goes_on(f, Vector3(f.velocity.x, 0.0, f.velocity.z).normalized(), skids)):
		_stands_up()


static func _speed(f: Fighter) -> float:
	return Vector2(f.velocity.x, f.velocity.z).length()


func _stands_up() -> void:
	if on_all_fours:
		_breath = breather + gets_up_in
	_runs = 0.0
	on_all_fours = false
	_place = Vector3.INF


# The others, also those it can't take it for from here.
func _others() -> Array[Fighter]:
	return _bears.others(_bears.reach * 2.0) if _bears != null else [] as Array[Fighter]


# Where it has the others between you and itself, near enough to all of them.
func _behind_them(f: Fighter, you: Vector3) -> Vector3:
	var me := f.global_position
	var away := (me - you) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else f.global_basis.z
	var they := _others()
	if they.is_empty():
		return _free_to(f, me, away, keeps_off - distance(f, you)) if distance(f, you) < keeps_off else me
	var mid := Vector3.ZERO
	var low := INF
	for o in they:
		mid += o.global_position
		low = minf(low, o.global_position.y)
	mid /= they.size()
	mid.y = low
	_far = distance(f, mid)
	var past := (mid - you) * Vector3(1, 0, 1)
	if past.length() > 5.0:   # (else they're all over you: then only away from you)
		away = past.normalized()
	var under := LevelRay.hit(f, f.get_world_3d().direct_space_state, mid + Vector3.UP * 1.2, mid + Vector3.DOWN * DEEP)
	if under.is_empty():   # (they're over a hole: as near to them as its own floor goes)
		return _free_to(f, me, ((mid - me) * Vector3(1, 0, 1)).normalized(), _far)
	return _free_to(f, under["position"], away, maxf(stands_behind, keeps_off - past.dot(away)))


# As far that way from there as the place lets it: up to a wall, or where the floor ends. It feels its way along the floor, up and down its slopes.
func _free_to(f: Fighter, from: Vector3, way: Vector3, far: float) -> Vector3:
	if far <= 0.0:
		return f.global_position
	var space := f.get_world_3d().direct_space_state
	var up := Vector3.UP * 1.2
	var on := LevelRay.hit(f, space, from + up, from + Vector3.DOWN)
	var at := from
	var slope := INF   # (how much it goes up or down there, per metre; INF: it hasn't looked along it yet)
	var met := {}
	while far > 0.0:
		var normal: Vector3 = on["normal"] if not on.is_empty() else Vector3.UP
		var now := -way.dot(normal) / normal.y if normal.y > 0.5 else 0.0
		var goes := way + Vector3.UP * now
		if absf(now - slope) > 0.02:   # (from there on it's as steep as this: one look along all of it)
			slope = now
			met = LevelRay.hit(f, space, at + up, at + up + goes * (far + FROM_WALLS))
		var room := far + FROM_WALLS if met.is_empty() else (met["position"] as Vector3 - at).dot(way)
		var step := minf(far, 3.0)
		if not met.is_empty() and (met["normal"] as Vector3).y > 0.5:
			if room <= step:   # (another slope begins there)
				at = met["position"]
				on = met
				slope = INF
				far -= maxf(room, 0.5)
				continue
		elif not met.is_empty() and room - FROM_WALLS <= step:   # (a wall: that's as far as it goes)
			step = room - FROM_WALLS
			far = step
			if step <= 0.0:
				return at + goes * maxf(step, -minf(1.0, at.distance_to(from)))
		on = LevelRay.hit(f, space, at + goes * step + Vector3.UP * 1.8, at + goes * step + Vector3.DOWN * 3.0)
		if on.is_empty():
			return at - goes * minf(1.0, at.distance_to(from))
		at = on["position"]
		far -= step
	return at


# The way to run: far from you, with room, not past you, not away from the others.
func _way_out(f: Fighter, you: Vector3) -> Vector3:
	var me := f.global_position
	var away := (me - you) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else f.global_basis.z
	var far := gallops * bolts_for
	var they := _others()
	var best := me + away * 2.0
	var best_worth := -INF
	for i in WAYS:
		var way := away.rotated(Vector3.UP, TAU * i / WAYS)
		var at := _free_to(f, me, way, far)
		var room := distance(f, at)
		if room < 2.0:
			continue
		var worth := Vector2(at.x - you.x, at.z - you.z).length() + room * 0.4 + way.dot(away) * 7.0
		if way.dot(away) < -0.4:   # (past you)
			worth -= 14.0
		for o in they:
			worth -= maxf(o.global_position.distance_to(at) - _bears.reach * 0.8, 0.0) / they.size()
		if worth > best_worth:
			best_worth = worth
			best = at
	return best


# Does the floor under it go on that way, `far` metres, up and down its slopes too?
static func _floor_goes_on(f: Fighter, way: Vector3, far: float) -> bool:
	var space := f.get_world_3d().direct_space_state
	var at := f.global_position
	while far > 0.0:
		var next := at + way * minf(far, STEP)
		var under := LevelRay.hit(f, space, next + Vector3.UP * STEP * 1.5, next + Vector3.DOWN * 3.0)
		if under.is_empty():
			return false
		at = under["position"]
		far -= STEP
	return true
