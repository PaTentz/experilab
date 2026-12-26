extends "res://tests/helpers/suite.gd"
## Building levels in the editor: the yellow warnings for parts that would do nothing in the game,
## what every part says it's for, and the level to start from (docs/build_a_level.md).

const LK := "res://scenes/level_kit/"
const LK_AT := Vector3(0, 700, 0)   # (out of the way of the scene's own level)
const LK_ROOMS := ["res://scenes/levels", "res://scenes/levels/vertigo", "res://scenes/levels/_template", "res://scenes/enemies/rooms", "res://tests/levels"]
const LK_NOT_OPENED := {   ## levels the editor check (tests/editor_check.tscn) leaves out: why
	"blade_fall.tscn": "drawn by its own script, in the game only",
	"practice_box.tscn": "no level kit in it",
}


func sections() -> Array:
	return [
		section("levelkit", "The warnings a level part shows in the editor, and the level to start from", func() -> void: await _level_kit_checks()),
	]


# The Scene dock's warnings for a part, as one text ("" = fine).
func _lk_says(part) -> String:
	return " ".join(part._get_configuration_warnings())


func _lk(scene: String):
	return load(LK + scene + ".tscn").instantiate()


# A level with these parts placed in it, as the editor has it: not running, each owned by the level.
func _lk_level(parts: Array, script := "level"):
	var lvl = load("res://scripts/levels/%s.gd" % script).new()
	lvl.wants_nav = true
	for p in parts:
		lvl.add_child(p)
		p.owner = lvl
	return lvl


# A part with `wrong` set says `why`, and nothing any more once `right` is set.
func _lk_case(scene: String, wrong: Dictionary, why: String, right: Dictionary, beside: Array = [], script := "level") -> String:
	var part = _lk(scene)
	var lvl = _lk_level([part] + beside, script)
	for k: String in wrong:
		part.set(k, wrong[k])
	var bad := _lk_says(part)
	for k: String in right:
		part.set(k, right[k])
	var good := _lk_says(part)
	lvl.free()
	return "" if bad.contains(why) and good == "" else "%s %s: \"%s\" then \"%s\"" % [scene, wrong, bad, good]


func _level_kit_checks() -> void:
	_lk_warning_checks()
	_lk_real_level_checks()
	_lk_list_checks()
	_lk_join_checks()
	await _lk_template_checks()


