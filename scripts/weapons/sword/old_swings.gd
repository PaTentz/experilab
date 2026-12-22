class_name OldSwings
## The two older ways a slash moves (Swing Style classic and snap), kept for the setting: the game's own is lines
## (SwordPath). classic: the original swing, fastest at the start. snap: pulls back a little, then is fastest as it
## crosses the crosshair. SwordPath asks this instead of its own maths when one of them is on; nothing else does.

const CUT_DISTANCE := 1.4   ## metres ahead their cuts cross the crosshair (lines has a setting for it)


static func pose(path: SwordPath, s: SwordSwing, k: float) -> BladePose:
	if path.st.cut_path == BladeStats.CutPath.THROUGH and s.cut() in SwordPath.POSES.through_cuts:
		return _through(path, s, k)
	return _round_pivot(path, s, k)


## classic: fastest at the start, easing out. snap: from pulled back past the start (Coil) to 1, fastest in the
## middle; with Quick Cut it leaves at full speed.
static func eased(path: SwordPath, share: float) -> float:
	if path.st.swing_style == BladeStats.SwingStyle.SNAP and not path.st.quick_cut:
		return lerpf(-path.st.coil, 1.0, share * share * share * (share * (share * 6.0 - 15.0) + 10.0))
	return 1.0 - pow(1.0 - share, 2.2)


static func follow_through(path: SwordPath) -> float:
	return 0.12 if path.st.swing_style == BladeStats.SwingStyle.SNAP else 0.07


## Cut Path pivot: the blade swings round a point by your right shoulder.
static func _round_pivot(path: SwordPath, s: SwordSwing, k: float) -> BladePose:
	var st := path.st
	var p := path.plane(s)
	var a := path.angle(s, k)
	var pivot := SwordPath.POSES.arc_pivot
	if st.swing_style == BladeStats.SwingStyle.SNAP:
		a -= deg_to_rad(st.cross_lead)   # (lie across the view as it crosses the crosshair, not end-on into the screen)
		# The hand is carried across the body and pushed out as it cuts.
		var travel := st.hand_travel * (1.0 + 0.6 * st.speed_swing * s.heat)
		pivot += p.side * travel * (0.5 - clampf(k, -0.2, 1.2)) + p.ahead * 0.07 * sin(PI * clampf(k, 0.0, 1.0))
	var dir := p.ahead * cos(a) + p.side * sin(a)
	var hand := pivot + dir * SwordPath.POSES.arc_hand   # (the fist follows the arc)
	if s.cut() in SwordPath.POSES.trail_cuts:
		dir = _whipped(path, s.cut(), k, p.side, dir)
	return BladePose.new(hand, dir, p.ahead * sin(a) - p.side * cos(a))


## Cut Path through: a cut carried by the hands. The handle travels along the cut from the side it starts on, through
## the middle (as the blade crosses the crosshair), out the far side; the hands bow out in the middle. The blade aims
## from the hands at a point running along the cut line further out (and a little ahead), so it fans through wider than
## the hands go.
static func _through(path: SwordPath, s: SwordSwing, k: float) -> BladePose:
	var st := path.st
	var cut := s.cut()
	var poses := SwordPath.POSES
	var near := st.grip == BladeStats.Grip.NEAR
	var p := path.plane(s)
	var span := st.hand_sweep * (1.0 + 0.3 * st.speed_swing * s.heat)
	var at := (path.before_crosshair(cut) - k) * 2.0   # +0.9 at the start, 0 at the crosshair, about -1.1 at the end
	var bow := sin(PI * clampf(k, 0.0, 1.0))
	# An up-down cut comes down a little right of the crosshair, so the blade reads as a diagonal instead of pointing
	# straight into the screen.
	var right := Vector3(0.13, 0.0, 0.0) * absf(p.side.y)
	var drop := poses.sweep_drop if cut == SwordPath.Cut.SWEEP else 0.0
	var low := st.cut_height + drop   # (the slide sweep runs low, round your feet)
	# (The hands stay higher than the blade on the sweep, or they'd be off the bottom of the screen.)
	var hand := (poses.near_mid if near else poses.through_mid) + right + Vector3(0.0, low - drop * (0.8 if near else 0.5), 0.0) + p.side * span * at + p.ahead * (0.12 * bow - 0.05)
	# Up-down cuts lead less: with the hands right of the crosshair, a tip far ahead below it would turn the blade flat;
	# leading less keeps it a diagonal crossing the crosshair.
	var lead := st.tip_lead * (1.0 - 0.8 * absf(p.side.y))
	var dir := (_through_tip(p.side, at, span, lead, low, hand) - hand).normalized()
	return BladePose.new(hand, _whipped(path, cut, k, p.side, dir), -p.side)


## Where a through cut's blade points at cut position `at` (+ the start side, 0 the crosshair, - past it).
static func _through_tip(side: Vector3, at: float, span: float, lead: float, low: float, hand: Vector3) -> Vector3:
	# The tip runs along the cut line further out. Away from the crosshair it drops to where it sits level with the hands
	# on screen: a tip twice as far out at the same height looks higher (it points up at the horizon), so the blade would
	# stand up instead of lying across.
	var tip := Vector3(0.0, low, SwordPath.POSES.through_tip_depth) + side * (span * 2.2 * at - lead)
	# ...and comes in toward the hands' depth: the blade swings out to the side (a tip still far out lines up with your
	# line of sight and the blade vanishes end-on).
	tip.z = lerpf(tip.z, hand.z - 0.1, minf(absf(at), 1.0) * 0.75)
	var level_y := hand.y * tip.z / minf(hand.z, -0.05)
	tip.y = lerpf(tip.y, minf(tip.y, level_y), minf(absf(at), 1.0) * (1.0 - absf(side.y)))
	return tip


## Trailing hold: the blade trails behind the fist (back, and behind the way it's going), then whips round to `dir`
## just as it reaches the crosshair (Whip).
static func _whipped(path: SwordPath, cut: SwordPath.Cut, k: float, side: Vector3, dir: Vector3) -> Vector3:
	var st := path.st
	if st.hold != BladeStats.Hold.TRAILING or st.whip <= 0.0:
		return dir
	var trail := (side * 0.85 + Vector3(0.0, -0.35, 0.45)).normalized()   # (out low and back, on the side it starts from)
	var w := smoothstep(path.wound_up(), path.before_crosshair(cut) * 0.85, k)
	return trail.slerp(dir, 1.0 - st.whip * (1.0 - w))
