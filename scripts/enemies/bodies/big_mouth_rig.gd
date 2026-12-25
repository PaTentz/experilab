@tool
class_name BigMouthRig
extends Node3D
## Big Mouth's body: two jaws on one axle, a tongue, two short legs whose feet stay where it puts them. It waddles, chews, spits. Its own lump sent
## back at it goes down the wrong way: it swallows, goes stiff, tramples, falls flat on its back and kicks, slower and slower.

const HINGE := 1.20          ## how high the axle of its jaws is, standing (metres)
const HIP := Vector3(0.375, -0.47, 0.0)
const TO_KNEE := Vector3(-0.135, -0.34, -0.035)
const TO_FOOT := Vector3(0.075, -0.39, 0.03)
const TOES := 0.30           ## its toes reach this far in front of its ankle
const LIES := 80.0           ## it lies this far back (degrees: on its neck and its behind)...
const LIES_AT := 0.53        ## ...with the axle this high
const HEEL := 0.12           ## it falls over its heels: this far behind its middle
const UP := 1.15             ## its jaws open this far, up and down (radians)
const DOWN := 0.50
const BITES := 0.15          ## ...and close this far past how they rest
const TONGUE := Vector3(0, -0.02, -0.06)
const LUMP_AT := Vector3(0, 0.02, -0.40)      ## the lump in its mouth...
const LUMP_DOWN := Vector3(0, -0.10, 0.10)    ## ...and down its throat
const DOWN_AT := 1.4         ## choking, it lies on its back after this long (seconds: its animation, "choke")
const HEARD: Array[float] = [0.45, 0.85, 1.38]   ## ...and this is when it gulps, chokes and lands

@export_group("Pose")
## How far its mouth is open: 1 = as wide as it goes, 0 = at rest, its teeth showing, -1 = bitten shut.
@export_range(-1.0, 1.0) var gape := 0.0
## It chews: its jaws grind from side to side.
@export_range(0.0, 1.0) var chew := 0.0
## 1 = reared back, -1 = thrown forward.
@export_range(-1.0, 1.0) var rear := 0.0
## Its cheeks blown up.
@export_range(0.0, 1.5) var cheeks := 0.0
## A bulge in its throat and belly.
@export_range(0.0, 1.5) var belly := 0.0
## The lump in its mouth: how big it is by now.
@export_range(0.0, 1.0) var lump := 0.0
## Where that is: -1 = in front of its lips, 0 = on its tongue, 1 = down its throat.
@export_range(-1.0, 1.0) var swallowed := 0.0
## How far its tongue hangs out.
@export_range(0.0, 1.0) var tongue := 0.0
## Stiff on its toes, its feet trampling on the spot.
@export_range(0.0, 1.0) var trample := 0.0
## 1 = flat on its back.
@export_range(0.0, 1.0) var fallen := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Walking")
## Metres it covers with two steps at full speed. Less = its little feet go faster.
@export_range(0.4, 4.0, 0.05) var stride := 1.5
## How high it lifts its feet, metres.
@export_range(0.0, 0.6, 0.01) var lifts := 0.17
## How far it rocks from side to side with each step, degrees. More = it waddles more.
@export_range(0.0, 40.0, 1.0) var waddle := 11.0
@export_group("Choking")
## Swallowing its own lump, it kicks this often a second with each leg as it falls on its back...
@export_range(0.0, 15.0, 0.1) var kicks := 6.0
## ...and this often as it dies. Lower than Kicks = it gets slower and slower.
@export_range(0.0, 15.0, 0.1) var kicks_last := 1.1
## The colour its hide goes as it chokes (its alpha = how strong). Clear = it keeps its own.
@export var goes_blue := Color(0.16, 0.24, 0.62, 0.20)
## The sound as it swallows the lump.
@export var gulp: SoundDef
## The sound as it chokes on it.
@export var chokes: SoundDef
## The sound as it falls flat on its back.
@export var thud: SoundDef
@export_group("Its teeth")
## So many teeth fly out of it as it dies (an explosion: twice that; choking: none). 0 = none.
@export_range(0, 40) var teeth_dying := 5
## So many with each hit of yours on it once it's dead. The one that bursts it: three times that.
@export_range(0, 20) var teeth_a_hit := 3
## So many dark drops fly out with them, each hit. The blow that kills it: twice that.
@export_range(0, 40) var drops_a_hit := 9
## How fast its teeth fly, metres per second.
@export_range(0.0, 40.0, 0.5) var teeth_speed := 9.0
## They lie there this long, seconds, then they're gone.
@export_range(0.1, 30.0, 0.1) var teeth_time := 2.5
## They're gone at the latest this many metres from where they flew off (off an edge, into the deep).
@export_range(1.0, 200.0, 1.0) var teeth_far := 40.0

