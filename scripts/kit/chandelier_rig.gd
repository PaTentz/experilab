@tool
class_name ChandelierRig
extends FleshRig
## The Chandelier's body: ribs hanging by their guts, a head upside down under them, eight arms round it
## with burning fingertips. It swings as it moves; its light falls on the floor under it.

@export_group("Pose")
## Its arms drawn together under it, claws down: it's about to drop.
@export_range(0.0, 1.0) var fold := 0.0
## On the floor, up on its hands.
@export_range(0.0, 1.0) var landed := 0.0
## Flat on the floor, its arms thrown out: open.
@export_range(0.0, 1.0) var limp := 0.0
## How much its flames flare up (the light on the floor with them).
@export_range(0.0, 1.0) var flare := 0.0
@export_group("Light")
## How bright the light under it is while it hangs there: how you know it's over you.
@export var light := 5.0
## ...and while it's about to drop.
@export var light_flare := 22.0

const CORE := Vector3(0, 1.45, 0)
const HEAD := Vector3(0, -0.80, -0.04)
const ARMS := 8
const PIECE := 1.5   ## metres of gut in one piece of it

var _arms: Array[Limb] = []
var _guts: Array[Node3D] = []
var _flames: Array[MeshInstance3D] = []
var _tilt := Vector2.ZERO
var _tilt_v := Vector2.ZERO
var _rope := 1.0   ## how much of its rope there is (it throws it up again after it was cut)
var _mover: HangMover
var _shape: CapsuleShape3D   ## (the rope's part)

@onready var core: Node3D = $Core
@onready var head: Node3D = $Core/Head
@onready var lamp: SpotLight3D = $Core/Under
@onready var rope_part: Node3D = get_node_or_null("Rope")


func _ready() -> void:
	super._ready()
	if _f != null:
		_mover = _f.get_node_or_null("Mover") as HangMover
	if rope_part != null and not Engine.is_editor_hint():
		for c in rope_part.get_children():
			if c is CollisionShape3D:   # (its own, shared only with its box for your shots)
				_shape = (c as CollisionShape3D).shape as CapsuleShape3D


func _build() -> void:
	limbs.clear()
	_arms.clear()
	_flames.clear()
	for i in ARMS:
		var a := Limb.new()
		a.upper = get_node("Arm%d" % i)
		a.lower = get_node("Forearm%d" % i)
		a.foot = get_node("Hand%d" % i)
		a.root = core
		a.upper_length = 0.85
		a.lower_length = 0.85
		_arms.append(a)
		_flames.append(a.foot.get_node("Flames") as MeshInstance3D)
	_guts.clear()
	for n in find_children("Gut*", "MeshInstance3D", false, false):
		_guts.append(n as Node3D)


func _eyes() -> Vector3:
	return core.position + HEAD


func _place_trunk(_gait: float, delta: float) -> void:
	var up := lerpf(lerpf(0.0, -0.30, landed), -0.95, limp)
	if delta > 0.0:   # (it swings under its rope)
		var pull := Vector2(_vel.x, _vel.z)
		_tilt_v += (-(_tilt - pull * 0.028) * 26.0 - _tilt_v * 3.0) * delta
		_tilt += _tilt_v * delta
	var free := (1.0 - landed) * (1.0 - limp)
	core.position = CORE + Vector3(0.0, up + sin(_t * 1.9) * 0.03, 0.0)
	core.rotation = Vector3(-_tilt.y * free + limp * 0.35, sin(_t * 0.5) * 0.12 * free, _tilt.x * free + limp * 0.9 + sin(_t * 1.1) * 0.03)
	head.position = HEAD
	head.rotation = Vector3(0, 0, PI) + Vector3(look.y * 0.8, -look.x, sin(_t * 1.3) * 0.12 + limp * 0.5)
	_place_arms()
	_place_rope(delta)
	lamp.light_energy = lerpf(light, light_flare, flare) * (1.0 - limp) * (0.9 + 0.1 * sin(_t * 17.0) * sin(_t * 5.3))
	lamp.basis = core.basis.inverse() * Basis(Vector3.RIGHT, -PI * 0.5)   # (straight down, however it swings)
	for m in _flames:
		m.set_instance_shader_parameter(&"strength", maxf(1.0 + flare * 1.6 - limp, 0.0))


