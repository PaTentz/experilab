class_name ThirdPersonFigure
extends WholeBody
## The hunter as you see him in third person: the same body your friends see online (WholeBody), moved by poses of his own, made to be seen from close by.
## Each frame it picks how he should stand for what he does (_wanted: BodyPose files), and every part of him goes there on a spring of its own: his hips
## first, then his chest, then his arms and the sword, so nothing stops all at once. On top of that: a stride whose feet stay where they stand on the
## floor (ThirdPersonStride), turns in the air, his trunk going along with each cut, and a coat with weight.

const POSES := "res://resources/third_person/poses/%s.tres"
const NAMES: Array[StringName] = [&"ready", &"rest", &"run", &"skid", &"jump", &"float", &"fall", &"reach", &"land", &"dash", &"slide", &"slam", &"dive", &"slam_land",
	&"hook_throw", &"hook_fly", &"tuck", &"wall_run", &"climb", &"vault", &"cut_to_left", &"cut_to_right", &"cut_up", &"cut_down", &"punch", &"air_to_left", &"air_to_right", &"guard", &"low", &"dead"]

## How each part follows: x = how quickly (1/s), y = how much it swings past (1 = not at all, less = more).
const FOLLOWS := {
	BodyPose.HIPS_AT: Vector2(24.0, 0.78), BodyPose.HIPS: Vector2(24.0, 0.8), BodyPose.CHEST: Vector2(19.0, 0.66), BodyPose.HEAD: Vector2(18.0, 0.9),
	BodyPose.TILT: Vector2(20.0, 0.75), BodyPose.FOOT_R: Vector2(28.0, 0.95), BodyPose.FOOT_L: Vector2(26.0, 0.95), BodyPose.TOES: Vector2(28.0, 1.0),
	BodyPose.KNEE_R: Vector2(24.0, 1.0), BodyPose.KNEE_L: Vector2(24.0, 1.0), BodyPose.SWORD_AT: Vector2(17.0, 0.62), BodyPose.SWORD_POINTS: Vector2(14.0, 0.52),
	BodyPose.SWORD_EDGE: Vector2(16.0, 1.0), BodyPose.LEFT_AT: Vector2(15.0, 0.6), BodyPose.LEFT_POINTS: Vector2(14.0, 0.65),
}
const OVER_THE_EDGE := 0.2  ## seconds after a climb till his legs are under him again
const CALM_AFTER := 4.0     ## seconds without doing anything before he takes the sword on his shoulder
const COAT := Vector2(9.5, 0.42)   ## how quickly his coat follows, and how much it swings past (as FOLLOWS)
const HEAD_TURNS := 1.25    ## how far his head turns from his chest (radians)

## What he does now: what WholeBody knows, and what only you see of yourself.
class Doing:
	extends WholeBody.State
	var look := 0.0               ## the way you look, from the way he faces (radians, + = to his left)
	var dead := false
	var slamming := false
	var dives := false            ## ...with the sword first (its plunge)
	var pulled := false           ## the hook has hold and takes him along
	var lands_in := 9.0           ## (falling) seconds till he is down
	var turning := 0.0            ## how fast he turns (radians a second, + = to his left)
	var busy := 0.0               ## seconds since he last did anything
	var climb := 0.0              ## (mantle: climbing a ledge) 0..1: how far along he is
	var edge := Transform3D.IDENTITY   ## ...and its edge ahead of him, in the world: X along it (to his right), Z out of the wall toward him

@export_group("How he moves")
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast every part of him gets into a new pose. More = sharper, robotic if far too much; less = heavier, he floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much his arms, sword and chest swing past where they go and settle. 0 = he stops dead, more = he's looser
@export_range(0.0, 3.0, 0.05) var bounce := 1.0   ## how much he goes up and down with his steps when he runs. 0 = he glides, more = every step throws him up
@export var longest_step := 1.12   ## metres his foot stays on the floor under him in a run: with it the stride fits his speed and his feet don't slide

var stride := ThirdPersonStride.new()
var flips := 0                ## (tests) how many turns in the air he made

