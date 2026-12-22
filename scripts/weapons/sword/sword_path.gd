class_name SwordPath
extends RefCounted
## Where the blade goes: every cut and every hold as pure maths, from the settings (BladeStats) and the poses
## (SwordPoses). It has no clock and changes nothing: give it a slash (SwordSwing: which cut it is, how fast you were,
## which way you flicked) and how far through it is (0..1), it says where the blade is. The Sword owns one; its
## slashes, its hits (SwordHits) and its look (SwordView) read it.
## All in camera space, metres. Each cut is the blade swinging flat through one plane that passes through the crosshair,
## so every cut crosses what you aim at; its tilt is the cut's angle.

## Which cut the blade draws. The numbers are also the places in SwordPoses' lists (cut_side, cut_start, view_kick...).
enum Cut {
	RIGHT,      ## the combo's odd slashes: from the right
	LEFT,       ## ...and its even ones, back across
	FINISHER,   ## the overhead one that ends the combo
	SWEEP,      ## slashing in a slide
	DASH,       ## slashing in a dash
	GRAPPLE,    ## slashing what you hooked
	FLICK,      ## a combo slash steered by a mouse flick
}

const SWEEP_ARC := 220.0         ## degrees the slide sweep goes round you
const HEAVY_ARC := 170.0         ## ...and the dash cut and the grapple strike
const EDGE_AHEAD := Vector3(0.0, 0.25, -1.0)      ## the edge faces what you block
const EDGE_TRAILING := Vector3(0.0, 0.1, -1.0)    ## ...where you go, the blade streaming back
const EDGE_RAISED := Vector3(-1.0, 0.2, 0.0)      ## ...left, the blade held up in front
const EDGE_DRAWN := Vector3(0.0, 0.2, -1.0)       ## ...ahead, the blade drawn back for the dash cut
const EDGE_DIVE := Vector3(0.0, -0.4, -1.0)       ## ...ahead and down, in the dive
const EDGE_GRAPPLE := Vector3(-0.3, 0.6, -0.7)    ## ...where the grapple strike will go

## Every pose and arc the blade uses: data, edit it in the Inspector. (A var, not a const: a const's fields get baked
## into the compiled script, and changes to the file in a running game would never show.)
static var POSES: SwordPoses = preload("res://resources/weapons/sword/sword_poses.tres")

var st: BladeStats                     ## the settings of the blade in your hands
var blade_len := SwordModel.LENGTH     ## hand to tip


## The flat a cut swings in: `ahead` from the pivot to the crosshair (or lower, for the sweep), `side` square to it,
## toward where the blade starts.
class CutPlane:
	var ahead: Vector3
	var side: Vector3

	func _init(ahead_: Vector3, side_: Vector3) -> void:
		ahead = ahead_
		side = side_


# ---------------------------------------------------------------- the cuts

## The blade at `k` of the way through a cut (0..1; a little past 1 = the follow-through).
func pose(s: SwordSwing, k: float) -> BladePose:
	if not lines():
		return OldSwings.pose(self, s, k)
	return _screen_pose(s, k) if on_screen_line(s.cut()) else _line_pose(s, k)


func lines() -> bool:
	return st.swing_style == BladeStats.SwingStyle.LINES


## A slash that follows its line on the screen (Swing Style lines: the combo's cuts, the finisher, a flick-steered one).
func on_screen_line(cut: Cut) -> bool:
	return lines() and cut in [Cut.RIGHT, Cut.LEFT, Cut.FINISHER, Cut.FLICK]


## That line (z = 0): from the middle toward the end it starts at. Clock positions (First / Second Slash Line,
## Finisher Line); a flick snaps to the nearest half hour.
func screen_line(s: SwordSwing) -> Vector3:
	var cut := s.cut()
	var a: float
	if cut == Cut.FLICK:
		a = snappedf(atan2(s.steer.x, s.steer.y), PI / 12.0)
	else:
		a = [st.cut1_line, st.cut2_line, st.finisher_line][clampi(cut, 0, 2)] * PI / 12.0
	return Vector3(sin(a), cos(a), 0.0)


func plane(s: SwordSwing) -> CutPlane:
	var cut := s.cut()
	if on_screen_line(cut):   # through your eye along the screen line: what the tip sweeps through
		return CutPlane.new(Vector3.FORWARD, screen_line(s))
	var poses := POSES
	var height := st.cut_height + (poses.sweep_drop if cut == Cut.SWEEP else 0.0)
	var ahead := (Vector3(0.0, height, -(st.cut_distance if lines() else OldSwings.CUT_DISTANCE)) - poses.arc_pivot).normalized()
	if cut == Cut.FLICK:   # starts opposite the flick, runs along it
		var from := s.steer - ahead * s.steer.dot(ahead)
		return CutPlane.new(ahead, from.normalized() if from.length() > 0.001 else Vector3.RIGHT)
	var tilt := deg_to_rad([st.cut1_angle, st.cut2_angle, st.finisher_angle, poses.sweep_angle, 0.0, poses.grapple_angle][cut])
	var side := Vector3(cos(tilt) * starts_on(cut), sin(tilt), 0.0)
	return CutPlane.new(ahead, (side - ahead * side.dot(ahead)).normalized())


