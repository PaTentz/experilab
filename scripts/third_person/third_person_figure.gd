class_name ThirdPersonFigure
extends WholeBody
## The hunter as you see him in third person: the same body your friends see online (WholeBody), moved by poses of his own, made to be seen from close by.
## Each frame it picks how he should stand for what he does (_wanted: BodyPose files), and every part of him goes there on a spring of its own: his hips
## first, then his chest, then his arms and the sword, so nothing stops all at once. On top of that: a stride whose feet stay where they stand on the
## floor (ThirdPersonStride), turns in the air, his trunk going along with each cut, and a coat with weight.

const POSES := "res://resources/third_person/poses/%s.tres"
const NAMES: Array[StringName] = [&"ready", &"rest", &"run", &"skid", &"jump", &"float", &"fall", &"reach", &"land", &"dash", &"slide", &"slam", &"slam_land",
	&"hook_throw", &"hook_fly", &"tuck", &"wall_run", &"cut_to_left", &"cut_to_right", &"cut_up", &"cut_down", &"punch", &"air_to_left", &"air_to_right", &"guard", &"low", &"dead"]

## How each part follows: x = how quickly (1/s), y = how much it swings past (1 = not at all, less = more).
const FOLLOWS := {
	BodyPose.HIPS_AT: Vector2(24.0, 0.78), BodyPose.HIPS: Vector2(24.0, 0.8), BodyPose.CHEST: Vector2(19.0, 0.66), BodyPose.HEAD: Vector2(18.0, 0.9),
	BodyPose.TILT: Vector2(20.0, 0.75), BodyPose.FOOT_R: Vector2(28.0, 0.95), BodyPose.FOOT_L: Vector2(26.0, 0.95), BodyPose.TOES: Vector2(28.0, 1.0),
	BodyPose.KNEE_R: Vector2(24.0, 1.0), BodyPose.KNEE_L: Vector2(24.0, 1.0), BodyPose.SWORD_AT: Vector2(17.0, 0.62), BodyPose.SWORD_POINTS: Vector2(14.0, 0.52),
	BodyPose.SWORD_EDGE: Vector2(16.0, 1.0), BodyPose.LEFT_AT: Vector2(15.0, 0.6), BodyPose.LEFT_POINTS: Vector2(14.0, 0.65),
}
const CALM_AFTER := 4.0     ## seconds without doing anything before he takes the sword on his shoulder
const COAT := Vector2(9.5, 0.42)   ## how quickly his coat follows, and how much it swings past (as FOLLOWS)
const HEAD_TURNS := 1.25    ## how far his head turns from his chest (radians)

## What he does now: what WholeBody knows, and what only you see of yourself.
class Doing:
	extends WholeBody.State
	var look := 0.0               ## the way you look, from the way he faces (radians, + = to his left)
	var dead := false
	var slamming := false
	var pulled := false           ## the hook has hold and takes him along
	var lands_in := 9.0           ## (falling) seconds till he is down
	var turning := 0.0            ## how fast he turns (radians a second, + = to his left)
	var busy := 0.0               ## seconds since he last did anything

@export_group("How he moves")
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast every part of him gets into a new pose. More = sharper, robotic if far too much; less = heavier, he floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much his arms, sword and chest swing past where they go and settle. 0 = he stops dead, more = he's looser
@export var longest_step := 1.12   ## metres his foot stays on the floor under him in a run: with it the stride fits his speed and his feet don't slide

var stride := ThirdPersonStride.new()
var flips := 0                ## (tests) how many turns in the air he made

var _pose := {}               ## name -> its parts
var _paces := {}              ## name -> how fast he gets into it
var _want := PackedVector3Array()
var _want_quick := 1.0
var _now := PackedVector3Array()      ## where every part of him is
var _going := PackedVector3Array()    ## ...and how fast it moves
var _doing: Doing
var _steps := 0.0             ## 0..1: his feet are the stride's
var _landed := 9.0            ## seconds since he landed...
var _landed_hard := 0.0       ## ...and how hard (0..1)
var _slammed := 9.0
var _slid := 9.0              ## seconds since a slide ended
var _braked := 9.0            ## seconds since he stopped, or turned right round, out of a run
var _brake := 0.0
var _was_flat := Vector3.ZERO
var _flip_axis := Vector3.RIGHT
var _flip_far := 0.0          ## radians the turn in the air goes round (0: none)
var _flip_t := 0.0
var _flip_len := 0.5
var _wind := Vector3.ZERO     ## the pull on his coat, in the world, and how fast it changes
var _wind_going := Vector3.ZERO
var _turned := Basis.IDENTITY   ## all of him: how he's turned round his hips now
var _blade_at := Transform3D.IDENTITY
var _spin := GuardSpin.new()
var _guard_was := false


