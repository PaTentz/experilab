class_name PlayAlone
extends RefCounted
## F6 in the Godot editor on a place, a part of one, or an enemy: the game starts right there, with you in it. (On its own
## such a scene is an empty view: the player, the sun and the sky are in scenes/main.tscn.) An arena or a level starts as
## its mode does; a part of one (a room, a piece of VERTIGO, a boss's body) starts the place it is in; what no place has
## yet starts too: a new level as it is, a new enemy alone in the test arena.
## Your fights don't count meanwhile (SafeFile.trying), and the game still opens where you left it. It ends once you go
## somewhere else: a door, the menu, a mode picked in the Lab.
## Only from the editor: an exported game, the tests and the tools (their own main loop) never come past begin().

const FOLDERS: Array[String] = ["res://scenes/levels/", "res://scenes/level_kit/", "res://scenes/enemies/"]   ## whose scenes are parts of places

static var place: ModeInfo   ## what Run builds instead of the picked mode. Null: nothing runs alone (GameFlow: you went somewhere else)
static var picked := 0       ## the saved pick meanwhile (Lab.play_mode): left as it is


## The game has started (Transition calls this): on one of these scenes?
static func begin(tree: SceneTree) -> void:
	if not OS.has_feature("editor") or tree.get_script() != null or tree.current_scene == null:
		return
	var where := place_for(tree.current_scene)
	if where != null:
		start(tree, where)


static func start(tree: SceneTree, where: ModeInfo) -> void:
	place = where
	picked = Lab.effective_play_mode()
	SafeFile.trying = true
	tree.change_scene_to_file(GameFlow.GAME)


## A place or the menu starts (Run and the main menu say so). When it isn't the scene you tried any more, your fights count
## again, and the tried ones are forgotten: they are only in memory, and the next real save would write them too. (Not
## earlier: until the fade is over you are still in the scene you tried.)
static func check_left() -> void:
	if place != null or not SafeFile.trying:
		return
	SafeFile.trying = false
	FightArena.forget_records()
	Progress.forget()
	StyleMeter.use_found_file(StyleMeter.found_path)


## Where this scene is played; null when it isn't a place, a part of one or an enemy.
static func place_for(scene: Node) -> ModeInfo:
	var path := scene.scene_file_path
	var own := scene is FightArena or scene is Level or scene is Fighter
	if path == "" or not (own or FOLDERS.any(func(f: String) -> bool: return path.begins_with(f))):
		return null
	for m in Modes.LIST:
		if m.scene == path:
			return m
	var seen := {}
	for m in Modes.LIST:
		if _has_in_it(m.scene, path, seen):
			return _at_its_phase(m, path)
	if scene is Fighter:
		return _in_the_test_arena(scene as Fighter)
	if own:
		return _on_its_own(path, scene as FightArena)
	print("%s is in no place you can play: start the game itself (F5)" % path)
	return null


# Is `path` used by this scene, or by anything that one uses?
static func _has_in_it(scene: String, path: String, seen: Dictionary) -> bool:
	seen[scene] = true
	for d: String in ResourceLoader.get_dependencies(scene):
		var file := d.get_slice("::", 2) if d.contains("::") else d   # ("uid::type::path", or just the path)
		if file == path:
			return true
		if not seen.has(file) and (file.ends_with(".tscn") or file.ends_with(".tres")) and _has_in_it(file, path, seen):
			return true
	return false


# A room a fight only gets to later (FightArena.places: the first one is phase 2's): start there.
static func _at_its_phase(m: ModeInfo, path: String) -> ModeInfo:
	var arena := SceneLoader.scene(m.scene).get_state()
	for i in arena.get_node_property_count(0):
		if arena.get_node_property_name(0, i) != &"places":
			continue
		var rooms: Array = arena.get_node_property_value(0, i)
		for k in rooms.size():
			if (rooms[k] as PackedScene).resource_path == path:
				var late := m.duplicate() as ModeInfo
				late.start_phase = k + 2
				return late
	return m


# A level or an arena no mode has: a mode for it, under the practice place's sky.
static func _on_its_own(path: String, arena: FightArena) -> ModeInfo:
	var m := Modes.get_mode(Modes.ARENA).duplicate() as ModeInfo
	m.id = 0   # (no mode's)
	m.key = path.get_file().get_basename()
	m.scene = path
	m.fighter = _first_fighter(arena) if arena != null else null
	if m.fighter != null:
		m.boss = m.fighter.title.to_upper()
	return m


# Who the fight in an arena is about: the first it lets in, or the first placed in it. Null: nobody is in it yet.
static func _first_fighter(arena: FightArena) -> FighterDef:
	for scene in arena.fighters:
		if scene != null:
			var f := scene.instantiate() as Fighter
			var its_def := f.def
			f.free()
			return its_def
	var placed := arena.find_children("*", "Fighter", true, false)
	return (placed[0] as Fighter).def if not placed.is_empty() else null


# An enemy without an arena yet: the test fight, with it instead of the dummy.
static func _in_the_test_arena(f: Fighter) -> ModeInfo:
	var test := Modes.get_mode(Modes.id_for_key("dummy"))
	var arena := SceneLoader.scene(test.scene).instantiate() as FightArena
	arena.fighters = [load(f.scene_file_path)] as Array[PackedScene]
	var packed := PackedScene.new()
	packed.pack(arena)
	arena.free()
	var m := test.duplicate() as ModeInfo
	m.id = 0
	m.key = f.scene_file_path.get_file().get_basename()
	m.fighter = f.def
	m.boss = f.def.title.to_upper()
	m.scene = "user://alone/%s.tscn" % m.key   # (no such file: this is its name while the game runs, and a retry loads it by it)
	packed.take_over_path(m.scene)
	SceneLoader.kept[m.scene] = packed
	return m
