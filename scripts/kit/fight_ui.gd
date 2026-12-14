class_name FightUi
extends Control
## What a fight on the Fight Kit shows you (docs/boss_kit.md, the UI talk 2026-12-11):
##   - the boss bar: bottom centre, its name above, notches where its phases begin, the part
##     you just took drains away after a moment; a mini-boss gets a smaller one
##   - its posture: a short bar under that, growing from the middle, only while it builds;
##     orange and pulsing close to breaking, gold while it's broken (your finisher)
##   - small bars over normal enemies, only for a few seconds after you hit them
##   - off-screen warnings: a glow at the screen edge and a small arrow near the crosshair
##     while something you can't see winds up a hit that can reach you; purple when you
##     can't block or parry it; it flashes onto the attacker when it comes into view
##   - the death screen: how far you got (with its phase marks), the try, what killed you,
##     your best; then a key takes you straight back in
## Pure _draw: it reads the fighters and the arena every frame. (The older bosses keep their
## own bar at the top: RunUI.)

const OUTLINE := Color(0, 0, 0, 0.85)

@export_group("Boss bar")
## Shows the bar of the boss (or mini-boss) you're fighting.
@export var boss_bar := true
## How wide the boss bar is, in pixels (a mini-boss's is 60% of it).
@export var bar_width := 620.0
## How high the boss bar sits above the bottom of the screen, in pixels.
@export var bar_bottom := 112.0
## After a hit, how long (seconds) the part you took stays light before it drains away.
## More = easier to see how much one hit did.
@export var chip_delay := 0.5
## How fast that light part drains, in bar-widths per second.
@export var chip_speed := 0.8
## Shows its posture under the bar while it builds.
@export var posture_bar := true

@export_group("Small bars")
## Normal enemies show a small bar over them for a while after you hit them.
@export var small_bars := true
## How long (seconds) a small bar stays after your last hit on it.
@export var small_bar_time := 3.0

@export_group("Warnings")
## Off-screen attack warnings (the pause menu's "attack warnings" can turn them off too).
@export var warnings := true
## How far from the crosshair the small warning arrow sits, in pixels.
@export var warn_arrow_radius := 70.0
## At most this many warnings at once (the nearest attackers): more would crowd the screen.
@export var max_warnings := 3
## Only warn about attackers within their move's reach plus this many metres.
@export var warn_margin := 3.0
## The warning colour for a hit you can block or parry.
@export var warn_color := Color(1.0, 0.38, 0.2)
## The warning colour for a hit you can't block or can't parry (get out of the way).
@export var danger_color := Color(0.72, 0.32, 1.0)

@export_group("Death screen")
## After you die in a fight arena: how far you got, the try, what killed you, your best.
@export var death_screen := true

var _bars := {}       ## fighter id -> {chip, frac, hold, seen}
var _tells := {}      ## fighter id -> when its wind-up started (real time), while warned
var _warned := {}     ## fighter id -> true: it had an off-screen warning last frame
var _flashes: Array[Dictionary] = []   ## {fighter, t}: a warning flashing onto the attacker
var shown_warnings: Array[Dictionary] = []   ## (tests) this frame's: {fighter, behind, danger}


func _ready() -> void:
	add_to_group("fight_ui")   # (its own Lab section, "Fight UI"; the "hud" group is the HUD)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var now := _now()
	var live := {}
	for f: Fighter in _fighters():
		var id := f.get_instance_id()
		live[id] = true
		var frac := clampf(f.health.health / maxf(f.health.max_health, 1.0), 0.0, 1.0)
		var b: Dictionary = _bars.get(id, {"chip": frac, "frac": frac, "hold": 0.0, "seen": -1.0})
		if frac < float(b["frac"]):
			b["hold"] = chip_delay
		b["frac"] = frac
		if float(b["chip"]) < frac:
			b["chip"] = frac
		elif float(b["hold"]) > 0.0:
			b["hold"] = float(b["hold"]) - delta
		else:
			b["chip"] = move_toward(float(b["chip"]), frac, chip_speed * delta)
		if float(b["seen"]) < 0.0 and f.fighting():
			b["seen"] = now
		_bars[id] = b
	for id in _bars.keys():
		if not live.has(id):
			_bars.erase(id)
	_flashes = _flashes.filter(func(fl: Dictionary) -> bool: return now - float(fl["t"]) < 0.35 and is_instance_valid(fl["fighter"]))
	_update_warnings()
	queue_redraw()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _fighters() -> Array:
	return Fighters.all()   # (the list: no tree search, several times a frame)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _arena() -> FightArena:
	for a in get_tree().get_nodes_in_group("fight_arenas"):
		if (a as FightArena).is_inside_tree():
			return a
	return null


