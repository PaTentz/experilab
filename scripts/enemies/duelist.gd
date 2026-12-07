class_name Duelist
extends BossBase
## PIQUE - the hard one. A fencer not much taller than you, fast, and almost always
## on guard. It is built around reading its tells, not out-shooting it:
##   Guard     - most of the time body shots glance off (weak damage). Its head (the
##               glowing visor) is the weak spot. After each attack it is OPEN for a
##               moment: full damage, big head crits.
##   Posture   - head hits, counters and parried daggers fill its posture bar (under
##               the health bar). Stop pressuring and it drains. Full = it breaks and
##               kneels: PUNCH it for a huge finisher (or shoot the head x4).
##   Lunge     - draws back (random delay!), glints, thrusts. Dash through it
##               (i-frames), or PUNCH right at impact to COUNTER it: it staggers open.
##   Combo     - steps in, 3 slashes (5 in phase 2) with uneven timing. Dash away/through.
##   Daggers   - fast thrown knives at range. Parry them (F) back for posture damage.
##   Leap      - if you camp high up or far away, it jumps at you: red disc = landing,
##               then a shock ring. Jump the ring.
##   Grab      - glows RED and shouts "!!": can't be countered or parried. Only a
##               dash dodges it. A whiffed grab leaves it open the longest.
##   Spin      - blade wall: bullets bounce back at you. Get close (hook in!) and
##               punch it to break the guard. Wait it out and it lunges at once.
##   Reading   - between attacks it sidesteps a rail charge, a long aim at its head or a
##               dash at it (sometimes; then not again for a while). Bait it, then shoot.
## Phase 2: faster, double lunges, longer combos, two dagger volleys, more grabs.
## Souls rules turn on for this fight (souls_rules_fight). Every number is in the Lab.

@export_group("Guard")
@export var guard_body_mult := 0.3       ## damage from body shots while PIQUE is on guard (0.3 = 30%)
@export var guard_head_mult := 1.2       ## damage from head shots while PIQUE is on guard (1.2 = 20% extra)
@export var open_body_mult := 1.0        ## damage from body shots while PIQUE is open (after an attack, or staggered)
@export var open_head_mult := 2.5   ## damage from head shots while PIQUE is open
@export var broken_head_mult := 4.0      ## damage from head shots while PIQUE kneels (posture broken)
@export var souls_rules_fight := true    ## turn on Souls rules for you during this fight
@export var punish_heals := true         ## drinking a heal in front of PIQUE makes it attack right away

@export_group("Posture")
@export var posture_max := 100.0   ## how much posture damage it takes to make PIQUE kneel
@export var posture_per_crit := 0.05     ## posture damage per point of head-shot damage
@export var posture_per_open_hit := 0.012   ## posture damage per point of body damage while PIQUE is open
@export var posture_counter := 38.0      ## posture damage for countering its lunge (a punch right at impact)
@export var posture_guard_break := 30.0  ## posture damage for punching through its blade spin
@export var posture_parry := 14.0        ## posture damage when a dagger you parried hits it
@export var posture_hook_punch := 25.0   ## posture damage for a hook punch (hook it, then punch on arrival)
@export var posture_regen_delay := 2.5   ## seconds without posture damage before its posture starts draining back
@export var posture_regen := 9.0         ## how much posture drains away per second
@export var finisher_damage := 900.0     ## damage of the finisher (punch PIQUE while it kneels)

@export_group("Lunge")
@export var lunge_windup := 0.65   ## seconds PIQUE draws back before a lunge
@export var lunge_jitter := 0.45         ## up to this many random extra seconds of holding before the lunge, so its timing is hard to read
@export var lunge_speed := 32.0   ## how fast the lunge moves, in m/s
@export var lunge_distance := 20.0   ## how far the lunge goes, in metres
@export var lunge_damage := 30.0   ## damage of a lunge hit
@export var lunge_knockback := 14.0   ## how hard a lunge knocks you back
@export var counter_window := 0.22       ## a punch started up to this many seconds before the lunge lands counters it
@export var lunge_open := 0.9            ## seconds PIQUE stays open after a lunge
@export var stagger_time := 1.3          ## seconds PIQUE stays open after a counter or a guard break

@export_group("Combo")
@export var combo_hits := 3   ## how many slashes are in its combo
@export var combo_windup := 0.36   ## seconds before each combo slash
@export var combo_jitter := 0.22   ## up to this many random extra seconds before each slash, so the rhythm is uneven
@export var combo_reach := 3.6   ## how far each combo slash reaches, in metres
@export var combo_step := 2.6            ## how many metres PIQUE steps forward with each slash
@export var combo_damage := 18.0   ## damage of each combo slash
@export var combo_open := 1.1   ## seconds PIQUE stays open after a combo

@export_group("Daggers")
@export var dagger_count := 3   ## how many daggers it throws at once
@export var dagger_spread_deg := 7.0   ## how far apart the daggers spread, in degrees
@export var dagger_speed := 34.0   ## how fast the daggers fly, in m/s
@export var dagger_damage := 12.0   ## damage of each dagger
@export var dagger_windup := 0.45   ## seconds PIQUE raises its hand before throwing

