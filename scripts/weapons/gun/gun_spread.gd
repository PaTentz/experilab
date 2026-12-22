class_name GunSpread
extends RefCounted
## How far off-centre a gun's bullets can go right now: wider the longer you spray, running and in the
## air; tighter crouched, standing still, charging and aiming. The shot, the crosshair and the recoil
## pattern (which shot of the spray this is) read it from the Gun, which ticks it.

var moving := 0.0       ## what running adds now
var in_air := 0.0       ## what being in the air adds now
var settled := 0.0      ## 0..1: how settled your hip aim is from standing still (stats.still_settle_time)

var _gun: Gun
var _stance := 1.0      ## what your stance does to it now (crouched: less)
var _shots := 0         ## shots of this spray so far
var _since_shot := 99.0


func _init(gun: Gun) -> void:
	_gun = gun


## Every tick. A pause (stats.pattern_reset_time) ends the spray, and the spread eases toward what your
## stance wants (the crosshair breathes with it).
func tick(delta: float) -> void:
	var stats := _gun.stats
	_since_shot += delta
	if _since_shot > stats.pattern_reset_time:
		_shots = 0
	var you := _gun.player.state   # (your state: worked out at the end of your step, just before this)
	var run := 0.0
	var air := 0.0
	if not _gun.steady_on_the_move:   # (on: where you point is where it goes, however you move)
		run = stats.spread_move * clampf(you.flat_speed / maxf(_gun.player.run_speed, 0.1), 0.0, 1.5)
		air = stats.spread_air if you.is_on(PlayerState.AIR) else 0.0
	var k := 1.0 - exp(-stats.spread_recover * delta)
	_stance = lerpf(_stance, stats.spread_crouch_mult if you.is_on(PlayerState.CROUCHED) else 1.0, k)
	moving = lerpf(moving, run, k)
	in_air = lerpf(in_air, air, k)
	# Standing still steadies the hip shot, building up over still_settle_time; moving loses it fast.
	var still := you.is_on(PlayerState.STILL)   # (on the ground, not sliding, under the state's still_speed)
	var settle := maxf(stats.still_settle_time, 0.01)
	settled = clampf(settled + (delta / settle if still else -4.0 * delta / settle), 0.0, 1.0)


## A shot left: which one of the spray it is (0 = the first).
func next_shot() -> int:
	_shots += 1
	_since_shot = 0.0
	return _shots - 1


## Another gun in your hands: its spray starts fresh.
func new_gun() -> void:
	_shots = 0


## The spread for shot `i` of a spray (the next one: -1), in tangent units: 0.08 = 8 cm sideways per metre.
func now(i := -1) -> float:
	var stats := _gun.stats
	if i < 0:
		i = _shots if _since_shot <= stats.pattern_reset_time else 0
	var spread := lerpf(stats.spread_first, stats.spread_max, clampf(float(i) / float(maxi(stats.spread_ramp_shots, 1)), 0.0, 1.0))
	spread *= _stance * _still_mult()
	var run := moving
	var air := in_air
	if _gun.charges():   # charging steadies the shot
		var steady := lerpf(1.0, stats.charge_spread_mult, _gun.charge)
		spread *= steady
		run *= steady
		air *= steady
	var ads := lerpf(1.0, stats.ads_spread_mult, clampf(_gun.aim_amount / Gun.SCOPED_AT, 0.0, 1.0))   # (fully steady the moment you're in)
	return spread * ads + run * lerpf(ads, 1.0, stats.ads_keeps_run) + air * lerpf(ads, 1.0, stats.ads_keeps_air)


## How much standing still tightens the hip spread now (1 = not at all).
func _still_mult() -> float:
	var stats := _gun.stats
	return lerpf(1.0, stats.spread_still_crouch_mult if _gun.player.state.is_on(PlayerState.CROUCHED) else stats.spread_still_mult, settled)
