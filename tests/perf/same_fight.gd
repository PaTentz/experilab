extends SceneTree
## The very same fight against a crowd of real enemies in VERTIGO, tick by tick, on the owner's MAIN settings (read only): to change the
## enemies' code and see that they fight as they did (written down and compared), and what it saves (timed). Run by tests/same_fight.sh.
##   out=<file>  where it's written   kinds=a,b each=2 far=0  who, how many of each, how many metres further off   tickets=0  how many attack at once (0 = as MAIN has it)
##   ticks=1200 seed=7   time=1  only timed, nothing written   costs=1  what each script takes, slowest first
##   new_shots=1  with the Lab's New Enemy Shots
##   new=<file>  a list of files that weren't there before (res:// paths, one a line): moves among them are left out, both ways
##   old=<folder>  the scripts in it (their whole path, with __ for each /) instead of the project's
## What differs from run to run whatever the code does is made steady first, in memory: clocks, object ids and random numbers. Bodies that
## bump into each other still settle a millionth of a metre apart now and then, and from there a fight goes its own way: run it again.

const LIKE_LAST_TIME := {   # script -> [[what it says, what it says here]...], and what's added at its end
	"res://scripts/enemies/fighter/fighter.gd": [[["get_instance_id() % 5", "steady_id % 5"], ["\trng.randomize()\n", "\tsteady_id = STEADY[0]\n\tSTEADY[0] += 1\n\trng.seed = steady_id * 7919 + 1\n"]], "\nvar steady_id := 0\nstatic var STEADY := [1]\n"],
	"res://scripts/enemies/fighter/fighter_ground.gd": [[["var mine := f.get_instance_id() % 7", "var mine: int = f.get(&\"steady_id\") % 7"]], ""],
	"res://scripts/enemies/movers/fly_mover.gd": [[["Time.get_ticks_msec() / 1000.0", "Engine.get_physics_frames() / 60.0"], ["f.get_instance_id() % 997", "int(f.get(&\"steady_id\")) % 997"]], ""],
	"res://scripts/enemies/movers/nav_path.gd": [[["randf_range(0.8, 1.2)", "(0.8 + 0.4 * fposmod(sin(pos.x * 12.9 + pos.z * 78.2) * 437.5, 1.0))"]], ""],
	"res://scripts/projectiles/volley.gd": [[["\tvar vo := Volley.new()\n", "\tvar vo := Volley.new()\n\tvo._rng.seed = Engine.get_physics_frames()\n"]], ""],
}
const SETTLED := 120   ## the ticks before this one aren't timed (they come in)

var _began := 0      # when this frame's ticks began
var _in_ticks := 0   # microseconds spent in them
var _frames := 0
var _costs := {}     # "_process some.gd" -> [microseconds, calls]
var _looks := 0


