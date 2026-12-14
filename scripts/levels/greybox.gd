class_name Greybox
extends Node3D
## Base for levels built from code: boxes, ramps, walls with holes, beams, hook posts.
## A subclass fills _build() (and sets spawn / spawn_yaw). Everything solid goes into
## one StaticBody3D on layer 1, so the grapple hooks all of it. HOOK-coloured parts
## (posts, beams, spire caps) are the ones placed for grappling and swinging.
## Player numbers to build around: jump ~1.6 m, double jump ~2.9 m, ledge grab 1.6 m
## above that, grapple range 42 m.

const FLOOR := preload("res://assets/materials/grid_floor.tres")
const WALL := preload("res://assets/materials/grid_wall.tres")
const RAMP := preload("res://assets/materials/grid_ramp.tres")
const PLATFORM := preload("res://assets/materials/grid_platform.tres")
const BLOCK := preload("res://assets/materials/grid_block.tres")
const HOOK := preload("res://assets/materials/hook.tres")   ## hook posts, beams, anchors (purple)

@export var spawn := Vector3(0, 0.1, 34)   ## where you appear
@export var spawn_yaw := 0.0                ## which way you face there (radians)
## Shadows reach this far in this level (0 = the scene's default). Big levels need more.
@export var shadow_distance := 0.0
var hook_mat: StandardMaterial3D
var liquids: Array[Liquid] = []   ## the level's liquids: water, lava (placed Liquid nodes, and lava())
var hook_points: Array[Vector3] = []   ## tops of the tall hook posts (tests + debug)

## Levels whose walkers use pathfinding set this (in _build(), or on the scene): the navmesh
## is baked from the geometry right after, on a thread (walkers go straight until it's ready).
@export var wants_nav := false
var nav_region: NavigationRegion3D
var nav_ready := false
var nav_bake_ms := 0.0             ## how long the last bake took (start to ready)
var jump_links: Array[NavigationLink3D] = []   ## jumps between floors (see jump_link)

var _world: StaticBody3D
var _bake_t0 := 0


func _ready() -> void:
	_world = StaticBody3D.new()
	_world.name = "Geometry"
	hook_mat = HOOK
	_take_pieces()   # (first: the level's code may read the boxes)
	_take_placed()
	_build()
	_take_pieces()   # (any its code added)
	add_child(_world)   # (only now: each box added to a body already in the physics world costs ~0.3 ms; ~530 boxes were ~100 ms of the load frame)
	_take_start()
	if wants_nav:
		_bake_nav()


## Build the level (override).
func _build() -> void:
	pass


# ---------------------------------------------------------------- helpers

## A box between two corners.
func block(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: Material = BLOCK) -> void:
	var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	var center := Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5
	_box(Transform3D(Basis(), center), size, mat)


## A box of `size` centred on `center`, turned `yaw` radians round the vertical (benches,
## a statue at an angle). Merged and solid like block().
func turned_block(center: Vector3, size: Vector3, yaw: float, mat: Material = BLOCK) -> void:
	_box(Transform3D(Basis(Vector3.UP, yaw), center), size, mat)


