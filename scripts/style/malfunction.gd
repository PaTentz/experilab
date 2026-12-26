class_name Malfunction
extends PlayerPart
## XXX (docs/style_meter.md, "XXX"): at X the style meter goes on filling where you don't see it. Full, she is ready to malfunction:
## the letter stutters and her arms twitch. You press the key and for some seconds she's a pure killing machine: hold the attack of a
## blade or your fist and she throws herself from one enemy to the next, always the one nearest your crosshair. Let go and she stops;
## all the rest is as always. A blow costs no rank meanwhile. It runs out by itself: you're still at X, nothing is taken.
## It is player.malfunction. The meter (StyleMeter) keeps the points, this is what they do.

signal ready_changed(now: bool)   ## you can let it out / not any more
signal started
signal ended
signal twitched(strength: float)  ## her arms jerk (HeldMotion)
signal leapt(at: Node)            ## she throws herself at this one

const KEY := "throw"              ## the input it is on: G (there is nothing to throw yet)
const KNOWN := &"xxx"             ## (StyleFound) you have let it out before: the key isn't shown any more
const BLADE := &"blade"
const FIST := &"fist"
const NEAR := 0.55                ## a leap ends this near, as a share of the attack's reach
const GIVES_UP := 0.7             ## seconds a leap lasts at the most (something is in the way)
const LOOKS_EVERY := 0.05         ## seconds between two looks at who is nearest the crosshair
const READY_TWITCH := 1.1         ## seconds between two twitches while it's ready...
const ACTIVE_TWITCH := 0.45       ## ...and while it's on

## She can malfunction (XXX). Off: at X the meter just stays full, as before.
@export var on := true
## Points past X until she's ready (you don't see them fill). More = it comes less often. X itself takes 1600.
@export_range(0.0, 10000.0, 10.0, "or_greater") var over_points := 1280.0
## How long it lasts, in seconds.
@export_range(0.5, 60.0, 0.5, "or_greater", "suffix:s") var lasts := 8.0
## How far away an enemy can be for her to throw herself at it, in metres.
@export_range(1.0, 100.0, 0.5, "or_greater", "suffix:m") var leap_range := 15.0
## How fast she flies at it, in metres per second. Your own speed stays what it was.
@export_range(5.0, 200.0, 1.0, "or_greater", "suffix:m/s") var leap_speed := 60.0
## How far off your crosshair she still finds one, in degrees across. 120 = most of what you see. Less = you have to aim more.
@export_range(5.0, 360.0, 5.0) var leap_width := 120.0
## How hard her arms twitch, while she's ready and while it's on. 0 = not at all.
@export_range(0.0, 5.0, 0.1, "or_greater") var twitch := 1.0

var ready_now := false     ## the meter is full: the key lets it out
var active := false        ## it's on
var left := 0.0            ## seconds of it left
var target: Node3D         ## who the next leap goes to, or this one does (null: nobody, or you hold no attack)

var _leaping := 0.0        ## seconds into a leap (0 = none)
var _look_wait := 0.0
var _twitch_wait := 0.0


func _init() -> void:
	lab_section = "Malfunction"
	lab_tab = "Health & style"


func lab_needs() -> Dictionary:
	var meter := {"Style meter/on": [true], "Style meter/different_on": [true]}
	var out := {"on": meter}
	for p: String in ["over_points", "lasts", "leap_range", "leap_speed", "leap_width", "twitch"]:
		out[p] = {"on": [true]}.merged(meter)
	return out


func setup() -> void:
	player.died.connect(_over)
	player.respawned.connect(_over)


## It exists: switched on, with the meter it goes with.
func can_come() -> bool:
	return on and player.style.on and player.style.different_on


## The key is worth showing: you're ready and never did it.
func shows_key() -> bool:
	return ready_now and not StyleFound.is_found(KNOWN)


## How much of it is left, 0..1.
func share_left() -> float:
	return clampf(left / maxf(lasts, 0.001), 0.0, 1.0) if active else 0.0


## She leads your attack now: she's on her way to somebody (the blade's own click waits).
func leads() -> bool:
	return active and target != null


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_watch()
	_twitches(delta)
	if ready_now and Input.is_action_just_pressed(KEY) and _able():
		start()
	if not active:
		return
	left -= delta
	if left <= 0.0:
		stop()
	else:
		_hunt(delta)


## Let it out (also for tests and the console).
func start() -> void:
	if active or not can_come():
		return
	active = true
	left = lasts
	_set_ready(false)
	StyleFound.add([KNOWN])
	started.emit()


## It ran out: still at X, a full bar, the number from the start again.
func stop() -> void:
	if not active:
		return
	_over()
	player.style.came_down()


func _over() -> void:
	target = null
	_leaping = 0.0
	_set_ready(false)
	if active:
		active = false
		left = 0.0
		ended.emit()


