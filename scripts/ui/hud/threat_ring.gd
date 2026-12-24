class_name ThreatRing
extends HudWidget
## The one ring round the crosshair that tells you what you can't see. Read it as if you saw yourself from above: up = in front of you,
## down = behind you. It's the same for every boss and every enemy, so the player learns to read it once, and nobody makes their own:
##   purple        there's the boss (whoever has the big health bar): wider and thicker the closer it is, the whole circle when it's
##                 right over or under you, gone while you see it
##   light blue    the boss, and it lies open: hit it now (AttackColors: its whole body is lit then, too)
##   white / red   an attack from where you don't look: white = turn and parry, red = get out (AttackColors: the hit's flags decide).
##                 The boss's own mark turns that colour; another enemy gets one while it attacks; a shot gets a thin one outside
## With One Mark Per Side (on) it's always the same mark, only its colour changes: what comes from the same side is one mark in the most
## urgent colour, red before white before yellow before purple; a second one only for another side. Where you got hit from, yellow, is
## there too but off.
## In third person you see what's beside and behind him, but his guard only covers his front: what comes from outside it is marked too, though you see it.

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
## Shots and flying cuts get a mark too (thin and outside the others only with One Mark Per Side off).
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
const GOES_OFF_NEAR := 6.0  ## a shot that stayed somewhere and is about to go off gets a mark this close to you (metres)
const SHOT_MISSES := 2.0    ## one that goes past you by more than this (metres) gets no mark
const MOST_CRACKS := 6
const SAME_HIT := deg_to_rad(20.0)   ## hit again from within this of a crack: that crack, not a second one
const HIT_FLASH := 0.25     ## with one mark, the yellow is only a flash (seconds)
const JOINS := 45.0         ## this near to each other on the ring (degrees), or inside each other: the same side...
const LEAVES := 60.0        ## ...until they're this far apart (so a mark doesn't split and join again and again)
const OVER_FROM := 55.0     ## over or under you by more than this (degrees): the mark opens...
const OVER_ALL := 78.0      ## ...and is the whole circle here

## What a mark is of. In this order, the first one of a side says where that side's mark is.
enum Kind { BOSS, ATTACK, SHOT, HIT }

## One thing you don't see: a mark on the ring.
class Mark:
	var kind := Kind.BOSS
	var dir := Vector3.FORWARD   ## the way to it in the world, flat
	var wide := 0.0              ## how much of the ring it fills, degrees
	var thick := 0.0             ## pixels
	var out := 0.0               ## how far outside the ring it sits, pixels (not with One Mark Per Side)
	var col := Color.WHITE
	var attack := false          ## it's an attack on you now (the boss is one only while he attacks)
	var danger := false          ## ...that you can only dodge
	var want := false            ## it's there this frame; when not, it fades
	var shown := 0.0             ## how far it has come up, 0..1
	var joined := false          ## it was part of another one's mark last time (JOINS, LEAVES)


## You got hit from there: a crack in the ring, or with One Mark Per Side a yellow flash.
class Crack:
	var dir: Vector3
	var left: float      ## seconds
	var amount: float    ## how much it took from you: a bigger hit cracks wider
	var zig := PackedFloat32Array()   ## how jagged, each crack its own way
	var flash := Mark.new()


	func _init(from: Vector3, seconds: float, damage: float) -> void:
		dir = from
		left = seconds
		amount = damage
		flash.kind = Kind.HIT
		for i in 12:
			zig.append(randf_range(-1.0, 1.0))


## One Mark Per Side: everything on one side of you as the one mark that's drawn for it.
class SideMark:
	var dir: Vector3
	var wide: float
	var thick: float
	var shown: float
	var col: Color
	var opacity: float
	var of: Array[Mark] = []


var marks := {}   ## what's on it now: who or what it's for ("boss", "boss 2", an instance id) -> its Mark
var cracks: Array[Crack] = []


func _init() -> void:
	lab_section = "Threat ring"   # (settings of its own in the Lab, with the enemies')
	lab_tab = "Enemies"


