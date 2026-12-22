extends Node
## Autoload "Fx": hit-stop, screen-shake requests and one-shot visual effects.
## Usage from anywhere:  Fx.shake(0.3)   Fx.hitstop(0.06)   Fx.kill_burst(pos, color)
##
## Performance: every mesh/material/shape used by effects is built once in _ready
## and shared. Only effects that fade their own alpha get a per-instance material.

## Camera rigs listen to this instead of Fx knowing about the player.
signal shake_requested(amount: float)

const NORMAL_EXPLOSION_SHAKE := 0.35   ## explosion_shake as it comes (what shakes harder or softer on its own follows the setting from here)
const StartupLog := preload("res://scripts/game/startup_log.gd")
const COIN_GOLD := Color(1.0, 0.8, 0.2)   ## the colour of coins on screen (the HUD counter)

@export_group("Feel")
@export var hitstop_enabled := true   ## big hits freeze the game for a split second, to make them feel heavy
@export var hitstop_duration_scale := 1.0   ## makes every hit freeze longer or shorter (1 = normal, 0 = none)
@export var hitstop_time_scale := 0.03       ## how frozen the game gets during a hit freeze (0 = fully stopped, 1 = no slowdown)
@export var world_time_scale := 1.0:        ## the speed of the whole game (1 = normal, below 1 = slow motion)
	set(v):
		world_time_scale = clampf(v, 0.05, 4.0)
		if not _in_hitstop:
			Engine.time_scale = _base_scale()

@export var slowmo_key := false:          ## F3 turns slow motion on and off, to study an attack or a timing
	set(v):
		slowmo_key = v
		if not v:
			_key_slow = false
		_apply_scale()
@export var slowmo_key_speed := 0.3:      ## game speed while F3 slow motion is on (0.3 = 30% speed)
	set(v):
		slowmo_key_speed = clampf(v, 0.05, 1.0)
		_apply_scale()

@export var finisher_enabled := true        ## killing a boss plays slow motion, a zoom and confetti
@export var finisher_slowmo := 0.2          ## how slow the game gets at the start of the boss kill (0.2 = 20% speed)
@export var finisher_time := 1.4            ## seconds it takes to ease back to normal speed after a boss kill

@export_group("Effects")
@export var tracers_enabled := true   ## shots leave a visible streak
@export var impacts_enabled := true   ## hits make a puff and sparks where they land
@export var bullet_holes_enabled := true   ## shots leave holes on walls and floors
@export var casings_enabled := true   ## guns throw out empty shell casings
@export_range(0, 400) var max_bullet_holes := 80   ## the most bullet holes kept at once; the oldest goes when a new one comes. More = walls stay marked longer, a bit slower
@export_range(0.5, 120.0, 0.5) var bullet_hole_time := 5.0   ## how long a bullet hole stays before it shrinks away, in seconds
@export_range(0, 100) var max_casings := 24   ## the most shell casings lying around at once; the oldest goes first. More = messier floors, a bit slower
@export_range(0.2, 60.0, 0.1) var casing_time := 2.0   ## how long a shell casing lies around, in seconds
@export_range(0, 400) var max_body_pieces := 48   ## the most pieces of broken bodies lying around at once; the oldest goes first. More = messier fights, a bit slower

@export_group("Transparency")
@export_range(0.0, 1.0, 0.05) var effects_opacity := 1.0      ## one slider over every effect of a fight (bullets, gun flashes, hits, explosions, rings, bits, the sword's arc): 1 = as they are, 0.5 = you see through them, 0 = gone. Enemies' own shots stay solid, so you can always see them coming
@export_range(0.0, 1.0, 0.05) var weapon_opacity := 1.0:      ## how solid the weapon and the arm in your hands are. Less = you see the fight through them, 0 = no weapon on screen
	set(v):
		weapon_opacity = v
		WeaponModel.hands_opacity = v
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group(WeaponModel.IN_HANDS):
				(n as GeometryInstance3D).transparency = 1.0 - v
@export var weapon_in_front := true:      ## the weapon and the arm in your hands are drawn in front of everything, so they never sink into a wall or an enemy you stand against. Off: they go into it
	set(v):
		weapon_in_front = v
		WeaponModel.set_in_front(v, get_tree() if is_inside_tree() else null)
@export_range(0.0, 0.5, 0.01) var effects_fade_in := 0.0      ## how long every effect takes to appear, in seconds (hits, explosions, rings, kills, bits, bullets). 0 = at once; more = softer, less punch
@export_range(0.0, 1.0, 0.05) var slash_opacity := 1.0        ## how solid the sword's glowing arc and the bright line on what it cuts are. 0 = gone
@export_range(0.0, 1.0, 0.05) var rope_opacity := 1.0         ## how solid your hook and its rope are. 0 = gone
@export_range(0.0, 1.0, 0.05) var rope_fade_in := 0.0         ## how long the rope takes to appear when you fire the hook, in seconds. 0 = at once
@export_range(0.0, 2.0, 0.05) var rope_fade_out := 0.0        ## how long the rope takes to fade away after you let go, in seconds. 0 = gone at once
@export_range(0.0, 1.0, 0.05) var hit_flash_opacity := 1.0    ## how solid the round flash where something gets hit is (every weapon, walls too). Each gun has its own on top, with the gun in the Weapons tab. 0 = gone
@export_range(0.0, 1.0, 0.01) var hit_flash_fade_out := 0.0   ## how long that flash takes to fade out, in seconds. 0 = it shrinks away instead, as always

@export_group("Soft bullets")
## On = bullets, their trails and beams are soft lines of light (how soft: each gun's Softness, with its shots). Off = the solid bars they were before.
@export var soft_bullets := true

@export_group("Soft glow")
## On = gun flashes, hits, explosions and kills are soft light. Off = the hard balls they were before (the sliders below do nothing to them then).
@export var soft_flashes := true
## How soft the edges of every round flash are (hits, explosions, kills, smoke; the flash at a gun's tip has its own, with its shots): 0 = hard balls, 0.5 = soft edges, 1 = light that fades out from the middle.
@export_range(0.0, 1.0, 0.05) var glow_softness := 0.9
## How white-hot the middle of flashes and soft bullets is: 0 = one colour all over, 1 = a white heart with the colour round it.
@export_range(0.0, 1.0, 0.05) var glow_core := 0.6
## How much brighter than the world flashes and soft bullets burn. More = they light up the air round them, 0 = flat colour.
@export_range(0.0, 6.0, 0.1) var glow_power := 1.0

@export_group("Hit numbers and words together")
## How solid the numbers and words that pop up over what you hit are, both at once: 1 = solid, 0.5 = half see-through, 0 = gone. Nothing else: everything else on the screen has its own slider.
@export_range(0.0, 1.0, 0.05) var pop_opacity := 1.0
## How big those numbers and words are, both at once (1 = normal, 2 = double). Nothing else changes.
@export_range(0.25, 3.0, 0.05) var pop_size := 1.0

@export_group("Damage numbers")
## Drawn on the screen over the hit, so they read the same near and far (a rail hit at 80 m too).
@export var damage_numbers := true   ## damage numbers pop up over what you hit (they stay readable at any distance)
@export_range(8.0, 64.0, 1.0) var number_size := 26.0        ## how big damage numbers are, in pixels at 1080p
@export_range(1.0, 2.5, 0.05) var number_crit_scale := 1.5   ## how much bigger critical-hit numbers are (1.5 = 50% bigger)
@export_range(0.0, 150.0, 1.0) var number_rise := 46.0       ## how far damage numbers float up, in pixels
@export_range(0.2, 2.0, 0.05) var number_time := 0.6         ## how long damage numbers stay on screen, in seconds
@export_range(1.0, 2.0, 0.05) var number_pop := 1.3          ## damage numbers start this much bigger and snap down to size (1 = no pop)
@export_range(0.0, 1.0, 0.05) var number_opacity := 1.0      ## how solid damage numbers are: 1 = solid, 0.5 = you see the enemy through them, 0 = gone
@export_range(0.0, 1.0, 0.01) var number_fade_in := 0.0        ## how long a damage number takes to appear, in seconds. 0 = at once (the snappiest)
@export_range(0.0, 0.95, 0.05) var number_fade_from := 0.35  ## when they start to fade: 0 = fading from the moment they appear, 0.9 = solid almost to the end
@export_range(0.0, 1.5, 0.01) var number_join := 0.0         ## hits on the same spot within this many seconds add up into one growing number. 0 = a number for every shot (a shotgun blast is one shot), 0.3 = the rifle shows one running total
@export_range(0.0, 150.0, 1.0) var number_scatter := 16.0    ## how far apart numbers land from each other, in pixels. More = they cover each other less but spread over the enemy, 0 = all on one spot
@export_range(0.0, 0.6, 0.01) var number_outline := 0.22     ## how thick the dark edge round the digits is (a share of their size). More = reads on any background, 0 = none
@export var number_color := Color(1.0, 0.95, 0.3)            ## the colour of a normal hit
@export var number_crit_color := Color(1.0, 0.4, 0.15)       ## the colour of a hit on a weak spot

@export_group("Words over enemies")
@export var words := true   ## words pop up over an enemy when something happens to it (a condition starting, CRASH)
@export_range(0.0, 1.0, 0.05) var word_opacity := 1.0   ## how solid those words are: 1 = solid, 0 = gone
@export_range(0.0, 1.0, 0.01) var word_fade_in := 0.0    ## how long those words take to appear, in seconds. 0 = at once
@export_range(0.0, 0.95, 0.05) var word_fade_from := 0.33   ## when they start to fade out: 0 = from the moment they appear, 0.9 = solid almost to the end
@export_range(8.0, 64.0, 1.0) var word_size := 22.0     ## how big those words are, in pixels at 1080p
@export_range(0.2, 3.0, 0.05) var word_time := 0.6      ## how long those words stay, in seconds
@export_range(0.0, 150.0, 1.0) var word_rise := 46.0    ## how far those words float up, in pixels

