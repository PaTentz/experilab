class_name SwordView
extends RefCounted
## The sword as you see it in your own view: its model, where it is drawn each frame, and all that follows from that (how
## the view and your body go along with a cut, the sway, the glow and the fire in the blade, the arc it leaves, where your
## hand holds it). Looks only: what the blade does is the Sword's (its slash, its guard); this reads it and draws it once
## a frame. The one thing it tells back: a blade action that comes back to rest is over (Sword.action_over).
## All of it is worked out for the right hand. In your left one the whole Sword is drawn the other way round.

const GUARD_CELLS := 5         ## the guard's glass cells: the guard meter
const VIEW_KICK := 14.0        ## how fast a hit's jolt of the view fades

var pivot: Node3D              ## holds the model (Sword/Pivot)
var model: SwordModel          ## the same one friends see
var pose := Transform3D()      ## where the blade is now, before In your hands (camera space)
var trail: SlashTrail
var spin := GuardSpin.new()    ## Guard Animation: spin
var action: BladeAction        ## the blade action playing (null: none)

var _sword: Sword
var _path: SwordPath
var _plain := Transform3D()         ## `pose` without what is only for the eye: the sway, a hit's jolt, and what Hand Stays In View moved it by...
var _moved := Vector3.ZERO          ## ...that, at the end of the last cut
var _hand_home := Transform3D()     ## your hand's place on the handle (it moves when the hand lets go)
var _drawn := Transform3D()         ## the pose as it's drawn: In your hands on top
var _action_t := 0.0                ## seconds into the action
var _end: BladePose                 ## where the last cut finished (the recovery arcs back from there)
var _on_line := 0.0                 ## 0..1: how far into a slash on its screen line: the hold's turns and the sway fade out so the tip stays on it
var _roll := 0.0                    ## how far a tilted blade is turned on its length right now, so its edge leads
var _motion := HeldMotion.new()     ## the shared motion (the guns have their own)
var _view := Vector3.ZERO           ## the camera's turn with the swing (radians)
var _jolt := Vector3.ZERO           ## ...and its jolt along a hit (degrees), fading
var _dip := 0.0                     ## how far your body sinks into the cut (camera drop, metres)
var _flash := 0.0                   ## the edge flashes (a perfect guard, a riposte)
var _glint := 0.0                   ## something in reach: the edge glints
var _trail_clock := 0.0             ## real time the arc was last drawn


## How the blade should be held this frame, and what goes with it.
class Want:
	var xf := Transform3D()
	var view := Vector3.ZERO   ## how the view goes along (degrees: pitch, yaw, roll)
	var cutting := false       ## the blade leaves its arc
	var recovering := false    ## on its way back to rest after a cut
	var moved := Vector3.ZERO  ## how much of it is Hand Stays In View
	var snappy := false        ## follow the pose tightly (a cut, a blade action, the guard going up)

	func hold(p: BladePose) -> void:
		xf = p.transform()


func _init(sword: Sword) -> void:
	_sword = sword
	_path = sword.path


## Makes the pivot with the model, and the arc, under the Sword (from its _ready).
func build() -> void:
	pivot = Node3D.new()
	pivot.name = "Pivot"
	pivot.visible = false
	_sword.add_child(pivot)
	hold_model()
	trail = SlashTrail.new(_sword)   # (in camera space)
	WeaponModel.draw_in_front(trail.node)   # (with the blade)
	if _sword.player != null:
		_motion.attach(_sword.player)


## The model of the blade in your hands goes under the pivot, in place of another blade's.
func hold_model() -> void:
	var st := _sword.st
	var scene := st.model_scene()
	if model != null:
		if model.scene_file_path == scene.resource_path:
			return
		model.free()
	model = scene.instantiate() as SwordModel
	pivot.add_child(model)
	model.paint(st.blade_color, st.edge_color)
	WeaponModel.mark_view(model)
	_path.blade_len = model.length
	if model.hand != null:
		_hand_home = model.hand.transform


