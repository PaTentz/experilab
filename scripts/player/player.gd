class_name Player
extends CharacterBody3D
## Fast first-person controller: run, jump, slide (keeps and builds momentum
## downhill), dash (charges, works in the air), wall-run, wall-kick,
## quake-style air control, bunny-hop grace.
## Camera effects live in CameraRig; the weapon lives in Gun.

signal dashed
signal jumped
signal landed(fall_speed: float)
signal slammed(fall_speed: float)
## Damage this player dealt without the gun (slam, punch, parried shots) - the HUD listens.
signal hit_confirmed(result: HitResult)
signal hurt(amount: float)
signal died
signal healed(amount: float)   ## Souls rules: a heal landed
signal heal_wasted             ## hit while drinking
signal dodged                  ## a hit passed through dash i-frames
signal perfect_dodged          ## a hit landed in the first moments of a dash: dodged, slow-mo

@export_group("Run")
@export var run_speed := 9.5          ## your top running speed on the ground, in m/s (with sprint mode on, this is sprint speed)
@export var ground_accel := 80.0   ## how quickly you reach full speed on the ground (higher = snappier starts)
@export var ground_decel := 60.0   ## how quickly you stop on the ground when you let go of the keys (higher = less sliding)
@export var overspeed_decel := 18.0     ## when you're faster than running speed on the ground (and not sliding), how quickly the extra speed fades
@export var bhop_grace := 0.12          ## seconds after landing during which you lose no speed, so jumping again right away keeps your momentum
@export var slide_min_speed := 4.5      ## you need to be moving at least this fast (m/s) to start a slide; slower, the key crouches

@export_group("Sprint")
@export var sprint_mode := false        ## off: you always run, and Shift dashes. on: you walk by default, hold Shift to sprint, and V dashes
@export var walk_speed := 6.0           ## with sprint mode on: your speed when not sprinting, in m/s
@export var sprint_toggle := false      ## with sprint mode on: press sprint once instead of holding it (it stops when you stop moving forward)
@export var sprint_blocks_shooting := true   ## you can't shoot while sprinting
@export var sprint_to_fire_delay := 0.15 ## seconds after you stop sprinting before you can shoot

@export_group("Air")
@export var air_accel := 7.0              ## how strongly you can steer in the air (you keep your momentum either way)
@export var air_wish_cap := 9.0         ## steering in the air can't push you faster than this (m/s), but you keep any extra speed you already have
@export var jump_velocity := 8.8   ## how high you jump (upward speed in m/s)
@export var gravity := 24.0   ## how strongly you fall (higher = heavier, shorter jumps)
@export var coyote_time := 0.12   ## seconds after running off a ledge during which you can still jump
@export var jump_buffer_time := 0.13   ## a jump pressed this many seconds before landing still happens when you land
@export var saved_air_jump := true    ## if you leave the ground without jumping (walked off, launched, let go of the hook, knocked back), you can still jump once in the air
@export var double_jump := true         ## jump a second time in mid-air, once per jump (landing or a wall-run gives it back)
@export var double_jump_velocity := 8.0   ## how high the double jump goes (upward speed in m/s)
@export var double_jump_steer := 0.6    ## how much the double jump turns you toward the keys you're holding (0 = keeps your path, 1 = fully turns)
@export var variable_jump := false      ## let go of jump early for a shorter hop
@export var jump_cut := 0.55            ## with variable jump: how much upward speed you keep when you let go early (1 = no effect)

@export_group("Slide")
@export var slide_boost := 5.0   ## extra speed (m/s) you get when a slide starts
@export var slide_boost_cooldown := 0.8   ## seconds before another slide can give the boost again
@export var slide_friction := 3.0   ## how quickly a slide slows down on flat ground (lower = longer slides)
@export var slide_steer := 2.5   ## how much you can steer while sliding
@export var slope_accel := 30.0   ## how much a downhill slope speeds up your slide
@export var slide_end_speed := 3.0   ## a slide ends when you slow below this speed (m/s)
@export var slide_jump_bonus := 1.5   ## extra speed (m/s) for jumping out of a slide
@export_group("Crouch")
@export var crouch_enabled := true      ## the crouch key crouches when you're slow (when fast it slides, in the air it slams)
@export var crouch_speed := 3.5        ## how fast you move while crouched, in m/s (keep it below the slide start speed)

@export_group("Dash")
@export var dash_speed := 26.0   ## how fast a dash moves you, in m/s
@export var dash_time := 0.13   ## how long a dash lasts, in seconds
@export var dash_exit_speed := 15.0   ## the speed you keep when a dash ends, in m/s
@export var dash_charges_max := 2   ## how many dashes you can do in a row before waiting
@export var dash_recharge := 1.2   ## seconds for one dash to come back

