class_name SwordGuard
extends RefCounted
## Guarding with the sword: when it is up, what it stops (shots in front, body hits in front), the guard meter that runs
## down with it and breaks, and the PERFECT guard: raised just as it lands, no damage, the shot flies back, and the next
## slash is a riposte. The Sword owns one, ticks it and gives it the hits on you (guard_hit); the signals others listen
## to (deflected, blocked, block_landed, guard_raised, guard_broken) are the Sword's.

const CLOSE := 0.8              ## metres: a shot this near counts as in front, whatever its side
const TREMBLES_BELOW := 0.35    ## the meter left (0..1) under which the blade trembles
const BLOCKED_SPEED := 0.7      ## a plainly blocked shot leaves this much slower than a perfectly guarded one (x Deflect Speed)
const HIT_BACK_WAIT := 3        ## physics ticks before a perfect guard cuts the one whose blow it met: it has opened by then

var up := false
var time := 0.0                 ## seconds it has been up
var meter := 100.0              ## what it can still stop (Guard Meter when full)
var riposte_ready := false      ## the next slash is a riposte

var _sword: Sword
var _fresh := false             ## it can still be perfect (one per raise, and not right after the last)
var _lowered := 99.0            ## seconds since it came down
var _broken_left := 0.0         ## seconds left of a broken guard
var _riposte_left := 0.0
var _pose := 0                  ## which guard pose the blade is in (SwordPoses.guard_hand / guard_dir): it changes with every block
var _strain_clock := 0.0        ## for the blade's tremble when the meter is low


func _init(sword: Sword) -> void:
	_sword = sword


# ---------------------------------------------------------------- up and down

## Every physics tick: the clocks, the meter coming back while it's down, a broken guard counting down.
func tick(delta: float) -> void:
	_riposte_left -= delta
	if _riposte_left <= 0.0:
		riposte_ready = false
	_lowered += delta
	_strain_clock += delta
	if broken():
		_broken_left -= delta
		return
	var full := _sword.st.guard_meter
	meter = minf(meter, full)
	if not up and _lowered >= _sword.st.guard_refill_delay:
		meter = minf(meter + _sword.st.guard_refill * delta, full)


## Up or down, as you want it now; while it's up it meets the shots that reach it.
func hold(want: bool, delta: float) -> void:
	if want and not up:
		up = true
		time = 0.0
		_pose = 0   # (a fresh guard comes up the usual way; each block then moves it)
		_fresh = _lowered >= _sword.st.guard_rearm
		_sword.guard_raised.emit()
	elif not want:
		lower()
	if up:
		time += delta
		_meet_shots()


func lower() -> void:
	if up:
		up = false
		_lowered = 0.0


## In the first moments of a fresh guard.
func perfect() -> bool:
	return up and _fresh and time <= _sword.st.guard_perfect_window


## Knocked aside: no guard and no slash for a moment (Guard Break Time).
func broken() -> bool:
	return _broken_left > 0.0


## Seconds left of that.
func broken_left() -> float:
	return maxf(_broken_left, 0.0)


## How full the meter is (0..1).
func left() -> float:
	return clampf(meter / maxf(_sword.st.guard_meter, 0.01), 0.0, 1.0)


## Back to a full, unbroken guard with no riposte waiting (you came back: respawn).
func reset() -> void:
	meter = _sword.st.guard_meter
	_broken_left = 0.0
	_pose = 0
	_riposte_left = 0.0
	riposte_ready = false


## The riposte a slash starting now carries (it's used up).
func take_riposte() -> bool:
	var was := riposte_ready
	riposte_ready = false
	return was


## Where the blade is held in its current guard pose. Low on the meter it trembles (more the emptier it is).
func pose() -> BladePose:
	var p := _sword.path.guard(_pose)
	var strain := clampf(1.0 - left() / TREMBLES_BELOW, 0.0, 1.0)
	if strain > 0.0:
		p.hand += Vector3(sin(_strain_clock * 53.0), cos(_strain_clock * 47.0), 0.0) * 0.005 * strain
	return p


# ---------------------------------------------------------------- what it stops

## A body hit is about to land (Player.receive_hit asks): returns the damage left after the guard. It reads the hit's
## flags: an unblockable one (a grab, the floor) goes straight through, an unparryable one is only ever blocked, never
## perfect-guarded.
func guard_hit(hit: HitInfo) -> float:
	var st := _sword.st
	var from_dir := hit.from_dir
	if not up or not hit.can_block():
		return hit.amount
	if from_dir.length() > 0.01 and not covers(-from_dir):
		return hit.amount   # from behind / the side: the guard faces the other way
	if perfect() and hit.can_parry():
		_perfect_hit(hit)
		return 0.0
	var stop := hit.amount * clampf(st.guard_block, 0.0, 1.0)
	if stop >= meter:   # it breaks: the guard stops what it had left, the rest gets through
		var through := hit.amount - meter
		_tell_blocked(false)
		_break()
		return through
	meter -= stop
	_sword.player.camera.add_trauma(0.2 if hit.amount < st.guard_heavy else 0.35)
	_knock(stop, -from_dir)
	_tell_blocked(false)
	_sword.block_landed.emit(_kind_of(hit), left())
	return hit.amount - stop


