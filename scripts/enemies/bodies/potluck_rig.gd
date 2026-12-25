@tool
class_name PotluckRig
extends Node3D
## Potluck's body: a sack, and an arm with a knife in it. The sack's skin is fat, thin or flat (the shapes of its mesh); what's in it kicks at the cloth, throws it
## about, and falls out of it as you hit it, one thing for every sixth of its health, and with each it gets thinner. Its shader pushes the cloth in and out
## (assets/shaders/comic/drawn_sack.gdshader), this says where.

@export_group("Pose")
## It sucks itself in, stands up tall and leans back from you, about to stab: 0 = not, 1 = as far as it goes.
@export_range(0.0, 1.0) var coil := 0.0
## The knife pushes at the cloth from inside, toward you: 0 = not, 1 = as far as the cloth goes.
@export_range(0.0, 1.0) var stretch := 0.0
## How far the arm is out: 1 = all of it.
@export_range(0.0, 1.0) var stab := 0.0
## Knocked back for a moment (shocked or rattled in the middle of its wind-up).
@export_range(0.0, 1.0) var stagger := 0.0
## How much is in it, in the editor: 1 = full, 0 = nearly empty. In a fight its health says it.
@export_range(0.0, 1.0) var full := 1.0

@export_group("Your hits on it")
## How deep a hit of yours pushes the cloth in, metres (a hard one half as deep again). More = like punching dough, 0 = it doesn't give.
@export_range(0.0, 1.0, 0.01) var dents := 0.44
## How far a hit makes it swing away. 1 = as it is, 2 = twice as far, 0 = it stands like a post.
@export_range(0.0, 3.0, 0.05) var swings := 1.0
## Scraps of cloth that fly off with every hit of yours. (A rifle bullet: now and then one.) 0 = none.
@export_range(0, 12) var tatters := 2

@export_group("What falls out")
## How fast it flies out, metres per second. More = it's flung across the room, less = it drops at its feet.
@export_range(0.0, 40.0, 0.5) var flung := 9.5
## Seconds it lies there before it sinks away. More = more of a mess.
@export_range(0.0, 120.0, 1.0) var lies_for := 25.0
## So many of each kind lie about at most, of all of them together (scraps of cloth: three times as many): one more, and the oldest sinks away. More = a bigger mess.
@export_range(1, 200) var most_of_each := 40
## It flies this far at most, metres: then it's gone. (Thrown off the map.)
@export_range(5.0, 300.0, 1.0) var farthest := 60.0
## ...and this many seconds at most. Less = what falls from high up is gone before it lands.
@export_range(0.5, 20.0, 0.5) var longest := 6.0
## How hard you kick it when you run through it. 0 = you don't.
@export_range(0.0, 3.0, 0.05) var kicked := 1.0
## Your blade, your fist, your shots, a slam and an explosion send it flying again. Off = they do nothing to it.
@export var hit_again := true
## So often the arm with the knife still jerks on the floor after everything else is out. 0 = it lies still.
@export_range(0, 20) var arm_jerks := 5

@export_group("Kicking")
## About how often something presses at the cloth from inside, seconds between two: a hand, a face. Less = it never stops, 0 = never.
@export_range(0.0, 10.0, 0.05) var kicks_every := 1.1
## How far it presses out. 1 = as it is, 2 = twice as far.
@export_range(0.0, 3.0, 0.05) var kicks_far := 1.0

@export_group("Empty")
## So many scraps of cloth fly when the empty sack goes to pieces. 0 = none.
@export_range(0, 24) var scraps := 9

@export_group("Sounds")
## Your hit lands on it.
@export var thumps: SoundDef
## Something falls out.
@export var spills: SoundDef
## It is thrown to one side.
@export var lurches: SoundDef
## The knife comes through the cloth.
@export var rips: SoundDef
## Something soft hits the floor.
@export var slaps: SoundDef
## Something hard hits the floor.
@export var clacks: SoundDef
## The empty sack falls flat.
@export var flops: SoundDef

