extends SceneTree
## What it costs to make one enemy of each kind, step by step (ms, the mean of 10): new(),
## copying its kind's Lab knobs, handing it to the Lab, and add_child (its _ready: the body).
##   godot --path . -s res://tests/perf/enemy_build.gd -- --lab-defaults
## (Was ~1.2 ms per enemy before the shared Shapes; ~0.15 ms after.)
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var main: Node = await P.boot(self, 8, 120)
	var enc: Node = load("res://scripts/game/encounters.gd").new()
	enc.set("max_active", 0)
	main.add_child(enc)
	await process_frame
	var lab := root.get_node("Lab")
	var scripts := {"charger": "rusher", "brute": "bulwark", "sniper": "lancer", "mortar": "mortar", "floater": "wisp", "hunters": "hunter_pack"}
	for kind: String in scripts:
		var tot := [0.0, 0.0, 0.0, 0.0]
		for i in 10:
			var t0 := Time.get_ticks_usec()
			var e: Node3D = load("res://scripts/enemies/circuit/%s.gd" % scripts[kind]).new()
			if kind == "hunters":
				e.set("size", 3)
				e.set("prepare", Callable(enc, "_tune"))
			e.set("respawns", false)
			var t1 := Time.get_ticks_usec()
			var tpl: Node = enc.get("templates").get(enc.call("_group_of", e))
			if tpl != null:
				for k: StringName in enc.call("_knobs_of", tpl):
					e.set(k, tpl.get(k))
			var t2 := Time.get_ticks_usec()
			if tpl != null:
				lab.call("adopt", tpl, e)
			var t3 := Time.get_ticks_usec()
			e.position = Vector3(randf() * 20.0, 0.1, randf() * 20.0)
			enc.add_child(e)
			var t4 := Time.get_ticks_usec()
			for j in 4:
				tot[j] += [t1 - t0, t2 - t1, t3 - t2, t4 - t3][j]
		print("BUILD ", kind, ": total ", snappedf((tot[0] + tot[1] + tot[2] + tot[3]) / 10000.0, 0.01), " ms  (new ", snappedf(tot[0] / 10000.0, 0.01),
			", knobs ", snappedf(tot[1] / 10000.0, 0.01), ", Lab ", snappedf(tot[2] / 10000.0, 0.01), ", body ", snappedf(tot[3] / 10000.0, 0.01), ")")
	quit()
