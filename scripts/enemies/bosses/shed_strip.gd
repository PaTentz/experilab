class_name ShedStrip
extends MeshInstance3D
## A strip of a boss's hide (Shed): it falls off, lands no farther than `reach` from where it came off, lies there `stay` seconds and sinks
## into the floor.

const SHAPES := 4   ## that many different ones, from short to long

static var _shapes: Array[Mesh] = []

var reach := 2.5
var stay := 30.0
var look: Material
var floor_y := 0.0       ## how high the floor is it lands on
var _v := Vector3.ZERO
var _spin := Vector3.ZERO
var _from := Vector3.ZERO
var _lay := 0.0          # (seconds it has lain there; below 0: still falling)


func start(at: Vector3, v: Vector3) -> void:
	if _shapes.is_empty():
		for i in SHAPES:
			_shapes.append(_shape(0.35 + 0.18 * i, 0.07 + 0.025 * (i % 2), 0.6 + 0.5 * i))
	mesh = _shapes[randi() % _shapes.size()]
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), at)
	_from = at
	_v = v
	_spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_lay = -1.0
	add_to_group("shed_strips")


func _physics_process(delta: float) -> void:
	if _lay < 0.0:
		_v += Vector3.DOWN * 14.0 * delta
		_v *= exp(-1.2 * delta)   # (a strip of skin: the air holds it a little)
		var p := global_position + _v * delta
		var off := (p - _from) * Vector3(1, 0, 1)
		if off.length() > reach:
			p = Vector3(_from.x, p.y, _from.z) + off.limit_length(reach)
			_v.x = 0.0
			_v.z = 0.0
		var b := global_basis.rotated(_spin.normalized(), _spin.length() * delta) if _spin.length() > 0.01 else global_basis
		if p.y <= floor_y + 0.03:
			p.y = floor_y + 0.03
			_lay = 0.0
			b = Basis(Vector3.UP, randf() * TAU)   # (it lies flat)
		global_transform = Transform3D(b.orthonormalized(), p)
		return
	_lay += delta
	if _lay > stay:
		global_position.y -= delta * 0.15
		if _lay > stay + 1.0:
			queue_free()


# A thin strip, curled a little, `long` metres.
static func _shape(long: float, wide: float, curl: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	for i in n + 1:
		var u := float(i) / n
		var a := (u - 0.5) * curl
		var c := Vector3(0, sin(a), cos(a)) * long / maxf(curl, 0.01) - Vector3(0, 0, long / maxf(curl, 0.01))
		for s: float in [-1.0, 1.0]:
			st.set_normal(Vector3(0, cos(a), -sin(a)))
			st.set_uv(Vector2(s * 0.5 + 0.5, u))
			st.set_color(Color(0.0, 1.0, 0.1, 0.0))   # (flesh.gdshader: no bone, all of it seen, a little tendon, not torn)
			st.add_vertex(c + Vector3(s * wide * (1.0 - 0.6 * absf(u - 0.5)), 0, 0))
		if i > 0:
			var b := (i - 1) * 2
			for v: int in [b, b + 1, b + 2, b + 2, b + 1, b + 3]:   # (one side: its shader draws both)
				st.add_index(v)
	return st.commit()