# A level joins its pieces by itself: Godot's own way reads each one back from the graphics card (0.2 s of the frame VERTIGO is built in).
func _lk_join_checks() -> void:
	var tall := CylinderMesh.new()
	tall.height = 3.0
	var cone_look := CylinderMesh.new()
	cone_look.top_radius = 0.0
	cone_look.radial_segments = 6
	cone_look.cap_bottom = false
	var carved: Mesh = load("res://assets/models/park/rocks_stone.res")
	var turned := Transform3D(Basis(Vector3(1, 2, 3).normalized(), 0.7), Vector3(4, 5, 6))
	var many := {   # what's joined: [shape, where] each
		"boxes": [[Piece.box_mesh(Vector3(1, 2, 3)), Transform3D()], [Piece.box_mesh(Vector3(9, 0.2, 0.5)), turned], [Piece.box_mesh(Vector3.ONE), Transform3D(Basis.from_scale(Vector3.ONE / 40.0), Vector3.UP)]],
		"a box, a pillar, a cone": [[Piece.box_mesh(Vector3(1, 2, 3)), turned], [tall, turned], [cone_look, Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3.RIGHT)], [tall, Transform3D()]],
		"a pillar, a carved stone": [[tall, Transform3D()], [carved, turned]],
	}
	var off := []
	for k: String in many:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ours := MeshJoin.new()
		for e: Array in many[k]:
			t.append_from(e[0], 0, e[1])
			ours.add(e[0], e[1])
		var a := t.commit().surface_get_arrays(0)
		var b := ours.commit().surface_get_arrays(0)
		for i in Mesh.ARRAY_MAX:
			var same: bool = a[i] == b[i] if a[i] == null or b[i] == null or i == Mesh.ARRAY_INDEX else a[i].size() == b[i].size() and range(a[i].size()).all(func(n: int) -> bool: return is_equal_approx(a[i][n], b[i][n]) if a[i][n] is float else a[i][n].is_equal_approx(b[i][n]))
			if not same:
				off.append([k, i])
	_check("level kit: what a level joins (boxes turned and stretched, a pillar, a carved stone) is the same mesh Godot's SurfaceTool makes of it", off.is_empty() and MeshJoin.new().commit().get_surface_count() == 0, off)
	# What you stand on: a faceted cylinder's own corners.
	var cone := CylinderPiece.new()
	cone.sides = 8
	cone.radius = 2.0
	cone.height = 3.0
	cone.top_radius = 0.0
	var tip: PackedVector3Array = cone.shapes()[0]["shape"].points
	cone.top_radius = 1.0
	var both: PackedVector3Array = cone.shapes()[0]["shape"].points
	var looks: PackedVector3Array = (cone.shapes()[0]["mesh"] as CylinderMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	cone.free()
	_check("level kit: a pillar with few sides is as solid as it looks: its corners are the ones you see, a cone's tip is one point",
		tip.size() == 9 and both.size() == 16 and Array(both).all(func(v: Vector3) -> bool: return Array(looks).any(func(w: Vector3) -> bool: return v.distance_to(w) < 0.001)), [tip.size(), both.size()])
	# A hill you come back to: the same ground, not worked out again. Another one is another.
	var hills: Array = []
	for high: float in [5.0, 5.0, 7.0]:
		var h := HillPiece.new()
		h.size = Vector2(12, 10)
		h.height = high
		var way := Path3D.new()
		way.curve = Curve3D.new()
		way.curve.add_point(Vector3(-7, 0, 0))
		way.curve.add_point(Vector3(0, 0, 0))
		h.add_child(way)
		hills.append(h)
	var fresh: PackedFloat32Array = hills[0]._make_land().high
	var kept: bool = hills[0].shapes()[0]["mesh"] == hills[1].shapes()[0]["mesh"] and hills[0].land() != hills[1].land() and hills[1].land().high == fresh
	var other: bool = hills[2].shapes()[0]["mesh"] != hills[0].shapes()[0]["mesh"] and hills[2].land().high != fresh
	hills[1].height = 7.0
	var anew: bool = hills[1].land().high == hills[2].land().high
	hills[1].get_child(0).curve.add_point(Vector3(3, 0, 3))
	hills[1].land()
	hills[1]._land = null
	var moved: bool = hills[1].land().high != hills[2].land().high
	for h: Node in hills:
		h.free()
	_check("level kit: a hill keeps what it worked out by its numbers: the same one again is there at once, another height or another path makes another", kept and other and anew and moved, [kept, other, anew, moved])


func _lk_warning_checks() -> void:
	var wrong: Array = []
	var sender := func(word: String) -> Array:
		var z = _lk("zones/event_zone")
		z.event = word
		return [z]
	var hearer := func(word: String) -> Array:
		var m = _lk("hazards/moving_platform")
		m.start = 2
		m.event = word
		return [m]
	var box := func() -> Array: return [_lk("pieces/box")]
	wrong.append(_lk_case("pieces/box", {"scale": Vector3(2, 1, 1)}, "It's scaled", {"scale": Vector3.ONE}))
	wrong.append(_lk_case("pieces/box", {"carves": true}, "under a Whole", {"carves": false}))
	wrong.append(_lk_case("pieces/box", {"solid": false, "drawn": false}, "Neither solid nor drawn", {"drawn": true}))
	wrong.append(_lk_case("hazards/moving_platform", {"offset": Vector3.ZERO}, "slides nowhere", {"offset": Vector3.UP}))
	wrong.append(_lk_case("hazards/moving_platform", {"kind": 3}, "no path", {"points": [Vector3.UP] as Array[Vector3]}))
	wrong.append(_lk_case("hazards/moving_platform", {"start": 2}, "has no word", {"event": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("hazards/moving_platform", {"start": 2, "event": "rokcs"}, "sends the event \"rokcs\"", {"event": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("hazards/laser", {"trigger": 4}, "has no word", {"event": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("hazards/laser", {"trigger": 4, "event": "rokcs"}, "sends the event", {"trigger": 0}))
	wrong.append(_lk_case("zones/updraft", {"starts_with": "rokcs"}, "sends the event", {"starts_with": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("zones/updraft", {"out_for": 2.0}, "both numbers", {"in_for": 1.0}))
	wrong.append(_lk_case("props/torn_skin", {}, "sends the event \"fight_won\"", {"tears_with": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("props/iron_gate", {}, "has no word", {"event": "rocks"}, sender.call("rocks")))
	wrong.append(_lk_case("zones/event_zone", {}, "no word to send", {"event": "rocks"}, hearer.call("rocks")))
	wrong.append(_lk_case("zones/event_zone", {"event": "rokcs"}, "waits for the event \"rokcs\"", {"event": "rocks"}, hearer.call("rocks")))
	wrong.append(_lk_case("enemies/encounter", {"wins_with": "rokcs"}, "waits for the event", {"wins_with": "rocks"}, hearer.call("rocks")))
	wrong.append(_lk_case("enemies/encounter", {"lives_from": "rokcs"}, "sends the event", {"lives_from": ""}))
	var one = load("res://scripts/levels/enemies/pack_entry.gd").new()
	wrong.append(_lk_case("enemies/enemy_group", {}, "No enemies in it", {}))   # (its other half: below)
	wrong[-1] = "" if (wrong[-1] as String).contains("No enemies in it") else "enemy_group, empty: " + wrong[-1]
	var with_one: Array = [load("res://scripts/levels/enemies/pack_entry.gd").new()]
	with_one[0].fighter = load("res://scenes/enemies/witness.tscn")
	var good_pack := Array(with_one, TYPE_OBJECT, "Resource", load("res://scripts/levels/enemies/pack_entry.gd"))
	var bad_pack := Array(with_one + [one], TYPE_OBJECT, "Resource", load("res://scripts/levels/enemies/pack_entry.gd"))
	wrong.append(_lk_case("enemies/enemy_group", {"pack": bad_pack}, "has no Fighter", {"pack": good_pack}))
	wrong.append(_lk_case("enemies/enemy_group", {"pack": good_pack, "trigger": 2}, "Nobody calls it", {"trigger": 0}))
	wrong.append(_lk_case("enemies/enemy_spot", {}, "No enemy comes here", {"owner": null}))
	wrong.append(_lk_case("gameplay/boss_door", {"mode_key": "nobody"}, "no fight called \"nobody\"", {"mode_key": "blade"}, [], "hub_level"))
	wrong.append(_lk_case("gameplay/boss_door", {}, "leads nowhere", {"sealed": true}, [], "hub_level"))
	wrong.append(_lk_case("gameplay/boss_door", {"mode_key": "blade"}, "Only a hub's doors", {"mode_key": ""}))
	wrong.append(_lk_case("zones/way_through", {"to": "nowhere", "out_of": "Hole"}, "no place called \"nowhere\"", {"to": "throat"}))
	wrong.append(_lk_case("zones/way_through", {"to": "throat"}, "Out Of", {"out_of": "Hole"}))
	wrong.append(_lk_case("zones/sky_zone", {"sky": null}, "no sky", {"sky": load("res://resources/skies/pit.tres")}))
	wrong.append(_lk_case("zones/music_zone", {"track": null, "loudness": 1.0}, "Nothing changes", {"loudness": 0.3}))
	wrong.append(_lk_case("liquids/water", {"rects": [] as Array[Rect2]}, "no area", {"rects": [Rect2(0, 0, 4, 4)] as Array[Rect2]}))
	wrong.append(_lk_case("liquids/water", {"scale": Vector3(2, 1, 1)}, "scaled or tilted", {"scale": Vector3.ONE}))
	wrong.append(_lk_case("props/scatter_hole", {}, "under a Scatter", {"owner": null}))
	# Two of what there's one of per level: the second says so, and only that one.
	for scene: String in ["gameplay/player_start", "zones/fall_line"]:
		var a = _lk(scene)
		var b = _lk(scene)
		var lvl = _lk_level([a, b])
		if _lk_says(a) != "" or not _lk_says(b).contains("already"):
			wrong.append("%s twice: \"%s\" / \"%s\"" % [scene, _lk_says(a), _lk_says(b)])
		lvl.free()
	# What only shows with something above or under it.
	var group = _lk("enemies/enemy_group")
	group.pack = good_pack
	var no_paths = _lk_level([group])
	no_paths.wants_nav = false
	if not _lk_says(group).contains("Wants Nav"):
		wrong.append("a group in a level without paths: " + _lk_says(group))
	no_paths.free()
	var bigger := Node3D.new()
	bigger.name = "Bigger"
	bigger.scale = Vector3.ONE * 2.0
	var in_it = _lk("pieces/box")
	bigger.add_child(in_it)
	var scaled_above = _lk_level([bigger])
	if not _lk_says(in_it).contains("Bigger, above it"):
		wrong.append("a piece under something scaled: " + _lk_says(in_it))
	scaled_above.free()
	var fight = _lk("enemies/encounter")
	var place = _lk_level([fight])
	fight.get_child(0).trigger = 0
	var own_way: String = _lk_says(fight)
	fight.get_child(0).free()
	if not own_way.contains("comes on its own") or not _lk_says(fight).contains("No fight here"):
		wrong.append("an encounter's groups: \"%s\" / \"%s\"" % [own_way, _lk_says(fight)])
	place.free()
	var mover = load("res://scripts/levels/hazards/level_mover.gd").new()
	var melted = load("res://scripts/levels/whole/whole.gd").new()
	var cover = load("res://scripts/levels/city/city_cover.gd").new()
	var bare = _lk_level([mover, melted, cover])
	if not _lk_says(mover).contains("Nothing moves with it") or not _lk_says(melted).contains("Nothing to melt"):
		wrong.append("an empty mover, an empty Whole: \"%s\" / \"%s\"" % [_lk_says(mover), _lk_says(melted)])
	melted.add_child(box.call()[0])
	if not _lk_says(melted).contains("never baked"):
		wrong.append("a Whole that was never baked: " + _lk_says(melted))
	if not _lk_says(cover).contains("no material") or not _lk_says(cover).contains("under a CityLook"):
		wrong.append("a cover on its own: " + _lk_says(cover))
	bare.free()
	wrong = wrong.filter(func(w: String) -> bool: return w != "")
	_check("level kit: a part that would do nothing in the game says so in the Scene dock (a wrong event word, a scaled piece, a group without enemies, a door to nowhere...), and stops once it's right",
		wrong.is_empty(), wrong)


# What's placed in the game's own levels gives no warning: else they'd be yellow for nothing, and nobody reads them.
func _lk_real_level_checks() -> void:
	var said: Array = []
	var looked := 0
	var ends: Array = []
	for scene: String in ["res://scenes/levels/throat.tscn", "res://scenes/levels/vertigo/vertigo.tscn", "res://scenes/levels/weapon_range.tscn",
			"res://scenes/enemies/rooms/pit.tscn", "res://scenes/enemies/rooms/chapel.tscn", "res://scenes/enemies/rooms/round_room.tscn", "res://scenes/levels/_template/template.tscn",
			"res://scenes/enemies/rooms/endless_hall.tscn", "res://scenes/enemies/rooms/endless/crossing.tscn", "res://scenes/enemies/rooms/endless/staircase.tscn", "res://scenes/enemies/rooms/endless/two_walls.tscn"]:
		var lvl = load(scene).instantiate()
		for n: Node in lvl.find_children("*", "Node3D", true, false):
			if n.get_script() == null or not n.has_method("_get_configuration_warnings"):
				continue
			looked += 1
			if _lk_says(n) != "":
				said.append("%s %s: %s" % [scene.get_file(), lvl.get_path_to(n), _lk_says(n)])
			if n.has_method("bring_out"):
				ends.append([String(n.name), n.out_of])
		if scene.ends_with("throat.tscn"):   # a Whole whose pieces moved since it was baked says so, until they're back
			var whole = lvl.get_node("Stone")
			var piece = whole.pieces()[0]
			piece.position.x += 1.0
			var moved := _lk_says(whole)
			piece.position.x -= 1.0
			_check("level kit: a Whole whose pieces moved since it was baked says to bake it again", moved.contains("press Bake again") and _lk_says(whole) == "", [moved, _lk_says(whole)])
		lvl.free()
	_check("level kit: nothing in the game's own levels gives a warning", said.is_empty() and looked > 1000, [looked, said.slice(0, 12)])
	var names := ends.map(func(e: Array) -> String: return e[0])
	var lost := ends.filter(func(e: Array) -> bool: return not names.has(e[1]))
	_check("level kit: every way through comes out of another one that's there", ends.size() >= 3 and lost.is_empty(), [ends, lost])


func _lk_list_checks() -> void:
	var silent: Array = []
	var kit := _files_in(LK.trim_suffix("/"), ".tscn", 80)
	for path: String in kit:
		var part: Node = load(path).instantiate()
		if part.editor_description.length() < 12:
			silent.append(path.trim_prefix(LK))
		part.free()
	_check("level kit: every part says what it's for (the editor description on its top node)", silent.is_empty(), [kit.size(), silent])
	var opened: PackedStringArray = ResourceLoader.get_dependencies("res://tests/editor_check.tscn")
	var in_check := func(path: String) -> bool: return Array(opened).any(func(d: String) -> bool: return d.ends_with(path))
	var left_out: Array = []
	var levels := 0
	for dir: String in LK_ROOMS:
		for f in DirAccess.get_files_at(dir):
			levels += 1 if f.ends_with(".tscn") else 0
			if f.ends_with(".tscn") and not in_check.call(dir.path_join(f)) and not LK_NOT_OPENED.has(f) and not dir.ends_with("vertigo"):   # (VERTIGO's parts come with vertigo.tscn)
				left_out.append(f)
	_check("level kit: every level is opened by the editor check (tests/editor_check.tscn)", left_out.is_empty() and in_check.call("vertigo/vertigo.tscn") and levels >= 15, [left_out, levels])


# A copy of the template is a level: you start on its floor, in its walls, and its door takes you back.
func _lk_template_checks() -> void:
	var p = get_first_node_in_group("player")
	var home: Vector3 = p.global_position
	var copy := "user://_smoke_level.tscn"
	var f := FileAccess.open(copy, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string("res://scenes/levels/_template/template.tscn"))
	f.close()
	var lvl = load(copy).instantiate()
	lvl.position = LK_AT
	root.add_child(lvl)
	await _frames(3)
	_put(p, lvl.global_transform * lvl.spawn)
	p.rotation.y = lvl.spawn_yaw
	await _frames(20)
	var stands: bool = p.is_on_floor() and absf(p.global_position.y - LK_AT.y) < 0.1
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var walls := 0
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(LK_AT + Vector3(0, 4, 0), LK_AT + Vector3(0, 4, 0) + way * 40.0, 1))
		if not hit.is_empty() and absf((hit["position"] as Vector3).distance_to(LK_AT + Vector3(0, 4, 0)) - 20.0) < 0.1:
			walls += 1
	var door = lvl.get_node("DoorBack")
	var led: Array = []
	door.entered_door.connect(func(to: int) -> void: led.append(to))
	_put(p, door.exit_point())
	await _frames(45)   # (a door isn't used in its first moments)
	var faces: bool = (door.exit_point() - door.global_position).dot(lvl.global_transform * lvl.spawn - door.global_position) > 0.0
	door.interact(p)
	_check("level kit: a copy of the template level works: you start on its floor inside its four walls, its door faces you and opens",
		stands and walls == 4 and faces and led.size() == 1 and door.interact_prompt().begins_with("back"), [stands, p.global_position - LK_AT, walls, faces, led])
	lvl.queue_free()
	DirAccess.remove_absolute(copy)
	_put(p, home)
	await _frames(3)
