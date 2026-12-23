class_name BodyLegs
extends Node3D
## Your chest, legs and boots, seen when you look down and when you slide (scenes/player/body/legs.tscn). They stand
## where you do and move with what you do: standing, running any way, in the air, dashing, slamming, sliding, crouched.
## Only a look: nothing here touches how you move.

const THIGH := 0.455   ## (metres, his own: tools/bodies/player/view.js)
const SHIN := 0.490
const HIP_WIDE := 0.066
const HIP_HIGH := 0.985
const ANKLE := 0.1225   ## how high his ankle is over his sole
const EYES := 1.72   ## how high his eyes are: he's scaled so they're yours

@export var behind := 0.45   ## how far behind your eyes his hips are, in metres: more = you see less of him when you look down (only his boots), less = his thighs and belly too
@export var bowed := 0.65   ## how much further back they are when you look straight down, in metres: it keeps his belly out of your view
@export var slide_back := 1.0   ## in a slide: how far back he goes when you look straight down, in metres (looking ahead he's where he was)
@export_range(0.0, 1.0, 0.01) var feet_back := 0.45   ## how far back his feet go with his hips: 1 = right under them, 0 = they stay under your eyes
@export_range(0.8, 1.6, 0.01) var boot_size := 1.32   ## how big his boots are next to the rest of him (far from your eyes they look small)
@export_range(0.0, 0.4, 0.01) var coat_wind := 0.11   ## how hard his coat is blown back for each m/s you go
@export_range(0.5, 4.0, 0.05) var most_steps := 2.7   ## the most strides a second, however fast you run
@export_range(0.0, 0.8, 0.01) var longest_step := 0.46   ## how far each foot goes ahead and behind at full speed, in metres

var _size := 0.93
var _yaw := 0.0
var _phase := 0.0
var _air := 0.0
var _clock := 0.0
var _flat := Vector3.ZERO   ## how fast you go along the ground, smoothed
var _hip := Vector3.ZERO
var _foot := [Vector3.ZERO, Vector3.ZERO]   ## (right, left: where the ankles are, in his own space)
var _toe := [0.0, 0.0]   ## how far the toes point up (radians)
var _knee := Vector3(0.0, 0.2, -1.0)
var _blow := Vector3.ZERO   ## the wind on his coat (his own space)
var _lean := 0.0   ## how far he leans back (radians)
var _fresh := true

@onready var chest: Node3D = $Chest
@onready var tails: GeometryInstance3D = $Tails
@onready var flaps: Array[GeometryInstance3D] = [$FlapR, $FlapL]
@onready var thighs: Array[Node3D] = [$ThighR, $ThighL]
@onready var shins: Array[Node3D] = [$ShinR, $ShinL]
@onready var boots: Array[Skeleton3D] = [$BootR, $BootL]   ## (two bones: the foot, and the shaft round the shin)


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for g: GeometryInstance3D in [tails, flaps[0], flaps[1]]:
		g.extra_cull_margin = 1.5   # (the shader moves them)
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).layers |= Layers.HANDS   # (your hands' light reaches them in dark places)
	visible = false


func away() -> void:
	visible = false
	_fresh = true


