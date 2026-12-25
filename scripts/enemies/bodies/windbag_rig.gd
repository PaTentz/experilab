@tool
class_name WindbagRig
extends Node3D
## Windbag's body: one skin that is a flat rug, a sagging sack and a tight ball (the shapes of its mesh), and what sits on it: the knot, his mouth, his eyes, the
## hands and feet of the man it was. It breathes, swings and flaps by itself; its moves only say how much air is in it. Cut it while it's full and it flies off
## (BagMover.let_go), mouth last, its nails and its air behind it.

@export_group("Pose")
## How much air is in him: -1 = empty, flat on the floor; 0 = as he hops about; 1 = full.
@export_range(-1.2, 1.2) var air := 0.0
## How far he is through his breath in: 1 = the nails fly.
@export_range(0.0, 1.0) var breath := 0.0
## He holds it: he shakes.
@export_range(0.0, 1.0) var strain := 0.0
## He lies there empty.
@export_range(0.0, 1.0) var down := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Popping him")
## From this much of his breath in, any hit of yours pops him (0.6 = the last 40% of it). Less = easier to do; 1 = you can't.
@export_range(0.0, 1.0, 0.05) var pops_from := 0.6

@export_group("Breathing in")
## How hard his breath pulls you to him, metres per second. It only bends your way, it never takes speed from you. More = harder to keep your distance; 0 = it
## doesn't pull you.
@export_range(0.0, 8.0, 0.1) var pulls := 1.5
## ...while you're this near, metres.
@export_range(0.0, 40.0, 0.5) var pulls_from := 11.0
## Nails that lie about this near to him fly back into his mouth, metres. 0 = they stay where they are.
@export_range(0.0, 40.0, 0.5) var nails_back_from := 11.0

@export_group("Nails lying about")
## Seconds a nail stays in the wall or on the floor. They hurt nobody there. More = more of a mess.
@export_range(0.0, 60.0, 0.5) var nails_lie_for := 9.0
## This many nails spill out of him when he dies.
@export_range(0, 60) var spills := 26
## A nail that spills out flies this far at most, metres. Then it's gone.
@export_range(1.0, 200.0, 1.0) var spilled_far := 40.0
## ...and this many seconds at most. Less = those that fall from high up are gone before they land.
@export_range(0.5, 10.0, 0.5) var spilled_long := 6.0

@export_group("Flying off")
## Popped he loses a nail this often, seconds. These hurt nobody. Less = a thicker trail of nails; 0 = none.
@export_range(0.0, 1.0, 0.01) var drops_every := 0.05
## Popped he shoots these out of his mouth, behind him: they do hurt you. Empty = none.
@export var stings: VolleyDef
## ...this often, seconds. Less = more of them behind him.
@export_range(0.05, 3.0, 0.05) var stings_every := 0.35

@export_group("Sounds")
## Air flapping out of his mouth, over and over while he flies, lower and lower.
@export var flies_sound: SoundDef
## All his nails fly out.
@export var blows_sound: SoundDef
## He bounces off something.
@export var bumps_sound: SoundDef
## He falls flat on the floor.
@export var slaps_sound: SoundDef
## Empty, he tries to breathe.
@export var wheezes_sound: SoundDef
## He comes down from a hop.
@export var hops_sound: SoundDef

const MANY := 150             # nails that lie about, at most
const MIDDLE := {"rest": Vector3(0, 1.15, 0), "full": Vector3(0, 2.2, 0), "empty": Vector3(0, 0.25, 0)}
const BALL := {"rest": 1.25, "full": 2.40, "empty": 0.6}      # where your hits land: how big round that
const STANDS := {"rest": 1.10, "full": 2.00, "empty": 0.7}    # what bumps into walls
const TREMBLE := 27.0
const LIMBS := 1.5            # his hands and feet, times their size

