class_name CameraRig
extends Camera3D
## First-person camera juice: follows the player's *interpolated* position every
## rendered frame (smooth at any refresh rate, mouse look stays instant), and
## layers on speed FOV, FOV punches, roll/tilt, recoil, landing dip and shake.

@export var player: Player
@export var head: Node3D

@export_group("FOV")
@export var base_fov := 95.0   ## your normal field of view, in degrees (the Settings slider sets this)
@export var max_fov := 120.0   ## the widest the view can get at high speed, in degrees
@export var fov_per_speed := 0.8        ## how many degrees the view widens for each m/s above your running speed (makes speed feel faster)
@export var max_speed_fov := 15.0   ## the most the view can widen from speed, in degrees
@export_range(0.0, 5.0, 0.05, "suffix:s") var fov_widen_time := 0.7   ## seconds the view takes to widen when you speed up. Less = it opens at once, more = it creeps wider
@export_range(0.0, 5.0, 0.05, "suffix:s") var fov_return_time := 0.7   ## seconds it takes to come back when you slow down. Less = it snaps back, more = it stays wide for a while
@export_range(0.0, 1.0, 0.01, "suffix:s") var fov_kick_time := 0.08   ## seconds a short kick of the view (a kill, a parry, a punch, a shot) takes to get there. Less = sharper, more = softer
@export_range(0.0, 3.0, 0.01, "suffix:s") var fov_kick_back_time := 0.33   ## seconds such a kick takes to go away again. Less = a quick twitch, more = it lingers

@export_group("Tilt")
@export var strafe_tilt_deg := 2.0   ## how far the view leans when you strafe, in degrees
@export var slide_tilt_deg := 4.0   ## how far the view leans when you slide, in degrees: to the side you slide or drift to, level straight ahead. More = you lie into it harder, 0 = no lean, below 0 = it leans away from that side
@export var wallrun_tilt_deg := 12.0   ## how far the view leans away from the wall during a wall-run, in degrees
@export var carve_strength := 0.00003   ## how much the view leans into mouse turns when you're moving fast

@export_group("Recoil")
@export var recoil_max_pitch := 0.2   ## the most the view can be kicked up by recoil
@export var recoil_max_yaw := 0.08   ## the most the view can be kicked sideways by recoil
@export var recoil_recover_firing := 1.0   ## how quickly the view settles back from recoil while you're still shooting
@export var recoil_recover := 12.0   ## how quickly the view settles back from recoil after you stop shooting

@export_group("Shake")
@export var shake_multiplier := 1.0     ## scales all screen shake (0 = no shake at all)
@export var shake_decay := 1.8   ## how quickly screen shake dies down (higher = shorter shakes)
@export var shake_offset := 0.15   ## how far the camera moves during a shake
@export var shake_angle := 0.03   ## how much the camera turns during a shake
@export var shake_roll := 0.06   ## how much the camera rolls during a shake

@export_group("Landing")
@export var dip_stiffness := 180.0   ## how quickly the view springs back up after a landing dip
@export var dip_damping := 24.0   ## how much the landing dip bounces (higher = less bounce)
@export var dip_per_fall_speed := 0.25   ## how far the view dips when you land, per m/s of fall speed (never further than Max Landing Dip)
@export_range(0.0, 20.0, 0.1, "or_greater") var max_landing_dip := 6.0   ## the most one landing can push the view down, however fast you fell. More = a long fall dips deeper than a short one, less = every hard landing dips the same. 0 = no dip

## How far the view is currently dipped from a landing (the gun reads this too).
var land_dip := 0.0

var _dip_vel := 0.0
var _fov_smooth := 0.0
var _fov_speed := 0.0
var _fov_punch := 0.0
var _fov_punch_target := 0.0
var _fov_kick_most := 0.0   # (as far as the kick now on ever goes)
var _yaw_accum := 0.0
var _carve := 0.0
var _roll := 0.0
var _jolt := Vector3.ZERO          ## pitch, yaw, roll (degrees) a hit on you knocked the view (jolt)
var _jolt_to := Vector3.ZERO
var swing_view := Vector3.ZERO   ## pitch, yaw, roll (radians) a sword swing adds to the view
var aimed := Basis.IDENTITY      ## where you look, without that turn
var swing_dip := 0.0   ## metres a sword cut drops the view (the body sinking into it)
var kicked := 0.0      ## degrees of the field of view now that are a short kick (punch_fov), not the widening
var mantle_pitch := 0.0   ## view nod while climbing a ledge (the test reads it)
var _mantle_roll := 0.0
var _recoil_pitch := 0.0
var _recoil_yaw := 0.0
var _recoil_hold := 0.0
var _trauma := 0.0
var _clock_was := 0.0      ## real time at the last frame
var _rattle := 0.0         ## degrees the view shakes while the game is frozen on a hit on you (rattle)...
var _rattle_len := 0.0     ## ...for this many real seconds...
var _rattle_left := 0.0    ## ...of which this many are left
var _shake_t := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	top_level = true
	var parent := get_parent() as Node3D
	if parent != null:   # start at the head, not the world origin, for the first rendered frame
		global_transform = parent.global_transform
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = base_fov
	_fov_smooth = fov
	_noise.frequency = 0.5
	Fx.shake_requested.connect(add_trauma)