@export_group("Conditions on enemies")
@export_range(0.0, 1.0, 0.05) var badge_opacity := 1.0   ## how solid the names over an enemy's head are (MARKED, BURNING): 1 = solid, 0 = gone
@export_range(0.0, 2.0, 0.05) var condition_fade_in := 0.0    ## how long a condition's name and its layer over the body take to appear, in seconds. 0 = at once
@export_range(0.0, 3.0, 0.05) var condition_fade_out := 0.0   ## how long they take to go away when it ends, in seconds. 0 = at once
@export_range(0.3, 3.0, 0.05) var badge_size := 1.0      ## how big those names are (1 = normal)
@export_range(0.0, 1.0, 0.05) var meter_opacity := 1.0   ## how solid the small rings filling up beside an enemy's health bar are: 1 = solid, 0 = gone
@export_range(0.3, 3.0, 0.05) var meter_size := 1.0      ## how big those rings are (1 = normal)
@export_range(0.0, 1.0, 0.05) var coat_opacity := 1.0    ## how strong the coloured layer over an enemy's body is (ice, oil): 1 = normal, 0 = gone

var _root: Node3D
var _hitstop_until := 0.0
var frame_clock := false   ## tests (run at --fixed-fps 60): now() counts frames, a 60th of a second each, not the real clock
var _clock := 0.0
var _in_hitstop := false
var _key_slow := false       ## F3 slow-mo is on
## Online, host: above 0 while something the host runs acts (an enemy, the leprechauns); the effects and positional sounds made
## then are passed on to friends' screens too (Net.mirror_fx).
var mirror := 0
var _slowmo := 1.0             ## finisher slow-mo, multiplies world_time_scale
var _wheel_slow := 1.0        ## the weapon wheel's own slow-down (Pad.wheel_time_scale; 1 = none), kept apart so it never cuts a dodge or finisher slow-mo short
var _slowmo_tween: Tween
var _held_slow := 1.0          ## a move's own slow motion, on for as long as the move wants it (hold_slow)
var _held_until := 0.0
signal thawed                 ## a hit freeze just ended
var own_freeze := false        ## the hit landing right now brings its own freeze (a sword's cut): the ones for any big hit or kill stay out of it
var no_freeze := false         ## hits landing right now don't freeze the game (a move that flies through what it hits)
var kill_moment := KillMoment.new()   ## a boss kill's moment: the view turns to it, the HUD fades, the end screen waits
var _decals: Array = []    ## untyped: entries may already be freed by their own timers
var _broken: Array = []    ## the broken floors (FloorBreak), the same
var _casings: Array = []
var _num_last := {}   ## the damage number still collecting hits from the same moment (label, amount, crit...)
var _num_layer: CanvasLayer
var _numbers: Array[Dictionary] = []   ## live numbers: label, at (world), age, crit, offset

# Shared resources
var _unshaded_cache: Dictionary = {}
var _hole_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _casing_phys: PhysicsMaterial
var _unit_box: BoxMesh          ## 1x1x1, scaled per use (tracers)
var _sphere_mesh: SphereMesh    ## radius 0.5, scaled per use
var _hole_mesh: QuadMesh
var _casing_mesh: BoxMesh
var _casing_shape: BoxShape3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Effects are animated by tweens every rendered frame, so they must NOT be
	# physics-interpolated (that would make them step at the physics rate).
	add_child(kill_moment)
	_root = Node3D.new()
	_root.name = "FxRoot"
	_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_root)
	_num_layer = CanvasLayer.new()
	_num_layer.name = "DamageNumbers"
	_num_layer.layer = 5   # over the HUD, under the pause menu, codex and Lab
	add_child(_num_layer)

	_unit_box = BoxMesh.new()
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 16
	_sphere_mesh.rings = 8
	_hole_mesh = QuadMesh.new()
	_hole_mesh.size = Vector2(0.16, 0.16)
	_casing_mesh = BoxMesh.new()
	_casing_mesh.size = Vector3(0.035, 0.035, 0.09)
	_casing_shape = BoxShape3D.new()
	_casing_shape.size = _casing_mesh.size

	# Bullet-hole texture: dark soft-edged dot.
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf((1.0 - d) * 4.0, 0.0, 1.0)
			var c := Color(0.08, 0.06, 0.14).lerp(Color(0.35, 0.3, 0.45), smoothstep(0.35, 0.9, d))
			c.a = a
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_hole_mat = StandardMaterial3D.new()
	_hole_mat.albedo_texture = ImageTexture.create_from_image(img)
	_hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(1.0, 0.78, 0.25)
	_brass_mat.metallic = 0.6
	_brass_mat.roughness = 0.35

	_casing_phys = PhysicsMaterial.new()
	_casing_phys.bounce = 0.45
	if DisplayServer.get_name() != "headless":
		_warm_up.call_deferred()


## The first explosion's, parry's and burning body's shaders are made ready now, far under the world, not in the middle of a fight
## (it stuttered for a tenth of a second).
func _warm_up() -> void:
	explosion(Vector3.DOWN * 5000.0, 1.0, Color.WHITE)
	explosion(Vector3.DOWN * 5000.0, 1.0, Color.WHITE, preload("res://resources/fx/grenade_explosion.tres"))   # (a sooty one, with splinters)
	var g := AirGlass.make(parry_glass, Color.WHITE, 1.0)
	_root.add_child(g)
	g.global_position = Vector3.DOWN * 5000.0
	var body := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	body.add_child(m)
	_root.add_child(body)
	body.global_position = Vector3.DOWN * 5000.0
	burn_away(body, body.global_position)
	if _lump_mesh == null:
		_lump_mesh = FloorBreak.lump()
	spray(slam_pieces, Vector3.DOWN * 5000.0, Vector3.UP, [Color.WHITE], 1.0, 4, 1.0, 1.0, 1.0, _lump_mesh)
	var cracks := FloorBreak.make(slam_floor, 1.0, Color.WHITE)
	_root.add_child(cracks)
	cracks.global_position = Vector3.DOWN * 5000.0
	cracks.go(slam_floor)
	body.queue_free()


func _process(delta: float) -> void:
	if frame_clock:
		_clock += 1.0 / 60.0   # (tests run at --fixed-fps 60: one frame is a 60th of a second, slow motion or not)
	if _in_hitstop and _now() >= _hitstop_until:
		_in_hitstop = false
		Engine.time_scale = _base_scale()
		thawed.emit()
	if _held_slow < 1.0 and _now() >= _held_until:
		end_slow()
	_update_numbers(0.0 if get_tree().paused else delta)


## Drop every live effect and end any hit-stop (used on restart).
func clear() -> void:
	for c in _root.get_children():
		c.queue_free()
	for n in _numbers:
		(n["label"] as Label).queue_free()
	_numbers.clear()
	_num_last.clear()
	_decals.clear()
	_broken.clear()
	_casings.clear()
	_in_hitstop = false
	if _slowmo_tween != null:
		_slowmo_tween.kill()
	_slowmo = 1.0
	_held_slow = 1.0
	_wheel_slow = 1.0
	Engine.time_scale = _base_scale()
	thawed.emit()


func _base_scale() -> float:
	return world_time_scale * minf(_slowmo, _held_slow) * _wheel_slow * (slowmo_key_speed if _key_slow else 1.0)


func _apply_scale() -> void:
	if not _in_hitstop:
		Engine.time_scale = _base_scale()


## F3 slow-mo is on right now.
func key_slowmo() -> bool:
	return _key_slow


func toggle_key_slowmo() -> void:
	if not slowmo_key:
		return
	_key_slow = not _key_slow
	_apply_scale()
	Telemetry.log_event("slowmo", {"on": _key_slow})


func _input(event: InputEvent) -> void:
	if slowmo_key and event.is_action_pressed("slowmo"):   # (F3: the project's input map)
		toggle_key_slowmo()
		get_viewport().set_input_as_handled()


## Boss-kill finisher: drop into slow-mo, ease back to full speed on real time,
## confetti everywhere, camera zooms in.
func finisher(at: Vector3, target: Node3D = null) -> void:
	kill_moment.play(target, at)
	if not finisher_enabled:
		return
	slowmo(finisher_slowmo, finisher_time)
	for i in 6:
		confetti(at + Vector3(randf_range(-2.5, 2.5), randf_range(1.0, 5.0), randf_range(-2.5, 2.5)), boss_confetti)
	var p := Players.local()
	if p != null:
		p.camera.punch_fov(-14.0)