var _pose := {}               ## name -> its parts
var _paces := {}              ## name -> how fast he gets into it
var _want := PackedVector3Array()
var _want_quick := 1.0
var _now := PackedVector3Array()      ## where every part of him is
var _going := PackedVector3Array()    ## ...and how fast it moves
var _step_fast := 0.0         ## 0..1: how much of a run his steps are
var _step_hips := Vector3.ZERO        ## what his steps add to where his hips are (kept apart: put into _now, a spring, it grows with every frame, more the more frames a second)
var _doing: Doing
var _steps := 0.0             ## 0..1: his feet are the stride's
var _landed := 9.0            ## seconds since he landed...
var _landed_hard := 0.0       ## ...and how hard (0..1)
var _slammed := 9.0
var _slid := 9.0              ## seconds since a slide ended
var _climbed := 9.0           ## seconds since he came over a ledge
var _let_go := false          ## his hand has left that ledge
var _braked := 9.0            ## seconds since he stopped, or turned right round, out of a run
var _brake := 0.0
var _was_flat := Vector3.ZERO
var _flip_axis := Vector3.RIGHT
var _flip_far := 0.0          ## radians the turn in the air goes round (0: none)
var _flip_t := 0.0
var _flip_len := 0.5
var _flip_rest := Quaternion.IDENTITY   ## what's left of a turn he broke off: it runs out quickly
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
	_climbed = 9.0
	_braked = 9.0
	_flip_far = 0.0
	_flip_rest = Quaternion.IDENTITY
	_cuts = false
	_broke_off = 9.0
	_was_flat = Vector3.ZERO


# ---------------------------------------------------------------- what happens to him (ThirdPersonBody tells)

func landed(fall_speed: float) -> void:
	_landed = 0.0
	_landed_hard = clampf(inverse_lerp(3.0, 24.0, fall_speed), 0.0, 1.0)
	end_flip()


func slam_landed() -> void:
	_slammed = 0.0
	_landed = 9.0
	end_flip()


## A turn in the air: round `axis` (his own space), so many times, in so many seconds.
func flip(axis: Vector3, times: float, seconds: float) -> void:
	end_flip()
	_flip_axis = axis.normalized()
	_flip_far = times * TAU
	_flip_t = 0.0
	_flip_len = seconds
	flips += 1


## He does something else: the turn ends, the short way back.
func end_flip() -> void:
	if flipping():
		_flip_rest = (_in_the_turn() * Basis(_flip_rest)).get_rotation_quaternion()
		_flip_far = 0.0


func _in_the_turn() -> Basis:
	return Basis(_flip_axis, _flip_far * (1.0 - pow(1.0 - clampf(_flip_t / _flip_len, 0.0, 1.0), 1.7)))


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
	if s.mantle and _climbed > 0.0:
		_let_go = false
	_climbed = 0.0 if s.mantle else _climbed + delta
	_braked += delta
	var hits := s.act in ["punch", "kick"] and s.act_t < s.act_length
	if s.mantle or s.wall != 0.0 or _doing.slamming or _doing.pulled or s.dash > 0.5 or s.guard or hits:
		end_flip()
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
	elif d.mantle:   # (up with his hand on the edge, then his legs swing over it past that hand)
		_take(&"climb")
		_blend(&"vault", smoothstep(0.30, 0.62, d.climb))
	elif d.sliding:
		_take(&"slide")
	elif d.slamming:
		_take(&"dive" if d.dives else &"slam")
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
		var walks := smoothstep(0.6, 2.5, speed)   # (a little higher, or his knees drag on the floor)
		_want[BodyPose.HIPS_AT].y += 0.11 * walks
		_want[BodyPose.CHEST].x -= 0.16 * walks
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
	if _climbed > 0.0 and _climbed < OVER_THE_EDGE and not d.dead and not d.sliding and not d.slamming and d.dash < 0.5:
		_blend(&"vault", 1.0 - smoothstep(0.25, 1.0, _climbed / OVER_THE_EDGE))
	if d.pulled:
		_treads(0.8)
	if d.sliding or d.pulled or (d.on_floor and (d.low or speed < 0.6) and not d.dead):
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
	_treads(1.0)
	if flipping():
		_blend(&"tuck", sin(PI * clampf(_flip_t / _flip_len, 0.0, 1.0)) * 1.4)


