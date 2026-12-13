extends SceneTree
## The heavy screen: `enemies` enemies of every kind placed IN FRONT of you (10-25 m, in a
## cone you're looking at) and all engaged, the boss (if the mode has one) kept alive and
## running, you firing rifle / shotgun / rail in turns and punching what gets close, the view
## panning across the crowd. Every kill is replaced at once. Measures frame times, the cost of
## the crowd appearing, and each enemy kind's update.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/crowd.gd -- --lab-defaults enemies=60 secs=30 mode=8 shot=C:/tmp/crowd.png
## It checks it was a real fight: shots hit, things died, enemies hit you back, shots were
## flying, at least 5 kinds were out, the boss stayed up. If not, it says INVALID (numbers
## from an empty screen mean nothing). shot=path saves a screenshot halfway to look at.
const P := preload("res://tests/perf/perf.gd")
const KINDS := ["charger", "charger", "brute", "sniper", "mortar", "floater", "hunters"]

var main: Node
var enc: Node
var player: Node
var center := Vector3.ZERO
var fwd := Vector3.FORWARD
var mine: Array = []


func _initialize() -> void:
	if not P.guard(self):
		return
	var want: int = P.arg("enemies", 30)
	var secs: float = P.arg("secs", 30.0)
	var shot: String = P.arg("shot", "")
	main = await P.boot(self, P.arg("mode", 8))
	player = main.get_node("Player")
	enc = get_first_node_in_group("encounters")
	if enc == null:   # a boss arena: an Encounters node only to build enemies with
		enc = load("res://scripts/game/encounters.gd").new()
		main.add_child(enc)
	enc.set("max_active", 0)   # the level sends none of its own; this test places them
	center = (player as Node3D).global_position
	var boss := get_first_node_in_group("boss") as Node3D
	if boss != null:   # face the field (the boss runs through it)
		var to := boss.global_position - center
		(player as Node3D).rotation.y = atan2(-to.x, -to.z)
		await physics_frame
	fwd = -(player as Node3D).global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()

	# The crowd appears all at once: what that costs.
	var t0 := Time.get_ticks_usec()
	while _count() < want:
		_spawn_one()
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var after := 0.0
	var lf := Time.get_ticks_usec()
	for i in 60:
		await process_frame
		var nf := Time.get_ticks_usec()
		after = maxf(after, (nf - lf) / 1000.0)
		lf = nf

	var hits := [0]
	var took := [0]
	player.get("gun").connect("hit_confirmed", func(_r: Object) -> void: hits[0] += 1)
	player.connect("hurt", func(_a: float) -> void: took[0] += 1)
	var kills := 0
	var times: Array[float] = []
	var render := Vector2.ZERO
	var fly_max := 0
	var fx_max := 0
	var spikes := []
	var gun: Node = player.get("gun")
	var start := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var shot_done := false
	while Time.get_ticks_msec() - start < secs * 1000.0:
		var t := (Time.get_ticks_msec() - start) / 1000.0
		player.set("health", player.get("max_health"))   # you stay up, but their hits still land (counted)
		P.keep_boss_up(self)
		var before := mine.size()
		_count()
		var killed := before - mine.size()
		kills += killed
		var made := 0
		while _count() < want:
			_spawn_one()
			made += 1
		var nearest := 1e9
		for e: Node in get_nodes_in_group("enemies"):
			if "aggro" in e:
				e.set("aggro", true)
			nearest = minf(nearest, (e as Node3D).global_position.distance_to((player as Node3D).global_position))
		var sweep := fwd.rotated(Vector3.UP, 0.35 * sin(t * 0.8))   # pan across the crowd
		P.look(player, (player.get("head") as Node3D).global_position + sweep * 20.0 + Vector3.DOWN * 1.2)
		var w := int(t / 5.0) % 3   # rifle, shotgun, rail
		var ars: Object = player.get("arsenal")
		if int(ars.get("weapon")) != w:
			ars.call("switch_to", w)
		if w == 2:
			gun.set("charging", true)
		if not gun.call("try_fire") and int(gun.get("ammo")) <= 0 and not gun.get("reloading"):
			gun.call("start_reload")
		if nearest < 3.0:
			player.get("melee").call("punch")
		var pf0 := Engine.get_physics_frames()
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		times.append(ms)
		var r := P.render_ms(self)
		render += r
		if ms > 16.7:   # what that frame was doing
			spikes.append({"t": snappedf(t, 0.01), "ms": snappedf(ms, 0.1), "made": made, "killed": killed, "gun": w,
				"physics_steps": Engine.get_physics_frames() - pf0, "render_cpu": snappedf(r.x, 0.1), "gpu": snappedf(r.y, 0.1)})
		fly_max = maxi(fly_max, get_nodes_in_group("projectiles").size() + get_nodes_in_group("mortar_shells").size())
		var fxw: Node = root.get_node("Fx").call("world")
		fx_max = maxi(fx_max, fxw.get_child_count() if fxw != null else 0)
		if shot != "" and not shot_done and t > secs * 0.5:
			shot_done = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shot)
			last = Time.get_ticks_usec()
	render /= maxi(times.size(), 1)

	var kinds := {}
	for e: Node in get_nodes_in_group("enemies"):
		kinds[(e.get_script() as Script).resource_path.get_file()] = true
	var why := []
	if hits[0] == 0: why.append("your shots hit nothing")
	if kills == 0: why.append("nothing died")
	if took[0] == 0: why.append("nothing hit you")
	if fly_max == 0: why.append("no enemy shots flying")
	if kinds.size() < 5: why.append("only %d kinds out" % kinds.size())
	if not P.boss_alive(self): why.append("the boss died")
	print("CROWD ", want, " enemies, mode ", P.arg("mode", 8), " ", DisplayServer.window_get_size(), "  ", "OK" if why.is_empty() else "** INVALID: %s **" % ", ".join(why),
		" | your hits ", hits[0], ", kills ", kills, ", hits on you ", took[0], ", most shots flying ", fly_max, ", most effects ", fx_max, ", kinds ", kinds.size())
	print("CROWD   frames ", P.stats(times), " render cpu ", snappedf(render.x, 0.01), " gpu ", snappedf(render.y, 0.01),
		" | draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), ", nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("CROWD   appearing: ", want, " enemies built in ", snappedf(build_ms, 0.1), " ms, worst frame after ", snappedf(after, 0.1), " ms")
	print("CROWD   slow frames: ", spikes.slice(0, 8))
	_kind_costs()
	quit()


## Each kind's _physics_process, called directly (microseconds per enemy).
func _kind_costs() -> void:
	var rows := {}
	for e: Node in get_nodes_in_group("enemies"):
		var k := (e.get_script() as Script).resource_path.get_file()
		var t0 := Time.get_ticks_usec()
		for i in 10:
			e.call("_physics_process", 1.0 / 60.0)
		if not rows.has(k):
			rows[k] = [0, 0.0]
		rows[k][0] += 1
		rows[k][1] += float(Time.get_ticks_usec() - t0) / 10.0
	for k: String in rows:
		print("CROWD   ", k, ": ", rows[k][0], " out, ", snappedf(rows[k][1] / rows[k][0], 0.1), " us each")


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 30.0, p + Vector3.DOWN * 30.0)
	q.collision_mask = 1
	var h := root.get_world_3d().direct_space_state.intersect_ray(q)
	return h["position"] if not h.is_empty() else p


func _spawn_one() -> void:
	var kind: String = KINDS.pick_random()
	var dir := fwd.rotated(Vector3.UP, randf_range(-0.45, 0.45))   # inside the view
	var pos := _ground(center + dir * randf_range(10.0, 25.0))
	if kind == "floater":
		pos += Vector3.UP * 4.0
	mine.append(enc.call("_make", kind, pos))


## Enemies out now (a hunter pack counts as its hunters); forgets the dead.
func _count() -> int:
	mine = mine.filter(func(e: Variant) -> bool: return is_instance_valid(e))
	var n := 0
	for e: Node in mine:
		n += int(e.get("size")) if (e.get_script() as Script).resource_path.ends_with("hunter_pack.gd") else 1
	return n
