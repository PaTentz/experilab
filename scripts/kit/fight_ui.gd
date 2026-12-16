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
## The boss bar and the end screen are scenes (boss_bar_scene, end_scene: scenes/ui/), filled in
## every frame; the small bars and warnings are drawn. It reads the fighters and the arena every frame. (The older bosses keep their
## own bar at the top: RunUI.)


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
## How solid the boss bar is: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var bar_opacity := 1.0
## How long a boss's health bar takes to appear, in seconds. 0 = at once.
@export_range(0.0, 3.0, 0.05) var bar_fade_in := 0.4
## Shows its posture under the bar while it builds.
@export var posture_bar := true

@export_group("Small bars")
## Normal enemies show a small bar over them for a while after you hit them.
@export var small_bars := true
## How long (seconds) a small bar stays after your last hit on it.
@export var small_bar_time := 3.0
## How solid those small bars are: 1 = solid, 0.5 = see-through, 0 = gone.
@export_range(0.0, 1.0, 0.05) var small_bar_opacity := 1.0
## How long a small bar takes to appear after your first hit, in seconds. 0 = at once.
@export_range(0.0, 2.0, 0.05) var small_bar_fade_in := 0.0
## How long it takes to go away, in seconds (the end of small_bar_time). 0 = gone at once.
@export_range(0.0, 3.0, 0.05) var small_bar_fade_out := 0.6
## The colour of the health left in a small bar.
@export var small_bar_color := Color(0.78, 0.16, 0.2)
## The colour of the part your last hit took, before it drains away.
@export var small_bar_lost_color := Color(1.0, 0.92, 0.85, 0.7)
## How wide a small bar is, in pixels (a strong enemy's is 40% wider).
@export_range(10.0, 200.0, 1.0) var small_bar_width := 46.0
## How thick a small bar is, in pixels.
@export_range(1.0, 20.0, 0.5) var small_bar_height := 4.0

@export_group("Attack warnings")
## Off-screen attack warnings (the pause menu's "attack warnings" can turn them off too).
@export var warnings := true
## How far from the crosshair the small warning arrow sits, in pixels.
@export var warn_arrow_radius := 70.0
## At most this many warnings at once (the nearest attackers): more would crowd the screen.
@export var max_warnings := 3
## How solid the warnings are (the glow at the edge and the arrow): 1 = as normal, 0 = gone.
@export_range(0.0, 1.0, 0.05) var warn_opacity := 1.0
## How long a warning takes to appear, in seconds. Less = you get it sooner, more = softer.
@export_range(0.0, 1.0, 0.05) var warn_fade_in := 0.25
## How big the small warning arrow is (1 = normal).
@export_range(0.3, 4.0, 0.1) var warn_size := 1.0
## Only warn about attackers within their move's reach plus this many metres.
@export var warn_margin := 3.0
## The warning colour for a hit you can block or parry.
@export var warn_color := Color(1.0, 0.38, 0.2)
## The warning colour for a hit you can't block or can't parry (get out of the way).
@export var danger_color := Color(0.72, 0.32, 1.0)

@export_group("Scenes")
## The boss bar's scene: its parts, colours and fonts (edit them there).
@export var boss_bar_scene: PackedScene = preload("res://scenes/ui/boss_bar.tscn")
## The end screen's scene (the death screen, the win line).
@export var end_scene: PackedScene = preload("res://scenes/ui/fight_end.tscn")

@export_group("Death screen")
## After you die in a fight arena: how far you got, the try, what killed you, your best.
@export var death_screen := true
## How dark the screen gets behind its words: 1 = as normal, 0 = not at all.
@export_range(0.0, 1.0, 0.05) var end_dark := 1.0
## Where a won fight opens a way on (the Pit's ceiling), its words and the dark behind them go after this many seconds, so you see it.
@export_range(1.0, 20.0, 0.5) var won_stays := 3.5

