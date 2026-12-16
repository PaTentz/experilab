class_name KnockRig
extends Node3D
## Knock's body: the door on its hinge, the black sky behind it, and the arm that folds in there.

## How far its door is open, 0 = shut, 1 = as far as it goes.
@export_range(0.0, 1.0, 0.01) var open := 0.0
## How far it opens, degrees.
@export_range(10.0, 170.0, 1.0) var opens_to := 118.0
## How far its arm is out, 0 = all of it inside (not drawn), 1 = reaching right out.
@export_range(0.0, 1.0, 0.01) var reach := 0.0
## How much the arm moves about by itself.
@export_range(0.0, 1.0, 0.05) var restless := 0.35

const FOLDED := [Vector3(0.5, 1.2, 0), Vector3(-2.2, 0.6, 0), Vector3(2.3, -0.4, 0.3), Vector3(-2.3, 0.5, 0), Vector3(2.2, -0.3, 0), Vector3(-1.6, 0.2, 0)]
const OUT := [Vector3(0.10, 0.75, 0), Vector3(0.55, -0.85, 0.2), Vector3(-0.95, -0.75, 0), Vector3(0.80, 0.95, 0), Vector3(-0.95, 0.55, 0.3), Vector3(-0.35, -0.50, 0)]

var _joints: Array[Node3D] = []
var _hand: Node3D
var _leaf: Node3D
var _t := 0.0


func _ready() -> void:
	_leaf = get_node("Leaf")
	var n: Node3D = get_node("Arm1")
	for i in 6:
		_joints.append(n)
		n = n.get_node("Arm%d" % (i + 2)) if i < 5 else n.get_node("Hand")
	_hand = n
	_t = global_position.dot(Vector3(1.7, 0.3, 2.3))


func _process(delta: float) -> void:
	_t += delta
	_leaf.rotation.y = deg_to_rad(opens_to) * open + sin(_t * 0.7) * 0.015 * open
	_joints[0].visible = reach > 0.02
	for i in _joints.size():
		var r: Vector3 = (FOLDED[i] as Vector3).lerp(OUT[i], smoothstep(0.0, 1.0, reach))
		var by := restless * 0.16
		_joints[i].rotation = r + Vector3(sin(_t * 1.3 + i * 1.9), sin(_t * 0.9 + i * 2.7), 0.0) * by
	_hand.rotation = Vector3(-0.35 + sin(_t * 1.7) * 0.12 * restless, 0.1, sin(_t * 0.8) * 0.5 * restless)
