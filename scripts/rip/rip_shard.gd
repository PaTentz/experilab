class_name RipShard
extends Node3D
## One piece of health torn out of an enemy (docs/rip_it_out.md). Straight: it bursts out of the
## wound, curves to you and heals you when it arrives (Healing.give, reason "rip"). Spilled (a slam,
## a death): it arcs to the floor and lies there; come within `magnet` and it drifts to you (only
## while you can use it: at full health it waits); it fades after `floor_time`. Built by Rip.

enum Mode { FLYING, SPILLING, LYING }   ## to you, to the floor, on it

var target: Player
var amount := 0.0
var flight_time := 0.25
var size := 0.1
var color := Color(0.62, 0.03, 0.1)
var bulge := Vector3.ZERO   ## how far (and which way) it bursts out before it turns to you
## Spilled: where on the floor it lands (a Vector3); null = straight to you.
var floor_at: Variant = null
var magnet := 4.0            ## (spilled) how close you must be before it drifts to you
var floor_time := 6.0        ## (spilled) seconds it lies there before it's gone
var _t := 0.0
var _from := Vector3.ZERO
var _mode := Mode.FLYING
var _lay := 0.0              ## (lying) seconds so far
var _mesh: MeshInstance3D


func _ready() -> void:
	_from = global_position
	_mode = Mode.SPILLING if floor_at is Vector3 else Mode.FLYING
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, size, size * 3.0)   # (long along its flight: a streak)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	box.material = mat
	_mesh.mesh = box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


## Lying on the floor, waiting for you.
func lying() -> bool:
	return _mode == Mode.LYING


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	_t += delta
	match _mode:
		Mode.SPILLING:   # an arc from the wound to its spot on the floor
			var k := clampf(_t / 0.3, 0.0, 1.0)
			var to: Vector3 = floor_at
			var p := _from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.9
			_face(p)
			if k >= 1.0:
				_mode = Mode.LYING
				_lay = 0.0
				rotation = Vector3(0.0, randf() * TAU, 0.0)
		Mode.LYING:   # drifts in when you're close (and could use it), fades when its time is up
			_lay += delta
			_mesh.position.y = 0.06 + sin(_lay * 4.0) * 0.03
			var left := floor_time - _lay
			(_mesh.mesh.material as StandardMaterial3D).albedo_color.a = clampf(left, 0.0, 1.0)   # (over its last second)
			if left <= 0.0:
				_lose(amount, "faded")
				queue_free()
			elif _wanted() and global_position.distance_to(target.global_position) <= magnet:
				_mode = Mode.FLYING
				_t = 0.0
				_from = global_position
				bulge = Vector3.UP * 0.4
				_mesh.position.y = 0.0
		Mode.FLYING:
			var k := clampf(_t / maxf(flight_time, 0.01), 0.0, 1.0)
			var to := target.global_position + Vector3.UP * 1.1
			var mid := _from + bulge
			var p := _from.lerp(mid, k).lerp(mid.lerp(to, k), k)   # (a curve: out, then in to you)
			_face(p)
			if k >= 1.0:
				arrive()


## You could use it now (not at full health).
func _wanted() -> bool:
	return target.healing == null or target.health < target.healing.cap() - 0.01


func _face(p: Vector3) -> void:
	var dir := p - global_position
	global_position = p
	if dir.length_squared() > 0.0001:
		look_at(p + dir, Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.FORWARD)


## It reached you: heal (nothing at full health or poisoned), and it's gone.
func arrive() -> void:
	if target != null and is_instance_valid(target) and target.healing != null:
		var blocked: bool = target.conditions != null and target.conditions.heal_blocked()
		var got := target.healing.give(amount, "rip")
		if amount - got > 0.001:
			_lose(amount - got, "blocked" if blocked else "wasted")
	queue_free()


## Health that came out but healed nothing (for the recordings).
func _lose(amt: float, why: String) -> void:
	if target != null and is_instance_valid(target) and target.rip != null:
		target.rip.lose(amt, why)
