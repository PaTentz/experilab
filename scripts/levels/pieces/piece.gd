@tool
@icon("res://assets/editor_icons/piece.svg")
class_name Piece
extends Node3D
## A piece of level you place and size in the editor (docs/level_pieces.md): a box, a ramp,
## stairs, a wall, a slab with holes, a cylinder or cone, a ball or dome, a fence, a tree.
## Each is made of boxes (boxes()) and/or other shapes (shapes()), drawn live in the editor as
## you change its numbers. Its origin is the middle of its bottom, so it sits on whatever you
## snap it to; turn it with the node's rotation.
##
## In the game, a piece inside a Level hands its parts to the level, which makes them
## solid and merges their looks with everything else (one body, a few meshes, and the enemy
## paths bake from it). Under a LevelMover it becomes part of that and moves with it. A piece
## anywhere else (an arena) builds its own solid body.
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


## It has become part of the surface of the Whole it's under: nothing of its own is built. (A piece
## there that is only a look, neither solid nor a hole, is still drawn by itself.)
func is_melted_in() -> bool:
	return (solid or carves) and whole_of() != null


## How it's drawn: its surface's look, with the marks of the surface's rules.
func material() -> Material:
	var s := surface if surface != null else DEFAULT_SURFACE
	return s.look()


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)   # (scaled, or moved in a Whole: its warnings)
		# Opening a level: what its Whole was baked into is shown, not it (drawing a cave's pieces first
		# took seconds). One you add to a Whole later is drawn, so you see where you put it.
		melted = is_melted_in() and whole_of().shows_baked() and not whole_of().is_node_ready()
		_redraw()
		return
	if builds_itself(self) and not is_melted_in():
		_build_own()


func _notification(what: int) -> void:
	if Engine.is_editor_hint() and is_inside_tree() and what in [NOTIFICATION_LOCAL_TRANSFORM_CHANGED, NOTIFICATION_ENTER_TREE, NOTIFICATION_EXIT_TREE]:
		if melted and whole_of() == null:   # (dragged out of its Whole)
			melted = false
		_warn_again()


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var n: Node = self if not is_melted_in() else null   # (in a Whole a scale counts)
	while n is Node3D and not n is Level:
		if is_scaled((n as Node3D).transform):
			out.append("%s scaled, and in the game the scale is left out: set Scale back to 1 and give the piece a size instead." % ("It's" if n == self else "%s, above it, is" % n.name))
			break
		n = n.get_parent()
	if carves and whole_of() == null:
		out.append("Carves only does something under a Whole: here it's a solid piece like any other.")
	elif carves and not solid:
		out.append("It carves nothing while Solid is off.")
	elif not solid and not drawn:
		out.append("Neither solid nor drawn: in the game there's nothing here.")
	return out


# (editor) Something about it changed that its warnings, or its Whole's, look at.
func _warn_again() -> void:
	update_configuration_warnings()
	var w := whole_of()
	if w != null:
		w.warn_again()


## What takes the solid parts of a Piece or a Whole in the game: the nearest LevelMover above it
## (it moves with that), else its Level (merged into the level), else null (it builds its own body).
static func holder_of(it: Node) -> Node:
	var n := it.get_parent()
	while n != null:
		if n is FightArena:   # (a retry makes the arena again: a level round it would keep the old one's pieces)
			return null
		if n is Level or n is LevelMover:
			return n
		n = n.get_parent()
	return null


## Nothing takes it: no holder, or one that took its pieces before this was added.
static func builds_itself(it: Node) -> bool:
	var h := holder_of(it)
	if h is Level:
		return not (h as Level).is_gathering()   # (not is_node_ready(): that's true already while its _build() adds pieces)
	return h == null or h.is_node_ready()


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
	if is_scaled(global_transform):
		body.global_transform = unscaled(global_transform)
	add_to(body, Transform3D())


