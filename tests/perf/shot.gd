extends SceneTree
## Screenshots of a level from set spots, to check how something looks. One run, many views:
##   godot --path . --resolution 1600x900 -s res://tests/perf/shot.gd -- --lab-defaults mode=7 \
##     view=52,9,10:52,0,40:C:/tmp/foundry.png  view=...
## view = eye x,y,z : look-at x,y,z : png path. The player is frozen there (no gravity),
## HUD hidden unless hud=1. (The old molto=1, MOLTO's heating floor, is in legacy/ with MOLTO.)
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var main: Node = await P.boot(self, P.arg("mode", 7), 90)
	var player: Node3D = main.get_node("Player")
	player.set("invulnerable", true)
	player.set("gravity", 0.0)   # hangs where it's put (it keeps running: the camera follows it)
	var hud: Node = get_first_node_in_group("hud")
	if hud != null and not P.arg("hud", false):
		hud.set("visible", false)
		var layer := hud.get_parent() as CanvasLayer
		if layer != null:
			layer.visible = false
	var style_pts: float = P.arg("style", 0.0)
	if style_pts > 0.0:   # style=<points>: the style meter at that many points, with a few feed lines (hud=1 to see it)
		var st: Node = player.get("style")
		st.set("fight_linger", 1.0e6)
		st.set("quiet_time", 1.0e6)
		st.set("_since_fight", 0.0)
		st.call("add_points", style_pts)
		var book: Resource = st.get("book")
		for id: StringName in [&"perfect_dodge", &"hook_punch", &"kill"]:
			var ms: Array[StyleMoveDef] = [book.call("move", id)]
			st.call("score", ms)
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("view="):
			continue
		var parts := a.substr(5).split(":", false, 2)
		var eye := _v(parts[0])
		var at := _v(parts[1])
		var head := player.get("head") as Node3D
		for i in 24:   # held in place every frame (nothing pushes it off), view settled
			player.global_position += eye - head.global_position
			player.set("velocity", Vector3.ZERO)
			P.look(player, at)
			player.reset_physics_interpolation()
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(parts[2])
		print("SHOT ", parts[2])
	quit()


func _v(s: String) -> Vector3:
	var n := s.split(",")
	return Vector3(float(n[0]), float(n[1]), float(n[2]))