## Something solid with no greybox look (props that draw themselves: trees, a fountain,
## a hill). It's level geometry like any box: you stand on it, the hook catches it, and
## the navmesh walks round it.
func solid(shape: Shape3D, xf: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_world.add_child(cs)
	return cs


## A look with no solid part (a round piece, a lamp's glass): merged with the boxes' looks.
func look(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	if _pending.is_empty() and _pending_looks.is_empty():
		_merge_meshes.call_deferred()
	_pending_looks.append([mesh, xf, mat])


## Every box: its own collision shape now; its looks wait to be merged (see _merge_meshes).
func _box(xf: Transform3D, size: Vector3, mat: Material) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.transform = xf
	_world.add_child(cs)
	parts.append({"xf": xf, "size": size, "mat": mat})
	if _pending.is_empty() and _pending_looks.is_empty():
		_merge_meshes.call_deferred()
	_pending.append(parts.size() - 1)
	return cs


# ---------------------------------------------------------------- pieces

## The level's placed pieces (Piece: boxes, slabs, walls, ramps, stairs from the editor)
## become its geometry like the boxes its code builds: solid, merged, in the enemy paths. The
## piece nodes are gone after (their boxes live on in the level).
func _take_pieces() -> void:
	var inv := global_transform.affine_inverse()
	var taken: Array[Piece] = []
	for p: Piece in find_children("*", "Piece", true, false):
		if p.is_ancestor_of(_world) or _world.is_ancestor_of(p) or p.holder() != self:   # (a piece on a Mover moves with it)
			continue
		var rel: Transform3D = inv * p.global_transform
		if not rel.basis.get_scale().is_equal_approx(Vector3.ONE):
			push_warning("Piece %s is scaled: set its size instead (the scale is left out)" % p.get_path())
			rel.basis = rel.basis.orthonormalized()
		for part: Dictionary in p.parts():
			var xf: Transform3D = rel * (part["xf"] as Transform3D)
			if part.has("box") and part["shape"] != null and part["mesh"] != null:
				Surface.tag(_box(xf, part["box"], part["mat"]), part.get("surface"))   # (a plain box: also in parts, the model city, inside_solid)
				continue
			if part["shape"] != null:
				Surface.tag(solid(part["shape"], xf), part.get("surface"))   # (its rules: Surface.of)
			if part["mesh"] != null:
				look(part["mesh"], xf, part["mat"])
		if p is BoxPiece and p.surface != null and p.surface.hook_post and (p as BoxPiece).size.y >= 1.9:
			hook_points.append(rel * Vector3(0, (p as BoxPiece).size.y, 0))   # a hook post or cube: its top
		pieces_taken += 1
		taken.append(p)
	for p in taken:   # (gone now: taken once; a piece inside another goes with it)
		var keep_in: Node = p.get_parent()   # (anything else placed under it stays, where it was: a light, a zone...)
		while keep_in is Piece and taken.has(keep_in):
			keep_in = keep_in.get_parent()
		for c: Node in p.get_children():
			if not c is Piece and keep_in != null and c.owner != null:
				c.reparent(keep_in, true)
		if p.get_parent() != null:
			p.get_parent().remove_child(p)
		p.queue_free()


## Liquids and enemy jumps placed in the scene count as the level's own (lava(), jump_link()).
func _take_placed() -> void:
	for l: Liquid in find_children("*", "Liquid", true, false):
		if not liquids.has(l):
			liquids.append(l)
	for j: NavigationLink3D in find_children("*", "NavigationLink3D", true, false):
		if not jump_links.has(j):
			jump_links.append(j)


## A PlayerStart placed in the scene: where you appear, facing its way (over the code's numbers).
func _take_start() -> void:
	for s: PlayerStart in find_children("*", "PlayerStart", true, false):
		var rel := global_transform.affine_inverse() * s.global_transform
		spawn = rel.origin
		spawn_yaw = rel.basis.get_euler().y
		return


var pieces_taken := 0   ## how many placed pieces this level took in (tests)


# ---------------------------------------------------------------- merged meshes

## Boxes drawn as one mesh per material per CHUNK x CHUNK m patch of the map, instead of
## one MeshInstance each: a big level is a handful of draw calls, and patches still get
## culled when they're off screen. The grid materials are world-triplanar, so merging
## doesn't change how anything looks.
const CHUNK := 48.0

var parts: Array[Dictionary] = []   ## every box: {xf, size, mat} (tests read these)
var _pending: Array[int] = []       ## boxes added since the last merge
var _pending_looks: Array = []        ## other looks added since the last merge: [mesh, xf, mat] (look())


## Build meshes for the boxes added since the last merge. Runs deferred, so a level can
## keep adding boxes after _build() (doors, nooks) and they still get merged.
func _merge_meshes() -> void:
	var groups := {}   # [material, chunk] -> SurfaceTool
	var shapes := {}   # size -> BoxMesh (no scaling: normals stay right)
	for i in _pending:
		var p := parts[i]
		var xf: Transform3D = p["xf"]
		var key := [p["mat"], Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))]
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = st
		var size: Vector3 = p["size"]
		if not shapes.has(size):
			var bm := BoxMesh.new()
			bm.size = size
			shapes[size] = bm
		(groups[key] as SurfaceTool).append_from(shapes[size], 0, xf)
	for l: Array in _pending_looks:
		var lxf: Transform3D = l[1]
		var lkey := [l[2], Vector2i(floori(lxf.origin.x / CHUNK), floori(lxf.origin.z / CHUNK))]
		if not groups.has(lkey):
			var lst := SurfaceTool.new()
			lst.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[lkey] = lst
		var lmesh: Mesh = l[0]
		for s in lmesh.get_surface_count():
			(groups[lkey] as SurfaceTool).append_from(lmesh, s, lxf)
	_pending.clear()
	_pending_looks.clear()
	for key: Array in groups:
		var st: SurfaceTool = groups[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = key[0]
		_world.add_child(mi)


## A ramp whose top surface runs from `a` to `b` (both on the walking surface).
func ramp(a: Vector3, b: Vector3, width: float) -> void:
	var dir := b - a
	var fwd := dir.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	var center := (a + b) * 0.5 - up * 0.25
	_box(Transform3D(Basis(side, up, -fwd), center), Vector3(width, 0.5, dir.length()), RAMP)


## A square bar from `a` to `b` (centre line), e.g. an overhead beam to swing from.
func beam(a: Vector3, b: Vector3, thick := 1.0, mat: Material = null) -> void:
	var dir := b - a
	var fwd := dir.normalized()
	var ref := Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT
	var side := fwd.cross(ref).normalized()
	var up := side.cross(fwd).normalized()
	_box(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5), Vector3(thick, thick, dir.length()), mat if mat != null else hook_mat)