# ---------------------------------------------------------------- what the Sword tells it

## The blade as it is held now (before the first frame: at rest).
func held() -> BladePose:
	return BladePose.new(pose.origin, pose.basis.y) if _placed() else BladePose.new(SwordPath.POSES.rest_pos, SwordPath.POSES.rest_dir)


## ...and without the sway, a hit's jolt and Hand Stays In View: what a slash's timing goes by (Far Windup).
func held_plain() -> BladePose:
	return BladePose.new(_plain.origin, _plain.basis.y) if _placed() else held()


func _placed() -> bool:
	return pose != Transform3D()


## Play a blade action over whatever it is doing.
func play(a: BladeAction) -> void:
	a.hold_from(pose.basis if _placed() else BladePose.edge_on(held().dir, SwordPath.EDGE_AHEAD))
	if action != null and action.parries and _action_t == 0.0:   # (two hits in one picture: the parry before this one hasn't been seen yet)
		a.parries = true
	action = a
	_action_t = 0.0
	trail.start()
	if not _sword.dives():
		_sword.net_event.emit("knock", a.told() + [_sword.guard.up])   # (friends see his blade go the same way)


func stop_action() -> void:
	action = null


## It's in your other hand: the arc of the last cut goes (it hung in this one), and your view settles from where it is.
func changed_sides() -> void:
	stop_action()
	trail.wipe()
	_view = _sword.sided_turn(_sword.player.camera.swing_view)
	_jolt = Vector3.ZERO


## How the blade is held now in the action that plays (null: none).
func action_pose() -> BladePose:
	return action.held_at(_action_t) if action != null else null


## The same sword somewhere else shines and burns as yours does now: the one in his hand in third person (ThirdPersonBody).
func shine_on(m: SwordModel) -> void:
	_glow(m, _sword.glow_color().lerp(Color.WHITE, maxf(_flash, _glint * 0.35)))
	_burn(m, _sword.heat())


## The slash stopped short: the way back to rest starts where the blade is.
func leave_from_here() -> void:
	_end = held()


## A hit jolts the view along the cut (degrees: pitch, yaw, roll).
func jolt(by: Vector3) -> void:
	_jolt += by


## The edge flashes white.
func flash() -> void:
	_flash = 1.0


## A spot this far along the blade as it is drawn (0 = the hand, 1 = the tip), in camera space.
func along_blade(share: float) -> Vector3:
	return _sword.sided(_drawn.origin + _drawn.basis.y * _path.blade_len * share)


## Where your hand holds it (your arm: PlayerBody; null: the model doesn't say).
func hand() -> HandHold:
	return model.hand


# ---------------------------------------------------------------- every frame

func draw(delta: float) -> void:
	var paused := _sword.get_tree().paused   # (the Lab open: the pose is drawn as it is now, no time passes)
	if paused:
		delta = 0.0
	_flash = maxf(_flash - delta * 3.0, 0.0)
	pivot.visible = _sword.in_hand()
	if not pivot.visible:
		_put_away()
		return
	_sword.transform = MirroredMesh.MIRROR if _sword.in_left() else Transform3D.IDENTITY
	var st := _sword.st
	var swing := _sword.swing
	var want := _wanted(delta)
	if st.guard_look == BladeStats.GuardLook.SPIN:
		_spin_guard(want, delta)
	_turn_view(want, delta)
	_sink(delta)
	var on_line := swing.on() and not swing.held_back() and _path.on_screen_line(swing.cut())
	# (Switching: it drops out of view and the next comes up, like a gun.)
	want.xf.origin += Vector3(0.0, -0.45, 0.1) * _sword.player.arsenal.swap_pose_of(_sword)
	var k := 1.0 if paused else _pull(want, on_line, delta)
	_plain = _nearer(_plain, want.xf.translated(-want.moved), k)
	_sway(want, on_line, delta)
	_follow(want, k, on_line, delta)
	_glint = move_toward(_glint, 1.0 if _sword.in_reach else 0.0, delta * (14.0 if _sword.in_reach else 6.0))
	var col := _sword.glow_color().lerp(Color.WHITE, maxf(_flash, _glint * 0.35))
	_glow(model, col)
	_burn(model, _sword.heat())
	_draw_trail(want.cutting and not paused, col, delta)   # (paused in the middle of a cut: no more points in the same place)
	_place_hand()
	if _sword.player.arsenal.paired() and _sword.player.gun.scoped():   # (through the other hand's scope it would fill the lens)
		pivot.visible = false


