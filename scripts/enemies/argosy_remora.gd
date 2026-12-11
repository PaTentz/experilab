class_name ArgosyRemora
extends CharacterBody3D
## A small flier that drops from ARGOSY's belly in the storm (phase 2): a little copy of it,
## edged orange. It drifts toward you, glows, then darts at you. A couple of bullets or one
## cut kill it. It gives up after a while (life).
## Layer 1 (bullets, cuts and the hook see it), mask 0: it flies through everything.

var boss: Node
var hp := 40.0
var life := 24.0
var speed := 10.0              ## (these come from ARGOSY: Lab > ARGOSY, Storm)
var dart_speed := 22.0
var damage := 8.0
var dead := false

var _mesh: MeshInstance3D
var _vel := Vector3.ZERO
var _dart_t := 0.0             ## darting at you: seconds left
var _next_dart := 2.5
var _heat := 0.0
var _hit_cd := 0.0
var _flap := randf() * TAU
var _wob := randf() * TAU

const SIZE := 0.14


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("argosy_remoras")
	top_level = true
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.0
	cs.shape = s
	add_child(cs)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = Argosy.ray_mesh()
	_mesh.material_override = Argosy.ray_material()
	_mesh.scale = Vector3.ONE * SIZE
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.set_instance_shader_parameter("edge", Color(1.0, 0.55, 0.2, 1.0))
	add_child(_mesh)


func get_hit_capsule() -> Array:
	return [global_position, global_position + Vector3.UP * 0.05, 1.0]


func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if dead:
		return r
	r.damage = amount
	hp -= amount
	_mesh.set_instance_shader_parameter("tint", Color(1, 1, 1, 0.8))
	create_tween().tween_method(func(a: float) -> void: _mesh.set_instance_shader_parameter("tint", Color(1, 1, 1, a)), 0.8, 0.0, 0.12)
	if hp <= 0.0:
		r.killed = true
		die()
	else:
		Fx.damage_number(at, amount, false, 0.7)
	return r


func take_punch(amount: float, at: Vector3) -> HitResult:
	return take_hit(amount * 3.0, at)


func _physics_process(delta: float) -> void:
	if dead:
		return
	life -= delta
	_hit_cd -= delta
	if life <= 0.0:
		die()
		return
	var p := Players.nearest_target(global_position)
	if p == null:
		return
	var me := p.global_position + Vector3.UP * 1.0
	if _dart_t > 0.0:
		_dart_t -= delta
	else:
		_next_dart -= delta
		_wob += delta * 1.7
		var around := Vector3(sin(_wob), 0.35 * sin(_wob * 1.3), cos(_wob)) * 6.0
		var to := me + around - global_position
		_vel = _vel.lerp(to.normalized() * minf(to.length() * 2.0, speed), 1.0 - exp(-3.0 * delta))
		_heat = clampf(1.0 - _next_dart / 0.8, 0.0, 1.0)
		if _next_dart <= 0.0:
			_dart_t = 0.9
			_next_dart = randf_range(2.6, 3.6)
			_vel = (me - global_position).normalized() * dart_speed
	global_position += _vel * delta
	# looks: face where it flies, flap, glow hot before a dart
	_flap += delta * (9.0 if _dart_t > 0.0 else 5.0)
	if _vel.length_squared() > 0.5:
		var f := _vel.normalized()
		global_basis = Basis.looking_at(f, Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT)
	_mesh.set_instance_shader_parameter("flap", sin(_flap) * 3.0)
	_mesh.set_instance_shader_parameter("glow", 1.0 + 3.0 * (_heat if _dart_t <= 0.0 else 1.0))
	# touching you
	if _hit_cd <= 0.0 and global_position.distance_to(me) < 1.4:
		_hit_cd = 0.8
		p.take_hit(damage, _vel.normalized(), "argosy remora")
		_dart_t = 0.0
		_vel = -_vel.normalized() * 8.0


func die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	Fx.kill_burst(global_position, Color(1.0, 0.55, 0.2))
	queue_free()


## Online: what the friends' games need to build their copy of this remora (NetLook props).
func net_spawn() -> Dictionary:
	return {}


## Online: a friend's copy, built on their copy of ARGOSY. It sleeps there.
static func net_make(o: Node3D, _d: Dictionary) -> Node3D:
	var r := ArgosyRemora.new()
	r.boss = o
	return r
