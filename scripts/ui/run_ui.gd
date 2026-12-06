extends Control
## Run overlay: boss health bar + clock at the top, 3-2-1 countdown, end screen.
## Pure _draw, reads the Run node every frame.

const OUTLINE := Color(0, 0, 0, 0.85)

var _run: Run
var _chip := 1.0          ## trailing white "damage chip" on the boss bar
var _shown_frac := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run") as Run
	if _run == null:
		return
	var frac := _boss_frac()
	_shown_frac = frac
	_chip = frac if _chip < frac else move_toward(_chip, frac, delta * 0.5)
	queue_redraw()


func _boss_frac() -> float:
	if _run.boss == null or not is_instance_valid(_run.boss):
		return 0.0
	var h: Node = _run.boss.get_node_or_null("HealthComponent")
	if h == null:
		return 0.0
	return clampf(float(h.get("health")) / maxf(float(h.get("max_health")), 1.0), 0.0, 1.0)


func _draw() -> void:
	if _run == null or _run.state == Run.State.SANDBOX:
		return
	var font := get_theme_default_font()
	var cx := size.x * 0.5

	# --- boss bar
	var w := minf(size.x * 0.46, 760.0)
	var bar := Rect2(cx - w * 0.5, 34.0, w, 14.0)
	draw_rect(bar.grow(3.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _chip, bar.size.y)), Color(1, 1, 1, 0.85))
	var phase2 := int(_run.boss.get("phase")) == 2 if _run.boss != null else false
	var fill := Color(1.0, 0.3, 0.45) if phase2 else Color(0.7, 0.4, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown_frac, bar.size.y)), fill)
	if _run.boss != null:
		var mark_x := bar.position.x + bar.size.x * float(_run.boss.get("phase2_at"))
		draw_line(Vector2(mark_x, bar.position.y - 4), Vector2(mark_x, bar.end.y + 4), Color(1, 1, 1, 0.9), 2.0)
	_text(font, Vector2(bar.position.x, bar.position.y - 8), _run.boss_label(), 18, Color(1, 1, 1, 0.95))
	if _run.boss != null and bool(_run.boss.get("stunned")):
		var left: float = _run.boss.call("stun_left")
		var yellow := Color(1.0, 0.85, 0.15)
		if bool(_run.boss.get("stun_bar")):
			var sb := Rect2(bar.position.x, bar.end.y + 5.0, bar.size.x * left, 7.0)
			draw_rect(sb, yellow)
		var msg := String(_run.boss.get("stun_message"))
		var mw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var blink := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
		_text(font, Vector2(bar.end.x - mw, bar.position.y - 8), msg, 18, Color(yellow, blink))
	elif _run.boss != null and _run.boss.has_method("shell_state"):
		# Armored boss: one pip per crack needed, filled as parried shots crack it.
		var sh: Array = _run.boss.call("shell_state")
		var needed := int(sh[1])
		var r := 6.0
		var x := bar.end.x - r
		for i in needed:
			var c := Vector2(x - float(needed - 1 - i) * (r * 2.0 + 6.0), bar.position.y - 14.0)
			draw_circle(c, r + 2.0, OUTLINE)
			draw_circle(c, r, Color(0.3, 0.95, 1.0) if i < int(sh[0]) else Color(1, 1, 1, 0.25))
		var lbl := "SHELL — PARRY TO CRACK"
		var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(font, Vector2(x - float(needed - 1) * (r * 2.0 + 6.0) - r - 10.0 - lw, bar.position.y - 8), lbl, 14, Color(0.75, 0.95, 1.0, 0.9))
	elif _run.boss != null and _run.boss.has_method("status_text"):
		var st := String(_run.boss.call("status_text"))
		var stw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(font, Vector2(bar.end.x - stw, bar.position.y - 8), st, 16, Color(0.6, 1.0, 0.6, 0.95))
	# Posture (the Duelist): grows from the middle out, orange -> red as it nears a break.
	if _run.boss != null and _run.boss.has_method("posture_state") and not bool(_run.boss.get("stunned")):
		var ps: Array = _run.boss.call("posture_state")
		var pf := clampf(float(ps[0]) / maxf(float(ps[1]), 1.0), 0.0, 1.0)
		var pw := bar.size.x * 0.6
		var pb := Rect2(cx - pw * 0.5, bar.end.y + 6.0, pw, 6.0)
		draw_rect(pb.grow(2.0), Color(0, 0, 0, 0.5))
		if pf > 0.0:
			var pc := Color(1.0, 0.75, 0.2).lerp(Color(1.0, 0.2, 0.15), pf)
			draw_rect(Rect2(cx - pw * 0.5 * pf, pb.position.y, pw * pf, pb.size.y), pc)
		if bool(_run.boss.call("is_open")):
			_text(font, Vector2(pb.end.x + 10.0, pb.end.y + 3.0), "OPEN!", 14, Color(1.0, 0.9, 0.4, 0.95))

	# --- clock (the end screen has its own time line)
	var ended := _run.state == Run.State.WON or _run.state == Run.State.LOST
	var clock := Run.format_time(_run.time)
	if not (ended and _run.end_summary):
		_text_c(font, Vector2(cx, bar.end.y + 34), clock, 26, Color(1, 1, 1, 0.95))
	if _run.best >= 0.0 and not (ended and _run.end_summary):
		_text_c(font, Vector2(cx, bar.end.y + 54), "best " + Run.format_time(_run.best), 14, Color(1, 1, 1, 0.6))

	# --- countdown
	if _run.state == Run.State.WARMUP:
		var n := int(ceil(_run.warmup_left))
		var t := "%d" % n if n > 0 else "GO!"
		var s := 120.0 + 40.0 * fmod(_run.warmup_left, 1.0)
		_text_c(font, Vector2(cx, size.y * 0.42), t, int(s), Color(1.0, 0.85, 0.3))
		_text_c(font, Vector2(cx, size.y * 0.42 - 130), "get ready", 20, Color(1, 1, 1, 0.8))

	# --- end screen
	if _run.state == Run.State.WON or _run.state == Run.State.LOST:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35 if not _run.end_summary else 0.55))
		var won := _run.state == Run.State.WON
		var title := "%s DOWN!" % _run.boss_label() if won else "YOU GOT BONKED"
		var col := Color(1.0, 0.85, 0.3) if won else Color(1.0, 0.35, 0.45)
		var top := size.y * (0.2 if _run.end_summary else 0.38)
		_text_c(font, Vector2(cx, top), title, 46 if _run.end_summary else 72, col)
		var sub := ""
		if won:
			sub = Run.format_time(_run.time)
			if _run.new_best:
				sub += " · new best!"
			elif _run.best >= 0.0:
				sub += " · best " + Run.format_time(_run.best)
		else:
			sub = "boss had %d%% left · %s" % [int(round(_shown_frac * 100.0)), Run.format_time(_run.time)]
		_text_c(font, Vector2(cx, top + 36), sub, 17, Color(0.4, 1.0, 0.6) if won and _run.new_best else Color.WHITE)
		var next_y := top + 130.0
		if _run.end_summary:
			next_y = _draw_summary(font, Vector2(cx, _summary_top())) + 28.0
		if _run._end_t >= _run.end_restart_delay:
			_text_c(font, Vector2(cx, next_y), "space / click to go again", 14, Color(1, 1, 1, 0.8))


