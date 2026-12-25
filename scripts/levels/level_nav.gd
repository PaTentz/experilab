class_name LevelNav
extends NavigationRegion3D
## The map of where enemies can walk in a level: every floor wide enough for them, baked from the
## level's solid shapes as it starts, on a thread (until it's ready they walk straight at you).
## A Level with wants_nav on makes its own ("Nav" under it). WalkMover's paths (NavPath) use it.
##
## Someone lava can't hurt (FighterDef.unaffected_by) may walk across it: they get a second map on
## its own navigation layer, with that liquid's floor in it. Made only when such a walker shows up
## in a level with such a liquid.
##
## One much taller than the others (TallMover.needs_room) gets one too, with only the floor that has that much room over it: it goes round a
## low gate. That is a navigation map of its own, made when the first one like that shows up (NavPath.own_map).
##
## Something stands in somebody's way that isn't on the map (a crate, a gate that came down): a copy of it, cut along that thing (NavCut), for
## everybody who ran into it, until nobody needs it any more.

const CELL := 0.25        ## = the navigation map's default cell size
const CLIMB := 0.25       ## no climbing: a 0.8 m rim is a wall to walk round
const MAX_SLOPE := 40.0   ## degrees
const MOST_LAYERS := 30   ## (a navigation layer is one bit of 32: 1 = everyone's)
const CUT_KEPT := 10.0    ## a copy that's cut along something is thrown away when nobody asked for it this long (seconds)
const TALL_RADIUS := 1.75 ## a tall one keeps at least this far from walls and edges, and from what hangs too low for it (metres)

var baked := false        ## it's ready: enemies path on it
var bake_ms := 0.0        ## how long that took (start to ready)
var across := {}          ## navigation layer -> its NavigationRegion3D: the maps that cross a liquid
var across_baked := {}    ## navigation layer -> that map is ready
var _across_wait := {}    # navigation layer -> its liquids' floors, waiting for the normal map
var _level: Level
var _t0 := 0
var _instead: NavigationMesh   # use() asked for this one before the level's own was baked
var _tall := {}                # metres of room -> [its navigation map, its region, the mesh in it]

var _cuts: Array[NavCut] = []

var changes := false      ## its place changes (ArenaLayouts): that bakes the tall ones' maps too, for each way it can stand

static var _layer_of := {}   # the liquids it crosses ("lava.tres,...") -> its navigation layer


## Bake the walkable floor of `level` (its parent) from its solid shapes.
func bake(level: Level) -> void:
	_level = level
	var nm := _new_mesh(1, [])
	navigation_mesh = nm
	_t0 = Time.get_ticks_usec()
	if not level.liquids.any(func(l: Liquid) -> bool: return l.keeps_walkers_out()):
		bake_finished.connect(_on_baked)
		bake_navigation_mesh(true)
		return
	_bake_with_holes(nm, func() -> void:
		if not is_inside_tree():
			return
		navigation_mesh = nm
		NavigationServer3D.region_set_navigation_mesh(get_rid(), nm)
		_on_baked())


## The same floor with `more` standing on it, baked on a thread; then `done` gets it, for use(). It only looks at `more` now: take it
## away right after. For a place whose parts change (ArenaLayouts): one for each way it can stand. (Liquids aren't cut out of it.) `room`: for
## the ones that need that many metres over them (0: for everybody else).
func plan_with(more: StaticBody3D, done: Callable, room := 0.0) -> void:
	var nm := _new_mesh(1, [more], room)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _level)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, done.bind(nm))


## Enemies walk by this one from now on (plan_with).
func use(nm: NavigationMesh) -> void:
	if not baked:   # (the level's own, still baking, would take its place as it's done)
		_instead = nm
		return
	navigation_mesh = nm
	NavigationServer3D.region_set_navigation_mesh(get_rid(), nm)
	_make_sure_in_map(nm, get_rid(), get_navigation_map())


# ---------------------------------------------------------------- the tall ones

## The navigation map `walker` paths on when it needs that many metres of room over the floor. Empty until it's baked; invalid: its place has none.
static func map_with_room(walker: Node3D, room: float) -> RID:
	for l: Level in walker.get_tree().get_nodes_in_group("level"):
		if l.nav != null and l.bounds().grow(1.0).has_point(walker.global_position):
			return l.nav._map_with_room(room)
	return RID()


func _map_with_room(room: float) -> RID:
	if not _tall.has(room):
		var map := NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(map, CELL)
		NavigationServer3D.map_set_cell_height(map, CELL)
		NavigationServer3D.map_set_active(map, true)
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_transform(region, global_transform)
		NavigationServer3D.region_set_map(region, map)
		_tall[room] = [map, region, null]
		if not changes:
			var nm := _new_mesh(1, [], room)
			_bake_with_holes(nm, func() -> void: use_with_room(nm, room))
	return _tall[room][0]


