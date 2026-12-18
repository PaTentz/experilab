class_name TLArt
extends RefCounted
## Placeholder symbol art: Twemoji SVGs (CC-BY 4.0, see art/twemoji/README.md), rasterised at the
## size asked for and cached.

const DIR := "res://prototypes/three_lemons/art/twemoji/"

static var _cache: Dictionary = {}


static func tex(name: String, px: int) -> Texture2D:
	var key := "%s@%d" % [name, px]
	if _cache.has(key):
		return _cache[key]
	var path := DIR + name + ".svg"
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_svg_from_buffer(FileAccess.get_file_as_bytes(path), px / 36.0) != OK:
		return null
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


## The same symbol as a STICKER: a dark warm outline and a light top-left rim, the look the reel
## symbols get from their shader, baked in for places a shader can't reach (buttons, particles,
## things flying over the screen). Same size as tex(): the icon is drawn a little smaller inside.
const OUTLINE_COL := Color(0.2, 0.11, 0.08)
const RIM_COL := Color(1.0, 0.98, 0.92)


static func sticker(name: String, px: int) -> Texture2D:
	var key := "%s@%d+s" % [name, px]
	if _cache.has(key):
		return _cache[key]
	var path := DIR + name + ".svg"
	if not FileAccess.file_exists(path):
		return null
	var w := maxf(1.5, px * 0.024)  # outline width, as on the reels (2.7 px at 112)
	var pad := int(ceil(w)) + 1
	var inner := Image.new()
	if inner.load_svg_from_buffer(FileAccess.get_file_as_bytes(path), (px - 2 * pad) / 36.0) != OK:
		return null
	inner.convert(Image.FORMAT_RGBA8)
	var img := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	img.blit_rect(inner, Rect2i(Vector2i.ZERO, inner.get_size()), Vector2i((px - inner.get_width()) / 2, (px - inner.get_height()) / 2))
	var src := img.duplicate() as Image
	var dirs: Array[Vector2] = []
	for i in 12:
		var a := i * TAU / 12.0
		dirs.append(Vector2(cos(a), sin(a)) * w)
	var r := int(round(w * 0.75))
	for y in px:
		for x in px:
			var p := src.get_pixel(x, y)
			if p.a < 1.0:
				var o := 0.0
				for d in dirs:
					var q := Vector2i(int(round(x + d.x)), int(round(y + d.y)))
					if q.x >= 0 and q.y >= 0 and q.x < px and q.y < px:
						o = maxf(o, src.get_pixel(q.x, q.y).a)
				var ring := clampf(o - p.a, 0.0, 1.0)
				if ring > 0.0:
					# the icon over its outline
					var out_a := p.a + ring * (1.0 - p.a)
					var rgb := (Color(p.r, p.g, p.b) * p.a + OUTLINE_COL * ring * (1.0 - p.a)) / out_a
					p = Color(rgb.r, rgb.g, rgb.b, out_a)
			if src.get_pixel(x, y).a > 0.0:
				var nx := x - r
				var ny := y - r
				var lit := 1.0 - (src.get_pixel(nx, ny).a if nx >= 0 and ny >= 0 else 0.0)
				var k := src.get_pixel(x, y).a * lit * 0.55
				if k > 0.0:
					p = Color(lerpf(p.r, RIM_COL.r, k), lerpf(p.g, RIM_COL.g, k), lerpf(p.b, RIM_COL.b, k), p.a)
			img.set_pixel(x, y, p)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t
