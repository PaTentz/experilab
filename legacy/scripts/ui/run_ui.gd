extends Control
## Run overlay: boss health bar + clock at the top, 3-2-1 countdown, end screen.
## Pure _draw, reads the Run node every frame.

const OUTLINE := Color(0, 0, 0, 0.85)

var _run: Run
var corner_used := 0.0    ## how far down the top-left corner the clock (and best) reach, in pixels (the HUD puts its counter below)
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
	# End screen with a summary: show the cursor so section titles can be clicked.
	var ended := _run.state == Run.State.WON or _run.state == Run.State.LOST
	modulate.a = Fx.kill_moment.shown() if _run.state == Run.State.WON else 1.0   # (a boss kill: the end screen waits out its moment)
	if ended and _run.fight == null and _run.end_summary and not _freed_mouse and not Fx.kill_moment.active() and DisplayServer.get_name() != "headless" \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_freed_mouse = true
	queue_redraw()


func _boss_frac() -> float:
	if _run.boss == null or not is_instance_valid(_run.boss):
		return 0.0
	var h := _run.boss.health
	return clampf(h.health / maxf(h.max_health, 1.0), 0.0, 1.0)


func _draw() -> void:
	corner_used = 0.0
	if _run == null or _run.state == Run.State.SANDBOX:
		return
	var font := get_theme_default_font()
	var cx := size.x * 0.5
	if _run.fight != null:   # a Fight Kit fight: only the 3-2-1 here; its bar and screens are the fight UI's
		_draw_countdown(font, cx)
		return

	# --- boss bar
	var w := minf(size.x * 0.46, 760.0)
	var bar := Rect2(cx - w * 0.5, 34.0, w, 14.0)
	draw_rect(bar.grow(3.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _chip, bar.size.y)), Color(1, 1, 1, 0.85))
	var boss: BossBase = _run.boss if _run.boss != null and is_instance_valid(_run.boss) else null
	var phase2 := boss != null and boss.phase == 2
	var fill := Color(1.0, 0.3, 0.45) if phase2 else Color(0.7, 0.4, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown_frac, bar.size.y)), fill)
	if boss != null:
		var mark_x := bar.position.x + bar.size.x * boss.phase2_at
		draw_line(Vector2(mark_x, bar.position.y - 4), Vector2(mark_x, bar.end.y + 4), Color(1, 1, 1, 0.9), 2.0)
	_text(font, Vector2(bar.position.x, bar.position.y - 8), _run.boss_label(), 18, Color(1, 1, 1, 0.95))
	if phase2 and boss.practice_name() == &"":   # the second half: say so by the name
		var bw := font.get_string_size(_run.boss_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_text(font, Vector2(bar.position.x + bw + 12.0, bar.position.y - 8), "PHASE 2", 14, Color(1.0, 0.45, 0.5, 0.95))
	if boss != null and boss.practice_name() != &"":
		var nw := font.get_string_size(_run.boss_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_text(font, Vector2(bar.position.x + nw + 14.0, bar.position.y - 8), "practice: %s" % boss.practice_name(), 14, Color(0.4, 0.95, 1.0, 0.95))
	if boss != null and boss.stunned:
		var left := boss.stun_left()
		var yellow := Color(1.0, 0.85, 0.15)
		if boss.stun_bar:
			var sb := Rect2(bar.position.x, bar.end.y + 5.0, bar.size.x * left, 7.0)
			draw_rect(sb, yellow)
		var msg := boss.stun_message
		var mw := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var blink := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
		_text(font, Vector2(bar.end.x - mw, bar.position.y - 8), msg, 18, Color(yellow, blink))
	elif boss != null and not boss.shell_state().is_empty():
		# Armored boss: one pip per crack needed, filled as parried shots crack it.
		var sh := boss.shell_state()
		var needed := int(sh[1])
		var r := 6.0
		var x := bar.end.x - r
		for i in needed:
			var c := Vector2(x - float(needed - 1 - i) * (r * 2.0 + 6.0), bar.position.y - 14.0)
			draw_circle(c, r + 2.0, OUTLINE)
			draw_circle(c, r, Color(0.3, 0.95, 1.0) if i < int(sh[0]) else Color(1, 1, 1, 0.25))
		var lbl := boss.shell_label()
		var lw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(font, Vector2(x - float(needed - 1) * (r * 2.0 + 6.0) - r - 10.0 - lw, bar.position.y - 8), lbl, 14, Color(0.75, 0.95, 1.0, 0.9))
	elif boss != null and boss.status_text() != "":
		var st := boss.status_text()
		var stw := font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_text(font, Vector2(bar.end.x - stw, bar.position.y - 8), st, 16, Color(0.6, 1.0, 0.6, 0.95))
	# Posture (the Duelist): grows from the middle out, orange -> red as it nears a break.
	if boss != null and not boss.stunned and not boss.posture_state().is_empty():
		var ps := boss.posture_state()
		var pf := clampf(float(ps[0]) / maxf(float(ps[1]), 1.0), 0.0, 1.0)
		var pw := bar.size.x * 0.6
		var pb := Rect2(cx - pw * 0.5, bar.end.y + 6.0, pw, 6.0)
		draw_rect(pb.grow(2.0), Color(0, 0, 0, 0.5))
		if pf > 0.0:
			var pc := Color(1.0, 0.75, 0.2).lerp(Color(1.0, 0.2, 0.15), pf)
			draw_rect(Rect2(cx - pw * 0.5 * pf, pb.position.y, pw * pf, pb.size.y), pc)
		if boss.is_open():
			_text(font, Vector2(pb.end.x + 10.0, pb.end.y + 6.0), "OPEN!", 18, Color(1.0, 0.9, 0.4, 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.025)))

	# --- clock (the end screen has its own time line)
	var ended := _run.state == Run.State.WON or _run.state == Run.State.LOST
	var clock := Run.format_time(_run.time)
	if not (ended and _run.end_summary):   # small, top-left corner: out of the way
		_text(font, Vector2(24.0, 32.0), clock, 17, Color(1, 1, 1, 0.85))
		corner_used = 22.0
		if _run.best >= 0.0:
			_text(font, Vector2(24.0, 52.0), "best " + Run.format_time(_run.best), 14, Color(1.0, 0.85, 0.3, 0.9))
			corner_used = 42.0

	if not ended:
		_draw_timeline(font, Rect2(bar.position.x, bar.end.y + 24.0, bar.size.x, 9.0))

	_draw_countdown(font, cx)

	# --- end screen
	if _run.state == Run.State.WON or _run.state == Run.State.LOST:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35 if not _run.end_summary else 0.55))
		var won := _run.state == Run.State.WON
		var title: String = "%s DOWN!" % _run.boss_label() if won else death_title(_run.boss_label())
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
			if _run.tweaked:
				sub += " · tweaked in the Lab, no best"
			var who := Fx.kill_moment.finished_by   # (online: who landed the last hit)
			if who != "":
				sub += " · you finished it" if who == "you" else " · %s finished it" % who
		else:
			sub = "boss had %d%% left · %s" % [int(round(_shown_frac * 100.0)), Run.format_time(_run.time)]
		_text_c(font, Vector2(cx, top + 36), sub, 17, Color(0.4, 1.0, 0.6) if won and _run.new_best else Color.WHITE)
		var next_y := top + 130.0
		if _run.end_summary:
			next_y = _draw_summary(font, Vector2(cx, _summary_top())) + 28.0
		if _run._end_t >= _run.end_restart_delay:
			_text_c(font, Vector2(cx, next_y), ("Cross / A to go again" if Pad.using_pad else "space / click to go again  ·  click a title to fold it"), 15, Color(1, 1, 1, 0.85))


