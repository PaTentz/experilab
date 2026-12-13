extends RefCounted
## Shared bits for the performance scripts in tests/perf (run them with tests/run_perf.sh).
## Each one is a SceneTree script run in a real window (it draws), with vsync off, timing
## frames by the wall clock. (Performance.TIME_PROCESS is no good for this: it read ~12 ms
## while the game ran at 180 fps.)
## They must run with  -- --lab-defaults : without it the Lab saves the mode they pick as
## your play mode, and every run is recorded to lab/runs, pushing out your real recordings
## (only the newest 40 are kept). guard() refuses to start without it.


## key=value arguments after "--" (e.g. -- --lab-defaults mode=8 enemies=60).
static func arg(name: String, fallback: Variant) -> Variant:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			var v := a.substr(name.length() + 1)
			match typeof(fallback):
				TYPE_INT: return int(v)
				TYPE_FLOAT: return float(v)
				TYPE_BOOL: return v == "1" or v == "true"
			return v
	return fallback


## False (and says why) when the run would touch your saved Lab settings or recordings.
static func guard(tree: SceneTree) -> bool:
	if OS.get_cmdline_user_args().has("--lab-defaults"):
		return true
	printerr("PERF refused: run with  -- --lab-defaults  (otherwise it saves your play mode and pushes out your run recordings)")
	tree.quit(1)
	return false


## Loads the game in `mode` (a Modes id), uncapped, and lets it settle. Returns the main scene.
static func boot(tree: SceneTree, mode: int, settle_frames := 200) -> Node:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 2:
		await tree.process_frame
	RenderingServer.viewport_set_measure_render_time(tree.root.get_viewport_rid(), true)
	tree.root.get_node("Lab").choose_mode(mode)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	tree.current_scene = main
	for i in settle_frames:
		await tree.process_frame
	return main


## Frame times (ms) -> {avg, p50, p99, max, over16} (over16: frames slower than 60 fps).
static func stats(times: Array) -> Dictionary:
	var s := times.duplicate()
	s.sort()
	var n := maxi(s.size(), 1)
	var sum := 0.0
	var over := 0
	for t: float in s:
		sum += t
		if t > 16.7:
			over += 1
	return {"avg": snappedf(sum / n, 0.01), "p50": snappedf(s[n / 2], 0.01), "p99": snappedf(s[int(n * 0.99)], 0.01),
		"max": snappedf(s[-1], 0.1), "over16": "%d/%d" % [over, s.size()]}


## Point the player's view at a spot.
static func look(player: Node, at: Vector3) -> void:
	var d: Vector3 = at - (player.get("head") as Node3D).global_position
	(player as Node3D).rotation.y = atan2(-d.x, -d.z)
	(player.get("head") as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Render time of the last frame, CPU and GPU (ms).
static func render_ms(tree: SceneTree) -> Vector2:
	var vp := tree.root.get_viewport_rid()
	return Vector2(RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp))


## Keeps a boss at full health (it's part of the load; a dead boss ends the run).
static func keep_boss_up(tree: SceneTree) -> void:
	var b := tree.get_first_node_in_group("boss")
	var hc: Node = b.get_node_or_null("HealthComponent") if b != null else null
	if hc != null:
		hc.set("health", hc.get("max_health"))


static func boss_alive(tree: SceneTree) -> bool:
	var b := tree.get_first_node_in_group("boss")
	if b == null:
		return true
	var hc: Node = b.get_node_or_null("HealthComponent")
	return hc == null or not bool(hc.get("is_dead"))
