class_name ThreatRing
extends Control
## The one ring round the crosshair that tells you what you can't see (the user, 2026-12-18: "our indicators should be the same
## everywhere so that they make sense, and the player learns to read them"). Read it as if you saw yourself from above: up = in
## front of you, down = behind you. It's the same for every boss and every enemy, and nobody makes their own:
##   purple        there's the boss (whoever has the big health bar): wider and thicker the closer it is, the whole circle when it's
##                 right over or under you, gone while you see it
##   light blue    the boss, and it lies open: hit it now (AttackColors: its whole body is lit then, too)
##   white / red   an attack from where you don't look: white = turn and parry, red = get out (AttackColors: the hit's flags decide).
##                 The boss's own mark turns that colour; another enemy gets one while it attacks; a shot gets a thin one outside
## With One Mark Per Side (on) it's always the same mark, only its colour changes: what comes from the same side is one mark in the most
## urgent colour, red before white before yellow before purple; a second one only for another side. (The user: "have the same indicator,
## changing colors".) Where you got hit from, yellow, is there too but off: the user didn't find it good.

@export_group("The ring")
## Off = no ring: nothing shows you where a boss or an attack you can't see is.
@export var on := true
## Always the same mark, only its colour changes: everything from the same side is one mark, in the most urgent colour (red, white,
## purple). Off = shots and flying cuts have a thinner mark of their own outside, and where you got hit from is a jagged crack.
@export var one_mark := true
## How far from the crosshair it sits, in pixels. More = out of your way, less = closer to where you look.
@export_range(40.0, 400.0, 1.0) var radius := 112.0
## How thick a mark is at most, in pixels.
@export_range(1.0, 30.0, 0.5) var thickness := 9.0
## How solid the marks are: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0
## Seconds a mark takes to come and to go. More = softer, less = you get it sooner.
@export_range(0.0, 1.0, 0.01) var fade := 0.1
## How dark the dark edge round every mark is: it keeps a mark readable on bright walls and sky. 0 = no edge.
@export_range(0.0, 1.0, 0.05) var edge_dark := 0.55
## How far the dark edge reaches past a mark, in pixels. More = a bolder outline.
@export_range(0.0, 12.0, 0.5) var edge_width := 3.0
## How thick a mark stays at its two ends, next to its middle: 1 = the same all along (a plain arc), 0 = sharp points.
@export_range(0.0, 1.0, 0.02) var ends := 0.18
## A soft light in a mark's own colour round it. Off = crisp edges only.
@export var glow := false
## How bright that light is. More = it shines more, but looks less sharp.
@export_range(0.05, 1.0, 0.05) var glow_strength := 0.5
## How far that light reaches past a mark, in pixels.
@export_range(1.0, 40.0, 1.0) var glow_width := 10.0

@export_group("Where the boss is")
## A purple mark on the side the boss is on, while you don't see it.
@export var boss_mark := true
## How solid the boss's mark is, on top of Ring Opacity. Less = it stays quiet while it only tells you where he is; when he attacks,
## his mark goes by Attack Mark Opacity.
@export_range(0.0, 1.0, 0.05) var boss_opacity := 1.0
## This near or nearer (metres) its mark is at its widest.
@export_range(0.0, 30.0, 0.5) var boss_near := 3.0
## This far or further (metres) its mark is at its narrowest.
@export_range(5.0, 200.0, 1.0) var boss_far := 30.0
## How much of the ring it fills when the boss is right beside you, degrees (360 = all of it).
@export_range(10.0, 360.0, 5.0) var boss_widest := 130.0
## How much of the ring it fills when the boss is far away, degrees.
@export_range(2.0, 180.0, 1.0) var boss_narrowest := 20.0

@export_group("Attacks you can't see")
## White and red marks for attacks from where you don't look (the pause menu's "attack warnings" can turn them off too).
@export var warnings := true
## How solid the white and red marks are, on top of Ring Opacity (the boss's own mark too, while he attacks).
@export_range(0.0, 1.0, 0.05) var warn_opacity := 1.0
## How much of the ring an attacking enemy's mark fills, degrees. More = easier to catch, less = more exact.
@export_range(5.0, 180.0, 1.0) var warn_wide := 34.0
## At most this many attacking enemies at once, the nearest: more would fill the ring.
@export_range(1, 12) var most_warnings := 3
## Only enemies that can reach you with it, plus this many metres. More = you're told of attacks that still fall short.
@export_range(0.0, 30.0, 0.5) var warn_margin := 3.0
## Shots and flying cuts too: a thin mark of their own, outside the others.
@export var shot_marks := true
## Only shots that get to you within this many seconds.
@export_range(0.1, 5.0, 0.1) var shot_time := 1.3

