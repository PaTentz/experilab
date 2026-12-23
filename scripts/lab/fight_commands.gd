class_name FightCommands
extends Node
## The console's commands that bring something to fight here: `fighter hasp` puts one enemy in front of you, `arena hasp_arena`
## builds a whole fight far away and takes you there. ConsoleCommands makes this, gives them to the
## console and writes there what they say.

signal said(text: String)
signal failed(why: String)

const FIGHTER_DIR := "res://scenes/enemies/"
const ARENA_DIR := "res://scenes/enemies/arenas/"
const ARENA_AT := Vector3(2000, 0, 2000)   ## where test arenas are built (far from any level)


## The fighters you can bring in (every scene in scenes/enemies/).
static func fighter_names() -> Array:
	var out := []
	for f: String in ResourceLoader.list_directory(FIGHTER_DIR):
		if f.ends_with(".tscn"):
			out.append(f.get_basename())
	return out


## The moves of the nearest one (tab in the console).
func move_tokens() -> Array:
	var f := _nearest_fighter()
	return f.move_names() + ["on", "off"] if f != null else ["on", "off"]


func _nearest_fighter() -> Fighter:
	var p := Players.local()
	var best: Fighter = null
	for n in Fighters.all():
		var f := n as Fighter
		if f == null or f.situation == &"dead":
			continue
		if best == null or p == null or f.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
			best = f
	return best


## Bring a fighter in 7 m in front of you, facing you. Returns it (tests), null if none.
func spawn_fighter(fighter_name: String) -> Fighter:
	var path := FIGHTER_DIR + fighter_name + ".tscn"
	var p := Players.local()
	if p == null or not ResourceLoader.exists(path):
		return null
	var f := (BackgroundReader.here(path) as PackedScene).instantiate() as Fighter
	if f == null:
		return null
	var fwd := -p.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	p.get_parent().add_child(f)
	f.global_position = p.global_position + fwd * 7.0 + Vector3.UP * 0.5
	f.rotation.y = atan2(fwd.x, fwd.z)   # (facing you)
	return f


func cmd_fighter(what: String, value: String = "") -> void:
	match what:
		"clear":
			var n := 0
			for f: Fighter in Fighters.all().duplicate():   # (a copy: freeing changes the list)
				f.queue_free()
				n += 1
			said.emit("Removed %d fighters" % n)
		"phase":
			var pf := _nearest_fighter()
			if pf == null:
				failed.emit("No fighter here: fighter <name> brings one")
			else:
				said.emit("%s: phase %d" % [pf.def.title, pf.skip_to_phase(value.to_int())])
		"move", "ai":
			var f := _nearest_fighter()
			if f == null:
				failed.emit("No fighter here: fighter <name> brings one")
			elif what == "ai":
				f.brain_on = value != "off"
				said.emit("%s: AI %s" % [f.def.title, "on" if f.brain_on else "off"])
			elif not f.force_move(StringName(value)):
				var its := f.move_by_id(StringName(value))
				if its != null and not f.mover.allows(f, its):   # (on the ground, or in the air: MoveDef.only_from)
					failed.emit("%s can't do '%s' from where it is now" % [f.def.title, value])
				else:
					failed.emit("%s has no move '%s' (tab lists them)" % [f.def.title, value])
		_:
			var f := spawn_fighter(what)
			if f == null:
				failed.emit("No fighter '%s' (tab lists them)" % what)
			else:
				said.emit("%s is here" % f.def.title)


## The fight arenas you can build (every scene in scenes/enemies/arenas/).
static func arena_names() -> Array:
	var out := []
	for f: String in ResourceLoader.list_directory(ARENA_DIR):
		if f.ends_with(".tscn"):
			out.append(f.get_basename())
	return out


## Build a fight arena far away (its fighters come in at its spawn spots) and put you at its
## start. Returns it (tests), null if none.
func build_arena(arena_name: String) -> FightArena:
	var path := ARENA_DIR + arena_name + ".tscn"
	var p := Players.local()
	if p == null or not ResourceLoader.exists(path):
		return null
	_clear_arenas()
	var a := (BackgroundReader.here(path) as PackedScene).instantiate() as FightArena
	if a == null:
		return null
	a.position = ARENA_AT
	p.get_parent().add_child(a)
	a.put_player_at_start()
	return a


func _clear_arenas() -> void:
	for a in get_tree().get_nodes_in_group("fight_arenas"):
		a.free()


func cmd_arena(what: String, value: String = "") -> void:
	match what:
		"clear":
			_clear_arenas()
			var p := Players.local()
			if p != null:
				p.respawn()
			said.emit("Arena gone")
		"phase":
			var n := maxi(value.to_int(), 1)
			FightArena.practice_phase = n
			var here := get_tree().get_nodes_in_group("fight_arenas")
			var m: Fighter = (here[0] as FightArena).main_fighter() if not here.is_empty() else null
			if m != null and m.phase < n:
				m.skip_to_phase(n)
			said.emit("Practice: every try starts at phase %d" % n if n > 1 else "Practice off: tries start from the beginning (a retry starts over)")
		"event":
			var arenas := get_tree().get_nodes_in_group("fight_arenas")
			if arenas.is_empty():
				failed.emit("No arena: arena <name> builds one")
			else:
				(arenas[0] as FightArena).fire(value, true)
				said.emit("Event: %s" % value)
		_:
			var a := build_arena(what)
			if a == null:
				failed.emit("No arena '%s' (tab lists them)" % what)
			else:
				said.emit("Arena %s built" % what)
