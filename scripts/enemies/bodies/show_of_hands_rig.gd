@tool
class_name ShowOfHandsRig
extends Node3D
## The body of the SHOW OF HANDS: hundreds of cut-off hands that hold on to each other and make one giant hand. The giant hand is a palm and five fingers of three
## bones each, that nobody sees; every small hand has a place on them (HandPlaces) and flies to it, a little late. How many are left goes with its health: fewer,
## and the giant hand is smaller. Your hits land where its bones are. Hands that let go: FallenHands.

@export_group("Pose")
## Its fingers stretched and shut, flat: it's about to hit, or hits.
@export_range(0.0, 1.0) var flat := 0.0
## All the small hands turned the same way, toward its fingertips.
@export_range(0.0, 1.0) var turn := 0.0
## How far it leans toward you, in degrees: 0 = it stands up, its palm to you; 90 = it lies flat in the air, its palm down; below 0 = it leans back.
@export_range(-90.0, 180.0) var lean := 24.0
## They let go of each other: a cloud of hands.
@export_range(0.0, 1.0) var apart := 0.0
## It closes a little and shakes: it was hit.
@export_range(0.0, 1.0) var shiver := 0.0
@export_group("The hands")
## The kinds of hands it's made of. (Which kind is where is in Places.)
@export var kinds: Array[Mesh] = []
## What each of those kinds is made of, in the same order.
@export var skins: Array[Material] = []
## Where each hand holds on.
@export var places: HandPlaces
## How many hands it's made of with all its health. More = thicker, and you cut off more with every hit.
@export_range(10, 300) var most := 300
## How many are left just before it dies.
@export_range(5, 300) var fewest := 36
## How big it is with only those left: 0.4 = four tenths of its full size (8 m).
@export_range(0.1, 1.0, 0.05) var smallest := 0.42
## How many of them don't hold on but fly along behind it, and catch up again (0.07 = 7 in 100).
@export_range(0.0, 0.5, 0.01) var loose := 0.07
## How far a hand is left behind when it goes fast, metres. More = it smears out in its flight; 0 = stiff.
@export_range(0.0, 3.0, 0.05) var smears := 0.9
@export_group("Waiting")
## How fast its fingers drum in the air.
@export_range(0.0, 20.0, 0.1) var drum_speed := 5.2
## How far they lift for it, degrees.
@export_range(0.0, 60.0, 1.0) var drum_high := 26.0
## It points at you about this often, seconds between two times (not while you come close to it). 0 = never.
@export_range(0.0, 60.0, 0.5) var points_every := 5.0
## How long it points, seconds.
@export_range(0.1, 10.0, 0.1) var points_for := 1.7
@export_group("Its blows")
## With only its last hands left its blow hurts and throws you this much of what it does at full size (0.5 = half).
@export_range(0.0, 1.0, 0.05) var weakest := 0.5
## In the air, its swat throws you down this fast, metres per second.
@export_range(0.0, 60.0, 1.0) var throws_down := 14.0
## What you hear when it comes down flat on the floor.
@export var thud: SoundDef
## How hard your view shakes when it comes down on the floor near you. 0 = not at all.
@export_range(0.0, 2.0, 0.05) var thud_shake := 0.5
@export_group("Hands that let go")
## How fast they fly off a hit, metres per second.
@export_range(0.0, 60.0, 0.5) var flies_off := 9.0
## How far they fly at most, metres.
@export_range(5.0, 300.0, 1.0) var farthest := 60.0
## How long they fly at most, seconds.
@export_range(0.5, 30.0, 0.5) var longest := 6.0
## How long they lie on the floor before they sink away, seconds.
@export_range(1.0, 120.0, 1.0) var lies_for := 20.0
## How hard you kick them about, running through them. 0 = not at all.
@export_range(0.0, 5.0, 0.1) var kick := 1.0
## How many go on twitching on the floor for a while (0.15 = 15 in 100).
@export_range(0.0, 1.0, 0.01) var twitching := 0.15
## How long those twitch, seconds.
@export_range(0.0, 60.0, 0.5) var twitches_for := 7.0
## Dead: this many of its last hands are bodies you can go on hitting. The others only fall. More = more to compute.
@export_range(1, 60) var bodies := 30

