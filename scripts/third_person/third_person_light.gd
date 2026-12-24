class_name ThirdPersonLight
extends Node3D
## Two small lights that fall on him alone, in third person, so you can make out what he does in a dark place: a pale one from ahead and above him that
## draws his outline, and a weak one from over the camera's shoulder. The place itself stays as dark as it is. (The same way a boss gets his: BossLight.)

const ONLY_HIM := 1 << 18   ## the drawing layer (19, nothing else uses it) these lights see
const PALE := Color(0.72, 0.84, 1.0)

var _outline := OmniLight3D.new()
var _front := OmniLight3D.new()


func _init() -> void:
	top_level = true
	for l: OmniLight3D in [_outline, _front]:
		l.light_cull_mask = ONLY_HIM
		l.shadow_enabled = false
		l.light_color = PALE
		l.omni_range = 7.0
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l)
	_outline.light_specular = 0.8
	_front.light_specular = 0.25


## What it falls on. (Off the world's own layer: cracks and blood painted on the floor would be painted on him too.)
static func see(n: Node) -> void:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = (g as GeometryInstance3D).layers & ~Layers.WORLD | ONLY_HIM


func follow(him: Vector3, cam: Camera3D, how_bright: float) -> void:
	visible = how_bright > 0.0
	if not visible or cam == null:
		return
	var b := Basis(Vector3.UP, cam.global_rotation.y)
	_outline.global_position = him + b * Vector3(-1.5, 2.6, -2.1)
	_front.global_position = him + b * Vector3(1.6, 2.4, 3.0)
	_outline.light_energy = 3.8 * how_bright
	_front.light_energy = 1.1 * how_bright
