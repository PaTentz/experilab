extends SceneTree
## Draws the big stains of blood (assets/textures/blood/, scripts/fx/blood.gd): two pools (what runs out under a body) and two splashes
## (what a body leaves where it bursts). White to grey: thin at the edges, darker where it's thick; the game gives them their colour.
## Run it after changing a number here:
##   Godot --headless --path . --script res://tools/blood_stains.gd -- --lab-defaults

const OUT := "res://assets/textures/blood/"
const SIZE := 512
const THICKEST := 0.75   ## how much of the colour is left where it's thick

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for kind in 2:
		rng.seed = 5120 + kind * 31
		_save("pool_%d" % (kind + 1), _pool())
		rng.seed = 9010 + kind * 57
		_save("splash_%d" % (kind + 1), _splash())
	# What it makes of the floor or wall it lies on: no light of the room on it, and no shine (blood never shines). A dull dark metal does that:
	# what it throws back is its own colour, not the lamp's.
	var dull := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	dull.fill(Color(0.6, 1.0, 1.0))   # (how much of the room's light, how dull, metal)
	_keep("dull", dull)
	quit()


func _save(called: String, blobs: Array) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) + Vector2(noise.get_noise_2d(x, y), noise.get_noise_2d(x + 900.0, y)) * 30.0
			var deep := 0.0   # (blobs near each other run into one)
			for b: Vector3 in blobs:
				var d := Vector2(b.x, b.y).distance_squared_to(p) / (b.z * b.z)
				if d < 4.0:
					deep += pow(1.0 - d * 0.25, 3.0)
			var cover := smoothstep(0.40, 0.44, deep)
			var edge := (Vector2(x, y) - Vector2.ONE * SIZE * 0.5).length() / (SIZE * 0.5)
			cover *= 1.0 - smoothstep(0.93, 0.99, edge)
			var tone := lerpf(1.0, THICKEST, smoothstep(0.42, 0.95, deep))
			img.set_pixel(x, y, Color(tone, tone, tone, cover * 0.96))
	_keep(called, img)


func _keep(called: String, img: Image) -> void:
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	t.take_over_path(OUT + called + ".res")
	print(called, " ", error_string(ResourceSaver.save(t, OUT + called + ".res", ResourceSaver.FLAG_COMPRESS)))


# Round, with lobes running out of it.
func _pool() -> Array:
	var c := Vector2.ONE * SIZE * 0.5
	var out := [Vector3(c.x, c.y, 118.0)]
	for i in 13:
		var a := rng.randf() * TAU
		var far := rng.randf_range(60.0, 135.0)
		out.append(Vector3(c.x + cos(a) * far, c.y + sin(a) * far, rng.randf_range(32.0, 66.0)))
	for i in 7:
		var a := rng.randf() * TAU
		out.append(Vector3(c.x + cos(a) * 205.0, c.y + sin(a) * 205.0, rng.randf_range(5.0, 12.0)))
	return out


# A torn middle and long fingers shot out of it, drops ahead of them.
func _splash() -> Array:
	var c := Vector2.ONE * SIZE * 0.5
	var out := []
	for i in 9:
		var a := rng.randf() * TAU
		var far := rng.randf_range(0.0, 62.0)
		out.append(Vector3(c.x + cos(a) * far, c.y + sin(a) * far, rng.randf_range(24.0, 50.0)))
	for i in 17:
		var a := (i + rng.randf_range(-0.4, 0.4)) * TAU / 17.0
		var far := rng.randf_range(105.0, 232.0)
		var r := rng.randf_range(11.0, 20.0)
		var s := 40.0
		while s < far:
			out.append(Vector3(c.x + cos(a) * s, c.y + sin(a) * s, r))
			s += r * 0.55
			r = maxf(r * 0.93, 4.5)
		out.append(Vector3(c.x + cos(a) * (far + 6.0), c.y + sin(a) * (far + 6.0), rng.randf_range(6.0, 13.0)))
	for i in 40:
		var a := rng.randf() * TAU
		var far := rng.randf_range(110.0, 240.0)
		out.append(Vector3(c.x + cos(a) * far, c.y + sin(a) * far, rng.randf_range(3.0, 8.5)))
	return out
