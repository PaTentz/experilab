class_name LaunchOptions
extends RefCounted
## What the command line asks for (after "--"), done once as the main menu opens:
##   --autoplay=blade           skips the menu into that mode (its key or its id) and prints what came up, 4 s in
##   --goto=blade               with it, in VERTIGO: you start in front of that fight's door
##   --read-scripts             reads every script there is, says which don't work, and closes: an exe reads them its own way (tools/export_game.sh)
##   --host, --join=127.0.0.1   online at once, for two games on one PC (tests/run_net.sh; who plays them: TEST_BOTS)

const TEST_BOTS: Array[String] = ["res://tests/net/net_bots.gd", "res://tests/net/waves_bots.gd"]   ## (loaded only when asked for, and they needn't be in an exported game)

static var _done := false


static func run(menu: Node) -> void:
	if _done:
		return
	_done = true
	var args := OS.get_cmdline_user_args()
	if Array(args).any(func(a: String) -> bool: return a.begins_with("--net-")):
		for bots in TEST_BOTS:
			if ResourceLoader.exists(bots):
				BackgroundReader.here(bots).run(menu.get_tree())
	if args.has("--read-scripts"):
		menu.get_tree().quit(_read_scripts())
		return
	for a: String in args:
		if a == "--host":
			(func() -> void:
				menu._host()
				if Net.is_host():
					print("NET LISTENING")).call_deferred()   # (tests/run_net.sh starts the joiner on this line)
		elif a.begins_with("--join="):
			menu._join.call_deferred(a.get_slice("=", 1))
		elif a.begins_with("--autoplay="):
			_autoplay(menu, a.get_slice("=", 1))


# How many don't work.
static func _read_scripts() -> int:
	var folders: Array[String] = ["res://scripts", "res://prototypes"]
	var read := 0
	var broken := PackedStringArray()
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for f in ResourceLoader.list_directory(folder):   # (as they were called in the project: in an exe the files have other names)
			var path := folder.path_join(f)
			if f.ends_with("/"):
				folders.append(path.trim_suffix("/"))
			elif f.ends_with(".gd"):
				read += 1
				var s := BackgroundReader.here(path) as GDScript
				if s == null or not s.can_instantiate():
					broken.append(path)
	print("SCRIPTS READ %d, BROKEN %d  %s" % [read, broken.size(), ", ".join(broken)])
	return broken.size()


static func _autoplay(menu: Node, word: String) -> void:
	var id := int(word) if word.is_valid_int() else Modes.id_for_key(word)
	if not Modes.has(id):
		push_warning("--autoplay=%s: no such mode. There are: %s" % [word, ", ".join(Modes.keys())])
		return
	menu.play.call_deferred(id)
	var tree := menu.get_tree()   # (the menu is gone by the time these run)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--goto="):
			tree.create_timer(1.0).timeout.connect(func() -> void:
				Lab.console.cmd_goto(a.get_slice("=", 1)))
	tree.create_timer(4.0).timeout.connect(func() -> void:
		var game := Run.current
		print("autoplay: mode %s arena %s enemies %d doors %d boss %s" % [game.mode if game else "?", game.info.key if game else "?",
			tree.get_nodes_in_group("enemies").size(), tree.get_nodes_in_group("portals").size(),
			game.boss_label() if game else "?"])
		var p := Players.local()   # (an exe starts from the MAIN preset: these two say whether it did)
		if p != null:
			print("autoplay: run speed %.1f, jump height %.1f" % [p.run_speed, p.jump_height]))