@export_group("Perfect Dodge")
@export var perfect_dodge := true            ## dash into a hit at the last moment: it misses, time slows down, and you get the dash back
@export var perfect_dodge_window := 0.12     ## seconds at the start of a dash that count for a perfect dodge (smaller = harder)
@export var perfect_dodge_slowmo := 0.3      ## game speed during the perfect-dodge slow motion (0.3 = 30% speed)
@export var perfect_dodge_time := 0.7        ## how long the slow motion lasts, in real seconds (it then eases back to normal)
@export var perfect_dodge_refund := true     ## a perfect dodge gives back the dash you used

@export_group("Wall")
@export var wallrun_min_speed := 7.0   ## you need to be moving at least this fast (m/s) to run along a wall
@export var wallrun_max_time := 1.4   ## the longest you can stay on a wall, in seconds
@export var wallrun_gravity_scale := 0.15   ## how much gravity pulls you down during a wall-run (0.15 = 15% of normal)
@export var wall_kick := 7.5   ## how hard jumping off a wall pushes you away from it (m/s)
@export var wall_jump_up := 7.5   ## how high jumping off a wall sends you (upward speed in m/s)

@export_group("Mantle")
@export var mantle_enabled := true   ## climb up ledges you can almost reach by moving into them
@export var mantle_reach := 1.6           ## the highest ledge you can climb, in metres from your feet
@export var mantle_min_height := 0.25    ## ledges lower than this (metres) you just step or jump over instead of climbing
@export var mantle_time := 0.24   ## how long a climb takes, in seconds
@export var mantle_exit_speed := 7.0     ## the forward speed (m/s) you have at least when you come over the top
@export var mantle_feel := true          ## climbing has a camera nod and roll, the gun dips out of the way, and a grab sound (off: just a small dip)
@export var mantle_nod_deg := 7.0        ## how far the camera looks down as you grab the ledge, in degrees
@export var mantle_roll_deg := 6.0       ## how far the camera rolls during a climb, in degrees (alternating sides, like hand over hand)

@export_group("Slam")
@export var slam_enabled := true          ## press the slide key in mid-air to slam down
@export var slam_min_height := 1.2       ## you must be at least this high (metres) to slam
@export var slam_speed := 38.0   ## how fast you drop during a slam, in m/s
@export var slam_keep_horizontal := 0.25 ## how much of your sideways speed you keep when a slam starts (0.25 = 25%)
@export var slam_radius := 5.0   ## the slam hits everything within this many metres of where you land
@export var slam_damage := 50.0   ## how much damage the slam does
@export var slam_slide_ratio := 0.45     ## holding slide as you land turns this much of your fall speed into slide speed
@export var slam_slide_max := 24.0   ## the fastest a slam can launch you into a slide, in m/s

@export_group("Health")
@export var max_health := 100.0   ## your full health
@export var invulnerable := false   ## nothing can hurt you (for testing)
@export var regen_delay := 3.0          ## seconds without being hit before your health starts coming back
@export var regen_rate := 30.0          ## how much health comes back per second
@export var hurt_knockback := 6.0   ## how hard getting hit pushes you (m/s)
@export var respawn_on_death := true    ## outside a fight, dying puts you back at the start (in a fight, dying always ends the run)

@export_group("Souls rules")
@export var souls_rules := false        ## an experiment: no health regen, a few heals you drink, and one slower dash that makes you briefly untouchable
@export_range(0, 10) var heals := 3     ## how many heals you get per fight
@export var heal_amount := 50.0   ## how much health a heal gives
@export var heal_time := 0.8            ## seconds a heal takes to drink; you're slowed and can't shoot or dash, and it heals at the end
@export var heal_move_mult := 0.35      ## how fast you move while drinking (0.35 = 35% of running speed)
@export var hit_cancels_heal := true    ## getting hit while drinking wastes the heal
@export_range(1, 4) var souls_dash_charges := 1   ## with souls rules: how many dashes you can do in a row
@export var souls_dash_recharge := 1.0  ## with souls rules: seconds for one dash to come back
@export var dash_iframes := 0.2         ## with souls rules: seconds at the start of a dash during which hits pass through you

@export_group("Body")
@export var stand_height := 1.8   ## how tall you are standing, in metres
@export var slide_height := 0.9   ## how tall you are crouched or sliding, in metres
@export var eye_stand := 1.6   ## how high your eyes are when standing, in metres
@export var eye_slide := 0.75   ## how high your eyes are when crouched or sliding, in metres
@export var kill_plane_y := -30.0   ## falling below this height kills you (or respawns you)

@export_group("Input")
@export var mouse_sensitivity := 0.0022   ## how fast the mouse turns the view (the Settings slider multiplies this)
@export var ads_sensitivity := 0.85     ## how fast the view turns while aiming down sights, compared with normal (1 = same, lower = slower and steadier)
@export var invert_y := false   ## moving the mouse up looks down
## Pause menu settings (not Lab knobs): scale / flip on top of the tuning.
var sensitivity_scale := 1.0
var ads_sensitivity_scale := 1.0
var invert_y_setting := false

