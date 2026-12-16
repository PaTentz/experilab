@tool
class_name Piece
extends Node3D
## A piece of level you place and size in the editor (docs/level_pieces.md): a box, a ramp,
## stairs, a wall, a slab with holes, a cylinder or cone, a ball or dome, a fence, a tree.
## Each is made of boxes (boxes()) and/or other shapes (shapes()), drawn live in the editor as
## you change its numbers. Its origin is the middle of its bottom, so it sits on whatever you
## snap it to; turn it with the node's rotation.
##
## In the game, a piece inside a Greybox level hands its parts to the level, which makes them
## solid and merges their looks with everything else (one body, a few meshes: as fast as the
## code-built levels, and the enemy paths bake from it). A piece anywhere else (an arena)
## builds its own solid body.
##
## Sizes step by 0.5 m in the Inspector (typed numbers can be anything).

const DEFAULT_SURFACE := preload("res://resources/surfaces/block.tres")

## What it's made of (its look and rules: no hook, no wall-run...): a file in
## res://resources/surfaces/.
@export var surface: Surface:
	set(v):
		if Engine.is_editor_hint() and surface != null and surface.changed.is_connected(_changed):
			surface.changed.disconnect(_changed)
		surface = v
		if Engine.is_editor_hint() and surface != null:
			surface.changed.connect(_changed)   # (its look or rules edited: drawn again)
		_changed()
## On: you bump into it, stand on it, the hook catches it, enemies walk round it. Off: it's
## only a look (a path on the grass, a lamp's glass, a statue's details).
@export var solid := true:
	set(v):
		solid = v
		_changed()
## On: you see it. Off: an invisible wall, or the rough solid shape of something other pieces
## draw (a statue's body). The editor still shows it, see-through.
@export var drawn := true:
	set(v):
		drawn = v
		_changed()

@export_group("In a Whole")
## Under a Whole (docs/level_pieces.md): it cuts a hole of its shape out of everything above it in the
## tree, instead of adding itself. What it's made of is then what the hole's walls are made of.
@export var carves := false:
	set(v):
		carves = v
		_changed()
## How softly it runs into the others there, metres. 0 = a hard corner. Below 0: as the Whole says (blend).
@export_range(-1.0, 4.0, 0.05) var joint := -1.0

## (The Whole it's under shows itself baked: its own drawing stays hidden. Not saved.)
var melted := false:
	set(v):
		if melted != v:
			melted = v
			_changed()

var _preview: Node3D   ## the editor's drawing of it (not saved)
static var _ghost_mat: StandardMaterial3D


## Its boxes: [[Transform3D (in the piece's space, centre of the box), Vector3 size], ...].
func boxes() -> Array:
	return []


## Its other parts (round ones...): [{xf, mesh, shape, mat}] in the piece's space. No shape:
## a look only; no mesh: solid only (invisible); no mat: the piece's surface.
func shapes() -> Array:
	return []


## What it is for a Whole, which melts pieces together: simple shapes in the piece's space (Field).
func fields() -> Array[Field]:
	var out: Array[Field] = []
	for b: Array in boxes():
		out.append(Field.box_of(b[0], b[1]))
	return out


## The Whole it's melted into, or null.
func whole_of() -> Whole:
	var n := get_parent()
	while n != null:
		if n is Whole:
			return n
		n = n.get_parent()
	return null


## How it's drawn: its surface's look, with the marks of the surface's rules.
func material() -> Material:
	var s := surface if surface != null else DEFAULT_SURFACE
	return s.look()


func _ready() -> void:
	if Engine.is_editor_hint():
		_redraw()
		return
	var h := holder()
	# (in a Greybox level or a Mover, that takes the parts as they start: Greybox._take_pieces,
	# LevelMover.take_pieces; added after they started, nothing takes it: it builds its own)
	if h == null or h.is_node_ready():
		_build_own()


