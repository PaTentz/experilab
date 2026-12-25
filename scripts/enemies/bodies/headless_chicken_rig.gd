@tool
class_name HeadlessChickenRig
extends FleshRig
## The Headless Chicken's body: a starved man who runs as a chicken runs. High knees, his arms flapping behind him, his head staying where it is in the air
## and jerking on with each step. Without that head he runs upright, his arms out, feeling for something, and his knees go soft before he falls.
## There are many of him: he has his own short way from FleshRig's numbers to his pieces.

@export_group("Pose")
## What his arms do: 0 = they flap behind him, 1 = they go where Swing says.
@export_range(0.0, 1.0) var claw := 0.0
## His swipe: 0 = both hands wide and up, 0.5 = out in front of him, 1 = crossed over.
@export_range(0.0, 1.0) var swing := 0.0
## His chest and his head thrown back: he's about to swipe.
@export_range(0.0, 1.0) var rear := 0.0
## He lies on his back, his legs still running.
@export_range(0.0, 1.0) var down := 0.0
## Knocked back for a moment, his arms any way.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Running")
## How far his head jerks with each step, in degrees. More = more of a chicken, 0 = he holds it still.
@export_range(0.0, 60.0, 1.0) var pecks := 30.0
## How far his arms flap up and down behind him, metres. More = wilder, 0 = they only trail.
@export_range(0.0, 0.8, 0.02) var flaps := 0.40
## How far he sways from one leg to the other, in degrees. More = he waddles.
@export_range(0.0, 40.0, 1.0) var waddles := 8.0
@export_group("Without his head")
## His knees go soft this long before he falls, in seconds. Less = he runs till the end and drops.
@export_range(0.0, 3.0, 0.05) var gives_way := 0.6

const L_ARM := 0.44
const L_FOREARM := 0.43
const L_THIGH := 0.45
const L_SHIN := 0.52
const TOES := 0.10                      # he stands on a spot this far in front of his heel (metres)
const REACH := 0.42                     # a foot comes down this far in front of him, and leaves the floor as far behind (metres)
const STANDS := 0.965                   # how high his hips are (metres)
const SHOULDER := Vector3(0.205, 0.565, -0.03)   # (from the middle of his hips)
const HIP := Vector3(0.105, -0.02, 0.01)
const NECK := Vector3(0, 0.77, -0.105)
const FORWARD := Vector3.FORWARD

var _after: AfterDeath
var _lies := 0.0
var _lost := 0.0             # how far his body knows that his head is gone
var _skids := 0.0            # he's braking
var _bump := 0.0             # he ran into something: his arms fly up
var _glance := Vector2.ZERO  # standing, he looks here, and there
var _shin := Vector2(cos(atan2(TOES, L_SHIN)), sin(atan2(TOES, L_SHIN)))
var _leg_low := sqrt(L_SHIN * L_SHIN + TOES * TOES)

@onready var chest: MeshInstance3D = $Chest
@onready var head: MeshInstance3D = $Head


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	phase = randf()
	scale = Vector3.ONE * randf_range(0.95, 1.06)
	if _f != null:
		_after = AfterDeath.of(_f)


# (A dead body hangs its pieces together as these say.)
func _build() -> void:
	limbs.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		for of: Array in [["Arm", "Forearm"], ["Thigh", "Shin"]]:
			var l := Limb.new()
			l.upper = get_node(of[0] + r)
			l.lower = get_node(of[1] + r)
			l.root = $Chest
			l.side = s
			limbs.append(l)


func _eyes() -> Vector3:
	return Vector3(0, 2.05, -0.3)


func _pose_body(delta: float) -> void:
	_t += delta
	var was := speed
	_measure(delta)
	_turn(claw, delta)
	_look(0.0, delta)
	var headless := _after != null and _after.on
	_lost = move_toward(_lost, 1.0 if headless else 0.0, delta * 7.0)
	var soft := 1.0 - smoothstep(0.0, gives_way, _after.left()) if headless else 0.0
	if headless and speed > 3.0 and _vel.z > -0.78 * speed:   # (he goes another way than he looks: he bumped into something)
		_bump = 1.0
	_bump = move_toward(_bump, 0.0, delta * 2.4)
	_lies = down if down > _lies or Engine.is_editor_hint() else move_toward(_lies, down, delta * 4.0)
	if delta > 0.0:
		var brakes := clampf((was - speed) / (delta * 22.0), 0.0, 1.0) * smoothstep(1.5, 5.0, speed) * (1.0 - _lost)
		_skids = lerpf(_skids, brakes, 1.0 - exp(-14.0 * delta))
	var run := clampf(speed / maxf(run_at, 0.1), 0.0, 1.0) * (1.0 - _lies)
	var on_floor := minf(REACH * 2.0 / (stride + stride_per_speed * speed), 0.62)
	var middle := (phase - on_floor * 0.5) * TAU   # (0 = he stands on his right foot, it's right under him)
	var c := _place_chest(run, middle, soft)
	_place_head(c, run)
	var way := (Basis(Vector3.UP, -rotation.y) * _vel / speed) if speed > 0.3 else FORWARD
	for s: float in [1.0, -1.0]:
		_place_arm(c, s, run, soft)
		_place_leg(c, s, run, on_floor, way, soft)


