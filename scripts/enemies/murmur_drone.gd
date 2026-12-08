class_name MurmurDrone
extends CharacterBody3D
## One shard of MURMUR, flying free during its SWARM. A dark glass dart with glowing edges.
## It flocks round the swarm's centre (MURMUR moves that), and sometimes dives at you with a
## few others (glowing hot first). Killing one takes a chunk out of MURMUR's health.
## Pellets shred them (shotgun: one pellet or two each); bullets and cuts take a hit or two.
## Layer 1 (bullets, cuts and the hook see it), mask 0: it flies through everything.

var murmur: Murmur
var hp := 30.0
var max_hp := 30.0
var slot := Vector3.ZERO        ## its place in the flock, relative to the flock's centre (MURMUR turns these)
var diving := false
var dive_dir := Vector3.ZERO
var dive_t := 0.0
var heat := 0.0                 ## 0..1: glows hot before a dive
var dead := false

var _mat: StandardMaterial3D
var _edge: StandardMaterial3D
var _vel := Vector3.ZERO
var _spin := randf() * TAU
var _hit_cd := 0.0
var _mesh: Node3D

const SPEED := 16.0
const DIVE_SPEED := 24.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("murmur_drones")
	top_level = true
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.45
	cs.shape = s
	add_child(cs)
	_mesh = Murmur.shard_mesh(self, 1.25 * (murmur.size if murmur != null else 1.0))
	_mat = _mesh.get_meta("body_mat")
	_edge = _mesh.get_meta("edge_mat")


func get_hit_capsule() -> Array:
	return [global_position, global_position + Vector3.UP * 0.05, 0.45]


func take_hit(amount: float, at: Vector3) -> HitResult:
	if murmur == null or not is_instance_valid(murmur) or dead:
		return HitResult.new()
	return murmur.drone_hit(self, amount, at)


func take_punch(amount: float, at: Vector3) -> HitResult:
	if murmur == null or not is_instance_valid(murmur) or dead:
		return HitResult.new()
	murmur.melee_incoming = true
	var r := murmur.drone_hit(self, amount, at)
	murmur.melee_incoming = false
	return r


func take_hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_punch(amount, at)


## Fly toward `target` (world), flocking; a dive overrides it.
func fly(target: Vector3, delta: float, speed_mult := 1.0) -> void:
	_hit_cd -= delta
	if diving:
		dive_t -= delta
		velocity = dive_dir * DIVE_SPEED * speed_mult
		if dive_t <= 0.0:
			diving = false
	else:
		var to := target - global_position
		var want := to.normalized() * minf(to.length() * 3.0, SPEED * speed_mult)
		_vel = _vel.lerp(want, 1.0 - exp(-4.0 * delta))
		velocity = _vel
	global_position += velocity * delta
	heat = move_toward(heat, 0.0, delta * 1.5) if not diving else 1.0
	_look(delta)
	_contact()


func start_dive(at: Vector3, time: float) -> void:
	diving = true
	dive_dir = (at - global_position).normalized()
	dive_t = time
	_vel = dive_dir * DIVE_SPEED


func _look(delta: float) -> void:
	_spin += delta * 3.0
	var v := velocity if velocity.length_squared() > 0.5 else -global_basis.z
	var fwd := v.normalized()
	var up := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	global_basis = Basis.looking_at(fwd, up).rotated(fwd, sin(_spin) * 0.6)
	var hot := Color(1.0, 0.45, 0.15)
	_edge.emission = murmur.glow_color().lerp(hot, heat) if murmur != null and is_instance_valid(murmur) else hot
	_edge.emission_energy_multiplier = 1.6 + 3.0 * heat


## Touching you: a diving shard hits hard, a drifting one stings.
func _contact() -> void:
	if _hit_cd > 0.0 or murmur == null or not is_instance_valid(murmur):
		return
	var p := murmur.player_node()
	if p == null:
		return
	var d := Geometry3D.get_closest_point_to_segment(global_position, p.global_position + Vector3.UP * 0.4, p.global_position + Vector3.UP * 1.5).distance_to(global_position)
	if d > 0.95 or (not diving and not murmur.can_touch()):
		return
	_hit_cd = 0.6
	var dmg := murmur.dive_damage if diving else murmur.touch_damage
	p.take_hit(dmg, velocity.normalized(), "murmur dive" if diving else "murmur swarm")
	if diving:
		diving = false
		_vel = -dive_dir * 6.0


func flash() -> void:
	_mat.emission_enabled = true
	_mat.emission = Color.WHITE
	_mat.emission_energy_multiplier = 1.5
	var tw := create_tween()
	tw.tween_property(_mat, "emission_energy_multiplier", 0.0, 0.1)


func die() -> void:
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	Fx.kill_burst(global_position, murmur.glow_color() if murmur != null and is_instance_valid(murmur) else Color(1, 0.4, 0.8))
	queue_free()


## Online: what the friends' games need to build their copy of this shard (NetLook props).
func net_spawn() -> Dictionary:
	return {}


## Online: a friend's copy, built on their copy of MURMUR. It sleeps there.
static func net_make(o: Node3D, _d: Dictionary) -> Node3D:
	if not o is Murmur:
		return null
	var d := MurmurDrone.new()
	d.murmur = o as Murmur
	return d
