class_name ConsultantIdle
extends RefCounted
## What the Real Estate Consultant gets up to when nobody's talking to him: one activity at a
## time, each a little act with its own pose over time. The Consultant node plays the pose
## (arms, head, how high he stands, which prop he holds) and says the lines.
##   mirror   flexes in a hand mirror, now and then kisses his bicep
##   pushups  push-ups behind the desk (only his head pops up), gives up after three, lies there
##   phone    a big important call on a banana
##   boxing   shadow-boxes, then pulls a muscle (the "ow" event)
##   nap      falls asleep standing up (zzz); only a scare or a hit wakes him

const ACTS: Array[String] = ["mirror", "pushups", "phone", "boxing", "nap"]
const OW_TIME := 3.5      ## the boxing act ends with this many seconds of a pulled muscle
const REPS_TIME := 6.0    ## push-ups: three reps in this long, then he lies there

var act := ""             ## the one going on ("" = none)
var t := 0.0              ## seconds into it
var length := 0.0
var last := ""            ## the one before (not twice in a row)
var _ow := false


func start(what: String, seconds: float) -> void:
	act = what
	t = 0.0
	length = seconds
	_ow = false


## (online, a friend) Does what the host's does: this act ("" = none), `seconds` into it.
func follow(what: String, seconds: float, hurt: bool) -> void:
	if what != act:
		if what in ACTS:
			start(what, 9999.0)
		else:
			stop()
	if absf(t - seconds) > 0.3:
		t = seconds
	_ow = hurt


func stop() -> void:
	if act != "":
		last = act
	act = ""
	t = 0.0


## A random one from `allowed`, not the same as last time (unless it's the only one).
func pick(allowed: Array) -> String:
	var options := allowed.filter(func(a: String) -> bool: return a != last)
	if options.is_empty():
		options = allowed
	return "" if options.is_empty() else String(options.pick_random())


## Moves time on. Returns "ow" the moment the boxing turns into a pulled muscle, "done" when
## the act is over (call stop()), else "".
func tick(delta: float) -> String:
	if act == "":
		return ""
	t += delta
	if act == "boxing" and not _ow and t >= length - OW_TIME:
		_ow = true
		return "ow"
	if t >= length:
		return "done"
	return ""


func pulled_muscle() -> bool:
	return act == "boxing" and _ow


## The pose right now. arms: rotation of each shoulder block (0 = his left, 1 = his right;
## x swings the arm forward and up, z out to the side). body_y: metres up or down (push-ups
## go behind the desk). head_x: nod (negative = chin down), head_y: turn (null = free to
## look at you). prop: "mirror" / "banana" / "". zzz: asleep.
func pose() -> Dictionary:
	var p := {"arms": [Vector3.ZERO, Vector3.ZERO], "body_y": 0.0, "head_x": 0.0, "head_y": null, "prop": "", "zzz": false}
	match act:
		"mirror":
			var kiss := fmod(t, 5.0) > 3.8   # every few seconds he turns and kisses the flexed arm
			p.arms = [Vector3(1.55, 0.0, 0.0), Vector3(0.25 * sin(t * 2.0), 0.0, 1.5 + 0.25 * sin(t * 3.0))]
			p.head_y = -0.9 if kiss else 0.25
			p.head_x = -0.15 if kiss else 0.0
			p.prop = "mirror"
		"pushups":
			if t < REPS_TIME:
				var k := 0.5 - 0.5 * cos(t * TAU * 3.0 / REPS_TIME)   # three reps: down, up (head pops over the desk), down
				p.body_y = lerpf(-1.5, -0.55, k)
				p.head_x = -0.35
			else:
				p.body_y = -1.7   # gave up: lying behind the desk
				p.head_x = 0.3
			p.arms = [Vector3(1.3, 0.0, 0.0), Vector3(1.3, 0.0, 0.0)]
			p.head_y = 0.0
		"phone":
			p.arms = [Vector3(0.15, 0.0, -0.1), Vector3(2.05, 0.0, -0.3)]   # the banana to his ear
			p.head_x = 0.08 * sin(t * 4.0)
			p.head_y = 0.35 * sin(t * 0.7)   # paces his head around, very busy
			p.prop = "banana"
		"boxing":
			if _ow:   # the arm stuck up, hunched over
				p.arms = [Vector3(0.2, 0.0, -0.2), Vector3(1.25, 0.0, 0.7 + 0.08 * sin(t * 30.0))]
				p.body_y = -0.15
				p.head_x = -0.35
				p.head_y = -0.5
			else:
				p.arms = [Vector3(0.3 + 1.4 * maxf(sin(t * 9.0), 0.0), 0.0, 0.0),
					Vector3(0.3 + 1.4 * maxf(sin(t * 9.0 + PI), 0.0), 0.0, 0.0)]
				p.body_y = 0.06 * absf(sin(t * 6.0))
				p.head_y = 0.15 * sin(t * 4.5)
		"nap":
			p.head_x = -0.55
			p.head_y = 0.0
			p.body_y = -0.03 + 0.03 * sin(t * 1.2)
			p.arms = [Vector3(0.0, 0.0, -0.08), Vector3(0.0, 0.0, -0.08)]
			p.zzz = true
	return p