var speed := 0.0             ## how fast it goes over the floor (evened out)
var phase := 0.0             ## where in its two steps it is, 0..1
var choking := false         ## its own lump killed it, and it isn't done yet
var _f: Fighter
var _t := 0.0
var _was := Vector3.INF
var _was_yaw := 0.0
var _vel := Vector3.ZERO     # (its fighter's space)
var _heading := 0.0
var _turns := 0.0            # how fast it turns on the spot (radians a second)
var _comes: Shot             # its own lump, on its way back
var _catch := 0.0            # how far it opens its mouth for that
var _flop := 0.0             # its jaw hangs behind as it bounces
var _lick := 0.0
var _choke_t := 0.0
var _choke_for := 3.0        # how long it has for all of it
var _kick := 0.0
var _slid := 0.0             # a wall behind it: its feet slide this much further forward as it falls
var _heard := 0              # which of its sounds have been
var _dead_skins: Array = []  # [what you see of it dead, which mesh of mine that is, the one its piece goes by]
var _legs: Array = []        # [thigh, shin, side, how the thigh and the shin are made: their own turn back]

@onready var middle: Node3D = $Middle
@onready var lower: MeshInstance3D = $Middle/LowerJaw
@onready var upper: MeshInstance3D = $Middle/UpperJaw
@onready var tongue_mesh: MeshInstance3D = $Middle/LowerJaw/Tongue
@onready var lump_mesh: MeshInstance3D = $Middle/LowerJaw/Lump


func lab_needs() -> Dictionary:
	var teeth := {LabKnobs.ANY: [{"teeth_dying": [LabKnobs.SOME]}, {"teeth_a_hit": [LabKnobs.SOME]}]}
	return {"teeth_speed": teeth, "teeth_time": teeth, "teeth_far": teeth}


func _ready() -> void:
	_t = randf() * 20.0
	phase = randf()
	for side: float in [1.0, -1.0]:
		var thigh: MeshInstance3D = get_node("Middle/Thigh" + ("R" if side > 0.0 else "L"))
		var flip := Vector3(side, 1, 1)
		_legs.append([thigh, thigh.get_node("Shin" + ("R" if side > 0.0 else "L")), side, _along(TO_KNEE * flip, Vector3.FORWARD).transposed(), _along(TO_FOOT * flip, Vector3.FORWARD).transposed()])
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)
	if _f != null:
		_f.died.connect(_dies)


func _process(delta: float) -> void:
	pose_now(delta)


func _physics_process(delta: float) -> void:
	if choking:
		_chokes(delta)
		return
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	pose_now(delta)


## Its own lump is on its way back to it: it opens up for it.
func comes_back(shot: Shot) -> void:
	_comes = shot


## Can it still swallow one?
func eats() -> bool:
	return not choking and not _f.health.is_dead


## Where that goes in.
func mouth() -> Vector3:
	return middle.to_global(Vector3(0, 0, -0.35))


