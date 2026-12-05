extends CharacterBody3D
## Fast first-person controller: run, jump, slide (keeps and builds momentum
## downhill), dash (2 charges, works in the air), wall-run, wall-kick,
## quake-style air control, bunny-hop grace. Also owns camera juice:
## screen shake, FOV punch, tilt/roll, recoil.

const GunScript := preload("res://scripts/gun.gd")

# ---- Tuning (tweak these freely) ----
var walk_speed := 9.5
var ground_accel := 80.0
var ground_decel := 60.0
var overspeed_decel := 18.0     ## how fast extra speed bleeds off on the ground when not sliding
var bhop_grace := 0.12          ## seconds after landing where you lose NO speed (jump again to keep it)
var air_accel := 5.0
var air_wish_cap := 9.0         ## air steering never pushes you past this, but keeps any extra momentum
var jump_velocity := 8.0
var gravity := 24.0
var slide_boost := 5.0
var slide_boost_cooldown := 0.8
var slide_friction := 3.0
var slide_steer := 2.5
var slope_accel := 30.0
var slide_end_speed := 3.0
var slide_jump_bonus := 1.5
var dash_speed := 26.0
var dash_time := 0.13
var dash_exit_speed := 15.0
var dash_charges_max := 2
var dash_recharge := 1.2
var wallrun_min_speed := 7.0
var wallrun_max_time := 1.4
var wallrun_gravity_scale := 0.15
var wall_kick := 7.5            ## push away from the wall on wall-jump
var wall_jump_up := 7.5
var mouse_sens := 0.0022

const STAND_H := 1.8
const SLIDE_H := 0.9
const EYE_STAND := 1.6
const EYE_SLIDE := 0.75
const BASE_FOV := 95.0
const MAX_FOV := 115.0

var spawn_point := Vector3.ZERO
var sliding := false
var wallrunning := false
var dash_charges := 2.0
var dash_flash := 0.0           ## 1.0 right after a dash, fades to 0 (HUD + gun read this)
var land_dip := 0.0

var head: Node3D
var camera: Camera3D
var gun

var _shape: CapsuleShape3D
var _collider: CollisionShape3D
var _dash_timer := 0.0
var _dash_dir := Vector3.ZERO
var _pre_dash_speed := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _slide_boost_cd := 0.0
var _was_on_floor := false
var _air_vy := 0.0
var _ground_time := 0.0
var _wall_normal := Vector3.ZERO
var _wallrun_time := 0.0
var _wallrun_cd := 0.0