## Summary rows: [label, value, note], ["#", title, section] or ["~", free text].
## A folded section keeps only its title (with how many rows it hides).
func summary_rows() -> Array:
	var s: RunStats = _run.stats
	var sections := []   # [name, rows]
	var aim := []
	var pct := func(a: int, b: int) -> String: return "%d%%" % roundi(100.0 * a / b) if b > 0 else "-"
	aim.append(["hit rate", pct.call(s.landed, s.shots), "%d of %d shots" % [s.landed, s.shots]])
	aim.append(["weak-spot hits", pct.call(s.crits, s.hits), "of your hits"])
	if s.guarded > 0:
		aim.append(["blocked hits", pct.call(s.guarded, s.hits), "weak damage (guard / armor)"])
	aim.append(["damage dealt", "%d" % roundi(s.dmg_dealt), ""])
	sections.append(["your aim", aim])
	var hurt := []
	var hs := s.hurt_sorted()
	if hs.is_empty():
		hurt.append(["~", "nothing. clean run!"])
	for h: Array in hs:
		hurt.append([h[0], "%d" % roundi(h[1]), "%d hit%s" % [h[2], "" if h[2] == 1 else "s"]])
	sections.append(["what hurt you", hurt])
	var mv: Array[String] = []
	var keys: Array = ["dashes", "grapples", "hook punches", "punches", "parries", "air jumps", "slams", "heals", "dodges"]
	for k: String in s.moves:   # anything else counted (a new item's own count)
		if not keys.has(k):
			keys.append(k)
	for k: String in keys:
		if s.move_count(k) > 0:
			mv.append("%s %d" % [k, s.move_count(k)])
	if not mv.is_empty():
		var moves := []
		for i in range(0, mv.size(), 4):
			moves.append(["~", "  ·  ".join(mv.slice(i, i + 4))])
		sections.append(["your moves", moves])
	var tip := s.tip()
	if tip != "":
		sections.append(["tip", [["~", tip]]])
	var rows := []
	for sec: Array in sections:
		var name: String = sec[0]
		if is_section_folded(name):
			rows.append(["#", "▸  %s   (%d)" % [name, (sec[1] as Array).size()], name])
		else:
			rows.append(["#", "▾  " + name, name])
			rows.append_array(sec[1])
	return rows


