class_name Gun
extends Node3D
## Hitscan gun driven by a WeaponStats resource. Viewmodel reacts to movement,
## learnable recoil pattern, muzzle flash, tracers, casings and bullet holes.

signal fired
signal hit_confirmed(result: HitResult)
## Every shot, for debug overlays: the real ray (camera to end point).
signal shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool)

@export var stats: WeaponStats
@export var player: Player
@export var rest_position := Vector3(0.32, -0.28, -0.55)
@export var aim_position := Vector3(0.0, -0.19, -0.45)   ## viewmodel spot when aiming down sights

@onready var model: Node3D = $Model
@onready var muzzle: Node3D = $Model/Muzzle
@onready var eject_port: Node3D = $Model/Eject
@onready var flash: MeshInstance3D = $Model/Muzzle/Flash
@onready var flash_light: OmniLight3D = $Model/Muzzle/FlashLight

var _cooldown := 0.0
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _flash_time := 0.0
var _shot_index := 0
var _since_shot := 99.0
var _sprint_pose := 0.0
## 0 = hip, 1 = fully aimed down sights (camera, player and HUD read this).
var aim_amount := 0.0


func _ready() -> void:
	model.position = rest_position
	flash.visible = false
	flash_light.visible = false
	# Inert when opened on its own in the editor / without a player.
	set_physics_process(player != null and stats != null)
	set_process(player != null)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_since_shot += delta
	if _since_shot > stats.pattern_reset_time:
		_shot_index = 0
	if Input.is_action_pressed("fire") and _cooldown <= 0.0 and player.can_fire() \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cooldown = 1.0 / stats.fire_rate
		shoot()


func _process(delta: float) -> void:
	# (No mouse-capture check: the Lab / console pause the game, which stops this.)
	var want_aim := stats != null and stats.ads_enabled and Input.is_action_pressed("aim") and not player.sprinting
	aim_amount = move_toward(aim_amount, 1.0 if want_aim else 0.0, delta / maxf(stats.ads_time if stats != null else 0.1, 0.01))
	var steady := 1.0 - aim_amount * 0.85
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	_flash_time -= delta
	flash.visible = _flash_time > 0.0
	flash_light.visible = flash.visible

	var on_floor := player.is_on_floor()
	var hspeed := player.get_horizontal_speed()
	var grounded := on_floor and not player.sliding

	# Walk bob
	if grounded:
		_bob_t += delta * hspeed * 1.1
	var bob_amt := clampf(hspeed / player.run_speed, 0.0, 1.5) if grounded else 0.0
	var bob := Vector3(sin(_bob_t) * 0.012, -absf(cos(_bob_t)) * 0.012, 0.0) * bob_amt

	# Airborne float, landing dip, dash pull-back
	var air_off := 0.0 if on_floor else clampf(-player.velocity.y * 0.004, -0.05, 0.06)
	var land := player.camera.land_dip * 0.3
	var dash_back := player.dash_flash * 0.1
	var slide_off := Vector3(-0.06, -0.03, 0.0) if player.sliding else Vector3.ZERO
	var sprint_off := Vector3(-0.08, -0.1, 0.05) if player.sprinting else Vector3.ZERO
	var target := rest_position.lerp(aim_position, aim_amount) + (bob + slide_off + sprint_off + Vector3(_sway.x, _sway.y + air_off - land, 0.0)) * steady + Vector3(0.0, 0.0, _kick * (1.0 - aim_amount * 0.5) + dash_back)
	model.position = model.position.lerp(target, 1.0 - exp(-20.0 * delta))

	# Kick pitches up, lags behind turns, tilts into strafes / slides / wall-runs
	var roll := -Input.get_axis("move_left", "move_right") * 0.06
	if player.sliding:
		roll += 0.25
	if player.sprinting:
		roll += 0.35
	if player.wallrunning:
		roll += -player.wall_normal.dot(player.global_basis.x) * 0.2
	_sprint_pose = lerpf(_sprint_pose, 1.0 if player.sprinting else 0.0, 1.0 - exp(-12.0 * delta))
	model.rotation.x = _kick * 2.5 + air_off * 1.5 - _sprint_pose * 0.35
	model.rotation.y = lerpf(model.rotation.y, -_sway.x * 2.0, 1.0 - exp(-15.0 * delta))
	model.rotation.z = lerpf(model.rotation.z, roll, 1.0 - exp(-10.0 * delta))


func add_sway(rel: Vector2) -> void:
	_sway = (_sway + Vector2(-rel.x, rel.y) * 0.0005).limit_length(0.07)


func shoot() -> void:
	var i := _shot_index
	_shot_index += 1
	_since_shot = 0.0

	var spread := lerpf(stats.spread_first, stats.spread_max, clampf(float(i) / float(stats.spread_ramp_shots), 0.0, 1.0))
	spread *= lerpf(1.0, stats.ads_spread_mult, aim_amount)
	if not player.is_on_floor():
		spread += stats.spread_air

	var cam := player.camera
	var origin := cam.global_position
	var b := cam.global_basis
	var dir := (-b.z + b.x * randf_range(-spread, spread) + b.y * randf_range(-spread, spread)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * stats.max_range)
	query.collision_mask = 1   # world + targets, not casings
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var end_point := origin + dir * stats.max_range
	if not hit.is_empty():
		end_point = hit["position"]
		var collider: Object = hit["collider"]
		if collider is Target:
			var result := (collider as Target).take_hit(stats.damage, end_point)
			Fx.impact(end_point, Color(1.0, 0.85, 0.4), 1.5)
			hit_confirmed.emit(result)
		else:
			Fx.impact(end_point)
			Fx.bullet_hole(end_point, hit["normal"])

	var hit_target := not hit.is_empty() and hit["collider"] is Target
	shot.emit(origin, end_point, hit_target, not hit.is_empty() and not hit_target)
	Fx.tracer(muzzle.global_position, end_point)
	Fx.casing(eject_port.global_position, b, player.velocity)

	# Recoil pattern: straight climb for the first shots, then a sideways S-wiggle.
	var climb := stats.recoil_climb if i < stats.recoil_climb_shots else stats.recoil_climb * stats.recoil_late_climb_scale
	climb *= lerpf(1.0, stats.ads_recoil_mult, aim_amount)
	var wiggle := sin(float(i) * 0.7) * stats.recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	cam.add_recoil(climb, wiggle)
	cam.add_trauma(stats.shake_per_shot)

	_kick = 0.09
	_flash_time = 0.045
	flash.rotation.z = randf() * TAU
	flash.scale = Vector3(randf_range(0.8, 1.3), randf_range(0.8, 1.3), randf_range(1.8, 2.8))
	fired.emit()
