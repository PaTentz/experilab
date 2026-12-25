class_name GunView
extends Node3D
## How the gun in your hands looks and moves (the Gun's "Model" node). It holds each weapon's
## model (WeaponDef.hands_model), puts it on screen and moves it: the shared HeldMotion (trails
## your look and moves, steps, breathing, jolts for jumps, landings, dashes, hits and the
## grapple, all scaled by the gun's handling_weight), kick, the muzzle flash, and the poses for
## aiming, reloading, swapping, each gun's sprint carry, slides, wall-runs and ledge climbs.
## Looks only: nothing here changes a shot. The Gun tells it about shots and swaps; the rest it
## reads from the Gun and the player each frame.

@export var rest_position := Vector3(0.32, -0.28, -0.55)   ## how far forward a gun is held (z; each gun's right / down comes from where its muzzle should land: Placement)
@export var aim_position := Vector3(0.0, -0.24, -0.66)     ## where the gun sits on screen when aiming down sights

@export_group("Placement")
## Where every gun sits on screen: each is moved so its muzzle tip lands on the same spot (long
## guns further back and right, short ones further in), drawn with its own field of view so it
## never grows or shrinks with speed or the field-of-view setting. Aiming down sights is untouched.
@export_range(40.0, 150.0, 1.0) var view_fov := 95.0   ## the gun's own field of view, degrees. Less = the gun looks bigger and closer; more = smaller and further off
@export_range(0.0, 1.5, 0.01) var muzzle_right := 0.26  ## how far right of the middle every muzzle tip lands (in half screen heights: 0.26 is where the rifle always sat, about 57% across on a wide screen). More = the guns sit further right, out of the middle
@export_range(0.0, 1.0, 0.01) var muzzle_down := 0.2  ## how far below the middle every muzzle tip lands (in half screen heights: 0.2 is where the rifle always sat, about 60% down). More = the guns sit lower

@export_group("Motion")
## How every gun moves with you (each gun's own weight scales it: the Handling knobs in its section).
@export var motion_on := true   ## the gun moves with you: trails your turns, steps with you, breathes when still, jolts when you jump, land, dash, get hit or fire the hook. Off: none of that (it still moves aside when you sprint and tilts when you slide or run along a wall)
@export_range(0.0, 10.0) var look_lag := 1.0     ## how far the gun trails behind when you turn the view (Sway Limit: how far at most)
@export_range(0.0, 10.0) var move_lean := 1.0    ## how much strafing, jumping and falling push the gun around (running forward: Run Pullback; how far at most: Sway Limit)
@export_range(0.0, 10.0, 0.05) var sway_limit := 1.0 ## how far turning, strafing, jumping and falling can take the gun at most: 1 = 8 cm and 17 degrees, 2 = twice that (a heavy gun: a little more). With a high Turn Sway or Movement Sway a quick flick reaches it. More = it swings further, less = it stays closer to its place
@export_range(0.0, 10.0) var run_pullback := 1.0 ## how far the gun falls back toward you (and dips a little) when you run forward, more the faster you go. Less = it stays out in view at speed; 0 = it doesn't move back
@export_range(0.0, 0.5, 0.005) var run_pullback_max := 0.09 ## the furthest back running forward takes it, in metres, however fast you go (a heavy gun: a little more). Less = it never hides much, even at dash speed
@export_range(4.0, 60.0) var sway_spring := 16.0 ## how fast the gun springs back into place (lower = looser and floatier)
@export_range(0.0, 1.0) var sway_bounce := 0.35  ## how much the gun overshoots before settling (0 = no overshoot)
@export_range(0.0, 10.0) var step_bob := 1.0     ## how much each step shows (a figure-eight with a dip per footfall)
@export_range(0.0, 15.0) var breathing := 1.0    ## how much the gun drifts when you stand still (0 = frozen)
@export_range(0.0, 15.0) var jolts := 1.0        ## how hard jumps, landings, dashes and the hook jolt the gun (getting hit: Hit Jolts)
@export_range(0.0, 10.0) var hit_jolts := 5.0    ## how hard getting hit knocks the gun in your hand (0 = it doesn't move)