## Out of your hands: nothing of it is left on the screen, and it comes back up fresh.
func _put_away() -> void:
	trail.wipe()
	action = null
	spin.stop(false)
	_motion.reset()
	_view = Vector3.ZERO
	_jolt = Vector3.ZERO
	_glint = 0.0
	_dip = 0.0
	if _sword.player.camera != null:
		_sword.player.camera.swing_view = Vector3.ZERO
		_sword.player.camera.swing_dip = 0.0


# ---------------------------------------------------------------- where the blade should be

func _wanted(delta: float) -> Want:
	var rest := _path.rest(_carry())
	var want := Want.new()
	want.hold(rest)
	if _sword.swing.on():
		_want_slash(want)
	elif action != null:
		_want_action(want, delta)
	elif _sword.swing.diving:
		want.hold(_path.dive())
		want.view = Vector3(-1.5, 0.0, 0.0)
	elif _sword.waiting_to_strike():
		want.hold(_path.cocked())
		want.view = Vector3(0.8, 0.4, -1.2)
	elif _sword.guard.up:
		want.hold(_sword.guard.pose())
		want.snappy = _sword.guard.time < 0.12   # (snaps up to meet it)
	elif _sword.since_end < _sword.st.recover_time and _end != null:
		_want_recovery(want, rest, delta)
	return want


## 0..1: how far the rest pose has gone into the low carry, by your speed.
func _carry() -> float:
	var p := _sword.player
	return smoothstep(p.run_speed * 0.95, p.run_speed * 1.7, p.get_horizontal_speed()) if _sword.st.carry_pose else 0.0


func _want_slash(want: Want) -> void:
	var swing := _sword.swing
	var kick := _path.view_kick(swing)
	var from := swing.cuts_from()
	want.snappy = true
	_moved = Vector3.ZERO
	if swing.goes_through():   # dash cut: the blade goes through with you, then flicks
		var q := swing.dash.place()
		_end = _path.dash(q)
		want.hold(_end)
		want.cutting = q < 1.95 and (q > 0.0 or not swing.dash.drawn)
		want.view = kick * (lerpf(-0.35, 0.6, q) if q <= 1.0 else 1.0)
	elif swing.held_back():   # dash cut: drawn back at the hip while you dash through
		want.hold(_path.drawn_back())
		want.view = -kick * 0.35
	elif swing.time < from:   # wind up from wherever the blade is (rest, or the end of the last cut)
		var k := smoothstep(0.0, 1.0, clampf(swing.time / maxf(from, 0.001), 0.0, 1.0))
		var start := _path.pose(swing, _path.wound_up())
		var dir := swing.from.dir.normalized()
		var travel := start.point(_path.blade_len) - (swing.from.hand + dir * _path.blade_len)
		want.hold(BladePose.new(swing.from.hand.lerp(start.hand, k), dir.lerp(start.dir, k), travel))
		want.view = -kick * 0.25   # (a hint of the wind-up the other way)
		want.cutting = swing.windup > 0.015 and not _path.lines()   # (travelling far and fast to the start: smeared. lines: no streak the wrong way before the cut)
	else:   # the cut (fast, easing out), then a little follow-through
		var till := swing.cuts_till()
		var k := swing.along()
		if swing.time > till:
			k = 1.0 + _path.follow_through() * sin(clampf((swing.time - till) / maxf(swing.length - till, 0.001), 0.0, 1.0) * PI * 0.5)
		_end = _path.pose(swing, k)
		if _path.lines():
			var kept := _in_view(_end.hand, smoothstep(lerpf(from, till, 0.5), till + 0.04, swing.time))
			_moved = kept - _end.hand
			_end.hand = kept
			want.moved = _moved
		want.hold(_end)
		want.cutting = swing.time <= till + 0.03
		if swing.time <= till + 0.04:
			want.view = kick


