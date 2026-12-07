class_name Dromo
extends BossBase
## DROMO - the momentum beast. A long, low runner that laps its velodrome, always
## building speed. Speed is damage, both ways: the faster it runs, the harder it hits -
## and the wider it turns. Its trail shows its speed in the sword's colours (cyan,
## orange from dash speed, gold at top speed): compare it with your blade.
##   Clash   - slash it while it runs: whoever is faster (by more than clash_margin) wins.
##             You win: it's thrown off its feet, open, and your cut hits double. It wins:
##             you're thrown back and hurt a little. Even: you both bounce off.
##   Hide    - while it runs, guns and slams barely hurt it (gun_mult). Thrown or skidding
##             it's open: everything does full damage, more while it skids.
##   Charge  - revs (trail flares), then runs at you. Sidestep: it skids past side-on, open.
##   Drift   - its tail glows, then it slides sideways and the tail sweeps low: jump it.
##   Pounce  - you hang about the middle: it leaps, red disc = landing, then a ring (jump).
##   Reading - it sees you closing in, dashing or swinging: faster than you, it turns into
##             the clash; slower, it swerves away - but the faster it runs the wider it
##             turns, so come in from the side of its turn.
##   Tow     - hook it while it runs and it drags you at its speed. Let go after a moment
##             (the rope's sweet spot lights up) and you fly off faster than it: catch it
##             and clash. Hold on too long and it throws you off.
## Phase 2 (half health): it runs at gold speed (a dash no longer beats it: swing or tow),
## charges twice in a row, and its charges leave a burning streak for a few seconds.

@export_group("Body")
@export_range(1.0, 2.5, 0.05) var size := 1.7   ## how big it is (1 = horse-sized): its body, its hitbox and what its body bumps all grow with it. Bigger = easier to hit and to clash, harder to slip past. Takes effect on the next fight

@export_group("Speed")
@export var cruise_speed := 14.0   ## how fast it starts each lap, in m/s (you run 9.5); it builds from here
@export var top_speed := 21.0   ## the fastest it runs in phase 1, in m/s: a dash (26) beats it in a clash
@export var top_speed_p2 := 31.0   ## the fastest it runs in phase 2, in m/s: a dash no longer beats it; a rope swing or a tow off it does
@export var accel := 6.0   ## how fast it gains speed, in m/s per second
@export var brake := 22.0   ## how fast it loses speed skidding, in m/s per second
@export var turn_slow := 3.2   ## how fast it can turn when slow, in radians a second...
@export var turn_fast := 1.2   ## ...and at its top speed: the faster, the wider its turns (speed / this = its tightest circle: keep it inside the track, ~26 m at 31 m/s)
@export var lap_radius := 28.0   ## the circle it laps, in metres from the middle of the arena
@export var body_damage := 18.0   ## damage when it runs into you at 20 m/s (more when faster, less when slower)
@export var body_knock := 13.0   ## how hard running into you throws you

@export_group("Clash")
@export var clash_margin := 3.0   ## a clash goes to whoever is faster by more than this, in m/s; closer = you both bounce off
@export var clash_min_speed := 8.0   ## it clashes while running at least this fast (slower, a slash is a normal hit)
@export var clash_win_mult := 2.0   ## winning: your cut does this many times its damage, and it's thrown (stun_time)
@export var clash_loss_damage := 12.0   ## losing: you take this much damage...
@export var clash_loss_knock := 16.0   ## ...and you're thrown back this hard

@export_group("Hide")
@export var gun_mult := 0.35   ## while it runs, guns, slams and blasts do this share of their damage (thrown or skidding: full)
@export var open_mult := 1.5   ## while it skids after a miss, everything does this many times its damage

@export_group("Charge")
@export var charge_windup := 0.6   ## seconds it revs before a charge (its trail flares and it leans)
@export var charge_lead := 0.3   ## it aims at where you'll be this many seconds ahead
@export var charge_overshoot := 7.0   ## it runs this far past you before it brakes
@export var skid_time := 1.1   ## seconds it skids after a charge: side-on and open

