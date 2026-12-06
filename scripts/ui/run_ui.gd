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

	# --- clock
	var clock := Run.format_time(_run.time)
	_text_c(font, Vector2(cx, bar.end.y + 34), clock, 26, Color(1, 1, 1, 0.95))
	if _run.best >= 0.0:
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		var won := _run.state == Run.State.WON
		var title := "%s DOWN!" % _run.boss_label() if won else "YOU GOT BONKED"
		var col := Color(1.0, 0.85, 0.3) if won else Color(1.0, 0.35, 0.45)
		_text_c(font, Vector2(cx, size.y * 0.38), title, 72, col)
		if won:
			_text_c(font, Vector2(cx, size.y * 0.38 + 64), Run.format_time(_run.time), 48, Color.WHITE)
			if _run.new_best:
				_text_c(font, Vector2(cx, size.y * 0.38 + 104), "NEW BEST!", 28, Color(0.4, 1.0, 0.6))
			elif _run.best >= 0.0:
				_text_c(font, Vector2(cx, size.y * 0.38 + 104), "best " + Run.format_time(_run.best), 22, Color(1, 1, 1, 0.7))
		else:
			var left := int(round(_shown_frac * 100.0))
			_text_c(font, Vector2(cx, size.y * 0.38 + 60), "boss had %d%% left · %s" % [left, Run.format_time(_run.time)], 26, Color.WHITE)
		if _run._end_t >= _run.end_restart_delay:
			_text_c(font, Vector2(cx, size.y * 0.38 + 150), "SPACE / CLICK to go again", 22, Color(1, 1, 1, 0.85))


func _text(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 5), OUTLINE)
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text_c(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_text(font, at - Vector2(w * 0.5, 0), t, sz, col)
