class_name BloodSplash
extends MeshInstance3D
## Blood that bursts out round your fist, drawn (ComicWounds): one flat picture turned to you, big in the very frame it lands, torn open from its middle and gone.

const LOOK := "res://assets/materials/comic/effects/splash.tres"
const TIME := 0.34      ## seconds (of the game: while it stands still on your punch, so does this)
const NEARER := 0.30    ## metres from the body towards you, so it isn't inside it

static var _sheet: QuadMesh

var _age := 0.0


## One at `at`, `across` metres wide.
static func burst(at: Vector3, across: float) -> BloodSplash:
	if _sheet == null:
		_sheet = QuadMesh.new()
	var s := BloodSplash.new()
	s.name = "BloodSplash"
	s.mesh = _sheet
	s.material_override = BackgroundReader.here(LOOK) as Material
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.process_mode = Node.PROCESS_MODE_PAUSABLE
	Fx.world().add_child(s)
	var eye := s.get_viewport().get_camera_3d().global_position
	s.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * across), at.move_toward(eye, NEARER))
	s.set_instance_shader_parameter(&"which", randf())
	return s


func _process(delta: float) -> void:
	_age += delta / TIME
	set_instance_shader_parameter(&"age", _age)
	if _age >= 1.0:
		queue_free()