@export_group("Leap")
@export var leap_windup := 0.5   ## seconds before PIQUE jumps at you
@export var leap_time := 0.85            ## the shortest time the leap spends in the air, in seconds
@export var leap_height := 4.0          ## how high the leap arcs above the higher of the two ends, in metres (clears low cover)
@export var leap_damage := 25.0          ## damage if the leap lands right on you
@export var leap_radius := 3.2   ## the landing hits within this many metres
@export var leap_ring_damage := 18.0   ## damage of the shock ring the landing sends out
@export var leap_open := 1.0   ## seconds PIQUE stays open after landing
@export var leap_height_trigger := 3.0   ## if you stand this many metres higher than PIQUE, it leaps up at you
@export var stuck_bumps := 2            ## how many times its dash can be blocked by the level before it leaps over instead
@export var cover_leap_height := 2.5    ## extra height (metres) for the leap over something in the way
@export var detour_patience := 3.0      ## with pathfinding on: seconds PIQUE walks around an obstacle before leaping over it

@export_group("Grab")
@export var grab_windup := 0.75   ## seconds PIQUE glows red before the grab
@export var grab_speed := 26.0   ## how fast the grab rushes at you, in m/s
@export var grab_distance := 11.0   ## how far the grab reaches, in metres
@export var grab_damage := 45.0   ## damage of a grab (it can't be parried or countered)
@export var grab_open := 1.5   ## seconds PIQUE stays open after a missed grab

@export_group("Blade spin")
@export var spin_time := 2.2   ## how long the blade spin lasts, in seconds
@export var spin_reflect_damage := 8.0   ## damage of each bullet the spin bounces back at you
@export var spin_reflect_interval := 0.15   ## the spin bounces back at most one bullet every this many seconds

@export_group("Reading you")
@export var reads_attacks := true   ## between attacks it sees some of yours coming and sidesteps: a rail charge at it, a long aim at its head, a dash at it
@export var read_time := 0.2   ## seconds it takes to react once it sees one (higher = slower, easier to catch)
@export_range(0.0, 1.0) var read_chance := 0.5   ## how often it reacts to an attack it sees (1 = every time, 0 = never)
@export var read_cooldown := 3.0   ## after a sidestep, it can't react again for this many seconds: bait one, then take the shot
@export var sidestep_speed := 15.0   ## how fast the sidestep moves it, in m/s
@export var sidestep_time := 0.22   ## how long the sidestep lasts, in seconds

var posture := 0.0
var counters := 0                        ## this fight (tests, telemetry)

var _open := false
var _posture_idle := 0.0
var _dir := Vector3.FORWARD
var _from := Vector3.ZERO
var _wind := 0.5
var _hit_done := false
var _lunges_left := 0
var _quick_lunge := false
var _glinted := false
var _side := 1.0
var _strafe := 1.0
var _strafe_t := 0.0
var _recover_len := 1.0
var _reflect_cd := 0.0
var _souls_applied := false
var _land_at := Vector3.ZERO
var _air := 0.85                       ## this leap's time in the air
var _thrust_t := 0.0                   ## time in the current lunge / grab dash
var _state_t := 0.0                    ## time in the current state (watchdog)
var _bumps := 0                        ## dashes in a row the level stopped (see _walled)
var _cover_leap := false               ## this leap is to get over something
var _detour_t := 0.0                   ## seconds spent walking round something toward you
var nav := NavPath.new()               ## walking round walls (Lab > Game > pathfinding)
var sense: ThreatSense                  ## sees your attacks coming (Reading you)
var sidesteps := 0                     ## this fight (tests)
var _sidestep_t := 0.0
var _sidestep_v := Vector3.ZERO

var _head: MeshInstance3D
var _head_shape: CollisionShape3D   ## the head is its own hitbox: inside the body capsule a shot could never reach it
var _visor_mat: StandardMaterial3D
var _arm: Node3D
var _blade_mat: StandardMaterial3D
var _offhand: MeshInstance3D
var _disc: MeshInstance3D
var _marker: MeshInstance3D
var _arm_target := Vector3.ZERO
var _arm_z := 0.0
var _arm_rate := 12.0
var _lean := 0.0

const HEAD_R := 0.3
const HEAD_Y := 2.3
const BODY_R := 0.55
const BLADE_COLOR := Color(0.85, 0.95, 1.0)
const RED := Color(1.0, 0.15, 0.2)


func _setup() -> void:
	stun_message = "POSTURE BROKEN — PUNCH IT!"
	stun_word = "BROKEN!"
	stars_height = 2.95
	pop_height = 3.6
	_build_body()
	sense = ThreatSense.attach(self, ThreatReader.CHARGE | ThreatReader.WEAK | ThreatReader.DASH, _on_attack_seen)


func _register_attacks() -> void:
	_add_state(&"lunge", _lunge_enter, _lunge_update)
	_add_state(&"combo", _combo_enter, _combo_update)
	_add_state(&"daggers", _daggers_enter, _daggers_update)
	_add_state(&"leap", _leap_enter, _leap_update)
	_add_state(&"grab", _grab_enter, _grab_update)
	_add_state(&"spin", _spin_enter, _spin_update)
	_add_state(&"staggered", _staggered_enter, _staggered_update)