## The fighter the boss bar is for: the arena's main one, else the nearest boss or mini-boss
## in a fight with you. Null if none.
func focus() -> Fighter:
	var a := _arena()
	if a != null:
		var m := a.main_fighter()
		if m != null and m.def.tier >= FighterDef.Tier.MINI_BOSS and (m.fighting() or a.lost):
			return m
	var p := _player()
	var best: Fighter = null
	for f: Fighter in _fighters():
		if f.def.tier >= FighterDef.Tier.MINI_BOSS and f.fighting():
			if best == null or (p != null and f.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
				best = f
	return best


func _draw() -> void:
	var font := get_theme_default_font()
	var a := _arena()
	var ended := a != null and (a.lost or a.won)
	if not ended:
		if small_bars:
			_draw_small_bars()
		_draw_warnings()
		if boss_bar:
			var f := focus()
			if f != null:
				_draw_boss_bar(font, f)
	elif death_screen:
		_draw_end(font, a)


# ---------------------------------------------------------------- the boss bar

func _draw_boss_bar(font: Font, f: Fighter) -> void:
	var b: Dictionary = _bars.get(f.get_instance_id(), {})
	if b.is_empty():
		return
	var mini := f.def.tier == FighterDef.Tier.MINI_BOSS
	var w := minf(bar_width * (0.6 if mini else 1.0), minf(size.x * 0.7, size.x - 2.0 * (UiStyle.HUD_PANEL_RIGHT + 16.0)))   # (clear of the HUD panel and its weapon list)
	var h := 7.0 if mini else 9.0
	var fade := clampf((_now() - float(b["seen"])) / 0.4, 0.0, 1.0) if float(b["seen"]) >= 0.0 else 1.0
	var bar := Rect2((size.x - w) * 0.5, size.y - bar_bottom, w, h)
	draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.6 * fade))
	draw_rect(Rect2(bar.position, Vector2(w * float(b["chip"]), h)), Color(1.0, 0.92, 0.85, 0.75 * fade))
	draw_rect(Rect2(bar.position, Vector2(w * float(b["frac"]), h)), Color(0.78, 0.16, 0.2, fade))
	# Phase notches; the one it just passed glows for a moment.
	var marks := f.phase_marks()
	var since_phase := _now() - f.phase_at
	for i in marks.size():
		var x := bar.position.x + w * marks[i]
		var col := Color(1, 1, 1, 0.85 * fade)
		draw_line(Vector2(x, bar.position.y - 3.0), Vector2(x, bar.end.y + 3.0), Color(0, 0, 0, 0.7 * fade), 4.0)
		draw_line(Vector2(x, bar.position.y - 3.0), Vector2(x, bar.end.y + 3.0), col, 2.0)
		if i == f.phase - 2 and since_phase < 1.2:
			var g := 1.0 - since_phase / 1.2
			for r in 4:
				UiStyle.dot(self, Vector2(x, bar.get_center().y), 6.0 + r * 5.0, Color(1.0, 0.85, 0.6, 0.18 * g))
	_text(font, Vector2(bar.position.x, bar.position.y - 9.0), f.title.to_upper(), 15, Color(1, 1, 1, 0.92 * fade))
	if FightArena.practice_phase > 1 and _arena() != null:   # (practice: say so, small, at the right end)
		var pt := "practice: phase %d" % FightArena.practice_phase
		var pw := font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_text(font, Vector2(bar.end.x - pw, bar.position.y - 9.0), pt, 13, Color(0.4, 0.95, 1.0, 0.85 * fade))
	if posture_bar and f.posture != null:
		_draw_posture(f, bar, fade)


func _draw_posture(f: Fighter, bar: Rect2, fade: float) -> void:
	var p := f.posture
	var r := p.ratio() if not p.is_broken else 1.0
	if r <= 0.005:
		return
	var w := bar.size.x * 0.5
	var cx := bar.get_center().x
	var pb := Rect2(cx - w * 0.5, bar.end.y + 6.0, w, 4.0)
	draw_rect(pb.grow(1.5), Color(0, 0, 0, 0.5 * fade))
	var t := _now()
	var col := Color(1.0, 0.9, 0.7).lerp(Color(1.0, 0.55, 0.15), clampf((r - 0.5) * 2.0, 0.0, 1.0))
	if p.is_broken:   # your finisher window: gold, flashing
		col = Color(1.0, 0.82, 0.25, 0.55 + 0.45 * absf(sin(t * TAU * 2.5)))
	elif r >= 0.8:   # close to breaking: pulses
		col.a = 0.7 + 0.3 * sin(t * TAU * 3.0)
	draw_rect(Rect2(cx - w * 0.5 * r, pb.position.y, w * r, pb.size.y), Color(col, col.a * fade))