## Summary rows: [label, value, note], ["#", header] or ["~", free text].
func summary_rows() -> Array:
	var s: RunStats = _run.stats
	var rows := []
	rows.append(["#", "your aim"])
	var pct := func(a: int, b: int) -> String: return "%d%%" % roundi(100.0 * a / b) if b > 0 else "-"
	rows.append(["hit rate", pct.call(s.hits, s.shots), "%d of %d shots" % [s.hits, s.shots]])
	rows.append(["weak-spot hits", pct.call(s.crits, s.hits), "of your hits"])
	if s.guarded > 0:
		rows.append(["blocked hits", pct.call(s.guarded, s.hits), "weak damage (guard / armor)"])
	rows.append(["damage dealt", "%d" % roundi(s.dmg_dealt), ""])
	rows.append(["#", "what hurt you"])
	var hs := s.hurt_sorted()
	if hs.is_empty():
		rows.append(["~", "nothing. clean run!"])
	for h: Array in hs:
		rows.append([h[0], "%d" % roundi(h[1]), "%d hit%s" % [h[2], "" if h[2] == 1 else "s"]])
	var mv: Array[String] = []
	for k: String in ["dashes", "grapples", "hook punches", "punches", "parries", "air jumps", "slams", "heals", "dodges"]:
		if s.move_count(k) > 0:
			mv.append("%s %d" % [k, s.move_count(k)])
	if not mv.is_empty():
		rows.append(["#", "your moves"])
		for i in range(0, mv.size(), 4):
			rows.append(["~", "  ·  ".join(mv.slice(i, i + 4))])
	var tip := s.tip()
	if tip != "":
		rows.append(["#", "tip"])
		rows.append(["~", tip])
	return rows