@export_group("Where you got hit from")
## Yellow on the side of what just hit you: the mark flashes yellow for a moment (never over a white or red one), or with One Mark
## Per Side off, a crack in the ring.
@export var hit_cracks := false
## Seconds it stays (the flash is never longer than a quarter of a second).
@export_range(0.1, 3.0, 0.05) var hit_time := 0.6

const HIT_WIDE := 34.0      ## where you got hit from's flash, degrees
const GLOW_STEPS := 5
const SHOT_WIDE := 44.0     ## a shot's, degrees
const SHOT_THICK := 6.0
const MOST_SHOTS := 6
const HIT_FLASH := 0.25     ## with one mark, the yellow is only a flash (seconds)
const JOINS := 45.0         ## this near to each other on the ring (degrees), or inside each other: the same side...
const LEAVES := 60.0        ## ...until they're this far apart (so a mark doesn't split and join again and again)
const OVER_FROM := 55.0     ## over or under you by more than this (degrees): the mark opens...
const OVER_ALL := 78.0      ## ...and is the whole circle here

var player: Player
## What's on it now: key -> {kind ("boss", "attack", "shot"), dir (world, flat), wide (degrees), thick, out (pixels outside the ring),
## col, danger, shown (0..1), want}. Tests read it.
var marks := {}
var cracks: Array[Dictionary] = []   ## {dir, t (seconds left), amount, zig: PackedFloat32Array}


func _init() -> void:
	name = "ThreatRing"
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	add_to_group(&"pop_ups")       # (drawn again when the Lab changes a knob, paused too)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if player != null:
		player.hurt.connect(_on_hurt)


## Where a world direction is on the ring: 0 = ahead of you (up), + = to the right, radians. It goes by which way you face, never by
## how far up or down you look.
func angle_of(dir: Vector3) -> float:
	var fwd := -player.global_basis.z
	var right := player.global_basis.x
	return atan2(dir.x * right.x + dir.z * right.z, dir.x * fwd.x + dir.z * fwd.z)


## The middle of its body, or lower on a tall one: what you'd have to see to see it.
static func spot(f: Fighter) -> Vector3:
	return Vector3(f.global_position.x, minf(f.top_y(), f.global_position.y + 1.4), f.global_position.z)


func _process(delta: float) -> void:
	for k: Variant in marks:
		marks[k]["want"] = false
	if _showing():
		_look_round()
	for k: Variant in marks.keys():
		var m: Dictionary = marks[k]
		m["shown"] = move_toward(m["shown"], 1.0 if m["want"] else 0.0, delta / maxf(fade, 0.001))
		if not m["want"] and m["shown"] <= 0.0:
			marks.erase(k)
	for c in cracks:
		c["t"] -= delta
	cracks = cracks.filter(func(c: Dictionary) -> bool: return c["t"] > 0.0)
	queue_redraw()


func _showing() -> bool:
	if not on or player == null or player.health <= 0.0:
		return false
	var a := get_tree().get_first_node_in_group("fight_arenas") as FightArena
	return a == null or not (a.lost or a.won)


