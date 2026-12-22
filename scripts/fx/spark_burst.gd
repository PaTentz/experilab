class_name SparkBurst
extends RefCounted
## Throws every burst of sparks, chunks, splinters and stones (Fx.spray): the graphics card flies them (sparks.gdshader),
## so thousands cost next to nothing. How a burst looks and flies is its SparkLook file.

const SHADER := preload("res://assets/shaders/sparks.gdshader")
const MOST := 1000000       ## in one burst (what the graphics card's memory takes)
const MOST_COLORS := 8      ## (sparks.gdshader's list)
const THICK := 0.08         ## metres: a spark of size 1

var _stage: EffectStage
var _block := BoxMesh.new()
var _splinter: ArrayMesh
var _all_colors: Array = range(MOST_COLORS).map(func(i: int) -> Color: return Color.from_hsv(float(i) / MOST_COLORS, 0.7, 1.0))


func _init(stage: EffectStage) -> void:
	_stage = stage
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.render_priority = 3   # (over an explosion's fire)
	_block.material = skin
	_splinter = _make_splinter(skin)


## See Fx.spray.
func throw(look: SparkLook, at: Vector3, way: Vector3, colors: Array, opacity := 1.0, count := -1, faster := 1.0, reach := 1.0, farther := -1.0, mesh: Mesh = null) -> GPUParticles3D:
	var n := mini(look.count if count < 0 else count, MOST)
	if n <= 0 or look.opacity <= 0.0:
		return null
	var p := GPUParticles3D.new()
	p.amount = n
	p.process_material = _flight(look, way, colors, faster, reach, farther, mesh != null)
	p.draw_pass_1 = mesh if mesh != null else (_splinter as Mesh if look.splinters else _block as Mesh)
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = look.time + look.spray_time + 0.1
	p.fixed_fps = 0   # (every frame, as smooth as the game runs)
	p.interpolate = false
	var far := (look.speed * faster + absf(look.upward * faster)) * look.time + 0.5 * absf(look.gravity) * look.time * look.time + look.start_distance * reach + 2.0
	p.visibility_aabb = AABB(Vector3.ONE * -far, Vector3.ONE * far * 2.0)
	_stage.put_up(p, opacity * look.opacity)
	p.global_position = at
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(p.lifetime + 0.1)
	tw.tween_callback(p.queue_free)
	if look.bounce > 0.0:
		_put_ground_under(p, at, far)
	return p


## A burst in `colors` (none: all the colours there are).
func confetti(center: Vector3, look: SparkLook, colors: Array = []) -> void:
	throw(look, center, Vector3.UP, colors if not colors.is_empty() else _all_colors)


# How they fly, for sparks.gdshader.
func _flight(look: SparkLook, way: Vector3, colors: Array, faster: float, reach: float, farther: float, solid: bool) -> ShaderMaterial:
	var linear := PackedVector4Array()
	for c: Color in [look.color_1, look.color_2] if look.own_colors else colors.slice(0, MOST_COLORS):
		var l := c.srgb_to_linear()
		linear.append(Vector4(l.r, l.g, l.b, c.a))
	var values := {
		"pattern": look.pattern, "way": way.normalized() if way.length() > 0.001 else Vector3.UP, "spread": deg_to_rad(look.spread),
		"lift": look.upward * faster, "speed": look.speed * faster, "speed_vary": look.speed_variation, "drag": look.slow_down,
		"fall": look.gravity, "bounce": look.bounce, "life": look.time, "life_vary": look.time_variation, "spray_time": look.spray_time,
		"width": THICK * look.size, "width_vary": look.size_variation, "streak": look.streak, "shrink_from": look.shrink_from, "spin": look.spin,
		"start_radius": look.start_distance * reach, "farthest": look.max_distance * (faster if farther < 0.0 else farther),
		"bright": look.brightness, "cools": look.cools, "rests": solid, "colors": linear, "color_count": linear.size(),
	}
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


# The ground under a burst, for its sparks to bounce off: a slab where a ray down meets the level.
func _put_ground_under(p: GPUParticles3D, at: Vector3, far: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * minf(far, 60.0), Layers.SOLID)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit["normal"] as Vector3) == Vector3.ZERO:
		return
	var up: Vector3 = hit["normal"]
	var slab := GPUParticlesCollisionBox3D.new()
	slab.size = Vector3(far * 2.0, 4.0, far * 2.0)
	_stage.add_child(slab)
	slab.global_transform = Transform3D(EffectStage.lying_on(up), (hit["position"] as Vector3) - up * 2.0)
	p.tree_exited.connect(slab.queue_free)


# A thin splinter 1 m long, pointed at both ends, thickest a third of the way from its front (up its Y).
func _make_splinter(skin: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var round_it := [Vector3(0.20, 0.16, 0.0), Vector3(0.0, 0.16, 0.14), Vector3(-0.20, 0.16, 0.0), Vector3(0.0, 0.16, -0.14)]
	for i in 4:
		var a: Vector3 = round_it[i]
		var b: Vector3 = round_it[(i + 1) % 4]
		for v: Vector3 in [a, b, Vector3(0.0, 0.5, 0.0), b, a, Vector3(0.0, -0.5, 0.0)]:
			st.add_vertex(v)
	var m := st.commit()
	m.surface_set_material(0, skin)
	return m
