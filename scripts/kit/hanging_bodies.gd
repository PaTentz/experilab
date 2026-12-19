@tool
class_name HangingBodies
extends Node3D
## Bodies hung high up in a hall, each on its own cord: one at every Marker3D under it, between its shoulders (turn and size it as you like).
## They only hang there: nothing can touch them, and they do nothing in a fight. They sway a little.

## What hangs there: its middle is where the hook holds it.
@export var body: Mesh
## Seconds one sway takes. More = slower.
@export_range(1.0, 30.0, 0.1) var sway_time := 7.0
## How far they sway, degrees. 0 = they hang still.
@export_range(0.0, 20.0, 0.1) var sway := 1.6
## How long their cords are, metres: they go up into the dark.
@export_range(0.0, 60.0, 0.5) var cord := 16.0

var _hung: Array[Node3D] = []
var _t := 0.0


func _ready() -> void:
	if body == null:
		return
	var rope := CylinderMesh.new()
	rope.top_radius = 0.02
	rope.bottom_radius = 0.02
	rope.height = cord
	rope.radial_segments = 5
	rope.rings = 0
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.02, 0.022)
	black.roughness = 0.9
	rope.material = black
	for n in get_children():
		if not n is Marker3D:
			continue
		var all := Node3D.new()
		all.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.add_child(all)
		for m: Mesh in [body, rope]:
			var one := MeshInstance3D.new()
			one.mesh = m
			one.position.y = cord * 0.5 if m == rope else 0.0
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			all.add_child(one)
		_hung.append(all)


func _process(delta: float) -> void:
	_t += delta
	for i in _hung.size():
		var t := _t * TAU / sway_time * (0.85 + 0.07 * (i % 5)) + i * 2.1
		_hung[i].rotation = Vector3(sin(t), sin(t * 0.37) * 3.0, cos(t * 0.83) * 0.7) * deg_to_rad(sway)
