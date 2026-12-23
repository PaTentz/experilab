extends SceneTree
## Hundreds of the enemies' plain shots in the air at once, the old way (a node each) and the new (ShotField): what they cost, and do they look the same.
##   mode=7  where   main=1  on the owner's MAIN settings (read only)   shots=100,300,1000  how many at once   ways=0,1  0 = a node each, 1 = together   secs=4
##   guard=1  your guard is up all the time (it looks for shots every tick)
##   kinds=circler,crawler,growing_orb,mine,sticking_orb,pod,blade_back  these files instead of the usual ones
##   things=50  no shots: this many lasers, then a third as many floors that spread and solids you stand on
##   out=<path>  no measuring: a picture of every kind in flight, <path>_0.png and <path>_1.png
## Run it hidden: tools/quiet_run.ps1 "<out.txt>" 90 --path . --resolution 1920x1080 -s tests/perf/shot_storm.gd -- --lab-defaults main=1

const KINDS: PackedStringArray = ["bolt", "bouncer", "curver", "fire_bolt", "frost_orb", "heavy", "orb", "pellet", "rocket_orb", "shock_orb", "stop_go", "water_orb", "weaver", "wisp", "rock", "drop"]

var _perf: GDScript
var _field: GDScript
var _shot: GDScript
var _main: Node
var _you: Node3D
var _defs: Array = []
var _by: Node3D   # (who fired them: what circles needs somebody to circle)
var _want := 0
var _began := 0
var _in_ticks := 0
var _ticks := 0


func _initialize() -> void:
	_perf = load("res://tests/perf/perf.gd")
	if not _perf.guard(self):
		return
	_main = await _perf.boot(self, _perf.arg("mode", 7), 90)
	_you = _main.get_node("Player")
	if _perf.arg("main", false):
		var lab := root.get_node("Lab")
		lab.call("start_from", (load("res://scripts/lab/tuning_files.gd") as GDScript).call("read", String(lab.get("preset_folder")) + "/MAIN.json"))
		lab.call("_apply_all")
	_you.set("invulnerable", true)
	_field = load("res://scripts/projectiles/shot_field.gd")
	_shot = load("res://scripts/projectiles/shot.gd")
	_shot.set("max_alive", 5000)
	var kinds := String(_perf.arg("kinds", ""))
	if kinds != "":
		_by = Node3D.new()
		_main.add_child(_by)
		_by.global_position = _you.global_position + Vector3(0, 3, -9)
	for k in (KINDS if kinds == "" else PackedStringArray(kinds.split(","))):
		_defs.append(load("res://resources/enemies/shots/%s.tres" % k))
	if String(_perf.arg("out", "")) != "":
		await _pictures(String(_perf.arg("out", "")))
		quit()
		return
	if _perf.arg("things", 0) > 0:
		await _things(_perf.arg("things", 0))
		quit()
		return
	physics_frame.connect(func() -> void:
		if _began == 0:
			_began = Time.get_ticks_usec()
		_ticks += 1
		_keep_up())
	process_frame.connect(func() -> void:
		if _began > 0:
			_in_ticks += Time.get_ticks_usec() - _began
			_began = 0)
	for n: String in String(_perf.arg("shots", "0,100,300,1000")).split(","):
		for way: String in String(_perf.arg("ways", "0,1")).split(","):
			await _measure(int(n), way == "1")
	quit()


func _measure(n: int, together: bool) -> void:
	_want = 0
	(load("res://scripts/projectiles/volley.gd") as GDScript).call("clear_all", self)
	await create_timer(0.3).timeout
	_field.set("on", together)
	if _perf.arg("guard", false):
		_you.get("sword").set("force_guard", true)
	seed(3)
	_want = n
	await create_timer(2.0).timeout
	_in_ticks = 0
	_ticks = 0
	var secs: float = _perf.arg("secs", 4.0)
	var from := Time.get_ticks_usec()
	var last := from
	var frames: Array = []
	var flew := 0
	while Time.get_ticks_usec() - from < secs * 1000000.0:
		await process_frame
		frames.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		flew += int(_shot.get("alive"))
	print("STORM %4d %s: %d in the air, %d fps, a tick %.2f ms, slowest 1%% of frames %.1f ms" % [n, "together" if together else "a node each", flew / frames.size(),
		frames.size() / ((last - from) / 1000000.0), _in_ticks / 1000.0 / maxi(_ticks, 1), _perf.stats(frames)["p99"]])


