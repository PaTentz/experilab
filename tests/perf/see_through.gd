extends SceneTree
## Do enemies you see through in third person look as they always do (SeeThroughPicture)? The smoke tests have no picture to look at; this one draws. The game stands still and each
## enemy is looked at four times: solid, in its picture with nothing of it gone (must be the same as solid, its shadow and the lamp behind a wall too), as see-through as the setting
## says (must show what's behind it), solid again. In a window, or hidden:
##   bash tests/see_through.sh
##   mode=34               which place
##   only=sidekick,jack    which enemies
##   out=<file.jpg>        what it saw, two columns for each enemy: in its picture, see-through, and white where it isn't as when it's solid
## `SEEN` lines: how many dots in 10,000 are another colour than when it's solid. "right" or "WRONG" at the end of each. Two always differ (450 to 620), and that's all right: the Choir
## (its glass) and the Witness (its beam) have something see-through of their own, drawn after it.

const W := 480
const H := 560
const SAME := 100.0   ## so many dots in 10,000 may differ (its edges, a shadow's soft rim. More on a big one right in front of the camera, or half in the shade of something)
const LESS := 100.0   ## see-through: at least so many differ

var _perf := load("res://tests/perf/perf.gd") as GDScript
var _third: Node
var _you: Node3D


func _initialize() -> void:
	if not _perf.guard(self):
		return
	await _perf.boot(self, int(_perf.arg("mode", 34)), 90)
	var suite: Object = (load("res://tests/helpers/suite.gd") as GDScript).new(self)
	_third = root.find_child("ThirdPerson", true, false)
	_you = get_first_node_in_group("player")
	_third.show_from_behind(true)
	_you.set("invulnerable", true)
	for group in ["enemies", "fighters"]:
		for f in get_nodes_in_group(group):
			f.queue_free()
	for i in 60:
		await process_frame
	(get_first_node_in_group("hud") as CanvasItem).visible = false
	var lamp := OmniLight3D.new()   # (high at one side: long shadows on the floor)
	lamp.shadow_enabled = true
	lamp.omni_range = 30.0
	lamp.light_energy = 14.0
	root.add_child(lamp)
	var wall := _wall()
	var names := str(_perf.arg("only", "sidekick,jack,headsman,hasp")).split(",")
	var sheet := Image.create(W * names.size() * 2, H * 3, false, Image.FORMAT_RGB8)
	var wrong := 0
	for n in names.size():
		var f: Node3D = suite.call("_spawn_fighter", _beside(Vector3(0.35, 0.05, 1.9)), {}, "res://scenes/enemies/%s.tscn" % names[n])
		_third.view.enemy_see_through = 0.0
		var moved := Vector3.ZERO
		for i in 40:
			f.set("velocity", Vector3.ZERO)
			f.global_position = _beside(Vector3(0.35, 0.05, 1.9)) + moved
			await process_frame
			if i == 20:   # its thickest part, right between the camera and her
				var parts: Array = f.get("body").call("capsules")
				parts.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
				var line: Vector3 = _third.view.global_position.lerp(_you.global_position + Vector3.UP * 1.6, 0.45)
				moved = line - (parts[0][0] + parts[0][1]) * 0.5 if not parts.is_empty() else Vector3.ZERO
		lamp.global_position = _beside(Vector3(4.0, 5.0, 3.0))
		for walled: bool in [false, true]:
			wall.global_position = _beside(Vector3(2.9, 2.5, 2.4)) if walled else Vector3(0.0, -500.0, 0.0)
			wall.global_rotation = _you.global_rotation
			for i in 3:
				await physics_frame
			paused = true
			Engine.time_scale = 0.0   # (the wind and the lights of the place too)
			var solid := await _picture(0.0)
			var laid := await _picture(0.001)
			var thin := await _picture(0.8)
			var again := await _picture(0.0)
			Engine.time_scale = 1.0
			paused = false
			var off := [_differ(solid, laid), _differ(solid, thin), _differ(solid, again)]
			var right: bool = off[0] < SAME and off[1] > LESS and off[2] < SAME * 0.2
			wrong += 0 if right else 1
			print("SEEN %-12s %-20s in its picture %.1f, see-through %.1f, solid again %.1f: %s" % [names[n], "behind a wall" if walled else "in the lamp's light", off[0], off[1], off[2], "right" if right else "nothing of it was between the camera and her: WRONG" if off[1] == 0.0 else "WRONG"])
			var x := W * (n * 2 + int(walled))
			sheet.blit_rect(_middle(laid), Rect2i(0, 0, W, H), Vector2i(x, 0))
			sheet.blit_rect(_middle(thin), Rect2i(0, 0, W, H), Vector2i(x, H))
			sheet.blit_rect(_middle(_marks(solid, laid)), Rect2i(0, 0, W, H), Vector2i(x, H * 2))
		f.queue_free()
		for i in 4:
			await process_frame
	if str(_perf.arg("out", "")) != "":
		sheet.save_jpg(str(_perf.arg("out", "")), 0.9)
	print("SEEN all: ", "right" if wrong == 0 else "%d WRONG" % wrong)
	quit(mini(wrong, 1))


func _beside(at: Vector3) -> Vector3:
	return _you.global_position + _you.global_basis * at


func _wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	var its := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 5.0, 5.0)
	its.shape = box
	wall.add_child(its)
	var seen := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	seen.mesh = mesh
	wall.add_child(seen)
	root.add_child(wall)
	return wall


# The game stands still: the camera looks again by hand, long enough for a fade to be over.
func _picture(much: float) -> Image:
	_third.view.enemy_see_through = much
	for i in 24:
		_third.view.see_through.look(_third.view, _you.global_position + Vector3.UP * 1.6, 1.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


func _middle(im: Image) -> Image:
	var out := Image.create(W, H, false, Image.FORMAT_RGB8)
	out.blit_rect(im, Rect2i((im.get_size() - Vector2i(W, H)) / 2, Vector2i(W, H)), Vector2i.ZERO)
	return out


func _differ(a: Image, b: Image) -> float:
	var x := a.get_data()
	var y := b.get_data()
	var many := 0
	for i in range(0, x.size(), 9):   # (every third dot)
		if absi(x[i] - y[i]) > 12:
			many += 1
	return many * 90000.0 / x.size()


# White where they aren't the same.
func _marks(a: Image, b: Image) -> Image:
	var x := a.get_data()
	var y := b.get_data()
	for i in range(0, x.size(), 3):
		var there := maxi(absi(x[i] - y[i]), maxi(absi(x[i + 1] - y[i + 1]), absi(x[i + 2] - y[i + 2]))) > 12
		for k in 3:
			x[i + k] = 255 if there else x[i + k] / 3
	return Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8, x)
