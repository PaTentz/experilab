extends SceneTree
## Draws the cracks a slam breaks the floor with (assets/textures/floor_cracks/, Fx.break_floor): three kinds of
## picture for each of them, seen from above: the dark cracks (see-through between them), how the broken pieces lean
## (normal), and where they glow. The first and the last also in big pixels (the folder pixels/ beside them), for the
## pixel look (docs/pixel_look.md). Run it after changing a number here:
##   Godot --headless --path . --script res://tools/floor_cracks.gd

const OUT := "res://assets/textures/floor_cracks/"
const SIZE := 1024
const PIXELS := 160   ## as big as those of the floor they're on
const KINDS := 2
const STONE := Color(0.075, 0.065, 0.06)   ## inside a crack

var rng := RandomNumberGenerator.new()
var near: PackedFloat32Array   ## how deep inside a crack each pixel is (0 = not, 1 = its middle)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "pixels"))
	for kind in KINDS:
		rng.seed = 7411 + kind * 97
		_draw(kind + 1)
	quit()


func _draw(kind: int) -> void:
	near = PackedFloat32Array()
	near.resize(SIZE * SIZE)
	# The long ones: from the middle out, crooked, thinner and thinner, splitting as they go.
	var spokes := rng.randi_range(9, 11)
	for i in spokes:
		var a := (i + rng.randf_range(-0.3, 0.3)) * TAU / spokes
		_crack(Vector2.from_angle(a) * 0.03, a, rng.randf_range(0.55, 0.97), 0.0125, 2)
	# The smashed middle: pieces, small ones inside and bigger ones outside, the gaps between them.
	var mids := PackedVector2Array([Vector2.ZERO])
	var lean := PackedVector2Array([Vector2.ZERO])
	for ring: Array in [[0.10, 6], [0.22, 9], [0.36, 11], [0.52, 13], [0.70, 15]]:
		for i in int(ring[1]):
			var at := Vector2.from_angle((i + rng.randf_range(-0.35, 0.35)) * TAU / int(ring[1])) * float(ring[0]) * rng.randf_range(0.85, 1.15)
			mids.append(at)
			lean.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 0.45))
	var noise := FastNoiseLite.new()
	noise.seed = kind * 31
	noise.frequency = 2.2
	var rough := FastNoiseLite.new()
	rough.seed = kind * 57
	rough.frequency = 5.0
	var dark := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var bump := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var glow := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / SIZE * 2.0 - Vector2.ONE
			var r := p.length()
			var deep := near[y * SIZE + x]
			var tip := Vector2.ZERO
			var broken := 0.0
			if r < 0.72:
				var q := p + Vector2(rough.get_noise_2d(p.x, p.y), rough.get_noise_2d(p.x + 9.0, p.y)) * 0.03
				var d1 := 9.0
				var d2 := 9.0
				var who := 0
				for i in mids.size():
					var d := q.distance_squared_to(mids[i])
					if d < d1:
						d2 = d1
						d1 = d
						who = i
					elif d < d2:
						d2 = d
				broken = 1.0 - smoothstep(0.36, 0.52, r + noise.get_noise_2d(p.x, p.y) * 0.35)   # (it gives up at a crooked edge)
				var gap := sqrt(d2) - sqrt(d1)
				var wide := lerpf(0.020, 0.005, r / 0.7) * broken
				deep = maxf(deep, (1.0 - smoothstep(wide * 0.45, wide, gap)) * smoothstep(0.0, 0.12, broken))
				tip = lean[who] * broken
			var a := deep
			var shade := 0.0
			if broken > 0.0:   # (each piece its own shade, so you see them apart)
				shade = broken * (0.16 + 0.34 * tip.length())
			a = maxf(deep, shade)
			a *= 1.0 - smoothstep(0.93, 1.0, r)
			dark.set_pixel(x, y, Color(STONE.r, STONE.g, STONE.b, a))
			var n := Vector3(tip.x, tip.y, 1.0).normalized()
			bump.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
			var hot := pow(deep, 2.2) * (1.0 - smoothstep(0.05, 0.85, r)) * (0.55 + 0.45 * noise.get_noise_2d(p.x * 3.0, p.y * 3.0))
			glow.set_pixel(x, y, Color(hot, hot, hot, 1.0))
	_keep(dark, "dark_%d" % kind)
	_keep(bump, "lean_%d" % kind)
	_keep(glow, "glow_%d" % kind)
	_keep(_in_pixels(dark, false), "pixels/dark_%d" % kind)
	_keep(_in_pixels(glow, true), "pixels/glow_%d" % kind)