# The giant hand at full size (as tools/bodies/show_of_hands.js has it): where each finger begins, how long its bones are, how it's turned (degrees). The last = the thumb.
const JOINTS: Array[Vector3] = [Vector3(-1.32, 0, -1.90), Vector3(-0.44, 0.06, -2.05), Vector3(0.44, 0.05, -2.00), Vector3(1.28, -0.04, -1.70), Vector3(-1.25, -0.12, 0.35)]
const LONGS: Array[Vector2] = [Vector2(1.60, 1.15), Vector2(1.80, 1.30), Vector2(1.68, 1.20), Vector2(1.28, 0.92), Vector2(1.45, 1.20)]
const YAWS: Array[float] = [-10.0, -2.0, 6.0, 15.0, -42.0]
const BONES := 16
# How each finger is bent (degrees, its three joints): hanging there, flat, pointing, clenched.
const OPEN: Array[Vector3] = [Vector3(10, 22, 18), Vector3(6, 24, 20), Vector3(8, 25, 20), Vector3(12, 26, 20), Vector3(6, 14, 14)]
const FLAT: Array[Vector3] = [Vector3(-3, 2, 0), Vector3(-4, 2, 0), Vector3(-4, 2, 0), Vector3(-3, 2, 0), Vector3(-2, 4, 2)]
const POINT: Array[Vector3] = [Vector3(-2, 4, 3), Vector3(62, 88, 52), Vector3(66, 90, 54), Vector3(70, 88, 52), Vector3(34, 38, 26)]
const CLENCH: Array[Vector3] = [Vector3(45, 60, 40), Vector3(48, 62, 42), Vector3(50, 62, 42), Vector3(50, 60, 40), Vector3(26, 30, 22)]
const LATE: Array[float] = [70.0, 26.0, 15.0]        # how fast the three crowds of hands follow the bones: some at once, some late (a second)
const LAG: Array[float] = [0.0, 0.010, 0.020]        # ...and this many seconds behind its flight
const WRIST := 2.3                                   # so far from its palm's middle is where it's cut off (metres)
const MIDDLE := 0.5                                  # its palm's middle is this high over its fighter's feet (metres)
const COMES := 0.75                                  # nearer than this much of how far it hangs from you, you're coming for it
const CLOUD := 1.05                                  # knocked apart it's this much wider
const HAND := Vector3(0.34, 0.15, 0.66)              # a small hand as a dead body: its box, round here:
const HAND_AT := Vector3(-0.02, -0.02, -0.10)

var big := 1.0                 ## how big it is now, 1 = full size
var _f: Fighter
var _mover: ShowOfHandsMover
var _t := 0.0
var _n := 0                    # how many hands are left
var _many: Array[MultiMesh] = []
var _shown: Array[MultiMeshInstance3D] = []
var _own: Array[MultiMesh] = []             # by place: the crowd its hand is drawn with...
var _nth := PackedInt32Array()              # ...and which one of that it is
var _slot := PackedInt32Array()             # by place: which bone it's on, and in which crowd (LATE)
var _rest: Array[Transform3D] = []          # by place: where it holds on
var _level: Array[Transform3D] = []         # ...and turned the same way as all
var _along := PackedFloat32Array()          # how near to its fingertips, 0..1
var _tone := PackedFloat32Array()
var _quick := PackedFloat32Array()          # how fast this one flies to its place
var _astray := PackedVector3Array()         # where it drifts off to when they let go
var _at := PackedVector3Array()             # where it is (round the palm's middle)
var _grip := PackedFloat32Array()           # 0 = only just flying there, 1 = it holds on
var _now: Array[Transform3D] = []           # its bones
var _late: Array[Transform3D] = []          # ...as each crowd has them
var _palm := Quaternion.IDENTITY
var _toward := Vector3.BACK                 # the way to you, flat
var _whip := Vector2.ZERO                   # how far its fingers bend by its own swing (degrees), and how fast that changes
var _leant := 0.0
var _points := 0.0
var _points_in := 3.0
var _apart := 0.0
var _shaded := -1.0                         # what of that the hands' drawing knows
var _swirl := 0.0
var _speed := Vector3.ZERO
var _behind := Vector3.ZERO                 # where the loose ones fly round
var _stood := Vector3.INF
var _swap_in := 0.0
var _drawn_big := -1.0
var _dead := false
var _fallen: FallenHands
var _over := Color(0, 0, 0, 0)
var _burns := 0.0

