extends SceneTree
## Many kit fighters at once: N of them, brains on, round an invulnerable player, frames timed by
## the wall clock (each physics tick: where they think, move and shoot). What the "many enemies" work (docs/history/fix_first_2_2026-12-14.md part 2) is
## measured against.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/crowd.gd -- --lab-defaults n=30 kind=gunner
## n: how many; kind: gunner (shoots), dummy (walks and hits), mix (half each); mode: the place
## (a Modes id, 1 = the practice arena); frames: how many to time; r: ring radius in metres.
## Prints how long making and adding them all took (one frame), and their first tick. spikes=1: each tick over 12 ms, with the shots and nodes before and after it. scripts=1: then each script's update cost, added up per script file. Also prints how many shots were alive on average, so a run with nobody shooting is spotted.
const P := preload("res://tests/perf/perf.gd")
const SCENES := {"gunner": "res://scenes/enemies/gunner_dummy.tscn", "dummy": "res://scenes/enemies/test_dummy.tscn"}


func _initialize() -> void:
	if not P.guard(self):
		return
	var n: int = P.arg("n", 30)
	var kind: String = P.arg("kind", "mix")
	var mode: int = P.arg("mode", 1)
	var frames: int = P.arg("frames", 600)
	var r: float = P.arg("r", 18.0)
	var main: Node = await P.boot(self, mode, 120)
	var player: Node3D = main.get_node("Player")
	player.set("invulnerable", true)
	var at := player.global_position
	var made := []
	var t_in := Time.get_ticks_usec()
	for i in n:
		var k := kind if kind != "mix" else ("gunner" if i % 2 == 0 else "dummy")
		var f: Node3D = load(SCENES[k]).instantiate()
		main.add_child(f)
		var a := TAU * float(i) / float(n)
		f.global_position = at + Vector3(cos(a), 0.5, sin(a)) * r
		made.append(f)
	var in_ms := (Time.get_ticks_usec() - t_in) / 1000.0
	await physics_frame
	var t_first := Time.get_ticks_usec()
	await process_frame
	print("CROWD bringing in %d: %.1f ms to make and add, then their first tick %.1f ms" % [n, in_ms, (Time.get_ticks_usec() - t_first) / 1000.0])
	for i in 120:   # (settle: they land, see you, start)
		await process_frame
	# Each physics tick timed: from its start (physics_frame) to the next drawn frame, which is
	# where the fighters' brains, moves, shots and the physics server all run. (Frame times alone
	# hide it: uncapped, most frames have no tick.)
	var ticks: Array[float] = []
	var shots := 0
	var tick_start := [-1]
	var spikes: bool = P.arg("spikes", false)
	var last_shots := 0
	var last_nodes := 0
	var on_tick := func() -> void: tick_start[0] = Time.get_ticks_usec()
	physics_frame.connect(on_tick)
	while ticks.size() < frames:
		await process_frame
		if tick_start[0] >= 0:
			var ms: float = (Time.get_ticks_usec() - int(tick_start[0])) / 1000.0
			ticks.append(ms)
			tick_start[0] = -1
			var now_shots := get_nodes_in_group("projectiles").size()
			shots += now_shots
			var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			if spikes and ms > 12.0:
				print("CROWD   slow tick %.1f ms (tick %d): shots %d -> %d, nodes %d -> %d" % [ms, ticks.size(), last_shots, now_shots, last_nodes, nodes])
			last_shots = now_shots
			last_nodes = nodes
	physics_frame.disconnect(on_tick)
	var times := ticks
	var alive := made.filter(func(f: Node) -> bool: return is_instance_valid(f) and not f.is_queued_for_deletion()).size()
	print("CROWD n=", n, " kind=", kind, " mode=", mode, " physics tick ms: ", P.stats(times), " | alive ", alive, ", shots ~", shots / maxi(frames, 1),
		", nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if P.arg("scripts", false):
		_script_costs(root)
	quit()


## Every processing script's update, called 20 times each, added up per script file (all the
## fighters' together), slowest first: where a tick goes.
static func _script_costs(top: Window) -> void:
	var per := {}   # script path -> [us per tick, updates]
	var stack: Array[Node] = [top]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children(true))
		if node == top or node.get_script() == null:
			continue
		for m: String in ["_process", "_physics_process"]:
			var on := node.is_processing() if m == "_process" else node.is_physics_processing()
			if not on or not node.has_method(m) or not is_instance_valid(node):
				continue
			var t0 := Time.get_ticks_usec()
			for i in 20:
				node.call(m, 1.0 / 60.0)
			var key := "%s %s" % [(node.get_script() as Script).resource_path.get_file(), m]
			var row: Array = per.get(key, [0.0, 0])
			per[key] = [row[0] + float(Time.get_ticks_usec() - t0) / 20.0, row[1] + 1]
	var rows := per.keys().map(func(k: String) -> Array: return [per[k][0], k, per[k][1]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 18):
		print("CROWD     ", snappedf(r[0], 1.0), " us  ", r[1], "  x", r[2])
