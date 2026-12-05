class_name Turret
extends StaticBody3D
## Test fixture: tracks the player and lobs slow glowing shots on a fixed
## rhythm, with a visible wind-up so you can time dodges and parries.

@export var active := true
@export var fire_interval := 1.8
@export var windup := 0.4               ## head swells and glows this long before each shot
@export var projectile_speed := 16.0
@export var projectile_damage := 12.0
@export var projectile_radius := 0.3
@export var max_range := 55.0
@export var turn_speed := 5.0

@onready var head: Node3D = $Head
@onready var muzzle: Node3D = $Head/Muzzle
@onready var ball: MeshInstance3D = $Head/Ball

var _timer := 0.0
var _ball_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("turrets")
	_timer = fire_interval * randf_range(0.5, 1.0)
	_ball_mat = (ball.material_override as StandardMaterial3D).duplicate()
	ball.material_override = _ball_mat


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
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
	ball.scale = Vector3.ONE * (1.0 + c * 0.35)
	_ball_mat.emission_energy_multiplier = 0.5 + c * 4.0
