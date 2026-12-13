extends SceneTree
## Perf: what a door's window into its world costs, up close (the window fills a good part
## of the screen), on vs off (Lab > door_windows). Args: frames=N, door=Sealed1, key=dummy.
## (VERTIGO has no fight doors for now: one of its sealed frames is made a door to `key`.)
const P := preload("res://tests/perf/perf.gd")


func _initialize() -> void:
	if not P.guard(self):
		return
	var n: int = P.arg("frames", 240)
	var main: Node = await P.boot(self, 7, 120)
	var player: Node = main.get_node("Player")
	var lab: Node = root.get_node("Lab")
	var frame: Node3D = main.find_child(P.arg("door", "Sealed1"), true, false)
	var door: Node3D = load("res://scripts/levels/portal.gd").new()
	door.set("mode_key", P.arg("key", "dummy"))
	door.transform = frame.transform
	frame.get_parent().add_child(door)
	frame.queue_free()
	for i in 5:
		await process_frame
	player.global_position = door.global_position + door.global_basis.z * 2.5
	player.velocity = Vector3.ZERO
	P.look(player, door.global_position + Vector3.UP * 1.6)
	var got := {}
	for round in 2:
		for on: bool in [true, false]:
			lab.door_windows = on
			for i in 30:
				await process_frame
			var render := Vector2.ZERO
			for i in n:
				await process_frame
				render += P.render_ms(self)
			var g := render.y / n
			if not got.has(on) or g < got[on]:
				got[on] = g
	print("PERF door window on gpu %.3f ms, off %.3f ms" % [got[true], got[false]])
	print("PERF door window costs %.3f ms of gpu up close" % (got[true] - got[false]))
	quit()