## Drop to this game speed, hold, then ease back to full speed (`time` in real seconds).
## A deeper slow-mo already running wins over a lighter one.
func slowmo(scale: float, time: float) -> void:
	if _slowmo_tween != null and _slowmo_tween.is_running():
		if _slowmo < scale:
			return
		_slowmo_tween.kill()
	_set_slowmo(scale)
	_slowmo_tween = create_tween().set_ignore_time_scale(true)
	_slowmo_tween.tween_interval(time * 0.35)
	_slowmo_tween.tween_method(_set_slowmo, scale, 1.0, time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## This game speed until end_slow(), at most this many real seconds. Next to another slow motion the slower one counts.
func hold_slow(scale: float, most: float) -> void:
	_held_slow = clampf(scale, 0.02, 1.0)
	_held_until = _now() + most
	_apply_scale()


## Back to full speed at once (nothing held: nothing happens).
func end_slow() -> void:
	if _held_slow < 1.0:
		_held_slow = 1.0
		_apply_scale()


func slow_held() -> bool:
	return _held_slow < 1.0


## The speed a move holds the game at (1: none does).
func held_scale() -> float:
	return _held_slow


## The weapon wheel's slow-down (1 = full speed). Multiplies with every other slow-down.
func set_wheel_slow(v: float) -> void:
	_wheel_slow = clampf(v, 0.05, 1.0)
	if not _in_hitstop:
		Engine.time_scale = _base_scale()


func _set_slowmo(v: float) -> void:
	_slowmo = v
	if not _in_hitstop:
		Engine.time_scale = _base_scale()


## The clock hit-stop, the kill moment and the hit numbers run on: real seconds in the game
## (slow motion mustn't slow its own end); in tests (frame_clock) a 60th of a second per frame,
## so a hit-stop lasts the same frames however fast the machine runs them.
func now() -> float:
	return _clock if frame_clock else Time.get_ticks_usec() / 1000000.0


func _now() -> float:
	return now()


## Parent for all spawned effects (non-interpolated).
func world() -> Node3D:
	return _root


# ---------------------------------------------------------------- feel

## Freeze (almost) everything for a split second. Overlapping calls extend it.
func hitstop(duration: float, time_scale := -1.0) -> void:
	if no_freeze or not hitstop_enabled or duration * hitstop_duration_scale <= 0.0:
		return
	_hitstop_until = maxf(_hitstop_until, _now() + duration * hitstop_duration_scale)
	_in_hitstop = true
	Engine.time_scale = (hitstop_time_scale if time_scale < 0.0 else time_scale) * _base_scale()


## Real seconds the freeze on now still lasts (0: none).
func freeze_left() -> float:
	return maxf(_hitstop_until - _now(), 0.0) if _in_hitstop else 0.0


func shake(amount: float) -> void:
	shake_requested.emit(amount)


# ---------------------------------------------------------------- helpers

## Shared opaque unshaded material per color (cached).
func unshaded(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _unshaded_cache.has(key):
		return _unshaded_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_unshaded_cache[key] = m
	return m


## Fresh fading material (alpha is animated, so it can't be shared).
func fading(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## opacity: how solid it is (1 = as its material is), under the Lab's one slider for all effects.
const SOFT_GLOW := preload("res://assets/shaders/soft_glow.gdshader")
var _soft_cache := {}


## A soft ball of light for a sphere mesh (the Lab's Soft glow). `hot`: how much of the white middle and
## the extra brightness it gets (smoke: 0). Its own material, so its colour can fade (_fade_soft).
func soft(color: Color, hot := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOFT_GLOW
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"blend_near", 0.6)
	fit_soft(m, hot)
	return m


func fit_soft(m: ShaderMaterial, hot := 1.0) -> void:
	var on := 1.0 if soft_flashes else 0.0
	m.set_shader_parameter(&"softness", glow_softness * on)
	m.set_shader_parameter(&"core", glow_core * hot * on)
	m.set_shader_parameter(&"glow", glow_power * hot * on)


## The same for something whose colour never changes while it's up (shared, per colour).
func _soft_still(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _soft_cache.has(key):
		_soft_cache[key] = soft(color)
	fit_soft(_soft_cache[key])
	return _soft_cache[key]


const SOOTY_FIRE := preload("res://assets/shaders/sooty_fire.gdshader")


## A ball of dirty fire for a sphere mesh. `heat`: 1 = flames, 0.3 = smoke with some left in it. Fades as a soft one does (_fade_soft).
func sooty(color: Color, heat: float, soot: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOOTY_FIRE
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"heat", heat)
	m.set_shader_parameter(&"soot", soot)
	m.set_shader_parameter(&"own", randf() * 50.0)
	return m


const SOFT_BULLET := preload("res://assets/shaders/soft_bullet.gdshader")
var _line_cache := {}


## What a bullet, its trail (`strength`: how solid) or a beam is drawn with: a soft line of light, or the
## solid bar it was (the Lab's soft_bullets). `tail`: how much it fades towards its back end. Shared per look.
func soft_line(color: Color, tail: float, strength := 1.0, look: StreakDef = null, taper := false) -> Material:
	if not soft_bullets:
		return unshaded(color) if strength >= 1.0 else _see_through(Color(color, strength))
	var soft := look.bullet_softness if look != null else 0.8
	var mid := look.middle_color if look != null else Color.WHITE
	var glow := look.bullet_glow if look != null else 1.0
	var fw := look.front_width if look != null and taper else 1.0
	var bw := look.back_width if look != null and taper else 1.0
	var key := "%s %.2f %.2f %.2f %s %.2f %.2f %.2f" % [color.to_html(), tail, strength, soft, mid.to_html(), glow, fw, bw]
	var m: ShaderMaterial = _line_cache.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SOFT_BULLET
		m.set_shader_parameter(&"color", Color(color, strength))
		m.set_shader_parameter(&"tail", tail)
		m.set_shader_parameter(&"middle", mid)
		m.set_shader_parameter(&"front_w", fw)
		m.set_shader_parameter(&"back_w", bw)
		m.set_shader_parameter(&"softness", soft)
		_line_cache[key] = m
	m.set_shader_parameter(&"core", glow_core * strength)
	m.set_shader_parameter(&"glow", glow_power * glow * strength)
	return m


## Fades a soft ball's colour out over `secs`, on `tw`.
func _fade_soft(tw: Tween, m: ShaderMaterial, secs: float) -> MethodTweener:
	var c: Color = m.get_shader_parameter(&"color")
	return tw.tween_method(func(a: float) -> void: m.set_shader_parameter(&"color", Color(c, a)), c.a, 0.0, secs)


func _instance(mesh: Mesh, mat: Material, opacity := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	_show(m, opacity)
	return m


## Into the world, as solid as it's set (and as all effects are).
func _show(m: GeometryInstance3D, opacity: float) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clear := 1.0 - clampf(opacity * effects_opacity, 0.0, 1.0)
	m.transparency = clear
	_root.add_child(m)
	if effects_fade_in > 0.0:
		m.transparency = 1.0
		m.create_tween().tween_property(m, "transparency", clear, effects_fade_in)


# ---------------------------------------------------------------- effects

func tracer(from: Vector3, to: Vector3, color := Color(1.0, 0.92, 0.45), width := 1.0, life := 0.07, beam := false, look: StreakDef = null) -> void:
	if mirror > 0:
		Net.mirror_fx("tracer", [from, to, color, width, life])
	if not tracers_enabled:
		return
	var length := from.distance_to(to)
	if length < 0.1:
		return
	var m := _instance(_unit_box, soft_line(color, 0.0, 1.0, look, true) if beam else unshaded(color), color.a)
	m.global_position = (from + to) * 0.5
	var d := (to - from).normalized()
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT
	m.look_at(to, up)
	m.scale = Vector3(0.035, 0.035, length) * Vector3(width, width, 1.0)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(0.001, 0.001, length), life)
	tw.tween_callback(m.queue_free)


## A gun's shot on its way (StreakDef), along `way` (its points): a bullet of some length flying at its
## speed with a faint trail behind it, or (length 0) a beam over the whole way that thins out.
func streak(way: PackedVector3Array, look: StreakDef, color: Color, width: float) -> void:
	if not tracers_enabled or way.size() < 2:
		return
	var fat := maxf(look.front_width, look.back_width)   # (the box is as thick as its thicker end; the shader tapers it)
	if fat <= 0.0:
		return
	var thick := 0.035 * width * fat
	if look.length <= 0.0 and (look.fade_in > 0.0 or look.fade_out > 0.0):   # (a beam that fades: as thick all along)
		for i in way.size() - 1:
			var b := _instance(_unit_box, soft_line(color, 0.0, 1.0, look, true))
			_stretch(b, way[i], way[i + 1], thick)
			var full := color.a * look.opacity * effects_opacity
			b.transparency = 1.0 - full if look.fade_in <= 0.0 else 1.0
			var bt := b.create_tween()
			if look.fade_in > 0.0:
				bt.tween_property(b, "transparency", 1.0 - full, look.fade_in)
			bt.tween_interval(look.beam_time)
			if look.fade_out > 0.0:
				bt.tween_property(b, "transparency", 1.0, look.fade_out)
			bt.tween_callback(b.queue_free)
		return
	if look.length <= 0.0:
		for i in way.size() - 1:
			tracer(way[i], way[i + 1], Color(color, color.a * look.opacity), width * fat, look.beam_time, true, look)
		return
	var total := 0.0
	var starts: Array[float] = []   # (how far along the way each of its parts starts)
	for i in way.size() - 1:
		starts.append(total)
		total += way[i].distance_to(way[i + 1])
	if total < 0.1:
		return
	var trail_col := Color(look.trail_color, color.a) if look.trail_own_color else color
	var hangs := look.trail_stays > 0.0 or look.trail_fade_time > 0.0
	var behind := look.speed * look.trail_time
	var m := _instance(_unit_box, soft_line(color, look.back_fade, 1.0, look, true), color.a * look.opacity)
	var trail: MeshInstance3D = null
	var hanging: Array[MeshInstance3D] = []   # (a hanging trail: one piece per part of the way, as it bends)
	if look.trail_strength > 0.0 and hangs:
		for i in way.size() - 1:
			var h := _instance(_unit_box, soft_line(trail_col, 0.0, look.trail_strength, look), color.a * look.opacity)
			if soft_bullets:   # (a solid bar has no shader: it fades as one, below)
				h.set_instance_shader_parameter(&"hang_speed", look.speed)
				h.set_instance_shader_parameter(&"hang_stays", look.trail_stays)
				h.set_instance_shader_parameter(&"hang_fade", look.trail_fade_time)
			h.visible = false
			hanging.append(h)
	elif behind > 0.0 and look.trail_strength > 0.0:
		trail = _instance(_unit_box, soft_line(trail_col, 1.0, look.trail_strength, look), color.a * look.opacity)
		m.tree_exited.connect(trail.queue_free)
	var fly := func(head: float) -> void:   # (head: metres along the way; past its end the rest catches up)
		var front := _along(way, minf(head, total))
		var back := _along(way, clampf(head - look.length, 0.0, total))
		_stretch(m, back, front, thick)
		if trail != null:
			_stretch(trail, _along(way, clampf(head - look.length - behind, 0.0, total)), back.lerp(front, 0.6) if soft_bullets else back,   # (soft: its front end fades, so it starts under the bullet)
				 0.035 * width * look.trail_width)
		if not hanging.is_empty():
			var reach := clampf(head - look.length * (0.4 if soft_bullets else 1.0), 0.0, total)   # (it runs from the gun to under the bullet)
			for i in hanging.size():
				var upto := minf(reach, starts[i] + way[i].distance_to(way[i + 1]))
				if upto > starts[i]:
					_stretch(hanging[i], way[i], _along(way, upto), 0.035 * width * look.trail_width)
	fly.call(0.5 * look.length)   # (seen on its first frame, however close it lands)
	if not hanging.is_empty():   # (it hangs and fades on its own clock: each spot from when the bullet passed it)
		var life := total / maxf(look.speed, 1.0) + look.trail_stays + look.trail_fade_time
		var clock := func(t: float) -> void:
			for i in hanging.size():
				if soft_bullets:
					hanging[i].set_instance_shader_parameter(&"hang_t", t - starts[i] / maxf(look.speed, 1.0))
				else:   # (a solid bar: it fades as one)
					hanging[i].transparency = maxf(hanging[i].transparency, clampf((t - life + look.trail_fade_time) / maxf(look.trail_fade_time, 0.001), 0.0, 1.0))
		var ht := hanging[0].create_tween()
		ht.tween_method(clock, 0.0, life, life)
		ht.tween_callback(func() -> void:
			for h: MeshInstance3D in hanging:
				h.queue_free())
	var lines: Array = [m] if trail == null else [m, trail]
	if look.fade_in > 0.0:
		for s: MeshInstance3D in lines + hanging:
			var clear := 1.0 - color.a * look.opacity * effects_opacity
			s.transparency = 1.0
			s.create_tween().tween_property(s, "transparency", clear, look.fade_in)
	var end := total + look.length + behind if look.fade_out <= 0.0 else maxf(total, look.length)   # (fading out: it stays where it landed)
	var tw := m.create_tween()
	tw.tween_method(fly, 0.5 * look.length, end, end / maxf(look.speed, 1.0))
	if look.fade_out > 0.0:
		tw.tween_interval(maxf(look.fade_in - end / maxf(look.speed, 1.0), 0.0))
		for i in lines.size():
			(tw if i == 0 else tw.parallel()).tween_property(lines[i], "transparency", 1.0, look.fade_out)
	tw.tween_callback(m.queue_free)


## The point `d` metres along `way`.
func _along(way: PackedVector3Array, d: float) -> Vector3:
	for i in way.size() - 1:
		var l := way[i].distance_to(way[i + 1])
		if d <= l or i == way.size() - 2:
			return way[i].lerp(way[i + 1], clampf(d / maxf(l, 0.001), 0.0, 1.0))
		d -= l
	return way[-1]


## The unit box from `a` to `b`, `thick` metres thick (hidden when there's nothing between them).
func _stretch(m: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var l := a.distance_to(b)
	m.visible = l > 0.02
	if not m.visible:
		return
	var d := (b - a) / l
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT
	m.global_transform = Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(thick, thick, l)), (a + b) * 0.5)


var _clear_cache := {}


## A see-through unshaded material per colour (shared: its alpha stays as it is).
func _see_through(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _clear_cache.has(key):
		_clear_cache[key] = fading(color)
	return _clear_cache[key]


func impact(at: Vector3, color := Color(1.0, 1.0, 0.85), size := 1.0) -> void:
	if mirror > 0:
		Net.mirror_fx("impact", [at, color, size])
	if not impacts_enabled or size <= 0.0:
		return
	var m := _instance(_sphere_mesh, _soft_still(Color(color, 1.0)), color.a * hit_flash_opacity)
	m.global_position = at
	var base := 0.24 * size
	m.scale = Vector3.ONE * base
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * base * 2.0, 0.05)
	if hit_flash_fade_out > 0.0:
		tw.tween_interval(maxf(effects_fade_in - 0.05, 0.0))
		tw.tween_property(m, "transparency", 1.0, hit_flash_fade_out)
	else:
		tw.tween_property(m, "scale", Vector3.ONE * 0.002, 0.08)
	tw.tween_callback(m.queue_free)


func bullet_hole(at: Vector3, normal: Vector3) -> void:
	if not bullet_holes_enabled:
		return
	var m := _instance(_hole_mesh, _hole_mat)
	m.global_position = at + normal * 0.01
	# QuadMesh faces +Z; point +Z out of the surface.
	var up := Vector3.UP if absf(normal.y) < 0.99 else Vector3.FORWARD
	m.look_at(at - normal, up)
	m.rotate_object_local(Vector3.BACK, randf() * TAU)
	_track(_decals, m, max_bullet_holes)
	var tw := m.create_tween()
	tw.tween_interval(bullet_hole_time)
	tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(m.queue_free)


## A small burst, as `look` says (null: `small_burst`), with sparks in all colours.
func kill_burst(at: Vector3, color: Color, look: BurstLook = null) -> void:
	if look == null:
		look = small_burst
	_flash_and_ring(at, color, Vector3.UP, look.flash_size, look.ring_size, look.ring_width, look.light, look.flash_opacity, look.flash_fade_out)
	confetti(at, look.sparks)


## An enemy dies, the simple way (a small flash, a ring and a few sparks) or, with its `big_explosion` on: a flash, a ring punched out the way your hit went (`way`), glowing streaks that way in
## its colours, chunks of it that bounce, embers that hang in the air. `look`: that enemy's own (null: `kill_look`).
func kill(at: Vector3, color: Color, bits: Array = [], way := Vector3.ZERO, look: KillLook = null) -> void:
	if look == null:
		look = kill_look
	if not look.kill_bursts_enabled:
		return
	if not look.big_explosion:   # (the simple death: a small flash, a flat ring, a few sparks; its pieces are `shatter`)
		_flash_and_ring(at, color, Vector3.UP, look.kill_size, look.kill_ring_size, look.kill_ring_width, look.kill_light, look.kill_opacity, look.kill_fade_out)
		confetti(at, look.bits, bits)
		return
	var along := way.normalized() if way.length() > 0.01 else Vector3.UP
	_flash_and_ring(at, color, along, look.kill_size, look.kill_ring_size, look.kill_ring_width, look.kill_light, look.kill_opacity, look.kill_fade_out)
	var body: Array = bits if not bits.is_empty() else [color, color.lightened(0.4), color.darkened(0.6)]
	var hot: Array = [color] + body.filter(func(c: Color) -> bool: return c.get_luminance() > 0.2)   # (its dark bits don't glow: they're chunks)
	var out := along + Vector3.UP * 0.3
	spray(look.sparks, at, out, hot)
	spray(look.chunks, at, out, body)
	spray(look.embers, at, Vector3.UP, hot)


func _flash_and_ring(at: Vector3, color: Color, facing: Vector3, flash_size: float, ring_size: float, ring_width: float, bright: float, opacity: float, fade: float) -> void:
	if bright > 0.0:   # (each at 0 is none at all, not a small one)
		_flash_light(at, color, 8.0 * bright * opacity * effects_opacity, fade)
	if flash_size > 0.0:
		_flash_ball(at, flash_size, opacity, fade)
	if ring_size > 0.0:
		_flash_ring(at, color, facing, ring_size, ring_width, opacity, fade)


func _flash_light(at: Vector3, color: Color, energy: float, fade: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color.lightened(0.3)
	light.omni_range = 9.0
	light.light_energy = energy
	light.shadow_enabled = false
	_root.add_child(light)
	light.global_position = at
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.3 * fade)
	lt.tween_callback(light.queue_free)


func _flash_ball(at: Vector3, flash_size: float, opacity: float, fade: float) -> void:
	var flash_mat := soft(Color(1, 1, 1, 0.9))
	var ball := _instance(_sphere_mesh, flash_mat, opacity)
	ball.global_position = at
	var bt := ball.create_tween().set_parallel(true)
	bt.tween_property(ball, "scale", Vector3.ONE * maxf(3.0 * flash_size, 0.001), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_soft(bt, flash_mat, 0.15 * fade)
	bt.chain().tween_callback(ball.queue_free)


func _flash_ring(at: Vector3, color: Color, facing: Vector3, ring_size: float, ring_width: float, opacity: float, fade: float) -> void:
	var ring_mat := fading(color.lightened(0.4))
	var ring := _instance(_band(ring_width), ring_mat, opacity)
	ring.global_position = at
	ring.quaternion = Quaternion(Vector3.UP, facing) if facing.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
	ring.scale = Vector3.ONE * 0.3 * minf(ring_size, 1.0) + Vector3.ONE * 0.001
	var rt := ring.create_tween().set_parallel(true)
	rt.tween_property(ring, "scale", Vector3(4.0 * ring_size, 0.4 * 0.15 / maxf(ring_width, 0.01), 4.0 * ring_size).max(Vector3.ONE * 0.001), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.tween_property(ring_mat, "albedo_color:a", 0.0, 0.35 * fade)
	rt.chain().tween_callback(ring.queue_free)



## An explosion sized to what it hurts: a fireball that swells to `radius` (metres, how far it
## really reaches) and fades, a white-hot core, a ring out to its edge, sparks, a bright flash of
## light, and a puff of dark smoke that lingers a moment. `look`: its own settings (null: `explosions`).
func explosion(at: Vector3, radius: float, color: Color, look: ExplosionLook = null) -> void:
	if look == null:
		look = explosions
	if mirror > 0:
		Net.mirror_fx("explosion", [at, radius, color])
	_shake_from(at, radius, look)
	_throw_loose(at, radius, look)
	radius *= look.explosion_size
	if look.explosion_own_color:
		color = look.explosion_color
	var full := radius * 2.0   # (a ball is 1 m across at scale 1; the shader makes a soft one bigger, as its edge fades away)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = radius * 3.0
	light.light_energy = 10.0 * look.explosion_light * look.explosion_opacity * effects_opacity
	_root.add_child(light)
	light.global_position = at
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.35 * look.explosion_fade_out)
	lt.tween_callback(light.queue_free)
	var dirty := look.explosion_sooty
	var soot := Color(look.explosion_smoke_color, 1.0)
	var fire_mat := sooty(Color(color, 1.0), 1.0, soot) if dirty else soft(Color(color, 1.0), 0.5)
	fire_mat.render_priority = 1   # (over its smoke, under its core)
	var fire := _instance(_sphere_mesh, fire_mat, look.explosion_opacity)
	fire.global_position = at
	fire.scale = Vector3.ONE * full * 0.3
	var ft := fire.create_tween().set_parallel(true)
	ft.tween_property(fire, "scale", Vector3.ONE * full, look.explosion_grow_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fade_soft(ft, fire_mat, 0.25 * look.explosion_fade_out).set_delay(look.explosion_time).set_ease(Tween.EASE_IN)
	ft.chain().tween_callback(fire.queue_free)
	var core_mat := soft(Color(1.0, 0.55, 0.18, 0.45) if dirty else Color(1.0, 1.0, 0.9, 1.0), 0.6 if dirty else 1.0)
	core_mat.render_priority = 2
	var core := _instance(_sphere_mesh, core_mat, look.explosion_opacity)
	core.global_position = at
	core.scale = Vector3.ONE * maxf(full * 0.5 * look.explosion_core_size, 0.001)
	var ct := core.create_tween().set_parallel(true)
	ct.tween_property(core, "scale", Vector3.ONE * maxf(full * look.explosion_core_size, 0.001), 0.1).set_ease(Tween.EASE_OUT)
	_fade_soft(ct, core_mat, 0.15 * look.explosion_fade_out).set_delay(look.explosion_time * 0.5)
	ct.chain().tween_callback(core.queue_free)
	for i in look.explosion_smoke_puffs if look.explosion_smoke > 0.0 else 0:
		var off := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * radius * randf_range(0.25, 0.7) if i > 0 else Vector3.ZERO
		var big := full * look.explosion_smoke_size * (randf_range(0.4, 0.75) if i > 0 else 1.0)
		var long := look.explosion_smoke_time * (randf_range(0.7, 1.2) if i > 0 else 1.0)
		var smoke_mat := sooty(Color(color, 1.0), randf_range(0.35, 0.7), soot) if dirty else soft(Color(look.explosion_smoke_color, 0.8), 0.0)
		var smoke := _instance(_sphere_mesh, smoke_mat, look.explosion_smoke * look.explosion_opacity)
		smoke.global_position = at + off * 0.4
		smoke.scale = Vector3.ONE * big * 0.47
		var st := smoke.create_tween().set_parallel(true)
		st.tween_property(smoke, "scale", Vector3.ONE * big, long).set_ease(Tween.EASE_OUT)
		st.tween_property(smoke, "global_position", at + off + Vector3.UP * radius * look.explosion_smoke_rise, long)
		_fade_soft(st, smoke_mat, long).set_delay(0.15)
		st.chain().tween_callback(smoke.queue_free)
	if look.explosion_ring > 0.0:   # (it faces you, so you see how far it reached)
		var ring_mat := fading(color.lerp(Color.WHITE, 0.4))
		var ring := _instance(_band(look.explosion_ring_width), ring_mat, look.explosion_ring)
		ring.global_position = at
		var cam := get_viewport().get_camera_3d()
		var to := (cam.global_position - at).normalized() if cam != null and cam.global_position.distance_to(at) > 0.1 else Vector3.UP
		ring.quaternion = Quaternion(Vector3.UP, to) if to.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)
		ring.scale = Vector3.ONE * radius * 0.3
		var rt := ring.create_tween().set_parallel(true)
		rt.tween_property(ring, "scale", Vector3(radius, radius * 0.4, radius) * look.explosion_ring_size, look.explosion_ring_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		rt.tween_property(ring_mat, "albedo_color:a", 0.0, look.explosion_ring_fade).set_delay(look.explosion_ring_hold)
		rt.chain().tween_callback(ring.queue_free)
	if look.sparks != null:
		spray(look.sparks, at, Vector3.UP, [color, color.lerp(Color(1.0, 0.9, 0.6), 0.6), color.lerp(Color(1.0, 0.2, 0.0), 0.4)], 1.0, -1, 1.0, radius)


## A blast throws the loose things around it (halves, pieces, shells, a body in flight) away from `at`.
func _throw_loose(at: Vector3, radius: float, look: ExplosionLook) -> void:
	var far := radius * look.explosion_throw_reach
	if not look.explosion_throws or far <= 0.0:
		return
	for i in 2:   # (what it killed breaks up a frame later: its pieces fly too)
		await get_tree().process_frame
	var space := get_viewport().world_3d.direct_space_state
	for n in _root.get_children():
		var rb := n as RigidBody3D
		if rb == null or rb.freeze or rb.is_queued_for_deletion():
			continue
		if rb is BurntBody and now() - (rb as BurntBody).born < 0.2:   # (what it killed, burning: that has its own push)
			continue
		var to := rb.global_position - at
		var d := to.length()
		if d >= far or Combat.level_between(space, at + Vector3.UP * 0.1, rb.global_position + Vector3.UP * 0.1):
			continue
		var way := to / d if d > 0.05 else Vector3.UP
		way = (way + Vector3.UP * look.explosion_throw_up).normalized()
		rb.sleeping = false
		rb.linear_velocity += way * look.explosion_throw_speed * (1.0 - d / far) * randf_range(0.85, 1.15)
		rb.angular_velocity += Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized() * look.explosion_throw_spin * (1.0 - d / far)


## A flat ring 1 m from its middle to its edge, `width` of it filled in from the edge.
func _band(width: float) -> TorusMesh:
	var band := TorusMesh.new()
	band.outer_radius = 1.0
	band.inner_radius = clampf(1.0 - width, 0.0, 0.99)
	band.rings = 48
	band.ring_segments = 8
	return band


## Flat expanding ring + dust puff on the ground (ground slam).
func shockwave(at: Vector3, radius: float, color: Color, look: RingLook = null) -> void:
	if mirror > 0:
		Net.mirror_fx("shockwave", [at, radius, color])
	if look == null:
		look = ground_ring
	if look.own_color:
		color = look.color
	radius *= look.size
	var mat := fading(color)
	var ring := _instance(_band(look.width), mat, look.opacity)
	var tall := 0.3 * 0.15 / maxf(look.width, 0.01)   # (a wider ring is a thicker tube: kept as flat as ever)
	ring.global_position = at
	ring.scale = Vector3(0.5, tall, 0.5)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, tall, radius), look.grow_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, look.fade_out)
	tw.chain().tween_callback(ring.queue_free)
	var dust_mat := soft(Color(1, 1, 1, 0.5), 0.0)
	var puff := _instance(_sphere_mesh, dust_mat, look.opacity * look.dust)
	puff.global_position = at
	puff.scale = Vector3(1.0, 0.3, 1.0)
	var pt := puff.create_tween().set_parallel(true)
	pt.tween_property(puff, "scale", Vector3(radius * 1.2, 0.8, radius * 1.2), 0.3).set_ease(Tween.EASE_OUT)
	_fade_soft(pt, dust_mat, look.fade_out)
	pt.chain().tween_callback(puff.queue_free)


## The floor breaks where something heavy lands at `at`: cracks `radius` metres out (times the look's size), glowing
## `hot`, and pieces of that floor jumping up out of it. `share` (0..1): how big this one is (FloorBreakLook.share). `pieces`:
## how those fly (null: none). Nothing under you, or the look switched off: nothing.
func break_floor(at: Vector3, radius: float, hot: Color, share: float, look: FloorBreakLook, pieces: SparkLook = null) -> FloorBreak:
	if not look.enabled:
		return null
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.5, Layers.SOLID)
	var hit := _root.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit["normal"] as Vector3) == Vector3.ZERO:
		return null
	var up: Vector3 = hit["normal"]
	var spot: Vector3 = hit["position"]
	var d := FloorBreak.make(look, radius * look.size * share, hot)
	if hit["collider"] is AnimatableBody3D:   # (a moving floor takes its cracks along)
		(hit["collider"] as Node).add_child(d)
	else:
		_root.add_child(d)
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	d.global_transform = Transform3D(Basis(side.cross(up), up, -side).orthonormalized().rotated(up, randf() * TAU), spot)
	d.go(look)
	_track(_broken, d, look.most)
	if pieces != null:
		var tone := FloorBreak.tone_at(hit["collider"], spot - up * 0.02)
		if _lump_mesh == null:
			_lump_mesh = FloorBreak.lump()
		spray(pieces, spot + up * 0.05, up, [tone, tone.darkened(0.3), tone.darkened(0.55)], 1.0, roundi(pieces.count * share), sqrt(share),
			minf(d.reach, _floor_round(spot, d.reach)), share, _lump_mesh)
	return d


## The hook's claw bites at `at`; `out`: the way off it. A wall or a floor: sparks, and pieces of it (`body`: what it's the
## colour of). `flesh`: an enemy, it bleeds.
func hook_bite(at: Vector3, out: Vector3, body: Node3D, flesh: bool) -> void:
	if flesh:
		spray(hook_blood, at, out, [])
		return
	spray(hook_sparks, at + out * 0.05, out, [])
	if hook_pieces.count > 0:
		var tone := FloorBreak.tone_at(body, at - out * 0.02)
		if _lump_mesh == null:
			_lump_mesh = FloorBreak.lump()
		spray(hook_pieces, at + out * 0.05, out, [tone, tone.darkened(0.3), tone.darkened(0.55)], 1.0, -1, 1.0, 1.0, -1.0, _lump_mesh)


## How far the floor goes on round `at`, in metres, `far` at most: where it's shortest of four ways (pieces start on it, not in the air).
func _floor_round(at: Vector3, far: float) -> float:
	var space := _root.get_world_3d().direct_space_state
	var least := far
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var r := 0.5
		while r < least:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + way * r + Vector3.UP * 0.6, at + way * r + Vector3.DOWN * 0.6, Layers.SOLID)).is_empty():
				least = r
			r += 0.5
	return least