var _bars := {}       ## fighter id -> {chip, frac, hold, seen}
var _tells := {}      ## fighter id -> when its wind-up started (real time), while warned
var _warned := {}     ## fighter id -> true: it had an off-screen warning last frame
var _flashes: Array[Dictionary] = []   ## {fighter, t}: a warning flashing onto the attacker
var shown_warnings: Array[Dictionary] = []   ## (tests) this frame's: {fighter, behind, danger}
var bar: BossBar          ## the boss bar (boss_bar_scene)
var end_screen: FightEnd   ## the end screen (end_scene)


func _ready() -> void:
	add_to_group(&"pop_ups")   # (drawn again when the Lab changes a knob, paused too)
	add_to_group("fight_ui")   # (its own Lab section, "Fight UI"; the "hud" group is the HUD)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	end_screen = end_scene.instantiate() as FightEnd
	end_screen.visible = false
	add_child(end_screen)
	bar = boss_bar_scene.instantiate() as BossBar
	bar.visible = false
	add_child(bar)


static var bar_half := 32.0   ## half a wide small bar, in pixels (a condition's ring sits beside it: ConditionLook)


func _process(delta: float) -> void:
	bar_half = small_bar_width * 0.7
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
	_update_scenes()
	queue_redraw()


func _now() -> float:
	return Fx.now()   # (real seconds in the game, frame time in tests; Fighter.hurt_at and phase_at too)


func _fighters() -> Array:
	return Fighters.all()   # (the list: no tree search, several times a frame)


## (the player and the arena: looked up once a frame, not by the dozen calls a frame makes)
func _player() -> Player:
	_look_up()
	return _p_now if is_instance_valid(_p_now) else null


func _arena() -> FightArena:
	_look_up()
	return _a_now if is_instance_valid(_a_now) and _a_now.is_inside_tree() else null


func _look_up() -> void:
	var frame := Engine.get_process_frames()
	if frame == _looked:
		return
	_looked = frame
	_p_now = get_tree().get_first_node_in_group("player") as Player
	_a_now = null
	for a in get_tree().get_nodes_in_group("fight_arenas"):
		if (a as FightArena).is_inside_tree():
			_a_now = a
			break


var _looked := -1
var _p_now: Player
var _a_now: FightArena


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
	var a := _arena()
	if a == null or not (a.lost or a.won):
		if small_bars:
			_draw_small_bars()
		_draw_warnings()


## The boss bar and the end screen (scenes): shown, placed and filled in for this frame.
func _update_scenes() -> void:
	var a := _arena()
	var ended := a != null and (a.lost or a.won)
	var f := focus() if boss_bar and not ended else null
	bar.visible = f != null and _bars.has(f.get_instance_id())
	if bar.visible:
		_fill_boss_bar(f)
	end_screen.visible = ended and death_screen and not (a.won and Fx.kill_moment.active())
	if end_screen.visible:
		_fill_end(a)


# ---------------------------------------------------------------- the boss bar

func _fill_boss_bar(f: Fighter) -> void:
	var b: Dictionary = _bars[f.get_instance_id()]
	var mini := f.def.tier == FighterDef.Tier.MINI_BOSS
	var w := minf(bar_width * (0.6 if mini else 1.0), minf(size.x * 0.7, size.x - 2.0 * (UiStyle.HUD_PANEL_RIGHT + 16.0)))   # (clear of the HUD panel and its weapon list)
	var h := 7.0 if mini else 9.0
	bar.position = Vector2((size.x - w) * 0.5, size.y - bar_bottom)
	bar.size = Vector2(w, h)
	bar.modulate.a = (clampf((_now() - float(b["seen"])) / maxf(bar_fade_in, 0.001), 0.0, 1.0) if float(b["seen"]) >= 0.0 else 1.0) * bar_opacity
	var since_phase := _now() - f.phase_at   # (the notch it just passed glows for a moment)
	var practice := ("practice: phase %d" % FightArena.practice_phase) if FightArena.practice_phase > 1 and _arena() != null else ""
	var posture := -1.0
	var broken := false
	if posture_bar and f.posture != null:
		posture = f.posture.ratio()
		broken = f.posture.is_broken
	bar.show_numbers(f.title.to_upper(), practice, float(b["chip"]), float(b["frac"]), f.phase_marks(),
		f.phase - 2 if since_phase < 1.2 else -1, 1.0 - since_phase / 1.2, posture, broken, _now())


