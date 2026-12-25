@tool
class_name HighHorseRig
extends FleshRig
## High Horse's body: a trunk ten metres up on four legs of five bones each. A foot stays where it stands until the body has gone on far enough, then it
## steps: never sliding. For the stomp it takes the leg that gets to you best, folds it up over its back and drives the hoof down on where you will be.
## A leg you break hangs off by its skin; the whole horse comes down, and gets up again on the legs it has left.

@export_group("Pose")
## One leg pulled up and folded over its back: the stomp is coming.
@export_range(0.0, 1.0) var lift := 0.0
## That leg shot down: 1 = its hoof is on the floor.
@export_range(0.0, 1.0) var drop := 0.0
## It lies on the floor (over a half: it falls; back to 0: it gets up).
@export_range(0.0, 1.0) var down := 0.0
## Hurt: its head thrown up, its back jerks.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Standing")
## How high its trunk hangs over the floor, metres. More = its legs stretch straighter, and only its hooves are near you.
@export_range(3.0, 11.0, 0.1) var height := 9.6
## Each broken leg makes it stand this much lower, metres. More = easier to reach once it's lame.
@export_range(0.0, 3.0, 0.1) var lower_per_leg := 1.3
## How much it shakes for each broken leg, metres. 0 = it stands as still as before.
@export_range(0.0, 1.0, 0.01) var shakes := 0.10
## How fast its whole body turns, degrees per second. Less = heavier, slower to get round.
@export_range(10.0, 400.0, 5.0) var turns := 95.0

@export_group("Walking")
## Seconds a foot is in the air for one step (a little less when it hurries). More = slower, heavier steps.
@export_range(0.1, 1.5, 0.01) var step_time := 0.50

@export_group("Stomp")
## How high the hoof hangs over you before it comes down, metres. More = it comes from further up, faster.
@export_range(1.0, 9.0, 0.1) var hoof_height := 5.6
## The hoof stops following where you're going this long before it lands, seconds. More = easier to get away from.
@export_range(0.0, 1.0, 0.01) var lets_go := 0.27
## The hoof stands still at least this long after it landed, seconds: your time to cut that leg. (Its body going out of reach pulls it up sooner.)
@export_range(0.0, 5.0, 0.05) var hoof_stays := 1.3
## How hard the floor shakes under you as a hoof lands right beside you. 0 = not at all.
@export_range(0.0, 3.0, 0.05) var stomp_shake := 0.55
## You feel that this far away, metres: strongest beside it, nothing from here on.
@export_range(1.0, 80.0, 1.0) var shake_reach := 24.0
## What breaks out of the floor where it lands.
@export var stomp_bits: SparkLook
## The sound of the hoof landing.
@export var stomp_sound: SoundDef

@export_group("Falling down")
## How hard it falls when a leg breaks, metres per second per second. More = it's down sooner, less = more time to get out from under it.
@export_range(5.0, 80.0, 1.0) var falls_at := 25.0
## With you under it, it falls this far to the other side, metres. 0 = right on top of you (it never hurts you).
@export_range(0.0, 6.0, 0.1) var falls_aside := 2.6
## How fast it gets up, metres per second. More = back on its legs sooner.
@export_range(1.0, 40.0, 0.5) var rises := 9.0
## This many broken legs and it never gets up again.
@export_range(1, 5) var stays_down_after := 3
## How hard the floor shakes as it crashes down. 0 = not at all.
@export_range(0.0, 3.0, 0.05) var crash_shake := 1.0
## The sound of it crashing down.
@export var crash_sound: SoundDef

@export_group("Your hits")
## Standing up there, its head and trunk only take this share of your hits. 1 = all of it, as when it lies there.
@export_range(0.0, 2.0, 0.05) var up_there := 0.4
## On: you can break its legs while it lies there too. Off: only while it stands.
@export var legs_break_lying := false
## The sound of a leg snapping.
@export var snap_sound: SoundDef
## The colour of what runs out of a broken leg.
@export var blood := Color(0.17, 0.018, 0.03)

## The bones of a leg from its hip down, metres, and how high its fetlock is over the floor (tools/bodies/high_horse.js has the same).
const BONES := [2.4, 2.8, 2.9, 2.7, 2.1]
const LONG := 12.9
const SOLE := 0.84
const STUMP_BONES := 4                       # what's left of a broken one
const NECK := 1.0                            # one piece of its neck
const NECK_PIECES := 5
const NECK_AT := Vector3(0, 0.40, -1.95)     # where its neck starts, from the middle of its trunk
const LOIN_AT := Vector3(0, 0.3, 0.3)
const HIPS_AT := Vector3(0, 0.1, 1.2)        # (from its loin)
const JAW_AT := Vector3(0, -0.22, -0.36)
const TAIL_AT := Vector3(0, -0.12, 1.30)     # (from its hips)
const LIES_AT := 0.95
const LOCK := 1.0                            # one half of a lock of hair
const FAR_AWAY := 6.0                        # moved this far in a tick: it was put somewhere else
const STAYS := 100000.0                      # it never gets up again (seconds)
const LOOKS := 6.5                           # it looks for walls and floor from this high over where it stands...
const LOOKS_LYING := 1.5                     # ...and from this high when it lies there
const REACH := LONG * 0.95                   # a hoof comes down no further from its hip than this
const OFF_EDGE := 0.5                        # it stands this far from an edge
const KNEES := 2.4                           # its knees stand out this far from the line between its hip and its hoof, at most
const NEARER: Array[float] = [0.25, 0.5, 0.75]   # stone between its hip and there: it puts the hoof this much nearer to under its hip
const HALVES := 6                            # it looks this often for the last floor in reach, each time in half of what is left
const LIES_OVER := 2.5                       # lying, its hooves hang no deeper over an edge than this
const WIDE := 1.3                            # the room its trunk needs: to each side of its middle, ahead, behind
const AHEAD := 2.9
const BEHIND := 3.1
const HEAD_LONG := 0.9                       # its head stops this far before a wall
const HEAD_SWINGS := 0.5                     # ...and swinging nearer to one than this, it's pulled back
const HEAD_PULLS := 18.0                     # that fast (metres per second)