## Puts all its pieces where they are now.
func pose_now(delta: float) -> void:
	_t += delta
	_measure(delta)
	var full := _f.def.walk_speed if _f != null else 8.0
	var run := clampf(speed / maxf(full, 0.1), 0.0, 1.0)
	var turning := clampf(absf(_turns) / 3.0, 0.0, 1.0) * (1.0 - run)
	phase = fposmod(phase + (speed / lerpf(stride * 0.4, stride, run) + turning * 2.6) * delta, 1.0)
	var a := phase * TAU
	var idle := (1.0 - clampf(run + turning + absf(rear) + chew + maxf(gape, 0.0) + trample + fallen, 0.0, 1.0))
	_catch = move_toward(_catch, 1.0 if is_instance_valid(_comes) and not _comes.ended else 0.0, delta * 9.0)
	# where it looks: the way it walks; at you in its place
	_heading = lerp_angle(_heading, atan2(-_vel.x, -_vel.z) if speed > 2.0 else 0.0, 1.0 - exp(-9.0 * delta))
	rotation.y = _heading * (1.0 - fallen)
	# its body: it rocks over the foot it stands on, breathes, rears back
	var rock := deg_to_rad(waddle) * (run + 0.4 * turning)
	var stiff := trample * 0.02 * sin(_t * 73.0)
	var back := 0.40 * maxf(rear, 0.0) + 0.42 * minf(rear, 0.0) - 0.13 * run + 0.30 * stagger + 0.10 * _catch + 0.025 * idle * sin(_t * 1.9) + stiff - 0.10 * trample
	var basis_now := Basis.from_euler(Vector3(back, 0.10 * run * sin(a) + 0.05 * idle * sin(_t * 0.7), -rock * sin(a) + 0.045 * idle * sin(_t * 0.93) + stiff))
	var at := Vector3(-0.09 * (run + 0.4 * turning) * sin(a) + 0.05 * idle * sin(_t * 0.93), HINGE + 0.075 * run * absf(cos(a)) + 0.022 * idle * sin(_t * 1.9) - 0.05 * absf(rear) - 0.10 * run + 0.02 * trample, 0.12 * rear + 0.10 * stagger)
	if fallen > 0.0:   # (over its heels, stiff as a board; then it rocks as it kicks)
		var turn := fallen * deg_to_rad(LIES)
		basis_now = Basis(Vector3.RIGHT, turn) * Basis(Vector3.UP, 0.09 * sin(_kick * TAU) * _kicks_hard()) * basis_now
		var over := Vector3(at.x, at.y * cos(turn) + HEEL * sin(turn), HEEL + at.y * sin(turn) - HEEL * cos(turn) - _slid * fallen)
		at = Vector3(over.x, maxf(over.y, LIES_AT), over.z)
	middle.transform = Transform3D(basis_now, at)
	_mouth(a, run, idle, delta)
	for leg: Array in _legs:
		_leg(leg, _foot(leg[2], run, turning), at, basis_now)


# Its jaws, its tongue, and what's between them.
func _mouth(a: float, run: float, idle: float, delta: float) -> void:
	var bounce := run * 0.16 * maxf(sin(a * 2.0 + 0.8), 0.0)
	_flop = lerpf(_flop, bounce, 1.0 - exp(-24.0 * delta))
	var smack := idle * 0.10 * maxf(sin(_t * 7.0), 0.0) * smoothstep(0.55, 0.8, sin(_t * 0.53))   # (now and then it smacks its lips)
	var g := maxf(gape + _flop + smack, _catch)
	var grind := chew * sin(_t * 21.0)
	g += chew * 0.16 * sin(_t * 21.0 + 1.3)
	upper.rotation = Vector3(g * UP if g > 0.0 else g * BITES, 0.0, 0.05 * grind)
	lower.rotation = Vector3(-g * DOWN if g > 0.0 else -g * BITES, 0.10 * grind, -0.04 * grind)
	lower.position = Vector3(0.055 * grind, 0.0, 0.0)
	var swells := Vector2(cheeks + 0.35 * chew * maxf(grind, 0.0), belly)
	upper.set_instance_shader_parameter(&"swell", swells.x * 0.26)
	lower.set_instance_shader_parameter(&"swell", maxf(swells.x * 0.22, swells.y * 0.26))
	# it licks its lips now and then
	_lick = idle * smoothstep(0.80, 0.93, sin(_t * 0.61 + 2.0))
	var out := maxf(tongue, _lick)
	var wag := _lick * sin(_t * 5.0) * 0.30 + tongue * 0.10 * sin(_t * 17.0)
	tongue_mesh.transform = Transform3D(Basis.from_euler(Vector3(lerpf(-0.30, 0.10 - 0.20 * maxf(g, 0.0), out), wag, 0.0)), TONGUE + Vector3(0.0, 0.05 * out, -0.36 * out))
	lump_mesh.visible = lump > 0.01
	if lump_mesh.visible:
		var pulse := 1.0 + 0.05 * sin(_t * 15.0)
		lump_mesh.transform = Transform3D(Basis.from_euler(Vector3(_t * 0.7, 0.4, 0.3)) * Basis.from_scale(Vector3.ONE * maxf(lump * 0.80 * (1.0 - 0.25 * swallowed), 0.01) * Vector3(pulse, 2.0 - pulse, 1.0)), LUMP_AT.lerp(LUMP_DOWN, swallowed))