var _recoil_pitch := 0.0
var _recoil_yaw := 0.0
var _recoil_hold := 0.0
var _trauma := 0.0
var _shake_t := 0.0
var _noise := FastNoiseLite.new()
var _fov_smooth := BASE_FOV
var _fov_punch := 0.0           ## current punch (eases toward target)
var _fov_punch_target := 0.0    ## set by dash/slide/kick, decays smoothly
var _fov_speed := 0.0           ## smoothed speed used for FOV (ignores the dash spike)
var _dip_vel := 0.0
var _yaw_accum := 0.0
var _carve := 0.0
var _roll := 0.0
var _slide_fx: CPUParticles3D
var _land_fx: CPUParticles3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 4   # layer 3: player (casings ignore it)
	collision_mask = 1    # collide with world only
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	_noise.frequency = 0.5

	_shape = CapsuleShape3D.new()
	_shape.radius = 0.4
	_shape.height = STAND_H
	_collider = CollisionShape3D.new()
	_collider.shape = _shape
	_collider.position.y = STAND_H * 0.5
	add_child(_collider)

	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)

	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.03
	camera.current = true
	# The camera follows the *interpolated* body position every rendered frame
	# (see _process), so it's smooth on any refresh rate while mouse look stays instant.
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	head.add_child(camera)

	gun = GunScript.new()
	gun.player = self
	gun.camera = camera
	camera.add_child(gun)

	_slide_fx = _make_particles(Color(1.0, 0.75, 0.25), 32, false)
	_slide_fx.direction = Vector3(0, 1, 0)
	_slide_fx.spread = 50.0
	_land_fx = _make_particles(Color(0.95, 0.95, 1.0), 20, true)
	_land_fx.spread = 85.0
	_land_fx.initial_velocity_min = 2.0
	_land_fx.initial_velocity_max = 5.0
	_land_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_land_fx.emission_sphere_radius = 0.4

	dash_charges = float(dash_charges_max)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _make_particles(color: Color, amount: int, one_shot: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.4
	p.one_shot = one_shot
	p.explosiveness = 0.95 if one_shot else 0.0
	p.emitting = false
	p.local_coords = false
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.07
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	bm.material = mat
	p.mesh = bm
	p.direction = Vector3.UP
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.position = Vector3(0, 0.05, 0)
	add_child(p)
	return p


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = event.relative
		rotate_y(-rel.x * mouse_sens)
		head.rotation.x = clampf(head.rotation.x - rel.y * mouse_sens, deg_to_rad(-89.0), deg_to_rad(89.0))
		_yaw_accum += rel.x
		gun.add_sway(rel)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := global_basis * Vector3(input.x, 0.0, input.y)
	wish.y = 0.0
	if wish.length_squared() > 0.001:
		wish = wish.normalized()
	else:
		wish = Vector3.ZERO

	var on_floor := is_on_floor()
	var hvel := Vector3(velocity.x, 0.0, velocity.z)

	# --- timers
	if on_floor:
		_coyote = 0.12
		_ground_time += delta
		_wallrun_time = 0.0
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		_ground_time = 0.0
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = 0.13
	_slide_boost_cd = maxf(_slide_boost_cd - delta, 0.0)
	_wallrun_cd = maxf(_wallrun_cd - delta, 0.0)
	dash_charges = minf(dash_charges + delta / dash_recharge, float(dash_charges_max))

	if on_floor and not _was_on_floor:
		_on_land()

	# --- dash start
	if Input.is_action_just_pressed("dash") and dash_charges >= 1.0 and _dash_timer <= 0.0:
		dash_charges -= 1.0
		_dash_timer = dash_time
		_pre_dash_speed = hvel.length()
		wallrunning = false
		if wish != Vector3.ZERO:
			_dash_dir = wish
		else:
			var f := -global_basis.z
			f.y = 0.0
			_dash_dir = f.normalized()
		dash_flash = 1.0
		_punch_fov(8.0)
		add_trauma(0.25)

	if _dash_timer > 0.0:
		# --- dashing: fixed burst, no gravity
		_dash_timer -= delta
		hvel = _dash_dir * dash_speed
		velocity.y = 0.0
		if _dash_timer <= 0.0:
			hvel = _dash_dir * maxf(dash_exit_speed, _pre_dash_speed)
	else:
		# --- slide start / stop
		if on_floor and not sliding and Input.is_action_pressed("slide") and hvel.length() > walk_speed * 0.5:
			hvel = _start_slide(hvel)
		if sliding and (not Input.is_action_pressed("slide") or (on_floor and hvel.length() < slide_end_speed)):
			_try_stand()

		var wall_n := Vector3.ZERO
		if not on_floor:
			wall_n = _find_wall()

		if on_floor:
			wallrunning = false
			if sliding:
				hvel = hvel.move_toward(Vector3.ZERO, slide_friction * delta)
				var n := get_floor_normal()
				hvel += Vector3(n.x, 0.0, n.z) * slope_accel * delta
				if wish != Vector3.ZERO:
					var spd := hvel.length()
					hvel = (hvel + wish * slide_steer * spd * delta).limit_length(spd)
			else:
				var target := wish * walk_speed
				var accel := ground_accel if wish != Vector3.ZERO else ground_decel
				if hvel.length() > walk_speed and hvel.dot(wish) > 0.0:
					# bunny-hop grace: no speed loss right after landing
					accel = overspeed_decel if _ground_time > bhop_grace else 0.0
				hvel = hvel.move_toward(target, accel * delta)
		else:
			var along := hvel - wall_n * hvel.dot(wall_n)
			var can_run := wall_n != Vector3.ZERO and wish != Vector3.ZERO and _wallrun_cd <= 0.0 \
				and _wallrun_time < wallrun_max_time and along.length() > wallrun_min_speed
			if can_run:
				# --- wall-run: stick to the wall, keep speed, barely fall
				if not wallrunning:
					velocity.y = maxf(velocity.y, 2.0)
				wallrunning = true
				_wall_normal = wall_n
				_wallrun_time += delta
				hvel = along.normalized() * maxf(along.length(), hvel.length() * 0.9)
				velocity.y = maxf(velocity.y - gravity * wallrun_gravity_scale * delta, -1.5)
			else:
				if wallrunning:
					_wallrun_cd = 0.2
				wallrunning = false
				if wish != Vector3.ZERO:
					var cur := hvel.dot(wish)
					var add := air_wish_cap - cur
					if add > 0.0:
						hvel += wish * minf(air_accel * air_wish_cap * delta, add)
				velocity.y -= gravity * delta

		# --- jumps (buffered + coyote time), wall-kick in the air
		if _jump_buffer > 0.0:
			if _coyote > 0.0:
				velocity.y = jump_velocity
				_jump_buffer = 0.0
				_coyote = 0.0
				if sliding:
					_force_stand()
					if hvel.length_squared() > 0.01:
						hvel += hvel.normalized() * slide_jump_bonus
			elif wall_n != Vector3.ZERO:
				var keep := maxf(hvel.length(), walk_speed)
				hvel += wall_n * wall_kick
				hvel = hvel.normalized() * maxf(hvel.length(), keep)   # never lose speed on a kick
				velocity.y = wall_jump_up
				wallrunning = false
				_wallrun_cd = 0.3
				_jump_buffer = 0.0
				_punch_fov(4.0)
				add_trauma(0.15)

	velocity.x = hvel.x
	velocity.z = hvel.z
	if not on_floor:
		_air_vy = velocity.y
	_was_on_floor = on_floor
	move_and_slide()

	_slide_fx.emitting = sliding and on_floor and hvel.length() > 5.0

	if global_position.y < -30.0:
		global_position = spawn_point
		velocity = Vector3.ZERO
		reset_physics_interpolation()   # teleport, don't smear


func _process(delta: float) -> void:
	# Real (unscaled) time so shake keeps rattling during hit-stop.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)

	var eye: float = EYE_SLIDE if sliding else EYE_STAND
	head.position.y = lerpf(head.position.y, eye, 1.0 - exp(-16.0 * delta))

	# Landing dip: damped spring (smooth dip + tiny settle instead of a snap)
	var dip_acc := -180.0 * land_dip - 24.0 * _dip_vel
	_dip_vel += dip_acc * delta
	land_dip += _dip_vel * delta

	# FOV: widens gently with sustained speed (the dash burst itself is ignored),
	# plus a short punch that eases in fast and out slow.
	var spd := get_horizontal_speed()
	var fov_src := _pre_dash_speed if _dash_timer > 0.0 else spd
	_fov_speed = lerpf(_fov_speed, fov_src, 1.0 - exp(-5.0 * delta))
	var target_fov := BASE_FOV + clampf((_fov_speed - walk_speed) * 0.8, 0.0, 15.0)
	_fov_smooth = lerpf(_fov_smooth, target_fov, 1.0 - exp(-6.0 * delta))
	_fov_punch = lerpf(_fov_punch, _fov_punch_target, 1.0 - exp(-30.0 * delta))
	_fov_punch_target = lerpf(_fov_punch_target, 0.0, 1.0 - exp(-7.0 * delta))
	camera.fov = minf(_fov_smooth + _fov_punch, MAX_FOV)
	dash_flash = maxf(dash_flash - delta * 4.0, 0.0)

	# Roll: strafe lean + carving into turns at speed + slide lean + lean off walls
	var yaw_rate := _yaw_accum / maxf(delta, 0.0001)
	_yaw_accum = 0.0
	var carve_target := 0.0
	if sliding or spd > walk_speed + 3.0:
		carve_target = clampf(-yaw_rate * 0.00003, -0.12, 0.12)
	_carve = lerpf(_carve, carve_target, 1.0 - exp(-6.0 * delta))
	var input_x := Input.get_axis("move_left", "move_right")
	var tilt := -input_x * deg_to_rad(2.0) + _carve
	if sliding:
		tilt += deg_to_rad(-4.0)
	if wallrunning:
		tilt += -_wall_normal.dot(global_basis.x) * deg_to_rad(12.0)
	_roll = lerpf(_roll, tilt, 1.0 - exp(-10.0 * delta))

	# Recoil: barely recovers while you keep firing, snaps back when you stop
	_recoil_hold -= delta
	var rec := 1.0 if _recoil_hold > 0.0 else 12.0
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-rec * delta))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, 1.0 - exp(-rec * delta))

	# Trauma-based screen shake
	_trauma = maxf(_trauma - real_delta * 1.8, 0.0)
	_shake_t += real_delta * 45.0
	var s := _trauma * _trauma
	var sx := _noise.get_noise_2d(_shake_t, 0.0) * s
	var sy := _noise.get_noise_2d(0.0, _shake_t) * s
	var sr := _noise.get_noise_2d(_shake_t, 77.0) * s
	camera.h_offset = sx * 0.15
	camera.v_offset = sy * 0.15

	# Compose the camera: interpolated body position + eye height, live yaw/pitch
	# from the mouse, plus recoil, roll and shake.
	var euler := Vector3(
		head.rotation.x + _recoil_pitch + sy * 0.03,
		rotation.y + _recoil_yaw + sx * 0.03,
		_roll + sr * 0.06)
	var origin := get_global_transform_interpolated().origin + Vector3(0.0, head.position.y - land_dip, 0.0)
	camera.global_transform = Transform3D(Basis.from_euler(euler), origin)


