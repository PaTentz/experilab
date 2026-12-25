class_name BigMouthMover
extends WalkMover
## How a Big Mouth gets around: it waddles until it's near enough to you and sees you, plants its feet and stays there, however near you come.
## Get too far away, or stay behind something, and it looks for another place.

@export_group("Its place")
## It stops this far from you at the nearest, metres. Each picks its own distance from here to Stands To, so a crowd stands in rows.
@export_range(1.0, 80.0, 0.5) var stands_from := 14.0
## It stops this far from you at the furthest, metres. More = they spit from further off.
@export_range(1.0, 80.0, 0.5) var stands_to := 24.0
## You're further from it than this, metres: it comes after you again (never nearer than where it stops). More = you can leave them behind.
@export_range(5.0, 200.0, 1.0) var comes_after := 34.0
## It hasn't seen you for this many seconds: it looks for another place. More = standing behind something helps you longer.
@export_range(0.0, 20.0, 0.1) var waits_for_you := 1.5

const LOOKS := 0.25          # it looks where you are this often (seconds)
const SHUFFLES := 1.0        # with others in its place it steps aside for so long at the most, then it stands there anyway (seconds)
const LIP := 0.5             # a step this high (metres) it hops up
const HOPS := 6.0            # ...with this much of a jump (metres per second)
const CROWDED := 0.6         # the others push it this little (metres): that's room enough

var planted := false         ## it stands in its place
var _mine := 0.0             # how far from you it stops
var _looked := 0             # when it last looked (physics ticks: in a crowd it isn't its turn every tick)
var _hidden := 0.0           # seconds since it saw you
var _near_for := 0.0         # seconds it has been near enough
var _at := Vector3.INF       # where it was when it last looked
var _halted := 0.0           # seconds it hasn't got on


func _ready() -> void:
	_mine = randf()
	_looked = randi() % 15


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if f.situation != &"fight" or f.target == null:
		planted = false
		super(f, goal, speed, delta)
		return
	_look(f)
	if planted:
		hold(f, delta)
	elif _near_for > 0.0:   # (near enough: only out of the way of the others)
		super(f, f.global_position + _aside(f) * 2.0, speed * 0.6, delta)
	else:
		super(f, goal, speed, delta)
	if not planted:
		_hop_up(f)


# A low step stops its little feet: up onto it.
func _hop_up(f: Fighter) -> void:
	if _want == Vector3.ZERO or not f.is_on_floor() or f.get_real_velocity().length() > 1.5:
		return
	var on := _want.normalized() * 0.4
	if f.test_move(f.global_transform, on) and not f.test_move(f.global_transform.translated(Vector3.UP * LIP), on):
		f.velocity.y = HOPS


func _look(f: Fighter) -> void:
	var now := Engine.get_physics_frames()
	var since := minf(float(now - _looked) / Engine.physics_ticks_per_second, 1.0)
	if since < LOOKS:
		return
	_looked = now
	var d := distance(f, f.target.global_position)
	_hidden = 0.0 if f.sees(f.target) else _hidden + since
	_halted = _halted + since if f.global_position.distance_to(_at) < since else 0.0
	_at = f.global_position
	if planted:
		planted = d < maxf(comes_after, stands_to + 2.0) and _hidden <= waits_for_you
		_near_for = 0.0
		return
	_near_for = _near_for + since if _hidden <= 0.0 and d <= lerpf(stands_from, maxf(stands_to, stands_from), _mine) else 0.0
	planted = _near_for > 0.0 and (_near_for > SHUFFLES or _aside(f).length() < CROWDED)
	if _hidden <= 0.0 and d < comes_after and _halted > SHUFFLES:   # (a gap between, or a fence: it gets no nearer. From here, then)
		planted = true


static func _aside(f: Fighter) -> Vector3:
	return Fighters.push_apart(f, f.def.spread) if f.def.spread > 0.0 else Vector3.ZERO


## It only spits from its place.
func settled(f: Fighter) -> bool:
	return planted and f.is_on_floor()


func placed(_f: Fighter) -> void:
	planted = false
	_near_for = 0.0
	_halted = 0.0
	_looked = 0