@onready var skin: MeshInstance3D = $Skin   # nothing to see: what lights up the whole body is put on this (FighterFeel), and handed on to the hands
@onready var blow: HitShape = $Palm
@onready var body_palm: BodyPart = $Hand
@onready var body_fingers: Array[BodyPart] = [$Finger1, $Finger2, $Finger3, $Finger4, $Thumb1]
@onready var body_tips: Array[BodyPart] = [$Tip1, $Tip2, $Tip3, $Tip4, $Thumb2]


## A crowd of one kind of hand, `most_` at most.
static func flock(on: Node3D, mesh: Mesh, made_of: Material, most_: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = most_
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = m
	shown.material_override = made_of
	shown.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0) if on is FallenHands else AABB(Vector3.ONE * -11.0, Vector3.ONE * 22.0)
	on.add_child(shown, false, Node.INTERNAL_MODE_BACK)
	return m


## (The Lab) What only does something with another setting on.
func lab_needs() -> Dictionary:
	return {"points_for": {"points_every": [LabKnobs.SOME]}, "twitches_for": {"twitching": [LabKnobs.SOME]}}


func _ready() -> void:
	if places == null or kinds.is_empty():
		return
	top_level = true
	_t = randf() * 10.0
	_build()
	set_physics_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	if _f == null:
		return
	_mover = _f.get_node_or_null("Mover") as ShowOfHandsMover
	if _mover != null:
		_mover.slapped.connect(_on_slapped)
	_f.struck.connect(_on_struck)
	_f.died.connect(_fall_dead)
	_ready_with_health.call_deferred()


func _ready_with_health() -> void:
	if _f.health != null:
		_f.health.damaged.connect(_on_hurt)


func _build() -> void:
	for c in get_children(true):
		if c is MultiMeshInstance3D:
			c.free()
	_many.clear()
	_shown.clear()
	for k in kinds.size():
		_many.append(flock(self, kinds[k], skins[k], places.kind.count(k)))
	for c in get_children(true):
		if c is MultiMeshInstance3D:
			_shown.append(c)
	var all := places.bone.size()
	var had := PackedInt32Array()
	had.resize(kinds.size())
	_now.resize(BONES)
	_late.resize(BONES * LATE.size())
	_own.clear()
	_rest.clear()
	_level.clear()
	for a: Variant in [_nth, _slot, _along, _tone, _quick, _astray, _at, _grip]:
		a.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in all:
		var k := places.kind[i]
		_own.append(_many[k])
		_nth.append(had[k])
		had[k] += 1
		_slot.append(places.bone[i] + BONES * (rng.randi() % LATE.size()))
		var out := places.out[i]
		var back := -places.ahead[i]
		_rest.append(Transform3D(Basis(out.cross(back), out, back), places.at[i]))
		var straight := (Vector3.BACK - out * out.z)
		straight = straight.normalized() if straight.length() > 0.2 else back
		_level.append(Transform3D(Basis(out.cross(straight), out, straight), places.at[i]))
		_along.append(clampf(inverse_lerp(2.4, -1.8, places.at[i].z) * 0.45 if places.bone[i] == 0 else 0.45 + 0.18 * ((places.bone[i] - 1) % 3 + 1), 0.0, 1.0))
		_tone.append(rng.randf_range(-0.12, 0.06) - (0.22 if places.bone[i] > 0 and absf(places.at[i].z) < 0.32 else 0.0))   # (its joints are darker: you see where they bend)
		_quick.append(rng.randf_range(0.30, 0.62))
		_astray.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).limit_length(2.0) * 0.8)
		_at.append(Vector3.ZERO)
		_grip.append(1.0)
		_own[i].set_instance_custom_data(_nth[i], Color(rng.randf(), 1.0, _tone[i], 0.0))
	_n = -1
	_have(clampi(most, 1, all))
	big = _size_for(_n)
	_resize()
	_set_bones(0.0)
	_late_bones(1.0)
	for i in all:
		_at[i] = (_late[_slot[i]] * _rest[i]).origin
	_place(1.0)
	for m in _many:
		m.reset_instances_physics_interpolation()