const LIES := 1.50           # knocked over it lies on its side: tipped this far (radians)
const LEANS := 0.95          # it never topples further than this while it's on its feet (radians)
const BESIDE := 1.15         # knocked over it falls this far off the way you hit it (radians): so you see it lie there, not its bottom
const KICKS_DOWN := 0.30     # lying there it kicks this much more often: 0.3 = three times as often
const THINGS := 6            # so many things are in it, the arm not counted
const BLADE_LIES := 0.65     # the blade is turned this far onto its side (radians): so you see how broad it is from in front, too
const SPIN := 0.7            # it turns up to this much (radians) with every lurch
const BALL := {"fat": Vector2(0.96, 2.06), "thin": Vector2(0.44, 1.40)}     # where your hits land: how wide, how high (metres)
const STANDS := {"fat": 0.80, "thin": 0.45}                                 # what bumps into walls: how wide
const PRESSES: Array[float] = [0.17, 0.22, 0.17]                            # a hand, a face, another hand: how far each presses out (metres)


## A number that swings after another one: how far off it is, and how fast that changes.
class Loose:
	var at := Vector3.ZERO
	var goes := Vector3.ZERO
	var pull: float
	var slows: float

	func _init(pull_: float, slows_: float) -> void:
		pull = pull_
		slows = slows_

	func step(to: Vector3, delta: float) -> Vector3:
		goes += ((to - at) * pull - goes * slows) * delta
		at += goes * delta
		return at


## Something that presses out from inside: where on the cloth, what, how far, how long.
class Press:
	var on := Vector2.ZERO
	var what := 0.0
	var far := 0.0
	var t := 1.0
	var long := 0.5

	func now() -> Vector4:
		var k := t / long
		return Vector4(on.x, on.y, far * smoothstep(0.0, 0.14, k) * (1.0 - smoothstep(0.70, 1.0, k)), what)


var _f: Fighter
var _mover: PotluckMover
var _lie: Array                    # so far down the cloth: where its middle is and how wide it is there, fat and thin (the mesh's meta "lie")
var _in := PackedInt32Array()      # what's still in it, the next to go last
var _fat := 1.0                    # how fat it looks: it wobbles after how much is in it
var _fats := 0.0
var _lean := Loose.new(70.0, 5.2)  # toppled over: which way, how far (radians)
var _fell := Vector3.ZERO          # the way it fell when it was knocked over
var _sway := Loose.new(95.0, 5.5)  # its top hangs behind
var _lies := 0.0                   # 1 = it lies on its side
var _squash := 0.0                 # pressed flat and wide (below 0: drawn out)
var _squashs := 0.0
var _dent := 0.0
var _dents := 0.0
var _dent_on := Vector2(0.0, 0.5)
var _holes := PackedFloat32Array()
var _press := Press.new()
var _kick_in := 0.6
var _said := {}                    # what its cloth was told last (an instance shader parameter each)
var _yaw := 0.0
var _yaw_to := 0.0
var _aim := Vector3.FORWARD        # which way the knife goes (its own space)
var _knife_on := Vector2(0.0, 0.5)
var _was_out := false
var _vel := Vector3.ZERO
var _t := 0.0

@onready var sack: MeshInstance3D = $Sack
@onready var part: BodyPart = $Sack/Part
@onready var ball: CollisionShape3D = $Sack/Part/Ball
@onready var reach: Node3D = $Reach
@onready var arm: MeshInstance3D = $Reach/Arm
@onready var root: Marker3D = $Reach/Root
@onready var tip: Marker3D = $Reach/Tip


func lab_needs() -> Dictionary:
	return {"kicks_far": {"kicks_every": [LabKnobs.SOME]}}


func _ready() -> void:
	process_physics_priority = 1   # (after the fighter moved)
	_lie = sack.mesh.get_meta(&"lie", [])
	_t = randf() * 10.0
	_holes.resize(8)
	_holes.fill(-1.0)
	arm.visible = false
	if Engine.is_editor_hint():
		_put(0.0)
		return
	_f = Fighter.over(self)
	if _f == null:
		return
	var kinds := [PotluckThings.BOOT, PotluckThings.HAND, PotluckThings.FOOT, PotluckThings.SKULL, PotluckThings.RIBS, PotluckThings.GUT]
	kinds.shuffle()
	_in = PackedInt32Array(kinds)
	_yaw = randf_range(-PI, PI)
	_yaw_to = _yaw
	_f.ready.connect(_gets_going)
	_f.hit_taken.connect(_hurt)
	_f.knocked_down.connect(_falls_over)
	_f.died.connect(_dies)
	_put(0.0)


# (its fighter is ready after its body)
func _gets_going() -> void:
	_mover = _f.mover as PotluckMover
	if _mover != null:
		_mover.thrown.connect(_thrown)