func setup() -> void:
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
	for m: Mark in marks.values():
		m.want = false
	if _showing():
		_look_round()
	for k: Variant in marks.keys():
		var m: Mark = marks[k]
		m.shown = move_toward(m.shown, 1.0 if m.want else 0.0, delta / maxf(fade, 0.001))
		if not m.want and m.shown <= 0.0:
			marks.erase(k)
	for c in cracks:
		c.left -= delta
	cracks = cracks.filter(func(c: Crack) -> bool: return c.left > 0.0)
	redraw_while(not marks.is_empty() or not cracks.is_empty())


func _showing() -> bool:
	if not on or player.health <= 0.0:
		return false
	var a := get_tree().get_first_node_in_group("fight_arenas") as FightArena
	return a == null or not (a.lost or a.won)


# What there is that you don't see, now.
func _look_round() -> void:
	var me := player.global_position + Vector3.UP * 0.9
	var bosses := _bosses()
	for i in bosses.size():
		_mark_boss(bosses[i], "boss" if i == 0 else "boss 2", me)
	if not warnings or _only_watching():
		return
	_mark_attackers(bosses, me)
	_mark_burning_lines()
	_mark_things(me)
	if shot_marks:
		_mark_shots(me)


# (Online) A friend's fight: you see where the boss is, and nothing he does is an attack on you.
func _only_watching() -> bool:
	var a := get_tree().get_first_node_in_group("fight_arenas") as FightArena
	return a != null and a.watched


# The boss your fight is about; two that are one boss: both, a mark for each.
func _bosses() -> Array[Fighter]:
	var out: Array[Fighter] = []
	var boss := Fighters.boss_in_focus(player, get_tree().get_first_node_in_group("fight_arenas") as FightArena) if boss_mark else null
	if boss == null:
		return out
	if boss.pair != null:
		return boss.pair.both
	out.append(boss)
	return out


func _mark_boss(boss: Fighter, key: String, me: Vector3) -> void:
	if not boss.visible or boss.health.is_dead:
		return
	var attacks := warnings and _attacking(boss, me) and not _only_watching()
	if not (_open_to(spot(boss)) if attacks else _unseen(spot(boss))):
		return
	var to := spot(boss) - me
	var far := clampf(inverse_lerp(boss_near, maxf(boss_far, boss_near + 0.1), to.length()), 0.0, 1.0)
	var m := _mark(key, Kind.BOSS, to, lerpf(boss_widest, boss_narrowest, sqrt(far)), lerpf(thickness, thickness * 0.45, far) + (2.0 if attacks else 0.0))
	m.col = AttackColors.of(boss.move_flags()) if attacks else AttackColors.LOOK.open if boss.shows_open() else AttackColors.LOOK.boss
	m.attack = attacks
	m.danger = attacks and AttackColors.is_only_dodge(boss.move_flags())


# The nearest others that are attacking you.
func _mark_attackers(bosses: Array[Fighter], me: Vector3) -> void:
	var near: Array[Fighter] = []
	for f: Fighter in Fighters.all():
		if not bosses.has(f) and _attacking(f, me) and _open_to(spot(f)):
			near.append(f)
	near.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.global_position.distance_squared_to(me) < y.global_position.distance_squared_to(me))
	for f: Fighter in near.slice(0, most_warnings):
		_mark_attack(f.get_instance_id(), spot(f) - me, f.move_flags())


# A burning line you stand on, or next to: until you're off it.
func _mark_burning_lines() -> void:
	for s: CutSlit in get_tree().get_nodes_in_group("cut_slits"):
		if s.state != CutSlit.Is.BURNING:
			continue
		var at := s.reaches(player.global_position, ShotOnYou.tall(player))
		if at != Vector3.INF and _open_to(at):
			_mark_attack(s.get_instance_id(), at - player.global_position, s.def.flags)


# A laser right by you, a floor that hurts next to your feet, and a shot that stayed and is about to go off.
func _mark_things(me: Vector3) -> void:
	for n: Node in get_tree().get_nodes_in_group(EnemyThing.GROUP):
		var thing := n as EnemyThing
		var at := thing.threatens(player.global_position) if thing != null else Vector3.INF
		if at != Vector3.INF and _open_to(at):
			_mark_attack(thing.get_instance_id(), at - me, thing.flags_now())
	for n: Node in get_tree().get_nodes_in_group("shots"):
		var s := n as Shot
		if s != null and s.waking >= 0.0 and not s.on_your_side() and s.global_position.distance_to(me) <= GOES_OFF_NEAR and _open_to(s.global_position):
			_mark_attack(-s.number, s.global_position - me, s.def.flags)
	for one: Array in ShotField.about_to_go_off(me, GOES_OFF_NEAR):
		if _open_to(one[1]):
			_mark_attack(-int(one[0]), (one[1] as Vector3) - me, one[2])


