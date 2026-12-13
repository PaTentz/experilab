extends SceneTree
## A long boss fight: you shoot the boss nonstop (rifle, shotgun, rail in turns) and punch,
## the boss kept alive, for `secs`. Measures frame times and watches for leaks: objects,
## nodes and resources sampled every 10 s should level off, not keep climbing.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/boss_stress.gd -- --lab-defaults mode=8 secs=90
## Says INVALID if your shots never hit or the boss died.
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var mode: int = P.arg("mode", 8)
	var secs: float = P.arg("secs", 60.0)
	var main: Node = await P.boot(self, mode)
	var combat = load("res://scripts/combat/combat.gd")   # (by path: naming it would compile it before the autoloads exist)
	var player: Node = main.get_node("Player")
	player.set("invulnerable", true)
	var gun: Node = player.get("gun")
	var hits := [0]
	gun.connect("hit_confirmed", func(_r: Object) -> void: hits[0] += 1)
	var samples := []
	var times: Array[float] = []
	var weapons := [0, 1, 2]
	var start := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var next_sample := 0.0
	while Time.get_ticks_msec() - start < secs * 1000.0:
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if t >= next_sample:
			next_sample += 10.0
			samples.append([int(t), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
		P.keep_boss_up(self)
		var w: int = weapons[int(t / 6.0) % weapons.size()]
		var ars: Object = player.get("arsenal")
		if int(ars.get("weapon")) != w:
			ars.call("switch_to", w)
		var target := get_first_node_in_group("boss")
		if target != null:
			P.look(player, combat.center(target))
		if w == 2:
			gun.set("charging", true)
		if not gun.call("try_fire") and int(gun.get("ammo")) <= 0 and not gun.get("reloading"):
			gun.call("start_reload")
		if int(t * 3.0) % 4 == 0:
			player.get("melee").call("punch")
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var why := []
	if hits[0] == 0: why.append("your shots never hit")
	if get_first_node_in_group("boss") == null: why.append("no boss in this mode")
	elif not P.boss_alive(self): why.append("the boss died")
	print("BOSS mode ", mode, " ", int(secs), " s  ", "OK" if why.is_empty() else "** INVALID: %s **" % ", ".join(why), " | your hits ", hits[0], " | frames ", P.stats(times))
	print("BOSS   growth every 10 s [s, objects, nodes, resources]: ", samples)
	quit()