func _init() -> void:
	for n in NAMES:
		var p := BackgroundReader.here(POSES % n) as BodyPose
		_pose[n] = p.parts()
		_paces[n] = p.quick


## He was put somewhere: into his pose at once, no springs.
func fresh() -> void:
	_fresh = true
	_landed = 9.0
	_slammed = 9.0
	_braked = 9.0
	_flip_far = 0.0
	_was_flat = Vector3.ZERO


# ---------------------------------------------------------------- what happens to him (ThirdPersonBody tells)

func landed(fall_speed: float) -> void:
	_landed = 0.0
	_landed_hard = clampf(inverse_lerp(3.0, 24.0, fall_speed), 0.0, 1.0)
	_flip_far = 0.0


func slam_landed() -> void:
	_slammed = 0.0
	_landed = 9.0
	_flip_far = 0.0


## A turn in the air: round `axis` (his own space), so many times, in so many seconds.
func flip(axis: Vector3, times: float, seconds: float) -> void:
	_flip_axis = axis.normalized()
	_flip_far = times * TAU
	_flip_t = 0.0
	_flip_len = seconds
	flips += 1


func flipping() -> bool:
	return _flip_far != 0.0


# ---------------------------------------------------------------- every frame

func stand(s: WholeBody.State, delta: float) -> void:
	_s = s
	_doing = s as Doing
	_delta = delta
	_clock += delta
	var going := global_basis.orthonormalized().inverse() * s.velocity / size
	var flat := Vector3(going.x, 0.0, going.z)
	_landed += delta
	_slammed += delta
	_slid = 0.0 if s.sliding else _slid + delta
	_braked += delta
	_notice_brakes(delta)
	_aim = _near(_aim, s.aim, 14.0, delta)
	_fast = _near(_fast, smoothstep(5.0, 14.0, flat.length()) * (1.0 if s.on_floor or s.wall != 0.0 else 0.4), 8.0, delta)
	_guard = move_toward(_guard, 1.0 if s.guard else 0.0, delta / 0.10) if not _fresh else (1.0 if s.guard else 0.0)
	_wanted(going, flat)
	_with_cut()
	_follow(delta)
	_step(flat, delta)
	_whole(delta)
	_bones()
	_coat(going, delta)
	_legs()
	_weapon()


## A run that ends, or turns right round: he brakes.
func _notice_brakes(_d: float) -> void:
	var flat := Vector3(_s.velocity.x, 0.0, _s.velocity.z)
	if _s.on_floor and not _s.sliding and _was_flat.length() > 6.0 and _landed > 0.1:
		if flat.length() < 2.0:
			_braked = 0.0
			_brake = 1.0
		elif flat.normalized().dot(_was_flat.normalized()) < -0.3:
			_braked = 0.0
			_brake = 0.75
	_was_flat = flat


# ---------------------------------------------------------------- which way he should stand

func _take(pose: StringName) -> void:
	_want = (_pose[pose] as PackedVector3Array).duplicate()
	_want_quick = _paces[pose]


func _blend(pose: StringName, k: float) -> void:
	if k <= 0.0:
		return
	_want = BodyPose.mix(_want, _pose[pose], minf(k, 1.0))
	_want_quick = lerpf(_want_quick, _paces[pose], minf(k, 1.0))


