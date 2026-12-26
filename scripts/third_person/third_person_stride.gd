class_name ThirdPersonStride
extends RefCounted
## A run you can look at from close by: each foot is put down ahead of him, stays where it stands on the floor while he goes over it, kicks up behind,
## and his knee drives it forward again; between two steps he is off the floor. How many steps he makes follows from how far a foot stays down.
## In his own space: metres of a man 1.8 m tall, -Z ahead.

const SLOWEST := 1.35   ## strides (two steps) a second, at least (`slowest`)...
const FASTEST := 3.3    ## ...and at most: past that his feet do slide, but nobody can see it

const GOES_ON := 0.8    ## how much of its speed on the floor a foot still has just off it

var slowest := SLOWEST
var phase := 0.0        ## 0..1: 0 = his right foot comes down
var foot := [Vector3.ZERO, Vector3.ZERO]   ## (right, left)
var toe := [0.0, 0.0]   ## how far his toes point up (radians)
var hip := Vector3.ZERO ## his hips, on top of how he stands
var swing := 0.0        ## 1 = his right leg is ahead, -1 = his left one
var stands := [false, false]   ## that foot is on the floor


## The other foot does what this one did (he is turned round left for right).
func other_way() -> void:
	phase = fposmod(phase + 0.5, 1.0)
	foot = [(foot[1] as Vector3) * Vector3(-1.0, 1.0, 1.0), (foot[0] as Vector3) * Vector3(-1.0, 1.0, 1.0)]
	toe.reverse()
	stands.reverse()
	hip.x = -hip.x
	swing = -swing


## `flat`: how fast he goes, his own space (m/s). `longest`: metres a foot stays on the floor. `lift`: how high his feet come (1 = as in a run).
func go(flat: Vector3, longest: float, lift: float, delta: float) -> void:
	var speed := flat.length()
	var way := flat / maxf(speed, 0.001)
	var fast := smoothstep(2.0, 10.0, speed)
	var down := lerpf(0.55, 0.27, fast)   # (how much of a stride a foot is on the floor)
	var rate := clampf(speed * down / longest, slowest, FASTEST)
	phase = fposmod(phase + rate * delta, 1.0)
	var far := minf(speed * down / rate, longest * 1.15)   # (the floor goes by this far under it)
	var ahead := far * 0.40
	var back := -far * 0.60
	for i in 2:
		var g: float = [1.0, -1.0][i]
		var t := fposmod(phase + 0.5 * i, 1.0)
		var along: float
		var up: float
		stands[i] = t < down
		if t < down:
			var f := t / down
			along = lerpf(ahead, back, f)
			up = 0.13 * smoothstep(0.5, 1.0, f)
			toe[i] = lerpf(0.10, -0.95, smoothstep(0.45, 1.0, f))
		else:
			var f := (t - down) / (1.0 - down)
			var on := -far * (1.0 - down) / down * GOES_ON   # (it leaves the floor as fast as the floor went by, trails out behind him, and comes down already going back)
			along = back + far * f * f * (3.0 - 2.0 * f) + on * (f * f * f - 2.0 * f * f + f) + on * (f * f * f - f * f)
			up = 0.13 * (1.0 - smoothstep(0.0, 0.5, f)) + lerpf(0.14, 0.50, fast) * pow(sin(PI * pow(f, 0.72)), 1.25)
			toe[i] = lerpf(lerpf(-0.95, -1.35, smoothstep(0.0, 0.2, f)), 0.22, smoothstep(0.35, 0.85, f))
		up *= lift
		toe[i] *= lerpf(1.0, lift, 0.8)
		foot[i] = Vector3(g * lerpf(0.09, 0.05, fast), up, 0.0) + way * along
	swing = cos(TAU * (phase - 0.02))
	var bob := cos(2.0 * TAU * (phase - down * 0.5))   # (lowest with a foot right under him, highest between two steps)
	hip = Vector3(0.018 * sin(TAU * (phase + 0.1)), -lerpf(0.032, 0.02, fast) * bob, 0.0)   # (the quicker the steps, the less time there is to go up and down)