## Where the hand is, kept inside the picture by Hand Stays In View (`k` 0..1: how much of that so far).
func _in_view(at: Vector3, k: float) -> Vector3:
	var st := _sword.st
	if st.hand_stays_in_view >= 1.0 or k <= 0.0:
		return at
	var cam := _sword.player.camera
	var moved := Vector3(st.view_right, -st.view_down, -st.view_forward)
	var rolled := Basis() if _path.on_screen_line(_sword.swing.cut()) else Basis(Vector3.BACK, -deg_to_rad(st.view_roll))   # (as shown() turns it)
	var p := rolled * (at + moved)
	p.z = minf(p.z, -HAND_AHEAD)
	var tall := tan(deg_to_rad(cam.fov) * 0.5) * -p.z * st.hand_stays_in_view
	var screen := cam.get_viewport().get_visible_rect().size
	var wide := tall * screen.x / maxf(screen.y, 1.0)
	p.x = clampf(p.x, -wide * ACROSS.x, wide)
	var over := smoothstep(0.0, 1.0, -p.x / maxf(wide * ACROSS.x, 0.001))   # (reaching over to your left)
	p.y = clampf(p.y, -tall, tall * lerpf(1.0, ACROSS.y, over))
	return at.lerp(rolled.inverse() * p - moved, k)

const HAND_AHEAD := 0.42   ## metres in front of your eyes at least
const ACROSS := Vector2(0.62, 0.0)   ## on your left it ends that much nearer the middle, and that high at most: the arm that comes after it goes down out of the picture, not up it over your health


func _want_action(want: Want, delta: float) -> void:
	_action_t += delta
	var a := action
	var length := a.length()
	var now := a.pose(_action_t)
	var soon := a.pose(_action_t + 0.02)
	var moved := (soon.origin + soon.basis.y * _path.blade_len) - (now.origin + now.basis.y * _path.blade_len)
	want.xf = now
	want.snappy = true
	want.view = a.kick * clampf(1.0 - _action_t / maxf(length, 0.01), 0.0, 1.0)
	want.cutting = a.trails and moved.length() > 0.02
	if _action_t >= length:
		action = null
		if a.recovers:
			_end = BladePose.new(now.origin, now.basis.y)
			_moved = Vector3.ZERO
			_sword.action_over()


## Back to rest along a bowed arc, the blade turning up through vertical: not a straight slide. Or down out of view,
## the blade hanging, then back up into rest (Recover Under): no reverse sweep across the screen.
func _want_recovery(want: Want, rest: BladePose, delta: float) -> void:
	var poses := SwordPath.POSES
	var trailing := _sword.st.hold == BladeStats.Hold.TRAILING
	var time := _sword.st.recover_time
	var since := _sword.since_end
	var t := smoothstep(0.0, 1.0, since / maxf(time, 0.001))
	var mid := (_end.hand + rest.hand) * 0.5 + (poses.trail_recover_lift if trailing else poses.recover_lift)
	var up := poses.trail_recover_dir if trailing else poses.recover_dir
	if _sword.st.recover_under:
		mid = Vector3((_end.hand.x + rest.hand.x) * 0.5, poses.under_height, poses.under_depth)
		up = poses.under_dir
	var dir := _bezier(_end.dir, up, rest.dir, t).normalized()
	# (It stays as it is in the fist; what its edge still has to turn, it turns evenly on the way up.)
	var turned := BladePose.pointed(_plain.basis, dir)   # (without the sway: with it, it would add up from frame to frame)
	if t > 0.35:
		var off := turned.x.signed_angle_to(BladePose.pointed(want.xf.basis, dir).x, dir)
		turned = Basis(dir, off * clampf(delta / maxf(time - since, delta + 0.0001), 0.0, 1.0)) * turned
	want.xf = Transform3D(turned, _bezier(_end.hand, mid, rest.hand, t))
	want.moved = _moved * (1.0 - t)
	want.recovering = true