## Summary sections fold like Lab groups (same file: lab/folds.json, "Summary/<section>").
func is_section_folded(section: String) -> bool:
	return Lab.is_folded("Summary", section)


func toggle_section(section: String) -> void:
	Lab.set_folded("Summary", section, not is_section_folded(section))
	_scroll = clampf(_scroll, 0.0, summary_scroll_max(_summary_top()))


const S_LINE := 21.0
const S_GAP := 6.0      ## extra space above a section header
const S_COL := 190.0    ## value column (right edge)
const S_PAD := 12.0
var _scroll := 0.0
var _scroll_max := 0.0
var _hdr_rects := {}   ## section -> its title's clickable rect (set while drawing)
var _freed_mouse := false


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
	return size.y * 0.2 + 72.0


func scroll_summary(px: float) -> void:
	_scroll = clampf(_scroll + px, 0.0, summary_scroll_max(_summary_top()))


func summary_scroll() -> float:
	return _scroll


## The 3-2-1 before a fight.
func _draw_countdown(font: Font, cx: float) -> void:
	if _run.state != Run.State.WARMUP:
		return
	var n := int(ceil(_run.warmup_left))
	var t := "%d" % n if n > 0 else "GO!"
	var s := 120.0 + 40.0 * fmod(_run.warmup_left, 1.0)
	_text_c(font, Vector2(cx, size.y * 0.42), t, int(s), Color(1.0, 0.85, 0.3))
	_text_c(font, Vector2(cx, size.y * 0.42 - 130), "get ready", 22, Color(1, 1, 1, 0.85))


func _input(event: InputEvent) -> void:
	if _run == null or not is_instance_valid(_run) or _run.fight != null or not _run.end_summary \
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
	elif mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		# A section title folds it; anywhere else = go again.
		var hit := header_at(get_local_mouse_position())
		if hit != "":
			toggle_section(hit)
		elif _run._end_t >= _run.end_restart_delay:
			_run.restart()
		get_viewport().set_input_as_handled()


## The summary section title under `pos` ("" if none).
func header_at(pos: Vector2) -> String:
	for name: String in _hdr_rects:
		if (_hdr_rects[name] as Rect2).has_point(pos):
			return name
	return ""