## Floating damage number: the whole damage a hit did (head bonus included). Crits are bigger,
## orange, with "!". Hits landing together on one spot (shotgun pellets, head and body alike)
## add up into ONE number, the blast's whole damage; it turns critical if any of it was a head hit.
func damage_number(at: Vector3, amount: float, crit: bool, scale_mult := 1.0) -> void:
	if not damage_numbers:
		return
	var last: Dictionary = _num_last
	if not last.is_empty() and is_instance_valid(last["label"]) and not (last["label"] as Label).is_queued_for_deletion() and _now() - float(last["t"]) < maxf(number_join, 0.06) \
			and (last["at"] as Vector3).distance_to(at) < 3.0:
		last["amount"] = float(last["amount"]) + amount
		var ml := last["label"] as Label
		if number_join > 0.06:   # (a running total: it stays with the hits and pops on each)
			last["t"] = _now()
			last["at"] = at
			(last["entry"] as Dictionary)["at"] = at + Vector3.UP * 0.3
			(last["entry"] as Dictionary)["age"] = 0.0
		if crit and not bool(last["crit"]):   # a head hit joined: the whole number turns critical
			last["crit"] = true
			(last["entry"] as Dictionary)["crit"] = true
			_style_number(ml.label_settings, true, float(last["scale"]))
		ml.text = TimeToKill.text(float(last["amount"])) + ("!" if bool(last["crit"]) else "")
		ml.size = ml.get_minimum_size()
		return
	var px := _px()
	var ls := LabelSettings.new()
	_style_number(ls, crit, scale_mult)
	var l := Label.new()
	l.label_settings = ls
	l.text = TimeToKill.text(amount) + ("!" if crit else "")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false   # placed on the next frame
	_num_layer.add_child(l)
	l.size = l.get_minimum_size()
	var entry := {"label": l, "at": at + Vector3.UP * 0.3, "age": 0.0, "crit": crit, "born_size": number_size * pop_size,
		"offset": Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.25)) * number_scatter * px}
	_numbers.append(entry)
	_num_last = {"label": l, "amount": amount, "t": _now(), "at": at, "crit": crit, "scale": scale_mult, "entry": entry}


