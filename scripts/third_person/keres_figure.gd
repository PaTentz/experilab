class_name KeresFigure
extends ThirdPersonFigure
## Keres, who you play (docs/design/second_body_talk.md), as third person shows her: the hunter's bones and everything he can do, with armour,
## poses (resources/third_person/keres/poses/) and hair of her own (FlowingStrands).

## She moves the way a cartoon does it: what comes before a move is a small move the other way, she snaps into it, goes past it and settles, and her loose
## parts come after. Nothing you do waits for that: a cut hits when it always did, and one cut's way back is the wind-up of the next.

@export_group("How lively she is")
@export_range(0.0, 2.0, 0.05) var liveliness := 1.0   ## how much she squashes as she lands, stretches as she jumps and dashes, and goes past a pose before she settles in it. 0 = stiff as a doll, more = like a cartoon
@export var spins := true   ## she turns right round out of the last cut of a combo, and turns like a screw where the hunter turns head over heels
@export var plays_at_rest := true   ## left standing for a while she looks about and turns the sword over in her hand

## How big her hands are next to her arms (ThirdPersonBody has the setting). They grow from the wrist, and the wrist makes room: what she holds stays where it was.
var hand_size := 1.0:
	set(v):
		if v != hand_size:
			hand_size = v
			for grip: Node3D in _grips:
				grip.position = _grips[grip] * v

var _grips := {}   ## in each shape of her hands the middle of what it holds -> where that is, seen from the wrist, at size 1

@onready var hair: FlowingStrands = $Hair
@onready var sash: FlowingStrands = $Sash   ## the torn cloth at her hips


func reach(delta: float) -> void:
	var at_once := _fresh
	super(delta)
	var to := figure.global_transform
	for s in soft():
		s.size = size
		s.floor_at = global_position.y if _s.on_floor else -INF
		s.afloat = _near(s.afloat, 1.0 if _doing.swims else 0.0, 6.0, delta)
		s.flow(_as_seen(to * (_head if s == hair else _pelvis)), _as_seen(to * _chest), delta, at_once)


func _arm(i: int, grip: Transform3D, pose: StringName, turns: bool, way: Vector3, what: StringName, delta: float) -> void:
	if i == 1 and what == &"held" and pose == &"round":
		pose = &"wide"
	_hangs = what in [&"held", &"guard"] and i == 0 and not _two_hands() or what in [&"idle", &"launcher", BESIDE]
	if what == &"idle":   # (whatever that hand did before, it goes on from there in an arc)
		if _hand_for[i] != what and not _fresh:
			(_arcs[i] as Arc).is_at(_chest_in.basis * ((_hand_at[i] as Transform3D).origin - _shoulder(i)))
		_hand_for[i] = what
		_hand_k[i] = 1.0
		grip = _hangs_free(i, grip.origin, delta)
	elif what == &"launcher":   # (out at the hook too: thrown straight up her hand goes round her shoulder, in a straight line it would go through it)
		_hand_for[i] = what
		_hand_k[i] = 1.0
		grip.origin = _in_an_arc(i, grip.origin, delta, _s.rope is Vector3)
	elif what == BESIDE:   # (its arcs are gone through already: _left_with_gun)
		_hand_for[i] = what
		_hand_k[i] = 1.0
	super(i, grip, pose, turns, _elbow_way(i, grip.origin) if _hangs else way, what, delta)
	_hangs = false
	if i == 1 or not held.visible:
		(_arcs[i] as Arc).is_at(_chest_in.basis * ((_hand_at[i] as Transform3D).origin - _shoulder(i)))
	for b: int in [4 + i * 2, 5 + i * 2]:
		_no_flip(b, _chest.basis, delta)
	var hand := _shown_hand(i, pose)
	hand.basis = hand.basis.orthonormalized().scaled_local(Vector3.ONE * hand_size)


func _legs() -> void:
	super()
	for b: int in [8, 9, 12, 13]:
		_no_flip(b, _pelvis.basis, _delta)


## No part of an arm or a leg turns over in one picture: round its own length it goes as fast as a joint does. (Stretched out or folded right up, which way it
## bends says next to nothing, and it could be the other way round a picture later.)
func _no_flip(b: int, base: Basis, delta: float) -> void:
	var at := Basis(_bone_turned(b))
	var line := at.y
	if not _rounds.has(b):
		_rounds[b] = Joint.new()
	var z := (_rounds[b] as Joint).go_at_most(base, line, at.z, _turns_at() * delta, _fresh)
	if z != Vector3.ZERO:
		_put_turned(b, Basis(line.cross(z), line, z).get_rotation_quaternion())

const JOINTS_TURN := Vector2(28.0, 60.0)   ## radians a second a part of her goes round at most, and in a blow
var _rounds := {}      ## bone -> the way it faces round its own length
var _on_handle := Joint.new()
var _free := [Quaternion.IDENTITY, Quaternion.IDENTITY]   ## how each hand is turned, seen from her chest


func _turns_at() -> float:
	return JOINTS_TURN.y if _s.act_t < _s.act_length or _doing.blade != null else JOINTS_TURN.x


## Her hands too: round a handle one goes round it, a free one turns the short way it had begun. And her left one goes round her shoulder, never through it.
func _settled(i: int, at: Transform3D, what: StringName, delta: float) -> Transform3D:
	var most := _turns_at() * delta
	if i == 0 and what in [&"held", &"guard"]:
		var x := at.basis.x.normalized()
		var y := _on_handle.go_at_most(_chest.basis, x, at.basis.y, most, _fresh)
		at.basis = Basis(x, y, x.cross(y))
		_free[i] = (_chest_in.basis * at.basis).get_rotation_quaternion()
		return at
	var to := (_chest_in.basis * at.basis).get_rotation_quaternion()
	if what == BESIDE:   # (thrown up to shoot it's there in that very picture)
		_free[i] = to
		return at
	var from: Quaternion = _free[i]
	var off := from.angle_to(to)
	if off > most and not _fresh:
		to = from.slerp(to, most / off)
		at.basis = _chest.basis * Basis(to)
	_free[i] = to
	if i == 0:
		_on_handle.go_at_most(_chest.basis, at.basis.x.normalized(), at.basis.y, TAU, true)
	elif what != &"held" and what != &"punch":
		var out := at.origin - _shoulder(1)
		var folds := maxf(ARM_FOLDED - out.length(), 0.0) / ARM_FOLDED
		at.origin += _chest.basis * Vector3(-1.0, -0.6, 0.0).normalized() * ARM_FOLDED * folds * folds * (3.0 - 2.0 * folds)
	return at


## With bigger hands she holds things that much further from her shoulders, where her arms hang or reach out: her elbows stay as they are.
func _follow(delta: float) -> void:
	for i in 2:
		var at: int = BodyPose.SWORD_AT if i == 0 else BodyPose.LEFT_AT
		var arm := _want[at] - SHOULDER * Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		_want[at] += arm.normalized() * TO_GRIP * (hand_size - 1.0) * smoothstep(0.35, 0.6, arm.length())
	_one_foot_first()
	super(delta)


## Standing, she comes out of a wide stance a foot at a time: the one with further to go first, the other one stands till that is there.
func _one_foot_first() -> void:
	var s := _s
	var stands := not _fresh and _now.size() == BodyPose.PARTS and s.on_floor and not s.sliding and not s.lying and not _doing.dead and not s.mantle and s.dash < 0.5 and _striding <= 0.0 \
			and not (s.act in ["swing", "punch"] and s.act_t < s.act_length) and Vector2(s.velocity.x, s.velocity.z).length() < 0.5
	if not stands:
		_goes_first = -1
		return
	var far := [0.0, 0.0]
	for i in 2:
		var off := _want[BodyPose.FOOT_R + i] - _now[BodyPose.FOOT_R + i]
		far[i] = Vector2(off.x, off.z).length()
	if _goes_first < 0 and minf(far[0], far[1]) > A_STEP:
		_goes_first = 0 if far[0] > far[1] else 1
	if _goes_first < 0:
		return
	if far[_goes_first] < A_STEP * 0.5:
		_goes_first = -1
		return
	var stays := BodyPose.FOOT_R + 1 - _goes_first
	_want[stays] = Vector3(_now[stays].x, _want[stays].y, _now[stays].z)

const A_STEP := 0.10   ## metres: nearer than this a foot needs no step
var _goes_first := -1  ## the foot (0 right, 1 left) that steps now while the other one stands

const TO_GRIP := 0.08   ## metres from her wrist to the middle of what she holds


func soft() -> Array[FlowingStrands]:
	return [hair, sash]


# ---------------------------------------------------------------- her own poses, and how her parts follow

## Poses the hunter has none of: where one cut's way back becomes the next one's wind-up (low right, low left, over her shoulder), her two turns, how she
## comes down when she falls fast, over the blade she has driven into the floor, how she slides on till she stands (ahead, backwards), a walk, hit in the air, and
## in water (swimming, and staying where she is).
const MORE: Array[StringName] = [&"wind_right", &"wind_left", &"wind_over", &"whirl", &"twist", &"swoop", &"plunge_land", &"brake", &"brake_back", &"walk", &"blown", &"swim", &"tread"]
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
	feet_go_on = true
	drags_below = 0.30
	stays_on = true
	steps_apart = true
	shoulders_swing = 0.34
	guard_sways = 1.0
	swims_free = true
	follows = HER_FOLLOWS
	for hand in hands:
		for shape in hand.get_children():
			var grip := shape.get_node("Grip") as Node3D
			_grips[grip] = grip.position
	_make_other_hands()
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
	_slips = false
	_digs = 0.0
	_turns_back = 0.0
	_whips = false
	_walk = 0.0
	_hit = 9.0
	_air = 0.0
	_pumps.fill(0.0)
	_tucked = 0.0
	_gun_down()


