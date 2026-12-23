@tool
extends Node
## Does the yellow triangle on an enemy's "Check" node tell the truth (FighterCheck)? In tests/editor_check.tscn this opens every enemy the way
## the editor does, where their own scripts don't run and a setting can come back empty: none of them may wear one, and each of mistakes() must be
## named. The kit section (tests/smoke/kit.gd) makes the same mistakes in the running game.

const ENEMIES := "res://scenes/enemies/"
const TEMPLATE := "res://scenes/enemies/_template/new_enemy.tscn"
const CLOSES_AFTER := 3.0   ## the levels beside this have this long to say what is wrong with them (seconds)


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	var scenes := [TEMPLATE]
	for file in DirAccess.get_files_at(ENEMIES):
		if file.ends_with(".tscn"):
			scenes.append(ENEMIES + file)
	var wrong := []
	for path: String in scenes:
		for line in _warnings(load(path).instantiate()):
			wrong.append("%s wears a triangle: %s" % [path.get_file(), line])
	for path: String in scenes:   # (each with one move that has no animation)
		var f := own_copy(path)
		if f.get("def").get("moves").is_empty():   # (it does nothing at all: a practice target)
			f.free()
			continue
		_move(f, 0).set("id", &"no_such_animation")
		if not named(_warnings(f), "no animation called \"no_such_animation\""):
			wrong.append("%s: a move without an animation and no triangle" % path.get_file())
	for line in missed(_warnings):   # (and everything else, in the one you copy from)
		wrong.append("a mistake in the template and no triangle: %s" % line)
	for line: String in wrong:
		push_error("editor enemies: ", line)
	print("EDITOR ENEMIES %d scenes, %d wrong" % [scenes.size(), wrong.size()])   # (tests/run_smoke.sh looks for this: it did run)
	if DisplayServer.get_name() == "headless":   # (the check itself, not somebody who opened that scene)
		await get_tree().create_timer(CLOSES_AFTER).timeout
		get_tree().quit()


# What its triangle says.
func _warnings(f: Node) -> PackedStringArray:
	var said: PackedStringArray = f.get_node("Check").call("_get_configuration_warnings")
	f.free()
	return said


# ---------------------------------------------------------------- mistakes, one at a time

## [what's done to the template, what the list has to say then].
static func mistakes() -> Array:
	return [
		[func(f: Node) -> void: f.set("def", null), "It has no def"],
		[func(f: Node) -> void: f.get_node("Shape").free(), "no CollisionShape3D called \"Shape\""],
		[func(f: Node) -> void: f.get_node("Body").name = "Boddy", "no Node3D called \"Body\""],
		[func(f: Node) -> void: f.get_node("Moves").name = "Animations", "\"Animations\" has to be called \"Moves\""],
		[func(f: Node) -> void: f.get_node("Mover").name = "Walker", "\"Walker\" has to be called \"Mover\""],
		[func(f: Node) -> void: _add(f, "res://scripts/enemies/special/doorway.gd", "Door"), "\"Door\" has to be called \"Doorway\""],
		[func(f: Node) -> void: f.get_node("Body/ArmPivot/Hand").name = "Fist", "strike_on(\"Hand\"), and there is no HitShape with that name"],
		[func(f: Node) -> void: _move(f, 0).set("id", &"swpie"), "\"Moves\" has no animation called \"swpie\""],
		[func(f: Node) -> void: _move(f, 1).set("id", &"swipe"), "Two moves of its def have the id \"swipe\""],
		[func(f: Node) -> void: _move(f, 0).get("hits")[0].set("shape", &"Foot"), "never calls strike_on(\"Foot\")"],
		[func(f: Node) -> void: _move(f, 0).set("tell", null), "its wind-up has no sound"],
		[func(f: Node) -> void: _move(f, 0).set("situations", PackedStringArray(["broken"])), "its Situations say \"broken\""],
		[func(f: Node) -> void: _move(f, 0).set("followups", [&"stomp"] as Array[StringName]), "A follow-up of \"swipe\" is \"stomp\""],
		[func(f: Node) -> void: f.get_node("Feel").set("entrance_move", &"roar"), "The Entrance Move of its Feel is \"roar\""],
		[func(f: Node) -> void: change_calls(f, &"swipe", &"tell"), "never calls tell()"],
		[func(f: Node) -> void: change_calls(f, &"swipe", &"recover"), "never calls recover()"],
		[func(f: Node) -> void: change_calls(f, &"swipe", &"strike_on", [[0.1, &"shoot", [2]]]), "calls shoot(2), and it has nothing at place 2"],
		[func(f: Node) -> void: change_calls(f, &"swipe", &"recover", [[0.1, &"take_off", []]]), "calls take_off(), and its \"Mover\" isn't a WalkFlyMover"],
		[func(f: Node) -> void: _move(f, 0).set("only_from", 2), "\"swipe\" is Only From the air, and it's never there"],
		[func(f: Node) -> void: f.get_node("Mover").set_script(load("res://scripts/enemies/movers/walk_fly_mover.gd")), "none of its moves calls take_off()"],
		[func(f: Node) -> void: f.get_node("Mover").set_script(load("res://scripts/enemies/movers/walk_fly_mover.gd")), "none of its moves calls land()"]]


static func _add(f: Node, script: String, called: String) -> void:
	var n := Node.new()
	n.set_script(load(script))
	n.name = called
	f.add_child(n)


## The mistakes `ask` says nothing about: what it should have said, and what it did. (`ask`: an enemy in, its problems out; it frees the enemy.)
static func missed(ask: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	for m: Array in mistakes():
		var f := own_copy(TEMPLATE)
		(m[0] as Callable).call(f)
		var said: PackedStringArray = ask.call(f)
		if not named(said, m[1]):
			out.append("%s (it said: %s)" % [m[1], said])
	return out


static func named(said: PackedStringArray, what: String) -> bool:
	return Array(said).any(func(line: String) -> bool: return line.contains(what))


static func _move(f: Node, i: int) -> Resource:
	return f.get("def").get("moves")[i]


## One of this scene with files of its own all the way down: what's changed on it stays off the real ones.
static func own_copy(path: String) -> Node:
	var f := (load(path) as PackedScene).instantiate()
	var def: Resource = f.get("def").duplicate()
	var moves: Array = def.get("moves").duplicate()   # (still an Array[MoveDef])
	moves.assign(moves.map(func(m: Resource) -> Resource: return m.duplicate(true) if m != null else null))
	def.set("moves", moves)
	f.set("def", def)
	var anims := f.get_node_or_null("Moves") as AnimationPlayer
	if anims != null and anims.has_animation_library(&""):
		var lib: AnimationLibrary = anims.get_animation_library(&"").duplicate(true)
		anims.remove_animation_library(&"")
		anims.add_animation_library(&"", lib)
	return f


## Takes every call of `what` out of an animation of `f`, and puts others in: [when, what, with].
static func change_calls(f: Node, anim: StringName, what: StringName, instead := []) -> void:
	var a := (f.get_node("Moves") as AnimationPlayer).get_animation(anim)
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_METHOD:
			continue
		for k in range(a.track_get_key_count(t) - 1, -1, -1):
			if a.method_track_get_name(t, k) == what:
				a.track_remove_key(t, k)
		for c: Array in instead:
			a.track_insert_key(t, c[0], {"method": c[1], "args": c[2]})
