@tool
class_name JackRig
extends Node3D
## Jack: half a man on his own backbone, wound up like a spring. The spring does the work: it's pressed together as he comes down, shoots long as he goes up, and his
## foot is the last to leave the floor. His chest, his head and his arms each come after what they hang on, a bit late, so nothing on him is ever still.
## The animations only say what he's up to (pressing himself down, shooting off, lying there). Dead, both halves of him go on bouncing (JackBounces).

const SPRING := 0.95         ## how long his spring is at ease (metres)
const LOW := 0.42            ## how long the pressed one was sculpted
const TAKES_LOW := 0.58      ## shorter than this he wears the pressed one
const WHOLE: Mesh = preload("res://assets/models/jack/spring.res")
const PRESSED: Mesh = preload("res://assets/models/jack/spring_low.res")
const LIES_AT := 0.30        ## how high his waist is, lying on his back (metres)
const HOLDS: Array[Vector3] = [Vector3(0.2, 0.4, 0.7), Vector3(1.4, 0.3, 0.5), Vector3(0.3, 1.5, 0.5), Vector3(2.7, 0.4, 0.5)]   ## his arms as he's cut (as in _arms): down, forwards, out, up
const STEP := 0.018          ## his springs are worked out in steps no longer than this (seconds)

@export_group("Pose")
## Pressed down on his spring, shaking: he's about to shoot off at you.
@export_range(0.0, 1.0) var press := 0.0
## Shooting through the air, arms first, long and flat.
@export_range(0.0, 1.0) var shoot := 0.0
## His mouth wide open.
@export_range(0.0, 1.0) var grin := 0.0
## He lies on his back, his spring up in the air.
@export_range(0.0, 1.0) var down := 0.0
## How far he still has to turn over before he lies there, in turns.
@export_range(-4.0, 4.0) var roll := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("His spring")
## How fast it goes up and down by itself, times a second. More = stiff and quick, less = soft and slow.
@export_range(0.5, 12.0, 0.1) var bounces_at := 4.4
## How soon it comes to rest: 0.1 = it trembles for long, 1 = it stops dead.
@export_range(0.02, 1.0, 0.01) var calms := 0.16
## How far he sways like a doorstop after he landed from a jump at you. More = a sillier wobble, 0 = he stands still.
@export_range(0.0, 3.0, 0.05) var wobbles := 1.0
## The sound of a hop.
@export var boing: SoundDef
## The sound as he lands from a jump at you and wobbles there.
@export var wobble: SoundDef
## How many boings a second you hear at most, from all of them together. 0 = none.
@export_range(0.0, 60.0, 1.0) var boings_heard := 9.0
## You hear them from this far, metres.
@export_range(1.0, 100.0, 1.0) var boings_from := 30.0
@export_group("Dead, he bounces")
## How fast each piece goes up again at least, the first time it comes down (m/s), however softly that was; a hit of yours on it starts that over.
## More = higher and longer. 0 = only as fast as it came down lets it.
@export_range(0.0, 30.0, 0.5) var first_bounce := 10.0
## Cut in two or blown up, his pieces bounce away from each other this fast the first time they come down (m/s). 0 = they stay together.
@export_range(0.0, 20.0, 0.5) var parts := 3.5
## How fast he turns over in the air as he bounces, turns a second. More = wilder. (How much he bounces: his Dead body's Bounce.)
@export_range(0.0, 5.0, 0.05) var turns_over := 1.1
## How flat a piece is pressed as it hits the floor: 0.5 = to half, and it springs back. 0 = stiff.
@export_range(0.0, 0.8, 0.01) var squashes := 0.45
## How wide the blood is where a piece comes down hard, metres (each bounce leaves less). 0 = none.
@export_range(0.0, 4.0, 0.05) var blood_where := 1.1

static var _boings := 0.0    # how many may be heard now, and when that was worked out
static var _boings_at := 0.0

