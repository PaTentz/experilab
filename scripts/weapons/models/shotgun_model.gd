class_name ShotgunModel
extends WeaponModel
## The shotgun in your hands: the pump slides back after each shot and comes forward again.

var _pump := 0.0   ## 1 = fully back, right after a shot
@onready var _pump_node := get_node_or_null("Pump") as Node3D


func fired() -> void:
	_pump = 1.0


func show_state(delta: float, _charge: float, _busy: bool) -> void:
	_pump = maxf(_pump - delta / 0.45, 0.0)
	if _pump_node != null:
		_pump_node.position.z = -0.4 + sin(_pump * PI) * 0.1
