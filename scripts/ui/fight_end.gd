class_name FightEnd
extends Control
## The end of a fight on the Fight Kit (scenes/ui/fight_end.tscn): the death screen (the try,
## how far you got with its phase marks and your best, what killed you, your style, the keys)
## and the win line. Its parts, colours and fonts are the scene; FightUi shows it and
## says which fight ended.

## The phase marks on the "how far you got" bar, and your best so far (gold).
@export var mark_color := Color(1, 1, 1, 0.85)
@export var best_color := Color(1.0, 0.8, 0.3)

## Under each phase of that bar: how often you got past it and died in it, then its time this try and your best (the speedrun splits).
@export var count_color := Color(1, 1, 1, 0.6)
@export var died_color := Color(1.0, 0.45, 0.45, 0.75)
@export var split_color := Color(1, 1, 1, 0.9)
@export_range(8, 24) var count_size := 11

## After a win the points come up one after another, this many seconds apart, and the sum counts up with them. (After a lost try they are there at once.)
@export_range(0.0, 2.0, 0.05) var line_time := 0.35

const LINE := preload("res://scenes/ui/score_line.tscn")
const COUNTS_FROM := 0.6     ## seconds after a win until the first one comes

var _marks: PackedFloat32Array = []
var _best := -1.0
## The phases under the bar: [{name, lo, hi (the bar's 0..1, his health), counts, died, time, best, new_best, died_here}].
var _phases: Array = []


func _ready() -> void:
	(%BarMarks as Control).draw.connect(_draw_marks)
	(%PhaseCounts as Control).draw.connect(_draw_phases)


## How much its words cover what's under them now, 0..1.
func covers() -> float:
	return (%Box as CanvasItem).modulate.a * (%Dim as CanvasItem).self_modulate.a if is_visible_in_tree() else 0.0


## Fill it in for this frame, with the fight that ended.
func fill(ui: FightUi) -> void:
	var a := ui.arena
	var t := a.since_end()
	(%Dim as CanvasItem).modulate.a = clampf(t / 0.4, 0.0, 1.0) * ui.end_dark
	(%Box as CanvasItem).modulate.a = clampf((t - 0.25) / 0.3, 0.0, 1.0)
	if a is EndlessArena:
		_reached(a as EndlessArena, ui.player)
	elif a.won:
		_won(a)
	else:
		_lost(a, ui.player)
	var score := FightScore.of(a, ui.player)
	_style(style_line(a.record(), ui.player) if score == null else PackedStringArray(), ui.player)
	_score(score, a.record(), (t - COUNTS_FROM) / maxf(line_time, 0.001) if a.won and line_time > 0.0 else INF)
	var looks_out := a.won and a.way_on()   # (there's something to see: all but the keys goes)
	_only_hint(smoothstep(ui.won_stays, ui.won_stays + 0.8, t) if looks_out else 0.0)


## Won: the name beaten, tries and time, your best time if it was better, the leave key.
func _won(a: FightArena) -> void:
	_only(["Title", "Sub", "BestTime", "StyleRow", "Score", "Hint"])
	var r := a.record()
	var beaten := "BEATEN" if a.ended_name == "" else "%s BEATEN" % a.ended_name.to_upper()
	var tries := int(r["tries"])
	var best := float(r["best_time"])
	(%Title as Label).text = "%s: PHASE 1 BEATEN" % a.ended_name.to_upper() if a.only_phase else beaten
	(%Title as Label).modulate = best_color.lightened(0.2)
	(%Sub as Label).text = "the rest of the fight isn't built yet" if a.only_phase \
		else "%d %s" % [tries, "try" if tries == 1 else "tries"] + ("  ·  %s" % Run.format_time(a.time) if a.ended_boss else "")
	_line("BestTime", "best time %s" % Run.format_time(best) if a.ended_boss and best >= 0.0 and best < a.time else "")
	_line("Hint", ("the ceiling is open   ·   " if a.way_on() else "") + "%s  leave" % _leave_key() if a.since_end() >= a.retry_delay else "")


## Lost: its death line, the try, how far you got (what it had left, its phases, your best), what killed you, the keys.
func _lost(a: FightArena, player: Player) -> void:
	_only(["DeathLine", "Title", "Progress", "KilledBy", "StyleRow", "Score", "Hint"])
	var r := a.record()
	var m := a.main_fighter()
	var phased := m != null and not m.def.phases.is_empty()
	_line("DeathLine", m.def.death_title if m != null and m.def != null else "")
	(%Title as Label).text = "PRACTICE" if a.practicing() else "TRY %d" % int(r["tries"])   # (practice tries aren't counted)
	(%Title as Label).modulate = Color.WHITE
	(%BarName as Label).text = a.ended_name.to_upper()
	(%BarLeft as Control).anchor_right = clampf(1.0 - a.progress, 0.0, 1.0)
	var best := float(r["best"])
	_marks = m.phase_marks() if m != null else PackedFloat32Array()
	_best = best if best > a.progress + 0.001 else -1.0
	(%BarMarks as Control).queue_redraw()
	(%Got as Label).text = "%d%%" % roundi(a.progress * 100.0) + ("  ·  phase %d" % a.phase_reached if phased else "")
	var wins := int(r.get("wins", 0))
	(%BestPct as Label).text = "best %d%%" % roundi(best * 100.0) + ("  ·  phase %d" % int(r["best_phase"]) if phased else "") \
		+ ("  ·  beaten %d %s" % [wins, "time" if wins == 1 else "times"] if wins > 0 else "")
	_phases = phase_rows(a, m, r) if phased else []
	(%PhaseCounts as CanvasItem).visible = phased
	(%PhaseCounts as Control).queue_redraw()
	(%Times as CanvasItem).visible = true
	_line("Times", times_line(a, r))
	var killed := int((r.get("killed_by", {}) as Dictionary).get(a.killed_by, 0))
	_line("KilledBy", "Killed by: %s" % a.killed_by + (" (%s time)" % ordinal(killed) if killed >= 2 else "") if a.killed_by != "" else "")
	_line("Hint", _again_keys(player) if a.can_retry() else "")


