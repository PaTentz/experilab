@icon("res://assets/editor_icons/mover.svg")
class_name Drifter
extends Node3D
## Something that floats outside the city: goes round a circle (its origin: the middle), nose first, and bobs.
## Everything under it moves with it. Only a look.

@export_range(0.0, 400.0, 1.0, "suffix:m") var radius := 0.0   ## the circle it goes round (0 = it stays there)
@export_range(1.0, 600.0, 1.0, "suffix:s") var lap := 60.0   ## one time round
@export_range(0.0, 1.0, 0.001) var start := 0.0   ## where on the circle it starts (0.5 = the far side)
@export_range(0.0, 10.0, 0.1, "suffix:m") var bob := 0.0   ## how far it goes up and down
@export_range(1.0, 60.0, 0.5, "suffix:s") var bob_time := 12.0   ## once up and down
@export_range(-30.0, 30.0, 0.5, "suffix:°/s") var turn := 0.0   ## how fast it turns in place (only with radius 0)

var _mid := Transform3D()
var _t := 0.0


func _ready() -> void:
	_mid = transform
	_place()


func _process(delta: float) -> void:
	_t += delta
	_place()


func _place() -> void:
	var up := Vector3.UP * sin(TAU * (_t / bob_time + start)) * bob
	if radius <= 0.0:
		transform = Transform3D(_mid.basis * Basis(Vector3.UP, deg_to_rad(turn) * _t), _mid.origin + up)
		return
	var a := TAU * (_t / lap + start)
	transform = _mid * Transform3D(Basis(Vector3.UP, -a + PI), Vector3(cos(a), 0, sin(a)) * radius + up)