const SLIDE_AT := Vector3(-0.06, -0.06, 0.05)   ## sliding: the gun pulled in low...
const SLIDE_TURN := Vector3(-0.1, 0.05, 0.45)   ## ...and tilted hard
const RELOAD_AT := Vector3(0.0, -0.12, 0.05)    ## reloading: the gun dips...
const RELOAD_TURN := Vector3(-0.6, 0.0, 0.5)    ## ...and tilts
const SWAP_AT := Vector3(0.0, -0.32, 0.08)      ## switching: the gun drops out of view...
const SWAP_TIP := 0.9                           ## ...its barrel tipping down (radians)

var gun: Gun
var motion := HeldMotion.new()   ## the shared motion (the sword has its own copy)
var mantle_pose := 0.0          ## 0..1: how far the gun is tucked away for a ledge climb
var _models: Array[WeaponModel] = []   ## each slot's model in your hands (null: a blade, drawn by the Sword)
var _shown: WeaponModel
var _kick := 0.0   ## how much of the gun's own kick it is in now (1 = a plain shot; below 0 while it bounces forward)
var _kick_v := 0.0   ## how fast that changes (a bounce springs)
var _kick_twist := Vector2.ZERO   ## this shot's random twist (radians): turn, roll
var _flash_time := 0.0       ## seconds of it left
var _flash_age := 0.0
var _flash_look: StreakDef   ## how the flash looks (its gun's shots: size, shape, time, light)
var _flash_full := 1.0       ## how solid it is at its brightest
var _flash_up := 0.0         ## seconds it fades in
var _flash_out := 0.0        ## seconds it fades out
var _sprint_pose := 0.0
var _slide_pose := 0.0
var _wall_roll := 0.0
var _reload_pose := 0.0
var _swap_pose := 0.0
var outside: WeaponModel     ## third person: the gun in his hand on the screen. Streaks and shells come out of that one (null: you see your own)
var squeeze := 1.0           ## how much it is stretched for its own field of view this frame (fov_squeeze)
var _pos := Vector3.ZERO     ## where the gun is (before its own field of view is applied)
var _away := 0.0             ## seconds its model has stood still, put away

@onready var muzzle: Node3D = $Muzzle
@onready var eject: Node3D = $Eject   ## where shells fly out of a model without an Eject marker of its own
@onready var flash: MeshInstance3D = $Muzzle/Flash
@onready var flash_light: OmniLight3D = $Muzzle/FlashLight


## Called by the Gun once it's ready: builds every weapon's model and shows the one in hand.
func setup(g: Gun) -> void:
	gun = g
	_pos = rest_position
	flash.visible = false
	flash_light.visible = false
	WeaponModel.draw_in_front(flash)
	var fallback: PackedScene = null   # a gun with no model of its own shows the first gun's
	for d in Weapons.LIST:
		if fallback == null and g.works(d):
			fallback = d.hands_model
	for d in Weapons.LIST:   # (only the Gun's weapons: another handler draws its own, like the Sword)
		var scene: PackedScene = (d.hands_model if d.hands_model != null else fallback) if g.works(d) else null
		var m: WeaponModel = scene.instantiate() as WeaponModel if scene != null else null
		if m != null:
			m.visible = false
			m.stats = d.stats
			add_child(m)
			WeaponModel.mark_view(m)
		_models.append(m)
	if gun.player == null:   # (opened on its own in the editor: the first gun)
		show_weapon(0)
	else:   # (nothing until the Arsenal says what you hold: it isn't there yet, and the first gun may be one you don't carry)
		visible = false
	if gun.player != null:
		motion.attach(gun.player)
	set_process(gun.player != null)


## The model in your hands now (null: none).
func shown() -> WeaponModel:
	return _shown


## Where the end of the barrel is that you see: streaks start there.
func muzzle_at() -> Vector3:
	return barrel().global_position if barrel() != null else muzzle.global_position


## The end of the barrel of the gun in his hand, in third person (null: first person).
func barrel() -> Node3D:
	return outside.muzzle() if is_instance_valid(outside) else null