## The same in big pixels, the thin cracks too: one is a crack if a third of it is. Three steps from clear to full.
func _in_pixels(img: Image, glows: bool) -> Image:
	var fine := img.duplicate() as Image
	fine.clear_mipmaps()
	fine.resize(PIXELS * 3, PIXELS * 3, Image.INTERPOLATE_BILINEAR)
	var out := Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGBA8)
	for y in PIXELS:
		for x in PIXELS:
			var all: Array[Color] = []
			for i in 9:
				all.append(fine.get_pixel(x * 3 + i % 3, y * 3 + floori(i / 3.0)))
			all.sort_custom(func(a: Color, b: Color) -> bool: return a.v > b.v if glows else a.a > b.a)
			var step := roundf((all[2].v if glows else all[2].a) * 3.0) / 3.0
			out.set_pixel(x, y, Color(step, step, step) if glows else Color(STONE, step))
	return out


## One crack: short straight bits, each turning a little, `wide` at its start and nothing at `to` from the middle.
func _crack(at: Vector2, way: float, to: float, wide: float, splits: int) -> void:
	var start := at.length()
	var a := way
	while at.length() < to:
		a = lerp_angle(a, at.angle(), 0.6) + rng.randf_range(-0.8, 0.8)
		var next := at + Vector2.from_angle(a) * rng.randf_range(0.05, 0.12)
		var k := clampf((at.length() - start) / maxf(to - start, 0.01), 0.0, 1.0)
		var k2 := clampf((next.length() - start) / maxf(to - start, 0.01), 0.0, 1.0)
		_line(at, next, wide * (1.0 - k), wide * (1.0 - k2))
		if splits > 0 and rng.randf() < 0.3:
			_crack(next, a + rng.randf_range(0.5, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0), minf(next.length() + rng.randf_range(0.10, 0.32), 0.97), wide * (1.0 - k2) * 0.7, splits - 1)
		at = next


func _line(a: Vector2, b: Vector2, wa: float, wb: float) -> void:
	var w := maxf(maxf(wa, wb), 0.0015) + 0.002
	var lo := ((Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(w, w) + Vector2.ONE) * 0.5 * SIZE).floor()
	var hi := ((Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(w, w) + Vector2.ONE) * 0.5 * SIZE).ceil()
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y), SIZE)):
		for x in range(maxi(int(lo.x), 0), mini(int(hi.x), SIZE)):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / SIZE * 2.0 - Vector2.ONE
			var k := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.000001), 0.0, 1.0)
			var wide := maxf(lerpf(wa, wb, k), 0.0012)
			var v := 1.0 - smoothstep(wide * 0.5, wide + 0.0015, p.distance_to(a + (b - a) * k))
			var i := y * SIZE + x
			near[i] = maxf(near[i], v)


func _keep(img: Image, called: String) -> void:
	img.generate_mipmaps()
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true   # (or nothing of the picture is in the file)
	t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	print(called, " ", error_string(ResourceSaver.save(t, OUT + called + ".res")))
	for a: String in OS.get_cmdline_user_args():   # (a folder: the pictures there too, to look at)
		if a.begins_with("look="):
			img.save_png(a.trim_prefix("look=") + "/" + called + ".png")