## A damage number's look: its size (bigger for crits, times `scale_mult`) and colour.
func _style_number(ls: LabelSettings, crit: bool, scale_mult: float) -> void:
	var font_px := number_size * pop_size * (number_crit_scale if crit else 1.0) * scale_mult * _px()
	ls.font_size = maxi(int(font_px), 6)
	ls.font_color = number_crit_color if crit else number_color
	ls.outline_size = int(font_px * number_outline)
	ls.outline_color = Color(0.15, 0.05, 0.2)



## A word rising from a spot (a condition starting, a reaction: "SHATTER"), in its colour, with
## the damage numbers' kind of motion (the "Words over enemies" knobs).
func word(at: Vector3, text: String, color: Color) -> void:
	if not words or text == "":
		return
	var px := _px()
	var font_px := word_size * pop_size * px
	var ls := LabelSettings.new()
	ls.font_size = maxi(int(font_px), 6)
	ls.font_color = color.lightened(0.1)
	ls.outline_size = maxi(int(font_px * 0.22), 2)
	ls.outline_color = Color(0.05, 0.03, 0.08)
	var l := Label.new()
	l.label_settings = ls
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false   # placed on the next frame
	_num_layer.add_child(l)
	l.size = l.get_minimum_size()
	_numbers.append({"label": l, "at": at, "age": 0.0, "crit": false, "word": true, "born_size": word_size * pop_size, "offset": Vector2(0.0, -10.0 * px)})