# What there is that you don't see, now.
func _look_round() -> void:
	var cam: Camera3D = player.camera
	var me := player.global_position + Vector3.UP * 0.9
	var ui := get_tree().get_first_node_in_group("fight_ui") as FightUi
	var boss: Fighter = ui.focus() if ui != null and boss_mark else null   # (the one with the big health bar)
	var bosses: Array[Fighter] = []
	if boss != null:
		bosses.append(boss)
		if boss.pair != null:   # (two that are one boss: a mark for each)
			bosses = boss.pair.both
	for i in bosses.size():
		boss = bosses[i]
		if not boss.visible or boss.health.is_dead or not _unseen(cam, spot(boss)):
			continue
		var to := spot(boss) - me
		var far := clampf(inverse_lerp(boss_near, maxf(boss_far, boss_near + 0.1), to.length()), 0.0, 1.0)
		var danger := warnings and _attacking(boss, me)
		var m := _mark("boss" if i == 0 else "boss 2", "boss", to, lerpf(boss_widest, boss_narrowest, sqrt(far)), lerpf(thickness, thickness * 0.45, far) + (2.0 if danger else 0.0), 0.0)
		m["col"] = AttackColors.of(boss.move_flags()) if danger else AttackColors.LOOK.open if boss.shows_open() else AttackColors.LOOK.boss
		m["danger"] = danger and AttackColors.is_only_dodge(boss.move_flags())
		m["attack"] = danger
	if not warnings:
		return
	var near: Array[Fighter] = []
	for f: Fighter in Fighters.all():
		if not bosses.has(f) and _attacking(f, me) and _unseen(cam, spot(f)):
			near.append(f)
	near.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.global_position.distance_squared_to(me) < y.global_position.distance_squared_to(me))
	for f: Fighter in near.slice(0, most_warnings):
		var m := _mark(f.get_instance_id(), "attack", spot(f) - me, warn_wide, thickness * 0.8, 0.0)
		m["col"] = AttackColors.of(f.move_flags())
		m["danger"] = AttackColors.is_only_dodge(f.move_flags())
	for s: CutSlit in get_tree().get_nodes_in_group("cut_slits"):   # (a burning line you stand on, or next to: red, until you're off it)
		var on_it := s.reaches(player.global_position, ShotOnYou.tall(player)) if s.state == CutSlit.Is.BURNING else Vector3.INF
		if on_it != Vector3.INF and _unseen(cam, on_it):
			var m := _mark(s.get_instance_id(), "attack", on_it - player.global_position, warn_wide, thickness * 0.8, 0.0)
			m["col"] = AttackColors.of(s.def.flags)
			m["danger"] = AttackColors.is_only_dodge(s.def.flags)
	if not shot_marks:
		return
	var n := 0
	for p in Projectile.hostile(get_tree()):
		if n >= MOST_SHOTS:
			break
		var at := p.nearest(me)   # (a long one, a flying cut: the part that's nearest to you)
		var to_me := me - at
		var closing := p.velocity.dot(to_me.normalized())
		if closing <= 0.5 or to_me.length() / closing > shot_time or not _unseen(cam, at):
			continue
		if (to_me - p.velocity.normalized() * to_me.dot(p.velocity.normalized())).length() > 2.0:   # (it goes past you)
			continue
		var m := _mark(p.get_instance_id(), "shot", -to_me, SHOT_WIDE, SHOT_THICK, thickness * 0.5 + 9.0)
		m["danger"] = not p.parryable()
		m["col"] = AttackColors.LOOK.only_dodge if m["danger"] else AttackColors.LOOK.parry
		n += 1


# It's doing something to you that can reach you.
func _attacking(f: Fighter, me: Vector3) -> bool:
	return f.fighting() and f.move != null and f.move.is_attack() and (f.stage == Fighter.Stage.TELL or f.stage == Fighter.Stage.STRIKE) \
		and f.global_position.distance_to(me) <= f.move.max_range + warn_margin


func _unseen(cam: Camera3D, at: Vector3) -> bool:
	return not UiStyle.in_view(cam, at, size, 24.0)


# The mark called `key`, there and wanted: `to` = from you to it.
func _mark(key: Variant, kind: String, to: Vector3, wide: float, thick: float, out: float) -> Dictionary:
	var m: Dictionary = marks.get(key, {"kind": kind, "shown": 0.0, "dir": Vector3.FORWARD, "col": Color.WHITE, "danger": false, "attack": kind != "boss"})
	marks[key] = m
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() > 0.3:   # (right over you it has no side: it keeps the last one)
		m["dir"] = flat.normalized()
	var over := rad_to_deg(atan2(absf(to.y), maxf(flat.length(), 0.001)))
	m["wide"] = lerpf(wide, 360.0, smoothstep(OVER_FROM, OVER_ALL, over))
	m["thick"] = thick
	m["out"] = out
	m["want"] = true
	return m