func _wanted(going: Vector3, flat: Vector3) -> void:
	var d := _doing
	var speed := flat.length()
	if d.dead:
		_take(&"dead")
	elif d.sliding:
		_take(&"slide")
	elif d.slamming:
		_take(&"slam")
	elif d.dash > 0.5:
		_take(&"dash")
	elif d.wall != 0.0:
		_take(&"wall_run")
		_want[BodyPose.TILT] = Vector3(0.0, 0.0, deg_to_rad(38.0) * d.wall)   # (his feet on the wall, the rest of him away from it)
		_want[BodyPose.HIPS_AT] += Vector3(-0.17 * d.wall, 0.0, 0.0)
	elif d.pulled and d.rope is Vector3:
		_take(&"hook_fly")
		var to := global_basis.orthonormalized().inverse() * ((d.rope as Vector3) - global_position - Vector3.UP * 1.3)
		var up := Vector3.UP.slerp(to.normalized(), 0.8) if to.length() > 0.5 and to.normalized().y > -0.95 else Vector3.UP
		var q := Quaternion(Vector3.UP, up.normalized())
		_want[BodyPose.TILT] = q.get_axis() * q.get_angle() if q.get_angle() > 0.001 else Vector3.ZERO
	elif not d.on_floor:
		_in_the_air(going, flat)
	elif d.low:
		_take(&"low")
	elif speed > 0.6:
		_take(&"run")
		_blend(&"ready", 1.0 - smoothstep(1.0, 6.0, speed))
		var lean := clampf(d.turning * speed * 0.011, -0.36, 0.36)   # (into the turn)
		_want[BodyPose.CHEST].z += lean
		_want[BodyPose.HIPS].z += lean * 0.8
		var more := clampf((speed - 10.0) / 25.0, 0.0, 1.0)   # (faster: lower and further forward)
		_want[BodyPose.CHEST].x -= 0.28 * more
		_want[BodyPose.HIPS].x -= 0.14 * more
		var up := 1.0 - smoothstep(0.04, 0.30, _slid)   # (out of a slide he comes up over a few steps)
		_want[BodyPose.HIPS_AT].y -= 0.20 * up
		_want[BodyPose.CHEST].x -= 0.35 * up
	else:
		_take(&"ready")
		_blend(&"rest", smoothstep(CALM_AFTER, CALM_AFTER + 0.6, d.busy))
	if d.guard and not d.sliding and d.dash < 0.5:
		if d.on_floor and speed < 0.6:
			_blend(&"guard", 1.0)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"guard"], 1.0, [BodyPose.CHEST, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
	if d.rope is Vector3 and not d.pulled and d.on_floor and not d.sliding:
		if speed < 0.6:
			_blend(&"hook_throw", 1.0)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"hook_throw"], 0.8, [BodyPose.CHEST])
	if d.on_floor and not d.sliding and not d.dead and d.dash < 0.5:
		var stands := 1.0 - smoothstep(1.0, 6.0, speed)
		_blend(&"skid", _brake * (1.0 - smoothstep(0.10, 0.26, _braked)))
		if _slammed < 0.6:
			_blend(&"slam_land", (1.0 - smoothstep(0.26, 0.56, _slammed)) if stands > 0.5 else (1.0 - smoothstep(0.03, 0.18, _slammed)))
		elif _landed < 0.5:
			var over := lerpf(0.10, 0.24, _landed_hard) * lerpf(0.55, 1.0, stands)
			_blend(&"land", (0.25 + 0.75 * _landed_hard) * lerpf(0.6, 1.0, stands) * (1.0 - smoothstep(over * 0.4, over * 1.7, _landed)))
	if d.sliding or d.pulled or (d.on_floor and speed < 0.6 and not d.dead):
		_alive(1.0 if d.sliding or d.pulled else 0.45)
	if _carry.aims:   # (a gun: his chest as that gun is carried)
		_want[BodyPose.CHEST].y = -deg_to_rad(_carry.chest_turn)
		_want[BodyPose.CHEST].x *= 0.55


## Held for long, a pose isn't frozen: his chest, his head and his free arm go a little, each in its own time. At rest his weight goes from one leg to
## the other.
func _alive(k: float) -> void:
	var t := _clock
	_want[BodyPose.CHEST] += Vector3(0.035 * sin(t * 2.3), 0.05 * sin(t * 1.7 + 1.0), 0.03 * sin(t * 1.3 + 2.0)) * k
	_want[BodyPose.HEAD] += Vector3(0.03 * sin(t * 1.9 + 0.5), 0.05 * sin(t * 1.1 + 2.4), 0.03 * sin(t * 1.5)) * k
	_want[BodyPose.LEFT_AT] += Vector3(0.02 * sin(t * 2.1), 0.035 * sin(t * 2.7 + 1.5), 0.03 * sin(t * 1.9)) * k
	_want[BodyPose.SWORD_AT] += Vector3(0.0, 0.015 * sin(t * 2.0 + 0.7), 0.015 * sin(t * 1.6)) * k
	var calm := smoothstep(CALM_AFTER, CALM_AFTER + 0.6, _doing.busy) if _doing.on_floor and not _doing.sliding else 0.0
	var side := sin(t * 0.55) * calm
	_want[BodyPose.HIPS_AT].x += 0.035 * side
	_want[BodyPose.HIPS].z -= 0.05 * side
	_want[BodyPose.CHEST].z += 0.045 * side