# How much of its health is left, 0..1.
func _left() -> float:
	return full if _f == null else clampf(_f.health.health / maxf(_f.health.max_health, 0.01), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if _f == null:
		_t += delta
		_fat = full
		_put(delta)
		return
	if _f.situation == &"dead":
		return
	delta = _f.body.step(delta)
	if delta <= 0.0:
		return
	_t += delta
	_vel = Vector3(_f.velocity.x, 0.0, _f.velocity.z)
	while _in.size() > maxi(ceili(_left() * THINGS - 0.001), 1):
		_spill(1.0)
	_press.t += delta
	_kicks_inside(delta)
	_put(delta)


# ---------------------------------------------------------------- how it stands

func _put(delta: float) -> void:
	delta = minf(delta, 0.05)
	var to := float(_in.size() - 1) / (THINGS - 1) if _f != null else full
	_fats += ((to - _fat) * 230.0 - _fats * 9.0) * delta
	_fat = clampf(_fat + _fats * delta, -0.06, 1.12) if _f != null else full
	_squashs += (-_squash * 190.0 - _squashs * 8.0) * delta
	_squash = clampf(_squash + _squashs * delta, -0.20, 0.26)
	_dents += (-_dent * 240.0 - _dents * 7.5) * delta
	_dent = clampf(_dent + _dents * delta, -0.16, 0.9)
	_yaw += angle_difference(_yaw, _yaw_to) * (1.0 - exp(-7.0 * delta))
	var back := global_basis.orthonormalized().inverse()
	_aims(back)
	var v := back * _vel
	# (it topples the way it's thrown, over the edge of its bottom, and rocks back as it stops; it rears up from you before it stabs, and throws itself after the knife)
	var down := _f != null and _f.is_down()
	var at_you := (_aim * Vector3(1, 0, 1)).normalized()
	var leans := _fell * LIES if down else (v * 0.052).limit_length(0.62) + at_you * (0.12 * stab - 0.27 * coil)
	var over := _lean.step(leans + Vector3(sin(_t * 2.1), 0, cos(_t * 1.7)) * 0.025, delta)
	over.y = 0.0
	over = over.limit_length(LIES + 0.05 if down or _lies > 0.0 else LEANS)
	_lies = smoothstep(LEANS, LIES - 0.1, over.length())
	var way := over.normalized() if over.length() > 0.001 else Vector3.FORWARD
	var b := Basis(Vector3.UP.cross(way), over.length() + stagger * 0.25) * Basis(Vector3.UP, _yaw)
	var edge := way * lerpf(0.42, 0.80, _fat) * minf(over.length() * 6.0, 1.0)
	sack.transform = Transform3D(b, edge - Basis(Vector3.UP.cross(way), over.length()) * edge)
	# (its top hangs behind; its tied ends fly back from you as it rears up; lying there they hang down to the floor)
	var lag := _sway.step((-v * 0.050).limit_length(0.62) - at_you * 0.75 * coil, delta)
	lag.y = 0.0
	var top := b.inverse() * lag * lerpf(1.35, 0.8, clampf(_fat, 0.0, 1.0)) * (1.0 - _lies) + Basis(Vector3.UP, -_yaw) * way * 0.62 * _lies
	sack.set("blend_shapes/fat", _fat)
	sack.set("blend_shapes/thin", 1.0 - _fat)
	_cloth(&"cloth", Vector3(clampf(_fat, 0.0, 1.0), clampf(_vel.length() - 5.0, 0.0, 5.0) * 0.004 * (1.0 - _fat), coil * lerpf(0.55, 1.0, _fat)))
	_cloth(&"sway", Vector3(top.x, _squash, top.z))
	_cloth(&"lies", Vector2(_lies, global_position.y))
	_cloth(&"dent", Vector4(_dent_on.x, _dent_on.y, _dent, lerpf(0.30, 0.50, _fat)))
	_cloth(&"pushes", _press.now())
	_cloth(&"holes_a", Vector4(_holes[0], _holes[1], _holes[2], _holes[3]))
	_cloth(&"holes_b", Vector4(_holes[4], _holes[5], _holes[6], _holes[7]))
	_put_knife()
	_fit()


# Its shader hears only what changed.
func _cloth(what: StringName, now: Variant) -> void:
	if _said.get(what) != now:
		_said[what] = now
		sack.set_instance_shader_parameter(what, now)


# Where your hits land on it, and what of it bumps into walls: as fat as it is now.
func _fit() -> void:
	var k := clampf(_fat, 0.0, 1.0)
	var size: Vector2 = (BALL["thin"] as Vector2).lerp(BALL["fat"], k)
	var c := ball.shape as CapsuleShape3D
	if absf(c.radius - size.x) > 0.01:
		c.radius = size.x
		c.height = maxf(size.y, size.x * 2.0)
		ball.position.y = c.height * 0.5
		for copy in part.box_shapes():
			copy.position = ball.position
	if _f != null and _f.body.shape != null and _f.body.shape.shape is CapsuleShape3D:   # (its own one: Resource > Local to Scene is on in potluck.tscn)
		var stands := _f.body.shape.shape as CapsuleShape3D
		var wide: float = lerpf(STANDS["thin"], STANDS["fat"], k)
		if absf(stands.radius - wide) > 0.01:
			stands.radius = wide


# ---------------------------------------------------------------- places on the cloth

# So far down the cloth, as fat as it is now: [its middle there, how wide it is].
func _ring(v: float) -> Array:
	if _lie.is_empty():
		return [Vector3.UP, 0.5]
	var first: float = _lie[0][0]
	var last: float = _lie[-1][0]
	var i := clampf((v - first) / (last - first), 0.0, 1.0) * (_lie.size() - 1)
	var a: PackedFloat32Array = _lie[floori(i)]
	var b: PackedFloat32Array = _lie[ceili(i)]
	var r := func(k: int) -> float: return lerpf(lerpf(a[k + 4], b[k + 4], i - floorf(i)), lerpf(a[k], b[k], i - floorf(i)), _fat)
	return [Vector3(r.call(1), r.call(2), r.call(3)), r.call(4)]


# How far down the cloth it is this high up (the sack's own space).
func _down_at(y: float) -> float:
	var lo: float = lerpf(_lie[0][0], _lie[-1][0], 0.12)   # (over that it hangs down again when it's empty)
	var hi: float = lerpf(_lie[0][0], _lie[-1][0], 0.80)
	for i in 9:
		var mid := (lo + hi) * 0.5
		if (_ring(mid)[0] as Vector3).y > y:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


# The place on the cloth nearest to there (the world): how far round it, how far down it.
func _on_cloth(at: Vector3) -> Vector2:
	if _lie.is_empty():
		return Vector2(0.0, 0.5)
	var p := sack.global_transform.affine_inverse() * at
	var v := _down_at(p.y)
	var mid: Vector3 = _ring(v)[0]
	return Vector2(fposmod(atan2(p.x - mid.x, mid.z - p.z) / TAU, 1.0), v)


# That place, in the world, and which way is out of it.
func _place(on: Vector2) -> Array:
	var ring := _ring(on.y)
	var out := Vector3(sin(on.x * TAU), 0.0, -cos(on.x * TAU))
	return [sack.global_transform * ((ring[0] as Vector3) + out * (ring[1] as float)), (sack.global_basis * out).normalized()]


# Which way that is round the cloth (a way in the world).
func _round(way: Vector3) -> float:
	var p := sack.global_basis.inverse() * way
	return fposmod(atan2(p.x, -p.z) / TAU, 1.0)


# ---------------------------------------------------------------- what's in it

# It's thrown to one side: something in it hits the cloth there.
func _thrown(way: Vector3) -> void:
	_yaw_to = _yaw + randf_range(-SPIN, SPIN)
	_squashs -= 1.4
	if _press.t > _press.long * 0.6:
		_presses(_round(way) + randf_range(-0.05, 0.05), randf_range(0.42, 0.58), 1.15, 0.55)
	Sfx.play_def(lurches, _f.global_position, clampf(way.length() / 9.0, 0.3, 1.0), _f.voice * randf_range(0.92, 1.08))


# One thing at a time, mostly on the side you see. Lying there it kicks as hard as it can, and rolls about with it.
func _kicks_inside(delta: float) -> void:
	if kicks_every <= 0.0 or _f.situation == &"idle" or coil > 0.0 or stab > 0.0:
		return
	_kick_in -= delta
	if _kick_in > 0.0 or _press.t < _press.long:
		return
	var down := _f.is_down()
	_kick_in = kicks_every * randf_range(0.5, 1.5) * (KICKS_DOWN if down else 1.0)
	var toward := _f.target.global_position - _f.global_position if _f.target != null and is_instance_valid(_f.target) else Vector3(randfn(0.0, 1.0), 0.0, randfn(0.0, 1.0))
	if down:
		toward = toward.normalized() + Vector3.UP * 0.8
		_yaw_to = _yaw + randf_range(0.18, 0.34) * (1.0 if randf() < 0.5 else -1.0)
		_squashs -= 1.6
	_presses(_round(toward) + randfn(0.0, 0.06 if down else 0.09), randf_range(0.36, 0.56), 1.25 if down else 1.0, randf_range(0.30, 0.45) if down else randf_range(0.65, 1.0))


func _presses(around: float, far_down: float, hard: float, long: float) -> void:
	var what := randi() % PRESSES.size()
	_press.on = Vector2(fposmod(around, 1.0), far_down)
	_press.what = what + 0.5 + randf_range(-0.08, 0.08)
	_press.far = PRESSES[what] * hard * kicks_far
	_press.long = long
	_press.t = 0.0
	_lean.goes += Vector3(sin(around * TAU), 0.0, -cos(around * TAU)).rotated(Vector3.UP, _yaw) * hard * randf_range(1.2, 2.6)   # (it topples a bit that way)


# ---------------------------------------------------------------- your hits

# (You parried the knife: over it goes, away from you and to one side.)
func _falls_over(_time: float) -> void:
	var away := _f.global_position - _f.target.global_position if _f.target != null and is_instance_valid(_f.target) else _f.global_basis.z
	_fell = (global_basis.orthonormalized().inverse() * (away * Vector3(1, 0, 1)).normalized()).rotated(Vector3.UP, BESIDE * (1.0 if randf() < 0.5 else -1.0))
	_lean.goes += _fell * 4.0
	_kick_in = 0.35


func _hurt(hit: HitInfo, r: HitResult) -> void:
	if r.damage <= 0.0 or hit.soft or _f.health.is_dead:
		return
	var hard := clampf(r.damage / 10.0, 0.35, 1.5)
	var way := (hit.cut.travel * 0.7 + hit.from_dir * 0.7 if hit.cut != null else hit.from_dir) * Vector3(1, 0, 1)
	way = global_basis.orthonormalized().inverse() * way.normalized()
	_dent_on = _on_cloth(hit.at)
	_dent = maxf(_dent, dents * hard)
	_dents = 0.0
	_lean.goes += way * 7.5 * hard * swings
	_sway.goes -= way * 7.0 * hard * swings
	_squashs += 2.4 * hard
	_kick_in = minf(_kick_in, 0.12)
	for i in roundi(tatters * minf(hard, 1.0)) if r.damage > 4.0 else int(randf() < 0.25 and tatters > 0):
		PotluckThings.throw(PotluckThings.SCRAP, hit.at, (Vector3(randfn(0.0, 0.7), randf_range(0.4, 1.4), randfn(0.0, 0.7)) + global_basis * way * 0.8) * randf_range(3.0, 6.5), thing_rules())
	Sfx.play_def(thumps, hit.at, clampf(hard, 0.5, 1.0), _f.voice * randf_range(0.94, 1.06))


# One thing falls out, where your last hit tore it.
func _spill(harder: float) -> void:
	var what := _in[-1]
	_in.remove_at(_in.size() - 1)
	var on := Vector2(fposmod(_dent_on.x + randfn(0.0, 0.03), 1.0), clampf(_dent_on.y + randfn(0.0, 0.03), 0.26, 0.66))
	_holes[(THINGS - 1 - _in.size()) % _holes.size()] = floorf(on.x * 199.0) + on.y
	var place := _place(on)
	var out: Vector3 = place[1]
	# (up and to one side of you, the way your blade went: never into your face)
	var you := _to_you(out)
	var side := you.cross(Vector3.UP)
	var hit := _f.death.last
	side *= signf(hit.cut.travel.dot(side) + 0.001) if hit != null and hit.cut != null else 1.0 if randf() < 0.5 else -1.0
	var way := (side * randf_range(0.6, 1.0) - you * randf_range(0.0, 0.35) + Vector3.UP * randf_range(0.55, 0.95)).normalized()
	PotluckThings.throw(what, (place[0] as Vector3) + side * 0.25, way * flung * randf_range(0.85, 1.25) * harder, thing_rules())
	_f.bleed(place[0], way, 30, flung, 0.45, 1.3)
	_fats -= 3.0
	Sfx.play_def(spills, place[0], 1.0, randf_range(0.9, 1.1))


# Which way you are from it (flat). `or_else`: nobody's there.
func _to_you(or_else: Vector3) -> Vector3:
	var to := _f.target.global_position - _f.global_position if _f.target != null and is_instance_valid(_f.target) else or_else
	to = (to * Vector3(1, 0, 1)).normalized()
	return to if to != Vector3.ZERO else Vector3.FORWARD


## What PotluckThings has to know about what falls out of it.
func thing_rules() -> Dictionary:
	return {"lies": lies_for, "most": most_of_each, "far": farthest, "long": longest, "kick": kicked, "hits": hit_again, "slaps": slaps, "clacks": clacks,
		"bleeds": _f.def.wounds == null or _f.def.wounds.blood > 0.0, "blood": _f.blood_color()}


# The last hit: all that's left falls out, and then the arm. What's left of it is the sack.
func _dies() -> void:
	arm.visible = false
	sack.transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3.ZERO)   # (it falls straight down, not over)
	var last := _f.death.last
	if last != null:
		_dent_on = _on_cloth(last.at)
	while not _in.is_empty():
		_spill(1.15)
	var place := _place(_dent_on)
	var out: Vector3 = place[1]
	var you := _to_you(out)   # (up, and a bit away from you)
	PotluckThings.throw(PotluckThings.ARM, _f.global_position + Vector3.UP * 1.3 - you * 0.5, (Vector3.UP - you * 0.25).normalized() * flung * 1.1, thing_rules(), arm_jerks)
	_f.bleed(place[0], out + Vector3.UP, 40, flung * 1.2, 0.8, 1.4)
	var lies := BoxShape3D.new()   # (your hits find it lying flat)
	lies.size = Vector3(2.1, 0.30, 2.1)
	ball.shape = lies
	ball.position = Vector3(0, 0.15, 0)
	Sfx.play_def(flops, _f.global_position, 1.0, _f.voice)
	PotluckRag.watch(self, _f, clampf(_fat, 0.0, 1.0), _holes)


