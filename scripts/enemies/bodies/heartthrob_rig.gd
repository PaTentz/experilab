@tool
class_name HeartthrobRig
extends Node3D
## A Heartthrob: a ribcage that runs on two leg bones, with a big heart beating in it. Its legs run the way it goes, its cage turns to you. Its ribs open like two
## doors and its heart flies out (HeartthrobBomb); a new one grows in there, and until that's full it has nothing to throw.
## What becomes of it once it's dead: HeartthrobBones.

const HIPS := 0.86           # how high its hips are, standing (metres)
const HEART_AT := Vector3(0.0, 0.50, -0.03)
const DOOR := Vector3(0.07, 0.0, 0.34)    # the line its right ribs turn round
const HIP := Vector3(0.155, -0.03, 0.02)
const WIDE := 1.4            # its ribs open this far (radians)
const NECK := 2.0            # its cage turns this far from its legs at most (radians)

@export_group("Pose")
## How far its ribs stand open: 0 = shut, 1 = wide open.
@export_range(-0.2, 1.5) var doors := 0.0
## Leaning back (below 0) before it throws, whipping forward (above 0) as it does.
@export_range(-1.0, 1.0) var lean := 0.0
## About to throw: its heart races and swells, 0..1.
@export_range(0.0, 1.0) var races := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Its heart")
## Thrown, a new one takes this long to grow, seconds. Only a full one can be thrown. More = longer that it has nothing to throw at you.
@export_range(0.2, 30.0, 0.1) var grows_in := 3.6
## How big a full one is: 1 = as it's drawn. (How big the thrown one is: Radius of its shot.)
@export_range(0.3, 1.6, 0.01) var full_size := 1.28
## Beats per second as it runs about.
@export_range(0.1, 8.0, 0.1) var beats := 1.5
## Beats per second just before it throws. More = you see better that it's about to.
@export_range(0.1, 12.0, 0.1) var beats_racing := 5.0
## How much its whole cage jumps with every beat. 0 = only the heart moves.
@export_range(0.0, 0.5, 0.01) var cage_beats := 0.09
@export_group("Running")
## Metres two steps cover when it runs flat out. More = fewer, longer steps; less = its legs go faster.
@export_range(0.5, 10.0, 0.1) var stride := 3.3
## It runs flat out from this speed on, metres per second. Slower, it takes smaller steps.
@export_range(1.0, 30.0, 0.5) var run_at := 11.0
## How high it springs with each step, metres.
@export_range(0.0, 1.0, 0.01) var bounce := 0.13
## How far it leans into a curve. More = it lies in it like a motorbike.
@export_range(0.0, 3.0, 0.05) var leans_in := 1.0
@export_group("Far off")
## Its bones get thicker the further off it is, by this much at most, metres: thin ones are all outline from there, and it's only a black lump. 0 = they stay as thin as they are.
@export_range(0.0, 0.1, 0.005) var far_thicker := 0.05
## That begins this far from your eyes, metres...
@export_range(0.0, 100.0, 1.0) var far_from := 10.0
## ...and from this far on it's all of it.
@export_range(1.0, 200.0, 1.0) var far_to := 30.0
@export_group("Dying")
## How fast its ribs, its legs and its heart come apart as it dies, metres per second. 0 = it only falls down.
@export_range(0.0, 30.0, 0.5) var apart_speed := 4.5
## A heart sent back (yours) throws them this fast, metres per second. More = bones all over the place.
@export_range(0.0, 60.0, 0.5) var blown_speed := 15.0
## The heart of a dead one goes on beating this long, slower and slower, seconds. 0 = it's still at once.
@export_range(0.0, 60.0, 0.5) var beats_on := 9.0
## How hard you kick its heart and its bones, running through them: 1 = as fast as you run. 0 = you run through them.
@export_range(0.0, 4.0, 0.05) var kicks := 1.1
## So many drops squirt out of its heart when you hit it, kick it or stamp on it.
@export_range(0, 80) var squirts := 14
@export_group("Sounds")
## One beat of a heart that lies on the floor.
@export var beat: SoundDef
## What its heart does when you hit it, kick it or stamp on it.
@export var squirt: SoundDef
## A bone falling on the floor.
@export var clatter: SoundDef

