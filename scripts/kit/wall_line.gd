class_name WallLine
extends Node3D
## The bright line a blade cuts in a round wall as it's dragged along it (WallMover). It goes up with the wall (RisingWall) and dies down behind
## the blade. Only a look: it never hurts.

const EACH := 0.55      ## metres between two places of it
const HALF := 0.9      ## metres to each side the light of it reaches
const MOST := 240

var wall: RisingWall
var lasts := 2.6
var bright := 2.2
var light := 4.0
var _at: Array = []         # (its places: [which way round, how high, how long it is up to there, how far the wall had gone then, its age, a new line starts here])
var _long := 0.0
var _gone := 0.0            # (how far the wall has gone, metres: by the same steps as the one who cuts it)
var _now := 0.0             # (the same, for this picture)
var _new := true
var _cutting := false
var _mesh := ImmediateMesh.new()
var _look := ShaderMaterial.new()
var _lamp := OmniLight3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	_look.shader = load("res://assets/shaders/wall_line.gdshader")
	m.material_override = _look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -120.0, Vector3.ONE * 240.0)
	add_child(m)
	_lamp.light_color = Color(0.74, 0.83, 1.0)
	_lamp.light_energy = 0.0
	_lamp.light_specular = 0.3
	_lamp.omni_range = 13.0
	add_child(_lamp)
	if wall != null:
		global_position = wall.global_position


## The blade is here now (world), cutting.
func cuts(at: Vector3) -> void:
	_cutting = true
	var off := at - global_position
	var a := atan2(off.x, off.z)
	_lamp.position = Vector3(sin(a), 0, cos(a)) * (wall.radius - 1.2) + Vector3.UP * off.y
	if not _new and not _at.is_empty():
		var last: Array = _at[-1]
		var far := Vector2(angle_difference(last[0], a) * wall.radius, off.y - float(last[1]) - _gone + float(last[3])).length()
		if far < EACH:
			return
		_long += far
	_at.append([a, off.y, _long, _gone, 0.0, _new])
	_new = false
	if _at.size() > MOST:
		_at.pop_front()


## Is the next place the first of a new line?
func fresh() -> bool:
	return _new


## The blade comes off the wall: the next cut is another line.
func lifts() -> void:
	_cutting = false
	_new = true


func _physics_process(delta: float) -> void:
	if wall == null or not is_instance_valid(wall):
		queue_free()
		return
	_lamp.light_energy = move_toward(_lamp.light_energy, light if _cutting else 0.0, maxf(light, 1.0) * 6.0 * delta)
	_lamp.visible = _lamp.light_energy > 0.01
	_gone += wall.speed * delta
	for p: Array in _at:
		p[4] = float(p[4]) + delta
	while not _at.is_empty() and float(_at[0][4]) > lasts:
		_at.pop_front()


func _process(_delta: float) -> void:
	if wall == null or not is_instance_valid(wall):
		return
	_now = _gone + wall.speed * (Engine.get_physics_interpolation_fraction() - 1.0) / Engine.physics_ticks_per_second
	_look.set_shader_parameter(&"bright", bright)
	_mesh.clear_surfaces()
	if _at.size() < 2:
		return
	var drew := false
	for i in range(1, _at.size()):
		if _at[i][5]:
			continue
		if not drew:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drew = true
		var first: bool = i == 1 or _at[i - 1][5]
		var last: bool = i == _at.size() - 1 or _at[i + 1][5]
		var a := _edge(i - 1, 0.0 if first else 1.0)
		var b := _edge(i, 0.0 if last and not (_cutting and i == _at.size() - 1) else 1.0)
		for v: Array in [a[0], a[1], b[0], b[0], a[1], b[1]]:
			_mesh.surface_set_normal(v[1])
			_mesh.surface_set_uv(v[2])
			_mesh.surface_set_uv2(v[3])
			_mesh.surface_add_vertex(v[0])
	if drew:
		_mesh.surface_end()


# How high it is by now.
func _high(p: Array) -> float:
	return float(p[1]) + _now - float(p[3])


func _edge(i: int, whole: float) -> Array:
	var p: Array = _at[i]
	var from: Array = _at[i - 1] if i > 0 and not p[5] else p
	var to: Array = _at[i + 1] if i + 1 < _at.size() and not _at[i + 1][5] else p
	var along := Vector2(angle_difference(from[0], to[0]) * wall.radius, _high(to) - _high(from))
	along = along.normalized() if along.length() > 0.001 else Vector2.RIGHT
	var out := Vector3(sin(p[0]), 0, cos(p[0]))
	var side := (Vector3(cos(p[0]), 0, -sin(p[0])) * -along.y + Vector3.UP * along.x) * HALF
	var at := out * (wall.radius - 0.08) + Vector3.UP * _high(p)
	var left := clampf(1.0 - float(p[4]) / lasts, 0.0, 1.0)
	return [[at - side, -out, Vector2(-HALF, p[2]), Vector2(left, whole)], [at + side, -out, Vector2(HALF, p[2]), Vector2(left, whole)]]