## One of its legs.
class Leg:
	var name := ""
	var front := true
	var side := 1.0
	var root: Node3D
	var joint := Vector3.ZERO     ## where on its root
	var bones: Array[Node3D] = []
	var hoof: Node3D
	var ends: Array[Node3D] = []  ## the splinters where it broke: on what is left, on what hangs
	var part: BodyPart            ## the one you can break
	var home := Vector3.ZERO      ## where its hoof stands, seen from its body
	var pole := Vector3.FORWARD   ## the way its first knee bends; the next one bends the other way
	var zig := PackedFloat32Array()
	var at := Vector3.ZERO        ## where its hoof is (the world)
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var gone := 1.0               ## how far through its step: 1 = it stands
	var held := 0.0               ## seconds it still stands there after a stomp
	var waits := 0.0              ## seconds till it looks again for a better place to stand
	var caught := false           ## there's stone between its hip and its hoof: it steps out of it
	var room := Vector2.ONE       ## how much room its knees have to bend out to its side, and ahead or behind: 1 = all they need, 0 = a wall right there
	var has := Vector2.ONE        ## (...as last seen: room goes there)
	var tip := 0.0                ## how far its toes point down
	var broken := false
	var hangs: LooseString        ## what hangs off a broken one
	var pull := Vector3.ZERO

## One lock of its hair.
class Lock:
	var string: LooseString
	var pieces: Array[Node3D] = []
	var on: Node3D
	var from := Vector3.ZERO      ## where on it
	var wide := 1.0
	var faces := Vector3.RIGHT    ## the way its flat side faces
	var line := PackedVector3Array()

var legs: Array[Leg] = []
var raised: Leg                   ## the leg it stomps with now
var stomps := 0                   ## how many hooves have come down
var _last: Leg
var _aims_at := Vector3.ZERO      # where the hoof comes down: this goes after...
var _ends_at := Vector3.ZERO     # ...this, as fast as you can still see it
var _stomps_with := -1            # (what the friends' games hear of its stomps) which leg (-1: none yet)...
var _stomps_on := Vector3.ZERO    # ...and where the hoof comes down, from the moment it stops following you
var _stomped_on := Vector3.ZERO   # that as it was when its last stomp was over: the same = where the next one comes down hasn't been said yet
var _landed := false
var _looks_at := 0                # (the leg it looks at this tick: is there stone in it?)
var _set := false
var _here := Transform3D.IDENTITY
var _away := Transform3D.IDENTITY   # (the world to this rig)
var _big := 1.0
var _stood := Vector3.INF
var _go := Vector3.ZERO           # how it moves (the world, evened out): down a ramp, down too
var _yaw := 0.0
var _up := 9.6                    # how high its trunk is now
var _falls := 0.0                 # how fast it comes down
var _lying := 0.0                 # 0 = up, 1 = it lies there
var _floor := 0.0
var _off := Vector3.ZERO          # its trunk swings: how far from its place, how fast, how it's tilted, how fast that
var _off_v := Vector3.ZERO
var _tilt := Vector3.ZERO
var _tilt_v := Vector3.ZERO
var _aside := Vector3.ZERO        # how far beside its place it falls (the world), and where to
var _aside_to := Vector3.ZERO
var _last_broken: Leg
var _head := Vector3.ZERO         # the world
var _head_v := Vector3.ZERO
var _j := PackedVector3Array()
var _hair: Array[Lock] = []
var _neck: Array[Node3D] = []
var _trunk_parts: Array[BodyPart] = []
var _ear := 0.0

@onready var chest: Node3D = $Chest
@onready var loin: Node3D = $Chest/Loin
@onready var hips: Node3D = $Chest/Loin/Hips
@onready var head: Node3D = $Head
@onready var jaw: Node3D = $Head/Jaw
@onready var hits: Node3D = $Hoof


func _ready() -> void:
	super()
	_up = height
	if _f != null:
		_f.part_broken.connect(_on_part_broken)
		_f.hit_taken.connect(_on_hit)
		_f.knocked_down.connect(_on_down)


func _build() -> void:
	legs.clear()
	limbs.clear()
	_hair.clear()
	_neck.clear()
	_trunk_parts.clear()
	_j.resize(BONES.size() + 1)
	for n: String in ["ForeR", "ForeL", "HindR", "HindL"]:
		var l := Leg.new()
		l.name = n
		l.front = n.begins_with("Fore")
		l.side = 1.0 if n.ends_with("R") else -1.0
		l.root = chest if l.front else hips
		l.joint = Vector3(0.50 * l.side, -0.34, -1.66) if l.front else Vector3(0.52 * l.side, -0.44, 0.48)
		l.home = Vector3(2.1 * l.side, 0, -2.9) if l.front else Vector3(2.3 * l.side, 0, 3.0)
		l.pole = Vector3(0.75 * l.side, 0.25, -1.0) if l.front else Vector3(0.8 * l.side, 0.25, 0.9)
		l.zig = PackedFloat32Array([1.15, -1.0, 1.25, -0.75] if l.front else [1.3, -0.8, 1.0, -1.0])
		for b: String in ["", "B", "C", "D", "E"]:
			l.bones.append(get_node(n + b))
		l.hoof = get_node(n + "Hoof")
		l.ends = [get_node(n + "D/Stump"), get_node(n + "E/Torn")]
		l.part = get_node_or_null(n + "E/Part") as BodyPart
		legs.append(l)
		_hold(l.root, l.bones[0], l.bones[1], l.bones[2])
		_hold(l.bones[2], l.bones[3], l.bones[4], l.hoof)
	for i in NECK_PIECES:
		_neck.append(get_node("Neck%d" % (i + 1)))
	_hold(chest, _neck[0], _neck[1], _neck[2])
	_hold(_neck[2], _neck[3], _neck[4], head)
	for n: Node3D in [chest, loin, hips, head] + _neck:
		var p := n.get_node_or_null("Part") as BodyPart
		if p != null:
			_trunk_parts.append(p)
	var i := 1
	for hangs: Array in [[0, 0.30, -0.10, 3.0], [0, -0.28, -0.55, 2.9], [1, 0.25, -0.05, 2.7], [1, -0.24, -0.50, 2.5], [2, 0.21, -0.05, 2.3], [2, -0.20, -0.50, 2.1], [3, 0.17, -0.05, 1.8], [3, -0.16, -0.50, 1.6], [4, 0.13, -0.10, 1.3], [5, 0.0, 0.30, 0.95]]:   # (the last one falls over its face)
		var on: Node3D = head if hangs[0] == NECK_PIECES else _neck[hangs[0]]
		_lock(["Mane%dA" % i, "Mane%dB" % i, "Mane%dC" % i], 4, hangs[3], on, Vector3(hangs[1], hangs[2], -lerpf(0.36, 0.20, hangs[0] / 5.0)), 1.0 if hangs[0] < 4 else 0.75, Vector3.RIGHT if on != head else Vector3.FORWARD)
		_hold(on, get_node("Mane%dA" % i), get_node("Mane%dB" % i), get_node("Mane%dC" % i))
		i += 1
	_lock(["Tail1", "Tail2", "Tail3", "Tail4"], 6, 5.0, hips, TAIL_AT, 1.15, Vector3.FORWARD)
	_lock(["Side1", "Side2", "Side3"], 6, 3.6, hips, TAIL_AT + Vector3(0.07, 0, 0), 0.95, Vector3.RIGHT)
	for n: String in ["Tail1", "Tail2", "Tail3", "Tail4", "Side1", "Side2", "Side3"]:
		_hold(hips, get_node(n), null, null)


