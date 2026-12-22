class_name Slide
extends Ability
## Slide and crouch, one key (Ctrl/C): fast on the ground = a slide (a boost, then it keeps
## and builds momentum downhill), slow = a crouch (low and slow). A slide that ends while
## the key is held leaves you crouched; let go and you stand up once there's room above you.
## (In the air the same key slams: that's the Slam.) Your height lives on the player (Body).

@export_group("Slide")
@export var slide_min_speed := 4.5      ## you need to be moving at least this fast (m/s) to start a slide; slower, the key crouches
@export var slide_boost := 5.0   ## extra speed (m/s) you get when a slide starts
@export_range(0.0, 1.0, 0.01) var slide_build_up := 0.0   ## seconds the boost takes to reach full. 0 = all of it at once, the moment the slide starts. More = the slide gathers speed instead of jumping to it; let go or jump before it's full and you keep only what you had so far
@export var slide_boost_cooldown := 0.8   ## seconds before another slide can give the boost again
@export var slide_friction := 3.0   ## how quickly a slide slows down on flat ground (lower = longer slides)
@export var slide_steer := 2.5   ## how much you can steer while sliding
@export var slope_accel := 30.0   ## how much a downhill slope speeds up your slide
@export var slide_end_speed := 3.0   ## a slide ends when you slow below this speed (m/s)
@export var slide_jump_bonus := 1.5   ## extra speed (m/s) for jumping out of a slide
@export var slide_instant_stop := true   ## letting go of the slide on the ground has you back at running speed at once. Off: the slide's extra speed fades (Overspeed Slowdown). Jump while you still hold the slide to take its speed with you
@export_range(0.0, 0.5, 0.01, "or_greater", "suffix:s") var slide_view_time := 0.0   ## how long your view takes to go down into a slide or crouch, and back up. 0 = at once, more = softer
@export_group("Crouch")
@export var crouch_enabled := true      ## the crouch key crouches when you're slow (when fast it slides, in the air it slams)
@export var crouch_speed := 3.5        ## how fast you move while crouched, in m/s (keep it below the slide start speed)

var sliding := false
var crouching := false     ## low and slow (Ctrl/C held while slow, or stuck under something)
var _boost_cd := 0.0
var _boost_left := 0.0     ## what this slide's boost still has to give (slide_build_up)


func _init() -> void:
	id = &"slide"
	lab_section = "Slide"


func active() -> bool:
	return sliding


## Sliding never stops another move starting (off a ledge mid-slide you can still slam).
func blocks_others() -> bool:
	return false


func is_low() -> bool:
	return sliding or crouching


func tick(delta: float, _on_floor: bool) -> void:
	_boost_cd = maxf(_boost_cd - delta, 0.0)


## The key: fast = slide, slow = crouch (hold). Low, you stand up once it's released and
## there's room above you.
func before_move(on_floor: bool, hvel: Vector3) -> Vector3:
	var held := Input.is_action_pressed("slide")
	if on_floor and not sliding and held and hvel.length() > slide_min_speed:
		crouching = false
		hvel = start_slide(hvel)
	if sliding and (not held or (on_floor and hvel.length() < slide_end_speed)):
		stop()
		if slide_instant_stop and on_floor:   # (off a ledge you fly on as fast as you slid)
			hvel = hvel.limit_length(player.max_ground_speed())
	if sliding:
		hvel = _build_up(hvel)
	if on_floor and not sliding and not crouching and held and crouch_enabled:
		crouching = true
		player.set_height(player.slide_height)
	if crouching and not (held and crouch_enabled):
		try_stand()
	return hvel


func ground(delta: float, hvel: Vector3, wish: Vector3) -> Variant:
	if crouching:   # also: stuck low under something after a slide
		return wish * crouch_speed if player.instant_ground else hvel.move_toward(wish * crouch_speed, player.ground_accel * delta)
	if not sliding:
		return null
	hvel = hvel.move_toward(Vector3.ZERO, slide_friction * delta)
	var n := player.get_floor_normal()
	hvel += Vector3(n.x, 0.0, n.z) * slope_accel * delta
	if wish != Vector3.ZERO:
		var spd := hvel.length()
		hvel = (hvel + wish * slide_steer * spd * delta).limit_length(spd)
	return hvel


## Jumping stands you up (from a crouch, if there's room); out of a slide, with a bonus.
func jumped_off_ground(hvel: Vector3) -> Vector3:
	if crouching:
		try_stand()
	if sliding:
		force_stand()
		if hvel.length_squared() > 0.01:
			hvel += hvel.normalized() * slide_jump_bonus
	return hvel


## The boost, a bit every step, the way you're going (slide_build_up: how long it takes).
func _build_up(hvel: Vector3) -> Vector3:
	if _boost_left <= 0.0 or hvel.length_squared() <= 0.01:
		return hvel
	var now := _boost_left
	if slide_build_up > 0.0:
		now = minf(now, slide_boost * player.get_physics_process_delta_time() / slide_build_up)
	_boost_left -= now
	return hvel + hvel.normalized() * now


func start_slide(hvel: Vector3) -> Vector3:
	sliding = true
	_boost_left = 0.0
	player.set_height(player.slide_height)
	if _boost_cd <= 0.0 and hvel.length_squared() > 0.01:
		_boost_cd = slide_boost_cooldown
		player.move_feel.play(&"slide")
		if slide_build_up > 0.0:
			_boost_left = slide_boost   # (_build_up gives it, from this step on)
			return hvel
		return hvel + hvel.normalized() * slide_boost
	return hvel


## A slam landed with the key held: sliding `way` from this step on, as fast as a slide from running, or as you were going sideways if that's more.
func start_from_slam(way: Vector3, sideways: float) -> Vector3:
	_boost_cd = 0.0
	crouching = false
	var run := player.max_ground_speed()
	var speed := maxf(start_slide(way * run).length(), sideways)
	_boost_left = clampf(run + slide_boost - speed, 0.0, _boost_left)
	return way * speed


## End a slide (released, too slow, launched, hooked): you stay low as crouched and
## stand up when Ctrl/C is up and there's room (never with the short collider stuck on).
func stop() -> void:
	if sliding:
		sliding = false
		crouching = true


## A respawn leaves it: key still held, you slide on as you move off from the spawn point; let go, you stand up.
func reset() -> void:
	pass


func try_stand() -> void:
	if not sliding and not crouching:
		return
	# Don't stand up into a ceiling.
	if player.test_move(player.global_transform, Vector3.UP * (player.stand_height - player.slide_height)):
		return
	force_stand()


func force_stand() -> void:
	sliding = false
	crouching = false
	player.set_height(player.stand_height)
