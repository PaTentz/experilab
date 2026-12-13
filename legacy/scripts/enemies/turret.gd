class_name Turret
extends StaticBody3D
## Test fixture: tracks the player and lobs slow glowing shots on a fixed
## rhythm, with a visible wind-up so you can time dodges and parries.

@export var active := true   ## the turret shoots at you
@export var fire_interval := 1.8   ## seconds between shots
@export var windup := 0.4               ## seconds its head swells and glows before each shot
@export var projectile_speed := 16.0   ## how fast its shots fly, in m/s
@export var projectile_damage := 12.0   ## damage of each shot
@export var projectile_radius := 0.3   ## how big its shots are, in metres
@export var max_range := 55.0   ## it only shoots when you're within this many metres
@export var turn_speed := 5.0   ## how fast it turns to follow you
## The encounter director places this kind at its set-piece spots (off: none; ones a level
## places by hand still stand).
@export var encounters_on := true

@onready var head: Node3D = $Head
@onready var muzzle: Node3D = $Head/Muzzle
@onready var ball: MeshInstance3D = $Head/Ball

var _timer := 0.0
var kind := "turret"   ## its Foes kind (FoeDef id)
var puppet := false   ## online, a friend's PC: a copy of the host's turret (Net turns it; it never shoots)
var net_id := 0
var _charge := 0.0
var _ball_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("turrets")
	add_to_group("foes")
	_timer = fire_interval * randf_range(0.5, 1.0)
	_ball_mat = (ball.material_override as StandardMaterial3D).duplicate()
	ball.material_override = _ball_mat


func _physics_process(delta: float) -> void:
	if puppet:
		return
	var player := Players.nearest_target(global_position)   # (online: friends too)
	if player == null or not active:
		_set_charge(0.0)
		return
	var aim_at := player.global_position + Vector3.UP * 1.0
	var to := aim_at - head.global_position
	if to.length() > max_range:
		_set_charge(0.0)
		return
	# Smoothly turn the head toward the player.
	var want := Basis.looking_at(to.normalized(), Vector3.UP)
	head.global_basis = head.global_basis.slerp(want, 1.0 - exp(-turn_speed * delta)).orthonormalized()

	_timer -= delta
	_set_charge(clampf(1.0 - _timer / windup, 0.0, 1.0))
	if _timer <= 0.0:
		_timer = fire_interval
		if _can_see(player, aim_at):
			_fire(aim_at)


func _can_see(player: Node3D, aim_at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(muzzle.global_position, aim_at)
	q.collision_mask = 1 | 4   # world + player (layer value 4)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == player


func _fire(aim_at: Vector3) -> void:
	var p := Projectile.new()
	p.velocity = (aim_at - muzzle.global_position).normalized() * projectile_speed
	p.damage = projectile_damage
	p.radius = projectile_radius
	p.source = self
	get_tree().current_scene.add_child(p)
	p.global_position = muzzle.global_position


func _set_charge(c: float) -> void:
	_charge = c
	ball.scale = Vector3.ONE * (1.0 + c * 0.35)
	_ball_mat.emission_energy_multiplier = 0.5 + c * 4.0


## (Online) It can't be hurt or die: always standing, full health; its glow rides in net_extra.
func net_status() -> Vector3:
	return Vector3(0.0, 1.0, 0.0)


func net_apply(_dead: bool, _health_left: float, _glow: float) -> void:
	pass


## (Online) Where its head points and how charged it is, for friends' copies.
func net_extra() -> PackedFloat32Array:
	var q := head.global_basis.get_rotation_quaternion()
	return PackedFloat32Array([q.x, q.y, q.z, q.w, _charge])


func net_show(extra: PackedFloat32Array) -> void:
	if extra.size() >= 5:
		head.global_basis = Basis(Quaternion(extra[0], extra[1], extra[2], extra[3]).normalized())
		_set_charge(extra[4])