func _place_arms() -> void:
	var xf := _in_rig(core)
	var flat := maxf(landed, limp)
	for i in ARMS:
		var a := TAU * (i + 0.5) / ARMS
		var out := Vector3(sin(a), 0.0, -cos(a))
		var high := i % 2 == 1
		var l := _arms[i]
		l.joint = out * 0.33 + Vector3(0.0, -0.06 if high else -0.22, 0.0)
		var slow := sin(_t * 1.2 + i * 2.1) * 0.06
		var hand := out * (1.22 if high else 1.62) + Vector3.UP * ((0.62 if high else 0.12) + slow)
		var pole := Vector3.DOWN + out * 0.6
		var way := (Vector3.UP + out * 0.25).normalized()   # (which way its fingers point)
		hand = hand.lerp(out * 0.42 + Vector3.UP * (-1.42 + (0.2 if high else 0.0)), fold)
		pole = pole.lerp(out, fold)
		way = way.lerp(Vector3.DOWN + out * -0.15, fold)
		if flat > 0.0:
			var down := out.rotated(Vector3.UP, 0.35 if high else -0.1) * lerpf(1.25, 1.62, limp)
			hand = hand.lerp(xf.affine_inverse() * (Vector3(xf.origin.x, 0.10, xf.origin.z) + down), flat)
			pole = pole.lerp(Vector3.UP + out * 0.5, flat)
			way = way.lerp(out + Vector3.DOWN * 0.1, flat)
		l.pole = pole
		_reach(l, xf * hand, 0.0)
		var y := -(xf.basis * way).normalized()
		var x := xf.basis * Vector3(cos(a), 0.0, sin(a))
		x = (x - y * x.dot(y)).normalized()
		l.foot.transform = Transform3D(Basis(x, y, x.cross(y)), l.foot.position)


# Its guts, from its waist up to what it hangs from.
func _place_rope(delta: float) -> void:
	_rope = 0.0 if _mover != null and _mover.cut() else minf(_rope + delta * 2.8, 1.0)
	var from := _in_rig(core) * Vector3(0.0, 0.62, 0.0)
	var to := from + Vector3.UP * 6.0
	if _mover != null and _mover.anchor != Vector3.ZERO:
		to = global_transform.affine_inverse() * _mover.anchor
	to = from.lerp(to, _rope)
	var all := from.distance_to(to)
	var n := clampi(ceili(all / PIECE), 1, _guts.size())
	for i in _guts.size():
		var g := _guts[i]
		g.visible = i < n and all > 0.1
		if not g.visible:
			continue
		var a := _along(from, to, float(i) / n)
		var b := _along(from, to, float(i + 1) / n)
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		g.transform = Transform3D(Basis(x, y * (a.distance_to(b) / PIECE), x.cross(y)), a)
	if rope_part != null:
		var up := (to - from).normalized() if all > 0.1 else Vector3.UP
		var side := up.cross(Vector3.FORWARD).normalized()
		rope_part.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
		if _shape != null:
			_shape.height = maxf(all, _shape.radius * 2.0 + 0.01)


# A point along its rope (it sways, and hangs slack when it's down).
func _along(from: Vector3, to: Vector3, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3(sin(k * 9.0 + _t * 1.5), 0.0, cos(k * 7.0 + _t * 1.2)) * (0.05 + landed * 0.5) * sin(k * PI)


## It has no legs to walk on: those settings aren't shown for it (LabKitTabs).
func lab_leaves_out() -> Array:
	return ["stride", "stride_per_speed", "step_height", "run_at", "step_sound", "turns_to_run", "look_turn"]
