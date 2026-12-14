class_name RipShard
extends Node3D
## One piece of health torn out of an enemy (docs/rip_it_out.md): it bursts out of the wound,
## curves to you and heals you when it arrives (Healing.give, reason "rip"). Built by Rip.

var target: Player
var amount := 0.0
var flight_time := 0.25
var size := 0.1
var color := Color(0.62, 0.03, 0.1)
var bulge := Vector3.ZERO   ## how far (and which way) it bursts out before it turns to you
var _t := 0.0
var _from := Vector3.ZERO
var _mesh: MeshInstance3D


func _ready() -> void:
	_from = global_position
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, size, size * 3.0)   # (long along its flight: a streak)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	box.material = mat
	_mesh.mesh = box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	_t += delta
	var k := clampf(_t / maxf(flight_time, 0.01), 0.0, 1.0)
	var to := target.global_position + Vector3.UP * 1.1
	var mid := _from + bulge
	var a := _from.lerp(mid, k)   # (a curve: out of the wound, then in to you)
	var b := mid.lerp(to, k)
	var p := a.lerp(b, k)
	var dir := p - global_position
	global_position = p
	if dir.length_squared() > 0.0001:
		look_at(p + dir, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD)
	if k >= 1.0:
		arrive()


## It reached you: heal (nothing at full health or poisoned), and it's gone.
func arrive() -> void:
	if target != null and is_instance_valid(target) and target.healing != null:
		target.healing.give(amount, "rip")
	queue_free()
