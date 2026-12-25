class_name HeadlessChickenMover
extends WalkMover
## How the Headless Chicken gets around: he runs at you, flat out, and can't stop. He runs on past you, skids round and comes again. On some of these runs
## it's his turn and he swipes (FighterDef.take_turns, his move), on the others he only runs by. They go through each other but keep apart.
## On another floor, or behind a wall, he finds his way (WalkMover).

## How far he runs on past you before he turns round, metres (each time up to a third more or less). More = longer runs, and more time between them.
@export_range(1.0, 40.0, 0.5) var past_you := 11.0
## He comes by this far beside you at most when he isn't swiping, metres. More = the crowd round you is looser.
@export_range(0.0, 10.0, 0.1) var beside := 2.6
## They keep this far from each other, metres. More = a looser crowd, less = they run in a heap.
@export_range(0.0, 4.0, 0.05) var apart := 1.6
## You run: he goes for a place further along your way, up to this many seconds from now. More = there are more of them in front of you, 0 = they all run after you.
@export_range(0.0, 8.0, 0.1) var heads_off := 6.0

const NEAR := 2.5            # this near to where he comes by you he goes straight on (metres)
const OTHER_FLOOR := 1.5     # you stand this much higher or lower: another floor (metres)
const LOOKS := 0.15          # he looks for walls and holes in his way this often (seconds)

var _f: Fighter
var _lane := 0.0             # where he comes by you: -1 = as far left as he goes, 1 = as far right (never right through you)
var _late := 0.0             # how far along your way he means to meet you: 0 = as soon as he can, 1 = as late as Heads Off says
var _on := Vector3.ZERO      # past you: which way he runs on (zero: he's coming)
var _on_for := 0.0           # ...and how many metres still
var _look_in := 0.0
var _direct := true          # nothing in his way
var _soon := 0.0             # seconds until he meets you, as he thinks


func _ready() -> void:
	_f = get_parent() as Fighter
	_lane = _any_lane()
	_late = randf_range(0.2, 0.7)
	_look_in = randf() * LOOKS
	for o in Fighters.all():   # (they don't bump into each other while they live: a crowd of them would stand still)
		if o != _f and o.mover is HeadlessChickenMover:
			_f.add_collision_exception_with(o)
			o.add_collision_exception_with(_f)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	var you := f.target
	if you == null or f.situation == &"home" or (f.floors.at != Vector3.INF and absf(f.floors.at.y - f.global_position.y) > OTHER_FLOOR):
		_on = Vector3.ZERO
		_direct = false   # (by his path: he thinks again at its corners)
		super(f, goal, speed, delta)
		return
	if f.move != null and (f.stage != Fighter.Stage.RECOVER or f.legs.runs_on()):   # (his legs know where: FighterLegs. After it he runs on the same way)
		_on = f.legs.faces() - f.global_position
		_on = Vector3(_on.x, 0.0, _on.z).normalized() if _on.is_finite() else Vector3.ZERO
		_on_for = past_you * 0.3
		super(f, goal, speed, delta)
		return
	var at := _runs_to(f, you, speed)
	_look_in -= maxf(delta, Fighter.think_gap)
	if _look_in <= 0.0:
		_look_in = LOOKS
		if _on == Vector3.ZERO and not _floor_by(f, you, at):   # (you stand at an edge: by you on the other side, or right at you)
			_lane = -_lane
			at = _runs_to(f, you, speed)
			if _on == Vector3.ZERO and not _floor_by(f, you, at):
				_lane = 0.0
				at = _runs_to(f, you, speed)
		_direct = _way_free(f, at) and not nav.knows_better()
		if not _direct and _on != Vector3.ZERO:   # (a wall, or a hole: on another way, or he turns round here)
			_on = _another_way(f)
			at = _runs_to(f, you, speed)
			_direct = _way_free(f, at) and not nav.knows_better()
	if not _direct:
		super(f, at, speed, delta)
		_want += _from_others(f)
		return
	var way := at - f.global_position
	way.y = 0.0
	_want = way.normalized() * speed * Liquid.wade_mult(f.global_position, f) + _from_others(f)
	_left = INF
	_go(f, delta)
	fall(f, delta)