@onready var head: Node3D = $Head
@onready var camera: CameraRig = $Head/CameraRig
@onready var gun: Gun = $Head/CameraRig/Gun
@onready var melee: Melee = $Head/CameraRig/Melee
var grapple: Grapple   ## built in _ready (hold Q)
var sword: Sword       ## built in _ready (weapon 4: slash, guard)
var interactor: Interactor   ## built in _ready (E: doors and other usable things)
var threat: ThreatReader   ## built in _ready: reads your attacks for enemies that try to dodge them
var throwables: Throwables   ## built in _ready (G / Circle: the explosives belt)
var held_mult := 1.0   ## something is holding your legs: your top speed times this (the leprechaun park sets it)
## Hands off: no moving, jumping, shooting, swapping or using anything; looking around
## still works. The boss fight's 3-2-1 sets it (Run).
var controls_locked := false:
	set(v):
		controls_locked = v
		for part: Node in [gun, melee, grapple, sword, interactor, throwables]:
			if part != null:
				part.process_mode = Node.PROCESS_MODE_DISABLED if v else Node.PROCESS_MODE_INHERIT
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var slide_sparks: CPUParticles3D = $SlideSparks
@onready var land_dust: CPUParticles3D = $LandDust

# Read-only state for camera / gun / HUD
var sliding := false
var crouching := false     ## low and slow (Ctrl/C held while slow, or stuck under something)
var last_hurt_source := ""   ## what hit you last (for the run recorder)
var last_hurt_from := Vector3.ZERO   ## flat direction toward what hit you last (zero = from nowhere, e.g. lava)
var wallrunning := false
var wall_normal := Vector3.ZERO
var dash_charges := 0.0
var dash_flash := 0.0           ## 1.0 right after a dash, fades to 0
var pre_dash_speed := 0.0
var sprinting := false
var last_wall_normal := Vector3.ZERO   ## wall found by this frame's probes (debug overlays)
var mantling := false
var slamming := false
var last_slam_frame := -1   ## physics frame of the last slam landing (enemies tell a slam from a shot)
var _launch_t := 0.0   ## after launch(): treated as airborne so ground movement can't eat the launch
var health := 100.0
var heals_left := 0
var _heal_t := 0.0      ## drinking time left
var _iframes := 0.0
var _since_dash := 99.0        ## game seconds since the last dash started (perfect dodge window)
var _dodge_refunded := false   ## one refund per dash, however many hits it slips

var _since_sprint := 99.0
var _sprint_latched := false

var _shape: CapsuleShape3D
var _spawn: Transform3D
var _dash_timer := 0.0
var _slam_extra := 0.0          ## a slam off the rope dives faster (more shockwave)
var _dash_dir := Vector3.ZERO
var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jump_ready := false   ## the jump you haven't used since you left the ground
var _double_ready := false     ## the double jump, refilled on the ground or a wall
var mantle_side := 1.0         ## which side the climb rolls toward (flips every mantle)
signal air_jumped
signal double_jumped
signal mantled                 ## grabbed a ledge and started climbing
signal wallran(speed: float)     ## started a wallrun (recording)
var _jump_rising := false   ## in a jump that can still be cut short
var _slide_boost_cd := 0.0
var _was_on_floor := false
var _air_vy := 0.0
var _ground_time := 0.0
var _wallrun_time := 0.0
var _wallrun_cd := 0.0
var _since_hurt := 99.0
var _mantle_t := 0.0
var _mantle_cd := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_dir := Vector3.ZERO
var _mantle_speed_in := 0.0


func _enter_tree() -> void:
	Players.join(self)


func _exit_tree() -> void:
	Players.leave(self)


func _ready() -> void:
	add_to_group("player")
	_shape = collider.shape as CapsuleShape3D
	_spawn = global_transform
	dash_charges = float(dash_max())
	heals_left = heals
	health = max_health
	grapple = Grapple.new()
	grapple.name = "Grapple"
	add_child(grapple)
	interactor = Interactor.new()
	interactor.name = "Interactor"
	interactor.player = self
	add_child(interactor)
	sword = Sword.new()
	sword.name = "Sword"
	sword.player = self
	camera.add_child(sword)
	threat = ThreatReader.new()
	threat.name = "ThreatReader"
	add_child(threat)
	throwables = Throwables.new()
	throwables.name = "Throwables"
	add_child(throwables)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		var sens := mouse_sensitivity * look_scale() * sensitivity_scale
		turn(rel.x * sens, rel.y * sens * (-1.0 if invert_y != invert_y_setting else 1.0), false)
		camera.add_look_delta(rel.x)
		gun.add_sway(rel)
	elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