# ---------------------------------------------------------------- small bars

func _draw_small_bars() -> void:
	var p := _player()
	if p == null:
		return
	var cam: Camera3D = p.camera
	var now := _now()
	for f: Fighter in _fighters():
		if f.def.tier >= FighterDef.Tier.MINI_BOSS or f.health.is_dead:
			continue
		var age := now - f.hurt_at
		if age > small_bar_time:
			continue
		var top := f.global_position + Vector3.UP * (f.def.head_height + 0.7)
		if cam.is_position_behind(top):
			continue
		var at := cam.unproject_position(top)
		var w := 64.0 if f.def.tier == FighterDef.Tier.STRONG else 46.0
		var a := clampf((small_bar_time - age) / 0.6, 0.0, 1.0)
		var b: Dictionary = _bars.get(f.get_instance_id(), {"chip": 1.0, "frac": 1.0})
		var r := Rect2(at.x - w * 0.5, at.y, w, 4.0)
		draw_rect(r.grow(1.5), Color(0, 0, 0, 0.6 * a))
		draw_rect(Rect2(r.position, Vector2(w * float(b["chip"]), 4.0)), Color(1.0, 0.92, 0.85, 0.7 * a))
		draw_rect(Rect2(r.position, Vector2(w * float(b["frac"]), 4.0)), Color(0.78, 0.16, 0.2, a))


# ---------------------------------------------------------------- warnings

## Warnings on now (warnings: the Lab's switch, with the pause menu's setting on top).
func warnings_on() -> bool:
	return warnings


## Which off-screen attackers to warn about now (every frame; _draw shows them).
func _update_warnings() -> void:
	shown_warnings.clear()
	var p := _player()
	var a := _arena()
	if p == null or not warnings_on() or (a != null and (a.lost or a.won)):
		_warned.clear()
		return
	var cam: Camera3D = p.camera
	var now := _now()
	var me := p.global_position
	var winding: Array = []
	for f: Fighter in _fighters():
		var id := f.get_instance_id()
		var telling := f.fighting() and f.move != null and f.stage == Fighter.Stage.TELL and not f.move.hits.is_empty() \
			and f.global_position.distance_to(me) <= f.move.max_range + warn_margin
		if not telling:
			_tells.erase(id)
			_warned.erase(id)
			continue
		if not _tells.has(id):
			_tells[id] = now
		winding.append(f)
	winding.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.global_position.distance_to(me) < y.global_position.distance_to(me))
	var count := 0
	for f: Fighter in winding:
		var id := f.get_instance_id()
		var at := f.global_position + Vector3.UP * minf(f.def.head_height, 1.4)
		var edge: Variant = _edge(cam, at)
		if edge == null:   # in view: a warning it had flashes onto it
			if _warned.has(id):
				_flashes.append({"fighter": f, "t": now})
				_warned.erase(id)
			continue
		if count >= max_warnings:
			continue
		count += 1
		_warned[id] = true
		var danger := f.move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) != 0
		var col := danger_color if danger else warn_color
		var k := clampf((now - float(_tells[id])) / 0.25, 0.0, 1.0)   # fades in with the wind-up
		shown_warnings.append({"fighter": f, "dir": edge[0], "behind": edge[1], "danger": danger, "col": col, "k": k})


func _draw_warnings() -> void:
	var p := _player()
	if p == null:
		return
	var cam: Camera3D = p.camera
	var now := _now()
	var c := size * 0.5
	for w in shown_warnings:
		var col: Color = w["col"]
		var k: float = w["k"]
		var dir: Vector2 = w["dir"]
		if w["behind"]:   # right behind you: top and bottom both
			_glow(Vector2(c.x, 0.0), col, k)
			_glow(Vector2(c.x, size.y), col, k)
		else:
			_glow(_edge_spot(dir), col, k)
		_warn_arrow(c + dir * warn_arrow_radius, dir, Color(col, 0.9 * k))
	for fl in _flashes:
		var f := fl["fighter"] as Fighter
		var at3 := f.global_position + Vector3.UP * minf(f.def.head_height, 1.4)
		if cam.is_position_behind(at3):
			continue
		var s := cam.unproject_position(at3)
		var g := (now - float(fl["t"])) / 0.35
		var col := danger_color if f.move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) else warn_color
		draw_arc(s, 18.0 + 46.0 * (1.0 - g), 0.0, TAU, 32, Color(col, 0.8 * g), 3.0)