func _mark_attack(key: int, to: Vector3, flags: int) -> void:
	var m := _mark(key, Kind.ATTACK, to, warn_wide, thickness * 0.8)
	m.col = AttackColors.of(flags)
	m.danger = AttackColors.is_only_dodge(flags)


# Shots and flying cuts on their way to you.
func _mark_shots(me: Vector3) -> void:
	var them := []
	them.append_array(Projectile.hostile(get_tree()))
	var rows := ShotField.closing(me, shot_time)
	if not rows.is_empty():
		them.append_array(rows)
		if them.size() > MOST_SHOTS:
			them.sort_custom(_fired_first)
	var n := 0
	for one: Variant in them:
		if n >= MOST_SHOTS:
			return
		var marked := false
		if one is Array:   # (one of hundreds: ShotField.closing)
			marked = _mark_shot(-int(one[0]), one[1], one[2], one[3], me)
		else:   # (a long one, a flying cut: the part that's nearest to you)
			var p: Projectile = one
			marked = _mark_shot(-(p as Shot).number if p is Shot else p.get_instance_id(), p.nearest(me), p.velocity, p.parryable(), me)
			var s := p as Shot
			if not marked and s != null and s.def.long_grows > 0.0 and s.long < s.def.long_to:   # (it opens: its edge comes at you)
				var edge := s.nearest(me)
				marked = _mark_shot(-s.number, edge, (edge - s.global_position).normalized() * s.def.long_grows * 0.5, s.parryable(), me)
		if marked:
			n += 1


# The order nodes stand in: place by place, in each the one fired first first.
func _fired_first(a: Variant, b: Variant) -> bool:
	var there: Array[Node] = []
	var number: Array[int] = []
	for one: Variant in [a, b]:
		there.append((one as Node).get_parent() if one is Node else one[4])
		number.append((one as Shot).number if one is Shot else 0 if one is Node else int(one[0]))
	return number[0] < number[1] if there[0] == there[1] else there[1].is_greater_than(there[0])


# The mark of a shot that's `at` there now, if it's coming at you and you don't see it.
func _mark_shot(key: int, at: Vector3, velocity: Vector3, parryable: bool, me: Vector3) -> bool:
	var to_me := me - at
	var closing := velocity.dot(to_me.normalized())
	if closing <= 0.5 or to_me.length() / closing > shot_time or not _open_to(at):
		return false
	if (to_me - velocity.normalized() * to_me.dot(velocity.normalized())).length() > SHOT_MISSES:
		return false
	var m := _mark(key, Kind.SHOT, -to_me, SHOT_WIDE, SHOT_THICK, thickness * 0.5 + 9.0)
	m.danger = not parryable
	m.col = AttackColors.LOOK.only_dodge if m.danger else AttackColors.LOOK.parry
	return true


# It's doing something to you that can reach you. (One that a friend's game runs goes for them.)
func _attacking(f: Fighter, me: Vector3) -> bool:
	return f.strings == null and f.fighting() and f.move != null and f.move.is_attack() and (f.stage == Fighter.Stage.TELL or f.stage == Fighter.Stage.STRIKE) \
		and f.global_position.distance_to(me) <= f.move.max_range + warn_margin


func _unseen(at: Vector3) -> bool:
	return not UiStyle.in_view(player.screen_camera(), at, size, 24.0)


# An attack from there gets a mark: you don't see it, or (third person) you see it past him, beside or behind him, where his guard isn't.
func _open_to(at: Vector3) -> bool:
	if _unseen(at):
		return true
	return player.screen_camera() != player.camera and not player.sword.guard.covers(at - player.camera.global_position)


