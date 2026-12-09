extends SceneTree
## What the sky costs: frame times in a place (mode=, VERTIGO by default), looking up across the sky, with the sky at
## each detail (full / light / plain) and off (the old plain sky), each timed twice in turns.
##   godot --path . --resolution 1920x1080 -s res://tests/perf/sky.gd -- --lab-defaults frames=400
## shots=<folder>: also saves a picture of each there (events=1: and of each rare event).
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var n: int = P.arg("frames", 400)
	var shots: String = P.arg("shots", "")
	var mode: int = P.arg("mode", 7)
	var main: Node = await P.boot(self, mode, 300)
	var player: Node = main.get_node("Player")
	player.set("invulnerable", true)
	var skies: Node = root.get_node("Skies")
	var moon_at: Vector3 = player.global_position + (root.find_child("Sun", true, false) as Node3D).global_basis.z * 50.0
	P.look(player, moon_at)   # (half the screen is sky, the moon in it)
	var cases := [["full", true, 2], ["light", true, 1], ["plain", true, 0], ["off", false, 2]]
	var got := {}
	for round in 2:
		for c: Array in cases:
			skies.enabled = c[1]
			skies.detail = c[2]
			for i in 30:
				await process_frame
			var times: Array[float] = []
			var render := Vector2.ZERO
			var last := Time.get_ticks_usec()
			for i in n:
				await process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
				render += P.render_ms(self)
			var s := P.stats(times)
			var g := render.y / n
			if not got.has(c[0]) or g < got[c[0]][1]:
				got[c[0]] = [s, g]
			if shots != "" and round == 0:
				root.get_texture().get_image().save_png(shots.path_join("sky_%d_%s.png" % [mode, c[0]]))
	for c: Array in cases:
		print("PERF sky %-5s %s gpu %.3f ms" % [c[0], got[c[0]][0], got[c[0]][1]])
	print("PERF sky full costs %.3f ms of gpu over off" % (got["full"][1] - got["off"][1]))
	if shots != "":
		skies.enabled = true
		skies.detail = 2
		for e: String in (["blood_moon", "aurora_storm", "eclipse", "lightning"] if P.arg("events", false) else []):
			skies.start_event(e)
			for i in 600:   # (past the fade in)
				await process_frame
			root.get_texture().get_image().save_png(shots.path_join("sky_%d_%s.png" % [mode, e]))
			skies._moods.clear()
			skies.event = ""
		P.look(player, player.global_position + Vector3(30, 2, 0))
		for i in 30:
			await process_frame
		root.get_texture().get_image().save_png(shots.path_join("sky_%d_level.png" % mode))
	quit()