## Off screen: [direction on screen from the centre, right behind you]; null if in view.
func _edge(cam: Camera3D, world: Vector3) -> Variant:
	var to := world - cam.global_position
	var fwd := -cam.global_basis.z
	var behind := cam.is_position_behind(world)
	if not behind:
		var sp := cam.unproject_position(world)
		if Rect2(Vector2.ZERO, size).grow(-24.0).has_point(sp):
			return null
		var d := sp - size * 0.5
		return [d.normalized() if d.length() > 0.5 else Vector2.UP, false]
	var right := cam.global_basis.x
	var up := cam.global_basis.y
	var flat := Vector2(to.dot(right), -to.dot(up))
	var straight_back := to.normalized().dot(-fwd) > 0.82   # within ~35 degrees of dead behind
	return [flat.normalized() if flat.length() > 0.01 else Vector2.DOWN, straight_back]


## Where on the screen's edge a direction from the centre comes out.
func _edge_spot(dir: Vector2) -> Vector2:
	var c := size * 0.5
	var t := minf(c.x / maxf(absf(dir.x), 0.001), c.y / maxf(absf(dir.y), 0.001))
	return c + dir * t


func _glow(at: Vector2, col: Color, k: float) -> void:
	for i in 6:   # soft: wide and faint outside, a little stronger in
		var r := 150.0 - i * 22.0
		UiStyle.dot(self, at, r, Color(col, 0.07 * k))