## Screen pixels per 1080p pixel (numbers keep their look at any resolution).
func _px() -> float:
	return maxf(get_viewport().get_visible_rect().size.y, 1.0) / 1080.0


## Pin each number over its hit point on screen, float it up, pop it, fade it.
func _update_numbers(delta: float) -> void:
	if _numbers.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var px := _px()
	for i in range(_numbers.size() - 1, -1, -1):
		var n := _numbers[i]
		var l := n["label"] as Label
		n["age"] = float(n["age"]) + delta
		n["up"] = float(n.get("up", 0.0)) + delta   # (since it came: more hits adding up don't fade it in again)
		var is_word: bool = n.get("word", false)
		var k := float(n["age"]) / maxf(word_time if is_word else number_time, 0.05)
		if k >= 1.0 or not is_instance_valid(l):
			if is_instance_valid(l):
				l.queue_free()
			_numbers.remove_at(i)
			continue
		var at := n["at"] as Vector3
		if cam == null or cam.is_position_behind(at):
			l.visible = false
			continue
		var rise := (word_rise if is_word else number_rise) * px * (1.0 - (1.0 - k) * (1.0 - k))   # ease out
		var pop := lerpf(number_pop * (1.1 if n["crit"] else 1.0), 1.0, clampf(float(n["age"]) / 0.1, 0.0, 1.0))
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2.ONE * pop * ((word_size if is_word else number_size) * pop_size / maxf(float(n["born_size"]), 0.01))   # (changed in the Lab while it's up: it follows)
		l.position = cam.unproject_position(at) + (n["offset"] as Vector2) - l.size * 0.5 + Vector2(0.0, -rise)
		var fade_in := word_fade_in if is_word else number_fade_in
		var from := word_fade_from if is_word else number_fade_from
		l.modulate.a = (1.0 - clampf((k - from) / (1.0 - from), 0.0, 1.0)) * (word_opacity if is_word else number_opacity) * pop_opacity \
			* (clampf(float(n["up"]) / fade_in, 0.0, 1.0) if fade_in > 0.0 else 1.0)
		l.visible = true


func confetti(center: Vector3, look: SparkLook, colors: Array = []) -> void:
	spray(look, center, Vector3.UP, colors if not colors.is_empty() else _party)


## A hit knocks small bits off: `count` of them, the way `way` goes at about `speed` m/s. `look`: what hit it has its own (null: `hit_sparks`).
func hit_bits(at: Vector3, way: Vector3, count: int, speed: float, colors: Array = [], look: HitSparkLook = null) -> void:
	if look == null:
		look = hit_sparks
	if impacts_enabled:
		spray(look, at, way, colors if not colors.is_empty() else [Color(1.0, 0.85, 0.5)], 1.0, count, speed / maxf(look.speed, 0.01), 1.0, 1.0)


const SPARKS := preload("res://assets/shaders/sparks.gdshader")
const MOST_SPARKS := 1000000   ## in one burst (what the graphics card's memory takes)
## How each burst of sparks looks and flies (their sections in the Lab).
var explosions: ExplosionLook = preload("res://resources/fx/other_explosions.tres")   ## only for an explosion that was given no look of its own (not in the Lab)
## What explodes besides your weapons (those bring theirs: Gun.lab_sections): its section in the Lab, its look, its tab.
const EXPLODERS := [
	["Barrel explosion", preload("res://resources/fx/barrel_explosion.tres"), "World"],
	["Mine explosion", preload("res://resources/fx/mine_explosion.tres"), "World"],
	["Gunner rock explosion", preload("res://resources/fx/gunner_rock_explosion.tres"), "Enemies"],
	["Gunner falling star explosion", preload("res://resources/fx/gunner_star_explosion.tres"), "Enemies"],
	["Gunner oil glob explosion", preload("res://resources/fx/gunner_oil_explosion.tres"), "Enemies"]]
var parry_glass: AirGlassLook = preload("res://resources/fx/parry_glass.tres")   ## a parry cracks the air
var parry_sparks: SparkLook = preload("res://resources/fx/parry_sparks.tres")
## How each enemy dies: its name in the Lab, its look (FighterFeel.kill, Target.kill). One each, shared with nobody.
const KILLS := [
	["Hasp", preload("res://resources/fx/kills/hasp.tres")],
	["Winch", preload("res://resources/fx/kills/winch.tres")],
	["Rawhide", preload("res://resources/fx/kills/beast.tres")],
	["Hide", preload("res://resources/fx/kills/hide.tres")],
	["Choir", preload("res://resources/fx/kills/choir.tres")],
	["Witness", preload("res://resources/fx/kills/witness.tres")],
	["Deepmouth", preload("res://resources/fx/kills/deepmouth.tres")],
	["Knock", preload("res://resources/fx/kills/knock.tres")],
	["Hatchling", preload("res://resources/fx/kills/hatchling.tres")],
	["Undertaker", preload("res://resources/fx/kills/undertaker.tres")],
	["Family Reunion", preload("res://resources/fx/kills/reunion.tres")],
	["Headsman", preload("res://resources/fx/kills/headsman.tres")],
	["The Blade", preload("res://resources/fx/kills/blade.tres")],
	["The Groom", preload("res://resources/fx/kills/groom.tres")],
	["The Bride", preload("res://resources/fx/kills/bride.tres")],
	["Gunner Dummy", preload("res://resources/fx/kills/gunner_dummy.tres")],
	["Test Dummy", preload("res://resources/fx/kills/test_dummy.tres")],
	["Practice targets", preload("res://resources/fx/kills/target.tres")]]