# ---------------------------------------------------------------- small bars

var _bar_came := {}   ## fighter id -> when its small bar came up


## Where a warning about it points: its chest, or lower on a low one.
static func warn_spot(f: Fighter) -> Vector3:
	return Vector3(f.global_position.x, minf(f.top_y(), f.global_position.y + 1.4), f.global_position.z)


func _draw_small_bars() -> void:
	var p := _player()
	if p == null:
		return
	var cam: Camera3D = p.camera
	var now := _now()
	for f: Fighter in _fighters():
		if f.def.tier >= FighterDef.Tier.MINI_BOSS:
			continue
		var age := now - f.hurt_at
		if age > small_bar_time or f.health.is_dead:
			_bar_came.erase(f.get_instance_id())
			continue
		if not _bar_came.has(f.get_instance_id()):   # (more hits don't fade it in again)
			_bar_came[f.get_instance_id()] = f.hurt_at
		var top := f.over_head()
		if cam.is_position_behind(top):
			continue
		var at := cam.unproject_position(top)
		var w := small_bar_width * (1.4 if f.def.tier == FighterDef.Tier.STRONG else 1.0)
		var h := small_bar_height
		var a := clampf((small_bar_time - age) / maxf(small_bar_fade_out, 0.001), 0.0, 1.0) * small_bar_opacity \
			* clampf((now - float(_bar_came[f.get_instance_id()])) / small_bar_fade_in if small_bar_fade_in > 0.0 else 1.0, 0.0, 1.0)
		var b: Dictionary = _bars.get(f.get_instance_id(), {"chip": 1.0, "frac": 1.0})
		var r := Rect2(at.x - w * 0.5, at.y, w, h)
		draw_rect(r.grow(1.5), Color(0, 0, 0, 0.6 * a))
		draw_rect(Rect2(r.position, Vector2(w * float(b["chip"]), h)), Color(small_bar_lost_color, small_bar_lost_color.a * a))
		draw_rect(Rect2(r.position, Vector2(w * float(b["frac"]), h)), Color(small_bar_color, small_bar_color.a * a))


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
		var at := warn_spot(f)
		var edge: Variant = UiStyle.off_screen(cam, at, size, 24.0)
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
		var k := clampf((now - float(_tells[id])) / maxf(warn_fade_in, 0.001), 0.0, 1.0)   # fades in with the wind-up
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
		var k: float = float(w["k"]) * warn_opacity
		var dir: Vector2 = w["dir"]
		if w["behind"]:   # right behind you: top and bottom both
			_glow(Vector2(c.x, 0.0), col, k)
			_glow(Vector2(c.x, size.y), col, k)
		else:
			_glow(UiStyle.edge_spot(size, dir), col, k)
		_warn_arrow(c + dir * warn_arrow_radius, dir, Color(col, 0.9 * k))
	for fl in _flashes:
		var f := fl["fighter"] as Fighter
		var at3 := warn_spot(f)
		if cam.is_position_behind(at3):
			continue
		var s := cam.unproject_position(at3)
		var g := (now - float(fl["t"])) / 0.35
		var col := danger_color if f.move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) else warn_color
		draw_arc(s, 18.0 + 46.0 * (1.0 - g), 0.0, TAU, 32, Color(col, 0.8 * g * warn_opacity), 3.0)




