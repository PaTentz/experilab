@tool
class_name DeepmouthRig
extends Node3D
## The Deepmouth's body: a ring of old stones full of black water, carried by eels. To throw, it tips its mouth toward
## you and the water stays in it. What looks up out of the water is in its shader (deep_water.gdshader).

@export_group("Pose")
## Its mouth tipped toward you, 0..1.
@export_range(0.0, 1.0) var aim := 0.0
## What's in the water comes up, 0..1.
@export_range(0.0, 1.0) var rise := 0.0
## The water bulges: an egg sack is about to come out, 0..1.
@export_range(0.0, 1.0) var swell := 0.0
## Its eels can't hold it, 0..1 (something hatched inside it).
@export_range(0.0, 1.0) var limp := 0.0
@export_group("How it moves")
## How far it tips its mouth toward you when it throws, in degrees. 90 = it looks straight at you.
@export_range(0.0, 110.0, 1.0) var tips := 74.0
## How far it rocks as it walks, in degrees.
@export_range(0.0, 20.0, 0.5) var rocks := 5.0
## How far down what looks at you is while nothing happens, in metres. More = you barely see it.
@export_range(0.6, 10.0, 0.05) var eye_far := 3.6
## How far down it is as it throws, in metres. Less = it fills the well.
@export_range(0.6, 10.0, 0.05) var eye_near := 1.15
## Seconds between its blinks (about).
@export_range(0.5, 20.0, 0.5) var blinks_every := 4.0

@export_group("Its death")
## Its ring comes apart and the stones fall. Off = it's just gone.
@export var falls_apart := true
## Seconds the stones lie there before they shrink away.
@export_range(0.2, 30.0, 0.1) var lies_for := 4.0
## Its water lies on the floor a moment, still as deep. Off = it doesn't.
@export var spills := true
## Its eels slide off, each its own way. Off = they don't.
@export var eels_leave := true
## The sound of a stone landing.
@export var knock: SoundDef
## Its water coming out. Empty = nothing to see.
@export var splash: BurstLook

const CHUNKS := 5     ## (the pieces it comes apart in: tools/bodies/deepmouth.js)
const CHUNK := "res://assets/models/deepmouth/chunk_%d.res"
const FOOT := 1.0   ## (the ring stands this high on its eels)

var _f: Fighter
var _t := 0.0
var _tip := 0.0
var _blink := 2.0
var _shut := 0.0
var _rock := Vector2.ZERO
var _shake := 0.0

@onready var ring: Node3D = $Ring
@onready var water: MeshInstance3D = $Ring/Water
@onready var eels: LegSkirt = $Eels


func _ready() -> void:
	_t = randf() * 30.0
	_blink = randf_range(0.5, 1.5) * blinks_every
	_f = Fighter.over(self)
	water.set_instance_shader_parameter(&"shift", randf() * 20.0)
	if _f != null:
		_f.died.connect(fall)
	for i in CHUNKS if falls_apart and not Engine.is_editor_hint() else 0:   # (read as it dies, they'd stop the game)
		BackgroundReader.ask(CHUNK % (i + 1), true)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or (_f != null and _f.situation == &"dead"):
		return
	_t += delta
	_tip = lerpf(_tip, aim, 1.0 - exp(-9.0 * delta))
	var fast := eels._go.length() if eels != null else 0.0
	var walk := clampf(fast / 8.0, 0.0, 1.0)
	var step := eels.gait * TAU if eels != null else 0.0
	_rock = _rock.lerp(Vector2(sin(step * 2.0), cos(step)) * walk, 1.0 - exp(-14.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	var tilt := deg_to_rad(tips) * _tip
	var sway := deg_to_rad(rocks)
	var b := Basis(Vector3.RIGHT, -tilt - limp * 0.5 + _rock.x * sway * 0.5 + sin(_t * 0.9) * 0.012)
	b = b * Basis(Vector3.BACK, _rock.y * sway + sin(_t * 1.3) * 0.015 + limp * (0.35 + 0.10 * sin(_t * 23.0)))
	b = b * Basis(Vector3.UP, sin(_t * 41.0) * 0.05 * swell)
	ring.basis = b
	ring.position = Vector3(0.0, FOOT + 0.05 * sin(_t * 1.1) + 0.035 * absf(_rock.x) + 0.34 * _tip - 0.42 * limp, 0.14 * _tip)
	_blink -= delta
	if _blink <= 0.0:
		_blink = randf_range(0.5, 1.5) * blinks_every
	_shut = move_toward(_shut, 1.0 if _blink < 0.13 else 0.0, delta * 9.0)
	water.set_instance_shader_parameter(&"deep", lerpf(eye_far, eye_near, smoothstep(0.0, 1.0, rise)))
	water.set_instance_shader_parameter(&"shut", maxf(_shut, limp * 0.75))
	water.set_instance_shader_parameter(&"swell", swell)


## Dead: nothing holds its stones together, its water comes out and its eels leave.
func fall() -> void:
	if not is_inside_tree():
		return
	var k := global_basis.get_scale().x
	var at := ring.global_transform.orthonormalized()
	var v := _f.velocity if _f != null else Vector3.ZERO
	if spills and splash != null:
		Fx.kill_burst(water.global_position, Color(0.05, 0.09, 0.09), splash)
	if falls_apart:
		for i in CHUNKS:
			var a := (i + 0.5) / CHUNKS * TAU
			var mid := Vector3(cos(a) * 0.78, 0.66, sin(a) * 0.78)
			var rb := LoosePiece.make(Transform3D(at.basis, ring.global_transform * mid), 30.0, lies_for, k, 0.1)
			var m := MeshInstance3D.new()
			m.mesh = BackgroundReader.now(CHUNK % (i + 1))
			m.scale = Vector3.ONE * k
			rb.add_child(m)
			for s: float in [-0.36, 0.0, 0.36]:
				var b := BoxShape3D.new()
				b.size = Vector3(0.34, 1.28, 0.42) * k
				var e := a + s
				rb.shape(b, Transform3D(Basis(Vector3.UP, -e), (Vector3(cos(e) * 0.86, 0.68, sin(e) * 0.86) - mid) * k))
			rb.clangs(knock, randf_range(0.8, 1.2))
			var out := at.basis * Vector3(cos(a), 0.0, sin(a))
			rb.linear_velocity = v * 0.4 + out * randf_range(0.8, 2.0) + Vector3.UP * randf_range(0.0, 1.0)
			rb.angular_velocity = out.cross(Vector3.UP) * -randf_range(0.8, 2.2)
	if spills or eels_leave:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 3.0, Layers.SOLID))
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:   # (over nothing there's no floor to lie on)
			var left := DeepmouthRemains.new()
			var on: Node = hit["collider"] if hit["collider"] is AnimatableBody3D else Fx.world()   # (a moving floor takes it along)
			on.add_child(left)
			left.take(eels, water, hit["position"], spills, eels_leave)


## Settings of its own inside it (Fighter.lab_parts).
func lab_parts() -> Array:
	return Fighter.burst_parts(splash, "splash", "splash sparks")