@export_group("Drift")
@export var drift_windup := 0.45   ## seconds its tail glows before the sweep
@export var drift_time := 0.7   ## how long the sideways slide lasts, in seconds
@export var tail_reach := 7.0   ## the tail sweeps this far round it, in metres (about its tail's length at size 1.7): jump it
@export var drift_damage := 18.0   ## damage of the tail

@export_group("Pounce")
@export var pounce_windup := 0.55   ## seconds it crouches before leaping
@export var pounce_time := 1.0   ## seconds in the air
@export var pounce_height := 7.0   ## how high the leap arcs, in metres
@export var pounce_radius := 3.5   ## the landing hits within this many metres
@export var pounce_damage := 25.0   ## damage of the landing
@export var pounce_ring_damage := 15.0   ## damage of the ring the landing sends out (jump it)
@export var middle := 14.0   ## you within this many metres of the arena's middle = "in the middle" (it pounces more)

@export_group("Tow")
@export var towable := true   ## hook it while it runs and it drags you along at its speed (off: the rope reels you in, a hook punch)
@export var tow_grip := 5.0   ## how quickly the rope brings you up to its speed (higher = at once)
@export var tow_build := 1.0   ## seconds of towing for the full send-off when you let go
@export var tow_boost := 0.35   ## let go fully built: you fly off this much faster than you were going (0.35 = 35%)
@export var shake_off := 2.6   ## seconds before it throws you off the rope (no send-off)

@export_group("Phase 2")
@export var double_charge := true   ## in phase 2 a charge comes twice in a row
@export var wake := true   ## in phase 2 its charges leave a burning streak on the floor
@export var wake_time := 3.0   ## how long the streak burns, in seconds
@export var wake_damage := 8.0   ## damage each time the streak burns you (at most twice a second)

@export_group("Reading you")
@export var reads_attacks := true   ## it sees you closing in, dashing at it or swinging: faster than you it turns into the clash, slower it swerves away (limited by how fast it can turn)
@export var read_time := 0.25   ## seconds it takes to react once it sees you coming (higher = slower, easier to catch)
@export_range(0.0, 1.0) var read_chance := 0.6   ## how often it reacts (1 = every time, 0 = never)
@export var read_cooldown := 2.5   ## after reacting, it can't again for this many seconds
@export var react_time := 0.6   ## how long a swerve or a turn-in lasts, in seconds

const RED := Color(1.0, 0.2, 0.25)
const BODY_Y := 1.1        ## height of its body's centre line (at size 1; everything here grows with size)
const FRONT := 2.0         ## its body reaches this far ahead of its centre...
const BACK := 1.7          ## ...and this far behind
const BODY_R := 1.0

var spd := 0.0                       ## its speed right now, in m/s
var heading := Vector3.FORWARD       ## the way it runs (flat)
var clashes := {"won": 0, "lost": 0, "even": 0}   ## this fight (tests, recording)
var sense: ThreatSense
var reacts := {"swerve": 0, "seek": 0}   ## (tests)
var tow_count := 0                   ## times it towed someone (tests)

var _lap_dir := 1.0
var _open := false                   ## skidding or just landed: everything does more
var _target := Vector3.ZERO
var _from := Vector3.ZERO
var _passed := 0.0
var _charges_left := 0
var _hit_done := false
var _bump_cd := 0.0
var _swerve_t := 0.0
var _swerve_side := 1.0
var _seek_t := 0.0
var _tell := 0.0                     ## 0..1 lean and trail flare
var _tow_t := 0.0
var _melee := false                  ## the hit being taken is a punch or a cut (no hide)
var _wake: Array = []                ## [[node, until], ...]
var _wake_cd := 0.0
var _wake_drop := 0.0
var _last_tail := Vector3.INF
var _run_t := 0.0

var _head: MeshInstance3D
var _tail: Node3D
var _tail_mat: StandardMaterial3D
var _spine_mat: StandardMaterial3D   ## the stripe along its back: lights up in the speed colour as it speeds up
var _eye_mat: StandardMaterial3D
var _legs: Array[Node3D] = []
var _disc: MeshInstance3D


