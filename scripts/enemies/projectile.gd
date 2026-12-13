class_name Projectile
extends Node3D
## Slow, readable enemy shot. Hurts the player on contact; a parry (Melee)
## flips it to the player's side, faster and stronger, and it then hurts
## targets instead. Moves itself and sweeps its path every physics tick,
## so it never tunnels through anything.

signal parried_shot

const PLAYER_RADIUS := 0.45

var velocity := Vector3.ZERO
var damage := 10.0
var radius := 0.3
var is_parried := false
var parried_by: Player      ## who sent it back (their hitmarker when it lands)
var life := 6.0
var source: Node3D
var label := ""             ## what hit the player, for the recording (default: boss volley / turret)
var glow_light := true      ## off for bullet-hell patterns (dozens of lights get expensive)
var gold := false           ## parry bait: big, slow, golden; worth extra shell cracks when parried
## Online, a friend's PC: a copy of the host's shot. It flies the same way and bursts on walls,
## but hurts nobody (the host's shot does that); parrying it asks the host to parry the real one.
var cosmetic := false
var net_id := 0

static var _mesh: SphereMesh
static var _mat_enemy: StandardMaterial3D
static var _mat_parried: StandardMaterial3D
static var _mat_gold: StandardMaterial3D

var _ball: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("projectiles")
	_init_looks()
	_ball = MeshInstance3D.new()
	_ball.mesh = _mesh
	_ball.material_override = _mat_gold if gold else _mat_enemy
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.scale = Vector3.ONE * radius * 2.0
	add_child(_ball)
	if glow_light:
		_light = OmniLight3D.new()
		_light.light_color = (_ball.material_override as StandardMaterial3D).albedo_color
		_light.omni_range = 3.0
		_light.light_energy = 1.5
		add_child(_light)


## The shared looks (made once).
static func _init_looks() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.5
		_mesh.height = 1.0
		_mesh.radial_segments = 12
		_mesh.rings = 6
		_mat_enemy = _glow(Color(1.0, 0.25, 0.55))
		_mat_parried = _glow(Color(0.3, 0.95, 1.0))
		_mat_gold = _glow(Color(1.0, 0.8, 0.15))


static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.5
	return m


## On your side: sent back (parried), or yours to begin with (KitShot.yours). Warnings, punches,
## guards and blasts leave these alone.
func on_your_side() -> bool:
	return is_parried


## Can a punch or a perfect guard send it back? (Some enemy shots can't be: KitShot.)
func parryable() -> bool:
	return true


## Does the sword's guard stop it?
func blockable() -> bool:
	return true


## Stopped dead (a guard that can't send it back): a puff, gone.
func absorb() -> void:
	_explode(global_position, 0.8)


## Send it back where the player is aiming.
func parry(direction: Vector3, speed_mult: float, damage_mult: float, by: Player = null) -> void:
	if cosmetic:
		Net.parry_shot(net_id, direction, speed_mult, damage_mult)
	is_parried = true
	parried_by = by
	velocity = direction.normalized() * velocity.length() * speed_mult
	damage *= damage_mult
	life = 4.0
	radius *= 1.4
	_ball.material_override = _mat_parried
	_ball.scale = Vector3.ONE * radius * 2.0
	if _light != null:
		_light.light_color = _mat_parried.albedo_color
		_light.light_energy = 3.0
	parried_shot.emit()


## A copy: the host's shot was sent back. Fly the new way, in the parried colour.
func show_parried(new_velocity: Vector3) -> void:
	if not new_velocity.is_finite():
		return
	if not is_parried:
		is_parried = true
		radius *= 1.4
		life = 4.0
		_ball.material_override = _mat_parried
		_ball.scale = Vector3.ONE * radius * 2.0
		if _light != null:
			_light.light_color = _mat_parried.albedo_color
			_light.light_energy = 3.0
	velocity = new_velocity


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	# The wall first: whatever is behind it this tick is out of reach (a thin wall indoors).
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	if source != null and not is_parried and source is CollisionObject3D:
		q.exclude = [(source as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var reach := to
	if not hit.is_empty() and not (hit["collider"] is CharacterBody3D):
		reach = hit["position"]

	if cosmetic:
		pass   # (a copy: the host's shot does the hurting)
	elif is_parried:
		for t: Node in Combat.enemies(get_tree()):
			if not Combat.can_hurt(t):
				continue
			var cap := Combat.hit_capsule(t)
			if _seg_dist(from, reach, cap[0], cap[1]) < radius + float(cap[2]):
				var hit_at := Geometry3D.get_closest_point_to_segment(Combat.center(t), from, reach)
				# Bosses with armor (SPINDL) only crack from parried shots: tell them it was one.
				var result := Combat.strike_bare(t, &"parry", damage, hit_at, 2 if gold else 1)
				if is_instance_valid(parried_by) and result.damage > 0.0:   # the hitmarker is the parrier's
					parried_by.hit_confirmed.emit(result)
				_explode(hit_at, 1.6)
				return
	else:
		Combat.zone_sphere(to, radius)
		for player: Node3D in Players.targets():   # (online, host: friends' stand-ins too)
			var feet := player.global_position
			if _seg_dist(from, reach, feet + Vector3.UP * 0.45, feet + Vector3.UP * 1.35) < radius + PLAYER_RADIUS:
				player.call("take_hit", damage, velocity.normalized(), _source_label())
				queue_free()   # no impact puff: it would fill the camera (the HUD flashes instead)
				return

	if not hit.is_empty() and not (cosmetic and (hit["collider"] as Node).is_in_group("enemies") or cosmetic and (hit["collider"] as Node).is_in_group("turrets")):
		_explode(hit["position"], 1.0)
		return
	global_position = to


func _seg_dist(a1: Vector3, a2: Vector3, b1: Vector3, b2: Vector3) -> float:
	var pts := Geometry3D.get_closest_points_between_segments(a1, a2, b1, b2)
	return pts[0].distance_to(pts[1])


func _explode(at: Vector3, size: float) -> void:
	Fx.impact(at, _ball.material_override.albedo_color.lightened(0.3), size * 2.0)
	queue_free()


func _source_label() -> String:
	if label != "":
		return label
	if source == null or not is_instance_valid(source):
		return "projectile"
	return "boss volley" if source.is_in_group("boss") else "turret"