## With nothing under him his arms and legs keep him level: nobody hangs still in the air.
func _treads(k: float) -> void:
	var t := _clock * 4.4
	var tread := Vector3(0.0, 0.07 * sin(t), 0.15 * cos(t)) * k
	_want[BodyPose.FOOT_R] += tread
	_want[BodyPose.FOOT_L] -= tread
	_want[BodyPose.LEFT_AT] += Vector3(0.0, 0.10 * sin(t * 0.8), 0.07 * cos(t * 0.8)) * k
	_want[BodyPose.SWORD_AT] += Vector3(0.0, 0.07 * cos(t * 0.7), 0.06 * sin(t * 0.7)) * k
	_want[BodyPose.CHEST].y += 0.10 * sin(t * 0.8) * k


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
	_cut_pose = cut
	_comes_round = cut[BodyPose.SWORD_AT].x < 0.15
	var rests: Array[Vector3] = [_want[BodyPose.SWORD_AT], _want[BodyPose.SWORD_POINTS], _want[BodyPose.SWORD_EDGE]]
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
		if _from_dash:   # (he stays in the lunge of his dash, and comes up out of it after the cut)
			var lunge: PackedVector3Array = _pose[&"dash"]
			var low := _lunges()
			_want = BodyPose.mix_some(_want, lunge, low, [BodyPose.HIPS_AT, BodyPose.HIPS, BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L])
			_want[BodyPose.CHEST].x = lerpf(_want[BodyPose.CHEST].x, lunge[BodyPose.CHEST].x * 0.85, low)
	if _comes_round:   # (the blade goes its own way back, _in_cut: straight from there to here would be through him)
		for i in 3:
			_want[BodyPose.SWORD_AT + i] = rests[i]
	_want_quick = lerpf(_want_quick, 3.0, k)

var _cut_pose := PackedVector3Array()   ## how he stands at the end of the cut he makes
var _comes_round := false     ## that cut ends in front of him or to his left
var _from_dash := false       ## ...and was made out of a dash


## How much of the lunge is left in a cut out of a dash (1..0).
func _lunges() -> float:
	return 1.0 - smoothstep(0.16, 0.36, _s.act_t) if _from_dash and _s.act == "swing" and _s.swing != null else 0.0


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
	var runs := (s.on_floor or s.wall != 0.0) and not s.sliding and not s.mantle and _climbed > OVER_THE_EDGE * 0.6 and _lunges() < 0.5 and not _doing.dead and s.dash < 0.5 and flat.length() > 0.6 and _braked > 0.12
	if runs and s.low and _steps <= 0.0:
		stride.phase = 0.4   # (from how he sits: his right foot behind him, his left one ahead)
	_steps = move_toward(_steps, 1.0 if runs else 0.0, delta / ((0.12 if s.low else 0.05) if runs else 0.07)) if not _fresh else float(runs)
	if runs:
		stride.go(flat, longest_step * (0.8 if s.low else 1.0), 0.45 if s.low else 1.0, delta)
	var k := smoothstep(0.0, 1.0, _steps)
	if k <= 0.0:
		_sway = 0.0
		_step_hips = Vector3.ZERO
		_step_fast = 0.0
		return
	if runs:
		_step_fast = _near(_step_fast, 0.6 if s.low else smoothstep(2.0, 10.0, flat.length()), 20.0, delta)
	var fast := _step_fast
	_step_hips = Vector3(stride.hip.x, stride.hip.y * bounce, 0.0) * fast * k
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
		b = b * _in_the_turn()
		if _flip_t >= _flip_len:
			_flip_far = 0.0
	if not _flip_rest.is_equal_approx(Quaternion.IDENTITY):
		_flip_rest = _flip_rest.slerp(Quaternion.IDENTITY, 1.0 - exp(-24.0 * delta))
		b = b * Basis(_flip_rest)
	_turned = b
	var at := (_now[BodyPose.HIPS_AT] + _step_hips) * size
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
	legs.hip = _now[BodyPose.HIPS_AT] + _step_hips + Vector3(0.0, breath * 0.004 * (1.0 - _steps), 0.0)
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
	var drops := 1.0 if _doing.slamming else (0.0 if _s.on_floor else smoothstep(4.0, 14.0, -_s.velocity.y))
	pull.y = lerpf(pull.y, minf(pull.y, 1.5), drops)   # (straight up, his coat would hide all of him from behind: falling fast it blows up behind him)
	pull += global_basis.orthonormalized().z * 1.1 * drops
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
		var way := _now[BodyPose.KNEE_R + i].lerp(Vector3(g * (0.45 if _s.low else 0.12), 0.1, -1.0), _steps)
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
	var rest := _held_at(at, _now[BodyPose.SWORD_POINTS], _now[BodyPose.SWORD_EDGE])
	if _path == null:
		return rest
	var out := rest
	var guards := _s.guard
	if guards != _guard_was:
		_guard_was = guards
		_spin.start(_blade_at if guards else _his(_path.guard(0)), _his(_path.guard(0)) if guards else rest, guards, 0.16)
	if guards or _spin.turning():
		out = _spin.pose(_his(_path.guard(0)) if guards else rest, _delta)
	var cut := _s.act == "swing" and _s.swing != null and _s.act_t < _s.act_length
	if cut:
		_spin.stop(false)
		out = _in_cut(rest)
	elif _cuts and _s.act != "swing":   # (a punch in the middle of it)
		_broke_off = 0.0
		_broke_at = _from_chest().affine_inverse() * _blade_at
	_cuts = cut
	if _broke_off < BACK and not cut and not guards:
		_broke_off += _delta
		var k := smoothstep(0.0, BACK, _broke_off)
		var there := _from_chest() * _broke_at
		out = _round_him(there, rest, k) if _comes_round else there.interpolate_with(rest, k)
	_blade_at = out
	return out


