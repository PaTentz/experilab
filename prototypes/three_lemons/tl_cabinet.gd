class_name TLCabinet
extends RefCounted
## The slot-machine cabinet parts, drawn in code: the marquee (neon title with a dodgy letter and
## chasing bulbs, one of them dead), the pull lever, and LED number displays. Depth is faked with
## light and shadow (slabs, the side wall, the deck, button shine): no real 3D, so text stays sharp
## and clicks land where they look.

## A lit, bevelled slab: a rounded box with an optional metal trim on its rim, raised or sunken, with a
## soft drop shadow. The light comes from the top left (the casino's ceiling lights). `head` (-1..1)
## is where the player's head is: the shine on glossy paint slides with it.
const SLAB_SHADER := """
shader_type canvas_item;
uniform vec2 px = vec2(100.0);
uniform float pad = 0.0;
uniform vec4 base : source_color = vec4(0.36, 0.05, 0.09, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.82, 0.25, 1.0);
uniform float radius = 20.0;
uniform float rim_w = 0.0;
uniform float bevel = 8.0;
uniform float sunken = 0.0;
uniform float gloss = 0.0;
uniform float shadow = 0.0;
uniform vec2 head = vec2(0.0);
uniform vec2 glow_at = vec2(-9999.0);
uniform vec4 glow_col : source_color = vec4(1.0);
uniform float glow_amt = 0.0;
uniform float glow_r = 380.0;

float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 q = UV * px - px * 0.5;
	vec2 hb = px * 0.5 - pad;
	float r = min(radius, min(hb.x, hb.y));
	float d = box(q, hb, r);
	vec2 g = vec2(box(q + vec2(1.0, 0.0), hb, r) - box(q - vec2(1.0, 0.0), hb, r),
		box(q + vec2(0.0, 1.0), hb, r) - box(q - vec2(0.0, 1.0), hb, r));
	g /= max(length(g), 0.0001);
	float t = -d;
	vec3 L = normalize(vec3(-0.45, -0.8, 0.55));
	vec3 n = vec3(0.0, 0.0, 1.0);
	vec2 uvs = (q + hb) / (hb * 2.0);
	vec3 col = base.rgb * (1.12 - 0.3 * uvs.y);
	float metal = 0.0;
	if (t < rim_w) {
		float h = clamp(t / rim_w, 0.0, 1.0);
		n = normalize(vec3(g * (1.0 - 2.0 * h) * 0.95, 0.6));
		col = rim.rgb;
		metal = 1.0;
	} else if (t < rim_w + bevel) {
		float h = (t - rim_w) / bevel;
		n = normalize(vec3(g * (1.0 - h) * 0.85 * (sunken > 0.5 ? -1.0 : 1.0), 1.0));
	}
	float diff = max(dot(n, L), 0.0);
	float spec = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), metal > 0.5 ? 14.0 : 40.0);
	vec3 lit = col * (0.42 + 0.75 * diff) + vec3(spec) * (metal > 0.5 ? 0.6 : 0.2);
	if (sunken > 0.5 && metal < 0.5) {
		// the top and left edges of a recess cast a shadow into it
		float di = box(q - vec2(4.0, 7.0), hb - vec2(rim_w), max(r - rim_w, 0.0));
		lit *= 1.0 - 0.45 * smoothstep(-9.0, 1.0, di);
	}
	float sx = uvs.x - 0.16 - head.x * 0.06;
	lit += gloss * (0.09 * exp(-sx * sx / 0.004) + 0.05 * exp(-(sx - 0.08) * (sx - 0.08) / 0.0005)) * (1.0 - metal) * (1.0 - uvs.y * 0.6);
	// light from the reel window falling on the paint (it flares on wins)
	float gd = length(UV * px - glow_at) / glow_r;
	lit += glow_col.rgb * glow_amt * exp(-gd * gd * 2.0) * (metal > 0.5 ? 0.6 : 1.0) * (0.5 + 0.5 * diff);
	float inside = 1.0 - smoothstep(-0.8, 0.8, d);
	float sh = 0.0;
	if (shadow > 0.0) {
		float ds = box(q - vec2(shadow * 0.35, shadow * 0.7) - head * shadow * 0.45, hb, r);
		sh = (1.0 - smoothstep(-shadow * 0.6, shadow, ds)) * 0.6;
	}
	COLOR = vec4(lit * inside, max(inside, sh));
}
"""