func _setup() -> void:
	stun_message = "THROWN — HIT IT!"
	stun_word = "THROWN!"
	stars_height = 2.6
	pop_height = 4.2
	process_physics_priority = -5   # before the player: a tow sets your speed before you move
	_apply_size()
	heading = Vector3.FORWARD
	_build_body()
	sense = ThreatSense.attach(self, ThreatReader.CLOSING | ThreatReader.DASH | ThreatReader.SWING, _on_attack_seen)


func _register_attacks() -> void:
	_add_state(&"charge", _charge_enter, _charge_update)
	_add_state(&"drift", _drift_enter, _drift_update)
	_add_state(&"pounce", _pounce_enter, _pounce_update)


func _attack_weights(dist: float) -> Dictionary:
	var p := _player()
	var in_middle := p != null and Vector2(p.global_position.x, p.global_position.z).length() < middle
	var w := {&"charge": 3.0 + (1.0 if phase == 2 else 0.0)}
	w[&"drift"] = 2.0 if dist < 14.0 else 0.4
	w[&"pounce"] = 2.5 if in_middle else 0.5
	return w


func _on_leave_state() -> void:
	_open = false
	_hit_done = false
	_disc.visible = false
	visual.rotation.y = 0.0
	visual.scale = _rest_scale
	_tail_mat.emission_energy_multiplier = 0.3


func _on_phase2() -> void:
	pop_word("FASTER", RED)


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if health.is_dead:
		return
	_bump_cd -= delta
	_swerve_t -= delta
	_seek_t -= delta
	_wake_cd -= delta
	_tell = move_toward(_tell, 0.0, delta * 2.0)
	_run_t += delta * spd * 0.6
	_tow(delta)
	_body_hit()
	_burn(delta)
	_animate(delta)


## The top speed for this phase.
func top() -> float:
	return top_speed_p2 if phase == 2 else top_speed


## Running (not skidding, airborne, thrown): it can clash and tow.
func running() -> bool:
	var s := state_name()
	if stunned or _open or s == &"pounce" or s == &"idle" or s == &"dead":
		return false
	return spd >= 6.0


## Run: speed toward `want` (m/s), turning toward `dir` no faster than its speed allows.
func _run(delta: float, dir: Vector3, want: float, turn_mult := 1.0) -> void:
	spd = move_toward(spd, want, (accel * _speed() if want > spd else brake) * delta)
	if _swerve_t > 0.0:   # it saw you coming and it's slower: away from you
		dir = (dir + _away_from_player() * 1.6).normalized()
	elif _seek_t > 0.0:   # faster than you: into the clash
		dir = (dir + _flat_to_player().normalized() * 1.6).normalized()
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		var rate := lerpf(turn_slow, turn_fast, clampf(spd / maxf(top_speed_p2, 1.0), 0.0, 1.0)) * turn_mult
		var ang := heading.signed_angle_to(dir.normalized(), Vector3.UP)
		heading = heading.rotated(Vector3.UP, clampf(ang, -rate * delta, rate * delta)).normalized()
	velocity.x = heading.x * spd
	velocity.z = heading.z * spd
	rotation.y = atan2(-heading.x, -heading.z)


## The way round its lap from where it is (with a pull back onto the lap circle).
func _lap_dir_here() -> Vector3:
	var p := Vector3(global_position.x, 0.0, global_position.z)
	var r := p.length()
	var out := p / r if r > 0.1 else Vector3.BACK
	var tang := Vector3(out.z, 0.0, -out.x) * _lap_dir
	return (tang + out * clampf((lap_radius - r) / 6.0, -1.0, 1.0) * 0.8).normalized()


func _away_from_player() -> Vector3:
	var to := _flat_to_player().normalized()
	return Vector3(-to.z, 0.0, to.x) * _swerve_side - to * 0.5


# ---------------------------------------------------------------- recover: laps, building speed

