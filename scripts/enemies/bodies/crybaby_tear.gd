extends MeshInstance3D
## The look of one black tear in the air (ShotDef.look): its head, pointed behind, with a white edge while you can send it back. The rope behind it is CrybabyTears'.

var _shot: Shot


func _ready() -> void:
	_shot = get_parent() as Shot
	if _shot == null:
		return
	set_instance_shader_parameter(&"way", _shot.velocity)
	if is_instance_valid(_shot.shooter):
		var ropes := _shot.shooter.find_child("Tears", true, false) as CrybabyTears
		if ropes != null:
			ropes.follow(_shot)


func _process(_delta: float) -> void:
	if _shot == null:
		return
	set_instance_shader_parameter(&"way", _shot.velocity)
	if _shot.is_parried:
		set_instance_shader_parameter(&"yours", 1.0)
