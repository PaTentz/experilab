extends SceneTree
## A crowd in the hall where you choose who you fight, on the owner's MAIN settings (read only): the empty hall, them at you (nothing hurts you), all of them
## killed in one tick, and their bodies after that. Frames and physics ticks timed by the wall clock.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/lineup.gd -- --lab-defaults lineup=tenpin,potluck n=30
## lineup: files in resources/lineups, one after the other; n: how many of its first kind come (0 = as in the file); seconds: how long the fight is timed;
## how: what kills them (punch, blast, hit); scripts=1: what each script's update costs in the fight, added up per file; slow=1: each tick over 16 ms.
const P := preload("res://tests/perf/perf.gd")
const COSTS := preload("res://tests/perf/crowd.gd")
const HALL := 34

var _player: Node3D
var _arena: Node


func _initialize() -> void:
	if not P.guard(self):
		return
	var main: Node = await P.boot(self, HALL, 60)
	load("res://tests/helpers/suite.gd").new(self)._their_values(root.get_node("Lab").preset_folder + "/MAIN.json")
	Engine.max_fps = 0
	_player = main.get_node("Player")
	_player.set("invulnerable", true)
	_arena = main.find_children("*", "PickArena", true, false)[0]
	for f: Node in _up():
		f.free()
	await _time("the empty hall", 3.0)
	for which: String in str(P.arg("lineup", "tenpin")).split(","):
		await _one(which)
	quit()


func _one(which: String) -> void:
	var line: Resource = load("res://resources/lineups/%s.tres" % which).duplicate(true)
	if P.arg("n", 0) > 0:
		line.who[0].count = P.arg("n", 0)
	_arena.lineups.assign([line])
	_arena.bring(0)
	for i in 180:
		_lap()
		await physics_frame
	var here := _up().size()
	await _time("%s: %d at you" % [which, here], float(P.arg("seconds", 8.0)))
	if P.arg("scripts", false):
		COSTS._script_costs(root)
	var combat: Script = load("res://scripts/combat/combat.gd")
	var how: String = P.arg("how", "blast")
	await _time("%s: all killed at once (%s)" % [which, how], 2.0, func() -> void:
		for f: Node3D in _up():
			combat.strike(f, how, 9999.0, combat.center(f)))
	await _time("%s: their bodies" % which, 3.0)
	_arena.lineups.assign([load("res://resources/lineups/jack.tres")])
	_arena.bring(0)   # (the bodies go with that)
	for f: Node in _up():
		f.queue_free()
	for i in 60:
		await physics_frame


func _up() -> Array:
	return _arena.find_children("*", "Fighter", true, false).filter(func(f: Node) -> bool: return not f.is_queued_for_deletion() and not f.health.is_dead)


# You run round among them, looking at the middle of them.
func _lap() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var all := _up()
	if all.is_empty():
		return
	var mid: Vector3 = all.reduce(func(sum: Vector3, f: Node3D) -> Vector3: return sum + f.global_position, Vector3.ZERO) / all.size()
	P.look(_player, mid + Vector3.UP)
	var keep := Vector3(cos(t), 0, sin(t)) * 9.0
	_player.velocity = (keep - Vector3(_player.global_position.x, 0, _player.global_position.z)).limit_length(1.0) * 12.0 + Vector3.UP * _player.velocity.y


func _time(what: String, seconds: float, first := Callable()) -> void:
	var ticks: Array[float] = []
	var frames: Array[float] = []
	var gpu := 0.0
	var start := [-1]
	var on_tick := func() -> void: start[0] = Time.get_ticks_usec()
	physics_frame.connect(on_tick)
	var last := Time.get_ticks_usec()
	var until := last + int(seconds * 1e6)
	if first.is_valid():
		first.call()
		print("    (the blows themselves: %.1f ms)" % ((Time.get_ticks_usec() - last) / 1000.0))
	while Time.get_ticks_usec() < until:
		_lap()
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		if start[0] >= 0:
			ticks.append((now - int(start[0])) / 1000.0)
			start[0] = -1
			if P.arg("slow", false) and ticks[-1] > 16.0:
				print("    a slow tick: %.1f ms, %d ticks in" % [ticks[-1], ticks.size()])
		gpu += P.render_ms(self).y
	physics_frame.disconnect(on_tick)
	print("LINEUP %s\n    frames %s\n    ticks  %s\n    gpu %.2f ms, bodies %d" % [what, P.stats(frames), P.stats(ticks), gpu / maxi(frames.size(), 1),
		load("res://scripts/fx/dead/dead_bodies.gd").all.size()])
