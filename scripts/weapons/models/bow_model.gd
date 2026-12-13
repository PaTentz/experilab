class_name BowModel
extends WeaponModel
## The fire bow: its string and arrow pull back as you draw (your charge). In a friend's hand
## they pull back all the way while the friend draws. Everything else is the scene's
## (scenes/weapons/models/fire_bow_hands.tscn): move the blocks in the editor; `draw_back` is how
## far a full draw pulls the string.

@export var friend := false   ## a friend's model (full draw while they draw) rather than yours
@export var draw_back := 0.16   ## metres a full draw pulls the string and arrow back

var _string: Node3D
var _arrow: Node3D
var _string_rest := Vector3.ZERO
var _arrow_rest := Vector3.ZERO


func _ready() -> void:
	_string = get_node_or_null("String") as Node3D
	_arrow = get_node_or_null("Arrow") as Node3D
	if _string != null:
		_string_rest = _string.position
	if _arrow != null:
		_arrow_rest = _arrow.position


func show_state(delta: float, charge: float, busy: bool) -> void:
	var k := (1.0 if busy else 0.0) if friend else clampf(charge, 0.0, 1.0)
	var back := Vector3(0.0, 0.0, draw_back * k)
	if _string != null:
		_string.position = _string_rest + back
	if _arrow != null:
		_arrow.position = _arrow_rest + back
	animate(delta)