# What sits on the skin, on his right side: which way it points (the fingers, the leg up from the ankle) and where its back (its toes) goes.
const HAND := {"rest": [Vector3(0.45, -0.95, -0.12), Vector3(0.35, 0.1, -1)], "full": [Vector3(0.97, 0.10, -0.22), Vector3(0.1, 1, -0.35)], "empty": [Vector3(0.95, -0.03, -0.30), Vector3(0, 1, 0.05)]}
const FOOT := {"rest": [Vector3(0.10, -0.95, -0.30), Vector3(0.45, 0.10, -1)], "full": [Vector3(0.42, -0.72, -0.60), Vector3(0.5, 0.35, -0.8)], "empty": [Vector3(0.25, -0.12, 1), Vector3(0.35, 1, 0.25)]}
const KNOT := {"rest": Vector3(0.06, 1, 0.05), "full": Vector3(0, 1, 0.10), "empty": Vector3(0.75, 0.40, 0.45)}


## Something loose on him that swings after him: how far it hangs behind, and how fast that changes.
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


var _f: Fighter
var _mover: BagMover
var _places := {}
var _air := 0.0               # what he shows of `air`: it wobbles after it
var _airs := 0.0
var _squash := 0.0            # pressed down flat and wide (below 0: drawn out)
var _squashs := 0.0
var _w := Vector3(1, 0, 0)    # how much of each shape: rest, full, empty
var _t := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _sway := Loose.new(90.0, 5.0)
var _tip := Loose.new(170.0, 6.5)
var _limb: Array[Loose] = [Loose.new(120.0, 5.0), Loose.new(105.0, 5.5), Loose.new(140.0, 6.0), Loose.new(150.0, 5.0)]
var _tight := false           # your next hit pops him
var _flying := 0.0            # how far he's turned as he flies: mouth last
var _spin := 0.0
var _way := Quaternion.IDENTITY
var _hop_was := 0.0
var _nails: WindbagNails
var _puffs: WindbagAir
var _drop_in := 0.0
var _sting_in := 0.0
var _sound_in := 0.0
var _puff_in := 0.0
var _look := [Vector2.ZERO, Vector2.ZERO]   # where each eye looks: up and round, radians
var _blink := 2.0

@onready var skin: MeshInstance3D = $Skin
@onready var knot: Node3D = $Knot
@onready var mouth: MeshInstance3D = $Mouth
@onready var part: BodyPart = $Skin/Part
@onready var ball: CollisionShape3D = $Skin/Part/Ball
@onready var flat: CollisionShape3D = $Skin/Part/Flat
@onready var middle: Node3D = $Middle


func lab_needs() -> Dictionary:
	return {"pulls_from": {"pulls": [LabKnobs.SOME]}, "spilled_far": {"spills": [LabKnobs.SOME]}, "spilled_long": {"spills": [LabKnobs.SOME]}}


func _ready() -> void:
	process_physics_priority = 1   # (after the fighter moved)
	_places = skin.mesh.get_meta(&"places", {})
	_t = randf() * 10.0
	_put(0.0)
	if Engine.is_editor_hint():
		return
	_f = Fighter.over(self)
	if _f == null:
		return
	_f.ready.connect(_gets_going)
	_f.knocked_down.connect(func(_time: float) -> void: _popped())
	_f.shot_fired.connect(func(_volley: VolleyDef) -> void: _blew())
	_f.died.connect(_dies)


# (its fighter is ready after its body)
func _gets_going() -> void:
	_mover = _f.mover as BagMover
	if _mover != null:
		_mover.bumped.connect(_bumps)
		_mover.slapped.connect(_slaps)


func _exit_tree() -> void:
	_leaves()


# (he's gone: what he left behind goes in its own time)
func _leaves() -> void:
	if is_instance_valid(_nails):
		_nails.alone = true
	if is_instance_valid(_puffs):
		_puffs.alone = true


## How much of his air he shows now, -1 to 1.
func shows() -> float:
	return _air


func nails() -> WindbagNails:
	if not is_instance_valid(_nails):
		_nails = WindbagNails.make(MANY, _f)
	_nails.lies_for = nails_lie_for
	_nails.farthest = spilled_far
	_nails.longest = spilled_long
	return _nails


func puffs() -> WindbagAir:
	if not is_instance_valid(_puffs):
		_puffs = WindbagAir.make(_f)
	return _puffs