## Caught by the hook she's off her feet at once: she doesn't run the last of the floor at its speed (dragged along it slowly, she steps). Walking her hips and arms swing with her steps too, and
## the slower she walks the longer a step takes.
func _step(now_flat: Vector3, delta: float) -> void:
	stride.slowest = lerpf(ThirdPersonStride.SLOWEST, 0.9, _walk)
	for i in 2:   # (a hand that has something to do stops swinging)
		if _hand_for[i] != &"idle" and i != _gun_hand():
			_pumps[i] = _near(_pumps[i], 0.0, 16.0, delta)
	super(Vector3.ZERO if _doing.pulled and (not _drags or now_flat.length() > DRAGGED) else now_flat, delta)
	var k := smoothstep(0.0, 1.0, _steps) * _walk
	_sway = lerpf(_sway, stride.swing, 0.6 * k)
	_swings_far = lerpf(_step_fast * smoothstep(0.0, 1.0, _steps), 1.0, 0.6 * k)
	_step_hips += Vector3(0.022 * sin(TAU * stride.phase), -0.014 * cos(2.0 * TAU * (stride.phase - 0.27)), 0.0) * k


## (Up a wall or down it her feet go as fast as she does.)
func _steps_at(flat: Vector3) -> Vector3:
	return flat.normalized() * _goes.length() / size if _s.wall != 0.0 else flat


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
	if _hit < 0.4 and fall_speed < 3.0:   # (a hit lifted her a hand's breadth: she never left her feet)
		return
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
	var by := _gun_hand()
	if by >= 0 and _gun_node().visible:
		has_it_up()
		_kick_from = _kicks()
		_since_kick = 0.0
	if _now.size() != BodyPose.PARTS or _fresh or _doing.dead or _doing.lying:
		return
	var much := lerpf(0.30, 1.6, hard) * liveliness * (1.5 if by >= 0 else 1.0)   # (one arm takes less of it than two)
	var g := 1.0
	if by == 1:   # (her other hand's: the other shoulder; and a slash or the guard goes on, it only shakes)
		g = -1.0
		much *= 0.4 if _doing.guard or _doing.act_t < _doing.act_length else 1.0
		end_flip()
	_shove(BodyPose.CHEST, Vector3(0.20, -0.24 * g, -0.05 * g) * much, 0.45)
	_shove(BodyPose.HIPS, Vector3(0.06, -0.09 * g, 0.0) * much, 0.2)
	_shove(BodyPose.HEAD, Vector3(-0.08, 0.10 * g, 0.0) * much, 0.2)   # (her eyes stay on it)
	_shove(BodyPose.HIPS_AT, Vector3(0.0, -0.02, 0.06) * much, 0.12)
	_shove(BodyPose.SWORD_AT if by == 1 else BodyPose.LEFT_AT, Vector3(-0.16 * g, 0.10, 0.14) * much, 0.3)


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
	arm_out = (BodyArm.UPPER + BodyArm.FORE) * 0.94 + TO_GRIP * hand_size   # (all but straight)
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
	var d := _doing
	_hit += _delta
	_air = _air + _delta if not d.on_floor and d.wall == 0.0 and not d.pulled and not d.mantle and not d.dead else 0.0
	_dashes = _dashes + _delta if d.dash > 0.5 else 0.0
	_drags = d.pulled and d.on_floor and _pulls > 0.12
	_how_she_walks(flat.length())
	_raises_it()
	super(going, flat)
	_reaches_out_with_gun()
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
	_goes_where(going, flat)
	_takes_it(flat.length())
	if d.sliding and _air > 0.08:   # (slid off an edge: her legs find nothing under them)
		var slides := _want
		_in_the_air(going, flat)
		_want = BodyPose.mix(slides, _want, smoothstep(0.08, 0.26, _air))
	if _drags:
		_is_dragged(flat.length())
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


# ---------------------------------------------------------------- when her speed isn't yours at once (softer Lab settings, a hit that throws her)

const SLIPS := Vector2(4.0, 0.8)   ## m/s: faster than the first she slides on when your keys let go of her or push against it, till she's slower than the second
const AGAINST := -0.35      ## how far back your keys push for that (-1 = right against the way she goes); less far she runs a curve
const DIGS := 12.0          ## m/s more each second: getting faster like that she leans into it with all she has
var _slips := false         ## her feet are planted and she slides on
var _slipped := false       ## ...the last time she braked it was that way
var _slip := PackedVector3Array()   ## how she stands in it
var _digs := 0.0            ## 0..1: how hard she works to get faster
var _turns_back := 0.0      ## 0..1: (in the air) your keys push against the way she flies
var _walk := 0.0            ## 0..1: she walks


## (Its tip is down there while she slides on, too.)
func drags_blade() -> bool:
	return super() or (_slips and _doing.act_t >= _doing.act_length)


func _slides_on(d: Doing, was: bool) -> bool:
	if d.broken > 0.0 or (_thrown < 0.1 and not was):   # (a blow has her first; if she's still sliding after it, she slides)
		return false
	if d.keys == null or not d.on_floor or d.sliding or d.low or d.mantle or d.dash > 0.5 or d.wall != 0.0 or d.slamming or d.pulled or d.dead or d.lying:
		return false
	var flat := Vector3(d.velocity.x, 0.0, d.velocity.z)
	if flat.length() < SLIPS.y or (not was and maxf(flat.length(), _was_flat.length()) < SLIPS.x):
		return false
	return _pushed(d) < 0.15 or _along(d) < (AGAINST if not was else 0.0)


static func _pushed(d: Doing) -> float:
	return (d.keys as Vector3).length() if d.keys != null else 0.0


## How far your keys push the way she goes: 1 = right along it, -1 = right against it (none: 0).
static func _along(d: Doing) -> float:
	return (d.keys as Vector3).normalized().dot(Vector3(d.velocity.x, 0.0, d.velocity.z).normalized()) if d.keys != null else 0.0


## Pushed back against the way she goes she whips round to it at once and slides (or flies) on backwards, till she goes that way too; let go of, she keeps
## facing as she did. Hit in the air she keeps looking at what hit her.
func faces(d: Doing) -> Vector3:
	var against := _pushed(d) > 0.15 and _along(d) < 0.0
	if _slides_on(d, _slips):
		_whips = against
		return d.keys if against else -global_basis.z
	var free := d.wall == 0.0 and not d.pulled and not d.mantle and not d.slamming and not d.sliding and not d.low and not d.swims and d.dash < 0.5
	if free and not d.on_floor and against and _along(d) < AGAINST and Vector2(d.velocity.x, d.velocity.z).length() > SLIPS.y:
		_whips = true
	elif not free or _pushed(d) <= 0.15 or _along(d) > 0.94:
		_whips = false
	if _whips:
		return d.keys
	if not free or _hit >= BLOWN or _pushed(d) > 0.15:
		return Vector3.ZERO
	return -global_basis.z if d.on_floor else _hit_from   # (thrown back on her feet she goes backwards: she doesn't turn her back on it)

var _whips := false         ## she has turned round to your keys, and doesn't go their way yet


func brakes(how: float) -> void:
	super(how)
	_slipped = false


func _notice_brakes(delta: float) -> void:
	var d := _doing
	var before := _was_flat.length()
	var slid := _slips
	_slips = _slides_on(d, slid)
	super(delta)
	var speed := _was_flat.length()
	if _slips:
		var way := (global_basis.orthonormalized().inverse() * _was_flat.normalized()).z
		if not slid or absf(way) > 0.35:   # (straight sideways she stays as she began, or a hair's turn of your view would swap her feet)
			_slips_back = way > 0.0
		var deep := lerpf(0.8 if _pushed(d) < 0.15 else 0.95, 1.0, smoothstep(1.0, 4.0, speed if slid else maxf(speed, before)))   # (turning round she stays down till she's off)
		_brake = deep if not slid else maxf(deep, _brake - 3.0 * delta)   # (the slower, the higher she stands; and a slide that's over in a blink is a whole one too)
		_braked = 0.0
		_slipped = true
		_slip = _how_she_slides()
	elif slid and _pushed(d) > 0.15:
		_braked = maxf(_braked, 0.13)   # (your keys have her again: off she goes, out of how low she is)
		_digs = 1.0
	elif slid and _brake > 0.0:
		_braked = maxf(_braked, 0.08)   # (slid out: up she comes)
	var digs := clampf(d.gains / DIGS, 0.0, 1.0) if d.on_floor and not d.sliding and d.dash < 0.5 and _pushed(d) > 0.15 and d.gains < 150.0 and not _fresh else 0.0   # (all her speed at once: nothing to work for)
	_digs = _near(_digs, digs, 14.0 if digs > _digs else 7.0, delta)