## Turn the view: dx + = right, dy + = down (radians). The mouse passes its own sway;
## anything else (the controller stick, aim assist) gets the camera and gun sway from here.
func turn(dx: float, dy: float, sway := true) -> void:
	rotate_y(-dx)
	head.rotation.x = clampf(head.rotation.x - dy, deg_to_rad(-89.0), deg_to_rad(89.0))
	if sway:
		var px := Vector2(dx, dy) / maxf(mouse_sensitivity, 0.0001)   # as if the mouse had moved this far
		camera.add_look_delta(px.x)
		gun.add_sway(px)


## Mouse turn multiplier while aiming. Zoom-matched: the picture moves across the screen
## at the same speed aimed or not (any zoom, any field of view), then your Settings
## "aim sensitivity" and the gun's own extra slow it down from there.
func look_scale() -> float:
	var a := gun.aim_amount
	if a <= 0.0 or camera == null:
		return 1.0
	var z := lerpf(1.0, gun.stats.ads_zoom, a)
	var f := deg_to_rad(camera.fov) * 0.5
	var match_zoom := tan(f) / tan(minf(f / z, deg_to_rad(89.0)))
	return match_zoom * lerpf(1.0, gun.stats.ads_sens_mult * ads_sensitivity * ads_sensitivity_scale, a)


func _physics_process(delta: float) -> void:
	if controls_locked:   # stand where you are (gravity still holds you down)
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_was_on_floor = is_on_floor()   # (else GO reads as a fresh landing)
		return
	var input :=Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := global_basis * Vector3(input.x, 0.0, input.y)
	wish.y = 0.0
	wish = wish.normalized() if wish.length_squared() > 0.001 else Vector3.ZERO

	_launch_t = maxf(_launch_t - delta, 0.0)
	var on_floor := is_on_floor() and _launch_t <= 0.0
	var hvel := Vector3(velocity.x, 0.0, velocity.z)

	_tick_timers(delta, on_floor)
	if on_floor and not _was_on_floor:
		_on_land()
		hvel = Vector3(velocity.x, 0.0, velocity.z)

	if mantling:
		_mantle_move(delta)
		return
	if not on_floor and Input.is_action_just_pressed("slide") and _can_slam():
		_start_slam()
	if not on_floor and not slamming and not is_dashing() and _try_mantle(wish):
		return

	_update_sprint(input, delta)
	var dash_pressed := Input.is_action_just_pressed("dash") \
		or (not sprint_mode and InputMap.has_action("sprint") and Input.is_action_just_pressed("sprint"))
	if dash_pressed and dash_charges >= 1.0 and not is_dashing() and not is_healing():
		if grapple.is_pulling() and grapple.rope_dash:   # on the rope: a burst along the swing, rope stays on
			dash_charges -= 1.0
			grapple.do_rope_dash()
			dash_flash = 1.0
			dashed.emit()
		else:
			_start_dash(hvel, wish)
	_update_heal(delta)

	if grapple.is_pulling() and Input.is_action_just_pressed("jump"):
		grapple.jump_release()
		_jump_buffer = 0.0   # that press was the rope jump, not your saved one
	if is_dashing():
		hvel = _dash_move(delta)
	elif grapple.is_pulling():
		_launch_t = maxf(_launch_t, 0.05)   # being reeled in counts as airborne (no ground friction)
		hvel = grapple.pull(delta, wish)
	else:
		hvel = _move(delta, on_floor, hvel, wish)
		if is_healing():   # drinking: you can barely walk
			hvel = hvel.limit_length(run_speed * heal_move_mult)
		if held_mult < 1.0:   # something on your legs (the leprechaun park)
			hvel = hvel.limit_length(run_speed * held_mult)

	velocity.x = hvel.x
	velocity.z = hvel.z
	if not on_floor:
		_air_vy = velocity.y
	_was_on_floor = on_floor
	move_and_slide()

	slide_sparks.emitting = sliding and on_floor and hvel.length() > 5.0

	if global_position.y < kill_plane_y:
		respawn()


func _process(delta: float) -> void:
	var eye := eye_slide if is_low() else eye_stand
	head.position.y = lerpf(head.position.y, eye, 1.0 - exp(-16.0 * delta))
	dash_flash = maxf(dash_flash - delta * 4.0, 0.0)


# ---------------------------------------------------------------- movement

