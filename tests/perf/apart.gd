extends SceneTree
## Plays each place like mad (every button, every weapon, restarts, the Lab, first and third person, other window sizes, explosions, the comic look off and
## on), while the picture is drawn on a processor core of its own. tests/perf/apart.sh runs it hidden and counts what went wrong.
##   modes: Modes ids with + between them, frames: how many ticks in each, seed: another one plays otherwise, wave: where the endless mode starts
const P := preload("res://tests/perf/perf.gd")
const KEYS := ["move_forward", "move_back", "move_left", "move_right", "jump", "slide", "dash", "fire", "aim", "reload", "heal", "grapple", "melee", "throw", "interact", "sprint"]
const SELDOM := ["heal", "reload", "throw", "interact"]

var _dice := RandomNumberGenerator.new()


func _initialize() -> void:
	if P.guard(self):
		_go.call_deferred()


func _go() -> void:
	create_timer(P.arg("limit", 110.0), true, false, true).timeout.connect(func() -> void:
		print("APART not done in time")
		OS.kill(OS.get_process_id()))
	_dice.seed = P.arg("seed", 1)
	seed(P.arg("seed", 1))
	print("APART drawn on a core of its own: ", not RenderingServer.is_on_render_thread())
	var fighters: GDScript = load("res://scripts/enemies/fighter/fighters.gd")
	var begun := false
	for id: String in str(P.arg("modes", "33")).split("+"):
		if not begun:
			begun = true
			await P.boot(self, int(id), 40)
		else:
			root.get_node("Lab").choose_mode(int(id))
			load("res://scripts/game/game_flow.gd").play(int(id))
			for i in 40:
				await process_frame
		var played := 0
		for i in P.arg("frames", 600):
			await physics_frame
			var you: Node3D = get_first_node_in_group("player")
			if you == null or not you.is_inside_tree():
				continue
			played += 1
			you.set("invulnerable", _dice.randf() < 0.98)
			if i == 5:
				_later_wave()
			_press()
			if i % 12 == 0:
				_look_at_one(you, fighters.all())
			if i % 40 == 20:
				you.arsenal.switch_to(_dice.randi_range(0, 9))
			if i % 25 == 3:
				_something(_dice.randi_range(0, 9), you, fighters.all())
		if played < int(P.arg("frames", 600)) / 2:
			print("APART nobody played in mode ", id, ": ", played, " ticks")
		print("APART mode ", id, ": done, ", played, " ticks played, ", fighters.all().size(), " enemies there")
	print("APART all done")
	OS.kill(OS.get_process_id())   # (as fast as it goes: closing the game is looked at elsewhere)


func _later_wave() -> void:
	var run := get_first_node_in_group("run")
	var arena: Node = run.get("fight") if run != null else null
	var rules: Object = arena.get("rules") if arena != null else null
	if rules != null and "start_at" in rules:
		rules.set("start_at", P.arg("wave", 18))


func _press() -> void:
	for k: String in KEYS:
		if _dice.randf() < 0.08:
			if Input.is_action_pressed(k):
				Input.action_release(k)
			elif _dice.randf() < (0.2 if k in SELDOM else 0.7):
				Input.action_press(k)


func _look_at_one(you: Node3D, all: Array) -> void:
	var near: Node3D = null
	for f: Node3D in all:
		if f.is_inside_tree() and (near == null or f.global_position.distance_to(you.global_position) < near.global_position.distance_to(you.global_position)):
			near = f
	P.look(you, near.global_position + Vector3.UP if near != null else you.global_position + Vector3(_dice.randf_range(-9, 9), _dice.randf_range(-2, 4), _dice.randf_range(-9, 9)))


func _something(what: int, you: Node3D, all: Array) -> void:
	var lab := root.get_node("Lab")
	match what:
		0:
			var settings := root.get_node("Settings")
			settings.set_value("third_person", 1 - int(settings.get_value("third_person")))
		1:
			var look: Node = root.get_node("Look").comic
			look.set("comic_look", not look.get("comic_look"))
		2:
			root.size = [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1000, 900)][_dice.randi_range(0, 2)]
		3:
			DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_MAILBOX][_dice.randi_range(0, 2)])
		4:
			if _dice.randf() < 0.4:
				load("res://scripts/game/game_flow.gd").restart()
		5:
			lab.toggle()
		6:
			root.get_node("Fx").explosion(you.global_position + Vector3(_dice.randf_range(-4, 4), 1, _dice.randf_range(-4, 4)), 4.0, Color.ORANGE)
		7:
			var combat: GDScript = load("res://scripts/combat/combat.gd")
			for f: Node3D in all:
				if _dice.randf() < 0.3 and f.is_inside_tree():
					combat.strike(f, ["punch", "blast", "hit"][_dice.randi_range(0, 2)], 9999.0, combat.center(f))
		8:
			root.mode = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN][_dice.randi_range(0, 1)]
		9:
			root.get_node("Fx").hitstop(0.1)
	if what != 5 and lab.is_open and _dice.randf() < 0.5:
		lab.close()