## Braced against the way she slides: ahead with her heel dug in and her weight behind it, backwards low on one hand; sideways her feet and hips turn that way.
func _how_she_slides() -> PackedVector3Array:
	var way := global_basis.orthonormalized().inverse() * _was_flat.normalized()
	var pose: PackedVector3Array = (_pose[&"brake_back"] if _slips_back else _pose[&"brake"]).duplicate()
	var turn := clampf(atan2(way.x, way.z) if _slips_back else atan2(-way.x, -way.z), -0.9, 0.9)
	var by := Basis(Vector3.UP, turn)
	for i: int in [BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.KNEE_R, BodyPose.KNEE_L]:
		pose[i] = by * pose[i]
	pose[BodyPose.HIPS].y += turn * 0.7
	pose[BodyPose.CHEST].y += turn * 0.35
	var shakes := _clock * 13.0   # (the floor rushes by under her boots)
	var k := clampf(_was_flat.length() / 10.0, 0.0, 1.0)
	pose[BodyPose.HIPS_AT].y += (0.014 * sin(shakes) - 0.03) * k
	pose[BodyPose.FOOT_L].y += 0.022 * absf(sin(shakes)) * k
	pose[BodyPose.CHEST].x += 0.035 * sin(shakes - 1.2) * k
	pose[BodyPose.LEFT_AT].y += 0.03 * sin(shakes - 2.0) * k
	return pose

var _slips_back := false    ## she slides on backwards


func _brakes_in(k: float) -> void:
	if not _slipped:
		super(k)
		return
	if k <= 0.0 or _doing.low:
		return
	_want = BodyPose.mix(_want, _slip, k)
	_want_quick = lerpf(_want_quick, 1.5, k)
	_across *= 1.0 - k
	_drives *= 1.0 - k


## All of her goes along with where she's thrown, flies or drives herself.
func _goes_where(going: Vector3, flat: Vector3) -> void:
	var d := _doing
	var speed := flat.length()
	var flies := not d.on_floor and not d.sliding and not d.mantle and d.wall == 0.0 and not d.pulled
	var back := clampf(-_along(d), 0.0, 1.0) * smoothstep(2.0, 8.0, speed) if flies and d.dash < 0.5 and not d.slamming and _pushed(d) > 0.15 else 0.0
	_turns_back = _near(_turns_back, back, 12.0, _delta)
	if d.dash > 0.5:
		var shakes := smoothstep(0.20, 0.36, _dashes)   # (a long one: the wind tears at her)
		_want[BodyPose.FOOT_R].y += 0.035 * sin(_clock * 21.0) * shakes
		_want[BodyPose.FOOT_L].y += 0.045 * sin(_clock * 18.0 + 1.0) * shakes
		_want[BodyPose.CHEST] += Vector3(0.03 * sin(_clock * 16.0), 0.0, 0.05 * sin(_clock * 9.0)) * shakes
		_want[BodyPose.LEFT_AT].y += 0.04 * sin(_clock * 19.0 + 2.0) * shakes
		if not d.on_floor:   # (a dash up or down: head first along it)
			_want[BodyPose.TILT].x += 0.85 * atan2(going.y, speed)
	elif d.wall != 0.0:   # (up a wall or down it: she runs the way she goes there too)
		_want[BodyPose.TILT].x += 0.9 * atan2(going.y, speed) * smoothstep(1.0, 4.0, going.length())
	elif d.slamming:   # (down and on ahead: her feet lead)
		_want[BodyPose.TILT].x += 0.7 * atan2(clampf(-flat.z, -30.0, 30.0), maxf(-going.y, 8.0))
		var shakes := smoothstep(0.35, 0.6, _slams)
		_want[BodyPose.FOOT_R].y += 0.03 * sin(_clock * 17.0) * shakes
		_want[BodyPose.FOOT_L].y += 0.03 * sin(_clock * 15.0 + 1.0) * shakes
		_want[BodyPose.LEFT_AT] += Vector3(0.0, 0.05 * sin(_clock * 13.0), 0.03 * sin(_clock * 11.0)) * shakes
	elif d.swims:
		pass
	elif flies:
		if not flipping():
			_want[BodyPose.TILT].z += clampf(d.turning * 0.05, -0.32, 0.32) * smoothstep(4.0, 12.0, speed)   # (she banks into a turn)
		if _turns_back > 0.0:   # (she throws herself round against her own flight: chest and arm the way you push, her legs still the other)
			if _pushed(d) > 0.15:
				_pushes = (global_basis.orthonormalized().inverse() * (d.keys as Vector3)).normalized()
			var on := -_pushes.z * _turns_back   # (below 0: facing what she aims at, she pushes away from it)
			_want[BodyPose.CHEST] += Vector3(-0.70 * on, 0.0, -0.30 * _pushes.x * _turns_back)
			_want[BodyPose.HIPS] += Vector3(-0.40 * on, 0.0, -0.20 * _pushes.x * _turns_back)
			_want[BodyPose.FOOT_R] += Vector3(-0.24 * _pushes.x * _turns_back + 0.05 * on, 0.02 * _turns_back, 0.24 * on)
			_want[BodyPose.FOOT_L] += Vector3(-0.20 * _pushes.x * _turns_back - 0.03 * on, 0.05 * _turns_back, 0.20 * on)
			_want[BodyPose.LEFT_AT] += Vector3(-0.08, 0.22, -0.30 * -_pushes.z) * _turns_back
	elif d.on_floor and not d.sliding and not d.low and _digs > 0.0:   # (getting faster is work: low, long and hard into every step)
		var on := clampf(-going.z / maxf(speed, 0.001), -0.4, 1.0)   # (backing off she leans away from what she faces, not into it)
		var slow := _digs * maxf(on, 0.0) * (1.0 - smoothstep(2.0, 6.5, speed))   # (as slow as this she'd stand up: she's in the run already)
		_want = BodyPose.mix_some(_want, _pose[&"run"], slow, [BodyPose.HIPS_AT, BodyPose.HIPS, BodyPose.CHEST, BodyPose.HEAD] + ([] if _carry.aims or d.guard else ARMS))
		_want[BodyPose.HIPS_AT].y -= 0.13 * _digs + 0.12 * slow
		_want[BodyPose.HIPS].x -= 0.22 * _digs * on
		_want[BodyPose.CHEST].x -= 0.50 * _digs * on
		_drives = maxf(_drives, 0.6 * _digs)

var _pushes := Vector3.FORWARD   ## the way your keys push her (her own space)
var _dashes := 0.0          ## seconds into a dash
var _air := 0.0             ## seconds off the floor
var _drags := false         ## the hook drags her along the floor
const DRAGGED := 5.0        ## m/s: up to here she steps after the chain, faster her boots just slide


## Dragged along the floor by the hook: leaning back against the chain, the arm with the launcher stretched out ahead; fast, her heels dug in.
func _is_dragged(speed: float) -> void:
	var fast := smoothstep(DRAGGED * 0.7, DRAGGED * 1.3, speed)
	var arm := _pose[&"hook_throw"] as PackedVector3Array
	_take(&"ready")
	_blend(&"brake", fast)
	_want[BodyPose.HIPS_AT] += Vector3(0.0, -0.10, 0.10) * (1.0 - fast)
	_want[BodyPose.HIPS].x += 0.16
	_want[BodyPose.CHEST] = Vector3(0.24 - 0.10 * fast, _want[BodyPose.CHEST].y * 0.5, 0.0)
	_want[BodyPose.CHEST].x += 0.03 * sin(_clock * 11.0) * fast
	_want[BodyPose.HIPS_AT].y += 0.014 * sin(_clock * 13.0) * fast
	_want = BodyPose.mix_some(_want, arm, 1.0, [BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])


# ---------------------------------------------------------------- hit in the air

const BLOWN := 0.55         ## seconds she flies the way a hit in the air threw her
var _hit := 9.0             ## seconds since a hit found her
var _hit_from := Vector3.ZERO   ## ...from there (flat, in the world)
var _hit_hard := 0.0


func struck(from: Vector3, hard: float) -> void:
	super(from, hard)
	_hit_from = (global_basis.orthonormalized() * Vector3(from.x, 0.0, from.z)).normalized()
	if _hit_from != Vector3.ZERO:
		_hit = 0.0
		_hit_hard = clampf(hard, 0.0, 1.0)
		_hit_side = signf(from.x) if absf(from.x) > 0.35 * from.length() else -_hit_side
	if _now.size() == BodyPose.PARTS and not _fresh and not _busy_hands():
		_shove(BodyPose.LEFT_AT, Vector3(-0.30, 0.40, 0.16) * hard, 0.34)
		_shove(BodyPose.SWORD_AT, Vector3(0.24, 0.34, 0.14) * hard, 0.30)


## Her hands do something a hit doesn't break off: a cut, a punch, the guard, a gun that stays on what she aims at.
func _busy_hands() -> bool:
	return _doing == null or _doing.guard or _doing.broken > 0.0 or _doing.act_t < _doing.act_length or _model != null and _carry.aims and (_gun_up > 0.0 or not _one_handed_gun())


const TAKES := Vector2(0.13, 0.42)   ## seconds a hit has all of her, and till she's herself again