func _tick_timers(delta: float, on_floor: bool) -> void:
	if on_floor:
		_coyote = coyote_time
		_air_jump_ready = true
		_double_ready = true
		_ground_time += delta
		_wallrun_time = 0.0
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		_ground_time = 0.0
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_rising:
		if velocity.y <= 0.0 or slamming or mantling:
			_jump_rising = false
		elif variable_jump and not Input.is_action_pressed("jump"):
			velocity.y *= jump_cut
			_jump_rising = false
	_slide_boost_cd = maxf(_slide_boost_cd - delta, 0.0)
	_wallrun_cd = maxf(_wallrun_cd - delta, 0.0)
	_mantle_cd = maxf(_mantle_cd - delta, 0.0)
	_since_hurt += delta
	_iframes = maxf(_iframes - delta, 0.0)
	_since_dash += delta
	if not souls_rules and _since_hurt > regen_delay and health > 0.0:
		health = minf(health + regen_rate * delta, max_health)
	dash_charges = minf(dash_charges + delta / dash_recharge_time(), float(dash_max()))


func _start_dash(hvel: Vector3, wish: Vector3) -> void:
	slamming = false
	grapple.release()
	dash_charges -= 1.0
	_dash_timer = dash_time
	pre_dash_speed = hvel.length()
	wallrunning = false
	if wish != Vector3.ZERO:
		_dash_dir = wish
	else:
		var f := -global_basis.z
		f.y = 0.0
		_dash_dir = f.normalized()
	dash_flash = 1.0
	_since_dash = 0.0
	_dodge_refunded = false
	if souls_rules:
		_iframes = dash_iframes
	camera.punch_fov(8.0)
	camera.add_trauma(0.25)
	dashed.emit()


# ---------------------------------------------------------------- souls rules

func dash_max() -> int:
	return souls_dash_charges if souls_rules else dash_charges_max


func dash_recharge_time() -> float:
	return souls_dash_recharge if souls_rules else dash_recharge


func is_healing() -> bool:
	return _heal_t > 0.0


## 0..1 progress of the drink in hand (HUD).
func heal_progress() -> float:
	return 1.0 - _heal_t / maxf(heal_time, 0.01) if is_healing() else 0.0


## Start drinking a heal (X). False if there's none left, you're full, or busy.
func try_heal() -> bool:
	if not souls_rules or heals_left <= 0 or is_healing() or health <= 0.0 or health >= max_health \
			or is_dashing() or mantling:
		return false
	heals_left -= 1
	_heal_t = heal_time
	return true


func _update_heal(delta: float) -> void:
	if InputMap.has_action("heal") and Input.is_action_just_pressed("heal"):
		try_heal()
	if not is_healing():
		return
	_heal_t -= delta
	if _heal_t <= 0.0:
		_heal_t = 0.0
		var before := health
		health = minf(health + heal_amount, max_health)
		Fx.kill_burst(global_position + Vector3.UP * 1.0, Color(1.0, 0.7, 0.2))
		healed.emit(health - before)


func _dash_move(delta: float) -> Vector3:
	_dash_timer -= delta
	velocity.y = 0.0
	if _dash_timer <= 0.0:
		return _dash_dir * maxf(dash_exit_speed, pre_dash_speed)
	return _dash_dir * dash_speed


func _move(delta: float, on_floor: bool, hvel: Vector3, wish: Vector3) -> Vector3:
	# Ctrl/C: fast = slide, slow = crouch (hold). A slide that ends while held = crouched.
	# Low (slide or crouch) you stand up once it's released and there's room above you.
	var held := Input.is_action_pressed("slide")
	if on_floor and not sliding and held and hvel.length() > slide_min_speed:
		crouching = false
		hvel = _start_slide(hvel)
	if sliding and (not held or (on_floor and hvel.length() < slide_end_speed)):
		end_slide()
	if on_floor and not sliding and not crouching and held and crouch_enabled:
		crouching = true
		_set_height(slide_height)
	if crouching and not (held and crouch_enabled):
		_try_stand()

	var wall_n := Vector3.ZERO if on_floor else _find_wall()
	last_wall_normal = wall_n

	if on_floor:
		wallrunning = false
		if crouching:   # also: stuck low under something after a slide (was frozen: a slide only steers)
			hvel = hvel.move_toward(wish * crouch_speed, ground_accel * delta)
		else:
			hvel = _slide_move(delta, hvel, wish) if sliding else _ground_move(delta, hvel, wish)
	else:
		hvel = _air_move(delta, hvel, wish, wall_n)

	return _handle_jump(hvel, wall_n, wish)


func _ground_move(delta: float, hvel: Vector3, wish: Vector3) -> Vector3:
	var top := max_ground_speed()
	var accel := ground_accel if wish != Vector3.ZERO else ground_decel
	if hvel.length() > top and hvel.dot(wish) > 0.0:
		# bunny-hop grace: no speed loss right after landing
		accel = overspeed_decel if _ground_time > bhop_grace else 0.0
	return hvel.move_toward(wish * top, accel * delta)


func _slide_move(delta: float, hvel: Vector3, wish: Vector3) -> Vector3:
	hvel = hvel.move_toward(Vector3.ZERO, slide_friction * delta)
	var n := get_floor_normal()
	hvel += Vector3(n.x, 0.0, n.z) * slope_accel * delta
	if wish != Vector3.ZERO:
		var spd := hvel.length()
		hvel = (hvel + wish * slide_steer * spd * delta).limit_length(spd)
	return hvel