# ---------------------------------------------------------------- how many are left

func _hands_for(health_share: float) -> int:
	var top := mini(most, places.bone.size())
	return clampi(roundi(lerpf(mini(fewest, top), top, health_share)), 1, top)


func _size_for(count: int) -> float:
	var top := mini(most, places.bone.size())
	var least := sqrt(float(mini(fewest, top)) / top)
	return lerpf(smallest, 1.0, clampf(inverse_lerp(minf(least, 0.999), 1.0, sqrt(float(count) / top)), 0.0, 1.0))


## How strong it is now: 1 with all its hands, 0 with only the last ones.
func strength() -> float:
	return clampf(inverse_lerp(minf(smallest, 0.999), 1.0, big), 0.0, 1.0)


func _have(count: int) -> void:
	if count == _n:
		return
	_n = count
	var shown := PackedInt32Array()
	shown.resize(_many.size())
	for i in _n:
		shown[places.kind[i]] += 1
	for k in _many.size():
		_many[k].visible_instance_count = shown[k]


# Hands go with its health: the ones round where you hit it let go, and others fly there to close the hole.
func _on_hurt(_amount: float, at: Vector3, _crit: bool) -> void:
	if _dead or _f.health.health <= 0.0:
		return
	var left := _hands_for(_f.health.health / maxf(_f.health.max_health, 0.001))
	if left >= _n:
		return
	var from := at - global_position
	var near: Array[Vector2] = []   # [how far, which]
	for i in _n:
		near.append(Vector2(_at[i].distance_squared_to(from), i))
	near.sort()
	var gone := PackedByteArray()
	gone.resize(_n)
	var fast := (_f.death.hit_way.normalized() + Vector3.UP * 0.4) * flies_off
	for k in _n - left:
		var i := int(near[k].y)
		gone[i] = 1
		_let_go(i, fast + (_at[i] - from).normalized() * flies_off * randf_range(0.2, 0.7) + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * flies_off * 0.25)
	for k in range(_n - left, mini((_n - left) * 3, _n)):   # (the ones beside them are thrown about, but hold on)
		var i := int(near[k].y)
		_at[i] += (_at[i] - from).normalized() * randf_range(0.2, 0.7) + fast * 0.03
		_grip[i] = minf(_grip[i], 0.25)
	var last := _n - 1
	for i in left:
		if gone[i] == 0:
			continue
		while gone[last] == 1:
			last -= 1
		_at[i] = _at[last]
		_grip[i] = 0.06
		_own[i].reset_instance_physics_interpolation.call_deferred(_nth[i])
		last -= 1
	_have(left)
	Fx.bleed(at, _f.death.hit_way + Vector3.UP * 0.4, 16, 8.0, _f.feel.kill_look().body.blood_color, 0.5)


# What a hand that lets go keeps of how fast all of it flew: they rain down, they don't fly on.
func _carried(speed: Vector3) -> Vector3:
	return Vector3(speed.x, minf(speed.y, 0.0), speed.z).limit_length(20.0) * 0.5


# This hand falls off, that fast (on top of how fast it flies now).
func _let_go(i: int, fast: Vector3) -> void:
	if not is_instance_valid(_fallen):
		_fallen = FallenHands.make(kinds, skins)
	_fallen.lies_for = lies_for
	_fallen.farthest = farthest
	_fallen.longest = longest
	_fallen.kick = kick
	_fallen.twitching = twitching
	_fallen.twitches_for = twitches_for
	_fallen.throw(places.kind[i], Transform3D((_late[_slot[i]].basis * _rest[i].basis), global_position + _at[i]), _carried(_speed) + fast, _tone[i])