## A tall hook post standing on the floor (top is a small standable cap).
func post(x: float, z: float, h: float, w := 2.0, y0 := 0.0) -> void:
	block(x - w * 0.5, y0, z - w * 0.5, x + w * 0.5, h, z + w * 0.5, hook_mat)
	hook_points.append(Vector3(x, h, z))


## A lava field over these x/z rectangles, surface at `top` (a Liquid of the lava kind).
## Leave its rectangles out of your floor: it brings its own (so the navmesh leaves it out).
## Other damage or bounce than the lava file's: this field gets its own copy of the kind.
func lava(rects: Array[Rect2], damage := 12.0, bounce := 10.0, top := 0.0) -> Liquid:
	var pool := Liquid.new()
	pool.name = "Lava%d" % (liquids.size() + 1)
	pool.kind = Liquid.LAVA
	if damage != Liquid.LAVA.damage or bounce != Liquid.LAVA.bounce:
		pool.kind = Liquid.LAVA.duplicate()
		pool.kind.set_meta("from", Liquid.LAVA.resource_path)   # (still lava: LiquidKind.is_kind)
		pool.kind.damage = damage
		pool.kind.bounce = bounce
	pool.rects = rects
	pool.top = top
	pool.depth = 1.0
	add_child(pool)
	liquids.append(pool)
	return pool


## Is p over a liquid that hurts (lava; x/z)?
func in_lava(p: Vector3) -> bool:
	return liquids.any(func(l: Liquid) -> bool: return l.kind.hurts() and l.contains(p))


## Is p over any liquid (x/z)?
func in_liquid(p: Vector3) -> bool:
	return liquids.any(func(l: Liquid) -> bool: return l.contains(p))