func _attack_weights(dist: float) -> Dictionary:
	var p := _player()
	var high := p != null and p.global_position.y - global_position.y > leap_height_trigger
	if _walled() or _detour_t >= detour_patience:   # stuck behind something, or you keep it on the far side: leap it
		return {&"leap": 1.0}
	var w := {}
	if high or dist > 26.0:
		w = {&"leap": 3.0, &"daggers": 1.5}
		if not high:
			w[&"lunge"] = 0.6
	elif dist < 7.0:
		w = {&"combo": 3.0, &"grab": 1.2, &"spin": 0.4, &"leap": 0.3}
	elif dist < 16.0:
		w = {&"lunge": 2.5, &"combo": 1.0, &"grab": 1.0, &"spin": 1.0, &"daggers": 0.8}
	else:
		w = {&"lunge": 2.0, &"daggers": 1.5, &"spin": 0.8, &"leap": 0.8}
	if phase == 2 and w.has(&"grab"):
		w[&"grab"] += 0.6
	return w


func _on_leave_state() -> void:
	_thrust_t = 0.0
	_sidestep_t = 0.0
	_state_t = 0.0
	_open = false
	_hit_done = false
	_glinted = false
	velocity.x = 0.0
	velocity.z = 0.0
	_disc.visible = false
	_marker.visible = false
	_arm.visible = true
	visual.scale = _rest_scale
	_lean = 0.0
	_tell(0.0)
	_body_mat.albedo_color = body_color


func _on_phase2() -> void:
	pop_word("EN GARDE!", RED)
	_blade_mat.albedo_color = BLADE_COLOR.lerp(RED, 0.4)


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if health.is_dead:
		return
	_reflect_cd = maxf(_reflect_cd - delta, 0.0)
	# Watchdog: no attack should ever last this long (stuck on geometry...).
	_state_t += delta
	if current_attack != &"" and current_attack != &"stunned" and _state_t > 8.0:
		_log("boss_unstuck", {"state": String(current_attack)})
		_go(&"recover")
	if not stunned:
		_posture_idle += delta
		if _posture_idle > posture_regen_delay:
			posture = maxf(posture - posture_regen * delta, 0.0)
	_arm.rotation = _arm.rotation.lerp(_arm_target, 1.0 - exp(-_arm_rate * delta))
	_arm.position.z = lerpf(_arm.position.z, _arm_z, 1.0 - exp(-_arm_rate * delta))
	visual.rotation.x = lerpf(visual.rotation.x, _lean, 1.0 - exp(-10.0 * delta))
	_head_shape.position = to_local(_head.global_position)   # follows leans and lunges
	if _disc.visible:
		_disc.rotate_object_local(Vector3.UP, delta * 30.0)


## [posture, max] for the run UI (the bar under the health bar).
func posture_state() -> Array:
	return [posture, posture_max]


func is_open() -> bool:
	return _open or stunned


func _add_posture(v: float) -> void:
	if stunned or health.is_dead or v <= 0.0:
		return
	posture = minf(posture + v, posture_max)
	_posture_idle = 0.0
	if posture >= posture_max:
		_log("posture_break")
		cue.emit(&"posture_break")
		Fx.hitstop(0.12)
		Fx.shake(0.6)
		_go(&"stunned")


# ---------------------------------------------------------------- recover (circling)

func _recover_enter() -> void:
	super._recover_enter()
	_pose_rest()
	_recover_len = recover_time * randf_range(0.6, 1.3)
	if not _souls_applied and souls_rules_fight and active:
		var p := _player()
		if p != null:
			p.souls_rules = true
			p.heals_left = p.heals
			_souls_applied = true


func _recover_update(delta: float) -> void:
	_t += delta
	var to := _flat_to_player()
	var dist := to.length()
	_face(to, delta, 6.0)
	if _sidestep_t > 0.0:   # stepping out of an attack it saw coming
		_sidestep_t -= delta
		velocity.x = _sidestep_v.x
		velocity.z = _sidestep_v.z
		return
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = -_strafe if randf() < 0.6 else _strafe
		_strafe_t = randf_range(0.8, 1.8)
	var fwd := to.normalized() if dist > 0.01 else -global_basis.z
	var move := fwd.cross(Vector3.UP) * _strafe * 0.6
	if dist > keep_distance + 3.0:
		move += fwd
	elif dist < keep_distance - 3.0:
		move -= fwd
	# Something between you (the fountain, a pillar): walk round it, not into it.
	var way := nav.next(self, global_position + to, delta)
	if nav.detour:
		_detour_t += delta
		var w := way - global_position
		w.y = 0.0
		move = w.normalized()
	else:
		_detour_t = 0.0
	velocity.x = move.x * move_speed
	velocity.z = move.z * move_speed
	_idle_anim(_t)
	if not active:
		_go(&"idle")
		return
	var p := _player()
	if punish_heals and p != null and p.is_healing() and _t > 0.15:
		_log("heal_punished")
		_go(&"daggers" if dist > 14.0 else &"lunge")
		return
	# Still walking round something: no attack into the wall yet (patience runs out = it leaps).
	if _t >= _recover_len / _speed() and not (nav.detour and _detour_t < detour_patience):
		_idle_anim(-1.0)
		_go(_pick_attack(dist))


