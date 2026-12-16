class_name ShotTrail
extends MeshInstance3D
## A ribbon behind something that flies (ShotDef.trail_time), along the way it really took, thinning
## out to nothing. It outlives what it follows until it's all faded.

var _who: Node3D
var _time := 0.3      ## seconds of way it covers
var _width := 0.2     ## metres at the front
var _color := Color.WHITE
var _points: Array[Vector3] = []
var _ages: Array[float] = []
static var _mat: StandardMaterial3D

const NEAR_EYES := 1.5   ## nearer to the camera than this (metres) it doesn't show; from five times that, fully


## A trail behind `who`, `time` seconds long, `width` metres wide.
static func behind(who: Node3D, time: float, width: float, color: Color) -> ShotTrail:
	var t := ShotTrail.new()
	t._who = who
	t._time = time
	t._width = width
	t._color = color
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
	t.mesh = ImmediateMesh.new()
	t.material_override = _mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.world().add_child(t)
	return t


## It flew from `a` and ended at `b`: the whole way shows, even when it took less than a frame.
func show_way(a: Vector3, b: Vector3) -> void:
	if _points.size() < 2:
		_points.assign([a])
		_ages.assign([0.0])
	_points.append(b)
	_ages.append(0.0)


func _process(delta: float) -> void:
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > _time:
		_ages.pop_front()
		_points.pop_front()
	if _who != null and is_instance_valid(_who) and not _who.is_queued_for_deletion():
		var at := _who.get_global_transform_interpolated().origin
		if _points.is_empty() or _points.back().distance_squared_to(at) > 0.0004:
			_points.append(at)
			_ages.append(0.0)
	elif _points.size() < 2:
		queue_free()
		return
	_draw_ribbon()


func _draw_ribbon() -> void:
	var m := mesh as ImmediateMesh
	m.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if _points.size() < 2 or cam == null:
		return
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _points.size():
		var along := _points[mini(i + 1, _points.size() - 1)] - _points[maxi(i - 1, 0)]
		var side := along.cross(cam.global_position - _points[i])
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
		var k := clampf(1.0 - _ages[i] / _time, 0.0, 1.0)   # (1 at the front, 0 where it ends)
		var seen := k * 0.8 * smoothstep(NEAR_EYES, NEAR_EYES * 5.0, cam.global_position.distance_to(_points[i]))   # (right past your head it would be a flat wall of colour)
		m.surface_set_color(Color(_color, _color.a * seen))
		m.surface_add_vertex(_points[i] + side * _width * 0.5 * k)
		m.surface_set_color(Color(_color, _color.a * seen))
		m.surface_add_vertex(_points[i] - side * _width * 0.5 * k)
	m.surface_end()