## Which side a cut starts on: 1 = your right, -1 = your left.
func starts_on(cut: Cut) -> float:
	if cut == Cut.DASH and st.hold == BladeStats.Hold.TRAILING:   # (drawn from your right side)
		return 1.0
	return POSES.cut_side[cut]


## How much of a cut comes before the crosshair (0..1).
func before_crosshair(cut: Cut) -> float:
	return POSES.cut_start[cut]


## The blade's angle in the cut's plane at `k` (0 = at the crosshair; it starts positive, on `side`, and falls).
## Faster = a wider cut.
func angle(s: SwordSwing, k: float) -> float:
	var arc := deg_to_rad(_arc(s.cut()))
	if st.swing_style != BladeStats.SwingStyle.CLASSIC:
		arc *= 1.0 + 0.25 * st.speed_swing * s.heat
	var start := before_crosshair(s.cut())
	return lerpf(arc * start, -arc * (1.0 - start), k)


func _arc(cut: Cut) -> float:
	match cut:
		Cut.FINISHER:
			return st.finisher_arc
		Cut.SWEEP:
			return SWEEP_ARC
		Cut.DASH, Cut.GRAPPLE:
			return HEAVY_ARC
	return st.cut_arc


## The same, as it cuts: on a screen line the tip's angle from your eye, else the blade's in its plane. What is
## at a smaller angle hasn't been reached yet.
func reached(s: SwordSwing, k: float) -> float:
	if not on_screen_line(s.cut()):
		return angle(s, k)
	var p := _screen_pose(s, k)
	var tip := p.hand + _held_off() + p.dir * blade_len * st.view_size
	return atan2(tip.dot(screen_line(s)), tip.dot(Vector3.FORWARD))


## How far through its cut the blade is after `share` (0..1) of the time it cuts for.
func eased(share: float) -> float:
	if lines():   # even, or slow-fast-slow (Speed Curve): fastest as it crosses the crosshair
		return lerpf(share, share * share * (3.0 - 2.0 * share), st.speed_curve)
	return OldSwings.eased(self, share)


## Where the wind-up ends (the cut starts there): snap pulls back past the start.
func wound_up() -> float:
	return -st.coil if st.swing_style == BladeStats.SwingStyle.SNAP and not st.quick_cut else 0.0


## How far a cut carries on past its end (added to 1) while the blade slows down.
func follow_through() -> float:
	return st.follow_through if lines() else OldSwings.follow_through(self)


## How the view follows a cut: [pitch, yaw, roll] degrees.
func view_kick(s: SwordSwing) -> Vector3:
	var cut := s.cut()
	if cut == Cut.FLICK:
		return Vector3(-s.steer.y * 2.2, s.steer.x * 1.2, s.steer.x * 2.6)
	var kick := POSES.view_kick[cut]
	if cut == Cut.DASH and st.hold == BladeStats.Hold.TRAILING:   # (it runs the other way)
		kick = Vector3(kick.x, -kick.y, -kick.z)
	return kick


## A slash on its screen line: the tip runs along it, through the crosshair, edge first. It turns round the fist on the
## circle where the blade's reach meets the plane through your eye and that line, so on screen it never leaves the line,
## however the sword is held: In your hands moves the handle (worked in here: SwordView.shown adds it back), not the
## path. The fist slides along the line (Hand Move).
func _screen_pose(s: SwordSwing, k: float) -> BladePose:
	var line := screen_line(s)
	var ahead := Vector3.FORWARD
	var n := line.cross(ahead)
	var off := _held_off()
	var hand := POSES.arc_pivot + line * st.hand_move * (before_crosshair(s.cut()) - clampf(k, -0.2, 1.5))
	var at := Basis(Vector3.BACK, -deg_to_rad(st.view_roll)) * (hand + off)   # (where the handle is drawn)
	var reach := blade_len * st.view_size
	var side := clampf(at.dot(n), -reach * 0.95, reach * 0.95)
	var c := at - n * at.dot(n)
	var r := sqrt(reach * reach - side * side)
	var th := asin(clampf(-c.dot(line) / r, -1.0, 1.0)) + angle(s, k)   # (0 past the asin: over the crosshair)
	var tip := c + (ahead * cos(th) + line * sin(th)) * r
	return BladePose.new(at - off, (tip - at).normalized(), ahead * sin(th) - line * cos(th))