func _recover_enter() -> void:
	super._recover_enter()
	if spd < 1.0:   # from a stop: pick the way round that heads away from you
		var p := Vector3(global_position.x, 0, global_position.z)
		_lap_dir = 1.0 if randf() < 0.5 else -1.0
		if p.length() > 1.0:
			heading = Vector3(p.z, 0, -p.x).normalized() * _lap_dir


func _recover_update(delta: float) -> void:
	_t += delta
	_run(delta, _lap_dir_here(), top())
	if not active:
		_go(&"idle")
		return
	if _t >= recover_time / _speed():
		_go(_pick_attack(_flat_to_player().length()))


# ---------------------------------------------------------------- charge

func _charge_enter() -> void:
	_begin_attack(&"charge")
	_charges_left = 2 if phase == 2 and double_charge else 1
	_step = 0


func _charge_update(delta: float) -> void:
	_t += delta
	var p := _player()
	match _step:
		0:   # rev: keeps running, trail flares, leans in
			_run(delta, _lap_dir_here(), top())
			_tell = maxf(_tell, clampf(_t / (charge_windup / _speed()), 0.0, 1.0))
			if _t >= charge_windup / _speed():
				cue.emit(&"rev")
				_aim_charge(p)
		1:   # the run at you
			var to := _target - global_position
			to.y = 0.0
			_run(delta, to, top() * 1.1, 1.4)
			_drop_wake(delta)
			if to.dot(heading) < 0.0:   # past where it aimed
				_passed += spd * delta
			if _passed >= charge_overshoot or _t > 3.5:
				_step = 2
				_t = 0.0
				_open = true
				cue.emit(&"skid")
				_log("dromo_skid", {"speed": snappedf(spd, 0.1)})
		2:   # skid: side-on, braking, open
			spd = move_toward(spd, 0.0, brake * delta)
			velocity.x = heading.x * spd
			velocity.z = heading.z * spd
			visual.rotation.y = lerp_angle(visual.rotation.y, PI * 0.42 * _lap_dir, 1.0 - exp(-12.0 * delta))
			if _t >= skid_time / _speed():
				_charges_left -= 1
				if _charges_left > 0:
					_open = false
					visual.rotation.y = 0.0
					_aim_charge(p)
				else:
					_go(&"recover")


func _aim_charge(p: Player) -> void:
	_step = 1
	_t = 0.0
	_passed = 0.0
	_target = p.global_position + p.velocity * charge_lead if p != null else global_position + heading * 20.0
	_target.y = global_position.y


# ---------------------------------------------------------------- drift: the tail sweep

func _drift_enter() -> void:
	_begin_attack(&"drift")
	_step = 0


func _drift_update(delta: float) -> void:
	_t += delta
	var p := _player()
	match _step:
		0:   # tail glows; runs at you
			_run(delta, _flat_to_player(), maxf(spd, cruise_speed))
			_tail_mat.emission_energy_multiplier = 0.3 + 3.0 * clampf(_t / drift_windup, 0.0, 1.0)
			if _t >= drift_windup / _speed():
				_step = 1
				_t = 0.0
				_hit_done = false
				cue.emit(&"skid")
		1:   # slides sideways, tail sweeping round
			spd = move_toward(spd, 0.0, brake * 0.5 * delta)
			velocity.x = heading.x * spd
			velocity.z = heading.z * spd
			var k := clampf(_t / (drift_time / _speed()), 0.0, 1.0)
			visual.rotation.y = lerp_angle(0.0, TAU * 0.9 * _lap_dir, k)
			Combat.zone_cylinder(global_position, tail_reach, global_position.y, global_position.y + 0.9)
			if not _hit_done and p != null:
				var d := p.global_position - global_position
				var low := d.y < 0.9 and p.velocity.y <= 0.5   # jumped = it passes under you
				if Vector2(d.x, d.z).length() < tail_reach and low:
					_hit_done = true
					var away := Vector3(d.x, 0, d.z).normalized()
					if _hit_player(drift_damage, away, "dromo tail"):
						p.launch(away * 10.0 + Vector3.UP * 5.0)
			if k >= 1.0:
				heading = heading.rotated(Vector3.UP, PI)   # it comes out of the spin the other way
				_lap_dir = -_lap_dir
				_go(&"recover")