func _bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u + b * 2.0 * u * t + c * t * t


## Guard Animation, spin: the blade on its way round to the guard and back (GuardSpin).
func _spin_guard(want: Want, delta: float) -> void:
	var guard := _sword.guard
	if _sword.swing.on() or action != null or _sword.swing.diving or _sword.waiting_to_strike():   # a hit on the guard, a slash: whoever has the blade now has it at once
		if spin.turning():
			spin.stop(guard.up or _sword.swing.on() or spin.to_normal)
		if guard.broken() and spin.normal and action != null and _action_t > 0.1:   # (knocked aside, out of view: he takes it back the usual way)
			spin.stop(false)
	elif want.recovering:   # after a slash out of the guard: he takes it back the usual way while it's down out of view
		if spin.normal and _sword.since_end > _sword.st.recover_time * 0.5:
			spin.stop(false)
	else:
		if guard.up != spin.to_normal:
			spin.start(pose if _placed() else want.xf, want.xf, guard.up, _sword.st.guard_spin_time)
		want.xf = spin.pose(want.xf, delta)
	want.snappy = want.snappy or spin.turning()


# ---------------------------------------------------------------- the view, your body, the sway

## The view follows a cut a little (eases in fast, settles slower); a hit jolts it along the cut: in hard, out fast (it
## holds through the freeze).
func _turn_view(want: Want, delta: float) -> void:
	var st := _sword.st
	var wide := 0.6 * st.speed_swing * _sword.swing.heat if st.swing_style != BladeStats.SwingStyle.CLASSIC else 0.0
	var to := want.view * deg_to_rad(1.0) * st.swing_camera * (0.8 + 0.5 * _sword.heat() + wide)
	_view = _view.lerp(to, 1.0 - exp(-(35.0 if to != Vector3.ZERO else 9.0) * delta))
	_jolt *= exp(-VIEW_KICK * delta)
	if _jolt.length() < 0.01:
		_jolt = Vector3.ZERO
	_sword.player.camera.swing_view = _sword.sided_turn(_view + _jolt * deg_to_rad(1.0))


## Your body sinks into the cut (in fast as the blade comes through, back up slower).
func _sink(delta: float) -> void:
	var swing := _sword.swing
	var to := 0.0
	if swing.on() and not swing.held_back() and swing.time <= swing.cuts_till() + 0.05:
		to = _sword.st.body_dip * (1.0 + 0.5 * swing.heat)
	_dip = lerpf(_dip, to, 1.0 - exp(-(28.0 if to > _dip else 7.0) * delta))
	_sword.player.camera.swing_dip = _dip


## The shared motion (look, steps, breathing, jolts) with the sword's settings (the blade's own weight: medium).
func _sway(want: Want, on_line: bool, delta: float) -> void:
	var st := _sword.st
	_motion.enabled = st.sway
	_motion.look_lag = st.look_lag
	_motion.move_lean = st.move_lean
	_motion.spring = st.sway_spring
	_motion.bounce = st.sway_bounce
	_motion.steps = st.step_bob
	_motion.breathing = st.breathing
	_motion.jolts = st.jolts
	_motion.hit_jolts = st.hit_jolts
	_motion.hit_lifts = 0.45
	_motion.tick(delta)
	if not st.sway:
		return
	var much := 1.0
	if want.snappy:
		much = 0.0 if on_line else st.sway_in_cut   # (a slash on its line stays on the line)
	want.xf.basis = Basis.from_euler(_sword.sided_turn(_motion.turn) * much) * want.xf.basis
	want.xf.origin += _sword.sided(_motion.offset) * much


# ---------------------------------------------------------------- where it is drawn