# The mark for `key`, there and wanted: `to` = from you to it.
func _mark(key: Variant, kind: Kind, to: Vector3, wide: float, thick: float, out := 0.0) -> Mark:
	var m: Mark = marks.get(key)
	if m == null:
		m = Mark.new()
		m.kind = kind
		m.attack = kind != Kind.BOSS
		marks[key] = m
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() > 0.3:   # (right over you it has no side: it keeps the last one)
		m.dir = flat.normalized()
	var over := rad_to_deg(atan2(absf(to.y), maxf(flat.length(), 0.001)))
	m.wide = lerpf(wide, 360.0, smoothstep(OVER_FROM, OVER_ALL, over))
	m.thick = thick
	m.out = out
	m.want = true
	return m


func _on_hurt(amount: float) -> void:
	var dir: Vector3 = player.last_hurt_from
	if not on or not hit_cracks or dir == Vector3.ZERO:
		return
	for c in cracks:   # (again from the same side: that one, not a second)
		if c.dir.angle_to(dir) < SAME_HIT:
			c.dir = dir
			c.left = hit_time
			c.amount += amount
			return
	cracks.append(Crack.new(dir, hit_time, amount))
	if cracks.size() > MOST_CRACKS:
		cracks.pop_front()


# ---------------------------------------------------------------- drawing

## One Mark Per Side: what's drawn then, a mark for each side. The boss's comes first, so its place stays the boss's place; the colour
## is the most urgent one's.
func one_marks() -> Array[SideMark]:
	var here: Array[Mark] = []
	here.assign(marks.values())
	here.append_array(_hit_flashes())
	here.sort_custom(func(x: Mark, y: Mark) -> bool: return x.kind < y.kind)
	var sides: Array[SideMark] = []
	for m in here:
		var at := sides.find_custom(func(s: SideMark) -> bool: return _is_on(m, s))
		m.joined = at >= 0
		if m.joined:
			_join(m, sides[at])
		else:
			sides.append(_new_side(m))
	for s in sides:
		_color(s)
	return sides


# Where you just got hit from, each a mark that fades as it goes.
func _hit_flashes() -> Array[Mark]:
	var out: Array[Mark] = []
	var long := minf(hit_time, HIT_FLASH)
	for c in cracks:
		var since := hit_time - c.left
		if since < long:
			c.flash.dir = c.dir
			c.flash.wide = HIT_WIDE
			c.flash.thick = thickness * 0.8
			c.flash.col = AttackColors.LOOK.hit
			c.flash.shown = 1.0 - since / long
			out.append(c.flash)
	return out


func _is_on(m: Mark, s: SideMark) -> bool:
	return rad_to_deg(s.dir.angle_to(m.dir)) <= maxf(LEAVES if m.joined else JOINS, s.wide * 0.5)


# A side with only this on it. (A shot's own mark is a thin one outside: here it's drawn as any attack's.)
func _new_side(m: Mark) -> SideMark:
	var s := SideMark.new()
	s.dir = m.dir
	s.wide = warn_wide if m.kind == Kind.SHOT else m.wide
	s.thick = thickness * 0.8 if m.kind == Kind.SHOT else m.thick
	s.shown = m.shown
	s.of.append(m)
	return s


func _join(m: Mark, s: SideMark) -> void:
	s.of.append(m)
	s.shown = maxf(s.shown, m.shown)
	if m.attack:
		s.thick = maxf(s.thick, lerpf(s.thick, thickness * 0.8 + 2.0, m.shown))


# Its colour and how solid it is: the more urgent comes in over the others as it appears.
func _color(s: SideMark) -> void:
	s.of.sort_custom(func(x: Mark, y: Mark) -> bool: return _urgent(x) < _urgent(y))
	s.col = s.of[0].col
	s.opacity = _opacity_of(s.of[0])
	for m: Mark in s.of.slice(1):
		s.col = s.col.lerp(m.col, m.shown)
		s.opacity = lerpf(s.opacity, _opacity_of(m), m.shown)


# How solid a mark is, by what it is (Boss Mark Opacity, Attack Mark Opacity), before Ring Opacity.
func _opacity_of(m: Mark) -> float:
	if m.kind == Kind.HIT:
		return 1.0
	return warn_opacity if m.attack else boss_opacity


# 0 the boss is there, 1 you got hit, 2 you can parry it, 3 get out.
static func _urgent(m: Mark) -> int:
	if m.kind == Kind.HIT:
		return 1
	return (3 if m.danger else 2) if m.attack else 0


