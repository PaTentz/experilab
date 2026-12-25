class_name InteractPrompt
extends HudWidget
## What you can use here: the key and what it does ("e  enter molto"), on the thing itself, so you see which one it is; under the crosshair
## while the thing is off the screen. Gone while you talk: the talk shows its own keys. Drawn like your answers in a talk, black with pale letters
## (resources/ui/bubble_look.tres); where the picture has big pixels, plain in theirs.

@export_group("Words under the crosshair")
@export var interact_prompt := true        ## shows a prompt like "e  enter molto" on something you can use when it's in reach
@export_range(0.0, 1.0, 0.05) var prompt_fade_in := 0.0    ## how long that prompt takes to appear, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_fade_out := 0.0   ## how long that prompt takes to go away, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_opacity := 1.0   ## how solid that prompt is (and the word "dodge", when it's on): 1 = solid, 0 = gone
@export_range(0.3, 4.0, 0.05) var prompt_size := 1.0      ## how big they are (1 = normal)

const BELOW := 96.0     ## how far under the crosshair with the thing off the screen, in pixels
const UNDER := 46.0     ## how far under the middle of the thing
const CLEAR := 12.0     ## the crosshair stays clear of it by this much
const SURE := 16.0      ## ...and once it had to go under the crosshair, it goes back above it only with this much more room (he breathes: it would hop there and back)
const AWAY := 45.0      ## the thing has to be this far off the screen before the E leaves it: at the very edge it would hop there and back
const EDGE := 40.0      ## it stays this far inside the screen
const LOOK: BubbleLook = preload("res://resources/ui/bubble_look.tres")
const WORDS := 17         ## how big its words are
const KEY := 19           ## how big the key's name is
const PLAIN := 16         ## (both, with big pixels)
const PLAIN_PAD := Vector2(9.0, 5.0)
const PLAIN_KEY := 7.0

static var on_screen := Rect2()   ## what it covers now, in the game's own screen: people's lines keep off it (Talk.taken)

var _text := ""     # the last one there was: it's still there while it fades out
var _key := ""
var _at := Vector2.ZERO   # where, on this widget
var _up := 0.0      # how visible it is, 0..1
var _mark: Control  # where it is and how solid; it moves with the thing
var _inked: Control # it, drawn: only drawn again for other words
var _drawn := ""
var _room := 0.0
var _pushed := false   # it had to go under the crosshair
var _on_it := false    # it's on the thing, not under the crosshair for want of it


func setup() -> void:
	process_priority = 80   # (after the camera, or it trails the thing by a frame when you turn)
	_mark = Control.new()
	_inked = Control.new()
	for c: Control in [_mark, _inked]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.visible = false
	_inked.draw.connect(_draw_inked)
	_mark.add_child(_inked)
	add_child(_mark)


func _process(delta: float) -> void:
	on_screen = Rect2()
	if _allowed():
		_follow(player.interactor.prompt_words(), delta)
	elif Talk.is_open:
		_up = 0.0   # (it doesn't fade out after the talk it started)
	redraw_while(_up > 0.0 and _allowed() and PixelHud.on)
	_show_mark()


## Where the drawn one is and how it looks, by the settings of now.
func _show_mark() -> void:
	var solid := prompt_opacity * _up * hud.modulate.a
	_mark.visible = solid > 0.0 and _allowed() and not PixelHud.on
	if not _mark.visible:
		return
	_mark.position = _at
	_mark.scale = Vector2.ONE * prompt_size
	_see_through(solid)
	if _drawn != _key + _text:
		_drawn = _key + _text
		_inked.queue_redraw()


## See-through as one thing: not the strip through the key, and the black through both. (The HUD's own see-through is in `solid`: it's taken
## back here, or each layer would get it by itself.)
func _see_through(solid: float) -> void:
	var room := _box().x if solid < 1.0 else 0.0   # (how far round its middle there is something of it)
	if solid == _mark.self_modulate.a and room == _room:
		return
	_room = room
	_mark.modulate.a = 1.0 / hud.modulate.a
	_mark.self_modulate.a = solid
	if solid >= 1.0:
		_mark.queue_redraw()   # (the engine leaves a white box in it when the group goes)
	RenderingServer.canvas_item_set_canvas_group_mode(_mark.get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_DISABLED if solid >= 1.0 else RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, room, true, room)