## The room behind the machine: a dim wall with faint stripes, lit by a ceiling spot above the cabinet.
const ROOM_SHADER := """
shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec4 wall : source_color = vec4(0.105, 0.078, 0.149, 1.0);
uniform vec2 head = vec2(0.0);
void fragment() {
	vec2 p = UV * px - head * 14.0;
	float spot = exp(-pow(length((p - vec2(420.0, -60.0)) / vec2(640.0, 720.0)), 2.0) * 1.3);
	float spot2 = exp(-pow(length((p - vec2(1070.0, -40.0)) / vec2(380.0, 620.0)), 2.0) * 1.6);
	vec3 c = wall.rgb * (0.4 + 0.85 * spot + 0.45 * spot2);
	c *= 1.0 + 0.05 * step(0.5, fract(p.x / 38.0));
	vec2 v = UV - 0.5;
	c *= 1.0 - 0.8 * dot(v, v);
	COLOR = vec4(c, 1.0);
}
"""

## A sheet of glass: a faint diagonal reflection that slides when the head moves.
const GLASS_SHADER := """
shader_type canvas_item;
uniform vec2 head = vec2(0.0);
uniform float amt = 0.09;
void fragment() {
	float b = UV.x * 0.55 + UV.y * 0.45 - 0.32 - head.x * 0.18 - head.y * 0.08;
	float s = exp(-b * b / 0.006) * amt + exp(-(b - 0.12) * (b - 0.12) / 0.0007) * amt * 0.7;
	COLOR = vec4(1.0, 1.0, 1.0, s * (1.0 - UV.y * 0.5));
}
"""

static var _slab_shader: Shader
static var _glass_shader: Shader


## A slab (see SLAB_SHADER) covering `rect`, plus `pad` pixels around it for the shadow. Options are
## the shader's uniforms: rim, rim_w, radius, bevel, sunken, gloss, shadow, pad.
static func slab(parent: Control, rect: Rect2, base: Color, opts := {}) -> ColorRect:
	if _slab_shader == null:
		_slab_shader = Shader.new()
		_slab_shader.code = SLAB_SHADER
	var pad: float = opts.get("pad", 0.0)
	var c := ColorRect.new()
	c.position = rect.position - Vector2(pad, pad)
	c.size = rect.size + Vector2(pad, pad) * 2.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _slab_shader
	mat.set_shader_parameter("px", c.size)
	mat.set_shader_parameter("base", base)
	for k in opts:
		mat.set_shader_parameter(k, opts[k])
	c.material = mat
	parent.add_child(c)
	return c


## Glass over `rect` (above whatever is drawn before it). Returns it; its material takes `head`.
static func glass(parent: Control, rect: Rect2, amt := 0.09) -> ColorRect:
	if _glass_shader == null:
		_glass_shader = Shader.new()
		_glass_shader.code = GLASS_SHADER
	var c := ColorRect.new()
	c.position = rect.position
	c.size = rect.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _glass_shader
	mat.set_shader_parameter("amt", amt)
	c.material = mat
	parent.add_child(c)
	return c


## A recessed metal bezel around a display (LEDs, gauges, the ticker).
static func well(parent: Control, rect: Rect2) -> ColorRect:
	return slab(parent, rect.grow(4), Color("050307"), {"rim": Color("8a7a4a"), "rim_w": 4.0, "radius": 9.0, "bevel": 0.0})