## The Greybox level it's in (it merges this piece), or null.
func level() -> Greybox:
	var n := get_parent()
	while n != null:
		if n is Greybox:
			return n
		n = n.get_parent()
	return null


## What takes its parts in the game: the nearest Mover above it (it moves with that), else
## its Greybox level (merged into the level), else null (it builds its own body).
func holder() -> Node:
	var n := get_parent()
	while n != null:
		if n.has_method("main_fighter"):   # (in a fight arena: it builds its own, so a retry's fresh arena doesn't double it)
			return null
		if n is Greybox or (n is AnimatableBody3D and n.has_method("take_pieces")):   # (a Mover)
			return n
		n = n.get_parent()
	return null


## Every part as {xf, mesh, shape, mat, surface} (boxes too), already filtered by solid/drawn: a
## part's shape is null when the piece isn't solid, its mesh null when it isn't drawn. For
## whoever takes the piece (a level, a mover, the piece itself).
func parts() -> Array:
	var out: Array = []
	var mat := material()
	var sf := surface if surface != null else DEFAULT_SURFACE
	for b: Array in boxes():
		var shape: BoxShape3D = null
		if solid:
			shape = BoxShape3D.new()
			shape.size = b[1]
		out.append({"xf": b[0], "mesh": box_mesh(b[1]) if drawn else null, "shape": shape, "mat": mat, "box": b[1], "surface": sf})
	for s: Dictionary in shapes():
		out.append({"xf": s["xf"], "mesh": s.get("mesh") if drawn else null, "shape": s.get("shape") if solid else null,
			"mat": s["mat"] if s.get("mat") != null else mat, "surface": sf})
	return out


## Outside a level: its own solid body and looks.
func _build_own() -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	add_child(body)
	if not global_basis.get_scale().is_equal_approx(Vector3.ONE):   # (like in a level: the scale is left out)
		push_warning("Piece %s is scaled: set its size instead (the scale is left out)" % get_path())
		body.global_transform = Transform3D(global_basis.orthonormalized(), global_position)
	for p: Dictionary in parts():
		if p["shape"] != null:
			var cs := CollisionShape3D.new()
			cs.shape = p["shape"]
			cs.transform = p["xf"]
			Surface.tag(cs, p["surface"])
			body.add_child(cs)
		if p["mesh"] != null:
			body.add_child(_mesh_of(p["mesh"], p["xf"], p["mat"]))


static func _mesh_of(mesh: Mesh, xf: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.material_override = mat
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


## A number changed: draw it again (editor).
func _changed() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_redraw()


func _redraw() -> void:
	if _preview != null:
		_preview.queue_free()
	_preview = null
	if melted:
		return
	_preview = Node3D.new()
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	var mat := material()
	var sf := surface if surface != null else DEFAULT_SURFACE
	var parts_seen: Array = []
	for b: Array in boxes():
		parts_seen.append({"xf": b[0], "mesh": box_mesh(b[1]), "mat": mat, "shown": true})
	for s: Dictionary in shapes():
		var m: Mesh = s.get("mesh")
		var shown := m != null
		if m == null and s.get("shape") != null:
			m = (s["shape"] as Shape3D).get_debug_mesh()
		if m != null:
			parts_seen.append({"xf": s["xf"], "mesh": m, "mat": s["mat"] if s.get("mat") != null else mat, "shown": shown})
	for p: Dictionary in parts_seen:
		var see_through: bool = carves or not drawn or not bool(p["shown"])   # (an invisible solid part, or a hole: shown pale)
		_preview.add_child(_mesh_of(p["mesh"], p["xf"], _ghost() if see_through else p["mat"]))


static func _ghost() -> StandardMaterial3D:
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.25)
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _ghost_mat


## A box between two corners (in the piece's space), for boxes().
static func box_between(a: Vector3, b: Vector3) -> Array:
	return [Transform3D(Basis(), (a + b) * 0.5), (b - a).abs()]