func _air_move(delta: float, hvel: Vector3, wish: Vector3, wall_n: Vector3) -> Vector3:
	if slamming:
		velocity.y = -(slam_speed + _slam_extra)
		return hvel
	var along := hvel - wall_n * hvel.dot(wall_n)
	var can_run := wall_n != Vector3.ZERO and wish != Vector3.ZERO and _wallrun_cd <= 0.0 \
		and _wallrun_time < wallrun_max_time and along.length() > wallrun_min_speed
	if can_run:
		# Wall-run: stick to the wall, keep speed, barely fall
		if not wallrunning:
			velocity.y = maxf(velocity.y, 2.0)
			wallran.emit(along.length())
		wallrunning = true
		_double_ready = true   # a wall gives the double jump back
		wall_normal = wall_n
		_wallrun_time += delta
		velocity.y = maxf(velocity.y - gravity * wallrun_gravity_scale * delta, -1.5)
		return along.normalized() * maxf(along.length(), hvel.length() * 0.9)

	if wallrunning:
		_wallrun_cd = 0.2
	wallrunning = false
	if wish != Vector3.ZERO:
		var add := air_wish_cap - hvel.dot(wish)
		if add > 0.0:
			hvel += wish * minf(air_accel * air_wish_cap * delta, add)
	velocity.y -= gravity * delta
	return hvel


func _handle_jump(hvel: Vector3, wall_n: Vector3, wish := Vector3.ZERO) -> Vector3:
	if _jump_buffer <= 0.0:
		return hvel
	if _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_jump_rising = Input.is_action_pressed("jump")   # a buffered press already released = full jump
		jumped.emit()
		_coyote = 0.0
		_air_jump_ready = false
		if crouching:
			_try_stand()   # jumping stands you up (if there's room)
		if sliding:
			_force_stand()
			if hvel.length_squared() > 0.01:
				hvel += hvel.normalized() * slide_jump_bonus
	elif wall_n != Vector3.ZERO:
		var keep := maxf(hvel.length(), run_speed)
		hvel += wall_n * wall_kick
		hvel = hvel.normalized() * maxf(hvel.length(), keep)   # never lose speed on a kick
		velocity.y = wall_jump_up
		_jump_rising = Input.is_action_pressed("jump")   # a buffered press already released = full jump
		jumped.emit()
		wallrunning = false
		_wallrun_cd = 0.3
		_jump_buffer = 0.0
		camera.punch_fov(4.0)
		camera.add_trauma(0.15)
	elif saved_air_jump and _air_jump_ready and not mantling and not slamming:
		# You never jumped since leaving the ground: that jump is still yours.
		velocity.y = maxf(velocity.y, jump_velocity)
		_air_jump_ready = false
		_jump_buffer = 0.0
		_jump_rising = Input.is_action_pressed("jump")
		jumped.emit()
		air_jumped.emit()
	elif double_jump and _double_ready and not mantling and not slamming:
		# Second jump in the air: a fresh push up, and it turns you toward the keys you hold.
		velocity.y = maxf(velocity.y, double_jump_velocity)
		if wish != Vector3.ZERO:
			hvel = hvel.lerp(wish * hvel.length(), clampf(double_jump_steer, 0.0, 1.0))
		_double_ready = false
		_jump_buffer = 0.0
		_jump_rising = Input.is_action_pressed("jump")
		jumped.emit()
		double_jumped.emit()
		Fx.shockwave(global_position, 1.2, Color(0.75, 0.95, 1.0))
	return hvel


func _on_land() -> void:
	var fall := -_air_vy
	if slamming:
		_slam_land(fall)
	camera.land_impulse(fall)
	if fall > 9.0:
		land_dust.restart()
		land_dust.emitting = true
		camera.add_trauma(clampf((fall - 9.0) * 0.03, 0.05, 0.4))
	landed.emit(fall)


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
	_set_height(slide_height)
	if _slide_boost_cd <= 0.0 and hvel.length_squared() > 0.01:
		_slide_boost_cd = slide_boost_cooldown
		camera.punch_fov(3.0)
		return hvel + hvel.normalized() * slide_boost
	return hvel


## End a slide (released, too slow, launched, hooked): you stay low as crouched and
## stand up when Ctrl/C is up and there's room (never with the short collider stuck on).
func end_slide() -> void:
	if sliding:
		sliding = false
		crouching = true


func is_low() -> bool:
	return sliding or crouching


func _try_stand() -> void:
	if not sliding and not crouching:
		return
	# Don't stand up into a ceiling.
	if test_move(global_transform, Vector3.UP * (stand_height - slide_height)):
		return
	_force_stand()


