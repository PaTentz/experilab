@icon("res://assets/editor_icons/level.svg")
class_name Level
extends Node3D
## The root of a level: takes in what you placed under it and makes it one place. Put this script
## on a scene's root, drag parts in from scenes/level_kit, and list the scene as a mode's place
## (ModeInfo). scenes/levels/_template is one to start from; docs/build_a_level.md says how.
##
## As the level starts, every Piece and Whole under it becomes one solid body on the "solid"
## layer (you stand on it, the hook catches it), with one mesh per material per patch of the map
## (a big level is a handful of draw calls); the piece nodes are gone after. Pieces under a
## LevelMover stay with that. Everything else you placed (zones, hazards, liquids, enemies, looks)
## works by itself. A level that also builds something in code fills _build().
##
## How far you get (a jump, a ledge, the hook) is tuned in the Lab, so no numbers here: put
## scenes/level_kit/gameplay/movement_ruler.tscn at a gap or a ledge and it shows you.

const PATCH := 48.0   ## metres: one mesh per material in each patch, so patches off screen aren't drawn

## Where you appear, when no PlayerStart is placed in it (place one: it wins over this). A fight's room uses its arena's Start.
@export var spawn := Vector3(0, 0.1, 34)
@export var spawn_yaw := 0.0                ## which way you face there (radians)
## Shadows reach this far in this level (0 = the scene's default). Big levels need more.
@export var shadow_distance := 0.0
## Its enemies find their way round walls: where they can walk is baked from the level as it
## starts (LevelNav). Off: they walk straight at you.
@export var wants_nav := false
## Its walkers' paths keep this far (metres) from walls and edges. More = big ones don't catch on
## corners; but they can't get through anything narrower than twice this.
@export_range(0.25, 3.0, 0.25) var nav_radius := 0.5
## Its walkers' paths need this much room over the floor (metres). More = tall ones don't get stuck
## under a low ramp.
@export_range(1.0, 8.0, 0.25) var nav_height := 2.0

var liquids: Array[Liquid] = []                ## the level's liquids: water, lava
var jump_links: Array[NavigationLink3D] = []   ## jumps between floors at different heights (enemies that can jump take them)
var hook_points: Array[Vector3] = []           ## the tops of its hook posts (tests)
var parts: Array[Dictionary] = []              ## every box in it: {xf, size, mat}, in the level's space
var pieces_taken := 0                          ## how many placed pieces it took in (tests)
var nav: LevelNav                              ## where enemies can walk (null: wants_nav is off)
var nav_ready: bool:                           ## ...and it's baked
	get:
		return nav != null and nav.baked

var _world: StaticBody3D                # everything solid
var _pending: Array[int] = []           # boxes (indexes in parts) not drawn yet
var _pending_looks: Array = []          # other looks not drawn yet: [mesh, xf, mat]
var _whole_bounds: Array[AABB] = []     # each Whole's, in the level's space
var _bounds := AABB()
var _bounds_of := -1                    # (how many parts _bounds is of)


func _ready() -> void:
	add_to_group("level")
	_world = StaticBody3D.new()
	_world.name = "Geometry"
	_take_pieces()   # (first: the level's code may read the boxes)
	_take_placed()
	_build()
	_take_pieces()   # (any its code added)
	add_child(_world)   # (only now: each box added to a body already in the physics world costs ~0.3 ms; ~530 boxes were ~100 ms of the load frame)
	_take_start()
	FloorBreak.learn(self)
	if wants_nav:
		nav = LevelNav.new()
		nav.name = "Nav"
		add_child(nav)
		nav.bake(self)


## What a level builds in code (override).
func _build() -> void:
	pass


## The level a node is in, or null.
static func of(n: Node) -> Level:
	var p := n.get_parent()
	while p != null and not p is Level:
		p = p.get_parent()
	return p as Level


## The one body everything solid in it is part of.
func solid_body() -> StaticBody3D:
	return _world


## It's still gathering its pieces: one that turns up now (placed, or added by _build()) becomes part
## of it. Later ones build their own body.
func is_gathering() -> bool:
	return _world == null or _world.get_parent() == null


# ---------------------------------------------------------------- adding to it (code)