## ...and where its shells fly out.
func shells_from() -> Vector3:
	if is_instance_valid(outside):
		return outside.eject_port(outside).global_position
	return (_shown.eject_port(eject) if _shown != null else eject).global_position


## Show this slot's model and move the muzzle (flash, tracers) to its tip.
func show_weapon(slot: int) -> void:
	if not gun.works(Weapons.def(slot)):   # the whole view hides; its own handler draws it (the Sword)
		visible = false
		return
	_catch_up()
	for m in _models:
		if m != null:
			m.visible = false
	_shown = _models[slot] if slot >= 0 and slot < _models.size() else null
	if _shown != null:
		_shown.stats = gun.stats_of(slot)   # (your own copy of its numbers: its timings follow the Lab)
		_shown.visible = true
		_shown.resume(gun.bolt_progress())   # (back mid-bolt: the bolt shows where it is)
		muzzle.position = _shown.muzzle().position


## How the next flash looks (StreakDef): its colour (its light a little deeper, as it was made: 0.8 of the
## green for its 0.9), how solid it is and how it comes and goes, its light with it.
func flash_in(look: StreakDef) -> void:
	var c := look.flash_color
	_flash_full = c.a * look.flash_opacity * Fx.effects_opacity
	_flash_up = maxf(look.flash_fade_in, Fx.effects_fade_in)
	_flash_out = look.flash_fade_out
	_show_flash(0.0)
	var m := flash.material_override as ShaderMaterial
	m.set_shader_parameter(&"color", Color(c, 1.0))
	m.set_shader_parameter(&"spikes", look.flash_spikes if Fx.soft_flashes else 0.0)
	m.set_shader_parameter(&"spike_count", float(look.flash_spike_count))
	m.set_shader_parameter(&"middle", look.flash_middle_color)
	Fx.fit_soft(m)
	m.set_shader_parameter(&"softness", look.flash_softness if Fx.soft_flashes else 0.0)
	_flash_look = look
	flash_light.light_color = Color(c.r, c.g * 0.89, c.b)
	flash_light.omni_range = look.flash_light_reach


func _show_flash(age: float) -> void:
	var k := _flash_full
	if _flash_up > 0.0:
		k *= clampf(age / _flash_up, 0.0, 1.0)
	if _flash_out > 0.0 and age > 0.0:
		k *= clampf(_flash_time / _flash_out, 0.0, 1.0)
	flash.transparency = 1.0 - k
	flash_light.light_energy = (_flash_look.flash_light if _flash_look != null else 3.0) * k


## A shot just left: the gun kicks `kick` times its own Kick in your hands (WeaponStats kick_*) and
## flashes (`weight` 0..1: how heavy the shot is; heavier flashes longer and wider).
func shot(weight: float, kick: float) -> void:
	_kick = kick
	_kick_v = 0.0
	var side := deg_to_rad(gun.stats.kick_side)
	_kick_twist = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * side
	var fl := _flash_look if _flash_look != null else StreakDef.new()
	_flash_time = lerpf(0.045, 0.07, weight) * fl.flash_time + _flash_up + _flash_out
	_flash_age = 0.0
	flash.rotation.z = randf() * TAU
	var r := fl.flash_randomness
	flash.scale = Vector3(fl.flash_width * (1.0 + randf_range(-r, r)), fl.flash_width * (1.0 + randf_range(-r, r)), fl.flash_length * (1.0 + randf_range(-r, r))) \
		* lerpf(1.0, 1.25, weight) * fl.flash_size
	if _shown != null:
		_shown.fired()


func _process(delta: float) -> void:
	_ease_poses(delta)
	if gun.in_hand() or (_shown != null and _shown.playing()):
		_catch_up()
		_show_gun(delta)
	else:   # (put away and at rest: nobody sees it, so its model costs nothing while you hold the sword)
		_away += delta
	# A scoped gun fully aimed gets out of the way: the HUD draws the scope.
	visible = not gun.scoped() and gun.in_hand()
	_tick_kick(delta)
	_tick_flash(delta)
	_tick_motion(delta)
	_place(delta)