## This frame, for `p`.
func follow(p: Player, delta: float) -> void:
	visible = true
	_clock += delta
	_size = p.eye_stand / EYES
	var at := p.get_global_transform_interpolated()
	var look := p.global_rotation.y   # (as the camera: your mouse turns you at once, the smoothed turn comes in steps behind it)
	_flat = _flat.lerp(Vector3(p.velocity.x, 0.0, p.velocity.z), 1.0 if _fresh else 1.0 - exp(-25.0 * delta))   # (your speed changes 60 times a second, the picture more often)
	var flat := _flat
	var speed := flat.length()
	var ground := p.is_on_floor()
	var slam: bool = p.slam != null and p.slam.active()
	var eye: float = p.head.position.y - p.camera.land_dip - p.camera.swing_dip
	# Which way his hips face: the way he goes, as far as hips turn; going backward he runs backward.
	var turn := 0.0
	if speed > 1.0:
		turn = wrapf(atan2(-flat.x, -flat.z) - look, -PI, PI)
		if p.sliding:
			turn = turn if absf(turn) < 2.0 else 0.0
		elif absf(turn) > 1.9:
			turn = wrapf(turn + PI, -PI, PI)
		turn = clampf(turn, -1.9, 1.9) if p.sliding else clampf(turn, -0.8, 0.8)
	var k := 1.0 if _fresh else 1.0 - exp(-14.0 * delta)
	_yaw = lerpf(_yaw, turn, k)
	var mine := Basis(Vector3.UP, look + _yaw)
	var going := mine.inverse() * flat
	var way := going / maxf(speed, 0.001)
	global_transform = Transform3D(mine, at.origin)
	# Where the hips, the feet and the toes want to be.
	var far := behind + bowed * smoothstep(0.85, 1.4, -p.camera.global_rotation.x)
	var back := Vector3.BACK.rotated(Vector3.UP, -_yaw) * far   # (behind your eyes, whichever way his hips face)
	var hip := Vector3(0.0, minf(HIP_HIGH * _size, eye - 0.58), 0.0) + back
	var under := hip - back * (1.0 - feet_back)   # (where his feet hang from)
	var feet := [Vector3(0.12, 0.0, 0.0), Vector3(-0.12, 0.0, 0.08)]
	var toes := [0.0, 0.0]
	var knee := Vector3(0.0, 0.1, -1.0)
	var lean := 0.0
	var quick := 18.0
	if p.sliding:   # (leaning back on one hip: the left leg out ahead, the right one folded out to its side)
		hip = Vector3(0.02, 0.26, 0.02)
		feet = [Vector3(0.10, 0.05 + 0.010 * sin(_clock * 43.0), -0.50), Vector3(-0.15, 0.16 + 0.012 * sin(_clock * 37.0), -0.84)]
		toes = [0.35, 0.62]
		var off := Vector3.BACK.rotated(Vector3.UP, -_yaw) * slide_back * smoothstep(0.1, 1.3, -p.camera.global_rotation.x)
		hip += off
		for i in 2:
			feet[i] += off * 0.8
		knee = Vector3(0.5, 0.22, -0.3)
		lean = 0.85
		quick = 22.0
	elif p.crouching:
		hip = Vector3(0.0, maxf(eye - 0.50, 0.30), 0.0) + back
		_step(feet, toes, way, speed, delta)
		knee = Vector3(0.0, 0.5, -1.0)
	elif slam:
		feet = [under + Vector3(0.08, -0.86, -0.16), under + Vector3(-0.08, -0.80, -0.06)]
		toes = [-0.25, -0.45]
		quick = 26.0
	elif p.is_dashing():   # (they trail behind him)
		for i in 2:
			feet[i] = under + Vector3([0.09, -0.09][i], -0.66 - 0.10 * i, 0.0) - way * [0.28, 0.46][i]
			toes[i] = -0.9
		quick = 24.0
	elif p.wallrun != null and p.wallrun.active():
		_step(feet, toes, way, speed, delta)
		var wall := mine.inverse() * -p.wallrun.wall_normal
		for i in 2:
			feet[i] += Vector3(wall.x * 0.26, 0.10, 0.0)
	elif ground:
		_step(feet, toes, way, speed, delta)
		if speed > 1.0:
			hip.y -= 0.05 - 0.035 * absf(sin(_phase * TAU))
		var n := p.get_floor_normal()   # (on a slope each foot finds the ground)
		if n.y > 0.5:
			n = mine.inverse() * n
			for i in 2:
				feet[i] += Vector3(0.0, clampf(-(n.x * feet[i].x + n.z * feet[i].z) / n.y, -0.3, 0.3), 0.0)
	else:   # in the air: one knee up on the way up, both hanging and treading on the way down
		_air = lerpf(_air, clampf(-p.velocity.y / 9.0, -1.0, 1.0), 1.0 - exp(-7.0 * delta))
		var down := _air * 0.5 + 0.5
		var lag := way * minf(speed * 0.010, 0.22)
		var sway := sin(_clock * 5.0) * 0.07 * down
		feet = [under + Vector3(0.10, lerpf(-0.50, -0.74, down), lerpf(-0.30, -0.20, down) + sway) - lag, under + Vector3(-0.10, lerpf(-0.76, -0.66, down), lerpf(0.14, 0.06, down) - sway) - lag]
		toes = [lerpf(-0.35, -0.15, down), lerpf(-0.85, -0.5, down)]
		quick = 12.0
	if ground and not p.sliding and not p.is_dashing() and not slam:
		for i in 2:
			feet[i] += back * feet_back
	# He gets there quickly, never at once.
	k = 1.0 if _fresh else 1.0 - exp(-quick * delta)
	var tight := 1.0 - exp(-48.0 * delta) if ground and not p.sliding and not p.crouching and speed > 1.0 else 0.0   # (running: the stride itself is smooth)
	_hip = _hip.lerp(hip, k)
	_knee = _knee.lerp(knee, k)
	_lean = lerpf(_lean, lean, k)
	for i in 2:
		_foot[i] = (_foot[i] as Vector3).lerp(feet[i], maxf(k, tight))
		_toe[i] = lerpf(_toe[i], toes[i], maxf(k, tight))
	# His coat: blown back by how fast you go, up when you fall; on the floor it spreads.
	var want := (mine.inverse() * -p.velocity * coat_wind).limit_length(2.6)
	_blow = _blow.lerp(want, 1.0 if _fresh else 1.0 - exp(-9.0 * delta))
	_fresh = false
	_pose(ground)