## How much room the tall ones here need (metres): one map for each.
func rooms_asked() -> Array:
	return _tall.keys()


## The mesh the ones that need that much room walk by now (null: none yet).
func with_room(room: float) -> NavigationMesh:
	return _tall[room][2]


## They walk by this one from now on (plan_with).
func use_with_room(nm: NavigationMesh, room: float) -> void:
	if not is_inside_tree():
		return
	_tall[room][2] = nm
	NavigationServer3D.region_set_navigation_mesh(_tall[room][1], nm)
	_make_sure_in_map(nm, _tall[room][1], _tall[room][0])


# ---------------------------------------------------------------- round something that isn't on the map

## The navigation map for `walker`, who knows that something stands along each of `lines` ([one end, the other end]): like its own (`tall`, or the one of
## that navigation layer), cut along them. Invalid: its place has none, or it isn't made yet (ask again).
static func map_without(walker: Node3D, lines: Array, tall: RID, layer: int) -> RID:
	for l: Level in walker.get_tree().get_nodes_in_group("level"):
		if l.nav != null and l.bounds().grow(1.0).has_point(walker.global_position):
			return l.nav._map_without(lines, l.nav._mesh_of(tall, layer))
	return RID()


func _mesh_of(tall: RID, layer: int) -> NavigationMesh:
	if tall.is_valid():
		for t: Array in _tall.values():
			if t[0] == tall:
				return t[2]
		return null
	return across[layer].navigation_mesh if across.has(layer) else navigation_mesh


func _map_without(lines: Array, mesh: NavigationMesh) -> RID:
	if mesh == null:
		return RID()
	var now := Engine.get_physics_frames()
	var here := global_transform.affine_inverse()
	lines = lines.map(func(line: Array) -> Array: return [here * (line[0] as Vector3), here * (line[1] as Vector3)])
	var cut: NavCut
	for c: NavCut in _cuts:
		if c.mesh == mesh and _same_lines(c.lines, lines):
			cut = c
	if cut == null:
		for c: NavCut in _cuts.duplicate():
			if now - c.asked > CUT_KEPT * Engine.physics_ticks_per_second:
				_throw_away(c)
		cut = NavCut.new()
		cut.mesh = mesh
		cut.lines = lines
		cut.task = WorkerThreadPool.add_task(cut.make)
		_cuts.append(cut)
	cut.asked = now
	if cut.task >= 0:
		if not WorkerThreadPool.is_task_completed(cut.task):
			return RID()
		WorkerThreadPool.wait_for_task_completion(cut.task)
		cut.task = -1
		cut.map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(cut.map, NavCut.CELL)
		NavigationServer3D.map_set_cell_height(cut.map, NavCut.CELL)
		NavigationServer3D.map_set_active(cut.map, true)
		cut.region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_navigation_layers(cut.region, 0xFFFFFFFF)
		NavigationServer3D.region_set_transform(cut.region, global_transform)
		NavigationServer3D.region_set_map(cut.region, cut.map)
		NavigationServer3D.region_set_navigation_mesh(cut.region, cut.made)
	return cut.map


static func _same_lines(some: Array, others: Array) -> bool:
	if some.size() != others.size():
		return false
	for i in some.size():
		var a: Array = some[i]
		var b: Array = others[i]
		if (a[0].distance_to(b[0]) > 0.4 or a[1].distance_to(b[1]) > 0.4) and (a[0].distance_to(b[1]) > 0.4 or a[1].distance_to(b[0]) > 0.4):
			return false
	return true


func _throw_away(cut: NavCut) -> void:
	_cuts.erase(cut)
	if cut.task >= 0:
		WorkerThreadPool.wait_for_task_completion(cut.task)
	if cut.map.is_valid():
		NavigationServer3D.free_rid(cut.region)
		NavigationServer3D.free_rid(cut.map)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for c: NavCut in _cuts.duplicate():
			_throw_away(c)
		for t: Array in _tall.values():
			NavigationServer3D.free_rid(t[1])
			NavigationServer3D.free_rid(t[0])


# ---------------------------------------------------------------- baking

## An empty mesh with the level's settings, to be baked from its solid shapes and `floors`
## (they go in a group: that's how Godot finds what to bake from). `room`: with that many metres over it (0: as the level says).
func _new_mesh(layer: int, floors: Array[StaticBody3D], room := 0.0) -> NavigationMesh:
	var group := StringName("nav_src_%d_%d" % [get_instance_id(), layer])
	_level.solid_body().add_to_group(group)
	for f: StaticBody3D in floors:
		if is_instance_valid(f):
			f.add_to_group(group)
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Layers.SOLID
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = group
	nm.cell_size = CELL
	nm.cell_height = CELL
	nm.agent_radius = _level.nav_radius if room <= 0.0 else maxf(_level.nav_radius, TALL_RADIUS)
	nm.agent_height = maxf(_level.nav_height, room)
	nm.agent_max_climb = CLIMB
	nm.agent_max_slope = MAX_SLOPE
	return nm