## The end-of-run summary box (scrolls when it's taller than the screen). Returns the bottom y.
func _draw_summary(font: Font, at: Vector2) -> float:
	var rows := summary_rows()
	var lay := _summary_layout(rows)
	var ys: Array = lay[0]
	var content: float = lay[1]
	var view := minf(content, _summary_view_h(at.y))
	_scroll_max = maxf(content - view, 0.0)
	_scroll = clampf(_scroll, 0.0, _scroll_max)
	_hdr_rects.clear()
	var mouse := get_local_mouse_position()
	var w := 440.0   # grows to fit the widest line
	for r: Array in rows:
		if r[0] == "~":
			w = maxf(w, font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 40.0)
		elif r[0] != "#":
			w = maxf(w, S_COL + 60.0 + font.get_string_size(r[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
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
			var hr := Rect2(box.position.x, y - S_LINE + 3.0, box.size.x, S_LINE)
			_hdr_rects[r[2]] = hr
			var hov := hr.has_point(mouse) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
			if hov:
				draw_rect(hr, Color(1, 1, 1, 0.06))
			_plain(font, Vector2(x0, y), r[1], 14, Color(1.0, 0.92, 0.6) if hov else Color(1.0, 0.85, 0.3, 0.9))
		elif r[0] == "~":
			_plain(font, Vector2(x0 + 6.0, y), r[1], 14, Color(1, 1, 1, 0.85))
		else:
			_plain(font, Vector2(x0 + 6.0, y), r[0], 15, Color(1, 1, 1, 0.9))
			var vw := font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			_plain(font, Vector2(x0 + S_COL - vw, y), r[1], 15, Color.WHITE)
			_plain(font, Vector2(x0 + S_COL + 14.0, y), r[2], 13, dim)
	if _scroll_max > 0.0:   # thin scrollbar + a hint
		var track := Rect2(box.end.x - 6.0, box.position.y + S_PAD, 2.0, view)
		draw_rect(track, Color(1, 1, 1, 0.12))
		var th := maxf(view * view / content, 14.0)
		var ty := track.position.y + (view - th) * (_scroll / _scroll_max)
		draw_rect(Rect2(track.position.x - 1.0, ty, 4.0, th), Color(1, 1, 1, 0.55))
		var hint := "mouse wheel / arrows: more" if _scroll < _scroll_max else "mouse wheel / arrows: back up"
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_plain(font, Vector2(box.end.x - 14.0 - hw, box.end.y + 16.0), hint, 12, Color(1, 1, 1, 0.5))
	return box.end.y


func _plain(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 5), OUTLINE)
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _text_c(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_text(font, at - Vector2(w * 0.5, 0), t, sz, col)


const TIMELINE_COLORS := {
	&"windup": Color(1.0, 0.82, 0.2), &"hit": Color(1.0, 0.25, 0.25),
	&"open": Color(0.3, 0.95, 1.0), &"rest": Color(1, 1, 1, 0.12),
}


## Lab "attack timeline": the boss's last few seconds, now at the right edge.
func _draw_timeline(font: Font, r: Rect2) -> void:
	var viz := Lab.viz
	if viz == null or not viz.attack_timeline:
		return
	var span := maxf(viz.timeline_seconds, 0.5)
	var now := viz.timeline_clock
	var x_of := func(t: float) -> float: return r.end.x - clampf((now - t) / span, 0.0, 1.0) * r.size.x
	draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
	for s: Array in viz.timeline:
		var x0: float = x_of.call(s[1])
		var x1: float = x_of.call(s[2])
		if x1 - x0 > 0.0:
			draw_rect(Rect2(x0, r.position.y, maxf(x1 - x0, 1.0), r.size.y), TIMELINE_COLORS.get(s[0], Color.WHITE))
		if String(s[3]) != "" and x0 > r.position.x:
			draw_line(Vector2(x0, r.position.y - 3.0), Vector2(x0, r.end.y + 3.0), Color(1, 1, 1, 0.8), 1.0)
			_text(font, Vector2(x0 + 2.0, r.end.y + 15.0), String(s[3]), 12, Color(1, 1, 1, 0.8))
	for m: Array in viz.timeline_marks:
		var x: float = x_of.call(m[0])
		var hurt: bool = m[1] == &"hurt"
		draw_line(Vector2(x, r.position.y - 6.0), Vector2(x, r.end.y + 6.0), Color(1, 1, 1) if hurt else Color(0.3, 1.0, 0.45), 3.0)
	var legend := [["wind-up", &"windup"], ["can hit you", &"hit"], ["open", &"open"]]
	# Legend on the left of the strip (the right side has the Lab tags).
	var lx := r.position.x - 14.0
	for i in range(legend.size() - 1, -1, -1):
		lx -= font.get_string_size(legend[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(font, Vector2(lx, r.end.y), legend[i][0], 12, TIMELINE_COLORS[legend[i][1]])
		lx -= 12.0
	var hint := "white = you got hit, green = dodged"
	_text(font, Vector2(r.position.x - 14.0 - font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, r.end.y + 15.0), hint, 12, Color(1, 1, 1, 0.6))


## The death screen's headline: each boss gets its own.
const DEATH_TITLES := {
	"BONK": "YOU GOT BONKED", "SPINDL": "YOU GOT SPUN", "MOLTO": "YOU GOT MELTED",
	"GLOOP": "YOU GOT GLOOPED", "PIQUE": "YOU GOT PIQUED", "DROMO": "YOU GOT LAPPED", "MURMUR": "YOU GOT FLOCKED", "ARGOSY": "YOU GOT CAST ADRIFT", "SHRIKE": "YOU GOT HUNTED",
}

static func death_title(boss: String) -> String:
	for m in Modes.LIST:   # a Fight Kit boss keeps its line in its FighterDef
		if m.is_kit() and m.fighter != null and m.boss.to_upper() == boss.to_upper() and m.fighter.death_title != "":
			return m.fighter.death_title
	return DEATH_TITLES.get(boss.to_upper(), "YOU DIED")