## It saw an attack coming (ThreatSense): between attacks, sidestep across its path
## (toward open floor). Mid-attack it's committed: no reaction.
func _on_attack_seen(_kind: int, travel: Vector3) -> void:
	if state_name() != &"recover" or not active or stunned or health.is_dead or _sidestep_t > 0.0:
		return
	var side := Vector3(-travel.z, 0, travel.x) * (1.0 if randf() < 0.5 else -1.0)
	var reach := sidestep_speed * sidestep_time + 0.8
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.UP + side * reach)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		side = -side   # a wall that way: the other way
	_sidestep_v = side * sidestep_speed
	_sidestep_t = sidestep_time
	sidesteps += 1
	Sfx.play("dash", global_position, 0.6, 1.1)
	sense.acted()


func _idle_anim(t: float) -> void:
	visual.position.y = 0.0 if t < 0.0 else absf(sin(t * 5.0)) * 0.06


# ---------------------------------------------------------------- lunge

func _lunge_enter() -> void:
	_begin_attack(&"lunge")
	_track(0.0)
	_lunges_left = 2 if phase == 2 else 1
	_start_lunge_windup()


func _start_lunge_windup() -> void:
	_thrust_t = 0.0
	var base := 0.3 if _quick_lunge else lunge_windup
	_quick_lunge = false
	if _lunges_left < (2 if phase == 2 else 1):   # the follow-up of a double lunge: quick
		base = lunge_windup * 0.5
	_wind = (base + randf() * lunge_jitter) / _speed()
	_glinted = false
	_hit_done = false
	_step = 0
	_t = 0.0


func _lunge_update(delta: float) -> void:
	_t += delta
	match _step:
		0:   # draw back, tracking you until just before the thrust
			if _t < _wind - 0.15:
				_track(delta)
			_arm_target = Vector3(0.0, 0.0, 0.0)
			_arm_z = 0.45
			_lean = -0.12
			_tell(clampf(_t / _wind, 0.0, 1.0))
			if not _glinted and _t >= _wind - 0.18:
				_glinted = true
				cue.emit(&"glint")
				Fx.impact(_blade_tip(), Color(1, 1, 1), 0.8)
			if _t >= _wind:
				rotation.y = atan2(-_dir.x, -_dir.z)
				_from = global_position
				_arm_z = -0.5
				_arm_rate = 40.0
				_lean = 0.25
				_tell(0.0)
				_step = 1
		1:   # thrust
			velocity.x = _dir.x * lunge_speed
			velocity.z = _dir.z * lunge_speed
			var travelled := Vector2(global_position.x - _from.x, global_position.z - _from.z).length()
			if not _hit_done and _touching(1.4):
				_hit_done = true
				if _player_countering():
					_countered()
					return
				if _hit_player(lunge_damage, _dir, "duelist lunge"):
					_knock(_dir * lunge_knockback + Vector3.UP * 4.0)
					_end_thrust()
					return
			if travelled >= lunge_distance:
				_bumps = 0   # a full dash: nothing in the way
			if travelled >= lunge_distance or _blocked(delta, lunge_speed, lunge_distance):
				_end_thrust()
		2:   # opening (or the second lunge)
			if _t >= lunge_open / _speed():
				_go(&"recover")


func _end_thrust() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_arm_rate = 12.0
	_lunges_left -= 1
	if _lunges_left > 0:
		_start_lunge_windup()
		return
	_step = 2
	_t = 0.0
	_open = true
	_lean = 0.15
	_arm_target = Vector3(-0.7, 0.0, 0.0)



## Aim at the player (locked in once the wind-up gets close to the strike).
func _track(delta: float) -> void:
	var to := _flat_to_player()
	if to.length() > 0.1:
		_dir = to.normalized()
	if delta > 0.0:
		_face(_dir, delta, 14.0)


## A dash (lunge / grab) is over when it is blocked: a wall, or wedged under a ramp
## (that is a ceiling, not a wall, so is_on_wall() misses it), or simply too long.
## A dash stopped by the level (not by you) counts as a bump: see _walled().
func _blocked(delta: float, speed: float, dist: float) -> bool:
	_thrust_t += delta
	if _thrust_t < 0.1:
		return false
	var real := get_real_velocity()
	var stopped := is_on_wall() or Vector2(real.x, real.z).length() < speed * 0.3 or _thrust_t > dist / speed + 0.3
	if stopped and not _pressing_player():
		_bumps += 1
	return stopped


## Its dash ended because it ran into you (not a wall).
func _pressing_player() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_collider()
		if c is Node and (c as Node).is_in_group("player"):
			return true
	return false


## Walled off: its dashes keep hitting the level on the way to you (a low rim it can't
## step over, the fountain between you). Ground attacks would just hit the wall again,
## so it leaps over instead.
func _walled() -> bool:
	if _bumps > 0 and not _route_blocked():
		_bumps = 0   # you stepped round it: the way is open again
	return _bumps >= stuck_bumps


## Something low (knee height) between it and you that it can't walk through.
func _route_blocked() -> bool:
	var p := _player()
	if p == null:
		return false
	var from := global_position + Vector3.UP * 0.35
	var to := Vector3(p.global_position.x, from.y, p.global_position.z)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1   # the level only
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A punch started just before the thrust reached you, aimed at it.
func _player_countering() -> bool:
	var p := _player()
	if p == null:
		return false
	var cam := p.camera
	var to := (Combat.center(self) - cam.global_position).normalized()
	var facing := to.dot(-cam.global_basis.z)
	var melee := p.melee
	if melee != null and melee.enabled and melee.since_punch <= counter_window \
			and facing >= melee.cone * 0.8:
		return true
	# A sword slash counts as a punch (its cut is wider, so its own arc decides).
	var sword := p.sword
	return sword != null and sword.in_hand() and sword.since_swing <= counter_window \
		and facing >= maxf(sword.arc, 0.3)


