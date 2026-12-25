class_name AshFigure
extends ThirdPersonFigure
## Ash, the second body you can play in third person (a trial; docs/design/second_body_talk.md): the hunter's bones and everything he can do, with armour,
## poses (resources/third_person/ash/poses/) and hair of her own (FlowingStrands).

## She moves the way a cartoon does it: what comes before a move is a small move the other way, she snaps into it, goes past it and settles, and her loose
## parts come after. Nothing you do waits for that: a cut hits when it always did, and one cut's way back is the wind-up of the next.

@export_group("How lively she is")
@export_range(0.0, 2.0, 0.05) var liveliness := 1.0   ## how much she squashes as she lands, stretches as she jumps and dashes, and goes past a pose before she settles in it. 0 = stiff as a doll, more = like a cartoon
@export var spins := true   ## she turns right round out of the last cut of a combo, and turns like a screw where the hunter turns head over heels
@export var plays_at_rest := true   ## left standing for a while she looks about and turns the sword over in her hand

@onready var hair: FlowingStrands = $Hair
@onready var sash: FlowingStrands = $Sash   ## the torn cloth at her hips


func reach(delta: float) -> void:
	var at_once := _fresh
	super(delta)
	var to := figure.global_transform
	for s in soft():
		s.size = size
		s.floor_at = global_position.y if _s.on_floor else -INF
		s.flow(to * (_head if s == hair else _pelvis), to * _chest, delta, at_once)


func soft() -> Array[FlowingStrands]:
	return [hair, sash]


# ---------------------------------------------------------------- her own poses, and how her parts follow

## Poses the hunter has none of: where one cut's way back becomes the next one's wind-up (low right, low left, over her shoulder), her two turns, how she
## comes down when she falls fast, and over the blade she has driven into the floor.
const MORE: Array[StringName] = [&"wind_right", &"wind_left", &"wind_over", &"whirl", &"twist", &"swoop", &"plunge_land"]
## (as FOLLOWS) Her hips go first, her arms come last and swing furthest.
const HER_FOLLOWS := {
	BodyPose.HIPS_AT: Vector2(28.0, 0.70), BodyPose.HIPS: Vector2(30.0, 0.70), BodyPose.CHEST: Vector2(20.0, 0.58), BodyPose.HEAD: Vector2(16.0, 0.75),
	BodyPose.TILT: Vector2(22.0, 0.75), BodyPose.FOOT_R: Vector2(29.0, 0.95), BodyPose.FOOT_L: Vector2(28.0, 0.95), BodyPose.TOES: Vector2(26.0, 1.0),
	BodyPose.KNEE_R: Vector2(24.0, 1.0), BodyPose.KNEE_L: Vector2(24.0, 1.0), BodyPose.SWORD_AT: Vector2(18.0, 0.58), BodyPose.SWORD_POINTS: Vector2(15.0, 0.52),
	BodyPose.SWORD_EDGE: Vector2(16.0, 1.0), BodyPose.LEFT_AT: Vector2(12.5, 0.48), BodyPose.LEFT_POINTS: Vector2(12.0, 0.55),
}
const LEGS := [BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L]
const ARMS := [BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.SWORD_EDGE, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS]


func _ready() -> void:
	super()
	follows = HER_FOLLOWS
	for n in MORE:
		if not _pose.has(n):   # (among those read once, with the rest of hers)
			var p := BackgroundReader.here(own_poses.path_join("%s.tres" % n)) as BodyPose
			_pose[n] = p.parts()
			_paces[n] = p.quick


func fresh() -> void:
	super()
	_tall = Vector2.ZERO
	_long = Vector2.ZERO
	_screws = false
	_whirls = false
	_stuck = 0.0


## Caught by the hook she's off her feet at once: she doesn't run the last of the floor at its speed.
func _step(now_flat: Vector3, delta: float) -> void:
	super(Vector3.ZERO if _doing.pulled else now_flat, delta)


# ---------------------------------------------------------------- squash and stretch

const SPRING := Vector2(27.0, 0.34)   ## how quickly she's herself again, and how far she swings past (as FOLLOWS)
const MOST := 0.13                    ## never more than this much taller, shorter, longer (it gets there softly)
var _tall := Vector2.ZERO             ## how much taller she is (below 0: squashed), and how fast that changes
var _long := Vector2.ZERO             ## ...longer the way she goes
var _long_way := Vector3.FORWARD      ## (her own space)


