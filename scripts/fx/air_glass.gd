class_name AirGlass
extends MeshInstance3D
## The air cracking like glass (Fx.crack_air): cracks shoot out from one point on real time, so you see
## them in the middle of a freeze; the shards hang, then fall with the game. The graphics card moves
## them (air_glass.gdshader): one mesh, however many shards.

const SHADER := preload("res://assets/shaders/air_glass.gdshader")

var _look: AirGlassLook
var _mat: ShaderMaterial
var _was := 0.0      ## Fx.now() a frame ago
var _front := 0.0    ## seconds the cracks have been running (real)
var _t := 0.0        ## seconds of the game since
var shards := 0      ## how many there are


static func make(look: AirGlassLook, tone: Color, solid: float) -> AirGlass:
	var g := AirGlass.new()
	g._look = look
	g.mesh = g._pane(look.size, look.cracks, look.rings)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.extra_cull_margin = 8.0   # (its shards fall out of its box)
	g.process_mode = Node.PROCESS_MODE_PAUSABLE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = -1   # (under the parry's flash and sparks: it would draw over them)
	for k: String in ["glow", "bend", "tint", "push", "away", "spin"]:
		m.set_shader_parameter(k, look.get(k))
	m.set_shader_parameter("color", look.color if look.own_color else tone)
	m.set_shader_parameter("line", look.line * 0.005)
	m.set_shader_parameter("gravity", look.gravity * 9.8)
	m.set_shader_parameter("opacity", solid)
	m.set_shader_parameter("front", 0.0)
	g._mat = m
	g.material_override = m
	g._was = Fx.now()
	return g


## Puts it up in front of `cam`, toward `at`, under `parent`.
static func crack(parent: Node3D, cam: Camera3D, look: AirGlassLook, at: Vector3, tone: Color, solid: float) -> AirGlass:
	var eye := cam.global_position
	var way := (at - eye).normalized() if at.distance_to(eye) > 0.1 else -cam.global_basis.z
	var g := AirGlass.make(look, tone, solid)
	parent.add_child(g)
	# Something in the way (a wall, the body itself): closer and smaller by the same share, so it's never
	# inside it and looks just as big.
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * (look.distance + 0.1), Layers.SOLID)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	var share := 1.0 if hit.is_empty() else clampf((eye.distance_to(hit["position"]) - 0.1) / look.distance, 0.15, 1.0)
	var facing := Basis.looking_at(way, cam.global_basis.y if absf(way.dot(cam.global_basis.y)) < 0.98 else cam.global_basis.x)
	g.global_transform = Transform3D(facing.scaled(Vector3.ONE * share), eye + way * look.distance * share)
	return g


func _process(delta: float) -> void:
	var now := Fx.now()
	_front += minf(now - _was, 0.05)   # (real time; a pause doesn't run it on)
	_was = now
	_t += delta
	var fall := maxf(_t - _look.hang, 0.0) if _front >= _look.crack_time else 0.0
	_mat.set_shader_parameter("front", 1.3 * _front / _look.crack_time if _look.crack_time > 0.0 and _front < _look.crack_time else 2.0)
	_mat.set_shader_parameter("fall", fall)
	_mat.set_shader_parameter("fade", 1.0 - smoothstep(0.25, 1.0, fall / _look.fall_time))
	if fall >= _look.fall_time:
		queue_free()


## How long its shards have been falling (tests).
func falling() -> float:
	return maxf(_t - _look.hang, 0.0)


# The pane: cracks out from the middle, crossed by crooked rings, every shard with its own corners.
func _pane(size: float, spokes: int, rings: int) -> ArrayMesh:
	spokes = maxi(spokes, 3)
	rings = maxi(rings, 1)
	var at: Array[PackedVector2Array] = []   # (ring by ring, the corners round it)
	var bent := PackedFloat32Array()
	for s in spokes:
		bent.append((s + randf_range(-0.32, 0.32)) * TAU / spokes)
	for r in rings:
		var row := PackedVector2Array()
		var k := pow(float(r + 1) / rings, 1.35)   # (small shards in the middle, big ones outside)
		for s in spokes:
			var far := k * (randf_range(0.72, 1.12) if r == rings - 1 else randf_range(0.82, 1.18))
			row.append(Vector2.from_angle(bent[s] + randf_range(-0.07, 0.07)) * far * size)
		at.append(row)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var add := func(corners: PackedVector2Array) -> void:
		shards += 1
		var mid := Vector2.ZERO
		for c in corners:
			mid += c / corners.size()
		var own := Color(randf(), randf(), randf(), randf())
		for i in corners.size():
			var a := corners[i]
			var b := corners[(i + 1) % corners.size()]
			var deep := absf((b - a).normalized().cross(mid - a))   # (its middle's distance to this edge)
			for c: Array in [[mid, deep], [a, 0.0], [b, 0.0]]:
				var p: Vector2 = c[0]
				v.append(Vector3(p.x, p.y, 0.0))
				uv.append(Vector2(c[1], p.length() / size))
				uv2.append(mid)
				col.append(own)
	for s in spokes:
		var n := (s + 1) % spokes
		add.call(PackedVector2Array([Vector2.ZERO, at[0][s], at[0][n]]))
		for r in range(1, rings):
			var q := PackedVector2Array([at[r - 1][s], at[r][s], at[r][n], at[r - 1][n]])
			if randf() < 0.45:   # (some break once more, corner to corner)
				add.call(PackedVector2Array([q[0], q[1], q[2]]))
				add.call(PackedVector2Array([q[0], q[2], q[3]]))
			else:
				add.call(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