func _in_the_air(going: Vector3, flat: Vector3) -> void:
	_take(&"float")
	_blend(&"jump", smoothstep(3.0, 18.0, going.y))
	_blend(&"fall", smoothstep(3.0, 18.0, -going.y))
	_blend(&"reach", 1.0 - smoothstep(0.08, 0.20, _doing.lands_in))
	var ahead := clampf(-flat.z / 30.0, -0.6, 1.0)
	_want[BodyPose.CHEST].x -= 0.35 * ahead
	_want[BodyPose.HIPS].x -= 0.25 * ahead
	var t := _clock * 3.4   # (his arms and legs keep him level: nobody hangs still in the air)
	var tread := Vector3(0.0, 0.05 * sin(t), 0.09 * cos(t))
	_want[BodyPose.FOOT_R] += tread
	_want[BodyPose.FOOT_L] -= tread
	_want[BodyPose.LEFT_AT] += Vector3(0.0, 0.07 * sin(t * 0.8), 0.05 * cos(t * 0.8))
	_want[BodyPose.SWORD_AT] += Vector3(0.0, 0.05 * cos(t * 0.7), 0.04 * sin(t * 0.7))
	_want[BodyPose.CHEST].y += 0.07 * sin(t * 0.8)
	if flipping():
		_blend(&"tuck", sin(PI * clampf(_flip_t / _flip_len, 0.0, 1.0)) * 1.4)


