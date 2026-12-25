class_name BloodSplash
extends MeshInstance3D
## Blood that bursts out where you hit, drawn (ComicWounds): one flat picture turned to you, big in the very frame it lands, torn open and gone.
## Your fist: all round it (burst). Your sword: one long spray along the way the blade went (spray).

const ROUND := "res://assets/materials/comic/effects/splash.tres"
const LONG := "res://assets/materials/comic/effects/spray.tres"
const TIME := 0.34        ## seconds the round one lasts (of the game: while it stands still on your hit, so does this)
const LONG_TIME := 0.30   ## ... and the long one
const NEARER := 0.30      ## metres from the body towards you, so it isn't inside it
const HIGH := 0.62        ## how high the long one's picture is, for its length

static var _sheets := {}

var _age := 0.0
var _time := TIME


## Out round your fist at `at`, `across` metres wide. `color`: of whoever bleeds (WoundLook).
static func burst(at: Vector3, across: float, color: Color) -> BloodSplash:
	return _new(ROUND, TIME, Vector2.ONE, at, Basis.from_scale(Vector3.ONE * across), color)


## Along a cut that hit at `at`: the way the blade went (`along`), `far` metres long.
static func spray(at: Vector3, along: Vector3, far: float, color: Color) -> BloodSplash:
	var s := _new(LONG, LONG_TIME, Vector2(1.0, HIGH), at, Basis(Quaternion(Vector3.RIGHT, along.normalized())).scaled(Vector3.ONE * far), color)
	s.extra_cull_margin = far   # (its picture lies ahead of where it is)
	return s


static func _new(look: String, time: float, size: Vector2, at: Vector3, how: Basis, color: Color) -> BloodSplash:
	if not _sheets.has(look):
		_sheets[look] = QuadMesh.new()
		(_sheets[look] as QuadMesh).size = size
	var s := BloodSplash.new()
	s.name = "BloodSplash"
	s.mesh = _sheets[look]
	s._time = time
	s.material_override = BackgroundReader.here(look) as Material
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.process_mode = Node.PROCESS_MODE_PAUSABLE
	Fx.world().add_child(s)
	var eye := s.get_viewport().get_camera_3d().global_position
	s.global_transform = Transform3D(how, at.move_toward(eye, NEARER))
	s.set_instance_shader_parameter(&"which", randf())
	var is_ := color.srgb_to_linear()
	s.set_instance_shader_parameter(&"whose", Vector3(is_.r, is_.g, is_.b))
	return s


func _process(delta: float) -> void:
	_age += delta / _time
	set_instance_shader_parameter(&"age", _age)
	if _age >= 1.0:
		queue_free()