# ---------------------------------------------------------------- pounce

func _pounce_enter() -> void:
	_begin_attack(&"pounce")
	_step = 0
	var p := _player()
	_target = p.global_position + p.velocity * 0.4 if p != null else Vector3.ZERO
	var flat := Vector2(_target.x, _target.z)
	if flat.length() > 30.0:   # never onto the bank
		flat = flat.normalized() * 30.0
	_target = Vector3(flat.x, 0.0, flat.y)


func _pounce_update(delta: float) -> void:
	_t += delta
	match _step:
		0:   # crouch, slowing
			spd = move_toward(spd, 0.0, brake * delta)
			velocity.x = heading.x * spd
			velocity.z = heading.z * spd
			visual.scale = _rest_scale * Vector3(1.1, 0.75, 1.1)
			_disc.visible = true
			_disc.global_position = _target + Vector3.UP * 0.05
			if _t >= pounce_windup / _speed():
				_step = 1
				_t = 0.0
				_from = global_position
				visual.scale = _rest_scale * Vector3(0.9, 1.15, 0.9)
				var d := _target - _from
				d.y = 0.0
				if d.length() > 0.5:
					heading = d.normalized()
					rotation.y = atan2(-heading.x, -heading.z)
		1:   # the arc
			var air := pounce_time / _speed()
			var k := clampf(_t / air, 0.0, 1.0)
			var at := _from.lerp(_target, k) + Vector3.UP * pounce_height * 4.0 * k * (1.0 - k)
			velocity = (at - global_position) / maxf(delta, 0.001)
			if k >= 1.0:
				velocity = Vector3.ZERO
				_land()
				_step = 2
				_t = 0.0
				_open = true
		2:   # landed: a beat open
			if _t >= 0.6 / _speed():
				_go(&"recover")


func _land() -> void:
	spd = 0.0
	_disc.visible = false
	cue.emit(&"boss_land")
	Fx.shake(0.5)
	Fx.shockwave(global_position + Vector3.UP * 0.05, pounce_radius, RED)
	Combat.zone_sphere(global_position, pounce_radius, Combat.ZONE_HOLD)
	_pulse(Vector3(1.25, 0.7, 1.25))
	var p := _player()
	if p != null and p.global_position.distance_to(global_position) < pounce_radius:
		var away := p.global_position - global_position
		away.y = 0.0
		if _hit_player(pounce_damage, away.normalized(), "dromo pounce"):
			p.launch(away.normalized() * 10.0 + Vector3.UP * 6.0)
	var r := ShockRing.new()
	r.speed = 18.0 * _speed()
	r.height = 0.6
	r.damage = pounce_ring_damage
	r.max_radius = 34.0
	r.radius = BODY_R
	r.color = RED
	r.label = "dromo ring"
	get_tree().current_scene.add_child(r)
	r.global_position = global_position + Vector3.UP * 0.02


# ---------------------------------------------------------------- running into you

func _body_hit() -> void:
	var p := _player()
	if p == null or _bump_cd > 0.0 or spd < 6.0 or state_name() == &"pounce":
		return
	var c := get_hit_capsule()
	var dist := Geometry3D.get_closest_point_to_segment(p.global_position + Vector3.UP * 0.9, c[0], c[1]).distance_to(p.global_position + Vector3.UP * 0.9)
	if dist > BODY_R * size + 0.6:
		return
	_bump_cd = 0.8
	var dmg := body_damage * spd / 20.0
	var side := p.global_position - global_position
	side.y = 0.0
	var push := (heading * 0.7 + side.normalized() * 0.5).normalized()
	if _hit_player(dmg, push, "dromo"):
		p.launch(push * body_knock * clampf(spd / 20.0, 0.6, 1.6) + Vector3.UP * 5.0)
		_log("dromo_hit", {"speed": snappedf(spd, 0.1), "dmg": roundi(dmg)})