func _glow(at: Vector2, col: Color, k: float) -> void:
	for i in 6:   # soft: wide and faint outside, a little stronger in
		var r := 150.0 - i * 22.0
		UiStyle.dot(self, at, r, Color(col, 0.07 * k))


func _warn_arrow(at: Vector2, dir: Vector2, col: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	var s := 9.0 * warn_size
	var pts := PackedVector2Array([at + dir * s, at - dir * s * 0.5 + side * s * 0.8, at - dir * s * 0.5 - side * s * 0.8])
	var back := PackedVector2Array([at + dir * (s + 2.0), at - dir * (s * 0.5 + 1.5) + side * (s * 0.8 + 2.0), at - dir * (s * 0.5 + 1.5) - side * (s * 0.8 + 2.0)])
	draw_colored_polygon(back, Color(0, 0, 0, 0.55 * col.a))
	draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- death / win

func _fill_end(a: FightArena) -> void:
	var t := a.since_end()
	end_screen.fade(clampf(t / 0.4, 0.0, 1.0) * end_dark, clampf((t - 0.25) / 0.3, 0.0, 1.0) if t >= 0.25 else 0.0)
	var on := a.won and a.way_on()
	var r := a.record()
	var m := a.main_fighter()
	var name := a.ended_name.to_upper()
	var st := style_line(r)
	var st_main := String(st[0]) if not st.is_empty() else ""
	var st_best := String(st[1]) if not st.is_empty() else ""
	var st_col := Color(_player().style.fight_stats()["best_color"]) if not st.is_empty() else Color.WHITE
	var leave := Pad.button_for("pad_use") if Pad.using_pad else Keys.name_of("interact", false, false).to_lower()
	if not a.won:
		end_screen.only_hint(0.0)
	if a.won:
		var tries := int(r["tries"])
		var best_t := float(r["best_time"])
		end_screen.show_won("%s BEATEN" % name if name != "" else "BEATEN",
			"%d %s" % [tries, "try" if tries == 1 else "tries"] + ("  ·  %s" % Run.format_time(a.time) if a.ended_boss else ""),
			("best time %s" % Run.format_time(best_t)) if a.ended_boss and best_t >= 0.0 and best_t < a.time else "",
			st_main, st_best, st_col, (("the ceiling is open   ·   " if on else "") + "%s  leave" % leave) if t >= a.retry_delay else "")
		end_screen.only_hint(smoothstep(won_stays, won_stays + 0.8, t) if on else 0.0)
		return
	var phased := m != null and not m.def.phases.is_empty()
	var got := "%d%%" % roundi(a.progress * 100.0) + (("  ·  phase %d" % a.phase_reached) if phased else "")
	var best := float(r["best"])
	var best_text := "best %d%%" % roundi(best * 100.0) + (("  ·  phase %d" % int(r["best_phase"])) if phased else "")
	var hint := ""
	if a.can_retry():
		if Pad.using_pad:
			hint = "%s  try again   ·   %s  leave" % [Pad.button_for("jump"), leave]
		else:
			var lo: Loadout = _player().loadout if _player() != null else null
			var change := ("   ·   %s  change loadout" % Keys.name_of("loadout_change", false, false).to_lower()) if lo != null and lo.change_on_retry else ""
			hint = "%s / click  try again   ·   %s  leave%s" % [Keys.name_of("jump", false, false).to_lower(), leave, change]
	end_screen.show_lost(m.def.death_title if m != null and m.def != null else "",   # (its own death line, from its FighterDef)
		"PRACTICE" if a.practicing() else "TRY %d" % int(r["tries"]),   # (practice tries aren't counted)
		name, 1.0 - a.progress, m.phase_marks() if m != null else PackedFloat32Array(),
		best if best > a.progress + 0.001 else -1.0, got, best_text,
		("Killed by: %s" % a.killed_by) if a.killed_by != "" else "", st_main, st_best, st_col, hint)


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


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Fight UI"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in