## One push that makes her about that much taller (below 0: shorter) before she springs back.
func _squashes(much: float) -> void:
	_tall.y += much * SPRING.x / 0.62


func landed(fall_speed: float) -> void:
	super(fall_speed)
	_squashes(-lerpf(0.04, 0.125, _landed_hard))


func slam_landed() -> void:
	super()
	_squashes(-0.15)


static func _springs(now: Vector2, to: float, delta: float) -> Vector2:
	var w := SPRING.x
	var wd := w * sqrt(1.0 - SPRING.y * SPRING.y)
	var e := exp(-SPRING.y * w * delta)
	var was := now.x - to
	var cs := cos(wd * delta)
	var sn := sin(wd * delta) / wd
	return Vector2(to + (was * cs + (now.y + was * SPRING.y * w) * sn) * e, (now.y * cs - (now.y * SPRING.y * w + was * w * w) * sn) * e)


## Stretched to `s` times its length along `way`, as much thinner across it: she stays as big as she is.
static func _stretched(way: Vector3, s: float) -> Basis:
	var thin := 1.0 / sqrt(s)
	var more := s - thin
	return Basis(Vector3(thin + more * way.x * way.x, more * way.x * way.y, more * way.x * way.z), Vector3(more * way.y * way.x, thin + more * way.y * way.y, more * way.y * way.z),
		Vector3(more * way.z * way.x, more * way.z * way.y, thin + more * way.z * way.z))


## A blow: she shoots out long towards what she hits.
func _shoots(much: float) -> void:
	_long.y += much * SPRING.x / 0.62
	_long_way = Vector3.FORWARD


## A shot goes through all of her: her right shoulder back, her chest and hips with it, her free arm flies out, and she's back on her springs. (Where the gun
## points doesn't change.)
func shot(hard: float) -> void:
	if _now.size() != BodyPose.PARTS or _fresh or _doing.dead or _doing.lying:
		return
	var much := lerpf(0.30, 1.6, hard) * liveliness
	_shove(BodyPose.CHEST, Vector3(0.20, -0.24, -0.05) * much, 0.45)
	_shove(BodyPose.HIPS, Vector3(0.06, -0.09, 0.0) * much, 0.2)
	_shove(BodyPose.HEAD, Vector3(-0.08, 0.10, 0.0) * much, 0.2)   # (her eyes stay on it)
	_shove(BodyPose.HIPS_AT, Vector3(0.0, -0.02, 0.06) * much, 0.12)
	_shove(BodyPose.LEFT_AT, Vector3(-0.16, 0.10, 0.14) * much, 0.3)


func _whole(delta: float) -> void:
	super(delta)
	var d := _doing
	var up := 0.0
	if d.slamming:
		up = 0.07 * smoothstep(0.06, 0.14, _slams)
	elif not d.on_floor and d.wall == 0.0 and not d.pulled and d.dash < 0.5:
		up = 0.05 * smoothstep(8.0, 26.0, -d.velocity.y)
	var flat := global_basis.orthonormalized().inverse() * d.velocity
	var ahead := 0.0
	if d.dash > 0.5 or d.pulled:
		flat.y = flat.y if d.pulled else 0.0
		if flat.length() > 1.0:
			_long_way = _long_way.lerp(flat.normalized(), 1.0 - exp(-18.0 * delta)).normalized() if _long.x > 0.004 and _long_way.dot(flat) > 0.0 else flat.normalized()
			ahead = 0.10 if not d.pulled else 0.06
	if _fresh:
		_tall = Vector2.ZERO
		_long = Vector2.ZERO
	elif delta > 0.0:
		_tall = _springs(_tall, up, delta)
		_long = _springs(_long, ahead, delta)
	var blade := d.act == "swing" and d.swing != null and d.act_t < d.swing.cuts_till()   # (nearly none while it cuts: it stays on its line)
	var much := liveliness * (1.0 - _guard) * (0.15 if _carry.aims else 1.0) * (0.3 if blade else 1.0) * (0.0 if d.dead or d.lying else 1.0)
	_much = much if _fresh else _near(_much, much, 90.0 if blade else 30.0, delta)
	stretch = Vector2(MOST * tanh(_tall.x * _much / MOST), MOST * tanh(_long.x * _much / MOST))
	_unstretched = Transform3D.IDENTITY
	if absf(stretch.x) + absf(stretch.y) < 0.0005:
		return
	var b := _stretched(Vector3.UP, 1.0 + stretch.x) * _stretched(_long_way, 1.0 + stretch.y)
	var was := figure.transform
	figure.transform = Transform3D(b, Vector3.ZERO) * was   # (from the floor under her: her feet stay down on it, and nothing jumps as she lands)
	_unstretched = figure.transform.affine_inverse() * was

