extends SceneTree
## Makes the two pictures every stone, bone and rust look is mixed from (assets/shaders/level_stone.gdshader):
## godot --headless --path . -s tools/stone_textures.gd
## stone.png: red = wide blotches, green = grain, blue = cracks (0 in a crack), alpha = fine dust.
## stone_normal.png: how the grain and the cracks catch the light.

const N := 1024


func _initialize() -> void:
	var blotch := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.004, 5, 1)
	var grain := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.016, 5, 2)
	grain.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var crack := _noise(FastNoiseLite.TYPE_CELLULAR, 0.007, 2, 3)
	crack.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	crack.domain_warp_enabled = true
	crack.domain_warp_amplitude = 40.0
	crack.domain_warp_frequency = 0.01
	var fine := _noise(FastNoiseLite.TYPE_SIMPLEX, 0.09, 3, 4)
	var im: Array[Image] = []
	for n: FastNoiseLite in [blotch, grain, crack, fine]:
		im.append(n.get_seamless_image(N, N, false, false, 0.12, true))
	var out := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for y in N:
		for x in N:
			var c := smoothstep(0.02, 0.16, im[2].get_pixel(x, y).r)
			var g := im[1].get_pixel(x, y).r
			var f := im[3].get_pixel(x, y).r
			out.set_pixel(x, y, Color(im[0].get_pixel(x, y).r, g, c, f))
			h[y * N + x] = g * 0.55 + c * 0.35 + f * 0.10
	var nm := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var dx := h[y * N + (x + 1) % N] - h[y * N + (x + N - 1) % N]
			var dy := h[((y + 1) % N) * N + x] - h[((y + N - 1) % N) * N + x]
			var n := Vector3(-dx * 7.0, dy * 7.0, 1.0).normalized()
			nm.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	out.save_png("res://assets/textures/stone.png")
	nm.save_png("res://assets/textures/stone_normal.png")
	quit()


func _noise(t: FastNoiseLite.NoiseType, f: float, octaves: int, s: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = t
	n.frequency = f
	n.fractal_octaves = octaves
	n.seed = s
	return n