func _force_stand() -> void:
	sliding = false
	crouching = false
	_set_height(stand_height)


func _set_height(h: float) -> void:
	_shape.height = h
	collider.position.y = h * 0.5


func _update_sprint(input: Vector2, delta: float) -> void:
	if not sprint_mode or not InputMap.has_action("sprint"):
		sprinting = false
		_sprint_latched = false
	else:
		var forward := input.y < -0.3
		var aiming: bool = gun.stats.ads_enabled and InputMap.has_action("aim") and Input.is_action_pressed("aim")
		if aiming:
			_sprint_latched = false
		if sprint_toggle:
			if Input.is_action_just_pressed("sprint"):
				_sprint_latched = not _sprint_latched
			if not forward:
				_sprint_latched = false
			sprinting = (_sprint_latched or Pad.auto_sprint()) and not is_low()
		else:
			sprinting = (Input.is_action_pressed("sprint") or Pad.auto_sprint()) and forward and not is_low() and not aiming   # a controller sprints by pushing the stick all the way
	_since_sprint = 0.0 if sprinting else minf(_since_sprint + delta, 99.0)


# ---------------------------------------------------------------- health

## Called by enemy projectiles / attacks.
func take_hit(amount: float, from_dir: Vector3, source := "unknown") -> void:
	if invulnerable or mantling or health <= 0.0:
		return
	if in_perfect_window() and source != "lava":   # the floor isn't an attack you can read
		_perfect_dodge()
		return
	if _iframes > 0.0:   # Souls rules: dodged through it
		dodged.emit()
		return
	if sword != null:   # the sword's guard takes some (or, timed perfectly, all) of it
		amount = sword.guard_hit(amount, from_dir, source)
		if amount <= 0.0:
			return
	if is_healing() and hit_cancels_heal:
		_heal_t = 0.0
		heal_wasted.emit()
	last_hurt_source = source
	last_hurt_from = -Vector3(from_dir.x, 0.0, from_dir.z).normalized() if Vector2(from_dir.x, from_dir.z).length() > 0.01 else Vector3.ZERO
	health = maxf(health - amount, 0.0)
	_since_hurt = 0.0
	var push := Vector3(from_dir.x, 0.0, from_dir.z).normalized() * hurt_knockback
	velocity += push + Vector3.UP * hurt_knockback * 0.3
	camera.add_trauma(0.35)
	hurt.emit(amount)
	if health <= 0.0:
		died.emit()
		if respawn_on_death:
			respawn()


## True in the first moments of a dash, when a hit becomes a perfect dodge.
func in_perfect_window() -> bool:
	return perfect_dodge and _since_dash <= perfect_dodge_window


## Dashed into it at the last moment: no damage, time slows, the dash comes back.
func _perfect_dodge() -> void:
	if perfect_dodge_refund and not _dodge_refunded:
		_dodge_refunded = true
		dash_charges = minf(dash_charges + 1.0, float(dash_max()))
	Fx.slowmo(perfect_dodge_slowmo, perfect_dodge_time)
	camera.punch_fov(-6.0)
	dodged.emit()
	perfect_dodged.emit()


## Give back the jumps you have in the air (the saved air jump and the double jump): the
## grapple's release and updrafts use it, so you're never stranded up there.
func refresh_air() -> void:
	_air_jump_ready = true
	_double_ready = true


## Throw the player (jump pads, vents). Cancels slides, slams and dashes.
func launch(v: Vector3) -> void:
	velocity = v
	_launch_t = 0.15
	slamming = false
	end_slide()
	_dash_timer = 0.0


# ---------------------------------------------------------------- ground slam

func _can_slam() -> bool:
	if not slam_enabled or slamming or is_dashing():
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * slam_min_height)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _start_slam() -> void:
	slamming = true
	var keep := slam_keep_horizontal
	_slam_extra = 0.0
	if grapple.is_pulling() and grapple.rope_slam:   # off the rope: keep half the swing, dive harder
		keep = maxf(keep, 0.5)
		_slam_extra = minf(velocity.length() * 0.4, 16.0)
	grapple.release()
	wallrunning = false
	velocity.x *= keep
	velocity.z *= keep
	velocity.y = -(slam_speed + _slam_extra)
	camera.punch_fov(-4.0)
	camera.add_trauma(0.1)