## A hit goes through all of her, whatever she's doing: she's thrown away from where it came from, one shoulder first, her head back, her arms flung open. On the
## floor her knees give and her feet run on under her; off it the whole of her tips over. (How fast she goes doesn't change.)
func _takes_it(speed: float) -> void:
	var d := _doing
	if _hit > TAKES.y or d.guard or d.broken > 0.0 or d.mantle:
		return
	var k := _shaken()
	var away := global_basis.orthonormalized().inverse() * -_hit_from
	var free := d.on_floor or d.sliding
	if free:
		_want[BodyPose.HIPS_AT] += Vector3(0.08 * away.x, -0.11 if not d.sliding else 0.0, 0.10 * away.z) * k
		_want[BodyPose.HIPS] += Vector3(0.28 * away.z, 0.20 * _hit_side, -0.24 * away.x) * k
	elif not flipping():
		_want[BodyPose.TILT] += Vector3(away.z, 0.0, -away.x) * 0.42 * k
	_want[BodyPose.CHEST] += Vector3(0.72 * away.z, -0.62 * _hit_side, -0.52 * away.x) * k
	_want[BodyPose.HEAD] += Vector3(0.34 * away.z, 0.30 * _hit_side, -0.30 * away.x) * k
	if not _busy_hands():
		_want = BodyPose.mix_some(_want, _pose[&"guard_broken"], 0.85 * k, ARMS)
	if speed > 0.6 and free:
		_drives = maxf(_drives, 0.5 * k)
	_want_quick = lerpf(_want_quick, 2.2, k)


## 0..1: how much of a hit she still feels.
func _shaken() -> float:
	return _hit_hard * (1.0 - smoothstep(TAKES.x, TAKES.y, _hit))

var _hit_side := 1.0        ## which shoulder it takes (1 = her right one): straight from ahead or behind, one after the other


## It folds her over it and carries her off backwards, arms and legs last; with one of your keys down she's herself again in a blink.
func _is_blown() -> void:
	if _hit > BLOWN:
		return
	var k := _hit_hard * (1.0 - smoothstep(0.22, BLOWN, _hit)) if _pushed(_doing) <= 0.15 else 0.6 * _hit_hard * (1.0 - smoothstep(0.06, 0.24, _hit))
	_blend(&"blown", k)
	_want[BodyPose.TILT].x += 0.35 * k


# ---------------------------------------------------------------- in water

## Going somewhere she shoots through it head first in one long wave, from her chest down into her boots; staying where she is her legs tread and her arms
## keep her there.
func _swims(going: Vector3) -> void:
	var goes := smoothstep(1.2, 3.6, going.length())
	var t := _clock * 3.2
	_take(&"tread")
	_want[BodyPose.HIPS_AT].y += 0.03 * sin(t)
	_want[BodyPose.FOOT_R] += Vector3(0.08 * sin(t), 0.08 * cos(t), 0.30 * cos(t))
	_want[BodyPose.FOOT_L] += Vector3(-0.08 * cos(t), 0.08 * sin(t), 0.30 * sin(t))
	_want[BodyPose.LEFT_AT] += Vector3(0.10 * sin(t * 0.8), 0.06 * cos(t * 0.8), 0.10 * cos(t * 0.8))
	_want[BodyPose.SWORD_AT] += Vector3(-0.08 * sin(t * 0.8 + 0.6), 0.05 * cos(t * 0.8 + 0.6), 0.08 * cos(t * 0.8 + 0.6))
	if goes <= 0.0:
		return
	var tread := _want
	var wave := _clock * lerpf(5.0, 8.5, smoothstep(2.0, 7.0, going.length()))
	_blend(&"swim", 1.0)
	_want[BodyPose.CHEST].x += 0.13 * sin(wave)
	_want[BodyPose.HIPS].x -= 0.20 * sin(wave - 0.9)
	_want[BodyPose.FOOT_R] += Vector3(0.0, 0.03 * absf(sin(wave - 1.9)), 0.15 * sin(wave - 1.9))
	_want[BodyPose.FOOT_L] += Vector3(0.0, 0.03 * absf(sin(wave - 2.1)), 0.15 * sin(wave - 2.1))
	_want[BodyPose.CHEST].z += clampf(_doing.turning * 0.08, -0.4, 0.4)
	var along := going.normalized()
	if along.y > -0.98:
		var q := Quaternion(Vector3.UP, along)
		_want[BodyPose.TILT] = q.get_axis() * q.get_angle() * 0.92 if q.get_angle() > 0.001 else Vector3.ZERO
	_want = BodyPose.mix(tread, _want, goes)


func _how_she_walks(speed: float) -> void:
	var d := _doing
	var walks := 1.0 - smoothstep(3.6, 6.0, speed)
	if d.strolls > 0.0:   # (Sprint Mode's walk is a fast one: half of it is a run)
		walks = maxf(walks, 0.6 * (1.0 - smoothstep(d.strolls + 0.3, d.strolls + 2.0, speed)))
	walks *= smoothstep(0.7, 1.6, speed) * (1.0 - _digs)
	if not d.on_floor or d.sliding or d.low or d.mantle or d.dash > 0.5 or d.broken > 0.0 or d.dead or d.lying or _braked < 0.12:
		walks = 0.0
	_walk = walks if _fresh else _near(_walk, walks, 14.0, _delta)


## Slow enough to walk (a slower Run Speed, Sprint Mode, aiming): tall, her weight rolling from hip to hip, her shoulders against it, the blade low behind her.
func _runs(going: Vector3, speed: float) -> void:
	super(going, speed)
	if _walk <= 0.001:
		return
	_blend(&"walk", _walk)
	var rolls := sin(TAU * stride.phase) * _walk
	_want[BodyPose.HIPS].z += 0.10 * rolls
	_want[BodyPose.CHEST].z -= 0.05 * rolls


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
	if _doing.swims:
		_swims(going)
		return
	if going.y > 2.0 and _rose != _jumped:   # (up and off: she stretches, and the knee of the foot she has ahead goes up)
		_jumped = _rose
		_squashes(0.11)
		_other_leg = _foot[0].z < _foot[1].z
	var falls := maxf(-going.y, 0.0)
	var swoops := smoothstep(SWOOPS.x, SWOOPS.y, falls)
	_take(&"float")
	_blend(&"jump", smoothstep(0.05, 0.85, going.y / maxf(_rose, 11.0)))
	_blend(&"fall", smoothstep(1.0, 10.0, falls))
	_blend(&"swoop", swoops)
	if _other_leg:
		_want = _legs_changed(_want)
	_blend(&"reach", 1.0 - smoothstep(0.08, lerpf(0.20, 0.36, swoops), _doing.lands_in))   # (head first, she needs longer to get her feet under her)
	var ahead := clampf(-flat.z / 30.0, -0.6, 1.0)
	_want[BodyPose.CHEST].x -= 0.35 * ahead
	_want[BodyPose.HIPS].x -= 0.25 * ahead
	_treads(1.0)
	_is_blown()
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

const SWOOPS := Vector2(18.0, 36.0)   ## m/s down: from the first she tips over into a dive, by the second she's all the way in it
var _jumped := 0.0
var _other_leg := false     ## this jump began with her right knee: her legs do what the poses have the other way round
var _punches := false
var _screws := false        ## the turn in the air she makes is a screw
var _screw_leans := 1.0     ## radians she lies forward in it


## The same pose with her legs changed over, left for right.
static func _legs_changed(p: PackedVector3Array) -> PackedVector3Array:
	var out := p.duplicate()
	for i: int in [BodyPose.FOOT_R, BodyPose.KNEE_R]:
		out[i] = p[i + 1] * Vector3(-1.0, 1.0, 1.0)
		out[i + 1] = p[i] * Vector3(-1.0, 1.0, 1.0)
	out[BodyPose.TOES] = Vector3(p[BodyPose.TOES].y, p[BodyPose.TOES].x, p[BodyPose.TOES].z)
	out[BodyPose.HIPS] = p[BodyPose.HIPS] * Vector3(1.0, -1.0, -1.0)
	return out


## (She holds her line in the air; hanging there for long she keeps herself up in it.)
func _treads(k: float) -> void:
	super(k * lerpf(0.3, 1.0, smoothstep(0.8, 2.0, _air)))


func turns_over(axis: Vector3, times: float, seconds: float) -> void:
	if _too != null and _gun_up > 0.0:   # (it stays on what she aims at)
		return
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


## Taking the handle the other way round, her fist stays shut round it: she twirls it.
func _regrips(pose: StringName) -> StringName:
	return pose


## The sword turned over in her hand: once right round beside her, slow, fast, slow.
func _blade() -> Transform3D:
	var out := super()
	if _spin.turning():   # (up into the guard and down out of it: round in front of her, never through her)
		out.origin += _chest.basis * Vector3(0.10, 0.0, -0.24) * sin(PI * _spin.done())
		_blade_at = out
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
	# Between two things it does her hand goes round her shoulder with it, never past it.
	var moves := _path != null and not _carry.aims and not (_doing.blade != null or _doing.guard or _spin.turning() or _stuck > 0.0 or _doing.lying) \
			and not (_s.act == "swing" and _s.swing != null and _s.act_t < _s.swing.cuts_till() + STOPS.x)
	_moves_it = moves
	if moves:
		out.origin = _in_an_arc(0, out.origin, _delta)
		_blade_at = out
	else:
		_arcs[0].is_at(_chest_in.basis * (out.origin - _shoulder(0)))
	# On its way from one place to another it turns at a sword's speed. (Half a turn away, the short way there can be the other one a picture later.)
	var cuts := _doing.blade != null or _s.act == "swing" and _s.swing != null and _s.act_t < _s.swing.cuts_till() + STOPS.x
	var to := (_chest_in.basis * out.basis).get_rotation_quaternion()
	var off := _blade_was.angle_to(to)
	if off > BLADE_TURNS * _delta and not (_fresh or cuts or _spin.turning()):
		to = _blade_was.slerp(to, BLADE_TURNS * _delta / off)
		out.basis = _chest.basis * Basis(to)
		_blade_at = out
	_blade_was = to
	return out