## Something solid with no look of its own here (props that draw themselves: trees, a fountain,
## a hill): you stand on it, the hook catches it, enemies walk round it.
func solid(shape: Shape3D, xf: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_world.add_child(cs)
	return cs


## A look with nothing solid (a round piece, a lamp's glass): merged with the others.
func look(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	_draw_soon()
	_pending_looks.append([mesh, xf, mat])


## A box: solid, and drawn with the others.
func _box(xf: Transform3D, size: Vector3, mat: Material) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	parts.append({"xf": xf, "size": size, "mat": mat})
	_draw_soon()
	_pending.append(parts.size() - 1)
	return solid(shape, xf)


# ---------------------------------------------------------------- what you placed

## Every Whole and Piece under it that nothing else holds (a mover keeps its own).
func _take_pieces() -> void:
	var inv := global_transform.affine_inverse()
	for w: Whole in find_children("*", "Whole", true, false):
		if not w.taken and Piece.holder_of(w) == self:
			var at := inv * w.global_transform
			w.add_to(_world, at)
			_whole_bounds.append(at * w.baked.bounds)
			_bounds_of = -1
	var taken: Array[Piece] = []
	for p: Piece in find_children("*", "Piece", true, false):
		if Piece.holder_of(p) != self:
			continue
		if not p.is_melted_in():
			_take_piece(p, inv * p.global_transform)
		pieces_taken += 1
		taken.append(p)
	Piece.clear_away(taken)


## Its boxes and other shapes, to be drawn together with the rest (unlike Piece.add_to).
func _take_piece(p: Piece, rel: Transform3D) -> void:
	rel = p.unscaled(rel)
	for part: Dictionary in p.parts():
		var xf: Transform3D = rel * (part["xf"] as Transform3D)
		if part.has("box") and part["shape"] != null and part["mesh"] != null:
			Surface.tag(_box(xf, part["box"], part["mat"]), part.get("surface"))   # (a plain box: also in parts, which the model city and the dust read)
			continue
		if part["shape"] != null:
			Surface.tag(solid(part["shape"], xf), part.get("surface"))   # (its rules: Surface.of)
		if part["mesh"] != null:
			look(part["mesh"], xf, part["mat"])
	if p is BoxPiece and p.surface != null and p.surface.hook_post and (p as BoxPiece).size.y >= 1.9:
		hook_points.append(rel * Vector3(0, (p as BoxPiece).size.y, 0))   # a hook post or cube: its top


func _take_placed() -> void:
	for l: Liquid in find_children("*", "Liquid", true, false):
		liquids.append(l)
	for j: NavigationLink3D in find_children("*", "NavigationLink3D", true, false):
		jump_links.append(j)


## A PlayerStart placed in the scene: where you appear, facing its way (over the numbers above).
func _take_start() -> void:
	for s: PlayerStart in find_children("*", "PlayerStart", true, false):
		var rel := global_transform.affine_inverse() * s.global_transform
		spawn = rel.origin
		spawn_yaw = rel.basis.get_euler().y
		return


## Everything it takes up, in the world (flyers' paths: AirPath).
func bounds() -> AABB:
	if _bounds_of != parts.size():
		_bounds_of = parts.size()
		_bounds = AABB()
		for p in parts:
			var size: Vector3 = p["size"]
			var box: AABB = (global_transform * (p["xf"] as Transform3D)) * AABB(size * -0.5, size)
			_bounds = box if _bounds.size == Vector3.ZERO else _bounds.merge(box)
		for b in _whole_bounds:
			var box: AABB = global_transform * b
			_bounds = box if _bounds.size == Vector3.ZERO else _bounds.merge(box)
	return _bounds


# ---------------------------------------------------------------- drawing it

## The boxes nothing has drawn yet (indexes in parts). A skin that draws some of them itself
## (CityLook, while the level builds) takes those out with leave_undrawn().
func undrawn() -> Array[int]:
	return _pending.duplicate()


func leave_undrawn(part: int) -> void:
	_pending.erase(part)


## Deferred, so all that's added in one go is drawn together.
func _draw_soon() -> void:
	if _pending.is_empty() and _pending_looks.is_empty():
		_draw_pending.call_deferred()


## One mesh per material per PATCH x PATCH m of the map, for everything added since the last
## time. The grid materials lie on the world, so merging doesn't change how anything looks.
func _draw_pending() -> void:
	var tools := {}   # [material, patch] -> SurfaceTool
	var boxes := {}   # size -> its mesh (one per size, never scaled: normals stay right)
	for i in _pending:
		var p := parts[i]
		if not boxes.has(p["size"]):
			boxes[p["size"]] = Piece.box_mesh(p["size"])
		_merge(tools, boxes[p["size"]], p["xf"], p["mat"])
	for l: Array in _pending_looks:
		_merge(tools, l[0], l[1], l[2])
	_pending.clear()
	_pending_looks.clear()
	for key: Array in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[key] as SurfaceTool).commit()
		mi.material_override = key[0]
		_world.add_child(mi)


static func _merge(tools: Dictionary, mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	var key := [mat, Vector2i(floori(xf.origin.x / PATCH), floori(xf.origin.z / PATCH))]
	if not tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = st
	for s in mesh.get_surface_count():
		(tools[key] as SurfaceTool).append_from(mesh, s, xf)