func _place_chest(run: float, middle: float, soft: float) -> Transform3D:
	var back := maxf(_skids, stagger)
	var hop := -0.05 * run * cos(middle * 2.0)
	var still := (1.0 - run) * (1.0 - _lies)
	var at := Vector3(run * 0.03 * cos(middle), STANDS - 0.02 * run + hop - 0.30 * soft - 0.10 * back + 0.012 * still * sin(_t * 2.6), 0.0)
	var over := 0.45 * maxf(swing - 0.35, 0.0) * claw   # (he throws himself into it)
	var tip := lerpf(-0.32 * run - 0.06 * still, 0.10 + 0.09 * sin(_t * 5.3), _lost) - 0.60 * soft + 0.40 * rear + 0.35 * back - over
	var sway := -deg_to_rad(waddles) * (1.0 + 0.6 * _lost) * run * cos(middle) + 0.22 * _lost * sin(_t * 3.7) * (1.0 + soft)
	var c := Transform3D(Basis.from_euler(Vector3(tip, run * 0.14 * sin(phase * TAU), sway)), at)
	if _lies > 0.0:
		c = c.interpolate_with(Transform3D(Basis.from_euler(Vector3(1.42, 0.0, 0.14 * sin(_t * 11.0))), Vector3(0, 0.23, 0.35)), _lies)
	chest.transform = c
	return c


# It stays where it is in the air and catches up with a jerk, once with each step. Standing, it looks here, and there.
func _place_head(c: Transform3D, run: float) -> void:
	var step := fposmod(phase * 2.0 + 0.1, 1.0)
	var on := smoothstep(0.0, 0.35, step) if step < 0.35 else 1.0 - (step - 0.35) / 0.65
	var peck := (0.36 - on) * deg_to_rad(pecks) * run
	if run < 0.3:
		var k := int(_t * 2.3)
		_glance = _glance.lerp(Vector2(sin(k * 12.9) * 0.55, sin(k * 78.2) * 0.30), 0.35)
	var free := (1.0 - run) * (1.0 - _lies)
	var face := Vector3(peck + look.y * 0.6 + _glance.y * free + 0.55 * rear - 0.22 * claw * swing + 0.25 * maxf(_skids, stagger), look.x + _glance.x * free, 0.12 * free * sin(_t * 1.3))
	if _lies > 0.0:
		face = face.lerp(Vector3(0.9, 0.0, 0.3 * sin(_t * 9.0)), _lies)
	head.transform = Transform3D(Basis.from_euler(face), c * NECK + Vector3(0, 0, -0.03 * (on - 0.5) * run))