var _f: Fighter
var _t := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO     # how fast he goes (his fighter's space)
var _up := false             # he's in the air
var _ground := 0.0           # the floor he left (world height)
var _side := 1.0
var _high := SPRING          # his waist over his feet, and how fast that goes
var _high_v := 0.0
var _foot := Vector3.ZERO    # his foot, from where he stands
var _foot_v := Vector3.ZERO
var _sway := Vector2.ZERO    # his waist beside his foot: the doorstop
var _sway_v := Vector2.ZERO
var _lean := Vector2.ZERO    # his chest: forwards (below 0), and to a side
var _lean_v := Vector2.ZERO
var _nod := Vector2.ZERO     # his head, the same
var _nod_v := Vector2.ZERO
var _jaw := 0.0
var _jaw_v := 0.0
var _arms: Array[Vector3] = [Vector3(0, 0.3, 0.3), Vector3(0, 0.3, 0.3)]   # each arm: forwards, out, how far the elbow is bent
var _arms_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _still_sways := 0.0      # seconds he goes on wobbling
var _lay := 0.0              # seconds he has been lying
var _shot := false           # (in the air) he's shooting at you

@onready var chest: MeshInstance3D = $Chest
@onready var head: MeshInstance3D = $Chest/Head
@onready var jaw: MeshInstance3D = $Chest/Head/Jaw
@onready var spring: MeshInstance3D = $Spring
@onready var arms: Array[MeshInstance3D] = [$Chest/ArmR, $Chest/ArmL]
@onready var forearms: Array[MeshInstance3D] = [$Chest/ArmR/ForearmR, $Chest/ArmL/ForearmL]


func lab_needs() -> Dictionary:
	return {"boings_from": {"boings_heard": [LabKnobs.SOME]}}


func _ready() -> void:
	_t = randf() * 10.0
	_side = 1.0 if randf() < 0.5 else -1.0
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after his fighter moved)
	scale = Vector3.ONE * randf_range(0.94, 1.07)
	_f = Fighter.over(self)
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)
	if _f != null:
		_f.died.connect(_dies)