func _watch() -> void:
	var meter := player.style
	if active and not (can_come() and meter.in_fight()):   # (nobody left to fight: it's over)
		stop()
	_set_ready(can_come() and not active and meter.overfed and meter.at_top())


func _set_ready(now: bool) -> void:
	if now == ready_now:
		return
	ready_now = now
	_twitch_wait = 0.0
	ready_changed.emit(now)


func _twitches(delta: float) -> void:
	if twitch <= 0.0 or not (ready_now or active):
		return
	_twitch_wait -= delta
	if _twitch_wait <= 0.0:
		_twitch_wait = (ACTIVE_TWITCH if active else READY_TWITCH) * randf_range(0.5, 1.4)
		twitched.emit(twitch)


## Your hands are your own (not staggered, not down, not in the 3-2-1).
func _able() -> bool:
	return player.health > 0.0 and not player.controls_locked and not player.is_down() and not player.crawling and player.stagger_left <= 0.0 and player.can_process() and player.buttons.live()


# ---------------------------------------------------------------- from one to the next

## The attack you hold: a blade's, else your fist's (&"" = none, or you're doing something else).
func _holding() -> StringName:
	var live := player.buttons.live()
	if player.health <= 0.0 or player.controls_locked or player.stagger_left > 0.0 or player.is_down() or not player.can_process() or not live:
		return &""
	if player.dash.active() or player.slam.active() or player.sword.guarding_now():
		return &""
	if player.sword.in_hand() and not player.arsenal.changing(player.sword) and not player.sword.guard.broken() and player.buttons.held(player.sword, &"slash"):
		return BLADE
	if player.fist.enabled and not player.arsenal.paired() and Input.is_action_pressed("melee"):
		return FIST
	return &""


func _hunt(delta: float) -> void:
	var with := _holding()
	if with == &"":
		target = null
		_leaping = 0.0
		return
	_look_wait -= delta
	if _gone(target) or (_leaping <= 0.0 and _look_wait <= 0.0):
		_look_wait = LOOKS_EVERY
		_leaping = 0.0
		target = _nearest_aim()
	if target == null or not _through(with):
		return
	var reach := (player.sword.st.reach if with == BLADE else player.fist.reach) * NEAR
	if Combat.surface_distance(target, _eye()) > reach and _leaping < GIVES_UP:
		if _leaping <= 0.0:
			leapt.emit(target)
		_leaping += delta
		if _leap(reach, delta):
			return
	if _strikes(with):
		_leaping = 0.0


## The last blow is through them: she can go on to the next (it needn't be over).
func _through(with: StringName) -> bool:
	if with == FIST:
		return player.fist.since_punch >= player.fist.active_time
	var swing := player.sword.swing
	return not swing.on() or swing.time > swing.cuts_till()


## She's there: the blow falls as soon as your weapon can (true: it did).
func _strikes(with: StringName) -> bool:
	if with == FIST:
		if player.fist.since_punch < player.fist.cooldown:
			return false
		player.fist.punch()
		return true
	if player.sword.swinging():
		return false
	player.sword.forget_click()
	player.sword.slash()
	return true


func _eye() -> Vector3:
	return player.camera.global_position


func _gone(who: Node3D) -> bool:
	return who == null or not is_instance_valid(who) or not Combat.is_alive(who)


## The living one nearest your crosshair, in range, with nothing in between.
func _nearest_aim() -> Node3D:
	var eye := _eye()
	var ahead := -player.camera.global_basis.z
	var best: Node3D = null
	var best_dot := Combat.cone(leap_width)
	for t: Node in Combat.enemies(get_tree()):
		if not t is Node3D or not Combat.is_alive(t) or Combat.surface_distance(t, eye) > leap_range:
			continue
		var dot := (Combat.center(t) - eye).normalized().dot(ahead)
		if dot > best_dot and Combat.reaches(eye, t):
			best_dot = dot
			best = t as Node3D
	return best


## A tick of the way there, straight at it (your own speed stays; you don't fall meanwhile). False: something stopped her.
func _leap(reach: float, delta: float) -> bool:
	var eye := _eye()
	var way := Combat.closest_point(target, eye) - eye
	var far := maxf(Combat.surface_distance(target, eye) - reach * 0.9, 0.0)
	if player.is_on_floor():
		way.y = maxf(way.y, 0.0)
	else:
		player.velocity.y = maxf(player.velocity.y, 0.0)
	if way.length() < 0.01:
		return false
	var step := way.normalized() * minf(leap_speed * delta, far)
	var was := player.global_position
	var met := player.move_and_collide(step)
	if met != null and met.get_collider() != target:   # (along a wall or the floor, not into it)
		player.move_and_collide(met.get_remainder().slide(met.get_normal()))
	return player.global_position.distance_to(was) > step.length() * 0.1