func _countered() -> void:
	counters += 1
	_log("duelist_counter")
	cue.emit(&"clang")
	pop_word("COUNTERED!", Color(0.5, 1.0, 1.0))
	Fx.hitstop(0.12)
	Fx.shake(0.5)
	Fx.impact(_blade_tip(), Color(0.7, 1.0, 1.0), 2.5)
	var p := _player()
	if p != null:
		p.launch(-_dir * 6.0 + Vector3.UP * 3.0)   # small shove back
	_go(&"staggered")
	_add_posture(posture_counter)


# ---------------------------------------------------------------- combo

func _combo_enter() -> void:
	_begin_attack(&"combo")
	_side = 1.0 if randf() < 0.5 else -1.0


## _step: 0 = close in, then per slash 2i+1 = wind-up, 2i+2 = strike; last = opening
func _combo_update(delta: float) -> void:
	_t += delta
	var hits := combo_hits + (2 if phase == 2 else 0)
	var to := _flat_to_player()
	if _step == 0:
		_face(to, delta, 10.0)
		if to.length() > combo_reach * 0.8 and _t < 0.5:
			var d := to.normalized() * 14.0
			velocity.x = d.x
			velocity.z = d.z
		else:
			_next_slash()
		return
	if _step > hits * 2:   # opening
		if _t >= combo_open / _speed():
			_go(&"recover")
		return
	if _step % 2 == 1:   # wind-up: blade to one side, tracking you
		_face(to, delta, 8.0)
		velocity.x = 0.0
		velocity.z = 0.0
		_arm_target = Vector3(0.0, _side * 1.4, 0.0)
		_arm_rate = 14.0
		_tell(clampf(_t / _wind, 0.0, 1.0))
		if _t >= _wind:
			_step += 1
			_t = 0.0
			_hit_done = false
			_arm_target = Vector3(0.0, -_side * 1.4, 0.0)
			_arm_rate = 45.0
			_tell(0.0)
			cue.emit(&"slash")
	else:   # strike: sweep + step in
		var fwd := -global_basis.z
		if _t < 0.12:
			velocity.x = fwd.x * combo_step / 0.12
			velocity.z = fwd.z * combo_step / 0.12
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		if not _hit_done and _t > 0.03 and _in_front(combo_reach, -0.1):
			_hit_done = true
			if _hit_player(combo_damage, fwd, "duelist slash"):
				_knock(fwd * 6.0 + Vector3.UP * 2.0)
		if _t >= 0.16:
			_side = -_side
			if _step >= hits * 2:
				_step += 1
				_t = 0.0
				_open = true
				_arm_rate = 12.0
				_arm_target = Vector3(-0.7, 0.0, 0.0)
			else:
				_next_slash()


func _next_slash() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_step += 1
	_t = 0.0
	_wind = (combo_windup + randf() * combo_jitter) / _speed()


# ---------------------------------------------------------------- daggers

func _daggers_enter() -> void:
	_begin_attack(&"daggers")


func _daggers_update(delta: float) -> void:
	_t += delta
	_face(_flat_to_player(), delta, 10.0)
	var volleys := 2 if phase == 2 else 1
	var windup := dagger_windup / _speed()
	var gap := 0.4 / _speed()
	_offhand.position.y = lerpf(1.3, 2.2, clampf(_t / windup, 0.0, 1.0)) if _step == 0 else 1.6
	if _step < volleys and _t >= windup + gap * _step:
		_throw_daggers()
		_step += 1
	if _step >= volleys and _t >= windup + gap * volleys + 0.25:
		_offhand.position.y = 1.3
		_go(&"recover")


func _throw_daggers() -> void:
	var p := _player()
	if p == null:
		return
	var from := _offhand.global_position
	var aim := (p.global_position + Vector3.UP * 1.0 - from).normalized()
	var n := dagger_count + (2 if phase == 2 else 0)
	var spread := deg_to_rad(dagger_spread_deg)
	for i in n:
		var a := (float(i) - float(n - 1) * 0.5) * spread
		shoot(from, aim.rotated(Vector3.UP, a) * dagger_speed, dagger_damage, 0.22, false).label = "duelist dagger"


# ---------------------------------------------------------------- leap

func _leap_enter() -> void:
	_cover_leap = _walled() or _detour_t >= detour_patience
	if _cover_leap:
		_log("boss_cover_leap", {"walled": _bumps >= stuck_bumps})
	_detour_t = 0.0
	_bumps = 0
	_begin_attack(&"leap")


