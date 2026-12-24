extends SceneTree
## A late wave of the endless mode: you run laps through it (nothing hurts you), frames and physics ticks timed by the wall clock.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/endless.gd -- --lab-defaults wave=20
## wave: which one; who: all (everybody in the list), new (the ten drawn ones), old (the others); seconds: how long it's timed; seed: another mix.
## slow=1: each tick over 16 ms, with who is up. scripts=1: what each script's update costs, added up per file.
const P := preload("res://tests/perf/perf.gd")
const COSTS := preload("res://tests/perf/crowd.gd")
const ENDLESS := 33


func _initialize() -> void:
	if not P.guard(self):
		return
	var wave: int = P.arg("wave", 20)
	var who: String = P.arg("who", "all")
	var main: Node = await P.boot(self, ENDLESS, 60)
	var player: Node3D = main.get_node("Player")
	player.set("invulnerable", true)
	var arena: Node = main.find_children("*", "EndlessArena", true, false)[0]
	arena.rules.start_at = wave
	arena._rng.seed = int(P.arg("seed", 7))
	seed(int(P.arg("seed", 7)))
	if who != "all":
		var plan: Resource = arena.rules.plan.duplicate()
		plan.enemies = plan.enemies.filter(func(e: Resource) -> bool:
			return (who == "new") == ResourceLoader.exists("res://resources/lineups/%s.tres" % e.scene.resource_path.get_file().get_basename()))
		arena.rules.plan = plan
	var limit := Time.get_ticks_msec() + 40000
	while (arena.number < wave or (not arena._to_come.is_empty() and arena._up().size() < arena.rules.most_alive)) and Time.get_ticks_msec() < limit:
		for f: Node in arena._up():   # (none of them dies before they're all in)
			f.health.max_health = 100000.0
			f.health.health = 100000.0
		_lap(player)
		await physics_frame
	var ticks: Array[float] = []
	var frames: Array[float] = []
	var drawn := Vector2.ZERO
	var shots := 0
	var most := 0
	var start := [-1]
	var on_tick := func() -> void: start[0] = Time.get_ticks_usec()
	physics_frame.connect(on_tick)
	var until := Time.get_ticks_usec() + int(float(P.arg("seconds", 12.0)) * 1e6)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_usec() < until:
		_lap(player)
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		if start[0] >= 0:
			ticks.append((now - int(start[0])) / 1000.0)
			start[0] = -1
			if P.arg("slow", false) and ticks[-1] > 16.0:
				print("ENDLESS   slow tick %.1f ms, up: %s" % [ticks[-1], _names(arena)])
		drawn += P.render_ms(self)
		var here := get_nodes_in_group("projectiles").size()
		shots += here
		most = maxi(most, here)
	physics_frame.disconnect(on_tick)
	print("ENDLESS wave ", arena.number, " who=", who, " up: ", _names(arena))
	print("ENDLESS   frame ms: ", P.stats(frames), " | tick ms: ", P.stats(ticks), " | drawing cpu/gpu ms: ", (drawn / maxf(frames.size(), 1.0)).snappedf(0.01),
		" | shots ~", shots / maxi(frames.size(), 1), ", most ", most, " | nodes ", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if P.arg("scripts", false):
		COSTS._script_costs(root)
	quit()


# Round the middle of the hall, looking at them.
func _lap(player: Node3D) -> void:
	var at := player.global_position
	var out := Vector2(at.x, at.z)
	if out.length() < 1.0:
		out = Vector2.RIGHT
	var way := out.normalized().rotated(0.35) * 22.0 - out
	player.rotation.y = atan2(-way.x, -way.y)
	Input.action_press("move_forward")


func _names(arena: Node) -> Dictionary:
	var out := {}
	for f: Node in arena._up():
		out[f.def.title] = int(out.get(f.def.title, 0)) + 1
	return out