## Its shapes and looks straight onto `body` (a mover, its own body), at `at` in the body's space.
func add_to(body: Node3D, at: Transform3D) -> void:
	for p: Dictionary in parts():
		if p["shape"] != null:
			body.add_child(shape_node(p["shape"], at * (p["xf"] as Transform3D), p["surface"]))
		if p["mesh"] != null:
			body.add_child(mesh_node(p["mesh"], at * (p["xf"] as Transform3D), p["mat"]))


static func is_scaled(xf: Transform3D) -> bool:
	return not xf.basis.get_scale().is_equal_approx(Vector3.ONE)


## Where it is without the scale someone gave its node: a piece has a size instead.
func unscaled(xf: Transform3D) -> Transform3D:
	if not is_scaled(xf):
		return xf
	push_warning("Piece %s is scaled: set its size instead (the scale is left out)" % get_path())
	return Transform3D(xf.basis.orthonormalized(), xf.origin)


## The pieces `taken` are part of something else now: gone. What else was placed under them (a
## light, a zone) stays where it was, moved up in the tree.
static func clear_away(taken: Array[Piece]) -> void:
	for p in taken:
		var keep_in: Node = p.get_parent()
		while keep_in is Piece and taken.has(keep_in):
			keep_in = keep_in.get_parent()
		for c: Node in p.get_children():
			if not c is Piece and keep_in != null:
				c.reparent(keep_in, true)
		if p.get_parent() != null:
			p.get_parent().remove_child(p)
		p.queue_free()


static func shape_node(shape: Shape3D, xf: Transform3D, surface_of_it: Surface) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	Surface.tag(cs, surface_of_it)
	return cs


static func mesh_node(mesh: Mesh, xf: Transform3D, mat: Material) -> MeshInstance3D:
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
		_warn_again()


func _redraw() -> void:
	if _preview != null:
		_preview.queue_free()
	_preview = null
	if melted:
		return
	_preview = Node3D.new()
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	var mat := material()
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
		_preview.add_child(mesh_node(p["mesh"], p["xf"], _ghost() if see_through else p["mat"]))


static func _ghost() -> StandardMaterial3D:
	if _ghost_mat == null:
		_ghost_mat = EditorView.see_through(Color(0.6, 0.85, 1.0, 0.25))
	return _ghost_mat


## A box between two corners (in the piece's space), for boxes().
static func box_between(a: Vector3, b: Vector3) -> Array:
	return [Transform3D(Basis(), (a + b) * 0.5), (b - a).abs()]


## `area` with the holes cut out, as a few rectangles (a slab's holes, a wall's openings): cut
## into bands along y wherever a hole starts or ends, then each band into the stretches along x
## that no hole covers. Holes may overlap each other and stick out of the area.
static func rects_minus(area: Rect2, holes: Array) -> Array[Rect2]:
	var cuts: Array[float] = [area.position.y, area.end.y]
	for h: Rect2 in holes:
		for y: float in [h.position.y, h.end.y]:
			if y > area.position.y and y < area.end.y and not cuts.has(y):
				cuts.append(y)
	cuts.sort()
	var out: Array[Rect2] = []
	for i in cuts.size() - 1:
		var y0 := cuts[i]
		var y1 := cuts[i + 1]
		var spans: Array = []   # x ranges the holes cover in this band, merged
		for h: Rect2 in holes:
			var a := maxf(h.position.x, area.position.x)
			var b := minf(h.end.x, area.end.x)
			if h.position.y < y1 - 0.001 and h.end.y > y0 + 0.001 and b > a:
				spans.append([a, b])
		spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var x := area.position.x
		for s: Array in spans:
			if s[0] > x + 0.001:
				out.append(Rect2(x, y0, s[0] - x, y1 - y0))
			x = maxf(x, s[1])
		if x < area.end.x - 0.001:
			out.append(Rect2(x, y0, area.end.x - x, y1 - y0))
	return out
