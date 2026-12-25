extends SceneTree
## Makes the comic's pictures of the pools and splashes of blood out of the game's own (Blood.POOLS, Blood.SPLASHES). Only needed again when one of those is drawn anew:
##   godot --headless --path . -s res://tools/comic/pools.gd -- --lab-defaults
## In each spot: how far it is to the edge of the pool. 0.5 = the edge, more = inside, 1 = FAR of the picture's pixels in (assets/shaders/comic/effects/pool.gdshader draws them).

const FAR := 48


func _init() -> void:
	for at: String in ["pool_1", "pool_2", "splash_1", "splash_2"]:
		var from: Image = (ResourceLoader.load("res://assets/textures/blood/%s.res" % at) as Texture2D).get_image()
		if from.is_compressed():
			from.decompress()
		var wide := from.get_width()
		var high := from.get_height()
		var in_ := PackedByteArray()
		in_.resize(wide * high)
		for y in high:
			for x in wide:
				in_[y * wide + x] = int(from.get_pixel(x, y).a > 0.5)
		var to_out := _straight(in_, wide, high, 1)   # (up or down first, then sideways: the nearest of all of them)
		var to_in := _straight(in_, wide, high, 0)
		var out := Image.create(wide, high, false, Image.FORMAT_L8)
		for y in high:
			for x in wide:
				var is_ := in_[y * wide + x]
				var up_down := to_out if is_ else to_in
				var near := FAR * FAR
				for i in range(maxi(x - FAR, 0), mini(x + FAR + 1, wide)):
					var h := up_down[y * wide + i]
					near = mini(near, (i - x) * (i - x) + h * h)
				var far := (sqrt(near) - 0.5) / FAR
				out.set_pixel(x, y, Color(0.5 + 0.5 * (far if is_ else -far), 0, 0))
		out.save_png("res://assets/textures/comic/blood/%s.png" % at)
		print(at, " ", wide, "x", high)
	quit()


# How far it is, straight up or down, to the next spot that isn't `of` (1 = in the pool), at most FAR.
static func _straight(in_: PackedByteArray, wide: int, high: int, of: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(wide * high)
	for x in wide:
		for way: int in [1, -1]:
			var far := FAR
			for k in high:
				var at := (k if way == 1 else high - 1 - k) * wide + x
				far = 0 if in_[at] != of else mini(far + 1, FAR)
				out[at] = far if way == 1 else mini(out[at], far)
	return out