# ---------------------------------------------------------------- every step

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		if _own.is_empty():
			return
		global_transform = Transform3D(Basis(), (get_parent() as Node3D).global_position + Vector3.UP * MIDDLE)
		_step(delta)
		return
	if _f == null or _dead or _f.feel == null:
		return
	var red := _f.feel.painted_red()
	var over := _f.feel.painted()
	if red == _burns and over == _over:
		return
	_burns = red
	_over = over
	for s in _shown:
		s.set_instance_shader_parameter(&"burn", red)
		s.set_instance_shader_parameter(&"over", over)


func _physics_process(delta: float) -> void:
	if _own.is_empty():
		return
	if _dead:
		_unhook()
		return
	if _f == null:
		global_transform = Transform3D(Basis(), (get_parent() as Node3D).global_position + Vector3.UP * MIDDLE)
		_step(delta)
		return
	var here := _f.global_position + Vector3.UP * MIDDLE * _f.size
	if _stood == Vector3.INF or here.distance_to(_stood) > 12.0:   # (put somewhere else)
		global_transform = Transform3D(Basis(), here)
		reset_physics_interpolation()
		_behind = Vector3.ZERO
	else:
		_behind -= here - _stood
	_stood = here
	global_transform = Transform3D(Basis(), here)
	delta = _f.body.step(delta)
	if delta > 0.0:
		_step(delta)


func _step(delta: float) -> void:
	_t += delta
	_speed = _speed.lerp(_f.velocity if _f != null else Vector3.ZERO, 1.0 - exp(-30.0 * delta))
	if _f != null and _f.health != null and not _f.health.is_dead:
		_have(_hands_for(_f.health.health / maxf(_f.health.max_health, 0.001)))   # (your hits took theirs off already: this is for one that's healed, or set up anew in the Lab)
	var want := _size_for(_n) * (_f.size if _f != null else 1.0)
	big = lerpf(big, want, 1.0 - exp(-7.0 * delta)) if absf(big - want) > 0.002 else want
	_resize()
	if _mover != null:
		_mover.big = big
		_mover.points = _points
		_mover.stands_on = maxf(-(_palm * Vector3.BACK).y * WRIST * big, 0.0)
	_apart = maxf(apart, move_toward(_apart, apart, delta * 2.2))
	if not is_equal_approx(_apart, _shaded):
		_shaded = _apart
		for s in _shown:
			s.set_instance_shader_parameter(&"held", 1.0 - _apart)
	_swirl = _swirl + delta * 2.4 if _apart > 0.0 else 0.0
	_points_at_you(delta)
	_set_bones(delta)
	_late_bones(delta)
	_place(delta)
	_put_parts()


# The places lie nearer together on a smaller hand (the small hands stay as big as they are).
func _resize() -> void:
	if big == _drawn_big:
		return
	_drawn_big = big
	for i in _rest.size():
		var p := places.at[i] * big
		_rest[i].origin = p
		_level[i].origin = p


# You're nearer than it hangs from you: you came for it. (Then it doesn't point: it hangs higher for that, out of reach of your sword.)
func _you_come() -> bool:
	var to := _f.target.global_position - _f.global_position if _f.target != null and is_instance_valid(_f.target) else Vector3.ZERO
	return _mover != null and Vector2(to.x, to.z).length() < _mover.stand_off * COMES


# While it waits, now and then one finger at you.
func _points_at_you(delta: float) -> void:
	var waits := _f != null and _f.fighting() and _f.move == null and not _f.is_down() and points_every > 0.0 and not _you_come()
	_points_in -= delta
	if _points_in < -points_for or (not waits and _points_in < 0.0):
		_points_in = points_every * randf_range(0.6, 1.4)
	_points = move_toward(_points, 1.0 if waits and _points_in < 0.0 else 0.0, delta * (3.0 if waits else 8.0))