## The endless mode: the wave you got to, your best one, who killed you with what, the keys.
func _reached(a: EndlessArena, player: Player) -> void:
	_only(["DeathLine", "Title", "Sub", "BestTime", "KilledBy", "StyleRow", "Score", "Hint"])
	var r := a.record()
	var best := a.best_wave()
	_line("DeathLine", a.killer.death_title if a.killer != null else "")
	(%Title as Label).text = "WAVE %d" % a.number
	(%Title as Label).modulate = Color.WHITE
	(%Sub as Label).text = "practice" if a.practicing() else "try %d" % int(r["tries"]) + ("  ·  best wave %d" % best if best > a.number else "")
	_line("BestTime", "new best" if not a.practicing() and a.number > a.best_before else "")
	_line("KilledBy", "Killed by: %s" % a.killed_by if a.killed_by != "" else "")
	_line("Hint", _again_keys(player) if a.can_retry() else "")


func _again_keys(player: Player) -> String:
	if Pad.using_pad:
		return "%s  try again   ·   %s  leave" % [Pad.button_for("jump"), _leave_key()]
	var changes := player != null and player.loadout != null and player.loadout.offered_on_retry()
	return "%s / click  try again   ·   %s  leave" % [Keys.name_of("jump", false, false).to_lower(), _leave_key()] \
		+ ("   ·   %s  change loadout" % Keys.name_of("loadout_change", false, false).to_lower() if changes else "")


func _leave_key() -> String:
	return Pad.button_for("pad_use") if Pad.using_pad else Keys.name_of("interact", false, false).to_lower()


## Fade all but the keys (0..1).
func _only_hint(k: float) -> void:
	(%Dim as CanvasItem).self_modulate.a = 1.0 - k
	for c in (%Box as Node).get_children():
		if c.name != &"Hint":
			(c as CanvasItem).modulate.a = 1.0 - k


func _only(names: Array) -> void:
	for c in (%Box as Node).get_children():
		(c as CanvasItem).visible = names.has(String(c.name))


func _line(part: String, text: String) -> void:
	var l := get_node("%" + part) as Label
	l.text = text
	l.visible = l.visible and text != ""


## Your points, each kind by itself, then the sum and the fight's letter. `come`: how many of the lines are there so far (a part of one: on its way).
func _score(score: FightScore, r: Dictionary, come: float) -> void:
	(%Score as CanvasItem).visible = score != null
	if score == null:
		return
	var row := %ScoreLines as Container
	while row.get_child_count() < score.lines.size():
		row.add_child(LINE.instantiate())
	var so_far := 0.0
	for i in row.get_child_count():
		var l := row.get_child(i) as CanvasItem
		l.visible = i < score.lines.size()
		if not l.visible:
			continue
		var there := clampf(come - i, 0.0, 1.0)
		var points := int(score.lines[i][1])
		(l.get_node("What") as Label).text = score.lines[i][0]
		(l.get_node("Points") as Label).text = FightScore.written(points)
		(l.get_node("Points") as Label).modulate = died_color if points < 0 else Color.WHITE
		l.modulate.a = there
		so_far += points * there
	var done := come >= score.lines.size()
	(%Sum as Label).text = FightScore.written(score.sum if done else roundi(so_far))
	(%Grade as Label).text = score.letter
	(%Grade as Label).modulate = Color(score.color, 1.0 if done else 0.0)
	var best := int(r.get("best_sum", 0))
	(%SumBest as Label).text = "best %s  %s" % [FightScore.written(best), r.get("best_sum_letter", "")] if best > score.sum else ""


func _style(line: PackedStringArray, player: Player) -> void:
	(%StyleRow as CanvasItem).visible = not line.is_empty()
	if line.is_empty():
		return
	(%StyleMain as Label).text = line[0]
	(%StyleMain as Label).modulate = player.style.fight_stats()["best_color"]
	(%StyleBest as Label).text = line[1]
	(%StyleBest as Label).visible = line[1] != ""


# ---------------------------------------------------------------- its words

