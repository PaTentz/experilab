class_name SwordModel
extends WeaponModel
## A friend's sword: the edge flares while they swing.

var _edge: StandardMaterial3D


func _ready() -> void:
	var e := get_node_or_null("Edge") as MeshInstance3D
	if e != null:
		_edge = e.material_override as StandardMaterial3D


func show_state(_delta: float, _charge: float, busy: bool) -> void:
	if _edge != null:
		_edge.emission_energy_multiplier = 3.0 if busy else 1.6