## Swing Style lines, the moves: the blade turns round your fist in one plane, through the cut's line on the screen
## (its angle), edge first all the way; the fist moves along the line (Hand Move).
func _line_pose(s: SwordSwing, k: float) -> BladePose:
	var p := plane(s)
	var a := angle(s, k)
	var dir := p.ahead * cos(a) + p.side * sin(a)
	var pivot := POSES.arc_pivot + p.side * st.hand_move * (before_crosshair(s.cut()) - clampf(k, -0.2, 1.5))
	return BladePose.new(pivot + dir * POSES.arc_hand, dir, p.ahead * sin(a) - p.side * cos(a))   # (the angle falls over the cut: this is the way the edge goes)


## In your hands: how far the whole sword is moved from the pose.
func _held_off() -> Vector3:
	return Vector3(st.view_right, -st.view_down, -st.view_forward)


## The dash cut going through with you. q, 0..1: flat and low across your view; 1..2: the flick.
func dash(q: float) -> BladePose:
	var poses := POSES
	var k := clampf(q, 0.0, 1.0)
	var a := deg_to_rad(lerpf(poses.dash_turn.x, poses.dash_turn.y, k))
	var hand: Vector3 = poses.dash_hand_from.lerp(poses.dash_hand_to, k) + Vector3(0.0, 0.0, -0.1 * sin(PI * k))
	var dir := Vector3(sin(a), poses.dash_rise, -cos(a)).normalized()
	var edge := Vector3(-cos(a), 0.0, -sin(a))
	if q > 1.0:
		var f := 1.0 - pow(2.0 - minf(q, 2.0), 3.0)   # (hard out, then it stands)
		hand = hand.lerp(poses.dash_flick_pos, f)
		dir = dir.slerp(poses.dash_flick_dir.normalized(), f).normalized()
		edge = edge.lerp(Vector3(-0.5, -0.85, 0.0), f)
	var m := Vector3(starts_on(Cut.DASH), 1.0, 1.0)   # (it starts on the side the blade is held)
	return BladePose.new(hand * m, dir * m, edge * m)


# ---------------------------------------------------------------- the holds

## At rest, `carry` = 0 standing .. 1 at speed.
## near: from the corner (trailing: streaming back; raised: rising up the right side). far: out in front.
func rest(carry: float) -> BladePose:
	var p := POSES
	var trailing := st.hold == BladeStats.Hold.TRAILING
	var edge := EDGE_TRAILING if trailing else EDGE_RAISED.lerp(EDGE_TRAILING, carry)
	if st.grip == BladeStats.Grip.NEAR:
		if trailing:   # (the fist low in the corner)
			return _between(p.near_trail_pos, p.near_trail_dir, p.near_carry_pos, p.near_carry_dir, carry, edge)
		return _between(p.near_rest_pos, p.near_rest_dir, p.near_carry_pos, p.near_carry_dir, carry, edge)
	if trailing:
		return _between(p.trail_rest_pos, p.trail_rest_dir, p.trail_carry_pos, p.trail_carry_dir, carry, edge)
	return _between(p.rest_pos, p.rest_dir, p.carry_pos, p.carry_dir, carry, edge)


func _between(pos_a: Vector3, dir_a: Vector3, pos_b: Vector3, dir_b: Vector3, k: float, edge: Vector3) -> BladePose:
	return BladePose.new(pos_a.lerp(pos_b, k), dir_a.normalized().lerp(dir_b.normalized(), k).normalized(), edge)


## Guard pose `i`: up across your view.
func guard(i: int) -> BladePose:
	var hand := POSES.near_guard_pos if st.grip == BladeStats.Grip.NEAR else POSES.guard_pos
	return BladePose.new(hand + POSES.guard_hand[i], POSES.guard_dir[i].normalized(), EDGE_AHEAD)


## Drawn back for a dash cut that waits for the dash to end (left hip raised, right side trailing).
func drawn_back() -> BladePose:
	var trailing := st.hold == BladeStats.Hold.TRAILING
	var hand := POSES.trail_draw_pos if trailing else POSES.draw_pos
	if st.grip == BladeStats.Grip.NEAR:
		hand = POSES.near_draw_pos
	return BladePose.new(hand, POSES.trail_draw_dir if trailing else POSES.draw_dir, EDGE_DRAWN)


## Diving blade first.
func dive() -> BladePose:
	return BladePose.new(POSES.plunge_pos, POSES.plunge_dir, EDGE_DIVE)


## Riding the rope in, the blade cocked over your shoulder for the strike.
func cocked() -> BladePose:
	return BladePose.new(POSES.grapple_pos, POSES.grapple_dir, EDGE_GRAPPLE)