func _punch_fov(amount: float) -> void:
	_fov_punch_target = maxf(_fov_punch_target, amount)


func _on_land() -> void:
	_dip_vel += clampf(-_air_vy * 0.25, 0.0, 6.0)
	if _air_vy < -9.0:
		_land_fx.restart()
		_land_fx.emitting = true
		add_trauma(clampf((-_air_vy - 9.0) * 0.03, 0.05, 0.4))


func _find_wall() -> Vector3:
	for d: Vector3 in [global_basis.x, -global_basis.x, -global_basis.z, global_basis.z]:
		var c := move_and_collide(d * 0.35, true)
		if c != null:
			var n := c.get_normal()
			if absf(n.y) < 0.3:
				return Vector3(n.x, 0.0, n.z).normalized()
	return Vector3.ZERO


func _start_slide(hvel: Vector3) -> Vector3:
	sliding = true
	_shape.height = SLIDE_H
	_collider.position.y = SLIDE_H * 0.5
	if _slide_boost_cd <= 0.0 and hvel.length_squared() > 0.01:
		_slide_boost_cd = slide_boost_cooldown
		_punch_fov(3.0)
		return hvel + hvel.normalized() * slide_boost
	return hvel


func _try_stand() -> void:
	if not sliding:
		return
	# Don't stand up into a ceiling.
	if test_move(global_transform, Vector3.UP * (STAND_H - SLIDE_H)):
		return
	_force_stand()


func _force_stand() -> void:
	sliding = false
	_shape.height = STAND_H
	_collider.position.y = STAND_H * 0.5


# ---------------------------------------------------------------- API

func add_recoil(pitch: float, yaw: float) -> void:
	_recoil_pitch = minf(_recoil_pitch + pitch, 0.2)
	_recoil_yaw = clampf(_recoil_yaw + yaw, -0.08, 0.08)
	_recoil_hold = 0.12


func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## 0..1 intensity for speed lines.
func speed_fx() -> float:
	return maxf(clampf((get_horizontal_speed() - 13.0) / 12.0, 0.0, 1.0), dash_flash)