## Bakes `nm` on a thread with the deep water cut out of it (walkers go round a pool), then calls `done`.
func _bake_with_holes(nm: NavigationMesh, done: Callable) -> void:
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _level)
	var inv := _level.global_transform.affine_inverse()
	for l: Liquid in _level.liquids:
		if not l.keeps_walkers_out():
			continue
		var rel := inv * l.global_transform
		for r: Rect2 in l.rects:
			var outline := PackedVector3Array()
			for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				outline.append(rel * Vector3(c.x, 0.0, c.y))
			var y0 := (rel * Vector3(0, l.top - l.depth - 0.5, 0)).y
			src.add_projected_obstruction(outline, y0, l.depth + 1.0, false)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, done)


func _on_baked() -> void:
	if not is_inside_tree():   # (its place went while it baked: FightArena.turn_into)
		return
	baked = true
	if _instead != null:
		use(_instead)
	else:
		_make_sure_in_map(navigation_mesh, get_rid(), get_navigation_map())
	for layer: int in _across_wait:
		_bake_across(layer, _across_wait[layer])
	_across_wait.clear()
	bake_ms = (Time.get_ticks_usec() - _t0) / 1000.0
	Telemetry.log_event("nav_baked", {"ms": snappedf(bake_ms, 0.1), "polys": navigation_mesh.get_polygon_count()})


## After a bake the navigation server sometimes never takes the new mesh into the map (the
## map stays empty: no paths anywhere, and nothing says so). Check a baked spot is findable;
## if it isn't after a moment, hand the mesh over again (a few tries, a quarter second apart).
func _make_sure_in_map(nm: NavigationMesh, region: RID, map: RID) -> void:
	if nm == null or nm.get_polygon_count() == 0:
		return
	var spot: Vector3 = global_transform * nm.get_vertices()[nm.get_polygon(0)[0]]
	for attempt in 12:
		await get_tree().create_timer(0.25, true, true, true).timeout
		if not is_inside_tree() or (navigation_mesh != nm and not _tall.values().any(func(t: Array) -> bool: return t[2] == nm)):
			return
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			continue   # the map hasn't had its first update yet
		if NavigationServer3D.map_get_closest_point(map, spot).distance_to(spot) < 0.5:
			return
		NavigationServer3D.region_set_navigation_mesh(region, nm)
	push_warning("LevelNav: the navmesh never reached the navigation map (paths are off)")


# ---------------------------------------------------------------- across a liquid

## The navigation layer `walker` paths on: 1 (round lava, like everyone), or the layer of the map
## that crosses the liquids its data says don't affect it, where its level has such a liquid.
static func layers_for(walker: Node) -> int:
	var maps := {}
	var files := PackedStringArray()
	for l: Liquid in Liquid.all():
		if l.is_inside_tree() and l.floor_body != null and Liquid.unaffected(walker, l.kind):
			var level := Level.of(l)
			if level != null and level.nav != null:
				maps[level.nav] = true
				var f: String = l.kind.resource_path if l.kind.resource_path != "" else str(l.kind.get_meta("from", l.kind.title))
				if not files.has(f):
					files.append(f)
	if maps.is_empty():
		return 1
	files.sort()
	var key := ",".join(files)
	if not _layer_of.has(key):
		if _layer_of.size() >= MOST_LAYERS:
			return 1
		_layer_of[key] = 1 << (_layer_of.size() + 1)
	var layer: int = _layer_of[key]
	for nav: LevelNav in maps:
		nav._want_across(layer, walker)
	return layer


func _want_across(layer: int, walker: Node) -> void:
	if across.has(layer):
		return
	var region := NavigationRegion3D.new()
	region.name = "Across%d" % layer
	region.navigation_layers = layer
	add_child(region)
	across[layer] = region
	for j: NavigationLink3D in _level.jump_links:
		j.navigation_layers |= layer
	var floors: Array[StaticBody3D] = []
	for l: Liquid in _level.liquids:
		if l.floor_body != null and Liquid.unaffected(walker, l.kind):
			floors.append(l.floor_body)
	if baked:
		_bake_across(layer, floors)
	else:
		_across_wait[layer] = floors


func _bake_across(layer: int, floors: Array[StaticBody3D]) -> void:
	if across_baked.has(layer) or not is_inside_tree():
		return
	across_baked[layer] = false
	var nm := _new_mesh(layer, floors)
	var region: NavigationRegion3D = across[layer]
	_bake_with_holes(nm, func() -> void:
		if not is_instance_valid(region) or not region.is_inside_tree():
			return
		region.navigation_mesh = nm
		NavigationServer3D.region_set_navigation_mesh(region.get_rid(), nm)
		across_baked[layer] = true)