func _hit_player(dmg: float, dir: Vector3, source: String) -> bool:
	var p := _player()
	if p == null:
		return false
	var before := p.health
	p.take_hit(dmg, dir, source)
	return p.health < before


# ---------------------------------------------------------------- damage: hide, open, clash

func get_hit_capsule() -> Array:
	var base := global_position + Vector3.UP * BODY_Y * size
	var fwd := -global_basis.z
	return [base - fwd * BACK * size, base + fwd * FRONT * size, BODY_R * size]


## Punches and sword cuts (the sword calls this). A cut while it runs is a clash.
func take_punch(amount: float, at: Vector3) -> HitResult:
	if _cutting() and running() and spd >= clash_min_speed:
		return _clash(amount, at)
	_melee = true
	var r := take_hit(amount, at)
	_melee = false
	return r


## A grapple strike or hook punch: a melee hit like any other.
func take_hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_punch(amount, at)


func _damage_mult(_at: Vector3, r: HitResult) -> float:
	var m := 1.0
	if not _melee and not stunned and not _open:
		r.armored = true   # its hide
		m = gun_mult
	if _open:
		m *= open_mult
	return m


## Is the hit being taken a sword cut (not a punch)?
func _cutting() -> bool:
	var p := _player()
	return p != null and p.sword != null and p.sword.in_hand() and p.sword.since_swing < 0.4


## Your speed against its: faster by clash_margin wins, closer = both bounce.
func _clash(amount: float, at: Vector3) -> HitResult:
	var p := _player()
	var you: float = p.sword.recent_speed()
	var it := spd
	var away := p.global_position - global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else -heading
	Fx.hitstop(0.12)
	Fx.shake(0.5)
	Fx.impact(at, p.sword.glow_color(p.sword.power_at(you)), 2.5)
	cue.emit(&"clash")
	var result := "even"
	var r: HitResult
	if you > it + clash_margin:
		result = "won"
		pop_word("CLASH!", p.sword.glow_color(p.sword.power_at(you)))
		_go(&"stunned")   # thrown: open (the hit below lands full)
		spd = 0.0
		velocity = Vector3.ZERO
		_melee = true
		r = take_hit(amount * clash_win_mult, at)
		_melee = false
	elif it > you + clash_margin:
		result = "lost"
		pop_word("OUTPACED", _glow(it))
		_hit_player(clash_loss_damage, -away, "dromo clash")
		p.launch((heading + away).normalized() * clash_loss_knock + Vector3.UP * 6.0)
		r = HitResult.new()
		r.armored = true
	else:
		pop_word("EVEN", Color(0.9, 0.95, 1.0))
		p.launch(away * 10.0 + Vector3.UP * 5.0)
		spd *= 0.4
		r = HitResult.new()
		r.armored = true
	clashes[result] += 1
	_log("dromo_clash", {"result": result, "you": snappedf(you, 0.1), "it": snappedf(it, 0.1)})
	return r


func _on_stun_fx(on: bool) -> void:
	if on:
		spd = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		visual.rotation.z = 1.2   # rolled over


# ---------------------------------------------------------------- reading you

## It saw you coming (ThreatSense): faster than you, it turns into the clash; slower, it
## swerves away. Either way its turn rate at speed limits it.
func _on_attack_seen(_kind: int, _travel: Vector3) -> void:
	var p := _player()
	if p == null or not active or not running():
		return
	var you: float = p.sword.recent_speed() if p.sword != null else p.velocity.length()
	_tell = 1.0
	if you > spd + clash_margin:
		var to := _flat_to_player()
		_swerve_side = 1.0 if heading.cross(to).y < 0.0 else -1.0   # away from the side you're on
		_swerve_t = react_time
		reacts["swerve"] += 1
	else:
		_seek_t = react_time
		reacts["seek"] += 1
	sense.acted()