## (and for tests) Under each phase of the death screen's bar (_phases): how often you got past it and died in it, its
## time this try (the one you died in: how long you lasted in it) and your best. Phase 1 is the bar's right end: his health from full.
func phase_rows(a: FightArena, m: Fighter, r: Dictionary) -> Array:
	var marks := Array(m.phase_marks())
	marks.sort()
	marks.reverse()
	var cleared: Dictionary = r.get("cleared", {})
	var died: Dictionary = r.get("died", {})
	var best: Dictionary = r.get("best_split", {})
	var out := []
	for k in range(1, marks.size() + 2):
		var key := str(k)
		var done := a.splits.has(key)
		var t := Run.format_time(float(a.splits[key])) if done else Run.format_time(a.phase_time()) if k == a.phase_reached else ""
		var b := float(best.get(key, -1.0))
		var new_best := done and b >= 0.0 and is_equal_approx(float(a.splits[key]), b)
		var sep := "  ·  " if t != "" else ""
		out.append({"name": "phase %d" % k, "lo": float(marks[k - 1]) if k - 1 < marks.size() else 0.0, "hi": 1.0 if k == 1 else float(marks[k - 2]),
			"counts": "cleared %d" % int(cleared.get(key, 0)), "died": "  ·  died %d" % int(died.get(key, 0)), "time": t,
			"best": (sep + "new best") if new_best else (sep + "best %s" % Run.format_time(b)) if b >= 0.0 else "",
			"new_best": new_best, "died_here": not done and k == a.phase_reached})
	return out


## (and for tests) The death screen's time line: this try, your best time, all your tries together. "" for a fight without a boss.
func times_line(a: FightArena, r: Dictionary) -> String:
	if not a.ended_boss:
		return ""
	var parts: PackedStringArray = ["this try %s" % Run.format_time(a.time)]
	if float(r["best_time"]) >= 0.0:
		parts.append("best time %s" % Run.format_time(float(r["best_time"])))
	if float(r.get("total_time", 0.0)) > 0.0:
		parts.append("all tries %s" % long_time(float(r["total_time"])))
	return "  ·  ".join(parts)


## (and for tests) The style line's two parts: ["S rank  ·  1240 style  ·  8.2 s at S", "best SS"];
## empty when there's nothing to say (no meter, switched off, no rank reached this try).
static func style_line(r: Dictionary, player: Player) -> PackedStringArray:
	if player == null or player.style == null or not player.style.on:
		return []
	var s: Dictionary = player.style.fight_stats()
	var l := String(s["best_letter"])
	if l == "":
		return []
	var main := "%s rank  ·  %d style  ·  %.1f s at %s" % [l, roundi(float(s["score"])), float(s["top_time"]), l]
	return [main, "best %s" % String(r.get("best_style_letter", "")) if int(r.get("best_style", -1)) > int(s["best_rank"]) else ""]


## 1:03:20 or 12:05: a long time, to the second.
static func long_time(t: float) -> String:
	var s := int(t)
	@warning_ignore("integer_division")
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]


## 2nd, 3rd, 11th, 21st.
static func ordinal(n: int) -> String:
	var end := "th"
	if n % 100 < 11 or n % 100 > 13:
		end = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, end]


# ---------------------------------------------------------------- under the bar

func _draw_phases() -> void:
	var c := %PhaseCounts as Control
	var px := PixelHud.text(count_size)
	var font := c.get_theme_default_font()
	var line := float(px) + 3.0
	for p: Dictionary in _phases:
		var x0: float = c.size.x * float(p["lo"])
		var w: float = c.size.x * (float(p["hi"]) - float(p["lo"]))
		var y := float(px)
		var name_: String = p["name"]
		_text(c, font, px, Vector2(x0 + (w - font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5, y), name_, Color(count_color, count_color.a * 0.75))
		y += line
		var counts: String = p["counts"]
		var died: String = p["died"]
		var wc := font.get_string_size(counts + died, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := x0 + (w - wc) * 0.5
		_text(c, font, px, Vector2(x, y), counts, count_color)
		_text(c, font, px, Vector2(x + font.get_string_size(counts, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, y), died, died_color)
		var t: String = p["time"]
		var b: String = p["best"]
		var wt := font.get_string_size(t + b, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		x = x0 + (w - wt) * 0.5
		_text(c, font, px, Vector2(x, y + line), t, best_color if p["new_best"] else died_color if p["died_here"] else split_color)
		_text(c, font, px, Vector2(x + font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, y + line), b, best_color)


func _text(c: Control, font: Font, px: int, at: Vector2, s: String, col: Color) -> void:
	if s == "":
		return
	c.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.85 * col.a))
	c.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw_marks() -> void:
	var m := %BarMarks as Control
	var h := m.size.y
	for x01 in _marks:
		m.draw_line(Vector2(m.size.x * x01, -3.0), Vector2(m.size.x * x01, h + 3.0), mark_color, 2.0)
	if _best >= 0.0:   # (your best: how far you took it, from the right)
		var bx := m.size.x * (1.0 - _best)
		m.draw_line(Vector2(bx, -5.0), Vector2(bx, h + 5.0), best_color, 2.0)