## (Pulled in toward her shoulder only while it cuts or guards: on its way back her arm would fold up for it.)
func _pulled_in(at: Transform3D) -> Vector3:
	if not _moves_it:
		return super(at)
	_pull = _near(_pull, 0.0, 24.0, _delta)
	return (_shoulder(0) - at.origin).normalized() * _pull

var _moves_it := false      ## her blade is on its way from one thing to the next


## (A cut is over in a blink: her fist is round the handle as fast.)
func _fist_follows() -> float:
	return 80.0


const BLADE_TURNS := 60.0   ## radians a second, when it isn't cutting or going round into the guard
var _blade_was := Quaternion.IDENTITY   ## how it was turned, seen from her chest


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
	var side := _path.plane(s).side
	if spins and not _whirl_due and not _from_dash and _off_her_feet() and absf(side.x) > 0.5 and absf(_path.angle(s, 1.0)) > ALL_ROUND:
		flip(Vector3.UP, signf(side.x), 0.38)


## Nothing holds her where she is: in the air, or on her hip in a slide.
func _off_her_feet() -> bool:
	return _s.sliding or not _s.on_floor and _s.wall == 0.0 and not _doing.pulled and not _doing.mantle

const ALL_ROUND := 3.3      ## radians past where she faces: a slash that goes that far round her spins all of her with it


## How she stands with the blade where the next cut starts.
func _wound_up() -> PackedVector3Array:
	var low: PackedVector3Array = _pose[&"wind_right"] if _next.x > 0.0 else _pose[&"wind_left"]
	return BodyPose.mix(low, _pose[&"wind_over"], smoothstep(-0.1, 0.6, _next.y))


const LEANS_IN := Vector2(-0.30, -0.80)   ## radians: a cut to her right: how far her chest leans forward at least, and turns that way at most, till the blade is through

func _with_cut() -> void:
	var s := _s
	if s.act != "swing" or s.act_t >= s.act_length or _path == null or s.swing == null or s.lying or s.sliding or _from_dash:
		super()
		if s.act == "swing" and s.act_t < s.act_length and _path != null and s.swing != null and s.sliding and not _from_dash:
			_turns_with(s.swing, 0.75)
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
	_crosses = blow[BodyPose.SWORD_AT].x < 0.1 and (_pose[&"whirl"] if s.swing.is_big() and spins else _wound_up())[BodyPose.SWORD_AT].x > 0.2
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
			_turns_with(s.swing, 1.0)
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


## Off her feet (or on her hip in a slide) nothing holds her against the blade: all of her swings round after it, as far as the slash goes past her side, and the
## next cut takes her back the other way. One that goes all round her has her spinning already (cut_starts). (The blade itself stays on the line it hits along.)
func _turns_with(cut: SwordSwing, much: float) -> void:
	if flipping():
		return
	var t := _s.act_t
	var side := _path.plane(cut).side
	var way := signf(side.x) if absf(side.x) > 0.05 else 1.0
	var share := absf(side.x) / maxf(absf(side.x) + absf(side.y), 0.01)
	var past := clampf(absf(_path.angle(cut, 1.0)) - ROUND.x, 0.0, ROUND.y)
	var k := smoothstep(0.0, cut.cuts_till() + 0.05, t) * (1.0 - smoothstep(PAST_IT.y - 0.06, _s.act_length, t)) * much
	_want[BodyPose.TILT] += Vector3(-0.35 * signf(side.y) * (1.0 - share), way * past * lerpf(0.35, 1.0, share), 0.22 * way * share) * k

const ROUND := Vector2(0.45, 1.25)   ## radians: a slash that goes further than x past where she faces takes her along, up to y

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
	var from := 0.0 if flipping() else STOPS.x
	if _crosses:
		return _round_him(end, rest, smoothstep(from, CROSSES, past))
	return end.interpolate_with(rest, smoothstep(from, STOPS.y, past))

const CROSSES := 0.24      ## seconds after it has cut: a blade that goes round in front of her to her other side is there
var _crosses := false      ## this one ends on her left, and she needs the blade on her right next: straight there would be through her


# ---------------------------------------------------------------- her arms: an elbow and a wrist only go so far

const BENDS_BACK := 0.42           ## radians her free hand bends back with her arm up or flung out
const HELD_UP := 0.26              ## radians the launcher points up from her hand (its "Hand": hook_launcher.tscn)
const PALM_IN := 0.6               ## radians a hand that holds nothing turns in from its thumb straight ahead, her arm hanging
const BLADE_ALONG := 1.0           ## radians the blade points along her forearm or back over it at most (0 = straight across it)...
const BLADE_ROUND := Vector2(2.35, 1.75)   ## ...and round it, from where her fist has it by itself: out to her side, and in across her
const TURNS_BACK := 1.0            ## radians past straight the other way it still goes out to her side (what's further in comes round across her)


## An arm hangs on a ball: her hand goes round her shoulder in arcs, never straight past it, or her arm would fold right up and throw its elbow out and over
## like a puppet's. Where a pose or a move has her hand is only where it's on its way to.
class Arc:
	var way := Vector3.DOWN   ## from her shoulder to her hand, seen from her chest...
	var far := 0.6            ## ...and how far (metres)

	func is_at(off: Vector3) -> void:
		far = off.length()
		if far > 0.05:
			way = off / far

	## On to `to`, but no nearer to her shoulder than `least` has it there.
	func goes(to: Vector3, least: Callable, quick: Vector2, delta: float, at_once: bool) -> Vector3:
		var there := to.normalized() if to.length() > 0.12 else (to + way * (0.12 - to.length())).normalized()
		var off := way.angle_to(there)
		var axis := way.cross(there)
		if at_once:
			way = there
		elif off > 0.0001:
			axis = axis.normalized() if axis.length() > 0.0001 else Vector3.UP
			way = way.rotated(axis, minf(off * (1.0 - exp(-quick.x * delta)), quick.y * delta)).normalized()
		var out := maxf(to.length(), least.call(way))
		far = out if at_once else lerpf(far, out, 1.0 - exp(-quick.x * delta))
		return way * far

const ARC := Vector2(40.0, 15.0)   ## how quickly her hand goes round there (1/s), and radians a second at most
const THROWS := Vector2(60.0, 30.0)   ## ...and out to where the hook goes
const STRAIGHT := 0.92             ## how much of its length an arm has at least that hangs, swings back or is flung out to her side...
const OUT := 0.60                  ## ...and one held out: with a bend in it, straight out it is a scarecrow's
const FOLDS := 0.34                ## ...and metres from her shoulder to what she holds at least, with her hand in front of her or over her head
var _arcs: Array[Arc] = [Arc.new(), Arc.new()]


## That hand on its way there (her own space), in an arc. `throws`: out at the hook, wherever that is.
func _in_an_arc(i: int, to: Vector3, delta: float, throws := false) -> Vector3:
	var from := _shoulder(i)
	var off := _chest_in.basis * (to - from)
	return from + _chest.basis * _arcs[i].goes(off if throws else _can_reach(i, off), _least.bind(i), THROWS if throws else ARC, delta, _fresh)


## No arm goes far behind her back, and the higher it is the less.
func _can_reach(i: int, off: Vector3) -> Vector3:
	var g := 1.0 if i == 0 else -1.0
	var far := off.length()
	if far < 0.001:
		return off
	var to := off / far
	to.z = minf(to.z, lerpf(0.78, 0.30, smoothstep(-0.8, 0.1, to.y)))
	to.x = g * maxf(to.x * g, lerpf(-1.0, 0.12, smoothstep(-0.35, 0.15, to.z)))
	return to.normalized() * far


func _least(way: Vector3, i: int) -> float:
	var long := (BodyArm.UPPER + BodyArm.FORE) * lerpf(OUT, STRAIGHT, smoothstep(0.55, 0.9, -way.y)) + TO_GRIP * hand_size * 0.9
	var bends := maxf(smoothstep(0.1, -0.65, way.z), 0.85 * smoothstep(0.35, 0.85, way.y))
	return lerpf(long, FOLDS, bends) * (1.0 - _pumps[i])


## (An elbow that goes where it goes by itself has no such place.)
func _elbow_out(i: int, at: Vector3, way: Vector3) -> Vector3:
	return way if _hangs else super(i, at, way)


## The way that elbow points by itself with her hand there: down and a little out with her hand ahead of her, behind her with her arm down, down and back with
## it out to her side, ahead with it over her head. (Turned along with her arm from straight ahead: the one way that has no such place is up behind her back.)
func _elbow_way(i: int, at: Vector3) -> Vector3:
	var g := 1.0 if i == 0 else -1.0
	var to := (_chest_in.basis * (at - _shoulder(i))).normalized()
	var ahead := Vector3(0.24 * g, -0.34, -0.91).normalized()
	var way := Quaternion(ahead, to) * Vector3(0.45 * g, -1.0, 0.1).normalized() if to.dot(ahead) > -0.999 else Vector3(g, 0.0, 0.0)
	if _pumps[i] > 0.0:
		way = way.lerp(_swung[i], _pumps[i])
	return (_chest.basis * way).normalized()


