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
