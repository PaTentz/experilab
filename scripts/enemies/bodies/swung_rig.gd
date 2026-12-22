@tool
class_name SwungRig
extends FleshRig
## A body that goes after its weapon (the first boss: BladeRig; the two of THE VOW: VowRig). The animations of its moves turn the numbers
## under Pose; each move starts from the pose the last one ended in, and the body comes a moment later than the weapon and a little too far.
## A body of this kind extends it, names its numbers (_pose_keys) and works with them as they are now (_shown).

@export_group("Moving")
## Seconds it takes to get from the end of one move into the start of the next. More = softer, less clear.
@export_range(0.0, 0.5, 0.01) var settle := 0.12
## How much its body comes after its weapon, each part a moment later and a little too far. 0 = all of it turns at once (stiff).
@export_range(0.0, 2.0, 0.05) var dragged := 1.0
@export_group("")

var _shown := {}      # (the pose numbers as they are now, on their way from the last move into this one)
var _from := {}       # (...as the last move left them)
var _since := 10.0    # (seconds since this move began)
var _doing := &""     # (its animation; empty: no move)
var _trails := {}     # what -> Vector2(where it is, how fast it goes): what comes a moment later (_trail)
var _moves: AnimationPlayer

@onready var hips: Node3D = $Hips
@onready var belly: Node3D = $Hips/Belly
@onready var chest: Node3D = $Hips/Belly/Chest
@onready var head: Node3D = $Hips/Belly/Chest/Head


func _ready() -> void:
	super()
	_moves = owner.get_parent().get_node_or_null("Moves") as AnimationPlayer if owner != null and owner.get_parent() != null else null


func _hips() -> Node3D:
	return hips


## The numbers under Pose that its moves' animations turn.
func _pose_keys() -> Array[StringName]:
	return []


## Those of them that go round (degrees, where once round is where it was).
func _round_keys() -> Array[StringName]:
	return []


## The pose's numbers, carried over softly from whatever it was doing: a string goes on from where the last swing ended.
func _settle() -> void:
	var dt := get_physics_process_delta_time()
	var doing := StringName(_moves.current_animation) if _moves != null else &""
	var keys := _pose_keys()
	if _shown.is_empty():
		for k in keys:
			_shown[k] = float(get(k))
		_from = _shown.duplicate()
	if doing != _doing:
		_doing = doing
		_from = _shown.duplicate()
		for k in _round_keys():
			_from[k] = wrapf(float(_from[k]), -180.0, 180.0)
		_since = 0.0
	_since += dt
	var w := smoothstep(0.0, 1.0, clampf(_since / maxf(settle, 0.001), 0.0, 1.0))
	for k in keys:
		_shown[k] = lerpf(_from[k], float(get(k)), w)


## `want`, followed a moment later and a little too far: a weight on a spring (`quick` = how soon, `damp` = how little it overshoots).
func _trail(what: String, want: float, quick: float, damp: float, delta: float) -> float:
	var s: Vector2 = _trails.get(what, Vector2(want, 0.0))
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		s.y += ((want - s.x) * quick * quick - s.y * 2.0 * damp * quick) * dt
		s.x += s.y * dt
		left -= dt
	_trails[what] = s
	return lerpf(want, s.x, dragged)


## The way a weapon points, from its two numbers (degrees round it: 0 = straight ahead; degrees up).
static func way_of(yaw: float, pitch: float) -> Vector3:
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))