func _perfect_hit(hit: HitInfo) -> void:
	var slash := _sword.st.cut_damage(_sword.power(), 1.0)
	hit.parried = true
	if _sword.st.perfect_shot_slash:   # (a shot that got all the way to you: it goes back with this)
		hit.slash_damage = slash
	if _sword.st.perfect_blow_slash and hit.has("melee") and hit.by is Fighter:
		_hit_back.call_deferred(hit.by, slash)   # (not from inside its own swing)
	_perfect()
	_tell_blocked(true)


func _tell_blocked(as_perfect: bool) -> void:
	_sword.blocked.emit(as_perfect)
	_sword.tell_blocked(_sword.def(), &"guard", as_perfect)


func _meet_shots() -> void:
	var st := _sword.st
	var player := _sword.player
	var eye := player.camera.global_position
	var fwd := -player.camera.global_basis.z
	var is_perfect := perfect()
	var met := 0
	var sent := 0           ## (sent back by a perfect guard: a shot that can't be parried is blocked instead)
	var biggest := 0.0      ## the biggest one it stopped (how hard the blade kicks)
	var last_from := Vector3.ZERO   ## from you to the last one (the blade turns to it)
	var broke := false
	for shot in Projectile.hostile(_sword.get_tree(), eye, st.guard_reach):
		if not shot.blockable():
			continue
		var to := shot.nearest(eye) - eye
		if not (to.length() < CLOSE or covers(to)):
			continue
		last_from = shot.global_position - eye
		if is_perfect and shot.parryable():
			_send_back(shot, fwd)
			sent += 1
		else:   # (a shot that can't be parried is only ever blocked: it stops on the blade)
			var stop := shot.damage_to_you() * clampf(st.guard_block, 0.0, 1.0)
			if stop >= meter:   # this one breaks the guard: it (and the rest) get through
				_break()
				broke = true
				break
			meter -= stop
			biggest = maxf(biggest, stop)
			if shot.parryable():
				shot.parry(fwd, st.deflect_speed_mult * BLOCKED_SPEED, st.deflect_damage_mult, player)
			else:
				shot.absorb()
		met += 1
	if met == 0:
		return
	if sent > 0:
		_perfect()
	elif not broke:   # (a break plays its own knock-away)
		player.camera.add_trauma(0.12)
		_knock(biggest, last_from)
		_sword.block_landed.emit("heavy" if biggest >= st.guard_heavy * st.guard_block else "shot", left())
	_sword.deflected.emit(met, sent > 0)
	_sword.tell_blocked(_sword.def(), &"guard", sent > 0)


## A shot that met a perfect guard flies back at who you aim at.
func _send_back(shot: Projectile, fwd: Vector3) -> void:
	var st := _sword.st
	shot.parry(_sword.aimed(shot.global_position, fwd), st.deflect_speed_mult, st.perfect_damage_mult, _sword.player)
	shot.sent_well = true
	if st.perfect_shot_slash:
		shot.slash_damage = st.cut_damage(_sword.power(), 1.0)


## What comes from there (from you toward it) is in front of the guard: Guard Width round where you look. (In third person the ring marks what isn't: ThreatRing.)
func covers(to_it: Vector3) -> bool:
	var fwd := -_sword.player.camera.global_basis.z
	var a := Vector3(to_it.x, 0.0, to_it.z)
	var b := Vector3(fwd.x, 0.0, fwd.z)
	if a.length() < 0.01 or b.length() < 0.01:
		return true   # straight above / below: the blade covers it
	return a.normalized().dot(b.normalized()) >= Combat.cone(_sword.st.guard_width)


## What a block sounds and kicks like: a blade or fist ("cut"), something big ("heavy"), else a shot.
func _kind_of(hit: HitInfo) -> String:
	if hit.has("melee"):
		return "cut"
	return "heavy" if hit.amount >= _sword.st.guard_heavy else "shot"


# ---------------------------------------------------------------- what happens to the blade and to whoever hit it

func _perfect() -> void:
	var st := _sword.st
	var player := _sword.player
	_fresh = false   # one perfect per raise
	riposte_ready = true
	_riposte_left = st.riposte_window
	player.healing.give(st.perfect_heal, "parry")
	meter = minf(meter + st.perfect_refill, st.guard_meter)
	var ahead := -player.camera.global_basis.z
	player.fight_feel.parried(player.camera.global_position + ahead * 1.5, ahead)
	_sword.view.flash()
	_sword.view.play(_flick())