# Where this foot is now (my space, its ankle's middle on the floor).
func _foot(side: float, run: float, turning: float) -> Vector3:
	var rest := (HIP + TO_KNEE + TO_FOOT) * Vector3(side, 0, 1)
	rest.x += 0.05 * side * (absf(rear) + trample)
	var p := fposmod(phase + (0.0 if side > 0.0 else 0.5), 1.0)
	var steps := run + turning
	if steps > 0.01:
		var far := lerpf(stride * 0.4, stride, run) * 0.25 * run / maxf(steps, 0.01)
		var up := 0.0
		if p < 0.5:   # (it stands on it: the floor goes by under it)
			rest.z += lerpf(-far, far, p * 2.0)
		else:
			var q := (p - 0.5) * 2.0
			rest.z += lerpf(far, -far, smoothstep(0.0, 1.0, q))
			up = lifts * sin(q * PI)
		rest.y += up * clampf(steps * 1.6, 0.0, 1.0)
	if trample > 0.0:
		rest.y += 0.20 * trample * maxf(sin(_t * TAU * 5.5 + (0.0 if side > 0.0 else PI)), 0.0)
	return rest


# A leg from its hip to there, its knee in front. On its back: it kicks.
func _leg(leg: Array, foot: Vector3, at: Vector3, stands: Basis) -> void:
	var side: float = leg[2]
	var hip := at + stands * (HIP * Vector3(side, 1, 1))
	var ahead := Vector3(-0.12 * side, 0.0, -1.0)
	if fallen > 0.0:
		var k := _kick * TAU + (0.0 if side > 0.0 else PI)
		var strong := clampf((fallen - 0.6) * 2.5, 0.0, 1.0) * _kicks_hard()
		var bends := Basis(Vector3.RIGHT, deg_to_rad(lerpf(-32.0 * clampf(_kick - 0.5, 0.0, 1.0), 52.0 + 40.0 * sin(k), strong)))
		foot = foot.lerp(hip + stands * (bends * Vector3(0.10 * side, -lerpf(0.71, 0.63 + 0.10 * sin(k + 1.1), strong), 0.0)), clampf(fallen * 2.0, 0.0, 1.0))
		ahead = bends * ahead
	ahead = stands * ahead
	var thigh: MeshInstance3D = leg[0]
	var shin: MeshInstance3D = leg[1]
	var one := TO_KNEE.length()
	var two := TO_FOOT.length()
	var way := foot - hip
	if fallen <= 0.0:   # (behind it its shin leans forward: its heel comes up, or its toes would go into the floor)
		way.y += TOES * maxf(way.normalized().z, 0.0) * 0.7
	var far := clampf(way.length(), 0.12, one + two - 0.004)
	way = way.normalized()
	var on := (one * one - two * two + far * far) / (2.0 * far)
	var side_way := (ahead - way * ahead.dot(way)).normalized()
	var knee := hip + way * on + side_way * sqrt(maxf(one * one - on * on, 0.0))
	var up_leg := _along(knee - hip, ahead) * (leg[3] as Basis)
	var low_leg := _along(hip + way * far - knee, ahead) * (leg[4] as Basis)
	var back := stands.transposed()
	thigh.transform = Transform3D(back * up_leg, back * (hip - at))
	shin.transform = Transform3D(up_leg.transposed() * low_leg, up_leg.transposed() * (knee - hip))


# A frame along `way`, its front as much to `front` as it can.
static func _along(way: Vector3, front: Vector3) -> Basis:
	var y := way.normalized()
	var x := front.cross(y).normalized()
	return Basis(x, y, x.cross(y))


# How fast it goes and turns, from where it was (whatever moved it).
func _measure(delta: float) -> void:
	var p := get_parent() as Node3D
	if delta <= 0.0 or p == null or Engine.is_editor_hint():
		return
	var at := p.global_position
	var yaw := p.global_rotation.y
	if _was == Vector3.INF or at.distance_squared_to(_was) > 16.0:   # (put somewhere else)
		_was = at
		_was_yaw = yaw
	var v := p.global_basis.inverse() * ((at - _was) / delta)
	v.y = 0.0
	_vel = _vel.lerp(v, 1.0 - exp(-14.0 * delta))
	_turns = lerpf(_turns, angle_difference(_was_yaw, yaw) / delta, 1.0 - exp(-8.0 * delta))
	_was = at
	_was_yaw = yaw
	speed = _vel.length()