# ---------------------------------------------------------------- the giant hand's bones

# How its palm is turned: its fingers' way, and its palm's.
func _faces() -> Basis:
	var to := Vector3.BACK if _f == null else -_f.global_basis.z
	if _f != null and _f.target != null and is_instance_valid(_f.target):
		to = _f.target.global_position + Vector3.UP * 0.9 - global_position
	if Vector2(to.x, to.z).length() > 0.3:   # (right over you: as it was)
		_toward = Vector3(to.x, 0.0, to.z).normalized()
	var way := _toward
	var roll := 0.0
	if _f != null and _f.move != null and _mover != null:
		way = _mover.blow_way
		roll = _mover.roll * flat
	var a := deg_to_rad(lean + (sin(_t * 0.9) * 5.0 if flat < 0.5 else 0.0))
	var looks := way * cos(a) - Vector3.UP * sin(a)
	var fingers := Vector3.UP * cos(a) + way * sin(a)
	var b := Basis(looks.cross(fingers), -looks, -fingers)
	if absf(roll) > 0.001:
		b = Basis(way, roll) * b
	if _points > 0.0:
		var at := to.normalized()
		var down := Vector3.DOWN - at * at.dot(Vector3.DOWN)
		if down.length() > 0.1:
			down = down.normalized()
			b = Basis(Quaternion(b.orthonormalized()).slerp(Quaternion(Basis(down.cross(at), -down, -at)), smoothstep(0.0, 1.0, _points)))
	return b.orthonormalized()


func _set_bones(delta: float) -> void:
	var struck := _f != null and _f.stage == Fighter.Stage.STRIKE
	var rate := 60.0 if struck else lerpf(7.0, 20.0, flat)
	_palm = _palm.slerp(Quaternion(_faces()), 1.0 - exp(-rate * delta)) if delta > 0.0 else Quaternion(_faces())
	# what swings bends: its fingers lag behind its palm, then snap after it
	if delta > 0.0:
		var turns := (lean - _leant) / delta
		_whip.y += ((clampf(-turns * 0.030, -30.0, 24.0) - _whip.x) * 420.0 - _whip.y * 20.0) * delta
		_whip.x += _whip.y * delta
	_leant = lean
	var palm := Transform3D(Basis(_palm), Vector3.ZERO)
	_now[0] = palm
	var points := smoothstep(0.0, 1.0, _points) * (1.0 - flat)
	var drums := (1.0 - flat) * (1.0 - points) * (1.0 - _apart)
	for i in 5:
		var beat := maxf(sin(_t * drum_speed + i * 0.85), 0.0)
		var bends := OPEN[i].lerp(POINT[i], points).lerp(FLAT[i], flat).lerp(CLENCH[i], shiver * 0.6)
		if i < 4:
			bends += Vector3(-drum_high * beat, 12.0 * beat, 8.0 * beat) * drums
		else:
			bends += Vector3(sin(_t * 1.3) * 6.0, 0, 0) * drums
		bends += Vector3.ONE * _whip.x * (1.0 if i < 4 else 0.4)
		var yaw := YAWS[i] * (lerpf(1.0, 0.25, maxf(flat, points)) if i < 4 else lerpf(1.0, 0.5, maxf(flat * 0.7, points)))
		var bone := palm * Transform3D(Basis(Vector3.UP, -deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -deg_to_rad(bends.x)), JOINTS[i] * big)
		var b := 1 + i * 3
		_now[b] = bone
		bone = bone * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(bends.y)), Vector3(0, 0, -LONGS[i].x * big))
		_now[b + 1] = bone
		_now[b + 2] = bone * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(bends.z)), Vector3(0, 0, -LONGS[i].y * big))


