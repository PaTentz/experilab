class_name BigMouthDrops
extends MultiMeshInstance3D
## The fat drops out of Big Mouths: slime off their lumps, and what's in them once they're dead. One for all of them; the graphics card flies them.

const LOOK := preload("res://assets/shaders/comic/big_mouth_drops.gdshader")
const MOST := 300            # drops in the air at once: one more takes the place of the oldest
const GRAVITY := 18.0
const FLIES := 1.6           # one that meets nothing is gone after this long (seconds)

static var _all: BigMouthDrops
var _now := 0.0
var _next := 0
var _until := 0.0            # the last of them is down by then


## `count` drops out of `from` along `way`, at up to `fast` m/s. `wide`: how far they stray (1 = every way). `big`: how thick, metres.
static func throw(from: Vector3, way: Vector3, count: int, fast: float, color: Color, wide: float, big: float) -> void:
	if count <= 0 or Fx.max_blood_drops <= 0 or Fx.effects_opacity <= 0.0:
		return
	if not is_instance_valid(_all):
		_all = BigMouthDrops.new()
		Fx.world().add_child(_all)
	_all._throw(from, way.normalized(), count, fast, color, wide, big)


func _init() -> void:
	name = "BigMouthDrops"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ball
	multimesh.instance_count = MOST
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))
	var m := ShaderMaterial.new()
	m.shader = LOOK
	m.set_shader_parameter(&"gravity", GRAVITY)
	material_override = m


func _process(delta: float) -> void:
	_now += delta
	visible = _now < _until
	(material_override as ShaderMaterial).set_shader_parameter(&"now", _now)


func _throw(from: Vector3, way: Vector3, count: int, fast: float, color: Color, wide: float, big: float) -> void:
	var under := Combat.level_hit(get_world_3d().direct_space_state, from, from + Vector3.DOWN * 12.0)
	var deep := from.y - (under["position"] as Vector3).y if not under.is_empty() else 12.0
	var c := color.srgb_to_linear()
	for i in count:
		var v := (way + Vector3(randfn(0.0, wide), randfn(0.0, wide), randfn(0.0, wide))).normalized() * fast * randf_range(0.3, 1.0)
		var life := minf((v.y + sqrt(v.y * v.y + 2.0 * GRAVITY * maxf(deep, 0.0))) / GRAVITY, FLIES)
		multimesh.set_instance_transform(_next, Transform3D(v, Vector3(_now + randf() * 0.03, life, big * randf_range(0.45, 1.2)), Vector3(c.r, c.g, c.b), from))
		_next = (_next + 1) % MOST
		_until = maxf(_until, _now + life + 0.05)
	visible = true