func draw_widget() -> void:
	if not on or opacity <= 0.0 or (player.loadout != null and player.loadout.radial_open):   # (the weapon wheel is there)
		return
	if one_mark:
		for s in one_marks():
			_draw_mark(radius, s.dir, s.wide, s.thick, s.col, s.shown * s.opacity)
		return
	var order := marks.values()
	order.sort_custom(func(x: Mark, y: Mark) -> bool: return int(x.attack) < int(y.attack))   # (an attack over the boss's mark)
	for m: Mark in order:
		_draw_mark(radius + m.out, m.dir, m.wide, m.thick, m.col, m.shown * _opacity_of(m))
	for c in cracks:
		_draw_crack(c)


# A mark on the side `dir`, `r` from the middle: its glow, its dark edge, itself.
func _draw_mark(r: float, dir: Vector3, wide: float, thick: float, col: Color, solid: float) -> void:
	var a := solid * opacity
	if a <= 0.0:
		return
	var mid := angle_of(dir) - PI * 0.5
	var half := deg_to_rad(wide) * 0.5
	if glow:   # (under it all: wider and fainter, outward)
		for i in GLOW_STEPS:
			var k := (i + 1.0) / GLOW_STEPS
			_crescent(r, mid, half, thick + glow_width * 2.0 * k, Color(col, col.a * a * glow_strength * 0.45 * (1.0 - k * 0.8)), glow_width * k / r, false)
	if edge_dark > 0.0 and edge_width > 0.0:
		_crescent(r, mid, half, thick + edge_width, Color(0, 0, 0, edge_dark * a), edge_width * 0.75 / r, false)
	_crescent(r, mid, half, thick, Color(col, col.a * a))


# Thickest in its middle, thin at its ends (all round: a plain ring).
func _crescent(r: float, mid: float, half: float, thick: float, col: Color, more := 0.0, smooth := true) -> void:
	var c := middle()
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


# The ring cracked, knocked outward, gone in a moment.
func _draw_crack(c: Crack) -> void:
	var left := clampf(c.left / maxf(hit_time, 0.01), 0.0, 1.0)
	var big := clampf(c.amount / 40.0, 0.25, 1.0)
	var mid := angle_of(c.dir) - PI * 0.5
	var half := deg_to_rad(16.0 + 14.0 * big)
	var r := radius + 9.0 * big * smoothstep(0.75, 1.0, left)
	var at := middle()
	var line := PackedVector2Array()
	for i in 9:
		line.append(at + Vector2.from_angle(mid + half * (i / 4.0 - 1.0)) * (r + (7.0 if i % 2 == 0 else -7.0) * (0.6 + 0.4 * c.zig[i]) * (1.0 - absf(i / 4.0 - 1.0) * 0.6)))
	var a := minf(left * 2.0, 1.0) * opacity
	var col := Color(AttackColors.LOOK.hit, a)
	var dark := Color(0, 0, 0, 0.6 * a)
	var lines: Array[PackedVector2Array] = [line]
	for k in 3:   # (splinters, outward)
		var from := line[2 + k * 2]
		var way := (from - at).normalized().rotated(c.zig[9 + k] * 0.5)
		lines.append(PackedVector2Array([from, from + way * (8.0 + 12.0 * big)]))
	for l in lines:
		draw_polyline(l, dark, 6.0 if l == line else 4.5, true)
	for l in lines:
		draw_polyline(l, col, 3.0 if l == line else 2.0, true)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## Settings that only do something with a switch on (LabKnobs).
func lab_needs() -> Dictionary:
	var boss := {"boss_mark": [true]}
	var lit := {"glow": [true]}
	return {"boss_opacity": boss, "glow_strength": lit, "glow_width": lit, "warn_opacity": {"warnings": [true]}, "warn_wide": {"warnings": [true]}, "boss_near": boss, "boss_far": boss, "boss_widest": boss, "boss_narrowest": boss, "most_warnings": {"warnings": [true]}, "warn_margin": {"warnings": [true]},
		"shot_marks": {"warnings": [true]}, "shot_time": {"warnings": [true], "shot_marks": [true]}, "hit_time": {"hit_cracks": [true]}}
