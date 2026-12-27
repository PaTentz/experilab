class_name Slam
extends Ability
## The ground slam: hold the slide key in mid-air and you drive straight down; landing hits everything
## around you (the same from any height, more off the hook's rope). Let go before you land and it's over: you fall as if
## you hadn't slammed (slam_hold). Hold slide and a way to go as you land
## and you're in a slide at once. Off the grapple rope it keeps at least half the swing and dives harder.

@export_group("Slam")
@export var slam_enabled := true          ## the slide key in mid-air slams you down
@export var slam_hold := true             ## you slam only as long as you hold the key: let go in the air and you fall normally again, with no hit when you land. Off: one press slams you all the way down. (The sword's dive always goes all the way.)
@export var slam_min_height := 1.2       ## you must be at least this high (metres) to slam
@export var slam_speed := 38.0   ## how fast you drop during a slam, in m/s, always this fast: after a long fall, when you already fall faster, a slam slows you down to it (kept so, 2026-12-23)
@export_range(0.0, 1.0, 0.05) var slam_keep_horizontal := 1.0 ## how much of your sideways speed you keep when a slam starts. 1 = all of it (you come down at an angle), 0 = straight down. Off the grapple rope you always keep at least half
@export var slam_radius := 5.0   ## the slam hits everything within this many metres of where you land
@export var slam_color := Color(1.0, 0.55, 0.18)   ## the colour the cracks glow in where you land a slam (and of the ring, with Slam ring > Ring Opacity above 0)
@export var slam_damage := 17.5   ## how much damage the slam does
@export var slam_slide_normal := true    ## slam with the slide key held and a way to go (WASD): the moment you land you're in a normal slide, as fast as one you start running, however fast you came down (faster only if you kept more sideways speed). Off: your fall speed becomes slide speed (Slam To Slide Speed)
@export var slam_slide_ratio := 0.45     ## holding slide and a way to go (WASD) as you land turns this much of your fall speed into slide speed
@export var slam_slide_max := 24.0   ## the fastest a slam can launch you into a slide, in m/s

var last_slam_frame := -1   ## physics frame of the last slam landing (Player: what you stand on breaks from the slam, not from your weight)
var _slamming := false
var _extra := 0.0          ## a slam off the rope dives faster (more shockwave)
var _by_key := false       ## the slide key started it (not the sword's dive): letting go ends it (slam_hold)
var _own_fall := 0.0       ## how fast you'd be going up or down by now without the slam: what letting go gives you back
var _top := -INF            ## the highest you have been since you left the floor (how big the floor breaks)


func _init() -> void:
	id = &"slam"
	lab_section = "Slam"
	phase = Phase.EARLY


func state_flags() -> int:
	return PlayerState.SLAMMING if active() else 0


func tick(_delta: float, on_floor: bool) -> void:
	if on_floor and not _slamming:   # (the step a slam lands, landed() still asks)
		_top = player.global_position.y
	else:
		_top = maxf(_top, player.global_position.y)
	if _slamming and _by_key and slam_hold and not on_floor and not Input.is_action_pressed("slide"):   # (touched the floor already: it lands)
		_let_go()


## You let go of the key in the air: you fall as you would have without the slam (never back up).
func _let_go() -> void:
	_slamming = false
	player.velocity.y = minf(_own_fall, 0.0)


func active() -> bool:
	return _slamming


func try_start(on_floor: bool, _hvel: Vector3, _wish: Vector3) -> void:
	if not on_floor and Input.is_action_just_pressed("slide") and can_slam():
		start()
		_by_key = true