var speed := 0.0             ## how fast it goes over the floor (evened out)
var heart_grown := 1.0       ## how much of its new heart is there: 1 = full, it can throw it
var _f: Fighter
var _t := 0.0
var _phase := 0.0            # where in its two steps it is, 0..1
var _pulse := 0.0            # where in its heartbeat it is, 0..1
var _was := Vector3.INF
var _vel := Vector3.ZERO     # (its fighter's space)
var _heading := 0.0          # its legs run this way
var _turned := 0.0           # its cage looks this way, from there
var _bank := 0.0
var _thicker := 0.0          # its bones are this much thicker now (metres)

@onready var spine: MeshInstance3D = $Spine
@onready var ribs_r: MeshInstance3D = $Spine/RibsR
@onready var ribs_l: MeshInstance3D = $Spine/RibsL
@onready var heart: MeshInstance3D = $Spine/Heart
@onready var hips: MeshInstance3D = $Spine/Hips
@onready var leg_r: MeshInstance3D = $Spine/Hips/LegR
@onready var leg_l: MeshInstance3D = $Spine/Hips/LegL


func _ready() -> void:
	_t = randf() * 10.0
	_phase = randf()
	_pulse = randf()
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	heart_grown = randf_range(0.45, 1.0)   # (not all of them ready at once)
	_f = Fighter.over(self)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)
	if _f != null:
		_f.shot_fired.connect(func(_v: VolleyDef) -> void: heart_grown = 0.0)
		_f.died.connect(_dies)