# ---------------------------------------------------------------- the knife

# Where the knife will go: where you'll be, from its middle, whichever side you're on. (Till it's on its way.)
func _aims(back: Basis) -> void:
	reach.position = Vector3(0.0, lerpf(0.90, 1.14, _fat), 0.0)
	if _f == null or stab > 0.0 or _f.stage != Fighter.Stage.TELL:
		return
	var to := _f.aim.point() + Vector3.UP * 1.05 - reach.global_position
	var flat := Vector2(to.x, to.z).length()
	if flat > 0.05:
		_aim = (back * Vector3(to.x, clampf(to.y, -0.5 * flat, 0.75 * flat), to.z)).normalized()


# The cloth goes to a point first, then the arm is out as far as it goes, and in again.
func _put_knife() -> void:
	var out := stab > 0.05
	if not out and stretch <= 0.0:
		if _was_out:
			_was_out = false
			arm.visible = false
		_cloth(&"poke", Vector4(_knife_on.x, _knife_on.y, 0.0, 0.0))
		return
	reach.basis = Basis.looking_at(_aim, Vector3.UP) * Basis(Vector3.BACK, BLADE_LIES)
	if not _lie.is_empty():
		var wide: float = _ring(_down_at(reach.position.y))[1]
		_knife_on = _on_cloth(reach.global_position + global_basis * _aim * wide)   # (where it goes through the cloth, toppled as it is)
		root.position.z = -wide * 0.6
		tip.position.z = -lerpf(wide * lerpf(1.0, 0.5, coil) + stretch * 0.95, 2.8, stab)
	if out and not _was_out and _f != null:
		Sfx.play_def(rips, reach.global_position, 1.0, _f.voice)
		_lean.goes += _aim * Vector3(1, 0, 1) * 2.2
		_squashs += 2.2
	_was_out = out
	arm.visible = out
	arm.scale = Vector3(1.0, 1.0, lerpf(0.30, 1.0, stab))
	var shakes := sin(_t * 47.0) * 0.012 * stretch
	_cloth(&"poke", Vector4(_knife_on.x, _knife_on.y, maxf((0.95 + shakes) * stretch * (1.0 - stab), 0.16 * stab), smoothstep(0.02, 0.2, stab)))