var stretch := Vector2.ZERO   ## (tests) how much taller and how much longer she is now
var _much := 1.0
var _unstretched := Transform3D.IDENTITY   ## from where something would be on her were she not stretched, to where it is on her now


## The line of a cut is the one that hits, however much she stretches just then.
func _on_its_line(p: BladePose) -> Transform3D:
	var at := super(p)
	var on := Transform3D(BladePose.edge_on(_unstretched.basis * at.basis.y, _unstretched.basis * at.basis.x), _unstretched * at.origin)
	if _s.swing == null or _s.act_t <= _s.swing.cuts_till():
		return on
	return on.interpolate_with(at, smoothstep(0.0, 0.04, _s.act_t - _s.swing.cuts_till()))   # (it's through: from here on the blade goes with her, squashed as she is)


# ---------------------------------------------------------------- what she adds to how she stands

func _wanted(going: Vector3, flat: Vector3) -> void:
	var played := _plays
	_plays = -1.0   # (_alive() sets it again as long as she stands)
	super(going, flat)
	var d := _doing
	if _plays < 0.0 and played >= 0.2 and played < 1.1 and d.act_t >= d.act_length and not d.guard:
		_let_fly()   # (off in the middle of turning the sword over: it glides back into her hand)
	if going.y < 0.5:
		_jumped = 0.0   # (the next jump stretches her too, however like the last one it is)
	if d.slamming:
		_dove = d.dives
	if d.dead or d.lying:
		return
	if d.act == "punch" and d.act_t < d.act_length:
		if not _punches:
			_shoots(0.10)
		_punches = true
	else:
		_punches = false
	var lively := liveliness
	# Her head goes first into a turn, her free arm comes last.
	var turns := clampf(d.turning, -9.0, 9.0)
	_want[BodyPose.HEAD] += Vector3(0.0, 0.035 * turns, 0.012 * turns) * (0.0 if d.guard or _carry.aims else 1.0)
	var spun := clampf(_going[BodyPose.CHEST].y + d.turning, -14.0, 14.0) if _going.size() == BodyPose.PARTS else 0.0
	_want[BodyPose.LEFT_AT] += Vector3(0.0, 0.004 * absf(spun), -0.010 * spun) * lively
	if not d.on_floor or d.sliding or d.mantle or d.dash > 0.5 or d.guard or d.broken > 0.0:
		return
	var speed := flat.length()
	if speed > 1.5:   # (she sets off: a blink back and down, then low and out of it)
		var dips := 1.0 - smoothstep(0.03, 0.07, _set_off)
		var goes := smoothstep(0.03, 0.09, _set_off) * (1.0 - smoothstep(0.14, 0.42, _set_off))
		var from_still := 1.0 if _dashed > 0.5 and _slid > 0.5 and _landed > 0.4 else 0.0
		_want[BodyPose.HIPS_AT] += Vector3(0.0, -0.05 * dips - 0.02 * goes, 0.0) * from_still * lively
		_want[BodyPose.CHEST].x += (0.14 * dips - 0.04 * goes) * from_still * lively
	elif speed < 0.6:
		if _braked < 0.6:   # (she stops: over her front foot, then back over the other)
			var back := smoothstep(0.16, 0.28, _braked) * (1.0 - smoothstep(0.30, 0.60, _braked)) * _brake * lively
			_want[BodyPose.HIPS_AT] += Vector3(0.0, 0.02, 0.07) * back
			_want[BodyPose.CHEST].x += 0.20 * back
		_stays_down()
	elif _landed < 0.3:   # (running on: the floor still takes her down)
		_want[BodyPose.HIPS_AT].y -= 0.09 * _landed_hard * (1.0 - smoothstep(0.05, 0.26, _landed))
	elif _dove and _slammed < 0.3:
		_blend(&"plunge_land", 1.0 - smoothstep(0.06, 0.24, _slammed))