## The cabinet's right side wall, seen a little from the right: a dark trapezoid going back.
class SideWall extends Control:
	var col := Color("5c0d18")
	var head := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var a := col.darkened(0.45)
		var b := col.darkened(0.78)
		var bx := 802.0 + head.x * 12.0
		var by := head.y * 8.0
		var pts := PackedVector2Array([Vector2(768, 24), Vector2(bx, 48 + by), Vector2(bx, 700 + by), Vector2(768, 724)])
		draw_polygon(pts, PackedColorArray([a, a.darkened(0.25), b, b]))
		draw_line(Vector2(bx, 48 + by), Vector2(bx, 700 + by), Color(0, 0, 0, 0.55), 2.0)


## The button deck: a shelf that sticks out of the cabinet, seen from above (far edge narrower).
class Deck extends Control:
	const FAR := 642.0
	const NEAR := 708.0
	var head := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var nx := -head.x * 8.0
		var top := PackedVector2Array([Vector2(36, FAR), Vector2(768, FAR), Vector2(790 + nx, NEAR), Vector2(14 + nx, NEAR)])
		var c_far := Color("16121c")
		var c_near := Color("3b3446")
		draw_polygon(top, PackedColorArray([c_far, c_far, c_near, c_near]))
		draw_line(Vector2(36, FAR), Vector2(768, FAR), Color(0, 0, 0, 0.7), 3.0)  # where it meets the cabinet
		var lip := PackedVector2Array([Vector2(14 + nx, NEAR), Vector2(790 + nx, NEAR), Vector2(790 + nx, 722), Vector2(14 + nx, 722)])
		draw_polygon(lip, PackedColorArray([Color("1a1520"), Color("1a1520"), Color("060408"), Color("060408")]))
		draw_line(Vector2(14 + nx, NEAR), Vector2(790 + nx, NEAR), Color("ffd23f"), 2.0)  # the brass edge you lean on
		draw_line(Vector2(14 + nx, NEAR + 2), Vector2(790 + nx, NEAR + 2), Color("7a5c12"), 1.0)


## The shine on an arcade button. Sits on the button and sinks with it when it is pressed.
class Gloss extends Control:
	var _mode := -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		(get_parent() as Control).resized.connect(queue_redraw)

	func _process(_delta: float) -> void:
		var b := get_parent() as Button
		var mode := b.get_draw_mode() + (10 if b.disabled else 0)
		if mode != _mode:
			_mode = mode
			queue_redraw()
			var down := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
			for c in b.get_children():  # the key labels sink with the face
				if c is Label:
					if not c.has_meta("up_y"):
						c.set_meta("up_y", c.position.y)
					c.position.y = c.get_meta("up_y") + (5.0 if down else 0.0)

	func _draw() -> void:
		var b := get_parent() as Button
		var mode := b.get_draw_mode()
		var down := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.06 if b.disabled else 0.17)
		st.set_corner_radius_all(9)
		var sz := b.size  # the button's, so the shine always fits it
		var y0 := 9.0 if down else 4.0
		draw_style_box(st, Rect2(7, y0, sz.x - 14, (sz.y - 14) * 0.42))
		var y1 := sz.y * 0.5 + (2.0 if down else 0.0)
		var y2 := sz.y - (4.0 if down else 9.0)
		var clear := Color(0, 0, 0, 0)
		var dark := Color(0, 0, 0, 0.1 if b.disabled else 0.2)
		draw_polygon(PackedVector2Array([Vector2(5, y1), Vector2(sz.x - 5, y1), Vector2(sz.x - 9, y2), Vector2(9, y2)]),
			PackedColorArray([clear, clear, dark, dark]))
		draw_line(Vector2(14, y0 + 1), Vector2(sz.x - 14, y0 + 1), Color(1, 1, 1, 0.1 if b.disabled else 0.35), 1.0)




