@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name ChoirRig
extends Node3D
## The Choir's body: a glass bell that swims like a jellyfish, squeezing its rim together. To sing it tips its
## mouth toward you, and the note grows in it. It dies in shards. What bends is in its shaders (choir_*.gdshader).

@export_group("Pose")
## The note growing in it, 0..1: it lights up from inside, its hair blows apart.
@export_range(0.0, 1.0) var sing := 0.0
## Its mouth tipped toward you, 0..1.
@export_range(0.0, 1.0) var aim := 0.0
## Hanging limp, 0..1 (knocked out of it).
@export_range(0.0, 1.0) var limp := 0.0
@export_group("Swimming")
## How many times a second it squeezes while it hangs still.
@export_range(0.0, 4.0, 0.05) var beat := 0.45
## How much faster it squeezes for each metre a second it flies.
@export_range(0.0, 0.5, 0.005) var beat_with_speed := 0.06
## How hard it squeezes. 0 = its rim keeps still.
@export_range(0.0, 2.0, 0.05) var squeeze := 1.0
## How far it leans into where it flies, degrees for each metre a second.
@export_range(0.0, 8.0, 0.1) var lean := 2.2
## How far its hair trails behind it. 0 = it hangs straight down.
@export_range(0.0, 3.0, 0.05) var trailing := 1.0
## How far it can tip its mouth toward you, degrees (90 = it looks straight at you from your own height).
@export_range(0.0, 120.0, 1.0) var tips := 78.0

const MIDDLE := 1.3   ## (it turns round this height)

var _f: Fighter
var _t := 0.0
var _phase := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _trail := Vector3.ZERO
var _tip := Basis.IDENTITY
var _skin: Array[GeometryInstance3D] = []

@onready var tip: Node3D = $Tip
@onready var hair: GeometryInstance3D = $Tip/Bell/Hair
@onready var glass: Node3D = $Tip/Bell/Glass
@onready var mouth: Node3D = $Tip/Bell/Mouth
@onready var shards: Node3D = $Tip/Bell/Shards
@onready var grain: Node3D = $Tip/Bell/Grain


func _ready() -> void:
	_t = randf() * 20.0
	_phase = randf()
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())
	process_physics_priority = 1   # (after its fighter moved)
	for m: GeometryInstance3D in [$Tip/Bell/Glass, $Tip/Bell/Mouth, $Tip/Bell/Threads, $Tip/Bell/Hair]:
		_skin.append(m)
	hair.set_instance_shader_parameter(&"shift", _t)
	shards.visible = false
	if _f != null:
		_f.died.connect(shatter)


## It's glass: whatever killed it, it goes in shards and loose teeth (they're already in there, hidden).
func shatter() -> void:
	glass.visible = false
	mouth.visible = false
	grain.visible = false
	shards.visible = true


func _process(delta: float) -> void:
	_pose(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		if _f.situation == &"dead":
			return
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	var at := global_position
	if _was == Vector3.INF or at.distance_to(_was) > 4.0:   # (put somewhere else)
		_was = at
	_vel = _vel.lerp((at - _was) / maxf(delta, 0.001), 1.0 - exp(-5.0 * delta))
	_was = at
	_pose(delta)


func _pose(delta: float) -> void:
	_t += delta
	_phase = fposmod(_phase + (beat + _vel.length() * beat_with_speed) * delta, 1.0)
	# A quick squeeze, a slow letting go; blown up wide as it fills, then pressed out.
	var swim := (smoothstep(0.0, 0.28, _phase) * (1.0 - smoothstep(0.28, 1.0, _phase))) * squeeze * (1.0 - limp)
	var s := lerpf(swim, -0.55 * sing + sin(_t * 46.0) * 0.035 * sing, clampf(sing * 1.6, 0.0, 1.0))
	# Leaning the way it goes, its crown first; singing, its mouth turned to you.
	var want := Basis.IDENTITY
	var flat := Vector3(_vel.x, 0.0, _vel.z)
	if flat.length() > 0.3:
		want = Basis(Vector3.UP.cross(flat).normalized(), minf(deg_to_rad(lean) * flat.length(), 0.9))
	want = Basis(Vector3(cos(_t * 0.7), 0.0, sin(_t * 0.9)).normalized(), 0.07) * want
	if aim > 0.0 and _f != null and _f.target != null and is_instance_valid(_f.target):
		var to := _f.target.global_position + Vector3.UP * 0.9 - tip.global_position
		var side := Vector3.DOWN.cross(to)
		if side.length() > 0.05:
			want = want.slerp(Basis(side.normalized(), minf(Vector3.DOWN.angle_to(to), deg_to_rad(tips))), aim)
	if limp > 0.0:
		want = want.slerp(Basis(Vector3.RIGHT, 0.5 + sin(_t * 5.0) * 0.08), limp)
	_tip = _tip.slerp(want, 1.0 - exp(-(11.0 if aim > 0.0 else 4.0) * delta)).orthonormalized()
	tip.basis = (get_parent() as Node3D).global_basis.orthonormalized().inverse() * _tip if not Engine.is_editor_hint() else _tip
	tip.position.y = MIDDLE + 0.16 * swim
	_trail = _trail.lerp(_vel, 1.0 - exp(-3.0 * delta))
	var down := tip.global_basis.orthonormalized().inverse() * (Vector3.DOWN - _trail * 0.075 * trailing).normalized()
	hair.set_instance_shader_parameter(&"down", down)
	for m in _skin:
		m.set_instance_shader_parameter(&"squeeze", s)
		m.set_instance_shader_parameter(&"lit", sing)
	grain.visible = sing > 0.02 and not shards.visible
	grain.scale = Vector3.ONE * maxf(sing * (1.0 + 0.12 * sin(_t * 31.0)), 0.01)