## Landed and standing still: she hits the floor deep and wide, stays down there a moment and rises slowly, chest last. The harder she came down, the
## longer. (Whatever you do breaks it off: a step, a cut, the guard.)
func _stays_down() -> void:
	var slams := _slammed < 1.1
	var hard := 1.0 if slams else _landed_hard
	var t := _slammed if slams else _landed
	var down := lerpf(0.05, 0.26, hard) if not slams else 0.30
	var rises := lerpf(0.22, 0.52, hard) if not slams else 0.62
	if t > down + rises + 0.5:
		return
	var pose: PackedVector3Array = _pose[&"plunge_land" if _dove else &"slam_land"] if slams else _pose[&"land"]
	var k := (1.0 - smoothstep(down, down + rises, t)) * (1.0 if slams else 0.25 + 0.75 * hard)
	var late := (1.0 - smoothstep(down + 0.08, down + rises + 0.10, t)) * (1.0 if slams else 0.25 + 0.75 * hard)
	_want = BodyPose.mix_some(_want, pose, k, [BodyPose.HIPS_AT, BodyPose.HIPS] + LEGS)
	if not _carry.aims:
		_want = BodyPose.mix_some(_want, pose, late, [BodyPose.CHEST, BodyPose.HEAD] + ARMS)
	var up := smoothstep(down + rises * 0.7, down + rises, t) * (1.0 - smoothstep(down + rises, down + rises + 0.5, t)) * hard * liveliness
	_want[BodyPose.CHEST].x += 0.09 * up   # (and stands up to her full height)
	if slams and _dove and not _carry.aims:   # (she tears the blade out of the floor: it flies up beside her, her chest open)
		var tears := smoothstep(STUCK, STUCK + 0.12, t) * (1.0 - smoothstep(STUCK + 0.22, STUCK + 0.60, t))
		_want[BodyPose.SWORD_AT] = _want[BodyPose.SWORD_AT].lerp(Vector3(0.54, 0.16, 0.10), tears)
		_want[BodyPose.SWORD_POINTS] = _want[BodyPose.SWORD_POINTS].lerp(Vector3(0.62, 0.62, 0.48), tears)
		_want[BodyPose.CHEST] += Vector3(0.16, -0.34, 0.0) * tears
		_want_quick = lerpf(_want_quick, 2.6, tears)
		return
	_want_quick = lerpf(_want_quick, lerpf(2.4, 1.1, smoothstep(0.05, down, t)), maxf(k, late))


## In the air: chest first, one knee driven up, the other leg long behind her, her arms and the blade swept back; she holds that instead of treading. The
## faster she falls the more she dives. Her turns are a screw round her own long line.
func _in_the_air(going: Vector3, flat: Vector3) -> void:
	if going.y > 2.0 and _rose != _jumped:   # (up and off: she stretches)
		_jumped = _rose
		_squashes(0.11)
	var falls := maxf(-going.y, 0.0)
	var swoops := smoothstep(SWOOPS.x, SWOOPS.y, falls)
	_take(&"float")
	_blend(&"jump", smoothstep(0.05, 0.85, going.y / maxf(_rose, 11.0)))
	_blend(&"fall", smoothstep(1.0, 10.0, falls))
	_blend(&"swoop", swoops)
	_blend(&"reach", 1.0 - smoothstep(0.08, lerpf(0.20, 0.36, swoops), _doing.lands_in))   # (head first, she needs longer to get her feet under her)
	var ahead := clampf(-flat.z / 30.0, -0.6, 1.0)
	_want[BodyPose.CHEST].x -= 0.35 * ahead
	_want[BodyPose.HIPS].x -= 0.25 * ahead
	_treads(1.0)
	if not flipping():
		return
	var turned := clampf(_flip_t / _flip_len, 0.0, 1.0)
	if not _screws:
		_blend(&"tuck", smoothstep(0.0, 0.18, turned) * (1.0 - smoothstep(0.50, 0.78, turned)))
		return
	var k := smoothstep(0.0, 0.14, turned) * (1.0 - smoothstep(0.62, 0.9, turned))
	_want = BodyPose.mix(_want, _pose[&"twist"], k)
	_want[BodyPose.TILT] = Vector3(-_screw_leans * k, 0.0, 0.0)
	_want_quick = lerpf(_want_quick, 2.6, k)

const SWOOPS := Vector2(14.0, 30.0)   ## m/s down: from the first she tips over into a dive, by the second she's all the way in it
var _jumped := 0.0
var _punches := false
var _screws := false        ## the turn in the air she makes is a screw
var _screw_leans := 1.0     ## radians she lies forward in it


