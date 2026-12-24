class_name ControllerMap
extends Control
## A drawn controller with what every button does in one layout (pause menu > Settings,
## under "controller layout"): the drawing in the middle, what each button does down both sides
## (left-hand buttons left, right-hand right). Read from Pad.bindings, so it can't drift from the game.

var which := 0:   ## the layout shown (Pad.LAYOUTS)
	set(v):
		which = v
		queue_redraw()

## Plain words for each action, as short as a label allows.
const WORDS := {"fire": "shoot", "aim": "aim / guard", "grapple": "grapple", "dash": "dash", "jump": "jump",
	"throw": "throw", "slide": "slide / slam", "melee": "punch / parry", "pad_use": "reload / use / item",
	"pad_swap": "swap / wheel", "throwable_prev": "throwables", "item_prev": "items",
	"pad_pause": "pause", "lab_toggle": "lab"}
const INK := Color(1, 1, 1, 0.85)
const DIM := Color(1, 1, 1, 0.35)


func _ready() -> void:
	custom_minimum_size = Vector2(560, 190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Button -> action words in this layout (the first action found for each button).
func _labels() -> Dictionary:
	var out := {}
	var b: Dictionary = Pad.bindings(which)
	for action: String in WORDS:
		for e: InputEvent in b.get(action, []):
			var key: Variant = null
			if e is InputEventJoypadButton:
				key = (e as InputEventJoypadButton).button_index
				if key == JOY_BUTTON_LEFT_SHOULDER:
					key = "L1"
				elif key == JOY_BUTTON_RIGHT_SHOULDER:
					key = "R1"
			elif e is InputEventJoypadMotion:
				key = "R2" if (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_RIGHT else "L2"
			if key != null and not out.has(key):
				out[key] = WORDS[action]
	return out


const K := 0.62   ## the drawing's scale (its own units are about 340 wide)


func _draw() -> void:
	var font := get_theme_default_font()
	var L := _labels()
	var body := Color(0.16, 0.13, 0.24, 0.95)
	var edge := Color(1, 1, 1, 0.25)
	var dark := Color(0.08, 0.06, 0.12)
	# The drawing, in its own units round (0, 0), scaled into the middle.
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5 - 59.0 * K), 0.0, Vector2(K, K))
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(-120, 0), Vector2(120, 0), Vector2(150, 30), Vector2(168, 120), Vector2(150, 150),
			Vector2(118, 140), Vector2(80, 96), Vector2(-80, 96), Vector2(-118, 140), Vector2(-150, 150),
			Vector2(-168, 120), Vector2(-150, 30)]:
		pts.append(p)
	draw_colored_polygon(pts, body)
	pts.append(pts[0])
	draw_polyline(pts, edge, 2.0, true)
	for s: Vector2 in [Vector2(-58, 82), Vector2(58, 82)]:   # sticks
		draw_circle(s, 16.0, dark)
		draw_arc(s, 16.0, 0.0, TAU, 24, edge, 2.0)
	for b: Vector2 in [Vector2(112, 20), Vector2(136, 44), Vector2(112, 68), Vector2(88, 44)]:   # face buttons
		draw_circle(b, 9.0, dark)
		draw_arc(b, 9.0, 0.0, TAU, 16, Color(UiStyle.GOLD, 0.75), 2.0)
	draw_rect(Rect2(Vector2(-121, 26), Vector2(18, 40)), dark)   # d-pad
	draw_rect(Rect2(Vector2(-132, 37), Vector2(40, 18)), dark)
	draw_rect(Rect2(Vector2(-30, 10), Vector2(60, 32)), Color(1, 1, 1, 0.07))   # touchpad
	for side: float in [-1.0, 1.0]:   # triggers and bumpers
		draw_rect(Rect2(Vector2(side * 118 - 30, -34), Vector2(60, 13)), dark)
		draw_rect(Rect2(Vector2(side * 118 - 30, -16), Vector2(60, 11)), dark)
	draw_set_transform(Vector2.ZERO)
	# What each button does: left-hand buttons down the left, right-hand down the right.
	var ps: bool = Pad.is_playstation() or not Pad.using_pad
	var names: Dictionary = Pad.PS_NAMES if ps else Pad.XBOX_NAMES
	var left := [["L2", "L2" if ps else "LT"], ["L1", "L1" if ps else "LB"], [JOY_BUTTON_DPAD_UP, "D-pad ↑↓"],
		[JOY_BUTTON_DPAD_LEFT, "D-pad ←→"], [JOY_BUTTON_LEFT_STICK, names[JOY_BUTTON_LEFT_STICK]]]
	var right := [["R2", "R2" if ps else "RT"], ["R1", "R1" if ps else "RB"], [JOY_BUTTON_Y, names[JOY_BUTTON_Y]],
		[JOY_BUTTON_B, names[JOY_BUTTON_B]], [JOY_BUTTON_X, names[JOY_BUTTON_X]], [JOY_BUTTON_A, names[JOY_BUTTON_A]],
		[JOY_BUTTON_RIGHT_STICK, names[JOY_BUTTON_RIGHT_STICK]]]
	_column(font, left, L, 0.0, true)
	_column(font, right, L, size.x, false)


func _column(font: Font, rows: Array, words: Dictionary, x: float, left: bool) -> void:
	var step := (size.y - 8.0) / float(rows.size())
	var y := 4.0
	for r: Array in rows:
		var what: String = words.get(r[0], "")
		var fs := PixelHud.text(14)
		var key: String = r[1]
		var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var ww := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := y + step * 0.5 + 5.0
		if left:
			draw_string(font, Vector2(x, base), key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiStyle.GOLD, 0.9))
			draw_string(font, Vector2(x + kw + 10.0, base), what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if what != "" else DIM)
		else:
			draw_string(font, Vector2(x - kw, base), key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiStyle.GOLD, 0.9))
			draw_string(font, Vector2(x - kw - 10.0 - ww, base), what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if what != "" else DIM)
		y += step