func _physics_process(delta: float) -> void:
	if _f == null:
		_t += delta
		_air = air
		_put(delta)
		return
	if _f.situation == &"dead":
		return
	delta = _f.body.step(delta)
	if delta <= 0.0:
		return
	_t += delta
	var at := global_position if _flying > 0.0 else _f.global_position
	if _was != Vector3.INF and at.distance_to(_was) < 4.0:
		_vel = _vel.lerp((at - _was) / delta, 1.0 - exp(-20.0 * delta))
	_was = at
	_breathe(delta)
	_put(delta)
	_sucks(delta)
	if _mover != null and _mover.state == BagMover.Is.FLYING:
		_streams(delta)
	elif _f.is_down():
		_wheezes(delta)


# ---------------------------------------------------------------- how much air is in him

func _breathe(delta: float) -> void:
	var to := air
	var pull := 420.0
	var slows := 22.0
	var flies := _mover != null and _mover.state == BagMover.Is.FLYING
	if flies:
		to = lerpf(-0.55, 0.96, pow(_mover.air, 0.65)) + 0.07 * sin(_t * 47.0) * (1.2 - _mover.air)
	elif _f.is_down():
		to = -1.0
		pull = 260.0
		slows = 16.0
	elif air <= 0.001 and _air < -0.12 and _f.stage == Fighter.Stage.NONE:   # (up again: he fills up)
		to = minf(_air + 0.22, 0.0)
		pull = 160.0
	else:
		to += sin(_t * 2.3) * 0.035 * (1.0 - breath) + sin(_t * TREMBLE) * 0.012 * strain
	_airs += ((to - _air) * pull - _airs * slows) * delta
	_air = clampf(_air + _airs * delta, -1.03, 1.08)
	# (his fat: pressed flat as he comes down, drawn out as he takes off)
	var hop := _mover.height() if _mover != null else 0.0
	if hop <= 0.0 and _hop_was > 0.0 and not _f.is_down():
		_squashs += 3.4
		Sfx.play_def(hops_sound, _f.global_position, 1.0, _f.voice)
		if _vel.length() > 4.0:
			for i in 3:
				puffs().puff(_f.global_position + Vector3(randf_range(-0.9, 0.9), 0.15, randf_range(-0.9, 0.9)), Vector3(randf_range(-2, 2), 0.8, randf_range(-2, 2)) - _vel * 0.15, 0.55, 0.5)
	elif hop > 0.0 and _hop_was <= 0.0:
		_squashs -= 2.0
	_hop_was = hop
	_squashs += (-_squash * 150.0 - _squashs * 9.0) * delta
	_squash = clampf(_squash + _squashs * delta, -0.16, 0.42)
	_tight = not _f.is_down() and _f.stage == Fighter.Stage.TELL and breath >= pops_from and pops_from < 1.0
	part.knock_at = 0.001 if _tight else 0.0


# ---------------------------------------------------------------- where everything is

func _mix(d: Dictionary) -> Variant:
	return d["rest"] * _w.x + d["full"] * _w.y + d["empty"] * _w.z


func _put(delta: float) -> void:
	var full := maxf(_air, 0.0)
	var empty := maxf(-_air, 0.0) + _squash * (1.0 - full)
	_w = Vector3(1.0 - full - empty, full, empty)
	skin.set("blend_shapes/rest", _w.x)
	skin.set("blend_shapes/full", _w.y)
	_stand(delta)
	var back := global_basis.orthonormalized().inverse()
	var v := back * _vel
	var stiff := clampf(full, 0.0, 1.0)
	var sway := _sway.step((-v * 0.045 * (1.0 - _flying)).limit_length(0.7) * (1.0 - stiff * 0.85) * clampf(1.0 - empty, 0.0, 1.0) + Vector3(sin(_t * 1.7) * 0.05, 0, 0) * (1.0 - stiff), delta)
	sway.y = 0.0
	skin.set_instance_shader_parameter(&"sway", sway)
	skin.set_instance_shader_parameter(&"full", clampf(_air + 0.08, 0.0, 1.0))
	skin.set_instance_shader_parameter(&"flaps", _flaps())
	_put_face(sway, back, delta)
	_put_limbs(sway, v, delta)
	_fit()


# How much his loose skin flaps in the wind of his own air, metres.
func _flaps() -> float:
	if _mover == null or _mover.state == BagMover.Is.HOPPING:
		return 0.0
	return lerpf(0.16, 0.05, _mover.air) if _mover.state == BagMover.Is.FLYING else 0.05 * clampf(_vel.length() * 0.1, 0.0, 1.0)