const BACK := 0.14             ## seconds: how quickly the blade goes back when something else breaks off a cut
var _cuts := false             ## he was in a cut the last time
var _broke_off := 9.0          ## seconds since a cut was broken off...
var _broke_at := Transform3D.IDENTITY   ## ...and where the blade was, seen from his chest


func _in_cut(rest: Transform3D) -> Transform3D:
	var s := _s.swing
	var t := _s.act_t
	s.time = t
	if t < s.cuts_till():
		var on := _on_its_line(_path.pose(s, s.along()))
		return _into_cut(on, smoothstep(0.0, 0.03, t))
	var past := t - s.cuts_till()
	var end := _on_its_line(_path.pose(s, 1.0 + _path.follow_through() * (1.0 - exp(-past * 16.0))))
	if not _comes_round:
		return end.interpolate_with(rest, smoothstep(0.01, 0.13, past))   # (carried on, his arm swung out, to where the pose of this cut ends)
	end = end.interpolate_with(_held_at(_cut_pose[BodyPose.SWORD_AT], _cut_pose[BodyPose.SWORD_POINTS], _cut_pose[BodyPose.SWORD_EDGE]), smoothstep(0.01, 0.10, past))
	return _round_him(end, rest, smoothstep(0.08, maxf(_s.act_length - s.cuts_till(), 0.2), past))


## From where the blade was into the cut. (Half a turn away, the short way round can be the other one a frame later: it keeps to the way it took.)
func _into_cut(on: Transform3D, k: float) -> Transform3D:
	var to := on.basis.get_rotation_quaternion()
	if to.dot(_goes_round) < 0.0:
		to = -to
	_goes_round = to
	return Transform3D(Basis(_cut_from.basis.get_rotation_quaternion().slerpni(to, k)), _cut_from.origin.lerp(on.origin, k))


func _from_chest() -> Transform3D:
	return Transform3D(_chest.basis, _half())


## In his hand, seen from his chest: where, which way it points, which way its edge faces.
func _held_at(at: Vector3, points: Vector3, edge: Vector3) -> Transform3D:
	return Transform3D(_chest.basis * BladePose.edge_on(points, edge), _half() + _chest.basis * at)


## A cut goes where it hits, however he hangs (along the chain, off a wall): it leans as you look, not as he does.
func _on_its_line(p: BladePose) -> Transform3D:
	var half := _half()
	var level := _turned.inverse()
	return Transform3D(level, half - level * half) * _with_arm(_his(p))


