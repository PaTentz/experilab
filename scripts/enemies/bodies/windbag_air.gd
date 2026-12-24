class_name WindbagAir
extends Node3D
## The air of a Windbag that you can see: dust that streams into his mouth as he breathes in (gusts), and puffs that stay behind in the room where air came out of
## him or where he slapped down (puffs). Drawn, only to look at.

const GUST := preload("res://assets/materials/comic/windbag_gust.tres")
const PUFF := preload("res://assets/materials/comic/windbag_puff.tres")
const GUSTS := 24
const PUFFS := 64
const NOWHERE := Transform3D(Basis(Vector3.RIGHT * 0.001, Vector3.UP * 0.001, Vector3.BACK * 0.001), Vector3.DOWN * 5000.0)

var alone := false     ## he's gone: with the last puff this goes too
var by: Node3D         ## whose air it is

var _gusts: MultiMeshInstance3D
var _puffs: MultiMesh
var _phase := 0.0
var _much := 0.0
var _at := PackedVector3Array()
var _go := PackedVector3Array()
var _size := PackedFloat32Array()
var _age := PackedFloat32Array()    # seconds; below 0: it isn't there
var _long := PackedFloat32Array()
var _next := 0
var _here := 0


## His, in the level he's in.
static func make(whose: Node3D) -> WindbagAir:
	var n := WindbagAir.new()
	n.name = "WindbagAir"
	n.by = whose
	n.set_meta(&"from", whose)   # (as his nails)
	n.add_to_group("projectiles_left")
	whose.get_parent().add_child(n)
	return n


func _init() -> void:
	top_level = true
	_gusts = _flock(_streak(), GUST, GUSTS, true)
	for i in GUSTS:
		_gusts.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_gusts.multimesh.set_instance_custom_data(i, Color(fmod(i * 0.618, 1.0), fmod(i * 0.381 + 0.1, 1.0), fmod(i * 0.755, 1.0), fmod(i * 0.569, 1.0)))
	_gusts.visible = false
	_puffs = _flock(_cloud(), PUFF, PUFFS, true).multimesh
	_at.resize(PUFFS)
	_go.resize(PUFFS)
	_size.resize(PUFFS)
	_age.resize(PUFFS)
	_long.resize(PUFFS)
	for i in PUFFS:
		_age[i] = -1.0
		_puffs.set_instance_transform(i, NOWHERE)


func _flock(mesh: Mesh, skin: Material, many: int, custom: bool) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = MultiMesh.new()
	m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	m.multimesh.use_custom_data = custom
	m.multimesh.mesh = mesh
	m.multimesh.instance_count = many
	m.material_override = skin
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(m)
	return m


## He breathes in this hard (0..1): it streams to there, from the side `out` points to.
func breathes(mouth: Vector3, out: Vector3, much: float, delta: float) -> void:
	_much = move_toward(_much, much, delta * 5.0)
	_gusts.visible = _much > 0.02
	if not _gusts.visible:
		return
	_phase += delta * (0.7 + 0.9 * _much)
	_gusts.set_instance_shader_parameter(&"phase", _phase)
	_gusts.set_instance_shader_parameter(&"much", _much)
	_gusts.set_instance_shader_parameter(&"mouth", mouth)
	_gusts.set_instance_shader_parameter(&"out_way", out)


## One puff: from there, that fast, this big (metres), for this long (seconds).
func puff(at: Vector3, speed: Vector3, size: float, time: float) -> void:
	var i := _next
	_next = (_next + 1) % PUFFS
	_here += int(_age[i] < 0.0)
	_at[i] = at
	_go[i] = speed
	_size[i] = size * randf_range(0.75, 1.25)
	_long[i] = time * randf_range(0.8, 1.2)
	_age[i] = 0.0
	_puffs.set_instance_transform(i, Transform3D(NOWHERE.basis, at))
	_puffs.reset_instance_physics_interpolation(i)


## A ring of them along the floor.
func ring(at: Vector3, many: int, fast: float, size: float, time: float) -> void:
	for i in many:
		var a := TAU * (i + randf() * 0.5) / many
		puff(at + Vector3(cos(a), 0.1, sin(a)) * 1.2, Vector3(cos(a) * fast, randf_range(0.3, 1.4), sin(a) * fast), size, time)


func _physics_process(delta: float) -> void:
	if alone:
		_gusts.visible = false
	if _here == 0:
		if alone:
			queue_free()
		return
	for i in PUFFS:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		var t := _age[i] / _long[i]
		if t >= 1.0:
			_age[i] = -1.0
			_here -= 1
			_puffs.set_instance_transform(i, NOWHERE)
			continue
		_puffs.set_instance_custom_data(i, Color(t, fmod(i * 0.618, 1.0), 0.0, 0.0))
		_go[i] *= exp(-3.2 * delta)
		_at[i] += (_go[i] + Vector3.UP * 0.5) * delta
		var big := _size[i] * (0.5 + 0.5 * (1.0 - pow(1.0 - minf(t * 2.6, 1.0), 2.0))) * (1.0 - 0.45 * pow(t, 3.0))
		_puffs.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * maxf(big, 0.001)), _at[i]))


# A streak of dust: a thin spindle along Z, 1 m long.
func _streak() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 7
	const ROUND := 5
	for i in LONG + 1:
		var z := float(i) / LONG
		for k in ROUND + 1:
			var a := TAU * k / ROUND
			t.set_normal(Vector3(cos(a), sin(a), 0.0))
			t.add_vertex(Vector3(cos(a), sin(a), 0.0) * pow(sin(PI * clampf(z, 0.01, 0.99)), 0.5) * (0.6 + 0.4 * z) + Vector3(0, 0, z - 0.5))
	_join(t, LONG, ROUND)
	return t.commit()


# A puff: a little cloud, 1 m across: balls stuck together.
func _cloud() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LONG := 12
	const ROUND := 18
	const OUT := 0.25      # how far out the balls are, and how big
	const BALL := 0.26
	var balls := PackedVector3Array()
	for i in 9:
		var y := 1.0 - 2.0 * (i + 0.5) / 9.0
		balls.append(Vector3(cos(i * 2.4) * sqrt(1.0 - y * y), y, sin(i * 2.4) * sqrt(1.0 - y * y)))
	for i in LONG + 1:
		var b := PI * i / LONG
		for k in ROUND + 1:
			var a := TAU * k / ROUND
			var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
			var far := 0.0
			var of := Vector3.ZERO
			for c in balls:
				var along := d.dot(c)
				var r := OUT * along + sqrt(maxf(BALL * BALL - OUT * OUT * (1.0 - along * along), 0.0))
				if r > far:
					far = r
					of = c * OUT
			t.set_normal((d * far - of).normalized())
			t.add_vertex(d * far)
	_join(t, LONG, ROUND)
	return t.commit()


func _join(t: SurfaceTool, long: int, round_: int) -> void:
	for i in long:
		for k in round_:
			var a := i * (round_ + 1) + k
			var b := a + round_ + 1
			for j: int in [a, a + 1, b, a + 1, b + 1, b]:
				t.add_index(j)