func _leap_update(delta: float) -> void:
	_t += delta
	match _step:
		0:   # crouch
			_face(_flat_to_player(), delta, 10.0)
			visual.scale = _rest_scale.lerp(_rest_scale * Vector3(1.15, 0.75, 1.15), clampf(_t / (leap_windup / _speed()), 0.0, 1.0))
			if _t >= leap_windup / _speed():
				var p := _player()
				_land_at = p.global_position if p != null else global_position
				# A high arc: a flat fast one clipped low cover right in front and slid off
				# sideways (landing 15-45 m from you in the 11-47 recording).
				var peak := maxf(global_position.y, _land_at.y) + leap_height + (cover_leap_height if _cover_leap else 0.0)
				var t_up := sqrt(2.0 * (peak - global_position.y) / gravity)
				var t_down := sqrt(2.0 * (peak - _land_at.y) / gravity)
				_air = maxf(t_up + t_down, leap_time / _speed())
				var flat := _land_at - global_position
				velocity.x = flat.x / _air
				velocity.z = flat.z / _air
				velocity.y = (flat.y + 0.5 * gravity * _air * _air) / _air
				visual.scale = _rest_scale
				_marker.global_position = _land_at + Vector3.UP * 0.05
				_marker.visible = true
				_arm_target = Vector3(1.2, 0.0, 0.0)   # blade raised
				_step = 1
				_t = 0.0
		1:   # in the air: keep steering at the marker (a bump on the way mustn't send it elsewhere)
			if _t < _air:
				var to := _land_at - global_position
				to.y = 0.0
				var h := (to / maxf(_air - _t, 0.1)).limit_length(60.0)
				velocity.x = h.x
				velocity.z = h.z
			if _t > 0.15 and is_on_floor():
				_marker.visible = false
				velocity.x = 0.0
				velocity.z = 0.0
				_land()
				_step = 2
				_t = 0.0
				_open = true
				_arm_target = Vector3(-1.0, 0.0, 0.0)
			elif _t > _air * 2.0 + 0.5:   # never landed (fell off something): give up
				_go(&"recover")
		2:
			if _t >= leap_open / _speed():
				_go(&"recover")


func _land() -> void:
	cue.emit(&"boss_land")
	Fx.shake(0.5)
	Fx.shockwave(global_position + Vector3.UP * 0.05, leap_radius, RED)
	Combat.zone_sphere(global_position, leap_radius, Combat.ZONE_HOLD)
	_pulse(Vector3(1.25, 0.7, 1.25))
	var p := _player()
	if p != null and p.global_position.distance_to(global_position) < leap_radius:
		var away := p.global_position - global_position
		away.y = 0.0
		if _hit_player(leap_damage, away.normalized(), "duelist leap"):
			_knock(away.normalized() * 10.0 + Vector3.UP * 6.0)
	var r := ShockRing.new()
	r.speed = 18.0 * _speed()
	r.height = 0.6
	r.damage = leap_ring_damage
	r.max_radius = 22.0
	r.radius = BODY_R
	r.color = RED
	r.label = "duelist ring"
	get_tree().current_scene.add_child(r)
	r.global_position = global_position + Vector3.UP * 0.02


# ---------------------------------------------------------------- grab (unparryable)

func _grab_enter() -> void:
	_begin_attack(&"grab")
	_track(0.0)
	pop_word("!!", RED)


func _grab_update(delta: float) -> void:
	_t += delta
	var windup := grab_windup / _speed()
	match _step:
		0:
			if _t < windup - 0.12:
				_track(delta)
			_body_mat.albedo_color = body_color.lerp(RED, clampf(_t / windup, 0.0, 1.0))
			_offhand.position = Vector3(-0.45, 1.5, -0.55)
			_lean = 0.2
			if _t >= windup:
				rotation.y = atan2(-_dir.x, -_dir.z)
				_from = global_position
				_step = 1
				_t = 0.0
		1:
			velocity.x = _dir.x * grab_speed
			velocity.z = _dir.z * grab_speed
			if not _hit_done and _touching(1.5):
				_hit_done = true
				if _hit_player(grab_damage, _dir, "duelist grab"):
					_log("grabbed")
					cue.emit(&"grab_hit")
					Fx.hitstop(0.15)
					Fx.shake(0.8)
					_knock(_dir * 12.0 + Vector3.UP * 10.0)
					_end_grab(false)
					return
			var travelled := Vector2(global_position.x - _from.x, global_position.z - _from.z).length()
			if travelled >= grab_distance:
				_bumps = 0
			if travelled >= grab_distance or _blocked(delta, grab_speed, grab_distance):
				_end_grab(true)
		2:
			if _t >= (grab_open if _open else 0.5) / _speed():
				_go(&"recover")


func _end_grab(whiffed: bool) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_body_mat.albedo_color = body_color
	_offhand.position = Vector3(-0.5, 1.3, -0.25)
	_step = 2
	_t = 0.0
	_open = whiffed
	_lean = 0.3 if whiffed else 0.0


# ---------------------------------------------------------------- blade spin (guard)

func _spin_enter() -> void:
	_begin_attack(&"spin")


func _spin_update(delta: float) -> void:
	_t += delta
	var to := _flat_to_player()
	_face(to, delta, 6.0)
	match _step:
		0:
			_tell(clampf(_t / 0.3, 0.0, 1.0))
			if _t >= 0.3:
				_tell(0.0)
				_arm.visible = false
				_disc.visible = true
				_step = 1
				_t = 0.0
		1:   # walk in slowly behind the wall of steel
			var d := to.normalized() * 2.0 if to.length() > 3.0 else Vector3.ZERO
			velocity.x = d.x
			velocity.z = d.z
			if _t >= spin_time:
				_quick_lunge = true
				_go(&"lunge")


func _guard_broken() -> void:
	_log("guard_break")
	cue.emit(&"clang")
	pop_word("GUARD BROKEN!", Color(0.5, 1.0, 1.0))
	Fx.hitstop(0.1)
	Fx.shake(0.5)
	Fx.impact(_disc.global_position, Color(0.7, 1.0, 1.0), 3.0)
	_go(&"staggered")
	_add_posture(posture_guard_break)