# He stands, hops, hangs over the floor when he's full; flying he goes knot first, his mouth, where the air comes out, last.
func _stand(delta: float) -> void:
	var up := Vector3.UP * (maxf(_air, 0.0) * 0.38 + (_mover.height() * clampf(1.0 + minf(_air, 0.0) * 1.2, 0.1, 1.0) if _mover != null else 0.0))
	var lean := Basis.from_euler(Vector3(stagger * 0.25 + sin(_t * 1.3) * 0.02, 0, sin(_t * 1.9) * 0.03 + sin(_t * TREMBLE) * 0.012 * strain))
	var flies := _mover != null and _mover.state == BagMover.Is.FLYING
	_flying = move_toward(_flying, 1.0 if flies else 0.0, delta * (9.0 if flies else 2.6))
	if _flying <= 0.0:
		transform = Transform3D(lean, up)
		return
	if flies:
		_spin += delta * lerpf(4.0, 13.0, _mover.air)
		var w := _over().inverse() * _mover.way
		var b := Basis.looking_at(-w, Vector3.UP if absf(w.y) < 0.97 else Vector3.RIGHT)
		_way = _way.slerp(b.get_rotation_quaternion(), 1.0 - exp(-16.0 * delta))
	var turned := Basis(_way) * Basis(Vector3.BACK, _spin) * Basis(Vector3.RIGHT, 0.16)
	var q := Quaternion.IDENTITY.slerp(turned.get_rotation_quaternion(), smoothstep(0.0, 1.0, _flying))
	var mid: Vector3 = _mix(MIDDLE)
	var high: float = _mix(STANDS)
	transform = Transform3D(Basis(q), up.lerp(Vector3.UP * high - Basis(q) * mid, _flying))


func _over() -> Basis:
	return (get_parent() as Node3D).global_basis.orthonormalized()


# A place on his skin, as it is now: [where, which way is out].
func _place(who: String, sway: Vector3) -> Array:
	if not _places.has(who):
		return [Vector3.ZERO, Vector3.UP]
	var p: Dictionary = _places[who]
	var at: Vector3 = p["rest"][0] * _w.x + p["full"][0] * _w.y + p["empty"][0] * _w.z
	var out: Vector3 = p["rest"][1] * maxf(_w.x, 0.0) + p["full"][1] * _w.y + p["empty"][1] * maxf(_w.z, 0.0)
	var h := maxf(at.y, 0.0) * 0.4
	return [at + sway * h * h, out.normalized() if out.length() > 0.05 else Vector3.UP]