# ---------------------------------------------------------------- dying

# It's dead: from the next frame on it's a dead body, made of its pieces as they are now.
func _dies() -> void:
	var hit := _f.death.last
	var cut := hit != null and hit.cut != null
	var torn := hit != null and hit.has("explosive")
	var after := AfterDeath.of(_f)
	if hit != null and after != null and after.enabled and after.after_own_shot and hit.kind == &"parry" and not hit.has("melee"):   # (its own lump: down it goes)
		choking = true
		gape = 1.0
		_catch = 1.0
		cheeks = 0.0
		chew = 0.0
		lump = 1.0
		swallowed = -1.0
		pose_now(0.0)
		return
	set_physics_process(false)
	_comes = null
	chew = 0.0
	lump = 0.0
	rear = 0.0
	trample = 0.0
	cheeks = 0.0
	stagger = 0.0
	tongue = 0.0 if cut else 0.85
	_catch = 0.0
	gape = -0.3 if cut else 0.75 if torn else 0.42
	pose_now(0.0)
	BigMouthTeeth.watch(self, _f, hit, teeth_dying * (2 if torn else 1))


# Its own lump: its animation ("choke") does the first part, its legs do the rest. What it looks like goes on to its dead body.
func _chokes(delta: float) -> void:
	var after := AfterDeath.of(_f)
	if not after.on:
		return
	if _choke_t <= 0.0:
		_choke_for = maxf(after.left(), 0.5)
		_slid = _wall_behind()
		_wears_the_dead()
		BigMouthTeeth.watch(self, _f, null, 0)
	_choke_t += delta
	_catch = 0.0
	_comes = null
	var u := clampf((_choke_t - DOWN_AT) / maxf(_choke_for - DOWN_AT, 0.1), 0.0, 1.0)
	if fallen > 0.6:
		_kick += lerpf(kicks, kicks_last, sqrt(u)) * delta
		gape = 0.42 + 0.16 * (1.0 - u) * sin(_t * 23.0)
	_sounds()
	pose_now(delta)
	var blue := Color(goes_blue, goes_blue.a * smoothstep(0.5, 1.5, _choke_t))
	for s: Array in _dead_skins:
		if is_instance_valid(s[0]):
			(s[0] as MeshInstance3D).transform = (s[2] as MeshInstance3D).global_transform.orthonormalized().affine_inverse() * (s[1] as MeshInstance3D).global_transform
			(s[0] as MeshInstance3D).set_instance_shader_parameter(&"over", blue if s[1] != lump_mesh else Color(0, 0, 0, 0))
			if s[1] == upper or s[1] == lower:
				(s[0] as MeshInstance3D).set_instance_shader_parameter(&"swell", (s[1] as MeshInstance3D).get_instance_shader_parameter(&"swell"))


# How hard it still kicks: less and less, then one last time, then its legs drop.
func _kicks_hard() -> float:
	var left := _choke_for - _choke_t
	if left > 0.75:
		return 1.0 - 0.45 * clampf((_choke_t - DOWN_AT) / maxf(_choke_for - DOWN_AT - 0.7, 0.1), 0.0, 1.0)
	return smoothstep(0.62, 0.45, left) * smoothstep(0.10, 0.30, left)


func _sounds() -> void:
	while _heard < 3 and _choke_t >= HEARD[_heard]:
		Sfx.play_def([gulp, chokes, thud][_heard], middle.global_position, 1.0, _f.voice)
		_heard += 1


# The dead body made of it: which of its meshes shows which of mine.
func _wears_the_dead() -> void:
	for d: DeadBody in DeadBodies.all:
		if d.was_alive != _f.get_instance_id():
			continue
		for p in d.pieces:
			for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
				for skin in p.skins:
					if skin.mesh == m.mesh and (m == p.made_of or p.made_of.is_ancestor_of(m)):
						_dead_skins.append([skin, m, p.made_of])


# A wall right behind it: it falls that much further forward.
func _wall_behind() -> float:
	var from := middle.global_position
	var wall := Combat.level_hit(get_world_3d().direct_space_state, from, from + _f.global_basis.z * 2.1)
	return 0.0 if wall.is_empty() else 2.1 - from.distance_to(wall["position"])