func _treads(k: float) -> void:
	super(k * 0.3)


func turns_over(axis: Vector3, times: float, seconds: float) -> void:
	if not spins:
		super(axis, times, seconds)
		return
	if _doing != null and _doing.act_t > _doing.act_length and not (_model != null and _carry.aims):
		flip(Vector3.UP, 1.0 if _across_her() <= 0.0 else -1.0, seconds * 1.05)
		_screws = true
		_screw_leans = 0.95 if times < 0.0 else 0.55


## Which way she goes, across the way she faces (-1..1).
func _across_her() -> float:
	var v := global_basis.orthonormalized().inverse() * _doing.velocity
	return v.x / maxf(Vector2(v.x, v.z).length(), 1.0)


func end_flip() -> void:
	super()
	_screws = false
	_whirls = false


## Never still: she breathes high in her chest, her weight goes from foot to foot, and left alone she plays.
func _alive(k: float) -> void:
	super(k * 0.8)
	if not plays_at_rest or not _doing.on_floor or _doing.sliding or _doing.guard or _path == null:
		_plays = -1.0
		return
	var idle := _doing.busy - CALM_AFTER - 1.6
	_plays = fposmod(idle, PLAYS_EVERY) if idle > 0.0 else -1.0
	if _plays < 0.0:
		return
	var looks := smoothstep(2.6, 2.9, _plays) * (1.0 - smoothstep(4.2, 4.6, _plays)) - smoothstep(4.4, 4.7, _plays) * (1.0 - smoothstep(5.6, 6.1, _plays))
	_want[BodyPose.HEAD] += Vector3(-0.05 * absf(looks), 0.75 * looks, 0.10 * looks)
	_want[BodyPose.CHEST].y += 0.16 * looks
	var lifts := smoothstep(0.0, 0.25, _plays) * (1.0 - smoothstep(0.95, 1.25, _plays))
	_want[BodyPose.SWORD_AT] += Vector3(0.10, 0.20, -0.12) * lifts
	_want[BodyPose.CHEST] += Vector3(0.03, -0.12, -0.03) * lifts
	_want[BodyPose.HEAD] += Vector3(-0.10, -0.30, 0.0) * lifts

const STUCK := 0.44         ## seconds the blade stands in the floor after a plunge
const STUCK_AT := Vector3(0.10, 0.62, -0.52)          ## where her hand holds it (from the floor under her)...
const STUCK_POINTS := Vector3(-0.06, -1.0, -0.20)     ## ...and the way it points
var _dove := false          ## the last slam was a plunge, blade first
var _stuck := 0.0           ## 0..1: it's in the floor
const PLAYS_EVERY := 8.0    ## seconds
var _plays := -1.0          ## seconds into what she does with the sword and her head at rest (below 0: nothing)


## The sword turned over in her hand: once right round beside her, slow, fast, slow.
func _blade() -> Transform3D:
	var out := super()
	var free := _doing.on_floor and not _doing.guard and _doing.blade == null and not _doing.dead and not (_doing.act == "swing" and _doing.act_t < _doing.act_length)
	var sticks := free and _dove and _slammed < (STUCK if _striding <= 0.0 else 0.07)
	_stuck = move_toward(_stuck, float(sticks), _delta / (0.035 if sticks else 0.12))
	if _stuck > 0.0:   # (driven into the floor, and there it stays while she kneels over it)
		out = out.interpolate_with(Transform3D(BladePose.edge_on(STUCK_POINTS, Vector3.FORWARD), STUCK_AT), smoothstep(0.0, 1.0, _stuck))
		_blade_at = out
	if _plays >= 0.2 and _plays < 1.1:
		var k := smoothstep(0.2, 1.05, _plays)
		out.basis = Basis(_chest.basis * Vector3(1.0, 0.0, 0.12).normalized(), -TAU * k) * out.basis
		_blade_at = out
	return out


# ---------------------------------------------------------------- her cuts: into it, past it, and round into the next one

const PAST_IT := Vector2(0.15, 0.29)     ## seconds into a cut: she stands in the end of the blow till the first, and is where the next one starts by the second
const STOPS := Vector2(0.05, 0.14)       ## seconds after it has cut: the blade stands still till the first, and is hers again by the second
var _next := Vector3.RIGHT      ## where the next cut of the combo starts, from the middle of her view
var _whirls := false            ## she turns right round out of this one
var _whirl_due := false
var _arrives := false           ## the blow has still to come to its end