## He sets off to swipe only when it's his turn: the others count from the moment they set off until they've run past you, else he'd be told no right in front
## of you, and stop there. And only coming at you, not on his way past you.
func allows(f: Fighter, m: MoveDef) -> bool:
	if not super(f, m) or _on != Vector3.ZERO:
		return false
	if f.def.take_turns <= 0:
		return true
	var n := 0
	for o in Fighters.near(f.global_position, f.def.turns_within):
		if o != f and o.def == f.def and o.move != null:
			n += 1
	return n < f.def.take_turns


## On as he was going. (His path has a corner: he thinks again there, as every walker.)
func keep_going(f: Fighter, delta: float) -> bool:
	if not _direct:
		return super(f, delta)
	_go(f, delta)
	fall(f, delta)
	return true


# At you, a little beside you; then on past you.
func _runs_to(f: Fighter, you: Node3D, speed: float) -> Vector3:
	var here := f.global_position
	if _on != Vector3.ZERO:
		_on_for -= Vector2(f.velocity.x, f.velocity.z).length() * maxf(f.get_physics_process_delta_time(), Fighter.think_gap)
		if _on_for > 0.0:
			return here + _on * 4.0
		_on = Vector3.ZERO
		_lane = _any_lane()
		_late = randf_range(0.2, 0.7)
	var at := you.global_position
	if heads_off > 0.0 and Foresight.speed(you) > 3.0:
		var goes := Foresight.of(you).v
		var from := (here - at) * Vector3(1, 0, 1)
		var in_front := from.dot(goes) > 0.35 * from.length() * goes.length()
		var meets := Foresight.meet(f, you, speed, maxf(_soon - 0.5, 0.0 if in_front else _late * heads_off), heads_off)   # (beside you or behind you he goes for further along your way, each somewhere else: not all of them after you)
		_soon = 0.0 if meets == Vector3.INF else distance(f, meets) / speed
		at = meets if meets != Vector3.INF else Foresight.at(you, minf(heads_off, 0.8))
	var to := Vector3(at.x - here.x, 0.0, at.z - here.z)
	var side := to.normalized().cross(Vector3.UP) * _lane * beside
	at += side
	to += side
	if to.length() < NEAR:
		_on = to.normalized() if to.length() > 0.5 else -f.global_basis.z
		_on_for = past_you * randf_range(0.67, 1.33)
	return Vector3(at.x, here.y, at.z)


# Off a wall in his way, the nearest way to where he was going. None free: zero.
func _another_way(f: Fighter) -> Vector3:
	var s := signf(_lane)
	for turn: float in [0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		var way := _on.rotated(Vector3.UP, turn * s)
		if _way_free(f, f.global_position + way * 5.0):
			return way
	return Vector3.ZERO


func _any_lane() -> float:
	return randf_range(0.35, 1.0) * (1.0 if randf() < 0.5 else -1.0)


func _go(f: Fighter, delta: float) -> void:
	if _stuck_at(f, _want, _want.length(), delta) and _by_the_level(f, _want):   # (it sees over it, but can't step up onto it: by its path, and round that)
		nav.stuck(f, _want, true)
		_direct = false
	f.velocity.x = move_toward(f.velocity.x, _want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, _want.z, accel * delta)


func _from_others(f: Fighter) -> Vector3:
	return (Fighters.push_apart(f, apart) * 6.0).limit_length(5.0) if apart > 0.0 else Vector3.ZERO


# There's floor by you, where he means to come by. (You in the air: he needs none there.)
static func _floor_by(f: Fighter, you: Node3D, at: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	var from := Vector3(at.x, you.global_position.y + 0.6, at.z)
	return LevelRay.blocked(f, space, from, from + Vector3.DOWN * 3.2) or not LevelRay.blocked(f, space, you.global_position + Vector3.UP * 0.6, you.global_position + Vector3.DOWN * 2.6)


# Nothing of the level between him and there, and floor under it on the way.
func _way_free(f: Fighter, at: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	var from := f.global_position + Vector3.UP * 0.6
	var to := Vector3(at.x, from.y, at.z)
	if LevelRay.blocked(f, space, from, to):
		return false
	var soon := from + (to - from).limit_length(3.0)
	return LevelRay.blocked(f, space, soon, soon + Vector3.DOWN * 2.6)
