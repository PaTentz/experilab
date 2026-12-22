@tool
class_name TreePiece
extends Piece
## A tree: a trunk and a leafy crown of a few round clumps. Solid: the trunk, and the crown as
## one ball you can stand on and hook. Its surface is the bark; the clumps take their colours
## from `leaves` (picked by `variety`: change it for a differently shaped crown).
## Origin: the middle of the trunk's bottom.

const LEAVES := [preload("res://resources/surfaces/leaves_1.tres"), preload("res://resources/surfaces/leaves_2.tres"),
	preload("res://resources/surfaces/leaves_3.tres"), preload("res://resources/surfaces/leaves_4.tres")]

## How tall the trunk is, up to the crown.
@export_custom(PROPERTY_HINT_RANGE, "0.5,40,0.5,or_greater,suffix:m") var trunk_height := 3.8:
	set(v):
		trunk_height = v
		_changed()
## How thick the trunk is: from its middle to its bark.
@export_custom(PROPERTY_HINT_RANGE, "0.05,5,0.05,or_greater,suffix:m") var trunk_radius := 0.3:
	set(v):
		trunk_radius = v
		_changed()
## How big the crown is (about its radius).
@export_custom(PROPERTY_HINT_RANGE, "0.3,30,0.1,or_greater,suffix:m") var crown := 2.3:
	set(v):
		crown = v
		_changed()
## Shuffles the crown's clumps (their places, sizes and colours).
@export var variety := 0:
	set(v):
		variety = v
		_changed()
## The colours its clumps can be (surface files). Empty: four greens.
@export var leaves: Array[Surface] = []:
	set(v):
		if Engine.is_editor_hint():
			for s in leaves:
				if s != null and s.changed.is_connected(_changed):
					s.changed.disconnect(_changed)
		leaves = v
		if Engine.is_editor_hint():
			for s in leaves:
				if s != null and not s.changed.is_connected(_changed):
					s.changed.connect(_changed)   # (a leaf colour file edited: drawn again)
		_changed()

static var _clump: SphereMesh


func shapes() -> Array:
	var out: Array = []
	var trunk := CylinderMesh.new()
	trunk.top_radius = trunk_radius * 0.75
	trunk.bottom_radius = trunk_radius
	trunk.height = trunk_height
	trunk.radial_segments = 10
	trunk.rings = 1
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = trunk_radius
	trunk_shape.height = trunk_height
	out.append({"xf": Transform3D(Basis(), Vector3.UP * trunk_height * 0.5), "mesh": trunk, "shape": trunk_shape})
	var middle := Vector3.UP * (trunk_height + crown * 0.5)
	var ball := SphereShape3D.new()
	ball.radius = crown * 0.85
	out.append({"xf": Transform3D(Basis(), middle), "shape": ball})
	if _clump == null:
		_clump = SphereMesh.new()
		_clump.radius = 1.0
		_clump.height = 2.0
		_clump.radial_segments = 14
		_clump.rings = 8
	var colours: Array = leaves if not leaves.is_empty() else LEAVES
	var rng := RandomNumberGenerator.new()
	rng.seed = variety
	for k in 4:
		var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.9), rng.randf_range(-1, 1)) * crown * 0.55
		var s := crown * rng.randf_range(0.65, 1.0)
		var surf: Surface = colours[rng.randi() % colours.size()]
		out.append({"xf": Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), middle + o), "mesh": _clump, "mat": surf.material if surf != null else null})
	return out