var kill_look: KillLook = preload("res://resources/fx/kills/other.tres")   ## only for an enemy that was given none of its own (not in the Lab)
## The sparks off an enemy you hit, for each thing you hit with: its section in the Lab, its look, its tab.
const HITS := [
	["Pistol hit sparks", preload("res://resources/fx/hits/pistol.tres"), "Weapons"],
	["Assault rifle hit sparks", preload("res://resources/fx/hits/rifle.tres"), "Weapons"],
	["Shotgun hit sparks", preload("res://resources/fx/hits/shotgun.tres"), "Weapons"],
	["Rail hit sparks", preload("res://resources/fx/hits/rail.tres"), "Weapons"],
	["Sniper hit sparks", preload("res://resources/fx/hits/sniper.tres"), "Weapons"],
	["Sword hit sparks", preload("res://resources/fx/hits/sword.tres"), "Weapons"],
	["Fire bow hit sparks", preload("res://resources/fx/hits/fire_bow.tres"), "Weapons"],
	["Bomb launcher hit sparks", preload("res://resources/fx/hits/bomb_launcher.tres"), "Weapons"],
	["Boomerang hit sparks", preload("res://resources/fx/hits/boomerang.tres"), "Weapons"],
	["Hammer hit sparks", preload("res://resources/fx/hits/hammer.tres"), "Weapons"],
	["Plasma whip hit sparks", preload("res://resources/fx/hits/plasma_whip.tres"), "Weapons"],
	["Chainsaw hit sparks", preload("res://resources/fx/hits/chainsaw.tres"), "Weapons"],
	["Test launcher hit sparks", preload("res://resources/fx/hits/test_launcher.tres"), "Testing"],
	["Pistol burning bullet hit sparks", preload("res://resources/fx/hits/burning_bullet.tres"), "Weapons"],
	["Assault rifle grenade hit sparks", preload("res://resources/fx/hits/grenade.tres"), "Weapons"],
	["Assault rifle grenade air hit sparks", preload("res://resources/fx/hits/grenade_air.tres"), "Weapons"],
	["Punch hit sparks", preload("res://resources/fx/hits/punch.tres"), "Weapons"],
	["Parried shot hit sparks", preload("res://resources/fx/hits/parried_shot.tres"), "Weapons"],
	["Slam hit sparks", preload("res://resources/fx/hits/slam.tres"), "Movement"]]
var hit_sparks: HitSparkLook = preload("res://resources/fx/hits/other.tres")   ## only for a hit that was given none of its own (not in the Lab)
var punch_hits: HitSparkLook = preload("res://resources/fx/hits/punch.tres")
var parried_shot_hits: HitSparkLook = preload("res://resources/fx/hits/parried_shot.tres")
var slam_hits: HitSparkLook = preload("res://resources/fx/hits/slam.tres")
## The rings along the ground, each its own (a reaction's: ReactionDef.ring).
var slam_ring: RingLook = preload("res://resources/fx/slam_ring.tres")
var double_jump_ring: RingLook = preload("res://resources/fx/double_jump_ring.tres")
var parry_ring: RingLook = preload("res://resources/fx/parry_ring.tres")
var sword_plunge_ring: RingLook = preload("res://resources/fx/sword_plunge_ring.tres")
var jump_pad_ring: RingLook = preload("res://resources/fx/jump_pad_ring.tres")
var checkpoint_ring: RingLook = preload("res://resources/fx/checkpoint_ring.tres")
var falling_rock_ring: RingLook = preload("res://resources/fx/falling_rock_ring.tres")
var mark_ring: RingLook = preload("res://resources/fx/mark_ring.tres")
var winch_crash_ring: RingLook = preload("res://resources/fx/winch_crash_ring.tres")   ## (Tether.crash_ring)
## The floor breaking under a slam, and the pieces of it that jump up.
var slam_floor: FloorBreakLook = preload("res://resources/fx/slam_floor.tres")
var slam_pieces: SparkLook = preload("res://resources/fx/slam_pieces.tres")
## The hook's claw biting: sparks and bits of a wall, or blood.
var hook_sparks: SparkLook = preload("res://resources/fx/hook_sparks.tres")
var hook_pieces: SparkLook = preload("res://resources/fx/hook_pieces.tres")
var hook_blood: SparkLook = preload("res://resources/fx/hook_blood.tres")
var ground_ring: RingLook = preload("res://resources/fx/ground_ring.tres")   ## only for a ring that was given no look of its own (not in the Lab)
## The small bursts, each its own.
var heal_flask_burst: BurstLook = preload("res://resources/fx/bursts/heal_flask.tres")
var breaking_cover_burst: BurstLook = preload("res://resources/fx/bursts/breaking_cover.tres")
var lava_burn_burst: BurstLook = preload("res://resources/fx/bursts/lava_burn.tres")   ## (LiquidKind.burn)
var small_burst: BurstLook = preload("res://resources/fx/bursts/other.tres")   ## only for a burst that was given no look of its own (not in the Lab)
var boss_confetti: SparkLook = preload("res://resources/fx/bursts/boss_confetti.tres")
var leprechaun_gold: SparkLook = preload("res://resources/fx/bursts/leprechaun_gold.tres")
var _party: Array = range(8).map(func(i: int) -> Color: return Color.from_hsv(i / 8.0, 0.7, 1.0))
var _spark_mesh: BoxMesh
var _splinter_mesh: ArrayMesh
var _lump_mesh: ArrayMesh   ## a piece of broken floor


## A burst of sparks at `at`, as `look` says. `way`: where a jet of them goes. `colors`: used unless the
## look has its own (8 at most). `count`: instead of the look's (below 0: the look's). `faster`: times
## its speeds, `farther` its max distance (below 0: as `faster`). `reach`: what its start distance is a share of, in metres.
## `mesh`: what flies, instead of the sparks (1 m across; its colour comes from its vertices). Solid things: they stop turning as they come to rest.
func spray(look: SparkLook, at: Vector3, way: Vector3, colors: Array, opacity := 1.0, count := -1, faster := 1.0, reach := 1.0, farther := -1.0, mesh: Mesh = null) -> GPUParticles3D:
	var n := mini(look.count if count < 0 else count, MOST_SPARKS)
	if n <= 0 or look.opacity <= 0.0:
		return null
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		var skin := StandardMaterial3D.new()
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.vertex_color_use_as_albedo = true
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.render_priority = 3   # (over an explosion's fire)
		_spark_mesh.material = skin
		_splinter_mesh = _splinter(skin)
	var all: Array = [look.color_1, look.color_2] if look.own_colors else colors.slice(0, 8)
	var lin := PackedVector4Array()
	for c: Color in all:
		var l := c.srgb_to_linear()
		lin.append(Vector4(l.r, l.g, l.b, c.a))
	var m := ShaderMaterial.new()
	m.shader = SPARKS
	var values := {
		"pattern": look.pattern, "way": way.normalized() if way.length() > 0.001 else Vector3.UP, "spread": deg_to_rad(look.spread),
		"lift": look.upward * faster, "speed": look.speed * faster, "speed_vary": look.speed_variation, "drag": look.slow_down,
		"fall": look.gravity, "bounce": look.bounce, "life": look.time, "life_vary": look.time_variation, "spray_time": look.spray_time,
		"width": 0.08 * look.size, "width_vary": look.size_variation, "streak": look.streak, "shrink_from": look.shrink_from,
		"spin": look.spin, "start_radius": look.start_distance * reach, "farthest": look.max_distance * (faster if farther < 0.0 else farther), "bright": look.brightness, "cools": look.cools, "rests": mesh != null, "colors": lin, "color_count": lin.size(),
	}
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	var p := GPUParticles3D.new()
	p.amount = n
	p.process_material = m
	p.draw_pass_1 = mesh if mesh != null else _splinter_mesh if look.splinters else _spark_mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = look.time + look.spray_time + 0.1
	p.fixed_fps = 0   # (every frame, as smooth as the game runs)
	p.interpolate = false
	var far := (look.speed * faster + absf(look.upward * faster)) * look.time + 0.5 * absf(look.gravity) * look.time * look.time + look.start_distance * reach + 2.0
	p.visibility_aabb = AABB(Vector3.ONE * -far, Vector3.ONE * far * 2.0)
	_show(p, opacity * look.opacity)
	p.global_position = at
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(p.lifetime + 0.1)
	tw.tween_callback(p.queue_free)
	if look.bounce > 0.0:
		_ground_for(p, at, far)
	return p


## The ground under a burst, for its sparks to bounce off: a slab where a ray down meets the level.
func _ground_for(p: GPUParticles3D, at: Vector3, far: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * minf(far, 60.0), Layers.SOLID)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var up: Vector3 = hit["normal"]
	if up == Vector3.ZERO:
		return
	var slab := GPUParticlesCollisionBox3D.new()
	slab.size = Vector3(far * 2.0, 4.0, far * 2.0)
	_root.add_child(slab)
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	slab.global_transform = Transform3D(Basis(side.cross(up), up, -side).orthonormalized(), (hit["position"] as Vector3) - up * 2.0)
	p.tree_exited.connect(slab.queue_free)


## An explosion shakes your view: all of it inside, less and less out to its `explosion_shake_range` sizes away.
func _shake_from(at: Vector3, radius: float, look: ExplosionLook) -> void:
	var cam := get_viewport().get_camera_3d()
	if look.explosion_shake <= 0.0 or cam == null or radius <= 0.0:
		return
	var away := cam.global_position.distance_to(at) / radius
	shake(look.explosion_shake * clampf((look.explosion_shake_range - away) / maxf(look.explosion_shake_range - 1.0, 0.01), 0.0, 1.0))


var _pieces: Array[RigidBody3D] = []