func _put_face(sway: Vector3, back: Basis, delta: float) -> void:
	var full := _w.y
	var empty := clampf(_w.z, 0.0, 1.0)
	var on := _place("mouth", sway)
	var out: Vector3 = on[1]
	var wind := sin(_t * 61.0) * 0.5 + sin(_t * 37.0) * 0.5
	var flies := _mover != null and _mover.state == BagMover.Is.FLYING
	var sucks := smoothstep(0.02, 0.15, breath) * (1.0 - strain)
	var gulp := sin(_t * 21.0) * 0.07 * sucks + (sin(_t * 3.6) * 0.14 * empty if not flies else 0.0) + (wind * 0.16 if flies else 0.0)
	var wide := 1.0 + full * 0.42 + gulp - 0.16 * strain
	var long := 1.0 + 0.55 * sucks * (1.0 - full) - 0.30 * full - gulp + (0.35 if flies else 0.0) + 0.25 * strain
	mouth.transform = Transform3D(Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.9 else Vector3.FORWARD).scaled_local(Vector3(wide, wide, maxf(long, 0.3))), on[0] + out * 0.02)
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.2, 4.5)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var r := "r" if i == 0 else "l"
		var socket: Node3D = get_node("Socket" + r.to_upper())
		on = _place("eye_" + r, sway)
		out = on[1]
		var up := Vector3.UP if absf(out.y) < 0.85 else Vector3.BACK
		var face := Basis.looking_at(out, up)
		var big := 1.0 + 0.30 * full
		socket.transform = Transform3D(face.scaled(Vector3.ONE * big), on[0] + out * (-0.035 + 0.05 * full))
		var want := Vector2(sin(_t * 2.1 + s) * 0.12, sin(_t * 1.1) * 0.2)
		if flies or empty > 0.5:   # (dizzy: each goes round its own way)
			want = Vector2(sin(_t * 5.0 * s + s), cos(_t * 5.0 * s)) * 0.55
		elif _f != null and _f.target != null and is_instance_valid(_f.target):
			var to := face.inverse() * back * (_f.target.global_position + Vector3.UP * 1.3 - to_global(on[0]))
			want = Vector2(atan2(to.y, Vector2(to.x, to.z).length()), atan2(-to.x, -to.z)).limit_length(0.62)
		_look[i] = (_look[i] as Vector2).lerp(want, 1.0 - exp(-14.0 * delta)) if delta > 0.0 else want
		(socket.get_node("Eye" + r.to_upper()) as Node3D).basis = Basis.from_euler(Vector3(_look[i].x, _look[i].y, 0.0))
		var open := lerpf(lerpf(0.20, 1.15, full), -0.35 - 0.55 * float(i), empty) + 0.10 * sin(_t * 0.7 + s)   # (half shut; wide open; one of them shut)
		if _blink < 0.0 and full < 0.5:
			open = -0.95
		(socket.get_node("Lid" + r.to_upper()) as Node3D).basis = Basis(Vector3.RIGHT, open) * Basis(Vector3.BACK, 0.14 * s * (1.0 - full))


func _put_limbs(sway: Vector3, v: Vector3, delta: float) -> void:
	var full := _w.y
	var flies := _mover != null and _mover.state == BagMover.Is.FLYING
	var wild := 1.0 if flies else 0.0
	var on := _place("knot", sway)
	var tip := _tip.step((-v * 0.05).limit_length(0.9) + sway * 0.8, delta)
	var y := ((_mix(KNOT) as Vector3) + tip + Vector3(sin(_t * 33.0), 0, cos(_t * 29.0)) * 0.22 * wild).normalized()
	knot.transform = Transform3D(_basis_up(y, Vector3.BACK), on[0])
	for i in 4:
		var s := 1.0 if i % 2 == 0 else -1.0
		var is_foot := i > 1
		var who := ("foot_" if is_foot else "hand_") + ("r" if s > 0.0 else "l")
		on = _place(who, sway)
		var way: Array = _limb_way(FOOT if is_foot else HAND, s)
		var lag := _limb[i].step((-v * 0.07).limit_length(0.9) * (0.4 if is_foot else 1.0), delta)
		var kick := sin(_t * (11.0 + i) + i * 1.9) * 0.30 * smoothstep(0.1, 0.4, breath) * (1.0 - 0.6 * strain) + sin(_t * (34.0 + 3.0 * i) + i) * 0.7 * wild + sin(_t * 41.0 + i) * 0.05 * strain
		var goes: Vector3 = (way[0] as Vector3) + lag + Vector3(0.25 * s, 1.0, -0.5) * kick
		if is_foot and full < 0.5 and wild == 0.0:   # (they stand on the floor)
			goes = (way[0] as Vector3) + lag * 0.3 + Vector3(0, 0, -1) * kick
		(get_node(("Foot" if is_foot else "Hand") + ("R" if s > 0.0 else "L")) as Node3D).transform = Transform3D(_basis_up(-goes, -(way[1] as Vector3)).scaled(Vector3.ONE * LIMBS), (on[0] as Vector3) + Vector3.UP * (0.09 if is_foot else 0.03) * (1.0 - full))


func _limb_way(of: Dictionary, s: float) -> Array:
	var flip := Vector3(s, 1, 1)
	var goes: Vector3 = of["rest"][0] * maxf(_w.x, 0.0) + of["full"][0] * _w.y + of["empty"][0] * maxf(_w.z, 0.0)
	var top: Vector3 = of["rest"][1] * maxf(_w.x, 0.0) + of["full"][1] * _w.y + of["empty"][1] * maxf(_w.z, 0.0)
	return [goes * flip, top * flip]


