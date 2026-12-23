class_name WholeLegs
extends RefCounted
## His legs as others see them (WholeBody): where his hips and feet go for what he does. The same stride as the legs you can
## switch on in your own view (BodyLegs). Everything in his own space: metres, his feet at the origin, -Z the way he looks.

const HIP_HIGH := BodyLegs.HIP_HIGH
const REACH := BodyLegs.THIGH + BodyLegs.SHIN

var hip := Vector3(0.0, HIP_HIGH, 0.0)   ## the middle between his hips
var turn := 0.0                          ## how far his hips are turned from where he looks (radians)
var stride := 0.0                        ## where in a stride he is: 0..1

var foot := [Vector3(0.1, 0.0, 0.0), Vector3(-0.1, 0.0, 0.0)]   ## (right, left: under his ankles)
var toe := [0.0, 0.0]                    ## how far his toes point up (radians)
var knee := Vector3(0.0, 0.1, -1.0)      ## the way his knees point
var _clock := 0.0
var _fresh := true


## This frame: `going` = how fast he goes, his own space (m/s).
func move(going: Vector3, s: WholeBody.State, delta: float) -> void:
	_clock += delta
	var flat := Vector3(going.x, 0.0, going.z)
	var speed := flat.length()
	# His hips face the way he goes, as far as hips turn; going backward he runs backward.
	var to := 0.0
	if speed > 1.0:
		to = atan2(-flat.x, -flat.z)
		if absf(to) > 1.9:
			to = wrapf(to + PI, -PI, PI)
		to = clampf(to, -0.8, 0.8)
	var k := 1.0 if _fresh else 1.0 - exp(-14.0 * delta)
	turn = lerpf(turn, to, k)
	var hips := Basis(Vector3.UP, turn)
	var way := hips.inverse() * flat / maxf(speed, 0.001)
	var at := Vector3(0.0, HIP_HIGH, 0.0)
	var feet := [Vector3(0.12, 0.0, -0.06), Vector3(-0.13, 0.0, 0.12)]
	var toes := [0.0, 0.0]
	var bends := Vector3(0.0, 0.1, -1.0)
	var quick := 18.0
	var steps := false
	if s.lying:
		at = Vector3(0.0, HIP_HIGH, 0.0)
		var pull := sin(s.crawl) * 0.10
		feet = [Vector3(0.12, 0.10 + maxf(pull, 0.0) * 1.6, 0.0), Vector3(-0.12, 0.10 + maxf(-pull, 0.0) * 1.6, 0.0)]
		toes = [-1.2, -1.2]
		bends = Vector3(0.5, 0.0, -1.0)
	elif s.sliding:   # (leaning back on one hip: the left leg out ahead, the right one folded)
		at = Vector3(0.02, 0.27, 0.10)
		feet = [Vector3(0.12, 0.05 + 0.010 * sin(_clock * 43.0), -0.44), Vector3(-0.14, 0.16 + 0.012 * sin(_clock * 37.0), -0.80)]
		toes = [0.35, 0.62]
		bends = Vector3(0.5, 0.3, -0.3)
		quick = 22.0
	elif s.dash > 0.5:   # (they trail behind him)
		at.y -= 0.10
		for i in 2:
			feet[i] = at + Vector3([0.09, -0.09][i], -0.70 - 0.10 * i, 0.0) - way * [0.30, 0.52][i]
			toes[i] = -0.9
		quick = 24.0
	elif s.wall != 0.0:   # (running along it: his feet on the wall)
		steps = true
		_step(feet, toes, way, speed, delta)
		for i in 2:
			feet[i] += hips.inverse() * Vector3(s.wall * 0.26, 0.10, 0.0)
	elif not s.on_floor:   # in the air: one knee up on the way up, both hanging and treading on the way down
		var down := clampf(-going.y / 9.0, -1.0, 1.0) * 0.5 + 0.5
		var lag := way * minf(speed * 0.010, 0.22)
		var sway := sin(_clock * 5.0) * 0.07 * down
		feet = [at + Vector3(0.10, lerpf(-0.50, -0.78, down), lerpf(-0.30, -0.18, down) + sway) - lag, at + Vector3(-0.10, lerpf(-0.80, -0.68, down), lerpf(0.16, 0.08, down) - sway) - lag]
		toes = [lerpf(-0.35, -0.25, down), lerpf(-0.85, -0.5, down)]
		quick = 12.0
	else:
		if s.low:
			at.y = 0.58
			bends = Vector3(0.0, 0.5, -1.0)
			feet = [Vector3(0.13, 0.0, -0.18), Vector3(-0.13, 0.0, 0.16)]
			toes = [0.0, -0.5]
		steps = speed > 0.6
		_step(feet, toes, way, speed, delta)
		if steps:
			at.y -= 0.05 - 0.035 * absf(sin(stride * TAU))
	# He gets there quickly, never at once (a stride is smooth by itself).
	k = 1.0 if _fresh else 1.0 - exp(-quick * delta)
	var tight := 1.0 - exp(-48.0 * delta) if steps and not s.low else 0.0
	_fresh = false
	hip = hip.lerp(at, k)
	knee = knee.lerp(bends, k)
	for i in 2:
		foot[i] = (foot[i] as Vector3).lerp(feet[i], maxf(k, tight))
		toe[i] = lerpf(toe[i], toes[i], maxf(k, tight))


func _step(feet: Array, toes: Array, way: Vector3, speed: float, delta: float) -> void:
	if speed < 0.6:
		return
	stride = fposmod(stride + clampf(speed * 0.24, 0.9, 2.7) * delta, 1.0)
	BodyLegs.stride(feet, toes, way, speed, stride, 0.52)