## A slab (y0..y1) over `area` with rectangular holes left open (sewer holes, a pit, lava).
func slab(area: Rect2, y0: float, y1: float, holes: Array = [], mat: Material = FLOOR) -> void:
	for r: Rect2 in rects_minus(area, holes):
		block(r.position.x, y0, r.position.y, r.end.x, y1, r.end.y, mat)


## `area` with the holes cut out, as a few rectangles: cut into bands along z wherever a
## hole starts or ends, then each band into the stretches along x that no hole covers.
## Holes may overlap each other and stick out of the area.
static func rects_minus(area: Rect2, holes: Array) -> Array[Rect2]:
	var cuts: Array[float] = [area.position.y, area.end.y]
	for h: Rect2 in holes:
		for z: float in [h.position.y, h.end.y]:
			if z > area.position.y and z < area.end.y and not cuts.has(z):
				cuts.append(z)
	cuts.sort()
	var out: Array[Rect2] = []
	for i in cuts.size() - 1:
		var z0 := cuts[i]
		var z1 := cuts[i + 1]
		var spans: Array = []   # x ranges the holes cover in this band, merged
		for h: Rect2 in holes:
			var a := maxf(h.position.x, area.position.x)
			var b := minf(h.end.x, area.end.x)
			if h.position.y < z1 - 0.001 and h.end.y > z0 + 0.001 and b > a:
				spans.append([a, b])
		spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var x := area.position.x
		for s: Array in spans:
			if s[0] > x + 0.001:
				out.append(Rect2(x, z0, s[0] - x, z1 - z0))
			x = maxf(x, s[1])
		if x < area.end.x - 0.001:
			out.append(Rect2(x, z0, area.end.x - x, z1 - z0))
	return out


## Flat floor (top at y = 0) covering x/z in [-half, half].
func ground(half := 46.0) -> void:
	block(-half, -1, -half, half, 0, half, FLOOR)


## Four walls around a rectangle.
func box_walls(x0: float, z0: float, x1: float, z1: float, h: float, mat: Material = WALL) -> void:
	block(x0 - 1, 0, z0 - 1, x1 + 1, h, z0, mat)
	block(x0 - 1, 0, z1, x1 + 1, h, z1 + 1, mat)
	block(x0 - 1, 0, z0, x0, h, z1, mat)
	block(x1, 0, z0, x1 + 1, h, z1, mat)


## A ring of n straight wall pieces (radius r to the inner face), centred on c.
func wall_ring(c: Vector3, r: float, h: float, n := 8, thick := 1.0, mat: Material = WALL) -> void:
	var side := 2.0 * r * tan(PI / n) + thick
	for i in n:
		var a := TAU * i / n
		var out := Vector3(sin(a), 0, cos(a))
		var xf := Transform3D(Basis(Vector3.UP, a), c + out * (r + thick * 0.5) + Vector3.UP * h * 0.5)
		_box(xf, Vector3(side, h, thick), mat)


## Wall running along X at z0..z1, from x_from to x_to; holes = [[x_a, x_b, hole_top], ...].
func wall_x(z0: float, z1: float, x_from: float, x_to: float, h: float, holes: Array = [], mat: Material = WALL) -> void:
	var x := x_from
	for hole: Array in holes:
		if hole[0] > x:
			block(x, 0, z0, hole[0], h, z1, mat)
		if hole[2] < h:
			block(hole[0], hole[2], z0, hole[1], h, z1, mat)
		x = hole[1]
	if x < x_to:
		block(x, 0, z0, x_to, h, z1, mat)


## Wall running along Z at x0..x1, from z_from to z_to; holes = [[z_a, z_b, hole_top], ...].
func wall_z(x0: float, x1: float, z_from: float, z_to: float, h: float, holes: Array = [], mat: Material = WALL) -> void:
	var z := z_from
	for hole: Array in holes:
		if hole[0] > z:
			block(x0, 0, z, x1, h, hole[0], mat)
		if hole[2] < h:
			block(x0, hole[2], hole[0], x1, h, hole[1], mat)
		z = hole[1]
	if z < z_to:
		block(x0, 0, z, x1, h, z_to, mat)