func _initialize() -> void:
	if not _as_before() or not _make_steady():
		quit(1)
		return
	var perf := load("res://tests/perf/perf.gd") as GDScript
	if not perf.guard(self):
		return
	root.get_node("Fx").set("frame_clock", true)
	var main: Node = await perf.boot(self, perf.arg("mode", 7), 60)
	var lab := root.get_node("Lab")
	lab.call("start_from", (load("res://scripts/lab/tuning_files.gd") as GDScript).call("read", String(lab.get("preset_folder")) + "/MAIN.json"))
	lab.call("_apply_all")
	var field := load("res://scripts/projectiles/shot_field.gd") as GDScript
	field.set("on", bool(perf.arg("new_shots", false)))
	var together := 0
	var you := main.get_node("Player") as CharacterBody3D
	you.set("invulnerable", true)
	you.set_physics_process(false)   # (it's walked along by _walk_you)
	you.set_process(false)
	for c: Node in main.find_children("*", "", true, false):   # (the park's people run about on a real clock)
		if is_instance_valid(c) and c.get_script() != null and String((c.get_script() as Script).resource_path).ends_with("/leprechaun_park.gd"):
			c.free()
	await physics_frame
	seed(perf.arg("seed", 7))
	var from := you.global_position
	var foes := _bring_in(main, from, String(perf.arg("kinds", "beast,headsman,hasp,witness,reunion,deepmouth,winch,undertaker,hide,choir")).split(","), perf.arg("each", 2), perf.arg("far", 0.0))
	var fighters := load("res://scripts/enemies/fighter/fighters.gd") as GDScript
	if int(perf.arg("tickets", 0)) > 0:
		fighters.set("attack_tickets", int(perf.arg("tickets", 0)))
	var timed: bool = perf.arg("time", false)
	var costs: bool = perf.arg("costs", false)
	var out: FileAccess = null if timed or costs else FileAccess.open(perf.arg("out", "user://same_fight.txt"), FileAccess.WRITE)
	physics_frame.connect(func() -> void: _began = Time.get_ticks_usec() if _began == 0 else _began)
	process_frame.connect(_count_frame)
	perf.look(you, from + Vector3(0.0, 1.0, -14.0))
	var ticks: int = perf.arg("ticks", 1200)
	var since := 0
	for t in ticks:
		await physics_frame
		seed(t * 31 + 5)
		_walk_you(you, from, t)
		_hit_one(foes, you, t)
		if t == SETTLED:
			since = Time.get_ticks_usec()
			_in_ticks = 0
			_frames = 0
		if costs and t >= SETTLED and t % 20 == 0:
			_look_at_costs()
		if out != null:
			out.store_line(_line(t, fighters))
			together = maxi(together, (field.call("list") as Array).size())
	if out != null:
		out.close()
		print("FIGHT written down, %d fighters at the end, %d shots flew together at most" % [(fighters.call("all") as Array).size(), together])
	if timed:
		var took := Time.get_ticks_usec() - since
		print("FIGHT a tick %.2f ms, a frame %.1f ms (%.0f a second)" % [_in_ticks / 1000.0 / (ticks - SETTLED), took / 1000.0 / _frames, _frames * 1000000.0 / took])
	if costs:
		_tell_costs()
	quit()


# The scripts as they were (old=): their old text in memory, no file is touched.
func _as_before() -> bool:
	var folder := _text_arg("old")
	if folder == "":
		return true
	for file: String in DirAccess.get_files_at(folder):
		var s := load("res://" + file.replace("__", "/")) as GDScript
		s.source_code = FileAccess.get_file_as_string(folder + "/" + file).replace("\r\n", "\n")
		if s.reload(true) != OK:
			printerr("FIGHT %s doesn't work with the rest as it is now: commit in smaller steps" % file)
			return false
	return true