## What you're doing, each pose easing in and out: reloading, climbing a ledge, switching, sprinting,
## sliding, running along a wall.
func _ease_poses(delta: float) -> void:
	var player := gun.player
	var dips := gun.reloading and not (_shown != null and _shown.has_own_reload())   # (a gun with its own reload animation shows that instead)
	_reload_pose = lerpf(_reload_pose, 1.0 if dips else 0.0, _ease(14.0, delta))
	var climbing := player.mantle.active() and player.mantle.mantle_feel and player.mantle.phase_t() < 0.7   # (your hand is on the ledge: the gun drops and rolls away)
	mantle_pose = lerpf(mantle_pose, 1.0 if climbing else 0.0, _ease(22.0, delta))
	_swap_pose = player.arsenal.swap_pose() if gun.switching() else move_toward(_swap_pose, 0.0, delta * 8.0)
	_sprint_pose = lerpf(_sprint_pose, 1.0 if player.sprinting else 0.0, _ease(12.0, delta))
	_slide_pose = lerpf(_slide_pose, 1.0 if player.sliding else 0.0, _ease(14.0, delta))
	var wall_roll := -player.wallrun.wall_normal.dot(player.global_basis.x) * 0.2 * _side() if player.wallrun.active() else 0.0
	_wall_roll = lerpf(_wall_roll, wall_roll, _ease(10.0, delta))


func _show_gun(delta: float) -> void:
	if _shown != null and _shown.visible:
		tell(_shown, delta)


## Tells a model of the gun you hold what that gun is doing: it shows it its own way. (Yours, and the one in his hand in third person.)
func tell(m: WeaponModel, delta: float) -> void:
	m.show_reload(gun.reloading, gun.reload_progress, delta)
	m.show_rounds(gun.ammo if gun.has_magazine() else -1, gun.stats.magazine_size)
	m.show_second(gun.second_rested())
	m.show_heat(gun.heat(), gun.overheated_now(), gun.burning_out())
	m.show_state(delta, maxf(gun.charge, gun.second_charge), gun.charging_now())
	m.show_thrown(gun.thrown_out())


## Back in your hands: what was still fading on its model when it was put away (the fire's flare after a shot) went
## on meanwhile, so it's over now, not still to be seen.
func _catch_up() -> void:
	if _away > 0.0 and _shown != null and _shown.visible:
		_shown.show_state(_away, 0.0, false)
	_away = 0.0


## The kick comes back into place: easing, or (Kick Bounce) as a spring that overshoots forward and
## settles, less damped the more bounce.
func _tick_kick(delta: float) -> void:
	var stats := gun.stats
	var rate := stats.kick_return
	if stats.kick_bounce <= 0.0:
		_kick = lerpf(_kick, 0.0, _ease(rate, delta))
		return
	_kick_v += (-rate * rate * _kick - 2.0 * rate * lerpf(1.0, 0.15, stats.kick_bounce) * _kick_v) * delta
	_kick += _kick_v * delta


func _tick_flash(delta: float) -> void:
	_flash_time -= delta
	_flash_age += delta
	if _flash_time > 0.0:
		_show_flash(_flash_age)
	flash.visible = _flash_time > 0.0
	flash_light.visible = flash.visible


## The shared motion (look, steps, breathing, jolts), with this gun's weight.
func _tick_motion(delta: float) -> void:
	motion.enabled = motion_on
	motion.look_lag = look_lag
	motion.move_lean = move_lean
	motion.pullback = run_pullback
	motion.pullback_max = run_pullback_max
	motion.limit = sway_limit
	motion.spring = sway_spring
	motion.bounce = sway_bounce
	motion.steps = step_bob
	motion.breathing = breathing
	motion.jolts = jolts
	motion.hit_jolts = hit_jolts
	motion.hit_lifts = 0.45
	motion.weight = lerpf(motion.weight, gun.stats.handling_weight, _ease(6.0, delta))
	motion.tick(delta)