func cut_starts() -> void:
	super()
	_whirl_due = false
	_arrives = true
	if _s.swing == null or _path == null:
		return
	if _doing.dash < 0.5:   # (a dash has her long already)
		_shoots(0.07)
	var s := _s.swing
	var after := slash((s.step + 1) % maxi(_path.st.combo_hits, 1)) if s.move == "" else slash(0)
	_next = _path.plane(after).side
	_whirl_due = spins and (s.is_big() or _path.st.combo_hits <= 1) and not _s.sliding


## How she stands with the blade where the next cut starts.
func _wound_up() -> PackedVector3Array:
	var low: PackedVector3Array = _pose[&"wind_right"] if _next.x > 0.0 else _pose[&"wind_left"]
	return BodyPose.mix(low, _pose[&"wind_over"], smoothstep(-0.1, 0.6, _next.y))


const LEANS_IN := Vector2(-0.30, -0.80)   ## radians: a cut to her right: how far her chest leans forward at least, and turns that way at most, till the blade is through

func _with_cut() -> void:
	var s := _s
	if s.act != "swing" or s.act_t >= s.act_length or _path == null or s.swing == null or s.lying or s.sliding or _from_dash:
		super()
		return
	var t := s.act_t
	var side := _path.plane(s.swing).side
	var way := signf(side.x) if absf(side.x) > 0.05 else 1.0   # (1: the blade goes to her left)
	var share := absf(side.x) / maxf(absf(side.x) + absf(side.y), 0.01)
	var blow: PackedVector3Array = _pose[&"cut_to_left"] if way > 0.0 else _pose[&"cut_to_right"]
	blow = BodyPose.mix(blow, _pose[&"cut_down"] if side.y > 0.0 else _pose[&"cut_up"], (1.0 - share) * (1.35 if side.y > 0.0 else 0.6))
	_cut_pose = blow
	_comes_round = false
	var before := _want
	var stands := s.on_floor and Vector2(s.velocity.x, s.velocity.z).length() < 6.0
	var flies := not s.on_floor and s.wall == 0.0
	var ends := s.swing.length
	var gathers := smoothstep(PAST_IT.x, PAST_IT.y, t)
	if _arrives and t > s.swing.cuts_till():   # (the blade has cut: all her weight comes down behind it)
		_arrives = false
		if stands:
			_squashes(-0.12 if s.swing.is_big() else -0.075)
	var back := smoothstep(ends - 0.02, s.act_length, t)
	var pose := BodyPose.mix(blow, _wound_up(), gathers)
	if _whirl_due and t > s.swing.cuts_till() + 0.07 and not s.guard:
		_whirl_due = false
		flip(Vector3.UP, way, 0.36)
		_whirls = true
	if _whirls or (s.swing.is_big() and spins):
		pose = BodyPose.mix(blow, _pose[&"whirl"], smoothstep(0.14, 0.21, t))
		back = smoothstep(0.35, 0.54, t)   # (her foot comes down as the turn runs out)
	var k := 1.0 - back
	if stands:
		_want = BodyPose.mix(before, pose, k)
	else:
		_want = BodyPose.mix_some(before, pose, k, [BodyPose.CHEST] + ARMS)
		_want = BodyPose.mix_some(_want, pose, k * (0.85 if flies else 0.45), [BodyPose.HIPS])
		if flies:   # (nothing to stand on: her legs scissor against the cut)
			var kicks: PackedVector3Array = _pose[&"air_to_left"] if way > 0.0 else _pose[&"air_to_right"]
			if side.y > 0.0:
				kicks = BodyPose.mix(kicks, _pose[&"tuck"], (1.0 - share) * 0.7)
			if _whirls:
				kicks = BodyPose.mix(kicks, _pose[&"whirl"], smoothstep(0.14, 0.21, t))
			_want = BodyPose.mix_some(_want, kicks, k * (1.0 - 0.6 * gathers), LEGS)
	# Past the end of the blow, and before it a blink of the other way.
	var over := 0.42 * liveliness * (1.0 if stands else 0.6) * (1.0 - smoothstep(0.02, 0.13, t))
	for i: int in [BodyPose.HIPS_AT, BodyPose.HIPS, BodyPose.CHEST, BodyPose.LEFT_AT]:
		_want[i] += (blow[i] - before[i]) * over
	if way < 0.0:   # (to her right the blade goes far out ahead: she leans into it as long as it cuts, or her arm is too short for its line)
		var chest := _want[BodyPose.CHEST]
		var leans := Vector3(minf(chest.x, LEANS_IN.x), maxf(chest.y, LEANS_IN.y), chest.z)
		_want[BodyPose.CHEST] = chest.lerp(leans, 1.0 - smoothstep(s.swing.cuts_till() + STOPS.x, s.swing.cuts_till() + STOPS.y, t))
	_want[BodyPose.HIPS_AT].y = maxf(_want[BodyPose.HIPS_AT].y, 0.55) if stands else _want[BodyPose.HIPS_AT].y
	if t > ends - 0.06:   # (from her left the blade comes round in front of her)
		_round_in_front(pose, before, smoothstep(ends - 0.03, s.act_length, t))
	_want_quick = lerpf(3.8, 1.9, gathers) * k + _want_quick * (1.0 - k)   # (thrown into it, drawn back slower)