func _warn_arrow(at: Vector2, dir: Vector2, col: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	var s := 9.0
	var pts := PackedVector2Array([at + dir * s, at - dir * s * 0.5 + side * s * 0.8, at - dir * s * 0.5 - side * s * 0.8])
	var back := PackedVector2Array([at + dir * (s + 2.0), at - dir * (s * 0.5 + 1.5) + side * (s * 0.8 + 2.0), at - dir * (s * 0.5 + 1.5) - side * (s * 0.8 + 2.0)])
	draw_colored_polygon(back, Color(0, 0, 0, 0.55 * col.a))
	draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- death / win

func _draw_end(font: Font, a: FightArena) -> void:
	if a.won and Fx.kill_moment.active():
		return   # (its kill moment first)
	var t := a.since_end()
	var dim := clampf(t / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55 * dim))
	if t < 0.25:
		return
	var k := clampf((t - 0.25) / 0.3, 0.0, 1.0)
	var cx := size.x * 0.5
	var y := size.y * 0.36
	var r := a.record()
	var m := a.main_fighter()
	var name := m.title.to_upper() if m != null else ""
	var white := Color(1, 1, 1, 0.95 * k)
	var soft := Color(1, 1, 1, 0.6 * k)
	if a.won:
		_text_c(font, Vector2(cx, y), "%s BEATEN" % name if name != "" else "BEATEN", 34, Color(1.0, 0.85, 0.35, k))
		var tries := int(r["tries"])
		_text_c(font, Vector2(cx, y + 40.0), "%d %s  ·  %s" % [tries, "try" if tries == 1 else "tries", Run.format_time(a.time)], 17, white)
		if float(r["best_time"]) >= 0.0 and float(r["best_time"]) < a.time:
			_text_c(font, Vector2(cx, y + 64.0), "best time %s" % Run.format_time(float(r["best_time"])), 14, soft)
		_draw_style_line(font, Vector2(cx, y + 88.0), r, k)
		if t >= a.retry_delay:
			_text_c(font, Vector2(cx, y + 124.0), "Square / X  leave" if Pad.using_pad else "e  leave", 14, soft)
		return
	var dt: String = m.def.death_title if m != null and m.def != null else ""
	if dt != "":   # (its own death line, from its FighterDef)
		_text_c(font, Vector2(cx, y - 46.0), dt, 22, Color(0.95, 0.35, 0.35, 0.95 * k))
	_text_c(font, Vector2(cx, y), "PRACTICE" if a.practicing() else "TRY %d" % int(r["tries"]), 34, white)   # (practice tries aren't counted)
	# How far you got: the main fighter's bar, emptied as far as you took it, its phase marks.
	var w := minf(440.0, size.x * 0.6)
	var bar := Rect2(cx - w * 0.5, y + 44.0, w, 10.0)
	if name != "":
		_text(font, Vector2(bar.position.x, bar.position.y - 8.0), name, 13, soft)
	draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.7 * k))
	# (like its bar in the fight: what it had left in red from the left, what you took light)
	draw_rect(Rect2(bar.position, Vector2(w, bar.size.y)), Color(1.0, 0.92, 0.85, 0.35 * k))
	draw_rect(Rect2(bar.position, Vector2(w * (1.0 - a.progress), bar.size.y)), Color(0.78, 0.16, 0.2, 0.9 * k))
	if m != null:
		for mark in m.phase_marks():
			var x := bar.position.x + w * mark
			draw_line(Vector2(x, bar.position.y - 3.0), Vector2(x, bar.end.y + 3.0), Color(1, 1, 1, 0.85 * k), 2.0)
	var best := float(r["best"])
	if best > a.progress + 0.001:   # your best so far: a gold mark
		var bx := bar.position.x + w * (1.0 - best)
		draw_line(Vector2(bx, bar.position.y - 5.0), Vector2(bx, bar.end.y + 5.0), Color(1.0, 0.8, 0.3, k), 2.0)
	var got := "%d%%" % roundi(a.progress * 100.0)
	if m != null and not m.def.phases.is_empty():
		got += "  ·  phase %d" % a.phase_reached
	_text(font, Vector2(bar.position.x, bar.end.y + 20.0), got, 14, white)
	var best_txt := "best %d%%" % roundi(best * 100.0)
	if m != null and not m.def.phases.is_empty():
		best_txt += "  ·  phase %d" % int(r["best_phase"])
	var bw := font.get_string_size(best_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(font, Vector2(bar.end.x - bw, bar.end.y + 20.0), best_txt, 14, Color(1.0, 0.8, 0.3, 0.9 * k))
	if a.killed_by != "":
		_text_c(font, Vector2(cx, bar.end.y + 52.0), "Killed by: %s" % a.killed_by, 15, white)
	_draw_style_line(font, Vector2(cx, bar.end.y + 78.0), r, k)
	if a.can_retry():
		var lo: Loadout = _player().loadout if _player() != null else null
		var change := "   ·   l  change loadout" if lo != null and lo.change_on_retry else ""
		var hint := "Cross / A  try again   ·   Square / X  leave" if Pad.using_pad else "space / click  try again   ·   e  leave" + change
		_text_c(font, Vector2(cx, bar.end.y + 112.0), hint, 14, soft)


## Your style this try, one line: the best rank's letter in its colour, the style score, the time
## you held it; then your best rank here (gold) if it's higher. Nothing with no rank reached.
func _draw_style_line(font: Font, at: Vector2, r: Dictionary, k: float) -> void:
	var text := style_line(r)
	if text.is_empty():
		return
	var p := _player()
	var s: Dictionary = p.style.fight_stats()
	var main := String(text[0])
	var best := String(text[1])
	var gap := 14.0
	var mw := font.get_string_size(main, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var bw := font.get_string_size(best, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if best != "" else 0.0
	var x := at.x - (mw + (gap + bw if best != "" else 0.0)) * 0.5
	_text(font, Vector2(x, at.y), main, 16, Color(s["best_color"], 0.95 * k))
	if best != "":
		_text(font, Vector2(x + mw + gap, at.y), best, 14, Color(1.0, 0.8, 0.3, 0.9 * k))


## (and for tests) The style line's two parts: ["S rank  ·  1240 style  ·  8.2 s at S", "best SS"];
## [] when there's nothing to say (no meter, switched off, no rank reached this try).
func style_line(r: Dictionary) -> Array:
	var p := _player()
	if p == null or p.style == null or not p.style.on:
		return []
	var s: Dictionary = p.style.fight_stats()
	var l := String(s["best_letter"])
	if l == "":
		return []
	var main := "%s rank  ·  %d style  ·  %.1f s at %s" % [l, roundi(float(s["score"])), float(s["top_time"]), l]
	var best := ""
	if int(r.get("best_style", -1)) > int(s["best_rank"]):
		best = "best %s" % String(r.get("best_style_letter", ""))
	return [main, best]


# ---------------------------------------------------------------- text

func _text(font: Font, at: Vector2, s: String, px: int, col: Color) -> void:
	UiStyle.hud_text(self, at, s, px, col, font)   # (the HUD's one look)


func _text_c(font: Font, at: Vector2, s: String, px: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_text(font, Vector2(at.x - w * 0.5, at.y), s, px, col)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Fight UI"   ## its section in the Lab (F1)
var lab_tab := "Screen"   ## the Lab tab that section sits in