## Which way you slide, as you look: -1 = left, 0 = straight ahead or back, 1 = right.
func _slide_side() -> float:
	var go := Vector3(player.velocity.x, 0.0, player.velocity.z)
	return clampf(go.dot(player.global_basis.x) / go.length(), -1.0, 1.0) if go.length() > 0.5 else 0.0


func _process(delta: float) -> void:
	# Real time so shake keeps rattling during hit-stop. (Off the clock, not delta / time scale: in the frame a freeze
	# starts, delta is still a full one, and the whole shake was over at once.)
	var real_delta := clampf(Fx.now() - _clock_was, 0.0, 0.1)
	_clock_was = Fx.now()
	_spring_dip(delta)
	_widen(delta)
	_lean(delta)
	_follow_climb(delta)
	_settle_recoil(delta)
	var knocked := _knock(delta, real_delta)
	_trauma = maxf(_trauma - real_delta * shake_decay, 0.0)
	_shake_t += real_delta * 45.0
	var side := _shake(_shake_t, 0.0)
	var up := _shake(0.0, _shake_t)
	h_offset = side * shake_offset
	v_offset = up * shake_offset
	var euler := Vector3(
		head.rotation.x + _recoil_pitch + mantle_pitch + swing_view.x + knocked.x + up * shake_angle,
		player.rotation.y + _recoil_yaw + swing_view.y + knocked.y + side * shake_angle,
		_roll + _mantle_roll + swing_view.z + knocked.z + _shake(_shake_t, 77.0) * shake_roll)
	var origin := player.get_global_transform_interpolated().origin + Vector3(0.0, head.position.y - land_dip - swing_dip, 0.0)
	global_transform = Transform3D(Basis.from_euler(euler), origin)
	aimed = Basis.from_euler(euler - swing_view)


## The landing dip: a damped spring, stepped in small slices: one long frame (a loading
## hitch) in a single step blows the spring up and flings the camera through the floor.
func _spring_dip(delta: float) -> void:
	var left := minf(delta, 0.25)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		_dip_vel += (-dip_stiffness * land_dip - dip_damping * _dip_vel) * dt
		land_dip += _dip_vel * dt
		left -= dt


## The field of view: wider with the speed you keep up (a dash's burst doesn't count), plus the short kicks (punch_fov),
## narrower while you aim.
func _widen(delta: float) -> void:
	var speed := player.dash.pre_dash_speed if player.is_dashing() else player.get_horizontal_speed()
	_fov_speed = lerpf(_fov_speed, speed, 1.0 - exp(-_fov_rate(5.0, 0.7, fov_widen_time if speed > _fov_speed else fov_return_time) * delta))
	var target_fov := base_fov + (clampf((_fov_speed - player.run_speed) * fov_per_speed, 0.0, max_speed_fov) \
		+ player.move_feel.fast_view * player.move_feel.past(_fov_speed, player.run_speed + max_speed_fov / maxf(fov_per_speed, 0.01))) * player.move_feel.move_feel
	_fov_smooth = lerpf(_fov_smooth, target_fov, 1.0 - exp(-_fov_rate(6.0, 0.7, fov_widen_time if target_fov > _fov_smooth else fov_return_time) * delta))
	var there := _fov_rate(30.0, 0.08, fov_kick_time)
	var back := _fov_rate(7.0, 0.33, fov_kick_back_time)
	_fov_punch = lerpf(_fov_punch, _fov_punch_target, 1.0 - exp(-there * delta))
	_fov_punch_target = lerpf(_fov_punch_target, 0.0, 1.0 - exp(-back * delta))
	var as_far := _kick_peak(30.0, 7.0) / _kick_peak(there, back)   # (slower or faster, a kick goes as far as ever)
	kicked = clampf(_fov_punch * as_far, -_fov_kick_most, _fov_kick_most)
	fov = minf(_fov_smooth + kicked, max_fov) * player.aim_fov_mult()   # (aiming narrows it: what your weapons say)


## The view leans: into fast turns, to the side you strafe or slide to, away from the wall you run on.
func _lean(delta: float) -> void:
	var yaw_rate := _yaw_accum / maxf(delta, 0.0001)
	_yaw_accum = 0.0
	var carve_target := 0.0
	if player.sliding or player.get_horizontal_speed() > player.run_speed + 3.0:
		carve_target = clampf(-yaw_rate * carve_strength, -0.12, 0.12)
	_carve = lerpf(_carve, carve_target, 1.0 - exp(-6.0 * delta))
	var tilt := -Input.get_axis("move_left", "move_right") * deg_to_rad(strafe_tilt_deg) + _carve
	if player.sliding:
		tilt -= deg_to_rad(slide_tilt_deg) * _slide_side()
	if player.wallrun.active():
		tilt += -player.wallrun.wall_normal.dot(player.global_basis.x) * deg_to_rad(wallrun_tilt_deg)
	_roll = lerpf(_roll, tilt, 1.0 - exp(-10.0 * delta))