func _round_in_front(from: PackedVector3Array, to: PackedVector3Array, k: float) -> void:
	if from[BodyPose.SWORD_AT].x > 0.12:
		return
	var by_way := [Vector3(0.10, -0.10, -0.46), Vector3(0.05, 0.25, -1.0), Vector3(0.3, -1.0, 0.0)]
	for i in 3:
		var a := from[BodyPose.SWORD_AT + i]
		var c := to[BodyPose.SWORD_AT + i]
		_want[BodyPose.SWORD_AT + i] = a.lerp(by_way[i], k).lerp((by_way[i] as Vector3).lerp(c, k), k)


## Into a cut the short way would take her hand right past her shoulder, and her elbow would whip round: it keeps an arm's bend off it.
func _into_cut(on: Transform3D, k: float) -> Transform3D:
	var out := super(on, k)
	var off := out.origin - _shoulder(0)
	out.origin += off.normalized() * maxf(OFF_SHOULDER - off.length(), 0.0) * smoothstep(1.0, 0.5, k)
	return out

const OFF_SHOULDER := 0.27   ## metres


## The blade: on the cut's line while it cuts, then hers again, going with her arm.
func _in_cut(rest: Transform3D) -> Transform3D:
	var s := _s.swing
	if _s.sliding or _from_dash or _s.act_t < s.cuts_till():
		return super(rest)
	s.time = _s.act_t
	var past := _s.act_t - s.cuts_till()
	var end := _on_its_line(_path.pose(s, 1.0 + _path.follow_through() * (1.0 - exp(-past * 30.0))))   # (it stops hard)
	return end.interpolate_with(rest, smoothstep(STOPS.x, STOPS.y, past) if not flipping() else smoothstep(0.0, STOPS.y, past))


# ---------------------------------------------------------------- her free arm

const WRIST_BENDS := 0.32                            ## radians her free hand points away from her forearm at most
const ELBOW_BACK := Vector3(-0.45, -0.3, 1.0)        ## where that elbow goes (WholeBody._hold_launcher)


## Her free hand points along her forearm, wherever the arm swings: pointing another way, her elbow would come up for it.
func _left(delta: float) -> void:
	var points := _now[BodyPose.LEFT_POINTS]
	var from := Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z)
	var ahead := maxf(_sway, 0.0)   # (her steps swing it: ThirdPersonFigure._left)
	var behind := maxf(-_sway, 0.0)
	var at := _now[BodyPose.LEFT_AT] + Vector3(-0.02 * absf(_sway), 0.05 * ahead - 0.05 * behind, 0.13 * behind - 0.26 * ahead)
	var way := (_chest.basis.inverse() * ELBOW_BACK).normalized()
	way = way.lerp(ELBOW_OUT, smoothstep(0.6, 0.95, absf((at - from).normalized().dot(way))))
	var fore := (at - _elbow_at(from, at, way, 0.0)).normalized()
	var off := fore.angle_to(points)
	if off > WRIST_BENDS:
		var axis := fore.cross(points)
		_now[BodyPose.LEFT_POINTS] = fore.rotated(axis.normalized(), WRIST_BENDS * smoothstep(0.0, 0.3, PI - off)) if axis.length() > 0.001 else fore
	super(delta)
	_now[BodyPose.LEFT_POINTS] = points