## The neon sign on top. Bulbs chase around the edge; `party(seconds)` makes them all flash.
## The "L" has a loose wire: now and then the sign reads THREE EMONS.
class Marquee extends Control:
	const BULB_GAP := 26.0
	const DEAD_BULB := 7
	var title := "THREE LEMONS"
	var neon := Color("ff3fa4")
	var _letters: Array[Label] = []
	var _phase := 0.0
	var _party := 0.0
	var _off: Dictionary = {}  # letter index -> seconds left dark
	var _rng := RandomNumberGenerator.new()

	var _row: HBoxContainer

	func _ready() -> void:
		_rng.randomize()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row = HBoxContainer.new()
		_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_row.add_theme_constant_override("separation", 2)
		_row.set_anchors_preset(Control.PRESET_FULL_RECT)
		_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_row)
		_letters_build()

	## A new game: new title, new neon colour.
	func set_title(t: String, col: Color) -> void:
		title = t
		neon = col
		_off.clear()
		_letters_build()

	func _letters_build() -> void:
		for l in _letters:
			l.queue_free()
		_letters.clear()
		var row := _row
		var fs := 50 if title.length() <= 13 else 42
		for ch in title:
			var l := Label.new()
			l.text = ch
			l.add_theme_font_size_override("font_size", fs)
			l.add_theme_color_override("font_color", Color("fff2fb"))
			l.add_theme_color_override("font_outline_color", neon)
			l.add_theme_constant_override("outline_size", 6)
			l.add_theme_color_override("font_shadow_color", Color(neon, 0.7))
			l.add_theme_constant_override("shadow_outline_size", 22)
			l.add_theme_constant_override("shadow_offset_x", 0)
			l.add_theme_constant_override("shadow_offset_y", 0)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.size_flags_vertical = Control.SIZE_FILL
			row.add_child(l)
			_letters.append(l)

	func party(seconds: float) -> void:
		_party = maxf(_party, seconds)

	func _process(delta: float) -> void:
		_phase += delta * (14.0 if _party > 0.0 else 4.0)
		_party = maxf(0.0, _party - delta)
		# The loose wire.
		for i in _letters.size():
			if _off.has(i):
				_off[i] -= delta
				if _off[i] <= 0.0:
					_off.erase(i)
		if _rng.randf() < delta * 0.35:
			var i := title.find("L") if _rng.randf() < 0.6 else _rng.randi_range(0, title.length() - 1)
			if i < 0:
				i = _rng.randi_range(0, title.length() - 1)
			if title[i] != " ":
				_off[i] = _rng.randf_range(0.08, 1.6)
		for i in _letters.size():
			var dark := _off.has(i) and _party <= 0.0
			_letters[i].modulate = Color(0.25, 0.2, 0.25) if dark else Color.WHITE
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("120a14"))
		draw_rect(r.grow(-4), Color("2a0d22"), false, 3.0)
		var pts := _perimeter(r.grow(-10))
		for i in pts.size():
			var lit: bool
			if _party > 0.0:
				lit = int(_phase) % 2 == i % 2
			else:
				lit = (i + int(_phase)) % 4 == 0
			var col := Color("ffd23f") if lit else Color("5a4410")
			if i == DEAD_BULB:
				col = Color("2b2b2b")  # dead. nobody fixed it.
				if _rng.randf() < 0.01:
					col = Color("ffffff")  # ...sparks
			if lit:
				draw_circle(pts[i], 9.0, Color(col, 0.25))
			draw_circle(pts[i], 5.0, col)

	func _perimeter(r: Rect2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var x := r.position.x
		while x <= r.end.x:
			out.append(Vector2(x, r.position.y))
			x += BULB_GAP
		var y := r.position.y + BULB_GAP
		while y <= r.end.y:
			out.append(Vector2(r.end.x, y))
			y += BULB_GAP
		x = r.end.x - BULB_GAP
		while x >= r.position.x:
			out.append(Vector2(x, r.end.y))
			x -= BULB_GAP
		y = r.end.y - BULB_GAP
		while y > r.position.y:
			out.append(Vector2(r.position.x, y))
			y -= BULB_GAP
		return out


## The one-armed bandit's arm. Click (or drag down) to pull; it emits `pulled`.
class Lever extends Control:
	signal pulled
	var pull := 0.0  # 0 = up, 1 = all the way down

	func _ready() -> void:
		custom_minimum_size = Vector2(80, 330)
		size = custom_minimum_size
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func yank() -> void:
		var tw := create_tween()
		tw.tween_method(_set_pull, pull, 1.0, 0.12).set_ease(Tween.EASE_IN)
		tw.tween_method(_set_pull, 1.0, 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	func _set_pull(v: float) -> void:
		pull = v
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pulled.emit()
			accept_event()

	func _draw() -> void:
		# The housing bolted to the cabinet.
		var base := Rect2(0, 190, 34, 90)
		draw_rect(base, Color("8d8d99"))
		draw_rect(Rect2(base.position + Vector2(4, 4), base.size - Vector2(8, 8)), Color("b8b8c6"))
		draw_rect(base, Color("3c3c46"), false, 2.0)
		# The rod swings down: its end moves from high up to below the pivot.
		var pivot := Vector2(26, 236)
		var knob := pivot + Vector2(28, lerpf(-200.0, 70.0, pull))
		var sh := Vector2(9, 12)  # its shadow, thrown down and right by the ceiling light
		draw_line(pivot + sh * 0.3, knob + sh, Color(0, 0, 0, 0.28), 11.0)
		draw_circle(knob + sh, 25.0, Color(0, 0, 0, 0.28))
		draw_line(pivot, knob, Color("4a4a55"), 12.0)
		draw_line(pivot, knob, Color("d9d9e6"), 7.0)
		draw_line(pivot + Vector2(-2, 0), knob + Vector2(-2, 0), Color.WHITE, 2.0)
		draw_circle(pivot, 10.0, Color("6c6c78"))
		# The red ball.
		draw_circle(knob, 26.0, Color("5a0a14"))
		for i in 9:  # a shaded sphere: each smaller circle nearer the light
			var k := i / 8.0
			draw_circle(knob + Vector2(-7, -7) * k, 24.0 * (1.0 - k * 0.72), Color("8f1222").lerp(Color("ff5a6e"), k))
		draw_circle(knob + Vector2(-9, -10), 5.0, Color(1, 1, 1, 0.75))


## THE WHEEL OF MISFORTUNE: segments drawn in code, pegs on the rim, a rubber flapper at the top.
## `spin_to(i, dur, ending)` lands on i: a wind-up, a long slow crawl, then one of three endings
## (tips over the last peg / nearly reaches the next segment and rolls back / just stops), then the
## winning segment lights up. The flapper bends on every peg; `ticked(speed)`.
class Wheel extends Control:
	signal ticked(speed: float)
	const COLS := [Color("e3243b"), Color("ffd23f"), Color("2e6fd8"), Color("1f9e45"), Color("c98a12"), Color("8a2be2")]
	var labels: Array = []
	var angle := 0.0
	var win_seg := -1  # lit after landing
	var _last_peg := 0
	var _last_angle := 0.0
	var _speed := 0.0  # radians per second (smoothed)
	var _flap := 0.0  # the flapper's bend (radians)
	var _flap_v := 0.0
	var _chase := 0.0
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## `ending` only changes the show; the wheel always lands on i (the rules decided it already):
	## "tip"   crawls up to the last peg before i, teeters, leans, tips over into i;
	## "back"  crawls through i almost into the next segment, leans on that peg, rolls back into i;
	## "clean" just slows and stops inside i, no drama (so the other two stay a surprise).
	func spin_to(i: int, dur: float, ending := "tip") -> void:
		win_seg = -1
		var step := TAU / labels.size()
		var target := angle - fposmod(angle + i * step, TAU) - TAU * 4.0
		var tw := create_tween()
		tw.tween_property(self, "angle", angle + 0.3, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)  # wind-up
		match ending:
			"back":
				var edge := target - step * 0.5 + 0.03  # on the peg into the NEXT segment, still in i
				tw.tween_property(self, "angle", edge, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)  # the long crawl
				tw.tween_property(self, "angle", edge - 0.018, 0.35).set_trans(Tween.TRANS_SINE)  # pushes on the peg...
				tw.tween_property(self, "angle", edge + 0.006, 0.22).set_trans(Tween.TRANS_SINE)  # ...gives...
				tw.tween_property(self, "angle", edge - 0.014, 0.3).set_trans(Tween.TRANS_SINE)  # ...pushes once more...
				tw.tween_property(self, "angle", target + 0.04, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)  # ...rolls back
				tw.tween_property(self, "angle", target, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			"clean":
				var rest := target + randf_range(-0.22, 0.22) * step  # anywhere inside i, off-centre like a real wheel
				tw.tween_property(self, "angle", rest, dur + 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_:
				var edge := target + step * 0.5 + 0.035  # resting on the peg just before the winning segment
				tw.tween_property(self, "angle", edge, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)  # the long crawl
				tw.tween_property(self, "angle", edge + 0.02, 0.22).set_trans(Tween.TRANS_SINE)  # teeters back...
				tw.tween_property(self, "angle", edge - 0.012, 0.3).set_trans(Tween.TRANS_SINE)  # ...leans on the peg...
				tw.tween_property(self, "angle", target - 0.05, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)  # ...tips over
				tw.tween_property(self, "angle", target, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		await tw.finished
		win_seg = i
		_t = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if labels.is_empty():
			return
		var step := TAU / labels.size()
		var v := absf(angle - _last_angle) / maxf(delta, 0.001)
		_speed = lerpf(_speed, v, 0.35)
		var peg := int(floor(angle / step - 0.5))
		if peg != _last_peg:
			# a peg hits the flapper: it bends the way the wheel turns, harder when fast
			_flap_v += signf(angle - _last_angle) * clampf(2.0 + _speed * 0.9, 2.0, 14.0)
			_last_peg = peg
			ticked.emit(_speed)
		_last_angle = angle
		# the flapper is a spring
		_flap_v += (-260.0 * _flap - 9.0 * _flap_v) * delta
		_flap = clampf(_flap + _flap_v * delta, -0.6, 0.6)
		_chase += delta * (3.0 + _speed * 2.5)
		queue_redraw()

	func _draw() -> void:
		var n := labels.size()
		if n == 0:
			return
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5 - 24.0
		c.y += 8.0  # room above for the flapper, inside the screen
		var step := TAU / n
		var font := ThemeDB.fallback_font
		var blur := clampf((_speed - 6.0) / 14.0, 0.0, 1.0)  # labels smear when it's fast
		var lit := win_seg >= 0
		var pulse := 0.5 + 0.5 * sin(_t * 10.0)
		draw_circle(c + Vector2(6, 9), rad + 12.0, Color(0, 0, 0, 0.45))  # its shadow
		draw_circle(c, rad + 12.0, Color("3a2a10"))
		draw_circle(c, rad + 8.0, Color("ffd23f"))
		for i in n:
			var mid := angle + i * step - PI * 0.5
			var pts := PackedVector2Array([c])
			for k in 9:
				var a := mid - step * 0.5 + step * k / 8.0
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			var col: Color = COLS[i % COLS.size()]
			if String(labels[i]).begins_with("GRANDMA"):
				col = Color("3b3b44")
			if lit:
				col = col.lightened(0.2 + 0.25 * pulse) if i == win_seg else col.darkened(0.6)
			draw_colored_polygon(pts, col)
			# a little curve of light on every segment: it's a dome, not a plate
			var shine := PackedVector2Array([c])
			for k in 5:
				var a := mid - step * 0.3 + step * 0.6 * k / 4.0
				shine.append(c + Vector2(cos(a), sin(a)) * rad * 0.92)
			draw_colored_polygon(shine, Color(1, 1, 1, 0.06))
			draw_polyline(pts + PackedVector2Array([c]), Color(0, 0, 0, 0.5), 2.0)
			draw_set_transform(c + Vector2(cos(mid), sin(mid)) * rad * 0.64, mid + PI * 0.5)
			var lines := String(labels[i]).split("\n")
			var room := 2.0 * rad * 0.64 * sin(step * 0.5) - 8.0
			var fs := 17
			for ln in lines:
				while fs > 9 and font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
					fs -= 1
			var ta := 1.0 - 0.75 * blur
			if lit and i != win_seg:
				ta = 0.45
			for li in lines.size():
				var y := (li - (lines.size() - 1) * 0.5) * (fs + 1.0) + 6.0
				draw_string_outline(font, Vector2(-60, y), lines[li], HORIZONTAL_ALIGNMENT_CENTER, 120, fs, 4, Color(0, 0, 0, ta))
				draw_string(font, Vector2(-60, y), lines[li], HORIZONTAL_ALIGNMENT_CENTER, 120, fs, Color(1, 1, 1, ta))
			draw_set_transform(Vector2.ZERO, 0.0)
		if lit:  # the winner gets a white rim
			var rim := PackedVector2Array()
			var wm := angle + win_seg * step - PI * 0.5
			for k in 13:
				var a := wm - step * 0.5 + step * k / 12.0
				rim.append(c + Vector2(cos(a), sin(a)) * (rad - 2.0))
			rim.append(c)
			rim.append(rim[0])
			draw_polyline(rim, Color(1, 1, 1, 0.6 + 0.4 * pulse), 4.0)
		# the pegs: brass studs; the rim bulbs chase faster as it spins and all flash on a win
		for i in n:
			var a := angle + i * step - PI * 0.5 - step * 0.5
			var pp := c + Vector2(cos(a), sin(a)) * (rad + 4.0)
			draw_circle(pp + Vector2(1, 2), 4.5, Color(0, 0, 0, 0.5))
			var on := (int(_chase) + i) % 3 == 0
			if lit:
				on = int(_t * 8.0) % 2 == i % 2
			draw_circle(pp, 4.5, Color("fff2b0") if on else Color("b08a2a"))
			if on:
				draw_circle(pp, 8.0, Color(1, 0.95, 0.7, 0.25))
		draw_circle(c, 26.0, Color("ffd23f"))
		draw_circle(c, 20.0, Color("e3243b"))
		draw_circle(c + Vector2(-6, -6), 6.0, Color(1, 1, 1, 0.5))
		# the flapper: hangs from a pin at the top, bends on the pegs
		var pin := Vector2(c.x, c.y - rad - 16.0)
		var tri := [Vector2(0, 34), Vector2(-13, 0), Vector2(13, 0)]
		var poly := PackedVector2Array()
		for v in tri:
			poly.append(pin + (v as Vector2).rotated(_flap))
		draw_colored_polygon(PackedVector2Array([poly[0] + Vector2(4, 5), poly[1] + Vector2(4, 5), poly[2] + Vector2(4, 5)]), Color(0, 0, 0, 0.4))
		draw_colored_polygon(poly, Color.WHITE)
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[0]]), Color.BLACK, 2.0)
		draw_circle(pin, 6.0, Color("8d8d99"))
		draw_circle(pin + Vector2(-1, -1), 3.5, Color("d9d9e6"))


## A vertical meter on the cabinet (the FEVER thermometer, the DUE-O-METER). `blink` flashes it.
class Gauge extends Control:
	var title := ""
	var value := 0.0  # 0..1
	var col := Color.RED
	var note := ""
	var blink := false
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("050307"))
		draw_rect(r, Color("6b5a2a"), false, 2.0)
		draw_string(font, Vector2(0, 16), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color("b9a46a"))
		var tube := Rect2(size.x * 0.5 - 12, 26, 24, size.y - 84)
		draw_rect(tube, Color("1a1420"))
		var h := tube.size.y * clampf(value, 0.0, 1.0)
		var c := col
		if blink and int(_t * 6.0) % 2 == 0:
			c = Color.WHITE
		draw_rect(Rect2(tube.position.x, tube.end.y - h, tube.size.x, h), c)
		if h > 0.0:
			draw_rect(Rect2(tube.position.x, tube.end.y - h, tube.size.x, h).grow(3), Color(c, 0.25), false, 4.0)
		for i in 11:
			var y := tube.position.y + tube.size.y * i / 10.0
			draw_line(Vector2(tube.end.x, y), Vector2(tube.end.x + (8 if i % 5 == 0 else 4), y), Color("6b5a2a"), 1.0)
		draw_rect(tube, Color("c9c9d6"), false, 2.0)
		var y := size.y - 30.0
		for line in note.split("\n"):
			draw_string(font, Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, c if blink else Color("f4eefc"))
			y += 16.0


## An LED number display: black box, title above, glowing digits. Returns the digit label.
static func led(parent: Control, title: String, pos: Vector2, width: float, col: Color) -> Label:
	well(parent, Rect2(pos, Vector2(width, 58)))
	var box := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("050307")
	st.border_color = Color("6b5a2a")
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	box.add_theme_stylebox_override("panel", st)
	box.position = pos
	box.size = Vector2(width, 58)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Color("b9a46a"))
	t.position = Vector2(8, 2)
	box.add_child(t)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Lucida Console", "Courier New", "monospace"])
	font.font_weight = 700
	var v := Label.new()
	v.add_theme_font_override("font", font)
	v.add_theme_font_size_override("font_size", 32)
	v.add_theme_color_override("font_color", col)
	v.add_theme_color_override("font_shadow_color", Color(col, 0.55))
	v.add_theme_constant_override("shadow_outline_size", 10)
	v.add_theme_constant_override("shadow_offset_x", 0)
	v.add_theme_constant_override("shadow_offset_y", 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.position = Vector2(6, 14)
	v.size = Vector2(width - 14, 40)
	box.add_child(v)
	return v


## A chunky arcade button: rounded, coloured, with a shine and a shadow; pressed, the face sinks in.
static func style_button(b: Button, col: Color, font_size := 18) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		var c := col
		match state:
			"hover": c = col.lightened(0.15)
			"pressed": c = col.darkened(0.3)
			"disabled": c = col.darkened(0.6)
		st.bg_color = c
		st.border_color = c.darkened(0.45)
		st.set_border_width_all(3)
		st.border_width_bottom = 2 if state == "pressed" else 7
		st.set_corner_radius_all(14)
		st.set_content_margin_all(6)
		st.shadow_color = Color(0, 0, 0, 0.45)
		if state == "pressed":
			st.expand_margin_top = -5.0  # the face goes down 5 px...
			st.content_margin_top = 11.0  # ...and the label with it
			st.shadow_size = 1
			st.shadow_offset = Vector2(0, 1)
		else:
			st.shadow_size = 5
			st.shadow_offset = Vector2(3, 5)
		b.add_theme_stylebox_override(state, st)
	if not b.has_meta("gloss"):
		b.set_meta("gloss", true)
		b.add_child(Gloss.new())
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0.8))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.add_theme_constant_override("outline_size", 4)


## A crooked sticker slapped on the cabinet.
static func sticker(parent: Control, text: String, pos: Vector2, angle_deg: float, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(3)
	st.set_content_margin_all(5)
	st.shadow_color = Color(0, 0, 0, 0.4)
	st.shadow_size = 3
	l.add_theme_stylebox_override("normal", st)
	l.custom_minimum_size = Vector2(104, 0)
	l.position = pos
	l.rotation_degrees = angle_deg
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