func _spinning() -> bool:
	return current_attack == &"spin" and _step == 1


# ---------------------------------------------------------------- staggered (opening)

func _staggered_enter() -> void:
	current_attack = &"staggered"
	_open = true
	_lean = -0.35
	_arm_target = Vector3(1.4, 0.6, 0.0)   # blade knocked up and aside
	_arm_rate = 20.0
	velocity.x = 0.0
	velocity.z = 0.0


func _staggered_update(delta: float) -> void:
	_t += delta
	visual.rotation.z = sin(_t * 14.0) * 0.06 * (1.0 - _t / stagger_time)
	if _t >= stagger_time:
		visual.rotation.z = 0.0
		_go(&"recover")


# ---------------------------------------------------------------- damage

func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 2.25, BODY_R]


func get_weak_spot() -> Array:
	return [_head.global_position, HEAD_R]


func _is_head(at: Vector3) -> bool:
	return at.distance_to(_head.global_position) <= HEAD_R + 0.15


func take_hit(amount: float, at: Vector3) -> HitResult:
	if _spinning() and not health.is_dead:
		var r := HitResult.new()
		r.armored = true
		_reflect(at)
		return r
	var res := super.take_hit(amount, at)
	if res.damage > 0.0 and not stunned:
		if res.crit:
			_add_posture(res.damage * posture_per_crit)
		elif _open:
			_add_posture(res.damage * posture_per_open_hit)
	return res


## The player's punch (Melee calls this instead of take_hit).
func take_punch(amount: float, at: Vector3) -> HitResult:
	if health.is_dead:
		return HitResult.new()
	if stunned:
		return _finisher(at)
	if current_attack == &"lunge" and _step == 1:
		_hit_done = true
		_countered()
	elif _spinning():
		_guard_broken()
	return take_hit(amount, at)


## Hooked in and punched on arrival: a punch (counters, spin breaks, finishers all
## still work) that also slams its posture.
func take_hook_punch(amount: float, at: Vector3) -> HitResult:
	var was_stunned := stunned
	var r := take_punch(amount, at)
	if not was_stunned and not health.is_dead:
		_add_posture(posture_hook_punch)
	return r


## A parried dagger coming back.
func take_parry_hit(amount: float, at: Vector3, _kind: int) -> HitResult:
	var r := take_hit(amount, at)
	_add_posture(posture_parry)
	return r


func _finisher(at: Vector3) -> HitResult:
	var r := HitResult.new()
	r.crit = true
	r.damage = finisher_damage
	_log("finisher")
	cue.emit(&"finisher")
	pop_word("FINISHER!", Color(1.0, 0.85, 0.2))
	Fx.hitstop(0.25, 0.05)
	Fx.shake(1.0)
	Fx.kill_burst(_head.global_position, Color(1.0, 0.85, 0.2))
	r.killed = health.take_damage(r.damage, at, true)
	_after_hit(r)
	if not r.killed:
		_go(&"staggered")
	return r


func _damage_mult(at: Vector3, r: HitResult) -> float:
	r.crit = _is_head(at)
	if stunned:
		return broken_head_mult if r.crit else open_body_mult
	if _open:
		return open_head_mult if r.crit else open_body_mult
	if r.crit:
		return guard_head_mult
	r.armored = true
	return guard_body_mult


func _reflect(at: Vector3) -> void:
	Fx.impact(at, Color(0.8, 0.95, 1.0), 0.8)
	if _reflect_cd > 0.0:
		return
	_reflect_cd = spin_reflect_interval
	var p := _player()
	if p == null:
		return
	var from := _disc.global_position
	var aim := (p.global_position + Vector3.UP * 1.0 - from).normalized()
	shoot(from + aim * 0.8, aim * 40.0, spin_reflect_damage, 0.18, false).label = "duelist reflect"


# ---------------------------------------------------------------- stun = posture broken (kneel)

func _on_stun_fx(on: bool) -> void:
	if on:
		_lean = 0.5
		visual.position.y = -0.45
		_arm_target = Vector3(-1.4, 0.0, 0.0)   # blade planted in the ground
		_visor_mat.emission = Color(1.0, 0.8, 0.1)
	else:
		posture = 0.0
		_lean = 0.0
		visual.position.y = 0.0
		_visor_mat.emission = Color(0.4, 0.9, 1.0)
		_visor_mat.emission_energy_multiplier = 2.0


func _stun_tick(_delta: float) -> void:
	_visor_mat.emission_energy_multiplier = 2.0 + 3.0 * (0.5 + 0.5 * sin(_t * 16.0))


# ---------------------------------------------------------------- player contact

func _touching(r: float) -> bool:
	Combat.zone_cylinder(global_position, r, global_position.y - 1.0, global_position.y + 2.4)
	var p := _player()
	if p == null:
		return false
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
	var dy := p.global_position.y - global_position.y
	return d.length() < r and dy > -1.0 and dy < 2.4


func _in_front(reach: float, min_dot: float) -> bool:
	Combat.zone_sector(global_position, -global_basis.z, reach, min_dot, global_position.y - 1.0, global_position.y + 2.4)
	var to := _flat_to_player()
	var p := _player()
	if p == null or to.length() > reach:
		return false
	var dy := p.global_position.y - global_position.y
	if dy < -1.0 or dy > 2.4:
		return false
	return to.length() < 0.8 or to.normalized().dot(-global_basis.z) >= min_dot


