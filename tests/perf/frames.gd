extends SceneTree
## Frame times standing in a level (nothing going on), and with scripts=1, what each
## script's per-frame update costs (each called directly, microseconds per call).
##   godot --path . --resolution 1920x1080 -s res://tests/perf/frames.gd -- --lab-defaults mode=7 scripts=1
## mode: a Modes id (0 BONK, 1 ARENA, 6 CIRCUIT, 7 VERTIGO, 8 DROMO...), frames: how many to time.
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var mode: int = P.arg("mode", 7)
	var n: int = P.arg("frames", 1200)
	var main: Node = await P.boot(self, mode, 300)
	main.get_node("Player").set("invulnerable", true)
	var times: Array[float] = []
	var render := Vector2.ZERO
	var last := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		render += P.render_ms(self)
	render /= n
	print("FRAMES mode ", mode, " ", DisplayServer.window_get_size(), ": ", P.stats(times), " render cpu ", snappedf(render.x, 0.01), " gpu ", snappedf(render.y, 0.01),
		" | draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), ", nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if P.arg("scripts", false):
		_script_costs()
	quit()


## Every processing script's _process / _physics_process, called 100 times each, slowest first.
func _script_costs() -> void:
	var rows := []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node == root or node.get_script() == null:
			continue
		for m: String in ["_process", "_physics_process"]:
			var on := node.is_processing() if m == "_process" else node.is_physics_processing()
			if not on or not node.has_method(m):
				continue
			var t0 := Time.get_ticks_usec()
			for i in 100:
				node.call(m, 1.0 / 60.0)
			rows.append([float(Time.get_ticks_usec() - t0) / 100.0, "%s %s" % [node.get_path(), m]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var total := 0.0
	for r: Array in rows:
		total += r[0]
	print("FRAMES   all scripts: ", snappedf(total / 1000.0, 0.001), " ms per frame (", rows.size(), " updates); slowest:")
	for r: Array in rows.slice(0, 15):
		print("FRAMES     ", snappedf(r[0], 0.1), " us  ", r[1])