# Running, a hand with nothing in it swings from her shoulder against her legs, its elbow bent and close by her side.
const PUMPS := Vector4(40.0, 44.0, 104.0, 80.0)     ## degrees: her upper arm ahead and back, her elbow bent ahead and back
const STROLLS := Vector4(20.0, 20.0, 34.0, 16.0)    ## ...and walking
var _pumps: Array[float] = [0.0, 0.0]   ## 0..1: how much that arm does so
var _swung: Array[Vector3] = [Vector3.BACK, Vector3.BACK]   ## ...and where its upper arm points then, seen from her chest


func _pumps_there(i: int, delta: float) -> Vector3:
	var g := 1.0 if i == 0 else -1.0
	var swings := -_swings_there() * g
	var d := _doing
	var busy := d.act in ["swing", "punch"] and d.act_t < d.act_length or d.guard or d.broken > 0.0 or _hit < TAKES.y or _drags or _drives > 0.6 or i == _gun_hand() and _gun_up > 0.0
	var much := _gun_carry().low_swings if i == _gun_hand() else 1.0
	_pumps[i] = _near(_pumps[i], 0.0 if busy else much * smoothstep(0.0, 1.0, _steps), 16.0, delta)
	var by := PUMPS.lerp(STROLLS, _walk) * PI / 180.0
	var hangs := (Vector3.DOWN + _chest_in.basis * Vector3.DOWN).normalized()
	var a := swings * (by.x if swings > 0.0 else by.y)
	var bent := lerpf(by.w, by.z, swings * 0.5 + 0.5)
	var upper := hangs.rotated(Vector3.RIGHT, a) + Vector3(0.16 * g, 0.0, 0.0)
	var fore := hangs.rotated(Vector3.RIGHT, a + bent) - Vector3(0.12 * g * maxf(swings, 0.0), 0.0, 0.0)
	_swung[i] = upper.normalized()
	return _swung[i] * BodyArm.UPPER + fore.normalized() * (BodyArm.FORE + TO_GRIP * hand_size)


# A gun in one hand: carried by her side, its arm going with her as an empty one does; thrown up at what she shoots, all of the arm from the shoulder. (Its
# numbers: CarryPose, "Down by her side".)
const KICKS := 0.34         ## seconds a shot has her arm thrown up
var _gun_up := 0.0          ## 0..1: down by her side .. pointing where she aims
var _since_shot := 9.0      ## seconds
var _since_kick := 9.0      ## seconds
var _kick_from := 0.0       ## how far up the shot before had it still thrown (0..1)
var _snaps := false         ## a shot out of an arm that was down: it's up in that very picture


func _one_handed_gun() -> bool:
	return _model != null and _carry.aims and _carry.hangs and not _two_hands()


## The hand with a gun in it that it holds alone: 0 = the one with the weapon (its only one), 1 = her other one (two weapons), -1 = neither.
func _gun_hand() -> int:
	return 1 if _too != null else 0 if _one_handed_gun() else -1


func _gun_node() -> Node3D:
	return held_too if _too != null else held


func _gun_carry() -> CarryPose:
	return _too_carry if _too != null else _carry


func _gun_down() -> void:
	_gun_up = 0.0
	_since_shot = 9.0
	_since_kick = 9.0
	_snaps = false


func hold(def: WeaponDef, model: WeaponModel) -> void:
	super(def, model)
	_gun_down()


## The arm is up at once, and the gun with it: the bullet leaves from there. (Just taken up it doesn't come up from where her hand was any more.)
func has_it_up() -> void:
	var i := _gun_hand()
	if i == 1 and _doing != null and not _doing.lying:
		held_too.visible = true   # (she has just put the bottle away, and there was no picture since)
	if i < 0 or not _gun_node().visible:
		return
	_tucked = 0.0
	_since_shot = 0.0
	_snaps = _snaps or i == 1 or _gun_up < 0.9 or _swapped < SWAP   # (beside a blade she may be running another way by the next shot)
	_gun_up = 1.0
	if i == 0:
		_swapped = SWAP
	if _snaps and _now.size() == BodyPose.PARTS and not _fresh and _doing != null and not _doing.dead and not _doing.lying:
		if i == 1:
			_point(0.0)
		var b := _aims_along()
		var at := Transform3D(b, _shoulder(i) + _reaches(i, b, 0.0) - b * (_grip_in_gun() if i == 0 else _hold_too).origin)
		_gun_node().transform = at * MirroredMesh.MIRROR if i == 1 and mirrored else at


## The way a gun of hers points, whichever hand it's in.
func _aims_along() -> Basis:
	return _turned.inverse() * Basis(_points)


## 0..1: how far a shot has it thrown up now. (Another one takes it on from where it is.)
func _kicks() -> float:
	return lerpf(_kick_from, 1.0, smoothstep(0.0, 0.03, _since_kick)) * pow(1.0 - _since_kick / KICKS, 2.0) if _since_kick < KICKS else 0.0


## From her shoulder to that hand as she points it.
func _reaches(i: int, look: Basis, kicks: float) -> Vector3:
	var c := _gun_carry()
	return look * Basis(Vector3.RIGHT, deg_to_rad(c.kick_arm) * kicks) * Vector3(0.05 if i == 0 else -0.05, 0.02, -c.reach + 0.04 * kicks)


func _grip_in_gun() -> Transform3D:
	var hold_at := held.global_transform.affine_inverse() * _model.friend_hand(false).global_transform
	return Transform3D(hold_at.basis.orthonormalized(), hold_at.origin)


func _raises_it() -> void:
	var d := _doing
	if _gun_hand() < 0:
		_gun_down()
		return
	var c := _gun_carry()
	_since_shot += _delta
	_since_kick += _delta
	var there := _too == null or absf(d.look) < GUN_TURNS + 0.05   # (beside a blade: she runs off another way, and it comes down)
	var up := float((_since_shot < c.stays_up and there or d.charges > 0.0 or d.aim > 0.1) and not (d.dead and _too != null))
	_gun_up = up if _fresh else move_toward(_gun_up, up, _delta / maxf(c.goes_up if up > 0.0 else c.goes_down, 0.001))


func _gun() -> Transform3D:
	var d := _doing
	if not _one_handed_gun() or d.lying or d.dead:
		return super()
	var pumps := _pumps_there(0, _delta)
	var low := _carry.low.lerp((pumps + Vector3(_carry.low_aside, 0.0, 0.0)).normalized() * pumps.length(), _pumps[0]) + FLUNG * _shaken()
	return _gun_in(0, _grip_in_gun(), low, _gun_up, _delta)


## Where the gun in that hand is: between `low` (where the hand is with the gun down: from her shoulder, seen from her chest) and pointing where she aims (`up`: 1).
## `hold_at`: where the hand is on it (its X toward the thumb).
func _gun_in(i: int, hold_at: Transform3D, low: Vector3, up: float, delta: float) -> Transform3D:
	var c := _gun_carry()
	var g := 1.0 if i == 0 else -1.0
	var k := smoothstep(0.0, 1.0, up)
	var from := _shoulder(i)
	var look := _aims_along()
	var kicks := _kicks()
	var high := _reaches(i, look, kicks)
	low = _chest.basis * low
	var to := low.normalized().slerp(high.normalized(), k) * lerpf(low.length(), high.length(), k)
	if _snaps:   # (down at her side: up it goes in the very picture of the shot)
		(_arcs[i] as Arc).is_at(_chest_in.basis * to)
	var at := _in_an_arc(i, from + to, delta, true)
	var way := _elbow_way(i, at) if _fresh or _snaps else _elbows[i].now(_chest.basis, (at - from).normalized())
	var fore := _forearm(i, at, way)
	var thumb := _folds(fore, way).rotated(fore, 0.15 * g)
	var by_itself := Basis(thumb, -fore, thumb.cross(-fore)) * hold_at.basis.inverse()
	var aims := look * Basis(Vector3.RIGHT, deg_to_rad(c.kick_gun) * kicks)
	_snaps = false
	var b := Basis(by_itself.get_rotation_quaternion().slerp(aims.get_rotation_quaternion(), k))
	return Transform3D(b, at - b * hold_at.origin)


const FLUNG := Vector3(0.22, 0.26, 0.10)   ## metres a hit throws that arm out and up while it's down


## Her chest goes along with that arm: her right shoulder ahead as she points it.
func _carries_a_gun() -> void:
	if not _one_handed_gun():
		super()
		return
	_want[BodyPose.CHEST].y = lerpf(_want[BodyPose.CHEST].y, deg_to_rad(34.0), _gun_up)
	_want[BodyPose.CHEST].x *= lerpf(1.0, 0.55, _gun_up)


# ---------------------------------------------------------------- two weapons: a gun in her other hand

