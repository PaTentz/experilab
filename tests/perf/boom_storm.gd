extends SceneTree
## What many explosions and hits at once cost, on the owner's MAIN settings (read only), and what each part of an explosion takes of it. No enemies.
##   "$GODOT" --path . --resolution 1920x1080 -s tests/perf/boom_storm.gd -- --lab-defaults --no-mouse
##   mode=7       the place (a Modes id: 7 VERTIGO, 1 the empty arena)
##   runs=a,b,... what's timed, each for `secs`: <explosions a second>[-part-part] (part: smoke, fire, sparks, ring, light, shake, throw: left out; puffs: one puff of smoke), or
##                p<hits a second> (the round flash every shot ends with)
##   close=1      the explosions right round your head instead of 6 to 20 m ahead
const LOOKS := ["barrel", "bomb", "fire_arrow", "gunner_oil", "gunner_rock", "gunner_star", "mine", "grenade"]

var _perf := load("res://tests/perf/perf.gd") as GDScript
var _fx: Node
var _you: Node3D
var _looks: Array[Resource] = []
var _booms := 0.0
var _puffs := 0.0
var _owed := Vector2.ZERO
var _dark := false
var _close := false
var _began := 0       # when this frame's scripts began
var _drew := 0        # ...and its drawing
var _scripts := 0     # microseconds in each, all frames together
var _drawing := 0


func _initialize() -> void:
	if not _perf.guard(self):
		return
	var main: Node = await _perf.boot(self, _perf.arg("mode", 7), 120)
	var lab := root.get_node("Lab")
	lab.call("start_from", (load("res://scripts/lab/tuning_files.gd") as GDScript).call("read", String(lab.get("preset_folder")) + "/MAIN.json"))
	lab.call("_apply_all")
	_fx = root.get_node("Fx")
	_you = main.get_node("Player")
	_you.set("invulnerable", true)
	_close = _perf.arg("close", false)
	_perf.look(_you, _you.global_position + Vector3(0.0, 2.0, -14.0))
	physics_frame.connect(_burst)
	process_frame.connect(func() -> void: _began = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func() -> void:
		_drew = Time.get_ticks_usec()
		_scripts += _drew - _began)
	# (Drawn on a core of its own, the scripts' part holds the wait for the picture before too: --render-thread safe to see them alone.)
	if not Swarm.apart:
		RenderingServer.frame_post_draw.connect(func() -> void: _drawing += Time.get_ticks_usec() - _drew)
	for run: String in String(_perf.arg("runs", "0,30,30-smoke,30-fire,30-sparks,30-ring,30-light,p300")).split(","):
		await _time(run)
	quit()


func _time(run: String) -> void:
	var parts := run.split("-")
	var left_out := parts.slice(1)
	_looks.clear()
	for l: String in LOOKS:
		var look := (load("res://resources/fx/explosions/%s_explosion.tres" % l) as Resource).duplicate() as Resource
		if left_out.has("smoke"):
			look.set("explosion_smoke", 0.0)
		if left_out.has("fire"):
			look.set("explosion_core_size", 0.0)
			look.set("explosion_opacity", 0.0)
		if left_out.has("sparks"):
			look.set("sparks", null)
		if left_out.has("ring"):
			look.set("explosion_ring", 0.0)
		if left_out.has("shake"):
			look.set("explosion_shake", 0.0)
		if left_out.has("throw"):
			look.set("explosion_throws", false)
		if left_out.has("puffs"):
			look.set("explosion_smoke_puffs", 1)
		_looks.append(look)
	_dark = left_out.has("light")
	seed(5)
	_owed = Vector2.ZERO
	_puffs = float(parts[0].trim_prefix("p")) if parts[0].begins_with("p") else 0.0
	_booms = 0.0 if parts[0].begins_with("p") else float(parts[0])
	await create_timer(2.0).timeout
	var from := Time.get_ticks_usec()
	var last := from
	var times: Array = []
	var card := 0.0
	_scripts = 0
	_drawing = 0
	var secs: float = _perf.arg("secs", 3.0)
	while Time.get_ticks_usec() - from < secs * 1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		var drawn: Vector2 = _perf.render_ms(self)
		card += drawn.y
		if Swarm.apart:
			_drawing += roundi(drawn.x * 1000.0)
	print("BOOM %-14s %3d fps, a frame %5.2f ms (slowest 1%%: %5.1f), scripts and tweens %5.2f, drawing %5.2f, the graphics card %5.2f, %d nodes" % [run, times.size() / ((last - from) / 1000000.0), (last - from) / 1000.0 / times.size(),
		_perf.stats(times)["p99"], _scripts / 1000.0 / times.size(), _drawing / 1000.0 / times.size(), card / times.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	_booms = 0.0
	_puffs = 0.0
	await create_timer(1.5).timeout


func _burst() -> void:
	_owed += Vector2(_booms, _puffs) / 60.0
	while _owed.x >= 1.0:
		_owed.x -= 1.0
		_fx.call("explosion", _spot(), randf_range(3.0, 5.0), Color(1.0, 0.5, 0.2), _looks[randi() % _looks.size()])
		if _dark:
			for n: Node in (_fx.get("stage") as Node).get_children():
				if n is OmniLight3D:
					(n as OmniLight3D).visible = false
	while _owed.y >= 1.0:
		_owed.y -= 1.0
		_fx.call("impact", _spot(), Color.from_hsv(randi() % 8 / 8.0, 0.6, 1.0), 1.2)


func _spot() -> Vector3:
	var ahead := -_you.global_basis.z
	if _close:
		return _you.global_position + ahead.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 4.0) + Vector3.UP * randf_range(0.5, 2.5)
	return _you.global_position + ahead.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(6.0, 20.0) + Vector3.UP * randf_range(0.3, 4.0)