## Hurt the player; false if it didn't land (dodged with i-frames, invulnerable...).
func _hit_player(dmg: float, dir: Vector3, source: String) -> bool:
	var p := _player()
	if p == null:
		return false
	var before := p.health
	p.take_hit(dmg, dir, source)
	return p.health < before


func _knock(v: Vector3) -> void:
	var p := _player()
	if p != null:
		p.launch(v)


# ---------------------------------------------------------------- visuals

func _pose_rest() -> void:
	_arm_target = Vector3(-0.55, 0.0, 0.0)
	_arm_z = 0.0
	_arm_rate = 12.0
	_lean = 0.0
	_offhand.position = Vector3(-0.5, 1.3, -0.25)


func _tell(k: float) -> void:
	_blade_mat.emission_energy_multiplier = 0.8 + k * 4.0


func _blade_tip() -> Vector3:
	return _arm.global_transform * Vector3(0, 0, -2.25)


func _mat(c: Color, emit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.4
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_body() -> void:
	var gold := _mat(Color(1.0, 0.78, 0.3))
	# Head: pale mask with a glowing visor slit (the weak spot).
	var hs := SphereMesh.new()
	hs.radius = HEAD_R
	hs.height = HEAD_R * 2.0
	_head = _part(hs, _mat(Color(0.92, 0.9, 0.85)), Vector3(0, HEAD_Y, 0), visual)
	var head_col := SphereShape3D.new()
	head_col.radius = HEAD_R + 0.05
	_head_shape = CollisionShape3D.new()
	_head_shape.name = "HeadShape"
	_head_shape.shape = head_col
	_head_shape.position = Vector3(0, HEAD_Y, 0)
	add_child(_head_shape)
	_visor_mat = _mat(Color(0.6, 0.95, 1.0), Color(0.4, 0.9, 1.0), 2.0)
	var vb := BoxMesh.new()
	vb.size = Vector3(0.42, 0.08, 0.1)
	_part(vb, _visor_mat, Vector3(0, 0.02, -0.25), _head)
	var plume := BoxMesh.new()   # crest: reads which way it faces
	plume.size = Vector3(0.08, 0.22, 0.5)
	_part(plume, _mat(RED), Vector3(0, 0.3, 0.05), _head)
	# Long coat: a flared skirt gives it a fencer silhouette.
	var coat := CylinderMesh.new()
	coat.top_radius = 0.44
	coat.bottom_radius = 0.7
	coat.height = 1.1
	_part(coat, _mat(Color(0.5, 0.1, 0.18)), Vector3(0, 0.6, 0), visual)
	var belt := CylinderMesh.new()
	belt.top_radius = 0.45
	belt.bottom_radius = 0.45
	belt.height = 0.1
	_part(belt, gold, Vector3(0, 1.17, 0), visual)
	# Shoulders.
	var sb := BoxMesh.new()
	sb.size = Vector3(1.25, 0.22, 0.45)
	_part(sb, gold, Vector3(0, 1.88, 0), visual)
	# Sword arm: a pivot at the right shoulder, the blade points along -Z.
	_arm = Node3D.new()
	_arm.name = "Arm"
	_arm.position = Vector3(0.6, 1.75, 0)
	visual.add_child(_arm)
	var guard := BoxMesh.new()
	guard.size = Vector3(0.36, 0.08, 0.08)
	_part(guard, gold, Vector3(0, 0, -0.55), _arm)
	var grip := SphereMesh.new()
	grip.radius = 0.12
	grip.height = 0.24
	_part(grip, _mat(Color(0.16, 0.14, 0.3)), Vector3(0, 0, -0.45), _arm)
	_blade_mat = _mat(BLADE_COLOR, Color(0.7, 0.95, 1.0), 0.8)
	var bl := BoxMesh.new()
	bl.size = Vector3(0.07, 0.17, 1.7)
	_part(bl, _blade_mat, Vector3(0, 0, -1.4), _arm)
	# Off hand (throws daggers, grabs).
	var oh := SphereMesh.new()
	oh.radius = 0.14
	oh.height = 0.28
	_offhand = _part(oh, gold, Vector3(-0.5, 1.3, -0.25), visual)
	# Blade wall (spin guard): a flat spinning disc in front.
	var dm := CylinderMesh.new()
	dm.top_radius = 1.3
	dm.bottom_radius = 1.3
	dm.height = 0.04
	dm.radial_segments = 6
	var dmat := _mat(Color(0.8, 0.95, 1.0, 0.45), Color(0.6, 0.9, 1.0), 1.5)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc = _part(dm, dmat, Vector3(0, 1.45, -0.85), visual)
	_disc.rotation.x = PI / 2.0
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.visible = false
	# Leap landing marker (world space).
	var mm := CylinderMesh.new()
	mm.top_radius = leap_radius
	mm.bottom_radius = leap_radius
	mm.height = 0.03
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color = Color(1.0, 0.15, 0.2, 0.4)
	_marker = MeshInstance3D.new()
	_marker.mesh = mm
	_marker.material_override = mmat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.top_level = true
	_marker.visible = false
	add_child(_marker)
	_pose_rest()