# Each crowd of hands has the bones as they were a moment ago.
func _late_bones(delta: float) -> void:
	var stretch := smears / maxf(LAG[2] * 55.0, 0.01)
	for c in LATE.size():
		var k := 1.0 - exp(-LATE[c] * delta)
		var left := _speed * LAG[c] * stretch
		for b in BONES:
			var i := c * BONES + b
			var t := _late[i].interpolate_with(_now[b], k)
			t.origin = _now[b].origin - left if c == 0 else _late[i].origin.lerp(_now[b].origin - left, k)
			_late[i] = t


# ---------------------------------------------------------------- the small hands

func _place(delta: float) -> void:
	var held := _n - roundi(_n * loose) if delta < 1.0 else _n
	var regain := delta * 1.9
	var turning := clampf(turn * 1.6, 0.0, 1.6)
	if _apart <= 0.0 and (turning <= 0.0 or turning >= 1.6):   # (as good as always: nothing but fly to its place)
		var where := _rest if turning <= 0.0 else _level
		for i in held:
			var t := _late[_slot[i]] * where[i]
			var g := _grip[i]
			if g < 1.0:
				g = minf(g + regain, 1.0)
				_grip[i] = g
			var p := _at[i].lerp(t.origin, _quick[i] * g * g)
			_at[i] = p
			t.origin = p
			_own[i].set_instance_transform(_nth[i], t)
	else:
		var round_ := Basis(Vector3.UP, _swirl * _apart * 0.8).scaled(Vector3.ONE * (1.0 + CLOUD * 0.5 * _apart))
		var tumble := Basis(Vector3(0.6, 0.7, 0.39).normalized(), _swirl * _apart * 1.7)
		var tumble_back := tumble.inverse()
		for i in held:
			var t := _late[_slot[i]] * (_rest[i] if turning <= 0.0 else _rest[i].interpolate_with(_level[i], clampf(turning - _along[i] * 0.6, 0.0, 1.0)))
			if _apart > 0.0:
				var off := _astray[i]
				t.origin = round_ * t.origin + off.rotated(Vector3.UP, _swirl * (1.0 + _quick[i])) * CLOUD * _apart
				t.basis = (tumble if i % 2 == 0 else tumble_back) * t.basis
			_grip[i] = minf(_grip[i] + regain, 1.0) if _apart <= 0.0 else 0.35
			var p := _at[i].lerp(t.origin, _quick[i] * _grip[i])
			_at[i] = p
			t.origin = p
			_own[i].set_instance_transform(_nth[i], t)
	_fly_loose(held, delta)


# The ones that don't hold on: they fly after it like birds, round where it was a moment ago.
func _fly_loose(from: int, delta: float) -> void:
	_behind = _behind.lerp(-_palm_way() * 1.2 * big, 1.0 - exp(-3.5 * delta)).limit_length(9.0)
	for i in range(from, _n):
		var a := _t * (1.5 + _quick[i] * 2.0) + i * 2.4
		var wide := (2.6 + 1.6 * sin(i * 1.7)) * lerpf(0.5, 1.0, big)
		var goal := _behind + Vector3(cos(a) * wide, sin(a * 1.31 + i) * wide * 0.7, sin(a) * wide)
		var step := (goal - _at[i]) * (1.0 - exp(-4.0 * delta))
		var p := _at[i] + step
		_at[i] = p
		var way := (step / maxf(delta, 0.001) + _speed * 0.5 + Vector3(0.01, 0, 0))
		_own[i].set_instance_transform(_nth[i], Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT), p))
	_swap_in -= delta
	if _swap_in <= 0.0 and from < _n and from > 0:   # (one of them catches up and holds on, another lets go: of the same kind, so nobody sees them change)
		_swap_in = randf_range(0.15, 0.5)
		var i := randi_range(from, _n - 1)
		for k in 12:
			var j := randi() % from
			if places.kind[j] == places.kind[i]:
				var p := _at[i]
				_at[i] = _at[j]
				_at[j] = p
				_grip[j] = 0.1
				_own[i].reset_instance_physics_interpolation(_nth[i])
				_own[j].reset_instance_physics_interpolation(_nth[j])
				break


# The way its palm looks.
func _palm_way() -> Vector3:
	return _palm * Vector3.DOWN


