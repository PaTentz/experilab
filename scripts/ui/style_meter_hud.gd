class_name StyleMeterHud
extends Control
## The style meter on screen (docs/style_meter.md, "Code"), upper right: the big rank LETTER in
## its colour (what you read mid-fight, from the corner of your eye), its word under it, a thin
## bar for how far into the rank you are, and the feed under that (what you just did, newest
## nearest the letter, older ones below). A rank up slams the letter in; a hit breaks the old one apart. Pure
## _draw: reads the player's StyleMeter every frame.

## Shows the style meter (Settings: "style meter").
@export var shown := true
## Everything's size, times this (Settings: "style meter size").
@export_range(0.5, 2.0, 0.05) var size_mult := 1.0
## How solid the big letter, its word and its bar are: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var rank_opacity := 1.0
## How long the rank takes to appear when you get your first, in seconds. 0 = at once.
@export_range(0.0, 2.0, 0.05) var rank_fade_in := 0.0
## How long the letter takes to fade out once the rank is gone, in seconds. 0 = gone at once.
@export_range(0.0, 3.0, 0.05) var rank_fade_out := 0.4
## How solid the lines under it are (what you just did): 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var feed_opacity := 1.0
## How long a line of the list takes to appear, in seconds. 0 = at once.
@export_range(0.0, 1.0, 0.05) var feed_fade_in := 0.0
## How long a line takes to fade out at its end, in seconds. 0 = gone at once.
@export_range(0.0, 3.0, 0.05) var feed_fade_out := 0.5
## Letter height in pixels.
@export_range(20, 200, 1) var letter_size := 84
## The rank's word, in pixels.
@export_range(8, 60, 1) var word_size := 22
## The "heals x1.8" line under the bar (what your rank does to your heals), in pixels.
@export_range(8, 40, 1) var heal_size := 15
## Feed lines, in pixels.
@export_range(8, 40, 1) var feed_size := 17
## Where the letter sits: this share of the screen's height from the top.
@export_range(0.0, 0.6, 0.01) var from_top := 0.24
## Gap to the screen's right side, pixels.
@export_range(0, 300, 1) var from_right := 56
## How far the letters lean (0 = upright; more = a harder slant).
@export_range(0.0, 0.6, 0.01) var slant := 0.25
## How big a rank up slams in (0.6 = starts 60% bigger).
@export_range(0.0, 2.0, 0.05) var pop := 0.6

var _meter: StyleMeter
var _pop_at := -10.0
var _broke := {}        ## the letter a hit broke: {letter, color, t}
var _came_at := -10.0   ## when the rank came up
var _last := {}         ## the last rank shown: {letter, color} (it fades out when the rank is gone)
var _gone_at := -10.0
var _t := 0.0            ## its clock: game seconds, not slowed by hit-stop or slow-mo


func _ready() -> void:
	add_to_group(&"pop_ups")   # (drawn again when the Lab changes a knob, paused too)
	add_to_group("style_ui")   # (its own Lab section, "Style meter UI")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.001)
	var p := get_tree().get_first_node_in_group("player") as Player
	var m: StyleMeter = p.style if p != null else null
	if m != _meter:
		if _meter != null and is_instance_valid(_meter) and _meter.rank_changed.is_connected(_on_rank):
			_meter.rank_changed.disconnect(_on_rank)
		_meter = m
		if _meter != null:
			_meter.rank_changed.connect(_on_rank)
	queue_redraw()


func _on_rank(r: int, up: bool, by_hit: bool) -> void:
	var now := _now()
	if by_hit and not _last.is_empty():
		_broke = {"letter": _last["letter"], "color": _last["color"], "t": now}
	if r >= 0:
		if _gone_at >= _came_at:
			_came_at = now
		var d := _meter.rank_def()
		_last = {"letter": d.letter, "color": d.color}
		if up:
			_pop_at = now
	else:
		_gone_at = now


## (tests) what it shows now: the letter, the word, the feed lines' text.
func showing() -> Dictionary:
	var lines: PackedStringArray = []
	if _meter != null:
		for e: Dictionary in _meter.feed:
			lines.append(((String(e.get("tag", "")) + " ") if String(e.get("tag", "")) != "" else "") + _line_text(e))
	return {"letter": _meter.letter() if _meter != null else "", "word": _meter.rank_word if _meter != null else "",
		"heals": _meter.heal_boost_now() if _meter != null else 1.0,
		"feed": lines, "visible": _visible_now()}


func _visible_now() -> bool:
	return shown and _meter != null and _meter.on and (_meter.rank >= 0 or not _meter.feed.is_empty() or _now() - _gone_at < rank_fade_out)


