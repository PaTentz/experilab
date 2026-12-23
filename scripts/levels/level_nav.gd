class_name LevelNav
extends NavigationRegion3D
## The map of where enemies can walk in a level: every floor wide enough for them, baked from the
## level's solid shapes as it starts, on a thread (until it's ready they walk straight at you).
## A Level with wants_nav on makes its own ("Nav" under it). WalkMover's paths (NavPath) use it.
##
## Someone lava can't hurt (FighterDef.unaffected_by) may walk across it: they get a second map on
## its own navigation layer, with that liquid's floor in it. Made only when such a walker shows up
## in a level with such a liquid.

const CELL := 0.25        ## = the navigation map's default cell size
const CLIMB := 0.25       ## no climbing: a 0.8 m rim is a wall to walk round
const MAX_SLOPE := 40.0   ## degrees
const MOST_LAYERS := 30   ## (a navigation layer is one bit of 32: 1 = everyone's)

var baked := false        ## it's ready: enemies path on it
var bake_ms := 0.0        ## how long that took (start to ready)
var across := {}          ## navigation layer -> its NavigationRegion3D: the maps that cross a liquid
var across_baked := {}    ## navigation layer -> that map is ready
var _across_wait := {}    # navigation layer -> its liquids' floors, waiting for the normal map
var _level: Level
var _t0 := 0
var _instead: NavigationMesh   # use() asked for this one before the level's own was baked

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
## away right after. For a place whose parts change (ArenaLayouts): one for each way it can stand. (Liquids aren't cut out of it.)
func plan_with(more: StaticBody3D, done: Callable) -> void:
	var nm := _new_mesh(1, [more])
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
	_make_sure_in_map()


## An empty mesh with the level's settings, to be baked from its solid shapes and `floors`
## (they go in a group: that's how Godot finds what to bake from).
func _new_mesh(layer: int, floors: Array[StaticBody3D]) -> NavigationMesh:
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
	nm.agent_radius = _level.nav_radius
	nm.agent_height = _level.nav_height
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
		_make_sure_in_map()
	for layer: int in _across_wait:
		_bake_across(layer, _across_wait[layer])
	_across_wait.clear()
	bake_ms = (Time.get_ticks_usec() - _t0) / 1000.0
	Telemetry.log_event("nav_baked", {"ms": snappedf(bake_ms, 0.1), "polys": navigation_mesh.get_polygon_count()})


## After a bake the navigation server sometimes never takes the new mesh into the map (the
## map stays empty: no paths anywhere, and nothing says so). Check a baked spot is findable;
## if it isn't after a moment, hand the mesh over again (a few tries, a quarter second apart).
func _make_sure_in_map() -> void:
	var nm := navigation_mesh
	if nm == null or nm.get_polygon_count() == 0:
		return
	var spot: Vector3 = global_transform * nm.get_vertices()[nm.get_polygon(0)[0]]
	var map := get_navigation_map()
	for attempt in 12:
		await get_tree().create_timer(0.25, true, true, true).timeout
		if not is_inside_tree() or navigation_mesh != nm:
			return
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			continue   # the map hasn't had its first update yet
		if NavigationServer3D.map_get_closest_point(map, spot).distance_to(spot) < 0.5:
			return
		NavigationServer3D.region_set_navigation_mesh(get_rid(), nm)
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