## A ledge climb: look down at the grab, up a little as you come over the top, roll toward
## the climbing hand. Offsets only: where you aim never moves.
func _follow_climb(delta: float) -> void:
	var want_pitch := 0.0
	var want_roll := 0.0
	if player.mantle.active() and player.mantle.mantle_feel:
		var mt := player.mantle.phase_t()
		var wave := -sin(TAU * mt)   # down first half, up second half
		want_pitch = deg_to_rad(player.mantle.mantle_nod_deg) * player.mantle.shortened() * (wave if wave < 0.0 else wave * 0.4)
		want_roll = deg_to_rad(player.mantle.mantle_roll_deg) * player.mantle.shortened() * sin(PI * mt) * player.mantle.mantle_side
	mantle_pitch = lerpf(mantle_pitch, want_pitch, 1.0 - exp(-28.0 * delta))
	_mantle_roll = lerpf(_mantle_roll, want_roll, 1.0 - exp(-28.0 * delta))


## Recoil barely recovers while firing, snaps back when you stop.
func _settle_recoil(delta: float) -> void:
	_recoil_hold -= delta
	var rec := recoil_recover_firing if _recoil_hold > 0.0 else recoil_recover
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-rec * delta))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, 1.0 - exp(-rec * delta))


## What hits on you do to the view now (pitch, yaw, roll in radians): knocked aside (jolt), and shaken while the game is
## frozen on one (rattle).
func _knock(delta: float, real_delta: float) -> Vector3:
	_jolt = _jolt.lerp(_jolt_to, 1.0 - exp(-35.0 * delta))
	_jolt_to = _jolt_to.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
	var knocked := _jolt * (PI / 180.0)
	if _rattle_left > 0.0:   # (real seconds: the game is frozen)
		_rattle_left -= real_delta
		var t := _rattle_len - _rattle_left
		var most := deg_to_rad(_rattle) * clampf(_rattle_left / _rattle_len, 0.0, 1.0)
		knocked += Vector3(cos(t * 150.0) * 0.5, cos(t * 190.0), sin(t * 170.0)) * most
	return knocked


## The screen shake at this place of the noise (each way it shakes has its own line through it): -1..1, more the more trauma
## there is.
func _shake(x: float, y: float) -> float:
	return _noise.get_noise_2d(x, y) * (_trauma * _trauma)


# ---------------------------------------------------------------- Shaking, kicking, dipping it

func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount * shake_multiplier, 1.0)


func add_recoil(pitch: float, yaw: float) -> void:
	_recoil_pitch = minf(_recoil_pitch + pitch, recoil_max_pitch)
	_recoil_yaw = clampf(_recoil_yaw + yaw, -recoil_max_yaw, recoil_max_yaw)
	_recoil_hold = 0.12


## Knocked aside for a moment (pitch, yaw, roll in degrees): it snaps there and comes back.
func jolt(degrees: Vector3) -> void:
	_jolt_to = (_jolt_to + degrees).limit_length(20.0)


## Shakes hard from side to side for `seconds` (real ones: it goes on while the game is frozen), less and less.
func rattle(degrees: float, seconds: float) -> void:
	if degrees <= 0.0 or seconds <= 0.0:
		return
	_rattle = degrees
	_rattle_len = seconds
	_rattle_left = seconds


# How fast the view eases so it's most of the way there in `seconds`: `usual` is the rate that takes `usual_time`.
static func _fov_rate(usual: float, usual_time: float, seconds: float) -> float:
	return usual * usual_time / maxf(seconds, 0.002)


# How much of a kick you get to see: it's already going away while it comes (`there`, `back`: how fast).
static func _kick_peak(there: float, back: float) -> float:
	if absf(there - back) < 0.01 * there:
		return exp(-1.0)
	return pow(back / there, back / (there - back))


func punch_fov(amount: float) -> void:
	# Positive = kick outward (speed), negative = zoom in (finisher); the bigger one wins.
	_fov_punch_target = maxf(_fov_punch_target, amount) if amount >= 0.0 else minf(_fov_punch_target, amount)
	_fov_kick_most = absf(_fov_punch_target) * 0.75


func land_impulse(fall_speed: float) -> void:
	dip(fall_speed * dip_per_fall_speed, max_landing_dip)


## The view dips and springs back (`push`: how hard it's pushed down, `most` at most).
func dip(push: float, most := 6.0) -> void:
	_dip_vel += clampf(push, 0.0, most)


func add_look_delta(mouse_x: float) -> void:
	_yaw_accum += mouse_x


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Camera"   ## its section in the Lab (F1)
var lab_tab := "Camera & controls"   ## the Lab tab that section sits in
