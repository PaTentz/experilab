@tool
class_name Piece
extends Node3D
## A piece of level you place and size in the editor (docs/level_pieces.md): a box, a ramp,
## stairs, a wall or a slab with holes. Each is made of boxes (boxes()), drawn live in the
## editor as you change its numbers. Its origin is the middle of its bottom, so it sits on
## whatever you snap it to; turn it with the node's rotation.
##
## In the game, a piece inside a Greybox level hands its boxes to the level, which makes them
## solid and merges their looks with everything else (one body, a few meshes: as fast as the
## code-built levels, and the enemy paths bake from it). A piece anywhere else (an arena)
## builds its own solid body.
##
## Sizes step by 0.5 m in the Inspector (typed numbers can be anything).

const DEFAULT_SURFACE := preload("res://resources/surfaces/block.tres")

## What it's made of (its look): a file in res://resources/surfaces/.
@export var surface: Surface:
	set(v):
		surface = v
		_changed()

var _preview: Node3D   ## the editor's drawing of it (not saved)


## Its boxes: [[Transform3D (in the piece's space, centre of the box), Vector3 size], ...].
func boxes() -> Array:
	return []


func material() -> Material:
	var s := surface if surface != null else DEFAULT_SURFACE
	return s.material


func _ready() -> void:
	if Engine.is_editor_hint():
		_redraw()
		return
	if holder() == null:   # (in a Greybox level or a Mover, that takes the boxes: Greybox._take_pieces, Mover._take_pieces)
		_build_own()


## The Greybox level it's in (it merges this piece), or null.
func level() -> Greybox:
	var n := get_parent()
	while n != null:
		if n is Greybox:
			return n
		n = n.get_parent()
	return null


## What takes its boxes in the game: the nearest Mover above it (it moves with that), else
## its Greybox level (merged into the level), else null (it builds its own body).
func holder() -> Node:
	var n := get_parent()
	while n != null:
		if n is Greybox or (n is AnimatableBody3D and n.has_method("take_pieces")):   # (a Mover)
			return n
		n = n.get_parent()
	return null


## Outside a level: its own solid body and looks.
func _build_own() -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	add_child(body)
	for b: Array in boxes():
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b[1]
		cs.shape = shape
		cs.transform = b[0]
		body.add_child(cs)
		body.add_child(_mesh(b))


func _mesh(b: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = b[1]
	mi.mesh = bm
	mi.transform = b[0]
	mi.material_override = material()
	return mi


## A number changed: draw it again (editor).
func _changed() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_redraw()


func _redraw() -> void:
	if _preview != null:
		_preview.queue_free()
	_preview = Node3D.new()
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	for b: Array in boxes():
		_preview.add_child(_mesh(b))


## A box between two corners (in the piece's space), for boxes().
static func box_between(a: Vector3, b: Vector3) -> Array:
	return [Transform3D(Basis(), (a + b) * 0.5), (b - a).abs()]
