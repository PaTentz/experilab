extends Node3D
## Hitscan auto-rifle with a viewmodel that reacts to everything you do,
## a learnable recoil pattern, muzzle flash, tracers, shell casings and bullet holes.
## Lives under the player's camera.

const Fx := preload("res://scripts/fx.gd")

var player
var camera: Camera3D

# ---- Tuning ----
var damage := 22.0
var fire_rate := 10.0           ## shots per second
var spread_first := 0.002       ## first shot is laser accurate
var spread_max := 0.012         ## spread after ~6 shots of a spray
var spread_air := 0.008         ## extra spread while airborne
var max_range := 250.0
var recoil_climb := 0.012       ## camera kick up per shot (radians)
var recoil_wiggle := 0.006      ## side-to-side drift later in the spray

const REST := Vector3(0.32, -0.28, -0.55)

var _cooldown := 0.0
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _flash_time := 0.0
var _shot_index := 0
var _since_shot := 99.0
var _model: Node3D
var _muzzle: Node3D
var _eject: Node3D
var _flash: MeshInstance3D
var _flash_light: OmniLight3D


func _ready() -> void:
	_model = Node3D.new()
	_model.position = REST
	add_child(_model)
	_part(Vector3(0.14, 0.18, 0.5), Vector3(0, 0, 0), Color(1.0, 0.45, 0.15))       # body
	_part(Vector3(0.08, 0.08, 0.35), Vector3(0, 0.03, -0.38), Color(0.25, 0.25, 0.35)) # barrel
	_part(Vector3(0.1, 0.2, 0.12), Vector3(0, -0.16, 0.12), Color(0.3, 0.3, 0.4))     # grip
	_part(Vector3(0.06, 0.06, 0.2), Vector3(0, 0.12, 0.0), Color(0.3, 0.9, 1.0))      # sight

	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.03, -0.58)
	_model.add_child(_muzzle)

	_eject = Node3D.new()
	_eject.position = Vector3(0.08, 0.05, -0.05)
	_model.add_child(_eject)

	_flash = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	_flash.mesh = s
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.9, 0.4)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash.material_override = fm
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	_muzzle.add_child(_flash)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.8, 0.4)
	_flash_light.omni_range = 5.0
	_flash_light.light_energy = 3.0
	_flash_light.visible = false
	_muzzle.add_child(_flash_light)


func _part(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	_model.add_child(m)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_since_shot += delta
	if _since_shot > 0.25:
		_shot_index = 0   # pattern resets when you let go
	if Input.is_action_pressed("fire") and _cooldown <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cooldown = 1.0 / fire_rate
		_shoot()


func _process(delta: float) -> void:
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	_flash_time -= delta
	_flash.visible = _flash_time > 0.0
	_flash_light.visible = _flash.visible

	var on_floor: bool = player.is_on_floor()
	var sliding: bool = player.sliding
	var hspeed: float = player.get_horizontal_speed()
	var grounded := on_floor and not sliding

	# Walk bob
	if grounded:
		_bob_t += delta * hspeed * 1.1
	var bob_amt := clampf(hspeed / 9.5, 0.0, 1.5) if grounded else 0.0
	var bob := Vector3(sin(_bob_t) * 0.012, -absf(cos(_bob_t)) * 0.012, 0.0) * bob_amt

	# Airborne: gun floats up when falling, dips when rising
	var air_off := 0.0
	if not on_floor:
		air_off = clampf(-player.velocity.y * 0.004, -0.05, 0.06)
	var land: float = player.land_dip * 0.3
	var dash_back: float = player.dash_flash * 0.1

	var slide_off := Vector3(-0.06, -0.03, 0.0) if sliding else Vector3.ZERO
	var target := REST + bob + slide_off + Vector3(_sway.x, _sway.y + air_off - land, _kick + dash_back)
	_model.position = _model.position.lerp(target, 1.0 - exp(-20.0 * delta))

	# Rotation: kick pitches up, lags behind turns, tilts into strafes / slides / wall-runs
	var input_x := Input.get_axis("move_left", "move_right")
	var roll := -input_x * 0.06
	if sliding:
		roll += 0.25
	if player.wallrunning:
		roll += -player._wall_normal.dot(player.global_basis.x) * 0.2
	_model.rotation.x = _kick * 2.5 + air_off * 1.5
	_model.rotation.y = lerpf(_model.rotation.y, -_sway.x * 2.0, 1.0 - exp(-15.0 * delta))
	_model.rotation.z = lerpf(_model.rotation.z, roll, 1.0 - exp(-10.0 * delta))


func add_sway(rel: Vector2) -> void:
	_sway = (_sway + Vector2(-rel.x, rel.y) * 0.0005).limit_length(0.07)


func _shoot() -> void:
	var i := _shot_index
	_shot_index += 1
	_since_shot = 0.0

	var spread := lerpf(spread_first, spread_max, clampf(float(i) / 6.0, 0.0, 1.0))
	if not player.is_on_floor():
		spread += spread_air

	var fx = Fx.instance
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var b := camera.global_basis
	var dir := (-b.z + b.x * randf_range(-spread, spread) + b.y * randf_range(-spread, spread)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range)
	query.collision_mask = 1   # world + targets, not casings
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)

	var end_point := origin + dir * max_range
	if not hit.is_empty():
		end_point = hit["position"]
		var normal: Vector3 = hit["normal"]
		var col = hit["collider"]
		if col != null and col.has_method("take_hit"):
			var res: Dictionary = col.take_hit(damage, end_point)
			fx.impact(end_point, Color(1.0, 0.85, 0.4), 1.5)
			var hud = get_tree().get_first_node_in_group("hud")
			if hud != null:
				hud.on_hit(res["killed"], res["crit"])
		else:
			fx.impact(end_point)
			fx.bullet_hole(end_point, normal)

	fx.tracer(_muzzle.global_position, end_point)
	fx.casing(_eject.global_position, camera.global_basis, player.velocity)

	# Recoil pattern: straight climb for the first shots, then a sideways S-wiggle.
	var climb := recoil_climb if i < 8 else recoil_climb * 0.35
	var wiggle := sin(float(i) * 0.7) * recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	player.add_recoil(climb, wiggle)
	player.add_trauma(0.12)

	_kick = 0.09
	_flash_time = 0.045
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3(randf_range(0.8, 1.3), randf_range(0.8, 1.3), randf_range(1.8, 2.8))