# ---------------------------------------------------------------- navmesh

const NAV_CELL := 0.25        ## = the navigation map's default cell size
const NAV_RADIUS := 0.5       ## walkers this wide fit (local steering covers the rest)
const NAV_HEIGHT := 2.0
const NAV_CLIMB := 0.25       ## no climbing: a 0.8 m rim is a wall to walk round


## Bake the walkable floor from the level's solid geometry (boxes on layer 1).
func _bake_nav() -> void:
	var group := StringName("nav_src_%d" % get_instance_id())
	_world.add_to_group(group)
	var nm := _nav_mesh(group)
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Nav"
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	_bake_t0 = Time.get_ticks_usec()
	if not liquids.any(func(l: Liquid) -> bool: return l.keeps_walkers_out()):
		nav_region.bake_finished.connect(_on_nav_baked)
		nav_region.bake_navigation_mesh(true)
		return
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	_carve_deep(src)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if not is_inside_tree():
			return
		nav_region.navigation_mesh = nm
		NavigationServer3D.region_set_navigation_mesh(nav_region.get_rid(), nm)
		_on_nav_baked())


func _nav_mesh(group: StringName) -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = group
	nm.cell_size = NAV_CELL
	nm.cell_height = NAV_CELL
	nm.agent_radius = NAV_RADIUS
	nm.agent_height = NAV_HEIGHT
	nm.agent_max_climb = NAV_CLIMB
	nm.agent_max_slope = 40.0
	return nm


## Deep water: its area is cut out of the walkable floor (walkers go round the pool).
func _carve_deep(src: NavigationMeshSourceGeometryData3D) -> void:
	var inv := global_transform.affine_inverse()
	for l: Liquid in liquids:
		if not l.keeps_walkers_out():
			continue
		var rel := inv * l.global_transform
		for r: Rect2 in l.rects:
			var outline := PackedVector3Array()
			for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				outline.append(rel * Vector3(c.x, 0.0, c.y))
			var y0 := (rel * Vector3(0, l.top - l.depth - 0.5, 0)).y
			src.add_projected_obstruction(outline, y0, l.depth + 1.0, false)


# Walkers that lava (or another liquid you stand on) doesn't affect (FighterDef.unaffected_by)
# get their own paths that go across it: a second navmesh, on its own navigation layer, with
# those liquids' floors walkable. Made only when such a walker shows up in a level with such
# a liquid (no cost otherwise).

static var _nav_sets := {}   # "lava.tres,..." -> its navigation layer (one bit; 1 = the normal one)
var nav_extra := {}          ## navigation layer -> its NavigationRegion3D (tests)
var _extra_ready := {}       # navigation layer -> baked
var _extra_wait := {}        # navigation layer -> floors, waiting for the normal bake


## The navigation layers walker `n` paths on: 1 (round lava, like everyone), or its own
## layer when its data says a liquid you stand on doesn't affect it and its level has one.
static func nav_layers_for(n: Node) -> int:
	var lvls := {}
	var files := PackedStringArray()
	for l: Liquid in Liquid.all():
		if l.is_inside_tree() and l.floor_body != null and Liquid.unaffected(n, l.kind):
			var g := _level_of(l)
			if g != null and g.nav_region != null:
				lvls[g] = true
				var f: String = l.kind.resource_path if l.kind.resource_path != "" else str(l.kind.get_meta("from", l.kind.title))
				if not files.has(f):
					files.append(f)
	if lvls.is_empty():
		return 1
	files.sort()
	var key := ",".join(files)
	if not _nav_sets.has(key):
		if _nav_sets.size() >= 30:
			return 1
		_nav_sets[key] = 1 << (_nav_sets.size() + 1)
	var bit: int = _nav_sets[key]
	for g: Greybox in lvls:
		g._want_nav_set(bit, n)
	return bit