# Its Y is `up`, its Z as near to `behind` as that lets it.
static func _basis_up(up: Vector3, behind: Vector3) -> Basis:
	var y := up.normalized()
	var z := behind - y * behind.dot(y)
	z = z.normalized() if z.length() > 0.02 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)


# Where your hits land on him, and what of him bumps into walls: as big as he is now.
func _fit() -> void:
	var lies := _w.z > 0.55
	(ball.shape as SphereShape3D).radius = _mix(BALL)
	ball.position = _mix(MIDDLE)
	middle.position = Vector3(0, lerpf((_mix(MIDDLE) as Vector3).y, 0.95, clampf(_w.y, 0.0, 1.0)), 0)   # (full: low enough to meet you)
	if ball.disabled != lies:
		ball.disabled = lies
		flat.disabled = not lies
	var copies := part.box_shapes()
	if copies.size() == 2:
		for c in copies:
			var own := ball if c.shape == ball.shape else flat
			c.position = own.position
			if c.disabled != own.disabled:
				c.disabled = own.disabled
	if _f != null and _f.body.shape != null and _f.body.shape.shape is CapsuleShape3D:
		var c := _f.body.shape.shape as CapsuleShape3D
		var r: float = clampf(_mix(STANDS), 0.6, 2.0)
		if r > c.radius + 0.02 and r > 1.15:
			r = c.radius if _flying > 0.0 else maxf(_room(r), minf(c.radius, r))   # (flying he only gets smaller)
		if absf(c.radius - r) > 0.02:
			c.radius = r
			c.height = r * 2.0
			_f.body.shape.position.y = r * _f.size


# As big as he can get here, `r` at most: between two walls, or under a low ceiling, what bumps into them stays smaller than what you see.
func _room(r: float) -> float:
	var space := _f.get_world_3d().direct_space_state
	var feet := _f.global_position + Vector3.UP * 0.3
	var up := LevelRay.hit(_f, space, feet, feet + Vector3.UP * r * 2.0)
	if not up.is_empty():
		r = minf(r, (float(up["position"].y) - _f.global_position.y) * 0.5 - 0.05)
	var from := _f.global_position + Vector3.UP * 0.9
	for i in 4:
		var way := Vector3(cos(i * PI * 0.25), 0, sin(i * PI * 0.25))
		var wide := 0.0
		for s: float in [1.0, -1.0]:
			var hit := LevelRay.hit(_f, space, from, from + way * s * r * 2.0)
			wide += r * 2.0 if hit.is_empty() else from.distance_to(hit["position"])
		r = minf(r, wide * 0.5 - 0.05)
	return r


# ---------------------------------------------------------------- what he does to the air, and to his nails

# He breathes in: dust, the nails that lie about, and you a little.
func _sucks(delta: float) -> void:
	var much := smoothstep(0.03, 0.12, breath) * smoothstep(1.0, 0.94, breath) if _f.stage == Fighter.Stage.TELL else 0.0
	if much <= 0.0 and not is_instance_valid(_puffs):
		return
	var at := mouth.global_position
	puffs().breathes(at, -mouth.global_basis.z.normalized(), much, delta)
	if much <= 0.0:
		return
	if nails_back_from > 0.0 and is_instance_valid(_nails):
		_nails.suck(at, nails_back_from)
	var you := _f.target as Player
	if you == null or pulls <= 0.0 or not is_instance_valid(you):
		return
	var to := (_f.global_position - you.global_position) * Vector3(1, 0, 1)
	if to.length() < pulls_from and to.length() > 2.6:
		you.draw_in(to.normalized() * pulls * much)


# The nails are off (Fighter.shoot): each sticks where it hits.
func _blew() -> void:
	Sfx.play_def(blows_sound, middle.global_position, 1.0, _f.voice)
	nails().follow(_f)
	var at := middle.global_position
	for i in 12:
		var a := TAU * i / 12.0
		puffs().puff(at + Vector3(cos(a), randf_range(-0.3, 0.6), sin(a)) * 1.8, Vector3(cos(a), 0.15, sin(a)) * randf_range(7.0, 12.0), 0.9, 0.55)
	_airs = minf(_airs, -16.0)


