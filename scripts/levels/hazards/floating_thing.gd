@tool
class_name FloatingThing
extends LevelMover
## Something big that hangs in the air and drifts (docs/hazards.md): slowly up and down, and round if you want.
## Put a Whole or pieces under it. You land on it, run along its sides and hook it, like anything else; it
## carries you. Lab > World > Floating things.

@export_group("Placed")
## How far it drifts up from where it stands, metres (and back down).
@export_range(0.0, 20.0, 0.1, "suffix:m") var drift := 1.5
## Seconds for one drift, up and down again.
@export_range(1.0, 120.0, 0.5, "suffix:s") var drift_time := 14.0
## Seconds for one turn round its middle. 0 = it doesn't turn, below 0 = the other way.
@export_range(-600.0, 600.0, 1.0, "suffix:s") var turn_time := 0.0
@export_group("")


func _init() -> void:
	lab_section = "Floating things"


func pose(at: float) -> Transform3D:
	var turned := Basis(Vector3.UP, TAU * at / turn_time) if absf(turn_time) > 0.01 else Basis()
	return Transform3D(turned, Vector3.UP * drift * (0.5 - 0.5 * cos(TAU * at / drift_time)))


func _validate_property(p: Dictionary) -> void:
	super(p)
	if p["name"] in ["kind", "offset", "points", "axis", "angle", "time", "pause", "smooth", "loop", "return_after"]:
		p["usage"] = PROPERTY_USAGE_NO_EDITOR


func _redraw() -> void:
	pass