## The perfect guard's flick: the fist drives into the hit, the tip kicks up (sending it back), then it settles into the
## guard. The edge faces the hit all along.
func _flick() -> BladeAction:
	var poses := SwordPath.POSES
	var a := BladeAction.new(poses.flick_kick, true)
	a.parries = true
	var at_guard := pose()
	var now := _sword.view.held()
	if _sword.st.guard_look == BladeStats.GuardLook.SPIN:   # (still on its way round: it goes on from where it is, clockwise)
		a.key_pose(0.0, now)
		var round_left := GuardSpin.way_round(now.dir, poses.flick_dir)
		if round_left > 1.6 and round_left < TAU - 0.6:
			a.key(0.025, now.hand.lerp(poses.flick_pos, 0.5), now.dir.rotated(Vector3.BACK, -round_left * 0.5))
	else:
		a.key_pose(0.0, at_guard)
	a.key(poses.flick_times.x, poses.flick_pos, poses.flick_dir)
	a.key(poses.flick_times.y, poses.flick_pos, poses.flick_dir)
	return a.key_pose(poses.flick_times.z, at_guard)


## A plain block: the hit knocks the blade back toward you (harder for a bigger hit, away from where it came from), and
## it comes back up in a new guard pose, turned to meet that side.
## stopped: the damage the guard took; toward: from you toward the hit (zero: straight ahead).
func _knock(stopped: float, toward: Vector3) -> void:
	var was := pose()
	_pose = _next_pose(toward)
	var force := clampf(stopped / 20.0, 0.35, 1.6)
	var side := 0.0
	if toward.length() > 0.01:
		side = clampf(_seen(toward).x, -1.0, 1.0)
	var a := BladeAction.new(Vector3(1.4, side * 0.6, 0.9) * force)
	a.key_pose(0.0, was)
	a.key(0.04, was.hand + Vector3(-side * 0.04, 0.04, 0.07) * force, (was.dir + Vector3(0.0, 0.3, 0.2) * force).normalized())
	a.key_pose(0.1 + 0.06 * force, pose())
	_sword.view.play(a)


## A new pose for the next block: one that faces the hit, never the one the blade is in.
func _next_pose(toward: Vector3) -> int:
	var poses := SwordPath.POSES
	var pick: Array = range(poses.guard_dir.size())
	if toward.length() > 0.01:
		var v := _seen(toward)
		if v.y > 0.35:
			pick = poses.poses_above
		elif v.y < -0.3:
			pick = poses.poses_below
		elif v.x > 0.3:
			pick = poses.poses_right
		elif v.x < -0.3:
			pick = poses.poses_left
	var other := func(i: int) -> bool: return i != _pose
	pick = pick.filter(other)
	if pick.is_empty():
		pick = range(poses.guard_dir.size()).filter(other)
	return pick.pick_random()


## The way to what hit it, across your view as the blade's poses have it (the other way round in your left hand).
func _seen(toward: Vector3) -> Vector3:
	return _sword.sided(_sword.player.camera.global_basis.inverse() * toward.normalized())


## The meter ran out: the blade is knocked out wide and low, no guard or slash for a moment.
func _break() -> void:
	var poses := SwordPath.POSES
	meter = 0.0
	up = false
	_lowered = 0.0
	_broken_left = _sword.st.guard_break_time
	_sword.forget_click()
	Fx.hitstop(0.06)
	Fx.shake(0.45)
	_sword.player.camera.add_trauma(0.5)
	var a := BladeAction.new(poses.broken_kick)
	a.key_pose(0.0, pose())
	a.key(poses.broken_time, poses.broken_pos, poses.broken_dir)
	a.key(_broken_left * 0.75, poses.broken_pos + poses.broken_sag, poses.broken_sag_dir)
	a.key_pose(_broken_left, _sword.path.rest(0.0))   # (he brings it back up the way he holds it)
	_sword.view.play(a)
	_pose = 0
	_sword.guard_broken.emit()


## Your perfect guard met a blow of `f`: it takes one normal slash of yours, once your parry has opened it (a hit in the
## middle of its leap would knock it down its own, shorter way).
func _hit_back(f: Fighter, dmg: float) -> void:
	for i in HIT_BACK_WAIT:
		if not _sword.is_inside_tree() or not is_instance_valid(f) or f.is_down():
			break
		await _sword.get_tree().physics_frame
	if not _sword.is_inside_tree() or not is_instance_valid(f) or not Combat.can_hurt(f) or dmg <= 0.0:
		return
	var at := Combat.closest_point(f, _sword.player.camera.global_position)
	var blow := Strike.of(_sword.def(), &"guard")
	blow.cut = _sword.hits.blade_cut(at)
	blow.tag("guard hit")
	var r := Combat.strike(f, &"parry", dmg, at, blow)
	if r != null and r.damage > 0.0:
		_sword.player.hit_confirmed.emit(r)
		Telemetry.log_event("guard_hit", {"dmg": snappedf(r.damage, 0.01), "kill": r.killed})