func _draw() -> void:
	if not _visible_now():
		return
	var font := get_theme_default_font()
	var now := _now()
	var k := size_mult
	var solid := rank_opacity * (clampf((now - _came_at) / rank_fade_in, 0.0, 1.0) if rank_fade_in > 0.0 else 1.0)
	var right := size.x - from_right * k
	var base := Vector2(right, size.y * from_top)   # the letter's baseline, right edge
	var d := _meter.rank_def()
	# The letter (or the last one fading out after the rank's gone).
	var letter := PixelHud.sign_of(d.letter if d != null else String(_last.get("letter", "")), PixelHud.RANK)
	var col: Color = d.color if d != null else _last.get("color", Color.WHITE)
	var a := 1.0 if d != null else clampf(1.0 - (now - _gone_at) / maxf(rank_fade_out, 0.001), 0.0, 1.0)
	var ls := PixelHud.text(int(letter_size * k), PixelHud.RANK_SIZE, 84)
	if letter != "" and a > 0.0:
		var s := 1.0 + pop * clampf(1.0 - (now - _pop_at) / 0.18, 0.0, 1.0)
		var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
		_slanted(font, base + Vector2(-w * s, 0.0), letter, int(ls * s), Color(col, a * solid), 6)
	# The one a hit broke: two halves falling apart.
	if not _broke.is_empty():
		var t := now - float(_broke["t"])
		if t > 0.5:
			_broke = {}
		else:
			var bl := PixelHud.sign_of(String(_broke["letter"]), PixelHud.RANK)
			var w := font.get_string_size(bl, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
			var c := Color(_broke["color"], 0.8 * (1.0 - t / 0.5) * solid)
			var fall := Vector2(0.0, 260.0 * t * t + 30.0 * t)
			_slanted(font, base + Vector2(-w - 26.0 * t * 60.0 * 0.05, 0.0) + fall, bl, ls, c, 4, -0.9 * t)
			_slanted(font, base + Vector2(-w + 26.0 * t * 60.0 * 0.05, 0.0) + fall * 1.2, bl, ls, Color(c, c.a * 0.7), 4, 0.9 * t)
	if d == null and _meter.feed.is_empty():
		return
	# Its word and the bar.
	var y := base.y + 6.0 * k
	if d != null:
		var ws := PixelHud.text(int(word_size * k), PixelHud.WORD_SIZE, 22)
		var word := PixelHud.sign_of(_meter.rank_word, PixelHud.WORD)
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, ws).x
		y += ws
		_slanted(font, Vector2(right - ww, y), word, ws, Color(col.lightened(0.25), 0.95 * solid), 4)
		y += 7.0 * k
		var bw := 150.0 * k
		draw_rect(Rect2(right - bw, y, bw, 3.0 * k), Color(0, 0, 0, 0.45 * solid))
		draw_rect(Rect2(right - bw, y, bw * _meter.progress(), 3.0 * k), Color(col, 0.9 * solid))
		var hb := _meter.heal_boost_now()
		if hb > 1.0:   # what the rank is worth: your heals (rally, parries) times this
			var hs := PixelHud.text(int(heal_size * k))
			var ht := "heals x%s" % String.num(hb, 2)
			var htw := font.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
			y += 6.0 * k + hs
			_slanted(font, Vector2(right - htw, y), ht, hs, Color(UiStyle.HEALTH, 0.9 * solid), 3)
	# The feed, under it all, newest nearest the letter, older ones further down.
	var fs := PixelHud.text(int(feed_size * k))
	var fy := y + 12.0 * k + fs
	var lines := _meter.feed
	for i in range(lines.size() - 1, -1, -1):
		var e: Dictionary = lines[i]
		var left := _meter.feed_left(e)
		var fa := clampf(left / maxf(feed_fade_out, 0.001), 0.0, 1.0) * feed_opacity
		var born := _meter.feed_age(e)
		if feed_fade_in > 0.0:
			fa *= clampf(born / feed_fade_in, 0.0, 1.0)
		var text := _line_text(e)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var slide := 18.0 * k * clampf(1.0 - born / 0.12, 0.0, 1.0)
		_slanted(font, Vector2(right - tw + slide, fy), text, fs, Color(1, 1, 1, 0.92 * fa), 4)
		var tag := String(e.get("tag", ""))
		if tag != "":   # (freshness: STALE, DEAD, in its colour, left of the line: why it paid less)
			var ts := fs if PixelHud.on else int(fs * 0.8)
			var tgw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
			_slanted(font, Vector2(right - tw + slide - tgw - 8.0 * k, fy), tag, ts, Color(e.get("tag_color", Color.WHITE), 0.95 * fa), 3)
		fy += fs + 4.0 * k


func _line_text(e: Dictionary) -> String:
	var t := String(e["text"])
	return t + ("  x%d" % int(e["count"]) if int(e["count"]) > 1 else "")


## Text leaning forward, with a dark outline. `rot`: a turn (the broken halves).
func _slanted(font: Font, at: Vector2, text: String, fsize: int, col: Color, outline: int, rot := 0.0) -> void:
	draw_set_transform_matrix(Transform2D(rot, Vector2.ONE, 0.0 if PixelHud.on else slant, at))   # (a positive skew leans the tops forward)
	if outline > 0:
		draw_string_outline(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline, Color(0, 0, 0, col.a * 0.8))
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _now() -> float:
	return _t


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Style meter UI"   ## its section in the Lab (F1)
var lab_tab := "Health & style"   ## the Lab tab that section sits in