# As many as asked for, from all round, most past you.
func _keep_up() -> void:
	for i in mini(_want - int(_shot.get("alive")), 60):
		var a := randf() * TAU
		var at := _you.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(12, 24) + Vector3.UP * randf_range(1.5, 7)
		var def: Resource = _defs[randi() % _defs.size()]
		var way := (_you.global_position + Vector3(randf_range(-12, 12), randf_range(0.5, 6), randf_range(-12, 12)) - at).normalized()
		_fire(def, at, way * float(def.get("speed")))


func _fire(def: Resource, at: Vector3, velocity: Vector3) -> void:
	if _field.call("fire", _main, def, _by, _you, at, velocity):
		return
	var s: Node3D = _shot.new()
	s.set("def", def)
	s.set("target", _you)
	s.set("shooter", _by)
	s.set("spawn_at", at)
	s.set("velocity", velocity)
	_main.add_child(s)


# Lasers, floors that spread, solids: frames with none, with n lasers that turn and follow, with a third as many floors, solids.
func _things(n: int) -> void:
	var here := _you.global_position
	var spot := func(i: int, far: float) -> Vector3: return here + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (3.0 + far * i / n) + Vector3.UP * 1.2
	var beams := [load("res://resources/enemies/beams/following_beam.tres").duplicate(), load("res://resources/enemies/beams/sweeping_beam.tres").duplicate()]
	var beam: GDScript = load("res://scripts/projectiles/beam.gd")
	for b: Resource in beams:
		b.set("burn_time", 60.0)
	var make := {
		"nothing": func(_i: int) -> void: pass,
		"lasers": func(i: int) -> void:
			var v: Resource = load("res://scripts/projectiles/volley_def.gd").new()
			v.set("shot", beams[i % 2])
			beam.call("fire", v, _main, null, null, _you, spot.call(i, 20.0), (here - spot.call(i, 20.0)).normalized()),
		"floors that spread": func(i: int) -> void:
			if i % 3 == 0:
				_fire(load("res://resources/enemies/shots/rot_flask.tres"), spot.call(i, 15.0), Vector3.DOWN * 15.0),
		"solids": func(i: int) -> void:
			if i % 3 == 0:
				_fire(load("res://resources/enemies/shots/pillar_seed.tres"), spot.call(i, 15.0), Vector3.DOWN * 20.0)}
	for what: String in make:
		(load("res://scripts/projectiles/volley.gd") as GDScript).call("clear_all", self)
		await create_timer(0.5).timeout
		for i in n:
			make[what].call(i)
		await create_timer(1.5).timeout
		var frames: Array = []
		var last := Time.get_ticks_usec()
		var from := last
		while last - from < 2500000:
			await process_frame
			frames.append((Time.get_ticks_usec() - last) / 1000.0)
			last = Time.get_ticks_usec()
		print("STORM %s: %d there, %d fps, slowest 1%% of frames %.1f ms" % [what, get_nodes_in_group("enemy_things").size(), frames.size() / ((last - from) / 1000000.0), _perf.stats(frames)["p99"]])


# Every kind side by side before you, a moment after it was fired, bolts at all angles; the same both ways.
func _pictures(path: String) -> void:
	for together: bool in [false, true]:
		(load("res://scripts/projectiles/volley.gd") as GDScript).call("clear_all", self)
		await create_timer(1.0).timeout
		_field.set("on", together)
		var cam := _you.get("camera") as Camera3D
		var side := cam.global_basis.x
		var ahead := -cam.global_basis.z
		for i in _defs.size():
			var at := cam.global_position + ahead * 7.0 + side * ((i % 8) * 1.3 - 4.5) + Vector3.UP * (2.2 if i < 8 else 0.7)
			_fire(_defs[i], at, (side * 0.4 + Vector3.UP * 0.3 + ahead).normalized() * 3.0)
			_fire(_defs[0], at + Vector3.UP * 0.75, side.rotated(ahead, i * 0.4) * 0.3)
		for i in 9:
			await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [path, int(together)])
	print("STORM pictures: %s_0.png, %s_1.png" % [path, path])