# ---------------------------------------------------------------- the tow

## On your rope while it runs: it drags you (the grapple asks).
func tows() -> bool:
	return towable and running() and not health.is_dead


## While it tows, the rope doesn't reel you in to it.
func holds_rope() -> bool:
	return tows()


## 0..1: how built-up a release is (the grapple's sweet spot).
func tow_quality() -> float:
	return clampf(_tow_t / maxf(tow_build, 0.01), 0.0, 1.0)


func tow_bonus() -> float:
	return tow_boost


func _tow(delta: float) -> void:
	var p := _player()
	var g: Grapple = p.grapple if p != null else null
	if g == null or not g.is_pulling() or g.hooked_enemy() != self or not tows():
		_tow_t = 0.0
		return
	if _tow_t == 0.0:
		tow_count += 1
		_log("dromo_tow")
	_tow_t += delta
	var want := heading * spd
	var k := 1.0 - exp(-tow_grip * delta)
	p.velocity.x = lerpf(p.velocity.x, want.x, k)
	p.velocity.z = lerpf(p.velocity.z, want.z, k)
	if _tow_t >= shake_off:
		g.release()
		p.launch(p.velocity * 0.5 + Vector3.UP * 4.0)
		pop_word("SHAKEN OFF", Color(0.9, 0.95, 1.0))
		_tow_t = 0.0


# ---------------------------------------------------------------- phase 2: the burning wake

func _drop_wake(delta: float) -> void:
	if phase != 2 or not wake:
		return
	_wake_drop -= delta
	if _wake_drop > 0.0:
		return
	_wake_drop = 0.08
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.4, 0.08, 1.4)
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.35, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.05)
	mat.emission_energy_multiplier = 2.0
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_to_group("hazards")
	get_tree().current_scene.add_child(m)
	m.global_position = Vector3(global_position.x, global_position.y + 0.05, global_position.z)
	_wake.append([m, wake_time])


