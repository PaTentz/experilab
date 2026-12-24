class_name WoundSheet
extends RefCounted
## The wounds on one painted sheet, in its own pixels: a picture laid over it (0 = clean, THIN = red, THICK = nearly black). Wounds draws on it.

const THIN := 90
const THICK := 200
const EVERY := 0.07        ## seconds between two times it goes to the graphics card

var most_red := 0.45       ## (WoundLook)
var texture: ImageTexture
var changed := false
var many := 0              ## how many of its pixels are marked (tests)
var _image: Image
var _red := {}             # each side of a body on it (where its box starts) -> how many pixels of it are marked
var _real := {}            # ... and how many are really the body
var _next := 0.0           # it goes to the card then


func _init(size: Vector2i) -> void:
	_image = Image.create(size.x, size.y, true, Image.FORMAT_R8)
	texture = ImageTexture.create_from_image(_image)


## This side of a body (`box`) has `pixels` of it.
func side(box: Rect2i, pixels: int) -> void:
	_real[box.position] = pixels


func at(p: Vector2i) -> int:
	return _image.get_pixelv(p).r8 if Rect2i(Vector2i.ZERO, _image.get_size()).has_point(p) else 0


## One pixel, inside `box` only. `anew`: over what was there, darker or not. `only_marked`: a clean one stays clean.
func put(p: Vector2i, how: int, box: Rect2i, anew := false, only_marked := false) -> void:
	if not box.has_point(p) or not Rect2i(Vector2i.ZERO, _image.get_size()).has_point(p):
		return
	var was := _image.get_pixelv(p).r8
	if (was == 0 and only_marked) or not (was < how or (anew and was != how)):
		return
	if was == 0:
		many += 1
		_red[box.position] = int(_red.get(box.position, 0)) + 1
	_image.set_pixelv(p, Color8(how, 0, 0))
	changed = true


## This side is as red as it gets.
func full(box: Rect2i) -> bool:
	return int(_red.get(box.position, 0)) > float(_real.get(box.position, box.get_area() * 0.4)) * most_red


func clean() -> void:
	if many > 0:
		_image.fill(Color.BLACK)
		changed = true
	many = 0
	_red.clear()


## To the graphics card, if it's time (true: it went).
func send(now: float) -> bool:
	if not changed or now < _next:
		return false
	changed = false
	_next = now + EVERY
	_image.generate_mipmaps()
	texture.update(_image)
	return true