## How much of the way to the wanted pose the blade goes this frame (0..1).
func _pull(want: Want, on_line: bool, delta: float) -> float:
	if on_line and _sword.swing.time >= _sword.swing.cuts_from():   # on its line: exactly on its path, no easing behind it
		return 1.0
	var speed := 16.0
	if want.snappy:
		speed = 70.0 if _sword.st.swing_style == BladeStats.SwingStyle.CLASSIC else 130.0
	elif want.recovering:
		speed = 40.0
	return 1.0 - exp(-speed * delta)


func _nearer(from: Transform3D, to: Transform3D, k: float) -> Transform3D:
	if from == Transform3D():   # (not placed yet)
		return to
	return Transform3D(from.basis.slerp(to.basis.orthonormalized(), k).orthonormalized(), from.origin.lerp(to.origin, k))


func _follow(want: Want, k: float, on_line: bool, delta: float) -> void:
	var was := pose
	pose = _nearer(pose, want.xf, k)
	_on_line = lerpf(_on_line, 1.0 if on_line else 0.0, k)
	_drawn = shown(pose, _edge_roll(was, pose, delta), _on_line)
	pivot.transform = _drawn


## A pose as it's drawn: the grip turns the blade in your fist (flipped, tilt), then the whole sword moves, turns round
## the middle of the screen and grows (In your hands). Camera space.
## roll: how far the blade is turned on its own length (so a tilted blade's edge still leads: _edge_roll).
## on_line: 0..1, how far into a slash on its screen line: there the grip's turns and View Roll fade out (Blade Turn
## stays: it spins the blade on its length and moves no tip); the handle still moves.
func shown(xf: Transform3D, roll := 0.0, on_line := 0.0) -> Transform3D:
	var st := _sword.st
	var grip := _grip()
	if on_line > 0.0:
		grip = Basis().slerp(grip, 1.0 - on_line)
	var b := xf.basis * grip * _blade_turn()
	if roll != 0.0:
		b = Basis(b.y.normalized(), roll) * b
	var out := Transform3D(b, xf.origin + Vector3(st.view_right, -st.view_down, -st.view_forward))
	if st.view_roll != 0.0 and on_line < 1.0:
		out = Transform3D(Basis(Vector3.BACK, -deg_to_rad(st.view_roll) * (1.0 - on_line)), Vector3.ZERO) * out
	if st.view_size != 1.0:
		out.basis = out.basis.scaled_local(Vector3.ONE * st.view_size)
	return out


## How the blade sits in your fist (Flip The Sword, Grip Tilt, Grip Lean), in the pose's own space.
func _grip() -> Basis:
	var st := _sword.st
	var grip := Basis()
	if st.reverse_grip:   # the blade out of the bottom of the fist: flipped round the edge's line, so the edge still leads
		grip = Basis(Vector3.RIGHT, PI)
	if st.grip_tilt != 0.0:
		grip = grip * Basis(Vector3.BACK, -deg_to_rad(st.grip_tilt))
	if st.grip_lean != 0.0:   # toward you / away, round the edge's line
		grip = grip * Basis(Vector3.RIGHT, deg_to_rad(st.grip_lean))
	return grip


## Blade Turn: the blade spun on its own length.
func _blade_turn() -> Basis:
	return Basis(Vector3.UP, deg_to_rad(_sword.st.blade_turn)) if _sword.st.blade_turn != 0.0 else Basis()


## A tilted blade (Grip Tilt) sweeps at a slant to the pose its cut was made for, so its edge could trail: while it moves
## fast, it turns on its own length until the edge faces the way it goes.
func _edge_roll(prev: Transform3D, now: Transform3D, delta: float) -> float:
	if _sword.st.grip_tilt == 0.0 or _on_line > 0.5 or delta <= 0.0 or prev == Transform3D():   # (on a slash's line the tilt is faded out: nothing to turn)
		_roll = lerp_angle(_roll, 0.0, 1.0 - exp(-20.0 * delta)) if delta > 0.0 else _roll
		return _roll
	var g := _grip() * _blade_turn()
	var r := g * Vector3(0.0, _path.blade_len * 0.7, 0.0)
	var v := (now * r - prev * r) / delta
	var b := now.basis * g
	var y := b.y.normalized()
	var across := v - y * v.dot(y)
	var to := 0.0
	if across.length() > 1.5:
		var x := (Basis(y, _roll) * b).x.normalized()
		to = _roll + x.signed_angle_to(across.normalized(), y)
	_roll = lerp_angle(_roll, to, 1.0 - exp(-45.0 * delta))
	return _roll