## From his left to his right with the blade in front of him, never through him.
func _round_him(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var ahead := _held_at(Vector3(-0.02, -0.06, -0.48), Vector3(-0.25, 0.5, -0.85), Vector3.DOWN)
	var beside := _held_at(Vector3(0.42, -0.10, -0.20), Vector3(0.85, 0.35, -0.30), Vector3.DOWN)
	return _by_way_of(a, ahead, beside, k).interpolate_with(_by_way_of(ahead, beside, b, k), k)

var _cut_from := Transform3D.IDENTITY   ## where the blade was before this cut
var _goes_round := Quaternion.IDENTITY   ## the way it turns into it (_into_cut)


## A new cut starts: from where the blade is.
func cut_starts() -> void:
	_cut_from = _blade_at
	_goes_round = _blade_at.basis.get_rotation_quaternion()
	_from_dash = _doing != null and _doing.dash > 0.5
	end_flip()


## Where the blade is, `k` of the way through the cut he makes (his own space, not turned): what the arc is drawn along.
func blade_in_cut(s: SwordSwing, k: float) -> Transform3D:
	return figure.transform * _on_its_line(_path.pose(s, k))


# ---------------------------------------------------------------- his left elbow, seen from close by: it swings, it doesn't jump

const ELBOW_FOLLOWS := Vector2(24.0, 55.0)     ## how quickly it goes where it does best, and in a punch
const ELBOW_OUT := Vector3(-0.8, -0.6, 0.0)    ## where that is when his arm points the way it should bend (seen from his chest)
var _elbow := Vector3.LEFT                     ## the way it sticks out now (seen from his chest)


func _arm(i: int, grip: Transform3D, pose: StringName, turns: bool, way: Vector3, what: StringName, delta: float) -> void:
	if i == 0:
		super._arm(i, grip, pose, turns, way, what, delta)
		return
	var along := absf((grip.origin - _shoulder(1)).normalized().dot(way.normalized()))
	super._arm(i, grip, pose, turns, way.normalized().lerp(_chest.basis * ELBOW_OUT, smoothstep(0.6, 0.95, along)), what, delta)
	var from := bones.get_bone_global_pose(6).origin
	var elbow := bones.get_bone_global_pose(7).origin
	var wrist := _shown_hand(1, pose).transform.origin
	var arm := (wrist - from).normalized()
	var middle := from + arm * (elbow - from).dot(arm)
	var out := elbow - middle
	var was := _chest.basis * _elbow
	was = (was - arm * was.dot(arm)).normalized()
	if out.length() > 0.005 and was.length() > 0.5 and not _fresh:
		var turn := was.signed_angle_to(out, arm)
		var now := was.rotated(arm, turn * (1.0 - exp(-(ELBOW_FOLLOWS.y if what == &"punch" else ELBOW_FOLLOWS.x) * delta)))
		elbow = middle + now * out.length()
		_put(6, BodyArm.limb(from, elbow, now, 1.0))
		_put(7, BodyArm.limb(elbow, wrist, _shown_hand(1, pose).transform.basis.z, 1.0))
		out = now
	_elbow = _chest.basis.inverse() * out.normalized()


## (Round the arm the short way: the same place is a whole turn further too.)
func _best_elbow(i: int, from: Vector3, wrist: Vector3, way: Vector3, past: Callable, was := 0.0) -> Vector2:
	var best := super._best_elbow(i, from, wrist, way, past, wrapf(was, -PI, PI))
	best.x = was + wrapf(best.x - was, -PI, PI)
	return best


## His left hand on the edge he climbs over: he reaches out for it, and lets go once it's too far behind him (then: false).
func _on_the_edge(delta: float) -> bool:
	var at := figure.global_transform.affine_inverse() * (_doing.edge * Vector3(-0.24, 0.0, -0.06))
	var from := _shoulder(1)
	var behind := (_turned * (at - from)).z
	_let_go = _let_go or behind > 0.38
	if _let_go or at.distance_to(from) > (1.6 if behind < 0.0 else REACH + 0.25):
		return false
	var up := _turned.inverse() * Vector3.UP
	var thumb := _turned.inverse() * Vector3.RIGHT
	var wrist := (up.cross(thumb) * -1.0 + (from - at).normalized() * 0.6).normalized()   # (behind his hand, and up toward his shoulder)
	_hang_launcher()
	_arm(1, Transform3D(Basis(thumb, wrist, thumb.cross(wrist)).orthonormalized(), at), &"open", false, Vector3(-0.9, -0.3, 0.3), &"edge", delta)
	_hand_k[1] = minf(_hand_k[1] + delta / 0.05, 1.0)   # (a climb is short: his hand is there at once)
	return true


func _left(delta: float) -> void:
	var s := _s
	var busy := s.act == "punch" and s.act_t < s.act_length
	if not busy and _climbed < OVER_THE_EDGE and _on_the_edge(delta):
		return
	if busy or s.drinking:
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
		_at_hook = to.normalized() if to.length() > 0.1 else Vector3.FORWARD
	_holds_out = move_toward(_holds_out, 1.0 if s.rope is Vector3 else 0.0, delta / (0.06 if s.rope is Vector3 else 0.16)) if not _fresh else float(s.rope is Vector3)
	var at := _now[BodyPose.LEFT_AT] + Vector3(-0.02 * absf(_sway), 0.05 * maxf(_sway, 0.0) - 0.05 * maxf(-_sway, 0.0), -0.26 * maxf(_sway, 0.0) + 0.13 * maxf(-_sway, 0.0))
	var way := _chest.basis * _now[BodyPose.LEFT_POINTS]
	var rest := Transform3D(_pointing(way.normalized()), _half() + _chest.basis * at)
	_hold_launcher(rest.interpolate_with(Transform3D(_pointing(_at_hook), from + _at_hook * 0.58), smoothstep(0.0, 1.0, _holds_out)), delta)

var _at_hook := Vector3.FORWARD   ## the way to the hook, from his shoulder
var _holds_out := 0.0             ## 0..1: he holds the launcher out at it


## Pointing `way`, upright; straight up or down its top goes over ahead of him, bit by bit: his hand never flips.
func _pointing(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP.lerp(_chest.basis * Vector3.FORWARD * -signf(way.y), smoothstep(0.75, 0.98, absf(way.y))))
