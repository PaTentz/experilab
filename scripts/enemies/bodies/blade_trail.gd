class_name BladeTrail
extends MeshInstance3D
## What an enemy's blade leaves in the air as it swings (your sword's: SlashTrail): a sheet between its two
## ends, along the way they really took, gone in a moment. Put it under the blade, with two markers for the ends.
## A fighter's shows from its swing's first moment to its last.

## Off = the swings leave nothing in the air.
@export var on := true
## Where the blade starts (the end by the hand).
@export var root_end: NodePath
## Its point.
@export var tip_end: NodePath
## Seconds it stays in the air. More = you see the whole swing drawn; less = only a flick.
@export_range(0.02, 1.0, 0.01) var time := 0.09
## Its colour in a swing you can parry. (One you can only dodge is always red: AttackColors.)
@export var color := Color(0.8, 0.82, 0.88, 0.5)

const STEPS := 4   ## drawn this fine between two frames (a fast swing turns a long way in one)

static var _mat: StandardMaterial3D

var _f: Fighter
var _a: Array[Vector3] = []
var _b: Array[Vector3] = []
var _ages: Array[float] = []
var _c := Color.WHITE
var _was: Transform3D


func _ready() -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
	top_level = true
	mesh = ImmediateMesh.new()
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D()
	_f = Fighter.over(self)


## (Every drawn frame, where the blade is drawn: on ticks it would come apart from a fast blade.)
func _process(delta: float) -> void:
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > time:
		_ages.pop_front()
		_a.pop_front()
		_b.pop_front()
	var from := get_node_or_null(root_end) as Node3D
	var to := get_node_or_null(tip_end) as Node3D
	var blade := get_parent() as Node3D
	if on and _f != null and _f.stage == Fighter.Stage.STRIKE and from != null and to != null:
		_c = Color(AttackColors.LOOK.only_dodge, color.a) if AttackColors.is_only_dodge(_f.move_flags()) else color
		var now := blade.get_global_transform_interpolated()
		var k0 := 1 if _ages.is_empty() else STEPS
		for i in range(k0 - 1, -1, -1):   # (in between two frames: round with the blade, not straight across)
			var t := now if i == 0 else _was.interpolate_with(now, 1.0 - i / float(STEPS))
			_a.append(t * (blade.global_transform.affine_inverse() * from.global_position))
			_b.append(t * (blade.global_transform.affine_inverse() * to.global_position))
			_ages.append(delta * i / STEPS)
	_was = blade.get_global_transform_interpolated() if blade != null else Transform3D()
	_draw_sheet()


func _draw_sheet() -> void:
	var m := mesh as ImmediateMesh
	m.clear_surfaces()
	if _a.size() < 2:
		return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _a.size():
		var k := clampf(1.0 - _ages[i] / time, 0.0, 1.0)
		m.surface_set_color(Color(_c, 0.0))
		m.surface_add_vertex(_a[i])
		m.surface_set_color(Color(_c, _c.a * k * k))
		m.surface_add_vertex(_b[i])
	m.surface_end()


## (The Lab) What does nothing with it switched off.
func lab_needs() -> Dictionary:
	return {"time": {"on": [true]}, "color": {"on": [true]}}