## Both feet somewhere in a stride, `speed` along `way` (standing still: side by side).
func _step(feet: Array, toes: Array, way: Vector3, speed: float, delta: float) -> void:
	if speed < 0.6:
		return
	_phase = fposmod(_phase + clampf(speed * 0.24, 0.9, most_steps) * delta, 1.0)
	stride(feet, toes, way, speed, _phase, longest_step)


## Where both feet and toes are, `phase` (0..1) through a stride whose steps are at most `longest` metres (his legs as others
## see them too: WholeLegs).
static func stride(feet: Array, toes: Array, way: Vector3, speed: float, phase: float, longest: float) -> void:
	var far := minf(0.12 + speed * 0.034, longest)
	var high := clampf(speed * 0.034, 0.08, 0.40)
	for i in 2:
		var t := fposmod(phase + 0.5 * i, 1.0)
		var along := 0.0
		var up := 0.0
		if t < 0.4:   # on the ground, going back under him
			var f := t / 0.4
			along = lerpf(far, -far, f)
			toes[i] = lerpf(0.18, -0.75, smoothstep(0.45, 1.0, f))
			up = 0.09 * smoothstep(0.5, 1.0, f)
		else:   # kicked up behind, then swung through
			var f := (t - 0.4) / 0.6
			along = lerpf(-far, far, smoothstep(0.0, 1.0, f))
			up = 0.09 * (1.0 - f) + high * pow(sin(PI * pow(f, 0.8)), 1.2)
			toes[i] = lerpf(-1.15, 0.18, smoothstep(0.15, 0.95, f))
		feet[i] = Vector3([0.075, -0.075][i], up, 0.03) + way * along


func _pose(ground: bool) -> void:
	var up := Basis(Vector3.UP, -_yaw) * Basis(Vector3.RIGHT, _lean)
	chest.transform = Transform3D(up.scaled_local(Vector3.ONE * _size), _hip - up * Vector3(0.0, HIP_HIGH * _size, 0.0))
	var hang := Transform3D(Basis(Vector3.UP, -_yaw * 0.5).scaled_local(Vector3.ONE * _size), _hip - Vector3(0.0, HIP_HIGH * _size, 0.0))   # (the coat always hangs straight down)
	var floor_at := -hang.origin.y / _size if ground else -1000.0
	tails.transform = hang
	tails.set_instance_shader_parameter(&"blow", _blow)
	tails.set_instance_shader_parameter(&"ground", floor_at)
	for i in 2:
		var g: float = [1.0, -1.0][i]
		var top := _hip + Vector3(g * HIP_WIDE * _size, 0.0, 0.0)
		var ankle: Vector3 = _foot[i] + Vector3(0.0, ANKLE * _size * boot_size, 0.0)
		var reach := ankle - top
		ankle = top + reach.limit_length((THIGH + SHIN) * _size * 0.995)
		var kn := BodyArm.bent(top, ankle, THIGH * _size, SHIN * _size, Vector3(_knee.x * (1.0 if i == 0 else 0.0) + g * 0.12, _knee.y, _knee.z))
		var bulge := kn - (top + ankle) * 0.5
		if bulge.length() < 0.01:
			bulge = _knee
		thighs[i].transform = BodyArm.limb(top, kn, bulge, _size)
		flaps[i].transform = hang
		flaps[i].set_instance_shader_parameter(&"leg", (hang.basis.inverse() * (kn - top)).normalized().lerp(Vector3.DOWN, _lean * 0.4).normalized())   # (sitting in a slide it falls off his leg, to the floor)
		flaps[i].set_instance_shader_parameter(&"blow", Vector3(_blow.x * 0.15, maxf(_blow.y, 0.0) * 0.5, -maxf(_blow.y, 0.0) * 0.3))   # (your speed presses them on his legs; falling lifts them)
		flaps[i].set_instance_shader_parameter(&"ground", floor_at)
		shins[i].transform = BodyArm.limb(kn, ankle, bulge, _size)
		# The boot: the way the toes point, but never bent further from the shin than an ankle goes.
		var b := Basis(Vector3.UP, -g * 0.16) * Basis(Vector3.RIGHT, _toe[i])
		var leg := (kn - ankle).normalized()
		var off := b.y.angle_to(leg)
		if off > 0.42:
			b = Basis(b.y.cross(leg).normalized(), off - 0.42) * b
		boots[i].transform = Transform3D(b.scaled_local(Vector3.ONE * _size * boot_size), ankle)
		boots[i].set_bone_pose_rotation(1, Quaternion(Vector3.UP, (b.inverse() * leg).normalized()))   # (its shaft stays round his shin)