# ---------------------------------------------------------------- what you hit, and what hits you

# Where its bones are, there your hits land. Knocked apart, each finger is a clump of the cloud.
func _put_parts() -> void:
	var fat := 1.0 + 0.45 * _apart
	var round_ := Basis(Vector3.UP, _swirl * _apart * 0.8).scaled(Vector3.ONE * (1.0 + CLOUD * 0.5 * _apart))
	_put(body_palm, _late[BONES], round_, fat)
	for i in 5:
		_put(body_fingers[i], _late[BONES + 1 + i * 3], round_, fat)
		_put(body_tips[i], _late[BONES + 2 + i * 3], round_, fat)
	blow.transform = Transform3D(_now[0].basis.scaled(Vector3.ONE * big), _now[0].origin)


func _put(part: Node3D, t: Transform3D, round_: Basis, fat: float) -> void:
	part.transform = Transform3D(t.basis.scaled(Vector3.ONE * big * fat), round_ * t.origin)


# Its blow is landing on you: smaller, it does less; and it throws you the way it goes, down out of the air.
func _on_struck(h: HitInfo) -> void:
	var k := lerpf(weakest, 1.0, strength())
	h.amount *= k
	h.push *= k
	if _mover == null or _f.move == null:
		return
	if _f.move.id == &"swat":
		h.from_dir = _mover.blow_way
		var you := _f.target as Player
		if you != null and not you.is_on_floor():
			h.lift = -throws_down * k


func _on_slapped() -> void:
	Sfx.play_def(thud, global_position)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		Fx.shake(thud_shake * big * clampf(1.0 - cam.global_position.distance_to(global_position) / 22.0, 0.0, 1.0))
	for i in _n:   # (they're thrown up a little, and grab hold again)
		_at[i] += Vector3(randfn(0, 0.12), randf_range(0.0, 0.7), randfn(0, 0.12)) * big
		_grip[i] = 0.35


# ---------------------------------------------------------------- dead

# All of them let go at once. Some become the dead body you can go on hitting (DeadBody: every hand a piece), the rest only fall.
func _fall_dead() -> void:
	_dead = true
	for s in _shown:
		s.visible = false
	var stay := mini(bodies, _n)
	for i in _n:
		@warning_ignore("integer_division")
		if i * stay / _n == (i + 1) * stay / _n:
			_let_go(i, Vector3(randfn(0, 1), randf_range(-1, 2), randfn(0, 1)) * flies_off * 0.3)
			continue
		var m := MeshInstance3D.new()
		m.name = "One%d" % i
		m.mesh = kinds[places.kind[i]]
		m.material_override = skins[places.kind[i]]
		var part := BodyPart.new()
		part.shootable = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = HAND
		shape.shape = box
		shape.position = HAND_AT
		part.add_child(shape)
		m.add_child(part)
		add_child(m)
		m.transform = Transform3D(_late[_slot[i]].basis * _rest[i].basis, _at[i])


# Its dead body is there: nothing holds those hands together any more, and a few still twitch.
func _unhook() -> void:
	var went := _f.death._speed   # (what the pieces were given)
	for b in DeadBodies.all:
		if b.was_alive != _f.get_instance_id():
			continue
		for p in b.pieces:
			if p.joint != null and is_instance_valid(p.joint):
				p.joint.node_a = NodePath()
				p.joint.node_b = NodePath()
				p.joint.queue_free()
			p.joint = null
			p.on = null
			var away := p.middle() - global_position
			b.push(p, _carried(went) - went + away.normalized() * randf_range(0.5, 3.0) + Vector3.UP * randf_range(0.0, 1.5), Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 4.0)
			if randf() < twitching and not p.skins.is_empty():
				var s := p.skins[0]
				s.set_instance_shader_parameter(&"alive", 1.0)
				var tw := s.create_tween()
				tw.tween_interval(twitches_for * randf_range(0.5, 1.5))
				tw.tween_callback(s.set_instance_shader_parameter.bind(&"alive", 0.0))
		set_physics_process(false)
		return