static func _level_of(n: Node) -> Greybox:
	var p := n.get_parent()
	while p != null and not (p is Greybox):
		p = p.get_parent()
	return p as Greybox


func _want_nav_set(bit: int, walker: Node) -> void:
	if nav_extra.has(bit):
		return
	var region := NavigationRegion3D.new()
	region.name = "NavAcross%d" % bit
	region.navigation_layers = bit
	add_child(region)
	nav_extra[bit] = region
	for j: NavigationLink3D in jump_links:
		j.navigation_layers |= bit
	var floors: Array[StaticBody3D] = []
	for l: Liquid in liquids:
		if l.floor_body != null and Liquid.unaffected(walker, l.kind):
			floors.append(l.floor_body)
	if nav_ready:
		_bake_extra(bit, floors)
	else:
		_extra_wait[bit] = floors   # (baked once the normal one is: _on_nav_baked)


func _bake_extra(bit: int, floors: Array[StaticBody3D]) -> void:
	if _extra_ready.has(bit) or not is_inside_tree():
		return
	_extra_ready[bit] = false
	var group := StringName("nav_src_%d_%d" % [get_instance_id(), bit])
	_world.add_to_group(group)
	for fb: StaticBody3D in floors:
		if is_instance_valid(fb):
			fb.add_to_group(group)
	var nm := _nav_mesh(group)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	_carve_deep(src)
	var region: NavigationRegion3D = nav_extra[bit]
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if not is_instance_valid(region) or not region.is_inside_tree():
			return
		region.navigation_mesh = nm
		NavigationServer3D.region_set_navigation_mesh(region.get_rid(), nm)
		_extra_ready[bit] = true)


## A jump between two floors at different heights (both points on walkable floor, ~1.5 m
## in from any edge or wall), usable both ways. Walkers that can jump (the charger) take
## it when it's on their way; the rest walk round. Only for levels with wants_nav.
func jump_link(a: Vector3, b: Vector3) -> NavigationLink3D:
	var link := NavigationLink3D.new()
	link.start_position = a
	link.end_position = b
	link.bidirectional = true
	add_child(link)
	jump_links.append(link)
	return link


func _on_nav_baked() -> void:
	nav_ready = true
	_make_sure_in_map()
	for bit: int in _extra_wait.keys():
		_bake_extra(bit, _extra_wait[bit])
	_extra_wait.clear()
	nav_bake_ms = (Time.get_ticks_usec() - _bake_t0) / 1000.0
	Telemetry.log_event("nav_baked", {"ms": snappedf(nav_bake_ms, 0.1), "polys": nav_region.navigation_mesh.get_polygon_count()})


## After a bake the navigation server sometimes never takes the new mesh into the map (the
## map stays empty: no paths anywhere, and nothing says so). Check a baked spot is findable;
## if it isn't after a moment, hand the mesh over again (a few tries, a quarter second apart).
func _make_sure_in_map() -> void:
	var nm := nav_region.navigation_mesh
	if nm == null or nm.get_polygon_count() == 0:
		return
	var spot: Vector3 = nav_region.global_transform * nm.get_vertices()[nm.get_polygon(0)[0]]
	var map := nav_region.get_navigation_map()
	for attempt in 12:
		await get_tree().create_timer(0.25, true, true, true).timeout
		if not is_inside_tree() or nav_region.navigation_mesh != nm:
			return
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			continue   # the map hasn't had its first update yet
		if NavigationServer3D.map_get_closest_point(map, spot).distance_to(spot) < 0.5:
			return
		NavigationServer3D.region_set_navigation_mesh(nav_region.get_rid(), nm)
	push_warning("Greybox: the navmesh never reached the navigation map (paths are off)")