# Where his hand goes, which way his elbow points and which way his palm looks: from his shoulder, as his chest is turned.
func _place_arm(c: Transform3D, s: float, run: float, soft: float) -> void:
	var beat := sin(phase * TAU * 2.0 + 0.6)
	var hand := Vector3((0.40 - 0.10 * absf(beat)) * s, 0.06 + flaps * beat, 0.48 - 0.12 * beat)
	var elbow := Vector3(0.7 * s, 0.9, 0.2)
	var palm := Vector3(0, -1, -0.35)
	if run < 1.0:   # (standing, they hang bent, like wings)
		var still := 1.0 - run
		hand = hand.lerp(Vector3(0.17 * s, -0.36 + 0.02 * sin(_t * 2.6), -0.12), still)
		elbow = elbow.lerp(Vector3(0.8 * s, 0.1, 0.9), still)
		palm = palm.lerp(Vector3(-0.3 * s, -0.2, -1), still)
	var wild := maxf(maxf(_skids, stagger), _bump)
	if wild > 0.01:
		hand = hand.lerp(Vector3(0.60 * s, 0.30 * sin(_t * 23.0 + s), -0.30), wild)
		elbow = elbow.lerp(Vector3(s, -0.2, 0.5), wild)
	if claw > 0.0:
		var half := swing * 2.0
		var to := Vector3(0.60 * s, 0.56, 0.16).lerp(Vector3(0.30 * s, 0.10, -0.80), half) if half < 1.0 else Vector3(0.30 * s, 0.10, -0.80).lerp(Vector3(-0.42 * s, -0.12, -0.62), half - 1.0)
		hand = hand.lerp(to.normalized() * 0.83, claw)
		elbow = elbow.lerp(Vector3(0.6 * s, -0.7, 0.6).lerp(Vector3(s, 0.1, 0.3), swing), claw)
		palm = palm.lerp(Vector3(-0.2 * s, 0.1, -1).lerp(Vector3(-s, -0.2, 0.2), swing), claw)
	if _lost > 0.0:   # (feeling for something in front of him)
		var feels := _lost * (1.0 - 0.8 * _bump)
		var w := _t * 7.0 + (0.0 if s > 0.0 else 1.9)
		hand = hand.lerp(Vector3((0.05 + 0.17 * sin(w)) * s, 0.04 + 0.17 * sin(w * 1.7 + 1.0) - 0.35 * soft, -0.80), feels)
		elbow = elbow.lerp(Vector3(0.7 * s, -0.7, 0), feels)
		palm = palm.lerp(Vector3(0, -0.55, -1), feels)
	if _lies > 0.0:
		hand = hand.lerp(Vector3(0.7 * s, 0.1 + 0.2 * sin(_t * 19.0 + s), 0.12), _lies)
		elbow = elbow.lerp(Vector3(0, 1, 0.3), _lies)
	var i := 0 if s > 0.0 else 2
	var from := c * Vector3(SHOULDER.x * s, SHOULDER.y, SHOULDER.z)
	var way := c.basis * hand
	var far := clampf(way.length(), 0.10, (L_ARM + L_FOREARM) * 0.995)
	way = way.normalized()
	var bend := _bend(from, way, far, L_ARM, L_FOREARM, c.basis * elbow)
	_hang(limbs[i].upper, from, bend, c.basis * FORWARD)
	_hang(limbs[i].lower, bend, from + way * far, c.basis * palm)


# On the floor a foot goes back under him exactly as fast as he goes on; then it kicks up behind him and his knee comes up in front.
func _place_leg(c: Transform3D, s: float, run: float, on_floor: float, way: Vector3, soft: float) -> void:
	var q := fposmod(phase + (0.0 if s > 0.0 else 0.5), 1.0)
	var out := REACH * 0.95
	var along := 0.0   # (metres in front of his hips)
	var up := 0.0
	if q < on_floor:
		var k := q / on_floor
		along = out - k * on_floor * (stride + stride_per_speed * speed)
		up = 0.13 * k * k
	else:
		var k := (q - on_floor) / (1.0 - on_floor)
		along = lerpf(-out, out, smoothstep(0.0, 1.0, k)) - 0.20 * sin(TAU * k)
		up = 0.13 * (1.0 - k) + step_height * pow(sin(PI * pow(k, 0.9)), 0.9)
	var moves := smoothstep(0.3, 2.0, speed)
	var foot := Vector3(0.13 * s, up * moves * lerpf(0.45, 1.0, run), lerpf(-0.08, 0.0, moves)) + way * along * moves
	var knee := c.basis * Vector3(0.14 * s, 0.35, -1)
	var back := maxf(_skids, stagger)
	if back > 0.01:   # (his heels dug in)
		foot = foot.lerp(Vector3(0.15 * s, 0.0, -0.50 + 0.16 * s), back)
	if soft > 0.0:
		knee.x += 0.45 * s * soft
		foot.y *= 1.0 - 0.6 * soft
	if _lies > 0.0:
		var w := _t * 15.0 + (0.0 if s > 0.0 else PI)
		foot = foot.lerp(Vector3(0.16 * s, 0.98 + 0.16 * sin(w), -0.02 - 0.30 * cos(w)), _lies)
	var i := 1 if s > 0.0 else 3
	var from := c * Vector3(HIP.x * s, HIP.y, HIP.z)
	var to := foot - from
	var far := clampf(to.length(), 0.12, (L_THIGH + _leg_low) * 0.995)
	to = to.normalized()
	var bend := _bend(from, to, far, L_THIGH, _leg_low, knee)
	_hang(limbs[i].upper, from, bend, c.basis * Vector3(0, 0.3, -1))
	var low := (from + to * far - bend).normalized()   # (from his knee to the spot he stands on: his shank stands a little behind that)
	low = low * _shin.x - Vector3.RIGHT.cross(low) * _shin.y
	_hang(limbs[i].lower, bend, bend + low, low.cross(Vector3.LEFT))


# Where a limb bends: two pieces this long, `far` from end to end, the joint out toward `pole`.
static func _bend(from: Vector3, way: Vector3, far: float, a: float, b: float, pole: Vector3) -> Vector3:
	var x := (a * a + far * far - b * b) / (2.0 * far)
	return from + way * x + (pole - way * pole.dot(way)).normalized() * sqrt(maxf(a * a - x * x, 0.0))
