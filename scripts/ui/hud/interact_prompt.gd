class_name InteractPrompt
extends HudWidget
## What you can use here: the key and what it does ("e  enter molto"), on the thing itself, so you see which one it is; under the crosshair
## while the thing is off the screen. Gone while you talk: the talk shows its own keys.

@export_group("Words under the crosshair")
@export var interact_prompt := true        ## shows a prompt like "e  enter molto" on something you can use when it's in reach
@export_range(0.0, 1.0, 0.05) var prompt_fade_in := 0.0    ## how long that prompt takes to appear, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_fade_out := 0.0   ## how long that prompt takes to go away, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_opacity := 1.0   ## how solid that prompt is (and the word "dodge", when it's on): 1 = solid, 0 = gone
@export_range(0.3, 4.0, 0.05) var prompt_size := 1.0      ## how big they are (1 = normal)

const BELOW := 96.0     ## how far under the crosshair with the thing off the screen, in pixels
const UNDER := 46.0     ## how far under the middle of the thing: you're looking right at it, and the crosshair stays clear
const EDGE := 40.0      ## it stays this far inside the screen
const TEXT_SIZE := 16
const PAD := Vector2(9.0, 5.0)
const KEY_PAD := 7.0

static var on_screen := Rect2()   ## what it covers now, in the game's own screen: people's lines keep off it (Talk.taken)

var _text := ""     # the last one there was: it's still there while it fades out
var _key := ""
var _at := Vector2.ZERO   # where, on this widget
var _up := 0.0      # how visible it is, 0..1


func setup() -> void:
	process_priority = 80   # (after the camera, or it trails the thing by a frame when you turn)


func _process(delta: float) -> void:
	on_screen = Rect2()
	if _allowed():
		_follow(player.interactor.prompt_words(), delta)
	redraw_while(_up > 0.0 and _allowed())


func _allowed() -> bool:
	return interact_prompt and not Talk.is_open and player.interactor != null


func _follow(text: String, delta: float) -> void:
	if text != "":
		_text = text
		_key = Interactor.key_name("interact")
		_at = _spot()
		_up = minf(_up + delta / prompt_fade_in, 1.0) if prompt_fade_in > 0.0 else 1.0
	else:
		_up = maxf(_up - delta / prompt_fade_out, 0.0) if prompt_fade_out > 0.0 else 0.0
	if _up > 0.0:
		var to_screen := _screen() / size
		on_screen = Rect2((_at - _box() * 0.5) * to_screen, _box() * to_screen)


func _screen() -> Vector2:
	return get_tree().root.get_visible_rect().size


## On the thing (a little under its middle), or under the crosshair when it's off the screen.
func _spot() -> Vector2:
	var cam := get_tree().root.get_camera_3d()   # (not this widget's own viewport: in the pixel look that is the small picture the HUD is drawn on)
	var thing: Vector3 = player.interactor.current.call("interact_point")
	var under := UNDER * size.y / _screen().y
	if cam != null and not cam.is_position_behind(thing):
		var at := cam.unproject_position(thing) * size / _screen() + Vector2(0.0, under)
		if Rect2(Vector2.ZERO, size).has_point(at):
			var room := _box() * 0.5 + Vector2.ONE * EDGE
			return at.clamp(room, (size - room).max(room))
	return middle() + Vector2(0.0, BELOW)


func _widths() -> Vector2:   # (of the key, of the words)
	var font := get_theme_default_font()
	return Vector2(UiStyle.hud_text_w(_key, TEXT_SIZE, font), UiStyle.hud_text_w(_text, TEXT_SIZE, font))


func _box() -> Vector2:
	var w := _widths()
	return Vector2(w.x + KEY_PAD * 3.0 + w.y + PAD.x * 2.0, TEXT_SIZE + PAD.y * 2.0 + 4.0) * prompt_size


func draw_widget() -> void:
	if _up <= 0.0 or not _allowed():
		return
	var a := prompt_opacity * _up
	var w := _widths()
	var box := _box() / prompt_size
	draw_set_transform(_at, 0.0, Vector2.ONE * prompt_size)
	draw_style_box(_backing(UiStyle.PANEL.darkened(0.2), 0.75 * a), Rect2(-box * 0.5, box))
	var key := Rect2(-box * 0.5 + Vector2(PAD.x, PAD.y - 1.0), Vector2(w.x + KEY_PAD * 2.0, box.y - PAD.y * 2.0 + 2.0))
	draw_style_box(_backing(Color(1, 1, 1), 0.92 * a), key)
	var font := get_theme_default_font()
	var px := PixelHud.text(TEXT_SIZE)
	var line := (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, Vector2(key.position.x + KEY_PAD, line), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.06, 0.03, 0.08, a))
	draw_string(font, Vector2(key.end.x + KEY_PAD, line), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.95 * a))
	draw_set_transform(Vector2.ZERO)


func _backing(color: Color, a: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, a)
	s.set_corner_radius_all(0 if PixelHud.on else 5)
	return s


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (The word "dodge" goes by this one's opacity and size.)
func lab_needs() -> Dictionary:
	var words := {LabKnobs.ANY: [{"interact_prompt": [true]}, {"dodge_word": [true]}]}
	return {"prompt_fade_in": {"interact_prompt": [true]}, "prompt_fade_out": {"interact_prompt": [true]}, "prompt_opacity": words, "prompt_size": words}