## A cut takes his whole body along: the way the blade goes, whatever line it's set to.
func _with_cut() -> void:
	var s := _s
	if s.act == "punch" and s.act_t < s.act_length and not s.sliding:   # (all of him behind the fist)
		var hits := 1.0 - smoothstep(0.5, 1.0, s.act_t / s.act_length)
		if s.on_floor and Vector2(s.velocity.x, s.velocity.z).length() < 6.0:
			_blend(&"punch", hits)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"punch"], hits, [BodyPose.CHEST])
		return
	if s.act != "swing" or s.act_t >= s.act_length or _path == null or s.swing == null:
		return
	var side := _path.plane(s.swing).side   # (where the blade starts)
	var across := absf(side.x)
	var share := across / maxf(across + absf(side.y), 0.01)
	var cut: PackedVector3Array = _pose[&"cut_to_left"] if side.x > 0.0 else _pose[&"cut_to_right"]
	cut = BodyPose.mix(cut, _pose[&"cut_down"] if side.y > 0.0 else _pose[&"cut_up"], (1.0 - share) * (1.0 if side.y > 0.0 else 0.75))
	var k := 1.0 - smoothstep(0.55, 1.0, s.act_t / s.act_length)
	var stands := s.on_floor and Vector2(s.velocity.x, s.velocity.z).length() < 6.0
	if s.sliding:   # (lying back: only his shoulders go along)
		_want[BodyPose.CHEST].y += cut[BodyPose.CHEST].y * 0.6 * k
		return
	if stands:
		_want = BodyPose.mix(_want, cut, k)
	else:
		_want = BodyPose.mix_some(_want, cut, k, [BodyPose.CHEST, BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
		_want = BodyPose.mix_some(_want, cut, k * 0.5, [BodyPose.HIPS])
		if not s.on_floor and s.wall == 0.0:   # (nothing to stand on: his legs go against the cut)
			_want = BodyPose.mix_some(_want, _pose[&"air_to_left" if side.x > 0.0 else &"air_to_right"], k, [BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L])
	_want_quick = lerpf(_want_quick, 3.0, k)


# ---------------------------------------------------------------- how he gets there

func _follow(delta: float) -> void:
	if _fresh or _now.size() != BodyPose.PARTS:
		_now = _want.duplicate()
		_going = PackedVector3Array()
		_going.resize(BodyPose.PARTS)
		return
	if delta <= 0.0:
		return
	for i in BodyPose.PARTS:
		var f: Vector2 = FOLLOWS[i]
		var w := f.x * _want_quick * snappiness
		var z := clampf(1.0 - (1.0 - f.y) * looseness, 0.2, 1.0)
		var was := _now[i] - _want[i]
		var v := _going[i]
		if z > 0.98:
			var e := exp(-w * delta)
			var c := v + was * w
			_now[i] = _want[i] + (was + c * delta) * e
			_going[i] = (v - c * w * delta) * e
		else:
			var wd := w * sqrt(1.0 - z * z)
			var e := exp(-z * w * delta)
			var cs := cos(wd * delta)
			var sn := sin(wd * delta) / wd
			_now[i] = _want[i] + (was * cs + (v + was * z * w) * sn) * e
			_going[i] = (v * cs - (v * z * w + was * w * w) * sn) * e


## Running: his feet are the stride's, and the rest of him goes with them.
func _step(flat: Vector3, delta: float) -> void:
	var s := _s
	var runs := (s.on_floor or s.wall != 0.0) and not s.sliding and not s.low and not _doing.dead and s.dash < 0.5 and flat.length() > 0.6 and _braked > 0.12
	_steps = move_toward(_steps, 1.0 if runs else 0.0, delta / (0.05 if runs else 0.07)) if not _fresh else float(runs)
	if runs:
		stride.go(flat, longest_step, delta)
	var k := smoothstep(0.0, 1.0, _steps)
	if k <= 0.0:
		_sway = 0.0
		return
	var fast := smoothstep(2.0, 10.0, flat.length())
	var hip := stride.hip * fast
	_now[BodyPose.HIPS_AT] += hip * k
	for i in 2:
		_now[BodyPose.FOOT_R + i] = _now[BodyPose.FOOT_R + i].lerp(stride.foot[i], k)
	var toes := _now[BodyPose.TOES]
	_now[BodyPose.TOES] = Vector3(lerpf(toes.x, stride.toe[0], k), lerpf(toes.y, stride.toe[1], k), toes.z)
	_sway = stride.swing * fast * k

var _sway := 0.0    ## -1..1: which leg is ahead (1 = his right one)


## All of him, round his hips: leaning off a wall, along the chain, turning over in the air.
func _whole(delta: float) -> void:
	var t := _now[BodyPose.TILT]
	var b := Basis(t.normalized(), t.length()) if t.length() > 0.0005 else Basis.IDENTITY
	if flipping():
		_flip_t += delta
		var f := clampf(_flip_t / _flip_len, 0.0, 1.0)
		b = b * Basis(_flip_axis, _flip_far * (1.0 - pow(1.0 - f, 1.7)))
		if f >= 1.0:
			_flip_far = 0.0
	_turned = b
	var at := _now[BodyPose.HIPS_AT] * size
	figure.transform = Transform3D(b.scaled_local(Vector3.ONE * size), at - b * at)


func _bones() -> void:
	var fast := _sway
	_hips = _now[BodyPose.HIPS] + Vector3(0.0, 0.20 * fast, 0.05 * fast)
	_lean = _now[BodyPose.CHEST] + Vector3(0.0, -0.24 * fast, -0.03 * fast)
	var breath := sin(_clock * 1.7)
	if _doing.pitch != 0.0 and not _doing.dead:
		_lean.x += _doing.pitch * (0.16 if _doing.pitch < 0.0 else 0.26) * (1.0 if _s.on_floor else 0.5)
	_lean.x += breath * 0.012 * (1.0 - _steps)
	legs.turn = _hips.y
	legs.hip = _now[BodyPose.HIPS_AT] + Vector3(0.0, breath * 0.004 * (1.0 - _steps), 0.0)
	var bp := _leaning(_hips)
	var bc := _leaning(_lean)
	_pelvis = Transform3D(bp, legs.hip)
	_waist = Transform3D(bp.slerp(bc, 0.5), _pelvis * (WAIST - PELVIS))
	_chest = Transform3D(bc, _waist * (CHEST - WAIST) + Vector3(0.0, breath * 0.004, 0.0))
	_head = Transform3D(_looks(bc), _chest * (NECK - CHEST))
	_chest_in = _chest.affine_inverse()
	_bone(0, _pelvis, PELVIS)
	_bone(1, _waist, WAIST)
	_bone(2, _chest, CHEST)
	_bone(3, _head, NECK)


## His head: where you look, as far as a neck goes; right behind him he looks ahead.
func _looks(chest: Basis) -> Basis:
	var d := _doing
	var yaw := clampf(d.look, -1.3, 1.3) * (1.0 - smoothstep(1.9, 2.5, absf(d.look)))
	var want := _turned.inverse() * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(d.pitch * 0.9, -1.0, 0.6) + (0.35 if _s.drinking else 0.0))
	var h := _now[BodyPose.HEAD]
	var k := clampf(_now[BodyPose.TOES].z, 0.0, 1.0)
	var q := chest.get_rotation_quaternion()
	var to := want.orthonormalized().get_rotation_quaternion()
	var off := q.angle_to(to)
	to = q.slerp(to, k * (minf(off, HEAD_TURNS) / maxf(off, 0.001)))
	_head_q = to if _fresh else _head_q.slerp(to, 1.0 - exp(-22.0 * _delta))
	return Basis(_head_q) * Basis.from_euler(h)

var _head_q := Quaternion.IDENTITY


## His coat: the wind of where he goes and its own weight, whichever way up he is, and it swings on when he stops.
func _coat(_g: Vector3, delta: float) -> void:
	var v := _s.velocity / size
	var pull := (-v * 0.105).limit_length(2.3) + Vector3(0.05 * sin(_clock * 0.9), 0.0, 0.05 * sin(_clock * 1.3))
	if _fresh:
		_wind = pull
		_wind_going = Vector3.ZERO
	elif delta > 0.0:
		var w := COAT.x * (1.7 if pull.length() > _wind.length() else 1.0)   # (quick to fly up, slow to come down)
		var wd := w * sqrt(1.0 - COAT.y * COAT.y)
		var e := exp(-COAT.y * w * delta)
		var was := _wind - pull
		var cs := cos(wd * delta)
		var sn := sin(wd * delta) / wd
		_wind = pull + (was * cs + (_wind_going + was * COAT.y * w) * sn) * e
		_wind_going = (_wind_going * cs - (_wind_going * COAT.y * w + was * w * w) * sn) * e
	var here := (global_basis.orthonormalized() * _turned).inverse()
	_blow = here * (_wind + Vector3.DOWN) + Vector3.UP + Vector3(0.0, 0.0, 0.08)   # (the cloth hangs down his body: what pulls it any other way)
	var upright := _s.on_floor and _turned.y.y > 0.98
	var hang := Transform3D(Basis(Vector3.UP, _hips.y * 0.6), Vector3.ZERO)
	hang.origin = _pelvis.origin - hang.basis * PELVIS
	var floor_at := -hang.origin.y + 0.01 if upright else -1000.0
	var blow := hang.basis.inverse() * _blow
	tails.transform = hang
	tails.set_instance_shader_parameter(&"blow", blow)
	tails.set_instance_shader_parameter(&"ground", floor_at)
	for f in flaps:
		f.transform = hang
		f.set_instance_shader_parameter(&"blow", Vector3(blow.x * 0.15, maxf(blow.y, 0.0) * 0.5, -maxf(blow.y, 0.0) * 0.3))
		f.set_instance_shader_parameter(&"ground", floor_at)
	var up := Basis(Vector3.UP, _lean.y)
	strips.transform = Transform3D(up, _chest * (STRIPS - CHEST) - up * STRIPS_TOP)
	strips.set_instance_shader_parameter(&"blow", up.inverse() * _blow)
	strips.set_instance_shader_parameter(&"ground", -strips.position.y + 0.01 if upright else -1000.0)


func _legs() -> void:
	for i in 2:
		var g: float = [1.0, -1.0][i]
		var top := _pelvis * Vector3(g * BodyLegs.HIP_WIDE, 0.0, 0.0)
		var ankle := _now[BodyPose.FOOT_R + i] + Vector3(0.0, BodyLegs.ANKLE, 0.0)
		ankle = top + (ankle - top).limit_length(WholeLegs.REACH * 0.995)
		var way := _now[BodyPose.KNEE_R + i].lerp(Vector3(g * 0.12, 0.1, -1.0), _steps)
		way = Basis(Vector3.UP, _hips.y * 0.5) * way
		var kn := BodyArm.bent(top, ankle, BodyLegs.THIGH, BodyLegs.SHIN, way)
		var bulge := kn - (top + ankle) * 0.5
		if bulge.length() < 0.01:
			bulge = way
		var b := 8 + i * 4
		_put(b, BodyArm.limb(top, kn, bulge, 1.0))
		_put(b + 1, BodyArm.limb(kn, ankle, bulge, 1.0))
		var out := atan2(-way.x, -way.z) * 0.8   # (his foot points where his knee does)
		var toe := _now[BodyPose.TOES][i]
		var foot := Basis(Vector3.UP, out) * Basis(Vector3.RIGHT, toe)
		var leg := (kn - ankle).normalized()
		var off := foot.y.angle_to(leg)
		if off > 0.75:   # (never bent further from the shin than an ankle goes)
			foot = Basis(foot.y.cross(leg).normalized(), off - 0.75) * foot
		_put(b + 2, Transform3D(foot, ankle))
		_put(b + 3, Transform3D(Basis(Quaternion(foot.y, leg)) * foot, ankle))   # (its shaft stays round his shin)
		flaps[i].set_instance_shader_parameter(&"leg", (flaps[i].basis.inverse() * (kn - top)).normalized())


# ---------------------------------------------------------------- his hands

## The blade: at rest where the pose has it, in a cut on the cut's own line (the one that hits), in the guard across him.
func _blade() -> Transform3D:
	var at := _now[BodyPose.SWORD_AT] + Vector3(0.0, -0.02 * absf(_sway), 0.05 * _sway)
	var rest := Transform3D(_chest.basis * BladePose.edge_on(_now[BodyPose.SWORD_POINTS], _now[BodyPose.SWORD_EDGE]), _half() + _chest.basis * at)
	if _path == null:
		return rest
	var out := rest
	var guards := _s.guard
	if guards != _guard_was:
		_guard_was = guards
		_spin.start(_blade_at if guards else _his(_path.guard(0)), _his(_path.guard(0)) if guards else rest, guards, 0.16)
	if guards or _spin.turning():
		out = _spin.pose(_his(_path.guard(0)) if guards else rest, _delta)
	if _s.act == "swing" and _s.swing != null and _s.act_t < _s.act_length:
		_spin.stop(false)
		out = _in_cut(rest)
	_blade_at = out
	return out


func _in_cut(rest: Transform3D) -> Transform3D:
	var s := _s.swing
	var t := _s.act_t
	s.time = t
	if t < s.cuts_till():
		var on := _with_arm(_his(_path.pose(s, s.along())))
		return _cut_from.interpolate_with(on, smoothstep(0.0, 0.03, t))
	var past := t - s.cuts_till()
	var end := _with_arm(_his(_path.pose(s, 1.0 + _path.follow_through() * (1.0 - exp(-past * 16.0)))))
	return end.interpolate_with(rest, smoothstep(0.01, 0.13, past))   # (carried on, his arm swung out, to where the pose of this cut ends)

var _cut_from := Transform3D.IDENTITY   ## where the blade was before this cut


## A new cut starts: from where the blade is.
func cut_starts() -> void:
	_cut_from = _blade_at


## Where the blade is, `k` of the way through the cut he makes (his own space, not turned): what the arc is drawn along.
func blade_in_cut(s: SwordSwing, k: float) -> Transform3D:
	return figure.transform * _with_arm(_his(_path.pose(s, k)))


func _left(delta: float) -> void:
	var s := _s
	var busy := s.act == "punch" and s.act_t < s.act_length
	if busy or s.mantle or s.drinking:
		super._left(delta)
		return
	if held.visible and not s.rope is Vector3:
		var h := _model.friend_hand(true) as HandHold
		if h != null and h.is_visible_in_tree():
			super._left(delta)
			return
	var from := _shoulder(1)
	if s.rope is Vector3:   # the launcher held out at the hook
		var to := (figure.global_transform.affine_inverse() * (s.rope as Vector3)) - from
		var out := to.normalized() if to.length() > 0.1 else Vector3.FORWARD
		var b := Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.97 else Vector3.BACK)
		_hold_launcher(Transform3D(b, from + out * 0.58), delta)
		return
	var at := _now[BodyPose.LEFT_AT] + Vector3(-0.02 * absf(_sway), 0.05 * maxf(_sway, 0.0) - 0.05 * maxf(-_sway, 0.0), -0.26 * maxf(_sway, 0.0) + 0.13 * maxf(-_sway, 0.0))
	var way := _chest.basis * _now[BodyPose.LEFT_POINTS]
	var up := Vector3.UP if absf(way.normalized().y) < 0.94 else _chest.basis * Vector3.FORWARD
	_hold_launcher(Transform3D(Basis.looking_at(way, up), _half() + _chest.basis * at), delta)
