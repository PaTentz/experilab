extends SceneTree
## What dead bodies you can go on hitting cost (scripts/fx/dead/), on the owner's MAIN settings (read only): `n` Rawhides killed in front of you in
## VERTIGO, then hit. For each step: frame times, the slowest frame, and how many pieces there are. Hidden, so the PC is measured and not the window:
##   powershell -NoProfile -ExecutionPolicy Bypass -File tools/quiet_run.ps1 <out.txt> 90 <Godot> --path . --resolution 1920x1080 -s tests/perf/dead_bodies.gd -- --lab-defaults
##   n=8       how many bodies
##   cuts=4    how often each is sliced with the sword's cut

var _perf := load("res://tests/perf/perf.gd") as GDScript
var _you: Node3D
var _all: Array


func _initialize() -> void:
	if not _perf.guard(self):
		return
	var main: Node = await _perf.boot(self, 7, 120)
	var lab := root.get_node("Lab")
	lab.call("start_from", (load("res://scripts/lab/tuning_files.gd") as GDScript).call("read", String(lab.get("preset_folder")) + "/MAIN.json"))
	lab.call("_apply_all")
	_you = main.get_node("Player")
	_you.set("invulnerable", true)
	var n: int = _perf.arg("n", 8)
	root.get_node("Fx").set("max_dead_bodies", maxi(n, 10))
	_all = (load("res://scripts/fx/dead/dead_bodies.gd") as GDScript).get("all")
	var look: Resource = (load("res://resources/fx/kills/beast.tres") as Resource).get("body")
	look.set("hits_to_burst", 100.0)
	look.set("stay_time", 120.0)
	var at := _you.global_position
	_perf.look(_you, at + Vector3(0.0, 0.5, -9.0))
	var alive := []
	for i in n:
		var f: Node3D = (load("res://scenes/enemies/beast.tscn") as PackedScene).instantiate()
		f.set("brain_on", false)
		main.add_child(f)
		f.global_position = at + Vector3((i % 4 - 1.5) * 3.2, 0.0, -7.0 - 4.0 * (i / 4))
		alive.append(f)
	await _wait(60)
	await _time("%d alive, standing" % n, 150)
	await _time("all die at once", 60, func() -> void:
		for f: Node3D in alive:
			f.get("health").call("take_damage", 9999.0, f.global_position + Vector3.UP, false))
	await _wait(120)
	await _time("dead, lying still", 150)
	await _time("each is shot", 60, func() -> void: _hit("shot"))
	var cuts: int = _perf.arg("cuts", 4)
	for i in cuts:
		await _time("each is cut, time %d" % (i + 1), 45, func() -> void: _hit("cut"))
	await _wait(60)
	await _time("lying in pieces", 150)
	await _time("all thrown at once", 60, func() -> void: _hit("punch"))
	look.set("hits_to_burst", 1.0)
	await _time("all burst at once", 60, func() -> void: _hit("shot"))
	await _time("only blood left", 100)
	quit()


func _hit(how: String) -> void:
	for b: Node3D in _all.duplicate():
		var p: Node3D = b.call("nearest_piece", _you.global_position + Vector3.UP)
		var fwd := Vector3.FORWARD
		var hit: RefCounted = (load("res://scripts/combat/hit_info.gd") as GDScript).call("make", 10.0, fwd, how)
		var mid: Vector3 = (b.get("first") as Node3D).call("middle")
		hit.set("at", mid)
		if how == "cut":
			b.set("ground", 1.7)
			hit.set("cut", (load("res://scripts/combat/blade_cut.gd") as GDScript).call("make", mid, Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.2).normalized(), Vector3.RIGHT, Color.ORANGE))
		elif how == "punch":
			hit.set("throws", fwd)
		b.call("take", hit, p)


func _time(what: String, frames: int, doing := Callable()) -> void:
	var times := []
	var t := Time.get_ticks_usec()
	if doing.is_valid():
		doing.call()
		print("  (the hits themselves: %.1f ms)" % ((Time.get_ticks_usec() - t) / 1000.0))
	var gpu := 0.0
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - t) / 1000.0)
		t = now
		gpu += (_perf.render_ms(self) as Vector2).y / frames
	var pieces := 0
	for b: Node in _all:
		pieces += (b.get("pieces") as Array).size()
	print("%-24s %s  gpu %.2f  bodies %d pieces %d" % [what, _perf.stats(times), gpu, _all.size(), pieces])


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
