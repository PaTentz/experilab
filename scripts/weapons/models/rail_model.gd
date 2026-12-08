class_name RailModel
extends WeaponModel
## The rail's coils glow. In your hands they fill up as it charges and pulse when full; in a
## friend's hand they just burn brighter while they charge.

@export var friend := false   ## a friend's model (brighter while charging) rather than yours

var _coils: StandardMaterial3D


func _ready() -> void:
	var coil := get_node_or_null("Coil") as MeshInstance3D
	if coil != null:
		_coils = coil.material_override as StandardMaterial3D


func show_state(_delta: float, charge: float, busy: bool) -> void:
	if _coils == null:
		return
	if friend:
		_coils.emission_energy_multiplier = 4.0 if busy else 1.0
	else:
		var full_pulse := 1.0 + sin(Time.get_ticks_msec() * 0.03) * 0.5 if charge >= 1.0 else 1.0
		_coils.emission_energy_multiplier = charge * 3.0 * full_pulse