## A body breaks into its own meshes: each flies off (`speed` m/s, mostly along `way`, spinning),
## bounces on the level, shrinks and is gone. The body itself is left as it was. `look`: that enemy's own.
func shatter(body: Node3D, way: Vector3, speed: float, look: KillLook = null) -> void:
	if look == null:
		look = kill_look
	if not look.kill_bursts_enabled:
		return
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var from := n as MeshInstance3D
		if from.mesh == null or not from.is_visible_in_tree():
			continue
		var rb := RigidBody3D.new()
		rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		rb.collision_layer = Layers.DEBRIS   # (as the spent shells: nothing walks into them)
		rb.collision_mask = Layers.SOLID
		rb.mass = 0.5
		var m := MeshInstance3D.new()
		m.mesh = from.mesh
		m.material_override = from.material_override
		m.transparency = 1.0 - look.bits_opacity * effects_opacity
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (from.mesh.get_aabb().size * from.global_basis.get_scale()).max(Vector3.ONE * 0.06)
		col.shape = box
		rb.add_child(m)
		rb.add_child(col)
		_root.add_child(rb)
		rb.global_transform = from.global_transform.orthonormalized()
		m.scale = from.global_basis.get_scale()
		var out := (rb.global_position - body.global_position).normalized()
		rb.linear_velocity = (way.normalized() * 0.8 + out * 0.4 + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.9), randf_range(-0.4, 0.4))) * speed
		rb.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * speed * 1.5
		rb.reset_physics_interpolation()
		_pieces.append(rb)
		var tw := m.create_tween()
		tw.tween_interval(look.body_piece_time * randf_range(0.8, 1.2))
		tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.3).set_ease(Tween.EASE_IN)
		tw.tween_callback(rb.queue_free)
	_pieces = _pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	while _pieces.size() > max_body_pieces:
		(_pieces.pop_front() as RigidBody3D).queue_free()


## A blade killed it: its body in two halves that slide apart along the cut (look: that enemy's `cut`). The body
## itself is left as it was.
func cut_apart(body: Node3D, cut: BladeCut, way: Vector3, dies: KillLook = null) -> Array[RigidBody3D]:
	var look := (dies if dies != null else kill_look).cut
	return BodyCutter.cut(_root, body, cut, look, way, look.opacity * effects_opacity)


## A fist killed it: its body flies off whole along `way` (its length: how much harder than normal; look:
## that enemy's `punch`) and breaks on what it hits: pieces, its burst in `color` and `bits`, and `then` (where).
func throw_body(body: Node3D, way: Vector3, color: Color, bits: Array = [], then := Callable(), dies: KillLook = null) -> ThrownBody:
	if dies == null:
		dies = kill_look
	var look := dies.punch
	var t := BodyCutter.whole(_root, body, look.gravity, look.opacity * effects_opacity, ThrownBody.new()) as ThrownBody
	if t == null:
		return null
	t.break_at = look.break_at
	t.longest = look.longest_flight
	t.farthest = look.farthest
	t.broke.connect(func(at: Vector3, out: Vector3) -> void:
		shatter(t, out, look.pieces_speed, dies)
		if look.burst:
			kill(at, color, bits, out, dies)
		if then.is_valid():
			then.call(at))
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	t.launch(way * look.speed + Vector3.UP * look.lift, (-side + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))) * look.tumble)
	return t


## An explosion killed it: its whole body burns away like paper, from where the blast hit it (`at`; look:
## that enemy's `burn`). The body itself is left as it was.
func burn_away(body: Node3D, at: Vector3, dies: KillLook = null) -> BurntBody:
	var look := (dies if dies != null else kill_look).burn
	var b := BodyCutter.whole(_root, body, look.gravity, look.opacity * effects_opacity, BurntBody.new()) as BurntBody
	if b == null:
		return null
	b.ignite(look, at, look.opacity * effects_opacity)
	var way := b.global_position - at
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else Vector3.ZERO
	b.freeze = false
	b.linear_damp = look.drag
	b.linear_velocity = way * look.push + Vector3.UP * look.lift
	b.angular_velocity = (Vector3.UP.cross(way) + Vector3(randfn(0.0, 0.3), randfn(0.0, 0.3), randfn(0.0, 0.3))) * look.tumble
	return b


## The air cracks like glass in front of you, toward `at` (a parry; look: `parry_glass`), in `tone`.
func crack_air(at: Vector3, tone: Color) -> AirGlass:
	var look := parry_glass
	var cam := get_viewport().get_camera_3d()
	if not look.enabled or cam == null or look.opacity * effects_opacity <= 0.0:
		return null
	var eye := cam.global_position
	var way := (at - eye).normalized() if at.distance_to(eye) > 0.1 else -cam.global_basis.z
	var g := AirGlass.make(look, tone, look.opacity * effects_opacity)
	_root.add_child(g)
	# Something in the way (a wall, the body itself): closer and smaller by the same share, so it's never
	# inside it and looks just as big.
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * (look.distance + 0.1), Layers.SOLID)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	var share := 1.0 if hit.is_empty() else clampf((eye.distance_to(hit["position"]) - 0.1) / look.distance, 0.15, 1.0)
	var facing := Basis.looking_at(way, cam.global_basis.y if absf(way.dot(cam.global_basis.y)) < 0.98 else cam.global_basis.x)
	g.global_transform = Transform3D(facing.scaled(Vector3.ONE * share), eye + way * look.distance * share)
	return g


## Spent shell that flies out of the gun and bounces on the floor (`gun`: whose, for its own shell: WeaponModel.casing).
func casing(from: Vector3, b: Basis, inherit_velocity: Vector3, gun: WeaponModel = null) -> void:
	if not casings_enabled:
		return
	var rb := RigidBody3D.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # real physics object
	rb.collision_layer = Layers.DEBRIS   # casings
	rb.collision_mask = Layers.SOLID    # world only (player is on layer 3)
	rb.mass = 0.05
	rb.physics_material_override = _casing_phys
	var m := MeshInstance3D.new()
	var own := gun != null and gun.casing != null
	m.mesh = gun.casing if own else _casing_mesh
	m.material_override = gun.casing_material if own else _brass_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(m)
	var col := CollisionShape3D.new()
	col.shape = _casing_shape
	rb.add_child(col)
	_root.add_child(rb)
	rb.global_position = from
	rb.global_basis = b
	rb.linear_velocity = inherit_velocity + b.x * randf_range(2.5, 3.5) + b.y * randf_range(1.5, 2.5) + b.z * randf_range(0.0, 0.8)
	rb.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	_track(_casings, rb, max_casings)
	get_tree().create_timer(casing_time).timeout.connect(rb.queue_free)


## Keep a rolling cap on long-lived effects; oldest goes first.
## Effects also free themselves (timers/tweens), so dead entries are pruned first.
func _track(list: Array, node: Node3D, cap: int) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]):
			list.remove_at(i)
	list.append(node)
	while list.size() > cap:
		var old: Variant = list.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


func _init() -> void:
	StartupLog.begin()   # (the first autoload: from here every startup step is written down, startup_log.gd)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "FX"   ## its section in the Lab (F1)
var lab_tab := "Hits & kills"   ## the Lab tab that section sits in


## Its other sections: a boss kill's moment, and how each burst of sparks looks.
func lab_sections() -> Array:
	var out := [["Kill moment", [kill_moment], "Hits & kills", false],
		["Attack colors", [AttackColors.LOOK], "Enemies", false],
		["Boss kill confetti", [boss_confetti], "Hits & kills", false],
		["Parry sparks", [parry_sparks], "Hits & kills", false],
		["Parry glass", [parry_glass], "Hits & kills", false],
		["Slam floor", [slam_floor], "Movement", false],
		["Slam pieces", [slam_pieces], "Movement", false, ["streak", "splinters", "cools"]],   # (what only sparks do)
		["Hook sparks", [hook_sparks], "Movement", false],
		["Hook pieces", [hook_pieces], "Movement", false, ["streak", "splinters", "cools"]],
		["Hook blood sparks", [hook_blood], "Movement", false],
		["Slam ring", [slam_ring], "Movement", false],
		["Double jump ring", [double_jump_ring], "Movement", false],
		["Parry ring", [parry_ring], "Hits & kills", false],
		["Sword plunge ring", [sword_plunge_ring], "Weapons", false],
		["Jump pad ring", [jump_pad_ring], "World", false],
		["Checkpoint ring", [checkpoint_ring], "World", false],
		["Falling rock ring", [falling_rock_ring], "World", false],
		["Recording mark ring", [mark_ring], "Testing", false],
		["Winch: crash ring", [winch_crash_ring], "Enemies", false],
		["Heal flask burst", [heal_flask_burst], "Health & style", false],
		["Heal flask burst sparks", [heal_flask_burst.sparks], "Health & style", false],
		["Lava burn burst", [lava_burn_burst], "World", false],
		["Lava burn burst sparks", [lava_burn_burst.sparks], "World", false],
		["Breaking cover burst", [breaking_cover_burst], "World", false],
		["Breaking cover burst sparks", [breaking_cover_burst.sparks], "World", false],
		["Leprechaun gold sparks", [leprechaun_gold], "World", false]]
	for e: Array in KILLS:
		out.append_array((e[1] as KillLook).lab_sections(e[0]))
	for e: Array in HITS:
		out.append([e[0], [e[1]], e[2], false, ["count", "speed"]])   # (how many and how fast: its Hit Spark Amount and Speed)
	for e: Array in EXPLODERS:
		var look: ExplosionLook = e[1]
		out.append([e[0], [look], e[2], false])
		out.append([e[0] + " sparks", [look.sparks], e[2], false])
	return out


## A thin splinter 1 m long, pointed at both ends, thickest a third of the way from its front (up its Y).
func _splinter(skin: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var round_it := [Vector3(0.20, 0.16, 0.0), Vector3(0.0, 0.16, 0.14), Vector3(-0.20, 0.16, 0.0), Vector3(0.0, 0.16, -0.14)]
	for i in 4:
		var a: Vector3 = round_it[i]
		var b: Vector3 = round_it[(i + 1) % 4]
		for v: Vector3 in [a, b, Vector3(0.0, 0.5, 0.0), b, a, Vector3(0.0, -0.5, 0.0)]:
			st.add_vertex(v)
	var m := st.commit()
	m.surface_set_material(0, skin)
	return m