func _allowed() -> bool:
	return interact_prompt and (not Talk.is_open or Talk.elsewhere()) and player.interactor != null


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
		_on_it = Rect2(Vector2.ZERO, size).grow(AWAY if _on_it else 0.0).has_point(at)
		if _on_it:
			var half := _box() * 0.5
			_pushed = Rect2(at - half, half * 2.0).grow(CLEAR + (SURE if _pushed else 0.0)).has_point(middle())
			if _pushed:
				at.y = maxf(at.y, middle().y + CLEAR + half.y)
			var room := half + Vector2.ONE * EDGE
			return at.clamp(room, (size - room).max(room))
	_on_it = false
	return middle() + Vector2(0.0, BELOW)


func _box() -> Vector2:
	if PixelHud.on:
		var w := _plain_widths()
		return Vector2(w.x + PLAIN_KEY * 3.0 + w.y + PLAIN_PAD.x * 2.0, PLAIN + PLAIN_PAD.y * 2.0 + 4.0) * prompt_size
	var cap := Ink.key_size(_key, KEY, LOOK)
	return Vector2(cap.x + 21.0 + LOOK.font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS).x, cap.y + 1.0) * prompt_size


func draw_widget() -> void:
	_show_mark()   # (the Lab changed something, with the game paused)
	if _up <= 0.0 or not _allowed() or not PixelHud.on:
		return
	draw_set_transform(_at, 0.0, Vector2.ONE * prompt_size)
	_draw_plain(prompt_opacity * _up)
	draw_set_transform(Vector2.ZERO)


## A key stuck on a black strip with the words.
func _draw_inked() -> void:
	var box := _box() / prompt_size
	var from := box * -0.5
	var cap := Ink.key_size(_key, KEY, LOOK)
	var luck := absi(_text.hash()) % 1000
	Ink.slab(_inked, Rect2(from + Vector2(cap.x * 0.5, 0.0), Vector2(box.x - cap.x * 0.5, box.y)), luck, LOOK)
	_inked.draw_string(LOOK.font, from + Vector2(cap.x + 9.0, box.y * 0.5 + 6.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, LOOK.pale)
	Ink.key(_inked, Rect2(from + Vector2(0.0, -1.0), cap), luck, _key, KEY, LOOK)


func _plain_widths() -> Vector2:   # (of the key, of the words)
	var font := get_theme_default_font()
	return Vector2(UiStyle.hud_text_w(_key, PLAIN, font), UiStyle.hud_text_w(_text, PLAIN, font))


func _draw_plain(a: float) -> void:
	var w := _plain_widths()
	var box := _box() / prompt_size
	draw_style_box(_backing(UiStyle.PANEL.darkened(0.2), 0.75 * a), Rect2(-box * 0.5, box))
	var key := Rect2(-box * 0.5 + Vector2(PLAIN_PAD.x, PLAIN_PAD.y - 1.0), Vector2(w.x + PLAIN_KEY * 2.0, box.y - PLAIN_PAD.y * 2.0 + 2.0))
	draw_style_box(_backing(Color(1, 1, 1), 0.92 * a), key)
	var font := get_theme_default_font()
	var px := PixelHud.text(PLAIN)
	var line := (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, Vector2(key.position.x + PLAIN_KEY, line), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.06, 0.03, 0.08, a))
	draw_string(font, Vector2(key.end.x + PLAIN_KEY, line), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.95 * a))


func _backing(color: Color, a: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, a)
	return s


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (The word "dodge" goes by this one's opacity and size.)
func lab_needs() -> Dictionary:
	var words := {LabKnobs.ANY: [{"interact_prompt": [true]}, {"dodge_word": [true]}]}
	return {"prompt_fade_in": {"interact_prompt": [true]}, "prompt_fade_out": {"interact_prompt": [true]}, "prompt_opacity": words, "prompt_size": words}