func _lock(pieces: PackedStringArray, points: int, long: float, on: Node3D, from: Vector3, wide: float, faces: Vector3) -> void:
	var l := Lock.new()
	l.string = LooseString.new(points, long)
	for n in pieces:
		l.pieces.append(get_node(n))
	l.on = on
	l.from = from
	l.wide = wide
	l.faces = faces
	l.line.resize(points)
	_hair.append(l)


# These hang on each other, one after the other: its dead body holds together by it.
func _hold(on: Node3D, a: Node3D, b: Node3D, c: Node3D) -> void:
	var l := Limb.new()
	l.root = on
	l.upper = a
	l.lower = b
	l.foot = c
	limbs.append(l)


func _walks() -> bool:   # (its steps are heard where its hooves come down: _lands)
	return false


## How many of its legs are broken.
func broken() -> int:
	return legs.filter(func(l: Leg) -> bool: return l.broken).size()


## It lies on the floor now, in your reach.
func lies() -> bool:
	return _lying > 0.95


# ---------------------------------------------------------------- one tick

func _pose_body(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_goes(delta)
	_heads(delta)
	_falls_or_rises(delta)
	if not _set:
		_stands_here()
	if _f == null or not _f.health.is_dead:
		_stomp(delta)
		_steps(delta)
	_swings(delta)
	_place()
	for l in legs:
		_leg(l, delta)
	var blow := raised if raised != null else _last
	if blow != null:   # (what hits you is under that hoof)
		hits.position = _away * blow.at + Vector3.UP * 1.2
	_look_at_you(delta)
	_hangs(delta)


# How fast it goes, from where it was.
func _goes(delta: float) -> void:
	var at := global_position
	if _stood == Vector3.INF or at.distance_to(_stood) > FAR_AWAY:
		_set = false
		_stood = at
	if delta > 0.0:
		_go = _go.lerp((at - _stood) / delta, 1.0 - exp(-9.0 * delta))
	_stood = at
	speed = Vector2(_go.x, _go.z).length()


# Its body turns by itself, slowly, whatever way its fighter faces: with you under it, it stays as it is.
func _heads(delta: float) -> void:
	var over := get_parent() as Node3D
	var its := over.global_rotation.y if over != null else 0.0
	var want := _yaw
	if not _set:
		want = its
		_yaw = its
	elif turns_to_run and speed > 2.5:
		want = atan2(-_go.x, -_go.z)
	elif _f != null and _f.target != null and is_instance_valid(_f.target) and _f.situation != &"idle":
		var to := _f.target.global_position - global_position
		if Vector2(to.x, to.z).length() > 5.0:
			want = atan2(-to.x, -to.z)
	if down < 0.5:
		var turn := angle_difference(_yaw, want)
		var most := deg_to_rad(turns) * delta
		_yaw += clampf(turn * minf(delta * 5.0, 1.0), -most, most)
	rotation = Vector3(0.0, _yaw - its, 0.0)
	_here = global_transform
	_big = maxf(_here.basis.get_scale().y, 0.01)
	_away = _here.affine_inverse()


func _falls_or_rises(delta: float) -> void:
	if _f != null and _f.strings == null and broken() >= stays_down_after and _f.situation == &"fight" and not _f.is_down():
		_f.knock_down(STAYS)   # (a friend's game ran it till now, or it had something else to do: it can't stand up)
	var stand := maxf(height - lower_per_leg * broken(), LIES_AT)
	if _f == null:   # (its body alone, or in the editor: the pose as it's set)
		_up = lerpf(stand, LIES_AT, down)
	elif down > 0.5:
		_aside = _aside.move_toward(_aside_to, delta * maxf(_aside_to.length(), 1.0) * 1.6)
		if _up > LIES_AT or _falls < 0.0:
			_falls += falls_at * delta
			_up -= _falls * delta
			if _up <= LIES_AT:
				if _falls > 4.0:
					_crash()
				_up = LIES_AT
				_falls = -_falls * 0.14 if _falls > 4.0 else 0.0
	else:
		_falls = 0.0
		_up = move_toward(_up, stand, rises * delta * lerpf(0.55, 1.0, _lying))
		if not _f.is_down():   # (else its fall only begins)
			_aside_to = Vector3.ZERO
		_aside = _aside.move_toward(_aside_to, delta * 3.0)
	_lying = 1.0 - clampf((_up - LIES_AT) / maxf(stand - LIES_AT, 0.1), 0.0, 1.0)
	var takes := lerpf(up_there, 1.0, smoothstep(0.55, 0.9, _lying))
	for p in _trunk_parts:
		p.damage_mult = takes
	for l in legs:
		if l.part != null and _f != null:
			l.part.breakable = legs_break_lying or _lying < 0.5


# All of it where it is now, at once: it was put here.
func _stands_here() -> void:
	_set = true
	_go = Vector3.ZERO
	_stomp_is_over()
	_floor = global_position.y
	for l in legs:
		l.at = _clear_foothold(l, _here * l.home)
		l.gone = 1.0
		l.held = 0.0
	_head = Vector3.INF
	for h in _hair:
		h.string.points[0] = Vector3.INF


# ---------------------------------------------------------------- the stomp

func _stomp(delta: float) -> void:
	if lift <= 0.0 and drop <= 0.0:
		_landed = false
		if raised != null:   # (cut short: that leg just steps down)
			_steps_to(raised, _foothold(raised, _here * raised.home))
			_stomp_is_over()
		return
	if _landed:
		return
	var left := _f.falls_in() if _f != null else 0.0
	var told := _f != null and _f.strings != null and _stomps_with >= 0 and not legs[_stomps_with].broken   # (a friend's game runs it, and has said which)
	if raised == null:
		var spot := _spot(left)
		raised = legs[_stomps_with] if told else _nearest_leg(spot)
		if raised == null:
			return
		raised.from = raised.at
		raised.gone = 1.0
		raised.held = 0.0
		if not told:
			_stomps_with = legs.find(raised)
		_ends_at = _in_reach(raised, spot, left)
		_aims_at = _ends_at
	elif told and raised != legs[_stomps_with] and drop <= 0.0:   # (heard a moment late: it was another leg. Once it comes down, that's the leg of the next stomp)
		_steps_to(raised, _foothold(raised, _here * raised.home))
		raised = legs[_stomps_with]
		raised.from = raised.at
		raised.gone = 1.0
	elif told and _stomps_on != _stomped_on:
		_ends_at = _stomps_on
	elif left > lets_go:
		_ends_at = _in_reach(raised, _spot(left), left)
	elif _f != null and left < 0.0 and drop < 1.0 and _f.stage == Fighter.Stage.TELL:
		return
	elif not told:
		_stomps_on = _ends_at
	_aims_at = _aims_at.lerp(_ends_at, 1.0 - exp(-24.0 * delta))
	var high := _aims_at + Vector3.UP * hoof_height * _big
	raised.at = high.lerp(_aims_at, drop * drop) if drop > 0.0 else raised.from.lerp(high, smoothstep(0.0, 1.0, lift)) + Vector3.UP * sin(lift * PI) * 1.2 * _big
	raised.tip = lerpf(0.75, 0.0, smoothstep(0.3, 1.0, drop)) * smoothstep(0.0, 0.6, maxf(lift, drop))
	if drop >= 0.999:
		_stomped(raised)


# Where you will be as the hoof lands.
func _spot(left: float) -> Vector3:
	if _f == null or _f.target == null or not is_instance_valid(_f.target):
		return _here * Vector3(1.2, 0, -4.2)
	return _f.target.global_position.lerp(Foresight.at(_f.target, maxf(left, 0.0)), _f.def.aims_ahead)


# The leg that gets there easiest: not a broken one, and not the one that still stands there from its last stomp if another can.
func _nearest_leg(spot: Vector3) -> Leg:
	var best: Leg
	var least := INF
	for l in legs:
		if l.broken:
			continue
		var home := _here * l.home
		var d := Vector2(spot.x - l.at.x, spot.z - l.at.z).length() * 0.35 + Vector2(spot.x - home.x, spot.z - home.z).length() + (5.0 if l == _last else 0.0) + (6.0 if l.held > 0.0 else 0.0)
		if d < least:
			least = d
			best = l
	return best


# As near to `spot` as this leg gets in `left` seconds, walking on as it does now. It comes down from its hips: on whatever is over you there, not through it.
func _in_reach(l: Leg, spot: Vector3, left: float) -> Vector3:
	var on := _go * maxf(left, 0.0)
	return _foothold(l, spot, on, maxf(_hip(l).y, spot.y + 1.2))


func _stomped(l: Leg) -> void:
	l.at = _ends_at
	l.held = hoof_stays
	l.tip = 0.0
	_last = l
	_stomp_is_over()
	_landed = true
	stomps += 1
	_off_v.y -= 5.0
	_lands(l, stomp_shake, stomp_sound)
	if stomp_bits != null and _f != null:
		Fx.spray(stomp_bits, l.at + Vector3.UP * 0.1, Vector3.UP, [])


func _stomp_is_over() -> void:
	raised = null
	_stomped_on = _stomps_on


# A hoof comes down: heard, and felt if it's a stomp.
func _lands(l: Leg, shake: float, sound: SoundDef) -> void:
	if _f == null or Engine.is_editor_hint():
		return
	Sfx.play_def(sound, l.at)
	_shake(shake, l.at)


func _shake(how: float, at: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and how > 0.0:
		Fx.shake(how * clampf(1.0 - cam.global_position.distance_to(at) / shake_reach, 0.0, 1.0))


# ---------------------------------------------------------------- walking

func _steps(delta: float) -> void:
	var fast := speed / _big
	var way := Vector3(_go.x, 0, _go.z).normalized() if fast > 0.6 else Vector3.ZERO
	var takes := step_time * lerpf(1.0, 0.7, clampf(fast / maxf(run_at, 0.1), 0.0, 1.0))
	var ahead := clampf((stride + stride_per_speed * fast - fast * takes) * 0.5, 0.7, 4.0) * _big
	var air: Array[Leg] = []
	if raised != null:
		air.append(raised)
	for l in legs:
		if l.gone < 1.0 and not l.broken:
			_goes_through_step(l, way * ahead, takes, delta)
			if l.gone < 1.0:
				air.append(l)
	if _lying > 0.02:   # (its feet slip out from under it, each to its side: clear of its head)
		for l in legs:
			if not l.broken:
				if down > 0.5:
					l.at = l.at.lerp(_foothold(l, _here * Vector3(5.2 * l.side, 0, -0.6 if l.front else 3.6) + _aside), 1.0 - exp(-7.0 * delta))
		return
	_looks_at = (_looks_at + 1) % legs.size()
	legs[_looks_at].caught = _stone_between(legs[_looks_at], legs[_looks_at].at)
	legs[_looks_at].has = _room_for_knees(legs[_looks_at])
	var most := 2 if fast > run_at * 0.4 else 1
	var next: Leg
	var need := 1.0
	for l in legs:
		if l.broken or l.gone < 1.0 or l == raised:
			continue
		l.held = maxf(l.held - delta, 0.0)
		l.waits = maxf(l.waits - delta, 0.0)
		if l.waits > 0.0:
			continue
		var off := l.at - _here * _home(l)
		off.y = 0.0
		var want := maxf(-off.dot(way) / ahead, off.length() / (ahead * 1.7)) if way != Vector3.ZERO else off.length() / (1.1 * _big)
		if not _reaches(_hip(l), l.at, LONG * 0.965):   # (stretched as far as it goes)
			want = maxf(want, 1.0) + 4.0
			l.held = 0.0
		elif l.caught and l.held <= 0.0 and air.size() < most:
			want = maxf(want, 1.0) + 2.0
		elif l.held > 0.0 or air.size() >= most or (air.size() == 1 and broken() == 0 and air[0] != raised and (air[0].front == l.front or air[0].side == l.side)):
			continue
		if want > need:
			need = want
			next = l
	if next != null:
		var to := _clear_foothold(next, _here * _home(next) + way * ahead + _go * takes, _go * takes)
		if to.distance_to(next.at) > 0.4 * _big:
			_steps_to(next, to)
		else:   # (a wall or an edge: it stands as near as it gets)
			next.waits = 0.1


# Where a hoof stands when its body stands still. On fewer legs they come in under it, to carry it.
func _home(l: Leg) -> Vector3:
	var n := broken()
	if n == 0:
		return l.home
	var mid := Vector3.ZERO
	for o in legs:
		if not o.broken:
			mid += o.home / maxf(legs.size() - n, 1.0)
	return l.home - mid * (0.55 if n == 1 else 0.8)


func _steps_to(l: Leg, there: Vector3) -> void:
	l.from = l.at
	l.to = there
	l.gone = 0.0


func _goes_through_step(l: Leg, ahead: Vector3, takes: float, delta: float) -> void:
	var was := l.gone
	l.gone = minf(l.gone + delta / maxf(takes, 0.02), 1.0)
	if was < 0.6 and l.gone >= 0.6:   # (the last look at where it comes down)
		l.to = _clear_foothold(l, _here * _home(l) + ahead + _go * takes * 0.4, _go * takes * 0.4)
	var k := l.gone
	l.at = l.from.lerp(l.to, smoothstep(0.05, 0.96, k))
	l.at.y += step_height * _big * (sin(pow(k, 1.25) * PI) if k < 1.0 else 0.0)
	l.tip = sin(k * PI) * 0.7
	if k >= 1.0:
		l.at = l.to
		l.tip = 0.0
		_off_v.y -= 1.1
		_lands(l, 0.0, step_sound)


func _hip(l: Leg) -> Vector3:
	return _here * _in_rig(l.root) * l.joint


func _reaches(hip: Vector3, hoof: Vector3, far: float) -> bool:
	return hip.distance_to(hoof + Vector3.UP * SOLE * _big) <= far * _big


# Can a leg with its hip there put its hoof there? (A hair more than REACH: at the very end of it rounding would decide.)
func _can_stand(hip: Vector3, hoof: Vector3) -> bool:
	return _reaches(hip, hoof, REACH + 0.02) and hoof.y > _f.global_position.y - (LIES_OVER if down > 0.5 else LONG) * _big


# Where the hoof of this leg can stand for `p` (the world), as near as the leg reaches once its body has gone `on` further. Over an edge, with no floor in
# its reach below: on that edge. `from_y`: _on_floor_at.
func _foothold(l: Leg, p: Vector3, on := Vector3.ZERO, from_y := INF) -> Vector3:
	var at := _on_floor_at(p, from_y)
	if _f == null:
		return at
	var hip := _hip(l) + on
	if _can_stand(hip, at):
		return at
	var deep := hip.y - at.y - SOLE * _big
	if absf(deep) < REACH * _big:   # (on flat ground: as far as its leg gets)
		var level := _on_floor_at(hip + Vector3(at.x - hip.x, 0, at.z - hip.z).limit_length(sqrt(pow(REACH * _big, 2) - deep * deep)), from_y)
		if absf(level.y - at.y) < 0.1 and _can_stand(hip, level):
			return level
	for from: Vector3 in [hip, _f.global_position]:   # (on a slope or at an edge: the last floor in its reach on the way there, from under its hip, else from under its middle)
		var stands := _on_floor_at(from, from_y)
		if not _can_stand(hip, stands):
			continue
		for n in HALVES:
			var mid := _on_floor_at(stands.lerp(at, 0.5), from_y)
			if _can_stand(hip, mid):
				stands = mid
			else:
				at = mid
		if stands.y - at.y > OFF_EDGE * _big:   # (right behind it, it goes down: an edge)
			stands = _on_floor_at(stands + Vector3(from.x - stands.x, 0, from.z - stands.z).limit_length(OFF_EDGE), from_y)
		return stands
	return _foothold(l, p, Vector3.ZERO, from_y) if on != Vector3.ZERO else _floor_beside()


# The same, with no stone between its hip and that hoof: nearer to under its hip till there's none.
func _clear_foothold(l: Leg, p: Vector3, on := Vector3.ZERO) -> Vector3:
	var at := _foothold(l, p, on)
	if _f == null or not _stone_between(l, at, on):
		return at
	var under := _hip(l) + on
	for k in NEARER:
		var nearer := _foothold(l, Vector3(lerpf(at.x, under.x, k), at.y, lerpf(at.z, under.z, k)), on)
		if not _stone_between(l, nearer, on):
			return nearer
	return at


# Is there anything of the level between its hip (once its body has gone `on` further) and its hoof there?
func _stone_between(l: Leg, hoof: Vector3, on := Vector3.ZERO) -> bool:
	return _f != null and LevelRay.blocked(_f, get_world_3d().direct_space_state, _hip(l) + on, hoof + Vector3.UP * SOLE * _big)


# How much room its knees have (Leg.room): out to its side, and ahead or behind it, a third and two thirds down the leg.
func _room_for_knees(l: Leg) -> Vector2:
	var room := Vector2.ONE
	if _f == null:
		return room
	var space := get_world_3d().direct_space_state
	var hip := _hip(l)
	for k: float in [0.3, 0.6]:
		var from := hip.lerp(l.at, k)
		var side := LevelRay.hit(_f, space, from, from + _here.basis.x.normalized() * signf(l.pole.x) * KNEES * _big)
		if not side.is_empty():
			room.x = minf(room.x, from.distance_to(side["position"]) / (KNEES * _big))
		var along := LevelRay.hit(_f, space, from, from + _here.basis.z.normalized() * signf(l.pole.z) * KNEES * _big)
		if not along.is_empty():
			room.y = minf(room.y, from.distance_to(along["position"]) / (KNEES * _big))
	return room


# It balances on an edge, its middle already over it: the floor right beside it. (None: it falls.)
func _floor_beside() -> Vector3:
	var its := _f.global_position
	for n in 8:
		var at := _on_floor_at(its + Vector3.FORWARD.rotated(Vector3.UP, n * TAU / 8.0) * 1.5)
		if absf(at.y - its.y) < 1.0:
			return at
	return its


## The floor at `p` (the world), on this side of any wall between it and there; none: far below any reach. `from_y`: it looks down from there.
func _on_floor_at(p: Vector3, from_y := INF) -> Vector3:
	if _f == null or not is_inside_tree():
		return Vector3(p.x, global_position.y, p.z)
	var space := get_world_3d().direct_space_state
	var its := _f.global_position
	var high := its.y + lerpf(LOOKS, LOOKS_LYING, _lying)
	var from := Vector3(its.x, high, its.z)
	var to := Vector3(p.x, high, p.z)
	var wall := LevelRay.hit(_f, space, from, to)
	if not wall.is_empty():
		to = from + from.direction_to(to) * maxf(from.distance_to(wall["position"]) - 0.7, 0.0)
	var deep := Vector3(to.x, its.y - LONG * _big, to.z)
	var ground := LevelRay.hit(_f, space, Vector3(to.x, from_y if from_y < INF else high, to.z), deep)
	return ground["position"] if not ground.is_empty() else deep + Vector3.DOWN * LONG * _big


# ---------------------------------------------------------------- its trunk

# It hangs over its legs: it swings after them, leans off the one it lifts, sinks as one lands.
func _swings(delta: float) -> void:
	var want := Vector3.ZERO
	var tilt := Vector3.ZERO
	var n := 0
	for l in legs:
		if l.broken:
			tilt += Vector3(0.05 if l.front else -0.05, 0, -0.06 * l.side)
		elif l.gone >= 1.0 and l != raised:
			var off := _away * l.at - _home(l)
			want += Vector3(off.x, 0, off.z)
			n += 1
	if n > 0:
		want *= 0.30 / n
	want = want.limit_length(1.3)
	if _f != null:
		want += _away.basis * _off_walls(_here * Vector3(0, _up, 0), [Vector3.FORWARD * AHEAD, Vector3.BACK * BEHIND])
	if raised != null:
		var to := raised.home.normalized()
		var up := lift * (1.0 - drop)
		want += -to * 1.1 * up + to * 0.7 * drop + Vector3.UP * (0.55 * up - 0.7 * drop)
		tilt += Vector3(0.20 if raised.front else -0.14, 0, 0.13 * raised.side) * up - Vector3(0.10 if raised.front else -0.08, 0, 0.05 * raised.side) * drop
	var lame := broken() * shakes * (1.0 - _lying)
	want += Vector3(sin(_t * 9.1), sin(_t * 12.7) * 0.6, sin(_t * 10.3 + 1.0)) * lame
	want.y += sin(_t * 1.7) * 0.10
	tilt.x += 0.35 * stagger
	if _lying > 0.0:
		want = want.lerp(Vector3.ZERO, _lying)
		tilt = tilt.lerp(Vector3(0.05, 0.0, 0.30 * _falls_to()), _lying)
	_off_v += ((want - _off) * 46.0 - _off_v * 8.5) * delta
	_off += _off_v * delta
	_tilt_v += ((tilt - _tilt) * 60.0 - _tilt_v * 9.0) * delta
	_tilt += _tilt_v * delta
	_floor = lerpf(_floor, global_position.y, 1.0 - exp(-6.0 * delta))


# The side it rolls onto as it lies: off its broken leg.
func _falls_to() -> float:
	return -_last_broken.side if _last_broken != null else 1.0


func _place() -> void:
	var breath := sin(_t * (1.7 + 3.0 * _lying)) * 0.012
	var at := Vector3(_off.x, maxf(_up + _off.y, 0.8) + (_floor - global_position.y) / _big, _off.z) + _away.basis * _aside
	chest.transform = Transform3D(Basis.from_euler(_tilt), at)
	var bend := Vector3(-_tilt_v.x * 0.05 - 0.10 * lift + 0.16 * _lying, -_off_v.x * 0.03, _tilt_v.z * 0.04) + Vector3(breath, 0, 0)
	loin.transform = Transform3D(Basis.from_euler(bend.limit_length(0.4)), LOIN_AT)
	hips.transform = Transform3D(Basis.from_euler((bend * 1.2 + Vector3(0.10 * sin(_t * 3.1) * 0.2, 0, 0.12 * _lying * _falls_to())).limit_length(0.45)), HIPS_AT)


# ---------------------------------------------------------------- its legs

func _leg(l: Leg, delta: float) -> void:
	var hip := _in_rig(l.root) * l.joint
	l.room = l.room.move_toward(l.has, delta * 4.0)
	if l.broken:
		_broken_leg(l, hip, delta)
		return
	var turn := Basis(Vector3.UP, -0.10 * l.side) * Basis(Vector3.RIGHT, -l.tip)
	var ankle := _away * l.at + turn * Vector3.UP * SOLE
	var fold := smoothstep(0.0, 1.0, lift) * (1.0 - drop) if l == raised else 0.35 * sin(l.gone * PI)
	_bend(l, hip, ankle, BONES.size(), fold)
	l.hoof.transform = Transform3D(turn, _j[BONES.size()])


# What's left of it is pulled up under its belly; the rest hangs off it by the skin and swings.
func _broken_leg(l: Leg, hip: Vector3, delta: float) -> void:
	var end := hip + Vector3(l.home.x * 0.75, -0.56 * hip.y, l.home.z * 0.55)
	if _lying > 0.0:
		end = end.lerp(Vector3(l.home.x * 1.9, 0.3, l.home.z * 1.35) + _away.basis * _aside * 0.5, _lying)
	var there := _here * end
	if l.at.distance_to(there) > FAR_AWAY * 2.0:
		l.at = there
	l.pull += ((there - l.at) * 55.0 - l.pull * 7.0) * delta   # (it swings there)
	l.at += l.pull * delta
	_bend(l, hip, _away * l.at, STUMP_BONES, 0.0)
	var top := _here * _j[STUMP_BONES]
	l.hangs.floor_y = global_position.y + 0.45 * _big
	l.hangs.step(top, delta)
	var from := _away * l.hangs.points[0]
	var tip := _away * l.hangs.points[2]
	var bone := l.bones[4]
	_hang(bone, from, tip, Vector3.FORWARD)
	l.hoof.transform = Transform3D(bone.basis, from + (tip - from).normalized() * float(BONES[4]))


# Lays the first `count` bones of a leg from its hip to `end`: knees one way and the other by turns, however long the way is. `fold`: up in one high arch.
func _bend(l: Leg, hip: Vector3, end: Vector3, count: int, fold: float) -> void:
	var long := 0.0
	for k in count:
		long += float(BONES[k])
	var d := (end - hip).limit_length(long * 0.999)   # (a hoof it had to leave too far behind comes along with its leg)
	end = hip + d
	var far := maxf(d.length(), 0.01)
	var axis := d / far
	var slack := sqrt(maxf(1.0 - pow(minf(far / long, 1.0), 2.0), 0.0))
	var bends := Vector3(l.pole.x * lerpf(-0.35, 1.0, l.room.x), l.pole.y, l.pole.z * lerpf(-0.35, 1.0, l.room.y))   # (a wall beside it: its knees go the other way)
	var pole := (bends - axis * bends.dot(axis)).normalized()
	var out := Vector3(bends.x * 1.2, 0, bends.z).normalized()
	_j[0] = hip
	_j[count] = end
	var along := 0.0
	for k in range(1, count):
		along += float(BONES[k - 1])
		var p := hip + d * (along / long) + pole * l.zig[k - 1] * slack * 1.35
		if fold > 0.0:   # (up past its back and over, as a spider's leg: its hoof hangs from the far end)
			var a := along / long * PI
			p = p.lerp(hip + d * (0.5 - 0.5 * cos(a)) + (Vector3.UP * 5.0 + out * 1.5) * sin(a) + axis * 0.45 * signf(l.zig[k - 1]), fold)
		if _lying > 0.0:   # (its knees stand up round it)
			var top := hip.lerp(end, 0.40) + Vector3.UP * (3.3 - 0.5 * l.side)
			var bent: Vector3 = [hip.lerp(top, 0.5) + Vector3.UP * 0.5, top, top.lerp(end, 0.36) + pole * 0.8, top.lerp(end, 0.72) - pole * 0.7][k - 1]
			p = p.lerp(bent, _lying)
		_j[k] = p
	for go in 20:   # (each bone as long as it is; four rounds do, but for a leg folded up tight)
		for k in range(count - 1, 0, -1):
			_j[k] = _j[k + 1] + (_j[k] - _j[k + 1]).normalized() * float(BONES[k])
		for k in range(1, count):
			_j[k] = _j[k - 1] + (_j[k] - _j[k - 1]).normalized() * float(BONES[k - 1])
		if go >= 3 and absf(_j[count].distance_to(_j[count - 1]) - float(BONES[count - 1])) < 0.02:
			break
	if _lying > 0.5:
		for k in range(1, count):
			_j[k].y = maxf(_j[k].y, minf(lerpf(0.2, end.y, float(k) / count), 0.2))
	for k in count:
		var knee := pole if k == 0 else _j[k] - (_j[k - 1] + _j[k + 1]) * 0.5   # (its knee caps to the outside of each bend)
		_hang(l.bones[k], _j[k], _j[k + 1], knee + pole * 0.05)


# ---------------------------------------------------------------- its neck, its head, its hair

func _look_at_you(delta: float) -> void:
	var trunk := chest.transform
	var base := trunk * NECK_AT
	var ahead := trunk.basis * Vector3.FORWARD
	var over := trunk.basis * Vector3.UP
	var at := _away * _head if _head != Vector3.INF else base + ahead * 1.8 + Vector3.DOWN * 3.0
	var want := Vector2(0.0, -0.55)
	var under := 0.0
	if _f != null and _f.target != null and is_instance_valid(_f.target) and _f.situation != &"idle":
		var to := _away * (_f.target.global_position + Vector3.UP * 1.2) - at
		var flat := Vector2(to.x, to.z).length()
		var most := deg_to_rad(look_turn)
		want = Vector2(clampf(atan2(-to.x, -to.z), -most, most), clampf(atan2(to.y, flat), -1.25, 0.6))
		var from_it := _away * _f.target.global_position
		under = smoothstep(7.0, 2.0, Vector2(from_it.x, from_it.z).length())
	if lift + drop + stagger > 0.0:
		want.y += 0.25 * lift - 0.2 * drop + 0.9 * stagger
	look.x = lerp_angle(look.x, want.x, 1.0 - exp(-5.5 * delta))
	look.y = lerpf(look.y, want.y, 1.0 - exp(-7.0 * delta))
	# its head hangs in front of it, low, on the side you're on; under it, it looks for you between its own legs
	var hang := base + Basis(Vector3.UP, chest.rotation.y) * Vector3(-sin(look.x) * 1.9, -2.7 - 0.8 * under, -lerpf(2.7, 1.2, under) * cos(look.x * 0.6))
	hang += Vector3(sin(_t * 0.9) * 0.18, sin(_t * 1.3 + 1.0) * 0.12, 0)
	hang += (Vector3.UP * 1.5 + ahead * 0.5) * (lift * (1.0 - drop) + stagger * 1.4) + (Vector3.DOWN * 0.5 + ahead * 0.5) * drop
	if _lying > 0.0:
		var low := base + ahead * 3.3 + Vector3(-sin(look.x) * 1.6, 0, 0)
		low.y = 0.75 + 0.5 * maxf(sin(_t * 1.9), 0.0)
		hang = hang.lerp(low, _lying)
	var there := _here * hang
	if _f != null:   # (never into a wall)
		var from := _here * base
		var way_there := from.direction_to(there)
		var wall := LevelRay.hit(_f, get_world_3d().direct_space_state, from, there + way_there * HEAD_LONG * _big)
		if not wall.is_empty():
			there = wall["position"] - way_there * HEAD_LONG * _big
	if _head == Vector3.INF or _head.distance_to(there) > FAR_AWAY:
		_head = there
		_head_v = Vector3.ZERO
	_head_v += ((there - _head) * 60.0 - _head_v * 9.5) * delta
	_head += _head_v * delta
	if _f != null:   # (it swings there: not through a corner on its way)
		var from := _here * base
		var out := from.direction_to(_head)
		var wall := LevelRay.hit(_f, get_world_3d().direct_space_state, from, _head + out * HEAD_SWINGS * _big)
		if not wall.is_empty():
			_head = _head.move_toward(wall["position"] - out * HEAD_SWINGS * _big, HEAD_PULLS * _big * delta)
			_head_v -= wall["normal"] * minf(_head_v.dot(wall["normal"]), 0.0)
	at = _away * _head
	at.y = maxf(at.y, 0.62)
	var flat_way := Basis(Vector3.UP, look.x) * Vector3.FORWARD
	var way := (flat_way * cos(look.y) + Vector3.UP * sin(look.y)).normalized()
	var cock := sin(_t * 0.7) * 0.12 + sin(_t * 0.31) * 0.10 + 0.5 * _lying * _falls_to()   # (it holds its head askew)
	head.transform = Transform3D(Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, cock), at)
	var chord := at.distance_to(base)
	var spare := clampf(NECK * NECK_PIECES * 1.02 - chord, 0.0, 3.0)
	var line := curve(base, ahead * (chord * 0.28 + spare * 0.55) + over * (0.35 + spare * 0.30), -flat_way * (chord * 0.18 + spare * 0.35) + Vector3.UP * (chord * 0.24 + spare * 0.30), at + head.basis * Vector3(0, 0.02, 0.06), 11)
	string_along(_neck, line, NECK, (ahead + over * 0.9).normalized())
	var opens := 0.17 + 0.03 * sin(_t * 2.3) + 0.40 * lift * (1.0 - drop) + 0.5 * stagger + _lying * (0.25 + 0.22 * sin(_t * 5.0))
	jaw.transform = Transform3D(Basis(Vector3.RIGHT, -opens), JAW_AT)
	_ear = lerpf(_ear, maxf(maxf(lift, drop), maxf(stagger, _lying * 0.8)), 1.0 - exp(-12.0 * delta))
	for s: float in [1.0, -1.0]:
		var flick := maxf(sin(_t * (2.1 + 0.4 * s)) - 0.92, 0.0) * 5.0
		(head.get_node("EarR" if s > 0.0 else "EarL") as Node3D).transform = Transform3D(Basis.from_euler(Vector3(-0.15 + 1.25 * _ear - flick, 0.25 * s, -0.28 * s)), Vector3(0.135 * s, 0.24, -0.10))


func _hangs(delta: float) -> void:
	var hip := _in_rig(hips)
	for h in _hair:
		var t := hip if h.on == hips else h.on.transform
		h.string.floor_y = _here.origin.y + 0.08
		h.string.step(_here * (t * h.from), delta)
		var points := h.string.points
		var out := h.from.x * 1.5 if h.on != hips else 0.0   # (its mane lies on the side of its neck, never through it)
		for i in points.size():
			var p := _away * points[i]
			if out != 0.0 and i > 0:
				var at := (p - t.origin) * t.basis
				if absf(at.x) < absf(out) and absf(at.z) < 0.55:
					at.x = out
					p = t * at
			h.line[i] = p
		string_along(h.pieces, h.line, LOCK, t.basis * h.faces)
		if h.wide != 1.0:
			for p in h.pieces:
				p.basis = p.basis * Basis.from_scale(Vector3(h.wide, 1.0, h.wide))


# ---------------------------------------------------------------- hurt

# Any bone of a leg you hit wears out the one that breaks.
func _on_hit(hit: HitInfo, result: HitResult) -> void:
	if result.damage <= 0.0 or _f.health.is_dead:
		return
	var part := _f.part_at(hit.at)
	if part == null:
		return
	if _f.strings != null:   # (the friend's game that runs it says what is left of its legs: legs_have)
		return
	for l in legs:
		if not l.broken and part != l.part and l.bones.has(part.get_parent()):
			l.pull = hit.from_dir * 2.0
			l.part.wear(result.damage, hit.tags)
			return


func _on_part_broken(part: BodyPart) -> void:
	for l in legs:
		if l.part == part and not l.broken:
			_break(l)


func _break(l: Leg) -> void:
	_is_off(l, true)
	l.gone = 1.0
	_last_broken = l
	if raised == l:
		_stomp_is_over()
	var at := _here * l.bones[4].position
	l.hangs = LooseString.new(3, (float(BONES[4]) + SOLE * 0.6) * _big)
	l.hangs.step(at, 0.0)
	l.at = at
	l.pull = Vector3.UP * 6.0
	if _set:   # (else it only comes in now, with a leg that broke long ago)
		Fx.bleed(at, Vector3.UP, 46, 11.0, blood, 0.7, 2.2)
		Sfx.play_def(snap_sound, at)


# This leg shows that it's broken, or whole. (Broken, there's nothing on it to hit any more.)
func _is_off(l: Leg, off: bool) -> void:
	l.broken = off
	for e in l.ends:
		e.visible = off
	for b in l.bones:
		var p := b.get_node_or_null("Part") as BodyPart
		if p == null:
			continue
		p.set_shootable(not off)
		for s in p.get_children():
			if s is CollisionShape3D:
				(s as CollisionShape3D).disabled = off


## (Online: HighHorseLegs) What each of its legs can still take before it breaks, 0 = it's broken; the leg it stomps with, and where that hoof comes down.
func legs_now() -> Array:
	return legs.map(func(l: Leg) -> float: return 0.0 if l.broken else l.part.part_health) + [_stomps_with, Transform3D(Basis.IDENTITY, _stomps_on)]


## ...it is like this now. A leg breaks here, but it doesn't fall for it: whether it lies there isn't said here.
func legs_have(left: Array, with: int, on: Vector3) -> void:
	_stomps_with = with
	_stomps_on = on
	for i in legs.size():
		var l := legs[i]
		if left[i] > 0.0 and l.broken:
			l.part.mend()
			_is_off(l, false)
			l.at = _foothold(l, _here * l.home)
		if l.broken:
			continue
		l.part.breakable = true
		l.part.part_health = left[i]
		l.part.set_block_signals(true)
		l.part.wear(0.0, PackedStringArray())
		l.part.set_block_signals(false)
		if l.part.is_broken:
			_break(l)
			if _set:
				_f.part_broken.emit(l.part)


# Down it goes: to the side you're not on. After its last leg but one it stays there.
func _on_down(time: float) -> void:
	_falls = maxf(_falls, 0.5)
	if raised != null:
		_steps_to(raised, _foothold(raised, _here * raised.home))
	_stomp_is_over()
	for l in legs:
		l.held = 0.0
	if _lying < 0.1:
		var from_you := global_position - _f.target.global_position if _f.target != null and is_instance_valid(_f.target) else Vector3.INF
		from_you.y = 0.0
		_aside_to = _room_at((from_you.normalized() if from_you.length() > 0.2 else _here.basis.x.normalized()) * falls_aside if from_you.length() < 6.0 else Vector3.ZERO)
	if _f.strings == null and broken() >= stays_down_after and time < STAYS:
		_f.knock_down.call_deferred(STAYS)


# As near to `to` (from where it stands, the world) as there is room for its trunk to lie: beside any wall, not in it, and not out over an edge.
func _room_at(to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var mid := _f.global_position + Vector3.UP
	var wall := LevelRay.hit(_f, space, mid, mid + to + to.normalized() * WIDE)
	if not wall.is_empty():
		to = to.limit_length(maxf(mid.distance_to(wall["position"]) - WIDE, 0.0))
	if not LevelRay.blocked(_f, space, mid + to, mid + to + Vector3.DOWN * 2.0):
		to = Vector3.ZERO if LevelRay.blocked(_f, space, mid, mid + Vector3.DOWN * 2.0) else (_floor_beside() - _f.global_position) * Vector3(1, 0, 1)
	return to + _off_walls(mid + to, [Vector3.FORWARD * AHEAD, Vector3.BACK * BEHIND, Vector3.RIGHT * WIDE, Vector3.LEFT * WIDE])


# How far a trunk with its middle at `mid` (the world) has to go so that none of its `ends` (seen from its middle) is in a wall.
func _off_walls(mid: Vector3, ends: Array[Vector3]) -> Vector3:
	var off := Vector3.ZERO
	for end in ends:
		var way := _here.basis * end
		var wall := LevelRay.hit(_f, get_world_3d().direct_space_state, mid, mid + way)
		if not wall.is_empty():
			off -= way - way.limit_length(mid.distance_to(wall["position"]))
	return off


func _crash() -> void:
	_tilt_v += Vector3(1.6, 0, -1.8 * _falls_to())
	_shake(crash_shake, global_position)
	Sfx.play_def(crash_sound, global_position + Vector3.UP)
	if stomp_bits != null:
		for s: float in [-1.0, 1.0]:
			Fx.spray(stomp_bits, chest.global_transform * Vector3(0.6 * s, 0, 0.8 * s) * Vector3(1, 0, 1) + Vector3.UP * (global_position.y + 0.1), Vector3.UP, [])