const S_LINE := 16.0
const S_GAP := 6.0      ## extra space above a section header
const S_COL := 150.0    ## value column (right edge)
const S_PAD := 8.0
var _scroll := 0.0
var _scroll_max := 0.0


## Baseline y of every row (from the top of the content) and the content height.
func _summary_layout(rows: Array) -> Array:
	var ys := []
	var y := 0.0
	for r: Array in rows:
		if r[0] == "#" and y > 0.0:
			y += S_GAP
		y += S_LINE
		ys.append(y)
	return [ys, y + 5.0]


## How far the summary can scroll, for a box starting at `top` (screen y).
func summary_scroll_max(top: float) -> float:
	var content: float = _summary_layout(summary_rows())[1]
	return maxf(content - _summary_view_h(top), 0.0)


func _summary_view_h(top: float) -> float:
	return maxf(size.y - top - 70.0 - S_PAD * 2.0, S_LINE * 4.0)


func _summary_top() -> float:
	return size.y * 0.2 + 58.0


func scroll_summary(px: float) -> void:
	_scroll = clampf(_scroll + px, 0.0, summary_scroll_max(_summary_top()))


func summary_scroll() -> float:
	return _scroll


func _input(event: InputEvent) -> void:
	if _run == null or not is_instance_valid(_run) or not _run.end_summary \
			or not (_run.state == Run.State.WON or _run.state == Run.State.LOST):
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP):
		scroll_summary(S_LINE * 2.0 * (1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		scroll_summary(S_LINE * 2.0)
	elif event.is_action_pressed("ui_up"):
		scroll_summary(-S_LINE * 2.0)


## The end-of-run summary box (scrolls when it's taller than the screen). Returns the bottom y.
func _draw_summary(font: Font, at: Vector2) -> float:
	var rows := summary_rows()
	var lay := _summary_layout(rows)
	var ys: Array = lay[0]
	var content: float = lay[1]
	var view := minf(content, _summary_view_h(at.y))
	_scroll_max = maxf(content - view, 0.0)
	_scroll = clampf(_scroll, 0.0, _scroll_max)
	var w := 330.0   # grows to fit the widest line
	for r: Array in rows:
		if r[0] == "~":
			w = maxf(w, font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 40.0)
		elif r[0] != "#":
			w = maxf(w, S_COL + 52.0 + font.get_string_size(r[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)
	var box := Rect2(at.x - w * 0.5, at.y, w, view + S_PAD * 2.0)
	draw_rect(box, Color(0.05, 0.03, 0.1, 0.86))
	var x0 := box.position.x + 14.0
	var dim := Color(1, 1, 1, 0.55)
	for i in rows.size():
		var r: Array = rows[i]
		var by: float = float(ys[i]) - _scroll   # baseline inside the view
		if by - S_LINE + 4.0 < 0.0 or by > view:   # only whole rows: clean edges
			continue
		var y := box.position.y + S_PAD + by
		if r[0] == "#":
			_plain(font, Vector2(x0, y), r[1], 10, Color(1.0, 0.85, 0.3, 0.9))
		elif r[0] == "~":
			_plain(font, Vector2(x0 + 6.0, y), r[1], 11, Color(1, 1, 1, 0.85))
		else:
			_plain(font, Vector2(x0 + 6.0, y), r[0], 12, Color(1, 1, 1, 0.9))
			var vw := font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_plain(font, Vector2(x0 + S_COL - vw, y), r[1], 12, Color.WHITE)
			_plain(font, Vector2(x0 + S_COL + 14.0, y), r[2], 10, dim)
	if _scroll_max > 0.0:   # thin scrollbar + a hint
		var track := Rect2(box.end.x - 6.0, box.position.y + S_PAD, 2.0, view)
		draw_rect(track, Color(1, 1, 1, 0.12))
		var th := maxf(view * view / content, 14.0)
		var ty := track.position.y + (view - th) * (_scroll / _scroll_max)
		draw_rect(Rect2(track.position.x - 1.0, ty, 4.0, th), Color(1, 1, 1, 0.55))
		var hint := "mouse wheel / arrows: more" if _scroll < _scroll_max else "mouse wheel / arrows: back up"
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		_plain(font, Vector2(box.end.x - 14.0 - hw, box.end.y + 12.0), hint, 9, Color(1, 1, 1, 0.5))
	return box.end.y


func _plain(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 5), OUTLINE)
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text_c(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_text(font, at - Vector2(w * 0.5, 0), t, sz, col)