## Landing from a slam: shockwave damage, and fall speed -> slide speed if slide is held.
func _slam_land(fall: float) -> void:
	slamming = false
	last_slam_frame = Engine.get_physics_frames()
	var at := global_position
	var power := clampf(fall / slam_speed, 0.5, 1.5)
	Fx.shockwave(at + Vector3.UP * 0.05, slam_radius, Color(1.0, 0.85, 0.5))
	Fx.shake(0.35 * power)
	camera.land_impulse(fall * 0.6)
	for t: Node in Combat.hittables(get_tree()):
		var d := maxf(Combat.surface_distance(t, at), 0.0)
		if d <= slam_radius and Combat.can_hurt(t):
			var dmg := slam_damage * power * lerpf(1.0, 0.5, d / slam_radius)
			var result := Combat.strike(t, &"slam", dmg, Combat.closest_point(t, at))
			if result.damage > 0.0:
				hit_confirmed.emit(result)
	if Input.is_action_pressed("slide"):
		var dir := Vector3(velocity.x, 0.0, velocity.z)
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input != Vector2.ZERO:
			dir = global_basis * Vector3(input.x, 0.0, input.y)
		elif dir.length_squared() < 1.0:
			dir = -global_basis.z
		dir.y = 0.0
		var carry := minf(maxf(dir.length(), fall * slam_slide_ratio), slam_slide_max)
		dir = dir.normalized() * carry
		velocity.x = dir.x
		velocity.z = dir.z
	slammed.emit(fall)


# ---------------------------------------------------------------- mantle

## Airborne + pushing into a wall whose top is within reach -> climb onto it.
func _try_mantle(wish: Vector3) -> bool:
	if not mantle_enabled or _mantle_cd > 0.0 or wish == Vector3.ZERO or is_low():
		return false
	if not test_move(global_transform, wish * 0.4):
		return false   # nothing in front
	var pos := global_position
	var probe := pos + wish * 0.75
	var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (mantle_reach + 0.05), probe + Vector3.UP * mantle_min_height)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return false
	var ledge: Vector3 = hit["position"] + Vector3.UP * 0.03
	# Room to rise straight up, then room to stand on the ledge.
	if test_move(global_transform, Vector3.UP * (ledge.y - pos.y)):
		return false
	var up_xf := global_transform.translated(Vector3.UP * (ledge.y - pos.y))
	if test_move(up_xf, Vector3(ledge.x - pos.x, 0.0, ledge.z - pos.z)):
		return false
	_mantle_from = pos
	_mantle_to = ledge
	_mantle_t = 0.0
	_mantle_dir = wish
	_mantle_speed_in = Vector2(velocity.x, velocity.z).length()
	mantling = true
	grapple.release()
	velocity = Vector3.ZERO
	wallrunning = false
	camera.land_impulse(5.0)
	mantle_side = -mantle_side
	mantled.emit()
	return true


## 0..1 along the climb while mantling (camera and gun follow it), 0 otherwise.
func mantle_phase() -> float:
	return _mantle_t if mantling else 0.0


## Scripted climb: mostly up first, then over the lip.
func _mantle_move(delta: float) -> void:
	_mantle_t = minf(_mantle_t + delta / mantle_time, 1.0)
	var up_t := ease(clampf(_mantle_t / 0.7, 0.0, 1.0), 0.4)
	var fwd_t := ease(clampf((_mantle_t - 0.4) / 0.6, 0.0, 1.0), 0.6)
	var p := Vector3(lerpf(_mantle_from.x, _mantle_to.x, fwd_t),
		lerpf(_mantle_from.y, _mantle_to.y, up_t),
		lerpf(_mantle_from.z, _mantle_to.z, fwd_t))
	global_position = p
	if _mantle_t >= 1.0:
		mantling = false
		_mantle_cd = 0.3
		velocity = _mantle_dir * maxf(_mantle_speed_in, mantle_exit_speed)
		_was_on_floor = true


# ---------------------------------------------------------------- API

## Top speed for ordinary ground movement right now.
func max_ground_speed() -> float:
	var top := run_speed if (not sprint_mode or sprinting) else walk_speed
	return top * lerpf(1.0, gun.stats.ads_move_mult, gun.aim_amount) * (sword.guard_move_mult if sword != null and sword.guarding else 1.0)


func can_fire() -> bool:
	if is_healing():
		return false
	if not sprint_mode or not sprint_blocks_shooting:
		return true
	return not sprinting and _since_sprint >= sprint_to_fire_delay


func is_dashing() -> bool:
	return _dash_timer > 0.0


## The throwables belt (the HUD and the D-pad ask these).
func throwable_count() -> int:
	return throwables.count() if throwables != null else 0


func throwable_names() -> Array:
	return throwables.names() if throwables != null else []


func cycle_throwable(dir: int) -> void:
	if throwables != null:
		throwables.cycle(dir)


## Out of it: no health left (online in a fight together: down, a friend can bring you back).
func is_down() -> bool:
	return health <= 0.0


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func respawn() -> void:
	health = max_health
	_since_dash = 99.0
	_dash_timer = 0.0   # a dash in progress doesn't carry over the respawn
	heals_left = heals
	_heal_t = 0.0
	slamming = false
	mantling = false
	if throwables != null:
		throwables.refill()
	global_transform = _spawn
	velocity = Vector3.ZERO
	reset_physics_interpolation()   # teleport, don't smear