func _process(delta: float) -> void:
	pose_now(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off he moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	pose_now(delta)


## Puts all his pieces where they are now.
func pose_now(delta: float) -> void:
	_measure(delta)
	var n := clampi(ceili(delta / STEP), 1, 10)
	for i in n:
		_springs(delta / n)
	_place()


# How fast he goes, whether he's in the air, and what happens as he leaves the floor and comes down on it.
func _measure(delta: float) -> void:
	if delta <= 0.0 or _f == null:
		return
	var at := _f.global_position
	if _was == Vector3.INF or at.distance_squared_to(_was) > 25.0:   # (put somewhere else)
		_was = at
	_vel = _f.global_basis.inverse() * ((at - _was) / delta)
	_was = at
	var up := _f.in_air() and down < 0.5
	if not up:
		_ground = at.y
	if up == _up:
		_shot = _shot or (up and shoot > 0.5)
		return
	_up = up
	if up:
		_shot = false
		_lean_v += Vector2(5.0, _side * 1.5)   # (his spring goes, his head stays behind)
		_nod_v += Vector2(6.0, 0.0)
		_side = -_side
		if _f.flight == null:
			_boings_now(boing, 0.55)
	else:
		var hard := clampf(-_f.velocity.y if _f.velocity.y < -1.0 else 13.0, 5.0, 18.0)
		_high_v = -hard * 0.85
		_lean_v.x -= hard * 0.45
		_nod_v.x -= hard * 0.8
		for i in 2:
			_arms_v[i] += Vector3(1.0, -hard * 0.7, 0.0)
		if _shot:   # (the doorstop)
			_sway_v = Vector2(_side * 4.5, -9.0) * wobbles
			_still_sways = 1.2
			if wobbles > 0.0:
				Sfx.play_def(wobble, at, 1.0, randf_range(0.92, 1.1) / scale.x)


# One step of everything on him that swings.
func _springs(d: float) -> void:
	_t += d
	_still_sways -= d
	_lay = _lay + d if down > 0.5 else 0.0
	var rises := clampf(_vel.y / 12.0, -1.0, 1.0) if _up and _f != null and _f.flight == null else 0.0
	var fast := Vector2(_vel.x, -_vel.z) / 14.0   # (to his right, forwards)
	var hop := _f.mover as HopMover if _f != null else null
	var low := maxf(press, hop.gathers() * 0.75 if hop != null and not _up else 0.0)
	var idle := (1.0 - low) * (0.0 if _up else 1.0)
	# his spring
	var tall := SPRING * (1.0 - 0.64 * low + 0.035 * idle * sin(_t * 5.2)) + (0.10 + 0.14 * maxf(-rises, 0.0) if _up else 0.0)
	_high = maxf(_high + _high_v * d, 0.30)
	_high_v = _pulled(_high, _high_v, tall, bounces_at if press < 0.1 else 3.2, calms if press < 0.1 else 0.7, d)
	var foot := Vector3.ZERO
	if _up:
		foot = Vector3(-fast.x * 0.45 * rises, -0.62 * maxf(rises, 0.0), fast.y * (0.55 * maxf(rises, 0.0) + 0.35 * minf(rises, 0.0)))
	foot = foot.lerp(Vector3(0.0, 0.62, 1.45), shoot)
	_foot += _foot_v * d
	_foot_v = Vector3(_pulled(_foot.x, _foot_v.x, foot.x, 7.0, 0.5, d), _pulled(_foot.y, _foot_v.y, foot.y, 7.0, 0.55, d), _pulled(_foot.z, _foot_v.z, foot.z, 7.0, 0.5, d))
	if not _up and shoot < 0.01:   # (it stands)
		_foot = _foot.lerp(Vector3.ZERO, 1.0 - exp(-40.0 * d))
		_foot_v = Vector3.ZERO
	# the doorstop
	_sway += _sway_v * d
	var loose := 0.07 if _still_sways > 0.0 and not _up else 0.45
	_sway_v = Vector2(_pulled(_sway.x, _sway_v.x, 0.0, 4.6, loose, d), _pulled(_sway.y, _sway_v.y, 0.0, 4.6, loose, d)).limit_length(12.0)
	# his chest, his head
	var lean := Vector2(-0.10 - 0.20 * low + 0.06 * idle * sin(_t * 2.1), 0.05 * idle * sin(_t * 1.3))
	if _up:
		lean = Vector2(-0.34 * fast.y * maxf(rises, 0.0) + 0.16 * maxf(-rises, 0.0) - 0.12, -0.20 * fast.x)
	lean = lean.lerp(Vector2(-1.12, 0.0), shoot)
	lean.x += -0.22 * press + 0.75 * stagger
	_lean += _lean_v * d
	_lean_v = Vector2(_pulled(_lean.x, _lean_v.x, lean.x, 3.6 + 4.0 * shoot, 0.32, d), _pulled(_lean.y, _lean_v.y, lean.y, 3.6, 0.28, d))
	var nod := Vector2(_looks_at() - lean.x * 0.85 + 0.45 * stagger, 0.10 * idle * sin(_t * 1.7) + 0.32 * press * _side)
	_nod += _nod_v * d
	_nod_v = Vector2(_pulled(_nod.x, _nod_v.x, nod.x, 3.1 + 4.0 * shoot, 0.24, d), _pulled(_nod.y, _nod_v.y, nod.y, 2.7, 0.20, d))
	var gape := maxf(maxf(grin, 0.62 * maxf(-rises, 0.0)), 0.16 * maxf(rises, 0.0)) + 0.12 * idle * maxf(sin(_t * 0.9), 0.0)
	_jaw = clampf(_jaw + _jaw_v * d, -0.03, 1.15)
	_jaw_v = _pulled(_jaw, _jaw_v, gape, 7.5, 0.35, d)
	# his arms: they stay down as he goes up, fly up as he comes down
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var arm := Vector3(0.12 + 0.10 * idle * sin(_t * 1.9 + i), 0.26 + 0.05 * idle * sin(_t * 1.5 + i * 2.0), 0.40)
		if _up:
			arm = Vector3(-0.55 * maxf(rises, 0.0) * maxf(fast.y, 0.3) + 0.35 * maxf(-rises, 0.0), 0.22 + 1.75 * maxf(-rises, 0.0), 0.25 + 0.30 * maxf(-rises, 0.0))
		arm = arm.lerp(Vector3(-1.05, 0.75, 1.35), low * (0.45 + 0.55 * press))
		arm = arm.lerp(Vector3(2.62, 0.10 + 0.10 * sin(_t * 30.0 + i * 2.0), 0.12), shoot)
		arm = arm.lerp(Vector3(0.6, 1.5 + 0.3 * sin(_t * 7.0 + i * 1.7), 0.6), maxf(stagger, down))
		var v := _arms_v[i]
		_arms[i] += v * d
		_arms_v[i] = Vector3(_pulled(_arms[i].x, v.x, arm.x, 3.0 + 0.4 * s + 5.0 * shoot, 0.28, d), _pulled(_arms[i].y, v.y, arm.y, 3.2 - 0.3 * s, 0.26, d), _pulled(_arms[i].z, v.z, arm.z, 3.8, 0.35, d))


# A weight on a spring: how fast it goes a moment later, pulled to `to` so that it swings `hz` times a second, and dies away as fast as `slows` says (1: at once).
static func _pulled(at: float, v: float, to: float, hz: float, slows: float, d: float) -> float:
	var w := hz * TAU
	return (v + (to - at) * w * w * d) / (1.0 + 2.0 * slows * w * d)


# How far he looks up or down to see you.
func _looks_at() -> float:
	if _f == null or _f.target == null or not is_instance_valid(_f.target):
		return 0.0
	var to := _f.target.global_position - _f.global_position
	return clampf(atan2(to.y + 1.5 - _high - 0.95, Vector2(to.x, to.z).length() + 0.5), -0.6, 0.5)


func _place() -> void:
	var shakes := press * 0.016
	var waist := Vector3(_sway.x + shakes * sin(_t * 83.0), _high, _sway.y + shakes * sin(_t * 71.0))
	var foot := _foot
	if _up and _f != null:   # (never through the floor he left)
		foot.y = maxf(foot.y, (_ground - _f.global_position.y) / scale.y)
	elif shoot > 0.0:
		foot.y = maxf(foot.y, 0.0)
	var tips := Vector2(-_sway.y, _sway.x) * 1.05
	var body := Basis.from_euler(Vector3(_lean.x + tips.x + 0.02 * press * sin(_t * 97.0), 0.0, _lean.y - tips.y))
	if down > 0.0:   # (on his back, his spring waving in the air)
		var hops := absf(sin(_lay * 7.5)) * 0.55 * exp(-_lay * 2.6)
		waist = waist.lerp(Vector3(0.0, LIES_AT + hops, 0.0), down)
		var over := Basis(Vector3.RIGHT, 1.42 + 0.10 * sin(_t * 6.0) - roll * TAU)
		body = body.slerp(over, down).orthonormalized()
		var way := Vector3(0.22 * sin(_t * 9.0), sin(0.75 + 0.28 * sin(_t * 12.0)), -cos(0.75 + 0.28 * sin(_t * 12.0))).rotated(Vector3.RIGHT, -roll * TAU)
		foot = foot.lerp(waist + way * SPRING * (1.0 + 0.30 * sin(_t * 17.0) * exp(-_lay * 1.2)), down)
	chest.transform = Transform3D(body, waist)
	head.basis = Basis.from_euler(Vector3(_nod.x, 0.0, _nod.y))
	jaw.basis = Basis(Vector3.RIGHT, -0.86 * _jaw)
	for i in 2:
		_bend(i, _arms[i])
	_wind(waist, foot)


func _bend(i: int, arm: Vector3) -> void:
	arms[i].basis = Basis(Vector3.BACK, arm.y * (1.0 if i == 0 else -1.0)) * Basis(Vector3.RIGHT, arm.x)
	forearms[i].basis = Basis(Vector3.RIGHT, arm.z)


# His spring between his waist and his foot, as long as that is; pressed, it turns a little, as springs do.
func _wind(waist: Vector3, foot: Vector3) -> void:
	var up := waist - foot
	var long := maxf(up.length(), 0.16)
	up = up / long if up.length() > 0.01 else Vector3.UP
	var pressed := long < TAKES_LOW
	var mesh := PRESSED if pressed else WHOLE
	if spring.mesh != mesh:
		spring.mesh = mesh
	var x := up.cross(Vector3.BACK)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var wide := clampf(sqrt(SPRING / long), 0.84, 1.16)
	spring.transform = Transform3D(Basis(x, up, x.cross(up)) * Basis(Vector3.UP, (SPRING - long) * 1.5) * Basis.from_scale(Vector3(wide, long / (LOW if pressed else SPRING), wide)), waist)


# A boing, if there's room for it among all of theirs, and you're near enough.
func _boings_now(what: SoundDef, loud: float) -> void:
	rings(what, global_position, loud, randf_range(0.82, 1.25) / scale.x, boings_heard, boings_from)


## The same for any piece of any of them: `most` a second, no further off than `from`.
static func rings(what: SoundDef, at: Vector3, loud: float, pitch: float, most: float, from: float) -> void:
	if what == null or most <= 0.0:
		return
	var now := Fx.now()
	_boings = minf(_boings + maxf(now - _boings_at, 0.0) * most, 3.0)
	_boings_at = now
	var cam := Fx.get_viewport().get_camera_3d()
	if _boings < 1.0 or cam == null or cam.global_position.distance_to(at) > from:
		return
	_boings -= 1.0
	Sfx.play_def(what, at, loud, pitch)


# ---------------------------------------------------------------- dying

# He's dead: from here on he's a dead body, made of his pieces as they are now, and that bounces.
func _dies() -> void:
	set_physics_process(false)
	var hop := _f.mover as HopMover
	var pull := hop.pull() if hop != null and hop.hopping else 0.0
	add_child(JackBounces.new(self, _f, _f.death.speed.y, pull))
	_folds(_f.death.last)


# What flaps bounces badly: cut, he's all one piece, so that he's two after it. A shot or a punch: two, the man and his spring. A blast has all of him.
func _folds(hit: HitInfo) -> void:
	if hit == null or hit.has("explosive"):
		return
	var all: Array[MeshInstance3D] = [chest, head, jaw, spring, arms[0], arms[1], forearms[0], forearms[1]]
	for i in 2:
		if hit.cut != null:   # (where the blade really goes through him: DeadBody.killed_by)
			_on_one_side(i, BodyCutter.through(all, hit.cut.plane))
		else:   # (his arms nearer to him: he turns over better)
			_bend(i, Vector3(clampf(_arms[i].x, -0.4, 0.9), minf(_arms[i].y, 0.55), maxf(_arms[i].z, 0.7)))
	for m: MeshInstance3D in [head, arms[0], arms[1]] + ([spring] if hit.cut != null else []):
		(m.get_node("Part/CollisionShape3D") as CollisionShape3D).shape = null


# An arm to where all of it is on one side of the cut: else his hand would hang in the air beside his other half.
func _on_one_side(i: int, cut: Plane) -> void:
	var best := _arms[i]
	var most := -INF
	for way: Vector3 in [_arms[i]] + HOLDS:
		_bend(i, way)
		var side := signf(cut.distance_to(arms[i].global_position))
		var tip := forearms[i].global_transform * Vector3(0.0, forearms[i].mesh.get_aabb().position.y, 0.0)
		var clear := minf(cut.distance_to(forearms[i].global_position) * side, cut.distance_to(tip) * side)
		if clear > most:
			best = way
			most = clear
		if clear > 0.15:
			break
	_bend(i, best)