func _on_hurt(amount: float) -> void:
	var dir: Vector3 = player.last_hurt_from
	if not on or not hit_cracks or dir == Vector3.ZERO:
		return
	for c in cracks:   # (again from the same side: that one, not a second)
		if (c["dir"] as Vector3).angle_to(dir) < deg_to_rad(20.0):
			c["dir"] = dir
			c["t"] = hit_time
			c["amount"] += amount
			return
	var zig := PackedFloat32Array()
	for i in 12:
		zig.append(randf_range(-1.0, 1.0))
	cracks.append({"dir": dir, "t": hit_time, "amount": amount, "zig": zig})
	if cracks.size() > 6:
		cracks.pop_front()


# ---------------------------------------------------------------- drawing

## One Mark Per Side: what's drawn then, a mark for each side: {dir, wide, thick, col, shown}. The boss's comes first, so its place stays
## the boss's place; the colour is the most urgent one's.
func one_marks() -> Array[Dictionary]:
	var items := marks.values()
	for c in cracks:
		var long := minf(hit_time, HIT_FLASH)
		var since: float = hit_time - c["t"]
		if since < long:
			items.append({"kind": "hit", "dir": c["dir"], "wide": HIT_WIDE, "thick": thickness * 0.8, "col": AttackColors.LOOK.hit, "danger": false, "shown": 1.0 - since / long, "joined": c.get("joined", false), "src": c})
	items.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _place_first(x) < _place_first(y))
	var out: Array[Dictionary] = []
	for m: Dictionary in items:
		var into: Dictionary = {}
		for s in out:
			var off := rad_to_deg((s["dir"] as Vector3).angle_to(m["dir"]))
			if off <= maxf(LEAVES if m.get("joined", false) else JOINS, s["wide"] * 0.5):
				into = s
				break
		var apart := into.is_empty()
		(m["src"] if m.has("src") else m)["joined"] = not apart
		if apart:
			out.append({"dir": m["dir"], "wide": m["wide"] if m["kind"] != "shot" else warn_wide, "thick": m["thick"] if m["kind"] != "shot" else thickness * 0.8, "shown": m["shown"], "of": [m]})
			continue
		into["of"].append(m)
		into["shown"] = maxf(into["shown"], m["shown"])
		if m["attack"] if m.has("attack") else false:
			into["thick"] = maxf(into["thick"], lerpf(into["thick"], thickness * 0.8 + 2.0, m["shown"]))
	for s in out:
		var of: Array = s["of"]
		of.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _urgent(x) < _urgent(y))
		var col: Color = of[0]["col"]
		var op := _op(of[0])
		for i in range(1, of.size()):   # (the more urgent comes in over the others as it appears)
			col = col.lerp(of[i]["col"], of[i]["shown"])
			op = lerpf(op, _op(of[i]), of[i]["shown"])
		s["col"] = col
		s["op"] = op
	return out


# The boss first, then attackers, shots, what hit you: the first one of a side says where its mark is.
static func _place_first(m: Dictionary) -> int:
	return ["boss", "attack", "shot", "hit"].find(m["kind"])


## How solid a mark is, by what it is (Boss Mark Opacity, Attack Mark Opacity), before Ring Opacity.
func _op(m: Dictionary) -> float:
	if m["kind"] == "hit":
		return 1.0
	return warn_opacity if m.get("attack", false) else boss_opacity


# 0 the boss is there, 1 you got hit, 2 you can parry it, 3 get out.
static func _urgent(m: Dictionary) -> int:
	if m["kind"] == "hit":
		return 1
	return (3 if m["danger"] else 2) if m["attack"] else 0


func _draw() -> void:
	if not on or player == null or opacity <= 0.0 or (player.loadout != null and player.loadout.radial_open):   # (the weapon wheel is there)
		return
	if one_mark:
		for s in one_marks():
			_mark_at(radius, s)
		return
	var order := marks.values()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["attack"]) < int(y["attack"]))   # (an attack over the boss's mark)
	for m: Dictionary in order:
		_mark_at(radius + m["out"], m)
	for c in cracks:
		_crack(c)