func _text_arg(called: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(called + "="):
			return a.substr(called.length() + 1)
	return ""


func _make_steady() -> bool:
	for path: String in LIKE_LAST_TIME:
		var s := load(path) as GDScript
		var text := s.source_code.replace("\r\n", "\n")
		for swap: Array in LIKE_LAST_TIME[path][0]:
			if not text.contains(swap[0]):
				printerr("FIGHT %s no longer says \"%s\": say in LIKE_LAST_TIME what it says now" % [path, String(swap[0]).strip_edges()])
				return false
			text = text.replace(swap[0], swap[1])
		s.source_code = text + String(LIKE_LAST_TIME[path][1])
		if s.reload(true) != OK:
			return false
	return true


func _bring_in(main: Node, at: Vector3, kinds: PackedStringArray, each: int, far: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var n := kinds.size() * each
	var fresh := FileAccess.get_file_as_string(_text_arg("new")).split("\n") if _text_arg("new") != "" else PackedStringArray()
	for i in n:
		var f := (load("res://scenes/enemies/%s.tscn" % kinds[i % kinds.size()]) as PackedScene).instantiate() as Node3D
		var moves: Array = f.get("def").get("moves")   # (its file's own list, in memory)
		for m: Resource in moves.duplicate():
			if fresh.has(m.resource_path):
				moves.erase(m)
		main.add_child(f)
		var a := TAU * i / n
		f.global_position = at + Vector3(cos(a), 0.0, sin(a)) * (14.0 + 4.0 * (i % 3) + far) + Vector3.UP * 0.5
		out.append(f)
	return out


# You: five seconds each of standing, running round, jumping from side to side, running off and back.
func _walk_you(you: CharacterBody3D, from: Vector3, t: int) -> void:
	var s := t / 60.0
	var to := from
	match int(s / 5.0) % 4:
		1: to += Vector3(cos(s * 1.6) * 7.0, 0.0, sin(s * 1.6) * 7.0)
		2: to += Vector3(sin(s * 0.8) * 12.0, maxf(sin(s * 4.0), 0.0) * 3.0, 0.0)
		3: to += Vector3(0.0, 0.0, sin(s * 2.0) * 10.0)
	var was := you.global_position
	you.global_position = was.move_toward(to, 15.0 / 60.0)
	you.velocity = (you.global_position - was) * 60.0


# One of them after the other takes a hit; some of those push it, throw it up, or knock it down.
func _hit_one(foes: Array[Node3D], you: Node3D, t: int) -> void:
	if t % 40 != 20:
		return
	@warning_ignore("integer_division")
	var f: Node3D = foes[(t / 40) % foes.size()]
	if not is_instance_valid(f) or f.get("health").get("is_dead"):
		return
	var h := (load("res://scripts/combat/hit_info.gd") as GDScript).call("make", 6.0, (f.global_position - you.global_position).normalized(), "test", 0, PackedStringArray(["melee"])) as RefCounted
	h.set("at", f.global_position + Vector3.UP)
	h.set("by", you)
	h.set("push", 6.0 if t % 80 == 20 else 0.0)
	h.set("lift", 5.0 if t % 120 == 20 else 0.0)
	f.call("receive_hit", h)
	if t % 200 == 20:
		f.call("parry_lands", 0.8)


# What all of them do this tick.
func _line(t: int, fighters: GDScript) -> String:
	var line := PackedStringArray([str(t)])
	for f: Node3D in fighters.call("all"):
		var m := f.get("move") as Resource
		line.append("%s|%s|%.5f|%s|%s|%d|%.3f" % [f.get("def").get("title"), f.global_position, f.rotation.y, f.get("situation"), m.get("id") if m != null else &"", f.get("stage"), f.get("health").get("health")])
	line.append("%d shots" % int((load("res://scripts/projectiles/shot.gd") as GDScript).get("alive")))
	return " ; ".join(line)


func _count_frame() -> void:
	_frames += 1
	if _began > 0:
		_in_ticks += Time.get_ticks_usec() - _began
	_began = 0


# Each script does one more step, timed.
func _look_at_costs() -> void:
	_looks += 1
	for c: Node in root.find_children("*", "", true, false):
		if not is_instance_valid(c) or c.get_script() == null or not c.can_process():
			continue
		for what: String in ["_physics_process", "_process"]:
			if not c.has_method(what) or not (c.is_physics_processing() if what == "_physics_process" else c.is_processing()):
				continue
			var began := Time.get_ticks_usec()
			c.call(what, 1.0 / 60.0)
			var row: Array = _costs.get_or_add("%s %s" % [what, (c.get_script() as Script).resource_path.get_file()], [0, 0])
			row[0] += Time.get_ticks_usec() - began
			row[1] += 1


func _tell_costs() -> void:
	var names := _costs.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _costs[a][0] > _costs[b][0])
	for k: String in names.slice(0, 30):
		print("FIGHT %5.0f us  %5.1f of them, %5.1f us each  %s" % [float(_costs[k][0]) / _looks, float(_costs[k][1]) / _looks, float(_costs[k][0]) / _costs[k][1], k])