# The blade is always the one in her right hand here; with it in her left one she is turned round (WholeBody.mirrored). Her other hand goes on doing what a
# free one does, with the gun in it: it hangs, swings as she runs, balances a cut, reaches out at the hook (only a ledge it doesn't take hold of). To shoot it
# goes up as a gun held alone does.
const BESIDE := &"beside"   ## (what a hand does: _arm)
var _too: WeaponModel       ## (null: that hand is empty)
var _too_carry: CarryPose
var _hold_too := Transform3D.IDENTITY   ## where that hand is on it
var _tucked := 0.0          ## 0..1: held down by her side, whatever it did, while a spin turns her round

@onready var held_too: Node3D = $Figure/HeldToo   ## it hangs here


func hold_too(def: WeaponDef, model: WeaponModel) -> void:
	_too = model
	_too_carry = def.carry_now() if model != null else null
	_gun_down()
	_points_from = 0.7 if model != null else 1.5
	held_too.visible = model != null
	if model != null:
		_out = 0.0   # (the hook's launcher was in it)
		launcher.visible = false


func _has_a_gun() -> bool:
	return _too != null or super()


## (She runs the way she goes and turns round to shoot: the gun stays on what it points at meanwhile.)
func turns_to(yaw: float) -> void:
	if _too != null:
		_points = Quaternion(Vector3.UP, sided(_faced - yaw)) * _points
	_faced = yaw
	super(yaw)

var _faced := 0.0


## ...and thrown up out of an arm that was down it's on it in that very picture.
func _point(delta: float) -> void:
	super(9.0 if _too != null and _snaps else delta)


## That shoulder ahead as she points it, unless she cuts or guards: then the blade has her.
func _reaches_out_with_gun() -> void:
	if _too == null or _doing.dead or _doing.lying or _doing.guard:
		return
	_want[BodyPose.CHEST].y = lerpf(_want[BodyPose.CHEST].y, deg_to_rad(-34.0), _gun_up)
	_want[BodyPose.CHEST].x *= lerpf(1.0, 0.55, _gun_up)


func _left_with_gun(delta: float) -> void:
	var d := _doing
	held_too.visible = not d.drinking and not d.lying   # (a bottle in it, or down on the floor with her: put away)
	if not held_too.visible:
		super._left(delta)
		return
	_reaches_for_hook(delta)
	var h := _too.friend_hand(_too_carry.left_leads) as Node3D   # (a bow is made for the left hand: it has a place for it)
	var side := Vector3.ONE if h != null and _too_carry.left_leads else OTHER_SIDE
	if h == null:
		h = _too.friend_hand(false)
	var on := held_too.global_transform.affine_inverse() * h.global_transform
	var x := (on.basis.x * side).normalized()
	var y := on.basis.y * side
	y = (y - x * y.dot(x)).normalized()
	_hold_too = Transform3D(Basis(x, y, x.cross(y)), on.origin * side)
	var pumps := _pumps_there(1, delta)
	var off := _soft(_now[BodyPose.LEFT_AT] - SHOULDER * OTHER_SIDE, 0.6)
	off.x = minf(off.x, -_too_carry.low.x * smoothstep(-0.25, -0.45, off.y))   # (hanging down, the gun is clear of her leg)
	var low := off.lerp((pumps - Vector3(_too_carry.low_aside, 0.0, 0.0)).normalized() * pumps.length(), _pumps[1])
	low = low.lerp(_chest_in.basis * _at_hook * arm_out, smoothstep(0.0, 1.0, _holds_out))
	low += Vector3(-0.05, -0.10, 0.20) * d.changing_too
	var spun := clampf(_flip_t / _flip_len, 0.0, 1.0) if flipping() else 0.0   # (she spins out of a cut: it's down by her side meanwhile, or it would sweep through her. Broken off, till she has turned back)
	_tucked = maxf(smoothstep(0.0, 0.15, spun) * (1.0 - smoothstep(0.8, 1.0, spun)), minf(_tucked, smoothstep(0.1, 0.8, _flip_rest.angle_to(Quaternion.IDENTITY))))
	var gun := _gun_in(1, _hold_too, low, _gun_up * (1.0 - d.changing_too) * (1.0 - _tucked), delta)
	var pose := (h as HandHold).pose if h is HandHold else &"gun"
	_arm(1, gun * _hold_too, pose, false, Vector3.BACK, BESIDE, delta)
	var hand := _hand_at[1] as Transform3D   # (it goes where her hand really is)
	var its := Transform3D(Basis(-hand.basis.x, hand.basis.y, -hand.basis.z), hand.origin - _short_by) * _hold_too.affine_inverse()
	held_too.transform = its * MirroredMesh.MIRROR if mirrored else its


## With a gun in that hand there's no launcher: the chain comes from her wrist.
func _bring_launcher(delta: float) -> void:
	if _too == null:
		super(delta)


func rope_from() -> Vector3:
	if _too == null:
		return super()
	var hand := _hand_at[1] as Transform3D
	return figure.global_transform * (hand.origin + hand.basis.y * TO_GRIP)


# ---------------------------------------------------------------- turned round left for right (WholeBody.mirrored)

## Something of hers in the world as you see it: turned round, she is in a mirror, but her hair isn't.
func _as_seen(at: Transform3D) -> Transform3D:
	return at * MirroredMesh.MIRROR if mirrored else at


## Turned round, what in here is her right hand shows the shape of her left one, and the other way round: those hang under them, hidden till then.
func _make_other_hands() -> void:
	for i in 2:
		for shape in hands[i].get_children():
			var across := hands[1 - i].get_node_or_null(NodePath(shape.name))
			if across == null:
				continue
			var its := _mesh_in(shape)
			var other := MeshInstance3D.new()
			other.name = &"Other"
			other.mesh = _mesh_in(across).mesh
			other.transform = MirroredMesh.MIRROR
			other.visible = false
			_other_hands[its] = other
	for its: MeshInstance3D in _other_hands:
		its.add_child(_other_hands[its])


static func _mesh_in(shape: Node) -> MeshInstance3D:
	return shape as MeshInstance3D if shape is MeshInstance3D else shape.get_node("Mesh") as MeshInstance3D

var _other_hands := {}      ## the mesh of a hand's shape -> the other hand's, under it


func _other_way_round() -> void:
	super()
	for its: MeshInstance3D in _other_hands:
		var other := _other_hands[its] as MeshInstance3D
		other.visible = mirrored
		its.layers = 0 if mirrored else other.layers   # (not drawn, but what's under it is)
	var rounds := {}
	for b: int in _rounds:
		rounds[OTHER_BONE[b]] = (_rounds[b] as Joint).other_way()
	_rounds = rounds
	_free = [other_turn(_free[1]), other_turn(_free[0])]
	_shoulders = [_shoulders[1] * OTHER_SIDE, _shoulders[0] * OTHER_SIDE]
	for i in 2:   # (from where that hand is now: the one with the weapon goes its own way, no arc)
		_arcs[i].is_at(_chest_in.basis * ((_hand_at[i] as Transform3D).origin - _shoulder(i)))
		_turn[i] = (_hand_at[i] as Transform3D).basis.y
	var takes := (_hand_at[0] as Transform3D).basis   # (that hand closes on the handle the way it was turned)
	_on_handle.go_at_most(_chest.basis, takes.x.normalized(), takes.y, TAU, true)
	_swung = [_swung[1] * OTHER_SIDE, _swung[0] * OTHER_SIDE]
	_pumps.reverse()
	_blade_was = other_turn(_blade_was)
	_long_way *= OTHER_SIDE
	_pushes *= OTHER_SIDE
	_slip = BodyPose.other_way(_slip)
	_hit_side = -_hit_side
	_other_leg = not _other_leg
	_goes_first = -1


## Her shoulders go with her arms: ahead as she reaches ahead, up as she reaches up, back as an arm swings back.
func _shoulder(i: int) -> Vector3:
	return super(i) + _chest.basis * _shoulders[i]

const SHOULDER_GOES := Vector3(0.035, 0.045, 0.05)   ## metres at most: in, up, ahead (back: half of it)
var _shoulders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _bones() -> void:
	super()
	for i in 2:
		var g := 1.0 if i == 0 else -1.0
		var arm := (_chest_in.basis * ((_hand_at[i] as Transform3D).origin - _shoulder(i))) / 0.66
		var to := Vector3(-g * maxf(-arm.x * g, maxf(-arm.z, 0.0) * 0.4) * SHOULDER_GOES.x, smoothstep(-0.5, 0.9, arm.y) * SHOULDER_GOES.y, (arm.z if arm.z < 0.0 else arm.z * 0.5) * SHOULDER_GOES.z)
		_shoulders[i] = to if _fresh else _shoulders[i].lerp(to, 1.0 - exp(-30.0 * _delta))


## Her hand with nothing in it: there, straight on from its forearm; the higher the arm the further back it bends (straight on it would droop like a claw).
func _hangs_free(i: int, to: Vector3, delta: float) -> Transform3D:
	var pumps := _pumps_there(i, delta)
	var off := _chest_in.basis * (to - _shoulder(i))
	var at := _in_an_arc(i, _shoulder(i) + _chest.basis * _soft(off, 0.6).lerp(pumps, _pumps[i]), delta)
	var way := _elbow_way(i, at) if _fresh else _elbows[i].now(_chest.basis, (at - _shoulder(i)).normalized())   # (where her elbow is, not where it's going)
	var fore := _forearm(i, at, way)
	var thumb := _folds(fore, way).rotated(fore, PALM_IN * (1.0 if i == 1 else -1.0))
	var raised := smoothstep(-0.85, -0.35, _arcs[i].way.y) * (1.0 - _pumps[i])
	fore = fore.rotated(thumb.normalized(), BENDS_BACK * raised * (-1.0 if i == 0 else 1.0))
	return Transform3D(Basis(thumb, -fore, thumb.cross(-fore)), at)