func _mark_at(r: float, m: Dictionary) -> void:
	var a: float = m["shown"] * opacity * float(m["op"] if m.has("op") else _op(m))
	if a <= 0.0:
		return
	var mid := angle_of(m["dir"]) - PI * 0.5
	var half := deg_to_rad(m["wide"]) * 0.5
	var col: Color = m["col"]
	if glow:   # (under it all: wider and fainter, outward)
		for i in GLOW_STEPS:
			var k := (i + 1.0) / GLOW_STEPS
			_crescent(r, mid, half, m["thick"] + glow_width * 2.0 * k, Color(col, col.a * a * glow_strength * 0.45 * (1.0 - k * 0.8)), glow_width * k / r, false)
	if edge_dark > 0.0 and edge_width > 0.0:
		_crescent(r, mid, half, m["thick"] + edge_width, Color(0, 0, 0, edge_dark * a), edge_width * 0.75 / r, false)
	_crescent(r, mid, half, m["thick"], Color(col, col.a * a))


# A mark: thickest in its middle, thin at its ends (all round: a plain ring).
func _crescent(r: float, mid: float, half: float, thick: float, col: Color, more := 0.0, smooth := true) -> void:
	var c := size * 0.5
	if half >= PI - 0.05:
		draw_arc(c, r, 0.0, TAU, 72, col, thick * 0.6, true)
		return
	half += more
	var n := maxi(8, int(half * 20.0))
	var pts := PackedVector2Array()
	for i in n + 1:
		var x := 2.0 * i / float(n) - 1.0
		pts.append(c + Vector2.from_angle(mid + half * x) * (r + thick * 0.5 * (ends + (1.0 - ends) * sqrt(maxf(1.0 - x * x, 0.0)))))
	for i in range(n, -1, -1):
		var x := 2.0 * i / float(n) - 1.0
		pts.append(c + Vector2.from_angle(mid + half * x) * (r - thick * 0.5 * (ends + (1.0 - ends) * sqrt(maxf(1.0 - x * x, 0.0)))))
	draw_colored_polygon(pts, col)
	if smooth:   # (its edge, smooth)
		pts.append(pts[0])
		draw_polyline(pts, col, 1.0, true)


# You got hit from there: the ring cracked, knocked outward, gone in a moment.
func _crack(c: Dictionary) -> void:
	var left: float = clampf(c["t"] / maxf(hit_time, 0.01), 0.0, 1.0)
	var big := clampf(c["amount"] / 40.0, 0.25, 1.0)
	var mid := angle_of(c["dir"]) - PI * 0.5
	var half := deg_to_rad(16.0 + 14.0 * big)
	var r := radius + 9.0 * big * smoothstep(0.75, 1.0, left)
	var zig: PackedFloat32Array = c["zig"]
	var at := size * 0.5
	var line := PackedVector2Array()
	for i in 9:
		line.append(at + Vector2.from_angle(mid + half * (i / 4.0 - 1.0)) * (r + (7.0 if i % 2 == 0 else -7.0) * (0.6 + 0.4 * zig[i]) * (1.0 - absf(i / 4.0 - 1.0) * 0.6)))
	var a := minf(left * 2.0, 1.0) * opacity
	var col := Color(AttackColors.LOOK.hit, a)
	var dark := Color(0, 0, 0, 0.6 * a)
	var lines: Array[PackedVector2Array] = [line]
	for k in 3:   # (splinters, outward)
		var from := line[2 + k * 2]
		var way := (from - at).normalized().rotated(zig[9 + k] * 0.5)
		lines.append(PackedVector2Array([from, from + way * (8.0 + 12.0 * big)]))
	for l in lines:
		draw_polyline(l, dark, 6.0 if l == line else 4.5, true)
	for l in lines:
		draw_polyline(l, col, 3.0 if l == line else 2.0, true)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Threat ring"   ## its section in the Lab (F1)
var lab_tab := "Enemies"           ## the Lab tab that section sits in


## Settings that only do something with a switch on (LabKnobs).
func lab_needs() -> Dictionary:
	var boss := {"boss_mark": [true]}
	var lit := {"glow": [true]}
	return {"boss_opacity": boss, "glow_strength": lit, "glow_width": lit, "warn_opacity": {"warnings": [true]}, "warn_wide": {"warnings": [true]}, "boss_near": boss, "boss_far": boss, "boss_widest": boss, "boss_narrowest": boss, "most_warnings": {"warnings": [true]}, "warn_margin": {"warnings": [true]},
		"shot_marks": {"warnings": [true]}, "shot_time": {"warnings": [true], "shot_marks": [true]}, "hit_time": {"hit_cracks": [true]}}