func _burn(delta: float) -> void:
	var p := _player()
	var keep: Array = []
	for w: Array in _wake:
		var m: Variant = w[0]
		w[1] = float(w[1]) - delta
		if not is_instance_valid(m):
			continue
		if float(w[1]) <= 0.0:
			(m as Node).queue_free()
			continue
		((m as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 2.0 * minf(float(w[1]), 1.0)
		keep.append(w)
		if p != null and _wake_cd <= 0.0:
			var d: Vector3 = p.global_position - (m as Node3D).global_position
			if Vector2(d.x, d.z).length() < 1.0 and d.y < 0.6 and d.y > -0.5:
				_wake_cd = 0.5
				_hit_player(wake_damage, Vector3.ZERO, "dromo wake")
	_wake = keep


func _exit_tree() -> void:
	for w: Array in _wake:
		if is_instance_valid(w[0]):
			(w[0] as Node).queue_free()


# ---------------------------------------------------------------- run UI

## Its speed and yours, next to the boss bar.
func status_text() -> String:
	var p := _player()
	if p == null or p.sword == null:
		return ""
	return "it %d m/s · you %d m/s" % [roundi(spd), roundi(p.sword.recent_speed())]


func is_open() -> bool:
	return _open or stunned


# ---------------------------------------------------------------- look

## Its trail colour for a speed: the sword's colours (cyan, orange at dash speed, gold at top).
func _glow(s: float) -> Color:
	var p := _player()
	if p != null and p.sword != null:
		return p.sword.glow_color(p.sword.power_at(s))
	return Color(0.3, 0.95, 1.0)


func _animate(delta: float) -> void:
	var tail_tip := _tail.global_position + _tail.global_basis.z * 2.2
	var col := _glow(spd)
	_eye_mat.emission = col
	_eye_mat.emission_energy_multiplier = 1.5 + 2.5 * _tell
	_spine_mat.emission = col
	_spine_mat.emission_energy_multiplier = 0.2 + 3.0 * clampf(spd / maxf(top_speed_p2, 1.0), 0.0, 1.0)
	if spd > 6.0 and _last_tail != Vector3.INF:
		Fx.tracer(_last_tail, tail_tip, col, 3.0 + 5.0 * _tell + spd * 0.08, 0.35)
	_last_tail = tail_tip
	# Lean into the rev, legs cycling with speed, tail swaying.
	visual.rotation.x = lerpf(visual.rotation.x, -0.18 * _tell, 1.0 - exp(-10.0 * delta))
	for i in _legs.size():
		var ph := _run_t + (PI if i % 2 == 0 else 0.0) + (0.0 if i < 2 else PI * 0.5)
		_legs[i].rotation.x = sin(ph) * clampf(spd / 10.0, 0.0, 0.9)
	if state_name() != &"drift":
		_tail.rotation.y = sin(_run_t * 0.5) * 0.25


func _build_body() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = body_color.darkened(0.35)
	_head = MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.3, 0.9, 1.2)
	_head.mesh = hb
	_head.material_override = _body_mat
	_head.position = Vector3(0, BODY_Y + 0.35, -FRONT - 0.2)
	visual.add_child(_head)
	_spine_mat = StandardMaterial3D.new()
	_spine_mat.albedo_color = body_color.darkened(0.5)   # dark: the speed colour is all you see
	_spine_mat.emission_enabled = true
	var spine := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.6, 0.25, FRONT + BACK - 0.8)
	spine.mesh = sm
	spine.material_override = _spine_mat
	spine.position = Vector3(0, BODY_Y + 0.95, (BACK - FRONT) * 0.5)
	visual.add_child(spine)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color.WHITE
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.3, 0.95, 1.0)
	_eye_mat.emission_energy_multiplier = 1.5
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.32, 0.14, 0.08)
		eye.mesh = em
		eye.material_override = _eye_mat
		eye.position = Vector3(side * 0.33, 0.12, -0.61)
		_head.add_child(eye)
	_tail = Node3D.new()
	_tail.position = Vector3(0, BODY_Y - 0.55, BACK - 0.2)   # low: you jump it
	visual.add_child(_tail)
	_tail_mat = StandardMaterial3D.new()
	_tail_mat.albedo_color = body_color.lightened(0.1)
	_tail_mat.emission_enabled = true
	_tail_mat.emission = Color(1.0, 0.4, 0.2)
	_tail_mat.emission_energy_multiplier = 0.3
	var tm := BoxMesh.new()
	tm.size = Vector3(0.45, 0.35, 2.4)
	var tail := MeshInstance3D.new()
	tail.mesh = tm
	tail.material_override = _tail_mat
	tail.position = Vector3(0, 0, 1.2)
	_tail.add_child(tail)
	for i in 4:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.3, 0.9, 0.3)
		leg.mesh = lm
		leg.material_override = dark
		var x := 0.75 * (-1.0 if i % 2 == 0 else 1.0)
		var z := -1.1 if i < 2 else 1.0
		var pivot := Node3D.new()   # the leg hangs from its hip
		pivot.position = Vector3(x, BODY_Y - 0.2, z)
		visual.add_child(pivot)
		leg.position = Vector3(0, -0.45, 0)
		pivot.add_child(leg)
		_legs.append(pivot)
	var dm := CylinderMesh.new()
	dm.top_radius = pounce_radius
	dm.bottom_radius = pounce_radius
	dm.height = 0.05
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(RED, 0.45)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc = MeshInstance3D.new()
	_disc.mesh = dm
	_disc.material_override = dmat
	_disc.top_level = true
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.visible = false
	add_child(_disc)


## Grow its body to `size`: the visual (all built inside it), the collision capsule (its own
## copy of the shape) and where the stars and words pop. The hit capsule reads size itself.
func _apply_size() -> void:
	visual.scale = _rest_scale * size
	_rest_scale = visual.scale
	var col := get_node("CollisionShape3D") as CollisionShape3D
	var cap := (col.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	cap.radius *= size
	cap.height *= size
	col.shape = cap
	col.position.y *= size
	stars_height *= size
	pop_height *= size