func _process(delta: float) -> void:
	pose_now(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	pose_now(delta)


## Has it a full heart, to throw?
func is_full() -> bool:
	return heart_grown >= 1.0


## Puts all its pieces where they are now.
func pose_now(delta: float) -> void:
	_t += delta
	_measure(delta)
	heart_grown = minf(heart_grown + delta / grows_in, 1.0)
	_pulse = fposmod(_pulse + delta * lerpf(beats * lerpf(1.6, 1.0, heart_grown), beats_racing, races), 1.0)
	var thump := beat_of(_pulse) * smoothstep(0.1, 0.5, heart_grown)
	var run := clampf(speed / run_at, 0.0, 1.0)
	var idle := 1.0 - clampf(speed * 0.5, 0.0, 1.0)
	_phase = fposmod(_phase + speed / lerpf(stride * 0.5, stride, run) * delta, 1.0)
	var a := _phase * TAU
	# its legs run the way it goes, its cage looks at you: half and half as it runs, all of it as it throws
	var want := atan2(-_vel.x, -_vel.z) if speed > 1.5 else 0.0
	_heading = lerp_angle(_heading, want, 1.0 - exp(-12.0 * delta))
	rotation.y = _heading
	var to_you := clampf(wrapf(-_heading, -PI, PI), -NECK, NECK) * lerpf(0.5, 1.0, maxf(races, clampf(doors, 0.0, 1.0)))
	_turned = lerp_angle(_turned, to_you, 1.0 - exp(-16.0 * delta))
	# its cage: it springs, leans into the run and the curve, and jumps with its heart
	var hop := bounce * run * absf(sin(a)) - 0.05 * idle * (0.5 + 0.5 * sin(_t * 2.1)) - 0.06 * maxf(-lean, 0.0)
	var pitch := -0.20 * run + 0.05 * run * cos(a * 2.0) + 0.5 * stagger
	var turned := Basis.from_euler(Vector3(-0.42 * lean, _turned - 0.16 * run * sin(a), 0.06 * idle * sin(_t * 1.3) + 0.05 * run * sin(a)))
	spine.transform = Transform3D(Basis(Vector3.BACK, _bank) * Basis(Vector3.RIGHT, pitch) * turned, Vector3(0, HIPS + hop, 0))
	hips.basis = turned.inverse()   # (its hips go with its legs)
	var open := maxf(doors, 0.0) * WIDE + minf(doors, 0.0) * 0.4 + cage_beats * thump * (1.0 - clampf(doors, 0.0, 1.0)) + 0.05 * run * absf(cos(a))
	ribs_r.rotation.y = open
	ribs_l.rotation.y = -open
	_heart(thump)
	_leg(leg_r, 1.0, a, run, idle, pitch)
	_leg(leg_l, -1.0, a + PI, run, idle, pitch)
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		_bones(far_thicker * smoothstep(far_from, maxf(far_to, far_from + 0.1), eye.global_position.distance_to(global_position)))


## How far a heart is swollen at that moment of its beat (0..1 of one): two quick knocks, then nothing.
static func beat_of(moment: float) -> float:
	return exp(-pow((moment - 0.10) / 0.055, 2.0)) + 0.6 * exp(-pow((moment - 0.30) / 0.06, 2.0))


# Its heart, as big as it has grown.
func _heart(thump: float) -> void:
	heart.visible = heart_grown > 0.04
	var big := full_size * lerpf(0.12, 1.0, ease(heart_grown, 0.7)) * (1.0 + 0.10 * races)
	heart.transform = Transform3D(Basis.from_euler(Vector3(0.05 * thump, 0.0, 0.08 * sin(_t * 1.9))) * Basis.from_scale(Vector3.ONE * big), HEART_AT)
	heart.set_instance_shader_parameter(&"swell", 0.045 * thump)


# A leg swings from its hip; coming forward it's drawn up into the cage. Standing, its foot taps.
func _leg(leg: MeshInstance3D, side: float, a: float, run: float, idle: float, pitch: float) -> void:
	var swing := 0.95 * run * sin(a)
	var up := maxf(cos(a), 0.0)
	var tap := idle * maxf(sin(_t * 5.0 + side), 0.0) * (0.5 + 0.5 * side)
	var at := HIP * Vector3(side, 1, 1) + Vector3(0, 0.24 * run * up + 0.03 * tap, -0.05 * run * up)
	leg.transform = Transform3D(Basis.from_euler(Vector3(swing + 0.55 * run * up + 0.10 * tap - pitch, 0.0, side * (0.05 + 0.05 * idle) - _bank * 0.35)), at)


# So much thicker its bones are.
func _bones(thicker: float) -> void:
	if absf(thicker - _thicker) < 0.002:
		return
	_thicker = thicker
	for m: MeshInstance3D in [spine, ribs_r, ribs_l, hips, leg_r, leg_l]:
		m.set_instance_shader_parameter(&"swell", thicker)


# How fast it goes, from where it was (whatever moved it), and how sharp a curve it runs.
func _measure(delta: float) -> void:
	var p := get_parent() as Node3D
	if delta <= 0.0 or p == null or Engine.is_editor_hint():
		return
	var at := global_position
	if _was == Vector3.INF or at.distance_squared_to(_was) > 16.0:   # (put somewhere else)
		_was = at
	var v := p.global_basis.inverse() * ((at - _was) / delta)
	_was = at
	v.y = 0.0
	var before := _vel
	_vel = _vel.lerp(v, 1.0 - exp(-14.0 * delta))
	speed = _vel.length()
	var pull := (_vel - before) / delta
	var aside := pull.dot(_vel.cross(Vector3.UP) / speed) if speed > 2.0 else 0.0   # (to its right, metres per second per second)
	_bank = lerpf(_bank, clampf(-aside * 0.022 * leans_in, -0.55, 0.55), 1.0 - exp(-7.0 * delta))


# It dies: from here on it's a dead body, made of its pieces as they are now. Cut, it stays as it stands; else its ribs fall open.
func _dies() -> void:
	set_physics_process(false)
	var hit := _f.death.last
	if hit == null or hit.cut == null:
		ribs_r.rotation.y = maxf(ribs_r.rotation.y, 0.35)
		ribs_l.rotation.y = -ribs_r.rotation.y
	heart.visible = heart_grown > 0.25   # (too small to be one: nothing falls out)
	heart.set_instance_shader_parameter(&"swell", 0.0)
	_bones(0.0)
	HeartthrobBones.watch(self, _f, hit)