## How her steps swing her arms, as _sway: a little early, as an arm takes a moment to get there and goes ahead with the knee, not with the foot.
func _swings_there() -> float:
	return cos(TAU * (stride.phase + ARMS_LEAD)) * _swings_far

const ARMS_LEAD := 0.12   ## of two steps
var _swings_far := 0.0    ## 0..1


## An elbow that hangs by itself is quicker than one that holds something up.
func _elbow_follows(i: int, what: StringName) -> float:
	return maxf(super(i, what), 45.0) if what == &"idle" else super(i, what)


## Her sword arm swings a little with her steps too, all of it from the shoulder. It keeps its line: her chest turns with every step, her arm and the blade don't
## turn with it, or the blade would whip half round her at every step.
func _sword_hand() -> Vector3:
	var ahead := -_swings_there() * (0.5 if _path != null and _path.st.hand_grip == BladeStats.HandGrip.NORMAL else 1.0)   # (that way round the blade beats along with it)
	var off := _soft(_now[BodyPose.SWORD_AT] - SHOULDER, 0.45) + (SWORD_AHEAD * maxf(ahead, 0.0) + SWORD_BACK * maxf(-ahead, 0.0)) * (0.0 if _doing.guard else 1.0)
	return SHOULDER + _as_steady(off.rotated(Vector3.RIGHT, ahead * deg_to_rad(SWORD_SWINGS)))


## Nobody holds an arm out level at her side: its weight pulls it down. `off`: from her shoulder to her hand, seen from her chest; `keeps`: how much of what
## is above halfway up it keeps. (Straight ahead and over her head it does something, and stays.)
func _soft(off: Vector3, keeps: float) -> Vector3:
	var down := _chest_in.basis * (_turned.inverse() * Vector3.DOWN)
	var up := off.angle_to(down)
	var over := up - ARM_OUT
	var axis := off.cross(down)
	if over <= 0.0 or axis.length() < 0.001:
		return off
	var much := smoothstep(0.75, 0.25, -off.normalized().z) * smoothstep(2.5, 1.9, up)
	return off.rotated(axis.normalized(), over * (1.0 - keeps) * much)

const ARM_OUT := 0.75   ## radians

const SWORD_AHEAD := Vector3(-0.09, 0.15, -0.04)   ## metres its hand comes in and up as it goes ahead, its elbow closing...
const SWORD_BACK := Vector3(0.07, 0.02, 0.05)      ## ...and out to her side as it goes back
const SWORD_SWINGS := 17.0   ## degrees ahead, and as far back


func _at_rest() -> Transform3D:
	return _held_at(_sword_hand(), _as_steady(_now[BodyPose.SWORD_POINTS]), _as_steady(_now[BodyPose.SWORD_EDGE]))


## A way seen from her chest as it is between two steps -> the same way seen from her chest now.
func _as_steady(way: Vector3) -> Vector3:
	return _chest_in.basis * (_leaning(_lean - _chest_sways()) * way)


## The way that forearm goes with what her hand holds there, her hand straight on from it...
func _forearm(i: int, at: Vector3, way: Vector3) -> Vector3:
	var from := _shoulder(i)
	var to := (at - from).normalized()
	var fore := BodyArm.FORE + TO_GRIP * hand_size
	var far := clampf(from.distance_to(at), 0.05, (BodyArm.UPPER + fore) * 0.999)
	var along := clampf((BodyArm.UPPER * BodyArm.UPPER + far * far - fore * fore) / (2.0 * BodyArm.UPPER * far), -1.0, 1.0)
	var elbow := from + (to * along + (way - to * way.dot(to)).normalized() * sqrt(1.0 - along * along)) * BodyArm.UPPER
	return (at - elbow).normalized()


## ...and the way her elbow folds: where her thumb points by itself.
func _folds(fore: Vector3, way: Vector3) -> Vector3:
	return -(way - fore * way.dot(fore)).normalized()


## (WholeBody pushes every raised elbow down again, round to the front if it has to. Hers knows by itself where it goes.)
func _elbow_cost(i: int, from: Vector3, wrist: Vector3, way: Vector3, past: Callable, was: float, a: float) -> float:
	if not _hangs:
		return super(i, from, wrist, way, past, was, a)
	var el := _elbow_at(from, wrist, way, a)
	_over = past.call(el - wrist)
	return maxf(_over, 0.0) * 9.0 + maxf(_over - 0.1, 0.0) * 40.0 + a * a * 0.4 + absf(a - was) * 0.02 + arm_in_body(i, from, el, wrist) * 80.0

var _hangs := false   ## the arm that's being placed is one of those that go where they go by themselves


func _two_hands() -> bool:
	var h: Node3D = _model.friend_hand(true) as HandHold if _model != null else null
	while h != null and h != _model:   # (not whether you see her: right up against the camera she isn't drawn)
		if not h.visible:
			return false
		h = h.get_parent_node_3d()
	return h != null


## The blade at rest never points where her fist can't have it, held either way round (Hand Grip: the blade comes out by her thumb, or by her little finger).
func _held_at(at: Vector3, points: Vector3, edge: Vector3) -> Transform3D:
	if _path == null:
		return super(at, points, edge)
	var hand := _half() + _chest.basis * at
	var way := _elbow_way(0, hand)
	var fore := _forearm(0, hand, way)
	var by_itself := _folds(fore, way) * (-1.0 if _path.st.hand_grip == BladeStats.HandGrip.REVERSE else 1.0)
	var side := fore.cross(_folds(fore, way))   # (out, away from her)
	var b := (_chest.basis * points).normalized()
	var along := asin(clampf(b.dot(fore), -1.0, 1.0))
	var turned := atan2(b.dot(side), b.dot(by_itself) + 0.3 * absf(b.dot(fore)))   # (along her arm any way round would do: the one it has by itself)
	along = _no_more_than(along, BLADE_ALONG)
	turned = wrapf(turned, TURNS_BACK - PI, TURNS_BACK + PI)
	turned = _no_more_than(turned, BLADE_ROUND.x if turned > 0.0 else BLADE_ROUND.y)
	_blade_round = turned if _fresh else lerpf(_blade_round, turned, 1.0 - exp(-BLADE_COMES * _delta))   # (the one side it can be furthest round and the other are a picture apart)
	turned = _blade_round
	b = (by_itself * cos(turned) + side * sin(turned)) * cos(along) + fore * sin(along)
	return super(at, _chest.basis.inverse() * b, edge)


const BLADE_COMES := 24.0    ## 1/s: how quickly it goes round there
var _blade_round := 0.0     ## how far round her forearm the blade is from where it would be by itself (radians)


## `v`, but never past `most` either way (from two thirds of it on it gives less and less).
static func _no_more_than(v: float, most: float) -> float:
	var free := most * 0.66
	var over := absf(v) - free
	return v if over <= 0.0 else signf(v) * (free + (most - free) * (1.0 - exp(-over / (most - free))))


## With nothing in it her right hand does what her left one does: it swings against it as she runs, and hangs, reaches out and catches her where the pose
## would have the sword.
func _right(delta: float) -> void:
	if held.visible or _s.lying:
		super(delta)
		return
	_arm(0, Transform3D(Basis.IDENTITY, _half() + _chest.basis * _now[BodyPose.SWORD_AT]), &"fist" if _makes_fists() else &"open", false, Vector3.BACK, &"idle", delta)


## (An arc and the way her steps swing it come in _arm, once it's known what the hand does.)
func _left_hand() -> Vector3:
	return _now[BodyPose.LEFT_AT]


## The launcher points along her forearm, wherever the arm is: pointing another way, her elbow would come up for it.
func _left(delta: float) -> void:
	if _too != null:
		_left_with_gun(delta)
		return
	var points := _now[BodyPose.LEFT_POINTS]
	if _out > 0.0 or _s.rope is Vector3:
		var at := _half() + _chest.basis * _left_hand()
		var way := _elbow_way(1, at)
		var fore := _forearm(1, at, way)
		_thumb = _folds(fore, way).rotated(fore, PALM_IN)
		fore = fore.rotated(fore.cross(_thumb).normalized(), HELD_UP)
		_now[BodyPose.LEFT_POINTS] = _chest_in.basis * fore
	super(delta)
	_now[BodyPose.LEFT_POINTS] = points


## Her left hand with nothing in it goes straight on from her forearm (_hangs_free); running she makes a fist, as her right one does.
func _hold_nothing(rest: Transform3D, delta: float) -> void:
	_arm(1, Transform3D(Basis.IDENTITY, rest.origin), &"fist" if _makes_fists() else &"open", false, Vector3.BACK, &"idle", delta)


func _makes_fists() -> bool:
	return _steps > 0.5 and _walk < 0.5


## The hook's launcher as her hand has it: its top is where her thumb is.
func _pointing(way: Vector3) -> Basis:
	var up := _thumb - way * _thumb.dot(way)
	return Basis.looking_at(way, up) if up.length() > 0.05 else super(way)

var _thumb := Vector3.FORWARD   ## where her left thumb points by itself (her own space)