## Allowed to slam now: on, not already, not mid-dash, high enough (the sword's plunge asks too).
func can_slam() -> bool:
	if not slam_enabled or _slamming or player.abilities.busy(self) or player.swim.liquid != null:   # (not mid-dash, not in water)
		return false
	var at := player.global_position
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * slam_min_height, Layers.SOLID, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Start diving down now, keeping this share of your sideways speed (the sword's plunge starts one too, with its own).
func start(keep := slam_keep_horizontal) -> void:
	_slamming = true
	_by_key = false
	_own_fall = player.velocity.y
	_extra = 0.0
	var grapple := player.grapple
	if grapple.carries_you() and grapple.rope_slam:   # off the rope: keep half the swing, dive harder
		keep = maxf(keep, 0.5)
		_extra = minf(player.velocity.length() * 0.4, 16.0)
	grapple.release()
	player.wallrun.stop()
	player.velocity.x *= keep
	player.velocity.z *= keep
	player.velocity.y = -(slam_speed + _extra)
	player.move_feel.play(&"slam")


func holds_fall() -> bool:
	return _slamming


func fall(delta: float, _hvel: Vector3) -> Vector3:
	_own_fall -= player.pull_now() * delta
	if player.max_fall_speed > 0.0:
		_own_fall = maxf(_own_fall, -player.max_fall_speed)
	player.velocity.y = -(slam_speed + _extra)
	return Vector3(player.velocity.x, 0.0, player.velocity.z)   # (what start() left you; the step's own copy is from before it)


func stops_jumps() -> bool:
	return _slamming


## Landing from a slam: shockwave damage, and fall speed -> slide speed if slide is held.
func landed(fall_speed: float) -> void:
	if not _slamming:
		return
	_slamming = false
	last_slam_frame = Engine.get_physics_frames()
	var at := player.global_position
	var power := clampf(fall_speed / slam_speed, 0.5, 1.5)
	Fx.shockwave(at + Vector3.UP * 0.05, slam_radius, slam_color, Fx.slam_ring)
	Fx.break_floor(at, slam_radius, slam_color, Fx.slam_floor.share(_top - at.y), Fx.slam_floor, Fx.slam_pieces)
	player.move_feel.play(&"slam_land", (0.35 * power + 0.4) / 0.75)   # (1 at Slam Speed, a little more for a faster one)
	player.camera.land_impulse(fall_speed * 0.6)
	var blow := Strike.new()
	blow.hit_sparks = Fx.slam_hits
	for t: Node in Combat.hittables(get_tree()):
		var d := maxf(Combat.surface_distance(t, at), 0.0)
		if d <= slam_radius and Combat.can_hurt(t) and Combat.reaches(at + Vector3.UP * 0.3, t):   # (not through a wall)
			var dmg := slam_damage * power * lerpf(1.0, 0.5, d / slam_radius)
			var result := Combat.strike_bare(t, &"slam", dmg, Combat.closest_point(t, at), blow)   # (the weapon in your hands adds its slam effects)
			if result.damage > 0.0:
				player.hit_confirmed.emit(result)
	if DeadBodies.any():
		DeadBodies.slammed(at, slam_radius, slam_damage * power, player)
	var dir := player.keys_way()
	if Input.is_action_pressed("slide") and dir != Vector3.ZERO:   # (no way pressed: you only land)
		if slam_slide_normal:
			dir = player.slide.start_from_slam(dir.normalized(), Vector2(player.velocity.x, player.velocity.z).length())
		else:
			dir = dir.normalized() * minf(maxf(dir.length(), fall_speed * slam_slide_ratio), slam_slide_max)
		player.velocity.x = dir.x
		player.velocity.z = dir.z
	player.slammed.emit(fall_speed)
	net_event.emit("land", [player.global_position, slam_radius])


func give_way() -> void:
	_slamming = false


func show_remote(kind: String, args: Array, r: Node3D, _at: Vector3) -> void:
	if kind != "land":
		return
	if r.has_method("act"):
		r.call("act", "slam")   # (their stand-in plays it)
	if args.size() >= 2 and args[0] is Vector3 and (args[0] as Vector3).is_finite():
		Fx.shockwave((args[0] as Vector3) + Vector3.UP * 0.05, clampf(float(args[1]), 0.5, 20.0), slam_color, Fx.slam_ring)
		Fx.break_floor(args[0], clampf(float(args[1]), 0.5, 20.0), slam_color, Fx.slam_floor.share(Fx.slam_floor.full_fall * 0.4), Fx.slam_floor, Fx.slam_pieces)   # (how high they fell from isn't sent)
		Sfx.play("slam", args[0])


func lab_needs() -> Dictionary:
	var out := needs_all("slam_enabled")
	for p: String in ["slam_slide_ratio", "slam_slide_max"]:
		out[p] = {slam_enabled = [true], slam_slide_normal = [false]}
	return out


## The Lab's line over the slam's knobs.
func lab_readout() -> String:
	return "Damage in the middle: %s from any height, up to %s off the hook's rope, half that at the edge  ·  an Undertaker has %s health" % [
		TimeToKill.text(slam_damage), TimeToKill.text(slam_damage * minf(1.0 + 16.0 / slam_speed, 1.5)), TimeToKill.text(TimeToKill.health())]
