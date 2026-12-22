class_name ThroughLight
extends MeshInstance3D
## Your parry goes through one of them into the other (Pair): a light that shoots out of the near one's back, through the far one and out
## behind it, in the colour of what's open (AttackColors), and a ring where it goes through each. Nothing of it is in front of the near one:
## that would be in your face.

const RUNS := 0.12   ## seconds it takes to get there

var points: Array[Vector3] = []   ## the near one, the far one, where it ends (world, chest high)
var time := 0.45                  ## how long it stays, seconds

static var _material: StandardMaterial3D

var _t := 0.0
var _im := ImmediateMesh.new()


static func show_it(on: Node, through: Array[Vector3], stays: float) -> ThroughLight:
	var l := ThroughLight.new()
	l.points = through
	l.time = maxf(stays, 0.05)
	on.add_child(l)
	return l


func _init() -> void:
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.vertex_color_use_as_albedo = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _material


func _ready() -> void:
	global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_t += delta
	_im.clear_surfaces()
	if _t >= time:
		queue_free()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or points.size() < 2:
		return
	var long := 0.0
	for i in points.size() - 1:
		long += points[i].distance_to(points[i + 1])
	var head := long * clampf(_t / RUNS, 0.0, 1.0)
	var gone := smoothstep(RUNS, time, _t)
	var c := AttackColors.LOOK.open
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var done := 0.0
	_ring(points[0], (points[1] - points[0]).normalized(), 0.55 + 1.7 * sqrt(_t), Color(c * 1.6, 0.6 * (1.0 - smoothstep(0.0, time * 0.7, _t))))
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var l := a.distance_to(b)
		if done < head and l > 0.01:
			var to := a.lerp(b, clampf((head - done) / l, 0.0, 1.0))
			_streak(cam, a, to, 0.16 * (1.0 - gone), Color(c * 2.2, 0.9 * (1.0 - gone)))
			_streak(cam, a, to, 0.55 * (1.0 - gone * 0.5), Color(c, 0.28 * (1.0 - gone)))
			if done + l <= head + 0.01 and i < points.size() - 2:
				var since := _t - RUNS * (done + l) / maxf(long, 0.01)
				_ring(b, (b - a) / l, 0.5 + 7.0 * sqrt(maxf(since, 0.0)) * 0.55, Color(c * 1.6, 0.8 * (1.0 - smoothstep(0.0, time * 0.8, since))))
		done += l
	_im.surface_end()


func _streak(cam: Camera3D, a: Vector3, b: Vector3, wide: float, c: Color) -> void:
	var side := (b - a).cross(cam.global_position - (a + b) * 0.5)
	if side.length() < 0.001 or wide <= 0.0:
		return
	side = side.normalized() * wide
	for edge: Vector3 in [side, -side]:   # (bright in its middle, gone at its edges)
		_tri(a, c, b, c, b + edge, Color(c, 0.0))
		_tri(a, c, b + edge, Color(c, 0.0), a + edge, Color(c, 0.0))


func _ring(at: Vector3, way: Vector3, r: float, c: Color) -> void:
	var x := way.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var y := x.cross(way)
	for i in 32:
		var a0 := TAU * i / 32.0
		var a1 := TAU * (i + 1) / 32.0
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		_tri(at + d0 * r, c, at + d1 * r, c, at + d1 * r * 0.72, Color(c, 0.0))
		_tri(at + d0 * r, c, at + d1 * r * 0.72, Color(c, 0.0), at + d0 * r * 0.72, Color(c, 0.0))


func _tri(a: Vector3, ca: Color, b: Vector3, cb: Color, d: Vector3, cd: Color) -> void:
	_im.surface_set_color(ca)
	_im.surface_add_vertex(a)
	_im.surface_set_color(cb)
	_im.surface_add_vertex(b)
	_im.surface_set_color(cd)
	_im.surface_add_vertex(d)