func _popped() -> void:
	if not _tight or _mover == null or _f.strings != null:   # (online, a friend's: he flies off in their game, and that one says so)
		return
	_tight = false
	var away := _f.death.hit_way * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else _f.global_basis.z
	_mover.let_go(_f, away + Vector3.UP * randf_range(0.55, 0.95) + away.cross(Vector3.UP) * randf_range(-0.45, 0.45))
	_spin = 0.0
	_way = Quaternion.IDENTITY
	_drop_in = 0.0
	_sound_in = 0.0
	_sting_in = stings_every


# He flies: air and nails stream out of his mouth behind him.
func _streams(delta: float) -> void:
	var at := mouth.global_position
	var out := -_mover.way
	var left := _mover.air
	_puff_in -= delta
	if _puff_in <= 0.0:
		_puff_in = 0.015
		var aside := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		puffs().puff(at + out * 0.3 + aside * 0.2, out * 9.0 + aside * 3.5, lerpf(0.8, 1.7, left) * randf_range(0.55, 1.2), lerpf(0.55, 0.9, left))
	_drop_in -= delta
	if _drop_in <= 0.0 and drops_every > 0.0:
		_drop_in = drops_every
		nails().throw(at + out * 0.4, out * randf_range(6.0, 16.0) + Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 5.0)
	_sting_in -= delta
	if _sting_in <= 0.0 and stings != null:
		_sting_in = stings_every
		Volley.start(stings, _f, null, _f.target, _f.arena, at, out, _f.get_parent(), 0, {}, at + out * 10.0)
	_sound_in -= delta
	if _sound_in <= 0.0:
		_sound_in = lerpf(0.13, 0.075, left)
		Sfx.play_def(flies_sound, global_position, 1.0, _f.voice * lerpf(0.55, 1.35, left) * randf_range(0.92, 1.08))


func _bumps(at: Vector3, normal: Vector3) -> void:
	Sfx.play_def(bumps_sound, at, 1.0, _f.voice * randf_range(0.9, 1.15))
	_airs -= 9.0
	for i in 5:
		puffs().puff(at + normal * 0.3, (normal + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))) * 4.0, 0.7, 0.5)
	for i in 3:
		nails().throw(at + normal * 0.6, (normal + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1))) * randf_range(3.0, 7.0))


func _slaps() -> void:
	Sfx.play_def(slaps_sound, _f.global_position, 1.0, _f.voice)
	_airs = -7.0
	_sound_in = 0.9
	puffs().ring(_f.global_position, 12, 7.5, 0.95, 0.6)
	for i in 7:
		var a := randf() * TAU
		nails().throw(_f.global_position + Vector3(cos(a) * 0.9, 0.35, sin(a) * 0.9), Vector3(cos(a) * randf_range(2, 5), randf_range(2.5, 5.5), sin(a) * randf_range(2, 5)))


func _wheezes(delta: float) -> void:
	_sound_in -= delta
	if _sound_in <= 0.0:
		_sound_in = randf_range(0.8, 1.1)
		Sfx.play_def(wheezes_sound, mouth.global_position, 1.0, _f.voice * randf_range(0.9, 1.1))
		puffs().puff(mouth.global_position, -mouth.global_basis.z.normalized() * 1.6 + Vector3.UP * 0.6, 0.30, 0.5)


# Dead he's only a skin: it falls where he was, and his nails spill out.
func _dies() -> void:
	var had := clampf(_air + 0.5, 0.0, 1.5)
	var at: Vector3 = to_global(_mix(MIDDLE))
	for i in int(had * 9.0):
		var a := TAU * randf()
		puffs().puff(at + Vector3(cos(a), randf_range(-0.6, 0.6), sin(a)) * 0.8, Vector3(cos(a), randf_range(-0.3, 0.8), sin(a)) * randf_range(3.0, 7.0), 0.9, 0.6)
	nails().pour(at, spills)
	_flying = 0.0
	_air = -1.0
	_squash = 0.0
	strain = 0.0
	_vel = Vector3.ZERO
	_put(0.0)
	global_transform = Transform3D(Basis(Vector3.UP, _f.global_rotation.y) * Basis.from_euler(Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))), Vector3(at.x, maxf(at.y - 0.6, _f.global_position.y + 0.15), at.z))
	force_update_transform()
	_leaves()