## Puts it on screen: where it's held, plus the motion, the kick and every pose. Aiming brings it to the
## middle and calms most of it (a little of the gun's weight stays). In your left hand it's all worked out as for the right
## one and then drawn the other way round.
func _place(delta: float) -> void:
	var stats := gun.stats
	var mantle_side := gun.player.mantle.mantle_side * _side()
	var aim := gun.aim_amount
	var steady := 1.0 - aim * 0.85
	var kick := kick_now()
	var hold: Array = _shown.hold_pose() if _shown != null else [Vector3.ZERO, Vector3.ZERO]   # (the sniper rolls over to work its bolt)
	var rest := rest_for(_shown) if _shown != null else rest_position
	var target: Vector3 = rest.lerp(aim_position, aim) + gun.sided(motion.offset) * steady \
		+ (stats.carry_offset * _sprint_pose + SLIDE_AT * _slide_pose) * (1.0 - aim) \
		+ Vector3(0.0, 0.0, kick * stats.kick_back) \
		+ RELOAD_AT * _reload_pose + SWAP_AT * _swap_pose \
		+ Vector3(0.05 * mantle_side, -0.22, 0.1) * mantle_pose + hold[0]
	_pos = _pos.lerp(target, _ease(24.0, delta))
	var turn: Vector3 = stats.carry_turn * _sprint_pose + SLIDE_TURN * _slide_pose + gun.sided_turn(motion.turn) * steady + RELOAD_TURN * _reload_pose + hold[1]
	turn.x += kick * deg_to_rad(stats.kick_up) - _swap_pose * SWAP_TIP - mantle_pose * 0.5
	turn.y += kick * _kick_twist.x
	turn.z += kick * _kick_twist.y + _wall_roll + mantle_pose * 0.45 * mantle_side \
		+ _reload_pose * sin(gun.reload_progress * TAU * 2.0) * 0.1
	# Its own field of view: stretched across and up/down (not in depth) by how much wider the view
	# is than the gun's, so it looks the same at any speed or setting. Aiming: the view's own.
	squeeze = lerpf(fov_squeeze(gun.player.camera.fov), 1.0, aim)
	transform = Transform3D(Basis.from_scale(Vector3(squeeze * _side(), squeeze, 1.0)), Vector3.ZERO) * Transform3D(Basis.from_euler(turn), _pos)


## -1 in your left hand (the other way round), else 1.
func _side() -> float:
	return -1.0 if gun.in_left() else 1.0


## How much of its kick shows now: less while you aim (its Kick While Aiming).
func kick_now() -> float:
	return _kick * lerpf(1.0, gun.stats.kick_aiming, gun.aim_amount)


## How far to ease toward a target this frame at `rate` (1/s), the same at any frame rate.
static func _ease(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## How much the gun is stretched across and up/down so it looks drawn with view_fov while the
## camera has `cam_fov` (both degrees): over 1 when the view is wider (a wider view shrinks things).
func fov_squeeze(cam_fov: float) -> float:
	return tan(deg_to_rad(cam_fov) * 0.5) / maxf(tan(deg_to_rad(view_fov) * 0.5), 0.01)


## Where a gun is held so its muzzle tip lands on the shared spot (muzzle_right / muzzle_down),
## held rest_position.z forward: longer guns sit further right and lower.
func rest_for(m: WeaponModel) -> Vector3:
	var mz := m.basis * m.muzzle().position   # (in case a model is scaled)
	var t := tan(deg_to_rad(view_fov) * 0.5)
	var depth := maxf(-(rest_position.z + mz.z), 0.1)
	return Vector3(muzzle_right * depth * t - mz.x, -muzzle_down * depth * t - mz.y, rest_position.z)


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Gun motion"   ## its section in the Lab (F1)
var lab_tab := "Weapons"   ## the Lab tab that section sits in


func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["look_lag", "move_lean", "sway_limit", "run_pullback", "run_pullback_max", "sway_spring", "sway_bounce", "step_bob", "breathing", "jolts", "hit_jolts"]:
		out[p] = {"motion_on": [true]}
	return out