## Your hand on the handle: where it is, how it's held (Hand Grip; Guard Animation spin lets go of it on the way).
func _place_hand() -> void:
	var holds := model.hand
	if holds == null:
		return
	var st := _sword.st
	var reverse := st.hand_grip == BladeStats.HandGrip.REVERSE
	if st.guard_look == BladeStats.GuardLook.SPIN:
		holds.reverse = false
		holds.transform = spin.hand(_hand_home, pivot.transform, reverse)
		holds.pose = &"open" if spin.loose() else &"round"
		return
	holds.reverse = reverse
	if holds.transform != _hand_home:   # (switched back)
		holds.transform = _hand_home
		holds.pose = &"round"


# ---------------------------------------------------------------- its glow, its fire, its arc

## The edge: cyan at running speed, heating to orange as your speed climbs; it flashes white. Something in cutting reach:
## it glints (bright, a touch whiter), so you know a slash lands.
func _glow(m: SwordModel, col: Color) -> void:
	m.edge.albedo_color = col
	m.edge.emission = col
	m.edge.emission_energy_multiplier = 0.8 + _sword.heat() * 2.5 + _sword.top_heat() * 2.0 + _flash * 3.0 + _glint * 2.0 + (1.0 if _sword.guard.perfect() else 0.0)


## The fire in the blade: smoulders while you're slow (Fire Rest), burns full at dash speed and flares at top speed and
## on a hit; the guard's cells go dark as the guard meter empties.
func _burn(sword: SwordModel, heat: float) -> void:
	var life := lerpf(_sword.st.fire_rest, 1.0, heat)
	var flare := maxf(_sword.top_heat(), maxf(_flash, _glint * 0.4))
	for f in sword.fires:
		f.set_instance_shader_parameter(&"life", life)
		f.set_instance_shader_parameter(&"heat", flare)
	for m in sword.iron:
		m.set_instance_shader_parameter(&"inner_light", _sword.st.fire_light * (life + flare * 1.5))
	if sword.cells != null:
		sword.cells.set_instance_shader_parameter(&"dark_count", float(GUARD_CELLS - ceili(_sword.guard.left() * GUARD_CELLS - 0.001)))
		sword.cells.set_instance_shader_parameter(&"heat", 1.0 if _sword.guard.perfect() else 0.0)


## The arc the blade leaves: longer the faster you go, a thin line for a dash cut (you have to see past it).
func _draw_trail(cutting: bool, col: Color, delta: float) -> void:
	var st := _sword.st
	var real := clampf(Fx.now() - _trail_clock, 0.0, 0.1)
	_trail_clock = Fx.now()
	if _sword.swing.gave_cut_freeze and Fx.freeze_left() > 0.0:   # (frozen on a cut: out of the way at once, what you cut is behind it)
		delta = maxf(delta, real * 4.0)
	var fast := st.speed_trail * _sword.heat()
	var life := st.trail_time * (1.0 + fast)
	trail.grow_old(delta, life)
	if st.trail and cutting:
		trail.add(_drawn, _path.blade_len, 0.8 if trail.thin else lerpf(0.3, 0.12, clampf(fast, 0.0, 1.0)))
	trail.node.transparency = 1.0 - Fx.slash_opacity * Fx.effects_opacity
	trail.draw(life, st.hot_color if trail.thin else col, 0.75 if _sword.swing.power < 1.5 else 0.9, 0.2 if trail.thin else 0.55)
