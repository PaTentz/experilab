class_name Player
extends CharacterBody3D
## You: running, jumping, steering in the air, getting hit, dying and coming back.
## Everything else you can do is a node of scenes/player/player.tscn with a script of its own (docs/player.md has them all):
##   your moves (dash, slide, wall-run, the hook, the punch...)   Abilities; the step below asks them at each point
##   your weapons   Arsenal holds them, Gun, Sword and Swinger work them (handlers)
##   what you see   Head (your eyes) and CameraRig
##   healing, style, how it all feels...   the parts (PlayerPart)
## Its settings are the Lab's "Player" section. One that moves to a part keeps what was saved for it if that part's lab_section
## is "Player" too (LabSection).

@warning_ignore_start("unused_signal")   # (some are only sent by your moves and weapons)
signal jumped
signal air_jumped
signal double_jumped
signal landed(fall_speed: float)
signal dashed
signal slammed(fall_speed: float)
signal mantled                 ## grabbed a ledge and started climbing
signal wallran(speed: float)   ## started a wall-run
signal hit_confirmed(result: HitResult)   ## a hit of yours landed, whatever dealt it (a bullet, a cut, a punch, a slam, a parried shot)
signal effect_applied(effect: WeaponEffect)   ## a weapon effect changed a hit of yours (Combat; recordings count it)
signal own_blasted(at: Vector3)   ## a blast of yours went off (your arrow, your bomb): the park's leprechauns hear it
signal hurt(amount: float)
signal dodged                  ## a hit passed through you at the start of a dash
signal perfect_dodged          ## a hit landed in the first moments of a dash: dodged, slow-mo
signal died
signal respawned               ## back at the start after dying (or a friend got you up, online)
## A named moment of yours ("perfect_reload", "punch_parry", "perfect_guard", "slingshot",
## "hooked", "cut"...): each weapon, the fist and the hook say their own. Your state, the style meter (its
## book's moves by event name), the HUD's flashes and the view's jolts listen to this, never to
## one weapon. A new weapon's moment is a new name here and, for style, a move in the book.
signal did(what: StringName)
@warning_ignore_restore("unused_signal")

const THROUGH := 0.15   ## this far (metres) under a floor you came through it

@export_group("Run")
@export var run_speed := 9.5          ## your top running speed on the ground, in m/s (with sprint mode on, this is sprint speed)
@export var instant_ground := false   ## total control on the ground: a key has you at full speed that way at once, whichever way you were going, and letting go stops you dead. Speed above your running speed is kept, goes where your keys point, and fades as Overspeed Slowdown says. Off: Ground Accel and Ground Decel say how quickly
@export var ground_accel := 80.0   ## how quickly you reach full speed on the ground (higher = snappier starts)
@export var ground_decel := 60.0   ## how quickly you stop on the ground when you let go of the keys (higher = less sliding)
@export var overspeed_decel := 18.0     ## when you're faster than running speed on the ground (and not sliding), how quickly the extra speed fades
@export var bhop_grace := 0.12          ## seconds after landing during which you lose no speed, so jumping again right away keeps your momentum

@export_group("Sprint")
@export var sprint_mode := false        ## off: you always run, and Shift dashes. on: you walk by default, hold Shift to sprint, and V dashes
@export var walk_speed := 6.0           ## with sprint mode on: your speed when not sprinting, in m/s
@export var sprint_toggle := false      ## with sprint mode on: press sprint once instead of holding it (it stops when you stop moving forward)
@export var sprint_blocks_shooting := true   ## you can't shoot while sprinting
@export var sprint_to_fire_delay := 0.15 ## seconds after you stop sprinting before you can shoot

@export_group("Air")
@export var instant_air := false   ## total control in the air: a key has you flying that way at once, at Air Move Speed or as fast as you already were, and letting go stops you dead (you only fall). What throws you (a jump pad, a wall jump, letting go of the hook) carries you until you press a key. Off: Air Turning, Air Braking and Air Steering say how quickly
@export_range(0.0, 1080.0, 5.0) var air_turn := 360.0   ## in the air your flight swings toward where your keys point at this many degrees per second, and keeps its speed (never more, never less); at any speed. Slower than Air Move Speed it swings faster, in step (at half that speed twice as fast). More = sharp control, less = wide curves. 0 = your keys never turn you
@export_range(0.0, 180.0, 5.0) var air_turn_angle := 120.0   ## keys pointing further than this many degrees from where you fly (S while you fly forward) brake you instead of turning you. More = you can swing almost all the way round, less = only smaller turns
@export_range(0.0, 500.0, 1.0, "or_greater", "suffix:m/s²") var air_brake := 63.0   ## how hard those keys slow you, in m/s lost per second, down to a stop (then they push you their way, Air Steering). 63 = 15 m/s gone in about 0.25 s. 0 = your keys never slow you in the air
@export var air_wish_cap := 9.0         ## in the air, slower than this (m/s), your keys also push you their way, up to this speed and no further (Air Steering), and turn you faster. Keep it at about your Run Speed so a jump from a run steers like the rest
@export_range(0.0, 500.0, 1.0, "or_greater", "suffix:m/s²") var air_steer := 63.0   ## slower than Air Move Speed: how quickly your keys push you up to it, in m/s per second (from a standstill in the air, or after braking). More = snappy, less = floaty. With Instant Air Control on it only counts in the first moment after something throws you
@export_range(0.1, 30.0, 0.01, "or_greater", "suffix:m") var jump_height := 1.6866667:   ## how high a jump off the ground takes you, in metres (Hang Time adds a little on top)
	set(v):
		jump_height = maxf(v, 0.01)
		_jump_numbers()
@export_range(0.05, 3.0, 0.01, "or_greater", "suffix:s") var jump_rise_time := 0.3666667:   ## seconds from leaving the ground to the top of the jump. Less = a quick, snappy jump; more = a slow, floaty one. It also sets how heavy you are on every fall (Fall Gravity on top)
	set(v):
		jump_rise_time = maxf(v, 0.01)
		_jump_numbers()
@export var coyote_time := 0.12   ## seconds after running off a ledge during which you can still jump
@export var jump_buffer_time := 0.13   ## a jump pressed this many seconds before landing still happens when you land
@export var variable_jump := false      ## let go of jump early for a shorter hop
@export var jump_cut := 0.55            ## with variable jump: how much upward speed you keep when you let go early (1 = no effect)
@export_range(0.1, 5.0, 0.05) var fall_gravity := 1.0   ## how much heavier you are on the way down than on the way up: 1 = the same (one even arc), 2 = you drop twice as hard (a quick, snappy jump), less = you float down
@export_range(0.0, 200.0, 0.5, "or_greater") var max_fall_speed := 0.0   ## the fastest you can fall, in m/s. 0 = no limit. Less = long drops feel slower and easier to aim in. The slam isn't limited
@export_range(0.05, 1.0, 0.05) var hang_gravity := 1.0   ## at the top of a jump (see Hang Speed) gravity is this much of normal: 1 = no hang, 0.3 = you hang there a moment
@export_range(0.0, 10.0, 0.1) var hang_speed := 2.0   ## the hang works while you rise or fall slower than this (m/s): around the top of the jump. More = a longer hang. Under about 1 you won't notice any
@export_range(0.0, 20.0, 0.1, "or_greater") var jump_boost := 0.0   ## speed added the way you're moving (m/s) each time you jump off the ground. 0 = none. With Bunny Hop Time, jumping again and again keeps adding it
@export_range(0.0, 1.0, 0.01) var landing_speed_loss := 0.0   ## the share of your speed you lose when you land: 0 = none (you never lose speed), 0.2 = a fifth of it

@export_group("Attacking in the air")
@export_range(0.0, 3.0, 0.05) var attack_float_time := 0.5   ## using a weapon (or your fist) in the air slows your fall for this many seconds; each attack starts it again, so you stay up while you keep attacking. Less = only a short catch, 0 = off (attacks don't change your fall)
@export_range(0.0, 20.0, 0.5) var attack_float_fall := 2.0   ## how fast you still sink (m/s) while an attack holds you up. 0 = you hang still in the air, more = you keep dropping
@export_range(10.0, 1000.0, 10.0) var attack_float_brake := 200.0   ## how hard an attack brakes a fast fall. More = it stops you at once, less = it eases you to a stop

@export_group("Health")
@export var max_health := 100.0   ## your full health
@export var invulnerable := false   ## nothing can hurt you (for testing)
@export var everything_one_shots_you := false   ## anything that takes any health from you kills you (for testing). A perfect guard, a parry and a dodge still save you; a plain guard lets a little through, so it doesn't. Invulnerable wins over it
@export var hurt_knockback := 6.0   ## how hard getting hit pushes you (m/s)
@export var respawn_on_death := true    ## outside a fight, dying puts you back at the start (in a fight, dying always ends the run)

@export_group("Souls rules")
@export var souls_rules := false        ## an experiment: no health regen, a few heals you drink (the heal flask: its own Lab section), and one slower dash that makes you briefly untouchable

@export_group("Body")
@export var stand_height := 1.8:   ## how tall you are standing, in metres
	set(v):
		var was := stand_height
		stand_height = v
		if is_node_ready() and not is_low():   # (low: you stand up as tall as this)
			_stand_taller(v - was)
@export var slide_height := 0.9   ## how tall you are crouched or sliding, in metres
@export var eye_stand := 1.6   ## how high your eyes are when standing, in metres
@export var eye_slide := 0.75   ## how high your eyes are when crouched or sliding, in metres
@export var kill_plane_y := -30.0   ## falling below this height kills you (or respawns you)

@export_group("Down")
@export var crawl_speed := 1.4   ## online, down in a boss fight: how fast you crawl, in m/s (a friend still has to come to you)
@export var eye_crawl := 0.4    ## how high your eyes are while you crawl, in metres
@export var crawl_sway := 0.05  ## how much the view rocks as you drag yourself along (0 = none)

@export_group("Mouse")
@export var mouse_sensitivity := 0.0022   ## how fast the mouse turns the view (the Settings slider multiplies this)
@export var ads_sensitivity := 0.85     ## how fast the view turns while aiming down sights, compared with normal (1 = same, lower = slower and steadier)
@export var invert_y := false   ## moving the mouse up looks down

# In the Lab (LabKnobs): its section, the tab that section sits in, and that changing it changes the fight (a run with it
# changed sets no best time).
var lab_section := "Player"
var lab_tab := "Movement"
var lab_fight := true

# The nodes of player.tscn.
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var head: PlayerHead = $Head
@onready var camera: CameraRig = $Head/CameraRig
@onready var gun: Gun = $Head/CameraRig/Gun   ## works every gun (a WeaponHandler)
@onready var sword: Sword = $Head/CameraRig/Sword   ## slash, guard (a WeaponHandler)
@onready var swinger: Swinger = $Head/CameraRig/Swinger   ## works the swung weapons: the hammer, the whip (a WeaponHandler)
@onready var slide_sparks: CPUParticles3D = $SlideSparks
@onready var land_dust: CPUParticles3D = $LandDust
@onready var test_launcher: TestLauncher = $TestLauncher   ## the Lab's test launcher (off unless the Lab turns it on): right mouse fires any shot file as yours
@onready var interactor: Interactor = $Interactor   ## E: doors and other usable things
@onready var arsenal: Arsenal = $Arsenal   ## the holder of your weapons: which one is in your hands, switching (docs/weapons.md "The holder")
@onready var cut_bullet: CutBullet = $CutBullet   ## two weapons at once: your blade cuts your own bullet in two
@onready var landing_marker: LandingMarker = $LandingMarker   ## where a shot that drops will land (the fire bow, bombs): a ring on the ground
@onready var threat: ThreatReader = $ThreatReader   ## reads your attacks for enemies that try to dodge them
@onready var items: Items = $Items   ## your belts (X drinks a heal; G throws a throwable, none yet)
@onready var loadout: Loadout = $Loadout   ## what you carry and how you switch (keys, mouse wheel, the ring)
@onready var looks: PlayerBody = $Body   ## who you play (Keres, the hunter) and what you see of yourself
@onready var ammo: Ammo = $Ammo   ## ammo beyond the magazine (a Lab switch: magazines only, own reserve, shared pool)
@onready var move_feel: MoveFeel = $MoveFeel   ## how your moves feel (shakes, view kicks, speed, wind)
@onready var fight_feel: FightFeel = $FightFeel   ## how hitting, killing and getting hit feel
@onready var momentum: Momentum = $Momentum   ## how your speed counts for damage, the same for every weapon
@onready var healing: Healing = $Healing   ## how you get health back (rally, parry heals, hard damage...)
@onready var style: StyleMeter = $StyleMeter   ## the style meter (docs/style_meter.md)
@onready var malfunction: Malfunction = $Malfunction   ## XXX: at X you can let her loose for some seconds (docs/style_meter.md)
@onready var rip: Rip = $Rip   ## rip it out: close moves tear health out of enemies (docs/rip_it_out.md)
@onready var conditions: Conditions = $Conditions   ## burning, wet, frozen... on you now (docs/conditions.md)
@onready var state: PlayerState = $State   ## what you're doing right now, for weapons and effects to read (docs/your_state.md)

# Your moves (their order: abilities.gd).
@onready var abilities: Abilities = $Abilities   ## all of them, run inside your step
@onready var slam: Slam = $Abilities/Slam
@onready var dash: Dash = $Abilities/Dash
@onready var mantle: Mantle = $Abilities/Mantle
@onready var slide: Slide = $Abilities/Slide
@onready var wallrun: Wallrun = $Abilities/Wallrun
@onready var air_jump: AirJump = $Abilities/AirJump
@onready var double_jump: DoubleJump = $Abilities/DoubleJump
@onready var swim: Swim = $Abilities/Swim   ## deep water; also wading
@onready var fist: Fist = $Abilities/Fist   ## the punch (F)
@onready var grapple: Grapple = $Abilities/Grapple   ## the hook (hold Q)

var handlers: Array[WeaponHandler] = []   ## who works your weapons (_find_handlers): handler_of()
var buttons: WeaponButtons   ## fire, alt-fire and reload, handed to whoever works what you hold

# Moving
var jump_velocity := 8.8   ## your upward speed when you jump (m/s), worked out from Jump Height and Time To Top
var gravity := 24.0   ## how strongly you fall (m/s per second), worked out from Jump Height and Time To Top
var sprinting := false
var sliding: bool:   ## (the slide's; bosses and friends' stand-ins read it here)
	get:
		return slide != null and slide.sliding
	set(v):
		slide.sliding = v
var crouching: bool:   ## low and slow (Ctrl/C held while slow, or stuck under something)
	get:
		return slide != null and slide.crouching
	set(v):
		slide.crouching = v
var held_mult := 1.0   ## something is holding your legs: your top speed times this (the leprechaun park sets it)
var wade_mult := 1.0   ## walking in water: your top speed times this (Swim sets it from the liquid)

# Health
var health := 100.0
var at_machine := false   ## playing an arcade machine: nothing can hurt you (online the world goes on around you)
var fight: Node   ## the fight you're in (its FightArena): dying in it, a fall too, is its to deal with, you don't come back by yourself
var _spared_by := {}   ## who keeps you safe for now, beside your Invulnerable setting: spare()
var _fall_lines := {}   ## who drew a line of its own under you, instead of your Death Height -> [its height, falling below it is a death]
var last_hurt_source := ""   ## what hit you last (for the run recorder)
var last_hurt_by: Node   ## who that was; null = nobody (lava, a fall). They may be gone since: is_instance_valid first
var last_hurt_from := Vector3.ZERO   ## flat direction toward what hit you last (zero = from nowhere, e.g. lava)
var last_hit_soft := false   ## the last hurt was a condition ticking (burning): no hurt sound, buzz or flinch for it

# Times you can't act
## Hands off: no moving, jumping, shooting, swapping or using anything; looking around
## still works, and what you hold is drawn as ever. The boss fight's 3-2-1 sets it (Run).
var controls_locked := false:
	set(v):
		controls_locked = v
		if v:
			_forget_input()
			abilities.stop_all()
		sync_hands()
## Down (online, in a boss fight together: NetDown): you crawl, slowly, eyes low, and look
## around; no jumping, shooting, swinging, items or moves. A friend can still bring you back.
var crawling := false:
	set(v):
		crawling = v
		crawl_pull = 0.0
		if v:
			abilities.stop_all()
		sync_hands()
var crawl_pull := 0.0   ## where you are in a pull along the ground, while you crawl (radians: the view rocks with it)
## Staggered (online: another player's hook punch landed): for these seconds you can't move,
## jump, shoot, punch or use moves; you slide to a stop, the view reels, looking still works.
var stagger_left := 0.0
var stagger_time := 0.0   ## how long the stagger you're in takes in all

var _shape: CapsuleShape3D
var _spawn: Transform3D

# Timers of the step, in seconds
var _launch_t := 0.0   ## after launch(): treated as airborne so ground movement can't eat the launch
var _thrown_t := 0.0   ## after keep_thrown(): keys against your flight do not brake it
var _turn_wait := 0.0   ## after hold_air_turn(): no air turning yet
var _float_t := 0.0   ## an attack holds you up in the air this much longer (attack_float_time)
var _coyote := 0.0   ## you may still jump off the ground you just left
var _jump_buffer := 0.0   ## a jump press still waiting for its chance
var _ground_time := 0.0   ## how long you've been on the ground
var _since_sprint := 99.0

# What the step remembers
var _charging := false   ## holding a charged shot or a drawn bow: that holds you up too
var _carried := false   ## (instant_air) something threw you or carried you, and you haven't pressed a key since: no stopping dead
var _left_at := Vector3.ZERO   ## your velocity as your last step ended: another one now = something pushed you
var _jump_rising := false   ## in a jump that can still be cut short
var _was_on_floor := false
var _air_vy := 0.0   ## how fast you rose or fell in your last step in the air
var _sprint_latched := false
var _lifted := -10   ## the physics tick an air column last had you
var _drawn := Vector3.ZERO   ## what draws you its way in your next step (draw_in)


#region Starting, and each tick

func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


func _enter_tree() -> void:
	Players.join(self)


func _exit_tree() -> void:
	Players.leave(self)


func _ready() -> void:
	add_to_group("player")
	buttons = WeaponButtons.new(self)
	_shape = collider.shape as CapsuleShape3D
	set_height(stand_height)
	_spawn = global_transform
	health = max_health
	handlers = _find_handlers()
	for n in get_children():   # (from the top one down: Arsenal before what listens to it, State last)
		var part := n as PlayerPart
		if part != null:
			part.setup()
	_listen_to_hands()
	if not Lab.is_open:   # (a restart from the open Lab leaves it the mouse)
		Screens.take_mouse(true)


func _listen_to_hands() -> void:
	loadout.changed.connect(func() -> void:
		arsenal.loadout_changed()
		sync_hands())
	# Any weapon, and the fist: attacking in the air slows your fall (attack_float_time).
	arsenal.used.connect(func(_d: WeaponDef, _a: StringName) -> void: _float_t = attack_float_time)
	fist.punched.connect(func() -> void: _float_t = attack_float_time)
	arsenal.charging.connect(func(_d: WeaponDef, _a: StringName) -> void: _charging = true)
	arsenal.released.connect(func(_d: WeaponDef, _a: StringName) -> void: _charging = false)
	arsenal.swapped.connect(func(_slot: int) -> void: _charging = false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Screens.has_mouse():
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		var sens := mouse_sensitivity * look_scale()
		turn(rel.x * sens, rel.y * sens * (-1.0 if invert_y else 1.0), false)
		camera.add_look_delta(rel.x)
	elif event is InputEventMouseButton and event.is_pressed() and not Screens.has_mouse() and not Screens.needs_mouse():
		Screens.take_mouse(true)
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	state.begin(delta)
	_step(delta)
	state.update(delta)   # (however the step went: staggered, climbing, a normal run)
	abilities.after_step(delta)   # (then what acts on where you ended up: the punch, the hook)


func _process(delta: float) -> void:
	head.frame(delta)
	abilities.frame(delta)

#endregion


#region One step

## One physics step of yours: moving, jumping, your moves.
func _step(delta: float) -> void:
	var drawn := _drawn   # (this step's: a step that doesn't use it drops it)
	_drawn = Vector3.ZERO
	if _held_step(delta):
		return
	var wish := keys_way()
	wish = wish.normalized() if wish.length_squared() > 0.001 else Vector3.ZERO

	_launch_t = maxf(_launch_t - delta, 0.0)
	_thrown_t = maxf(_thrown_t - delta, 0.0)
	_turn_wait = maxf(_turn_wait - delta, 0.0)
	_float_t = maxf(_float_t - delta, 0.0)
	var on_floor := is_on_floor() and _launch_t <= 0.0
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		_carried = false
	elif Vector2(velocity.x - _left_at.x, velocity.z - _left_at.z).length() > 0.5 or grapple.is_pulling():
		_carried = true

	_tick_timers(delta, on_floor)
	abilities.tick(delta, on_floor)
	if on_floor and not _was_on_floor:
		_on_land()
		hvel = Vector3(velocity.x, 0.0, velocity.z)
	_was_on_floor = on_floor   # (before a climb takes the step: else one that starts as you land lands you again every step of it)

	var stepper := abilities.step_owner()
	if stepper != null:   # (climbing a ledge)
		stepper.step(delta)
		return
	abilities.start(Ability.Phase.EARLY, on_floor, hvel, wish)   # (the slam, then a ledge climb)
	if abilities.step_owner() != null:   # (a climb just started)
		return

	_update_sprint(delta)
	abilities.start(Ability.Phase.LATE, on_floor, hvel, wish)   # (the dash, then a jump off the rope)

	hvel = _new_hvel(delta, on_floor, hvel, wish)
	velocity.x = hvel.x
	velocity.z = hvel.z
	if not on_floor:
		_air_vy = velocity.y
	_go_on()
	_drawn_along(drawn, delta, on_floor)
	_left_at = velocity
	var going := hvel.length()
	if is_on_wall() and get_horizontal_speed() < going - 0.5:   # (a wall stopped you: a climb right after still knows how fast you came)
		mantle.hit_wall(going, minf(going, dash.exit_speed()) if is_dashing() else going)

	slide_sparks.emitting = sliding and on_floor and hvel.length() > 5.0

	if global_position.y < fall_height():
		_fell_out()


## A step in which you can't act: reeling from a stagger, hands off (the 3-2-1), crawling. False: you can, it did nothing.
func _held_step(delta: float) -> bool:
	if stagger_left <= 0.0 and not controls_locked and not crawling:
		return false
	slide_sparks.emitting = false   # (the slide you were in is over)
	if stagger_left > 0.0:   # you slide to a stop
		stagger_left = maxf(stagger_left - delta, 0.0)
		var slow := 18.0 * delta
		velocity.x = move_toward(velocity.x, 0.0, slow)
		velocity.z = move_toward(velocity.z, 0.0, slow)
		_drop(delta)
		if stagger_left <= 0.0:
			sync_hands()
	elif controls_locked:   # stand where you are
		velocity.x = 0.0
		velocity.z = 0.0
		_drop(delta)
	else:
		_crawl(delta)
	return true


## Gravity and going on, in a step you don't steer.
func _drop(delta: float) -> void:
	if not is_on_floor():
		_fall(delta)
	_go_on()
	_was_on_floor = is_on_floor()   # (else your next free step reads as a fresh landing)


## Where your movement keys point, flat, as you look now (a stick pushed halfway: half as long).
func keys_way() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := global_basis * Vector3(input.x, 0.0, input.y)
	way.y = 0.0
	return way


## Your flat velocity for this step: from the move that drives you (a dash, the hook), a friend's rope, or your legs.
func _new_hvel(delta: float, on_floor: bool, hvel: Vector3, wish: Vector3) -> Vector3:
	var on_friends_rope := Net.rope.pulls_you()   # (online: a friend's rope is pulling you in)
	if on_friends_rope and (Input.is_action_just_pressed("jump") or is_dashing()):
		Net.rope.cut()   # break free (the jump or dash goes on as usual)
		on_friends_rope = false
	var driver := abilities.driver()
	if driver != null:
		return driver.drive(delta, hvel, wish)
	if on_friends_rope:
		stay_airborne(0.05)
		return Net.rope.pull(self, delta, wish)
	return _held_back(_move(delta, on_floor, hvel, wish), on_floor)


## What slows your legs: drinking, something holding them, water, what's on you (chilled, slowed; frozen: you can't move).
func _held_back(hvel: Vector3, on_floor: bool) -> Vector3:
	if items.move_mult() < 1.0:
		hvel = hvel.limit_length(run_speed * items.move_mult())
	if held_mult < 1.0:
		hvel = hvel.limit_length(run_speed * held_mult)
	if wade_mult < 1.0 and on_floor:
		hvel = hvel.limit_length(maxf(run_speed, max_ground_speed()) * wade_mult)
	if conditions.speed_mult() < 1.0 and on_floor:
		hvel = hvel.limit_length(maxf(run_speed, max_ground_speed()) * conditions.speed_mult())
	return hvel


# One tick of going where you go. Somebody running into you just as you come down hard can push you under the floor: then you're on it.
func _go_on() -> void:
	var from := global_position.y
	move_and_slide()
	var down := from - global_position.y
	if down < THROUGH:
		return
	var feet := global_position
	var ask := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * (down + 0.9), feet, Layers.SOLID, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	if not hit.is_empty() and hit["normal"].y > 0.7 and hit["position"].y > feet.y + THROUGH:
		global_position.y = hit["position"].y + 0.01   # (still falling as fast: the next tick lands you)


func _tick_timers(delta: float, on_floor: bool) -> void:
	if on_floor:
		_coyote = coyote_time
		_ground_time += delta
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		_ground_time = 0.0
	if not dash.stops_all():   # (a jump pressed in a dash that lets you do nothing else waits for its end)
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	if _jump_rising:
		if velocity.y <= 0.0 or abilities.stops_jumps():
			_jump_rising = false
		elif (double_jump.double_jump_short if double_jump.carrying() else variable_jump) and not Input.is_action_pressed("jump"):
			velocity.y *= double_jump.double_jump_cut if double_jump.carrying() else jump_cut
			_jump_rising = false


## Down: drag yourself along the ground (slowly; a friend's rope drags you instead: NetRope).
func _crawl(delta: float) -> void:
	if not is_on_floor():
		_fall(delta)
	if Net.rope.pulls_you():
		return
	var want := keys_way().limit_length(1.0) * crawl_speed
	var hvel := Vector3(velocity.x, 0.0, velocity.z).move_toward(want, 12.0 * delta)
	velocity.x = hvel.x
	velocity.z = hvel.z
	if hvel.length() > 0.2:
		crawl_pull += delta * TAU * 0.9 * (hvel.length() / maxf(crawl_speed, 0.1))   # (a pull a little under every second)
	_go_on()
	_was_on_floor = is_on_floor()
	if global_position.y < fall_height():
		_fell_out()

#endregion


#region Running and steering in the air

func _move(delta: float, on_floor: bool, hvel: Vector3, wish: Vector3) -> Vector3:
	hvel = abilities.before_move(on_floor, hvel)   # (the slide key, then the wall you might run on)

	if on_floor:
		var took: Variant = abilities.ground(delta, hvel, wish)   # (sliding, crouched)
		hvel = took if took != null else _ground_move(delta, hvel, wish)
	else:
		hvel = _air_move(delta, hvel, wish)

	return _handle_jump(hvel, wish)


func _ground_move(delta: float, hvel: Vector3, wish: Vector3) -> Vector3:
	var top := max_ground_speed()
	if instant_ground:
		return at_once(hvel, wish, top, overspeed_decel * delta if _ground_time > bhop_grace else 0.0)
	var accel := ground_accel if wish != Vector3.ZERO else ground_decel
	if hvel.length() > top and hvel.dot(wish) > 0.0:
		# bunny-hop grace: no speed loss right after landing
		accel = overspeed_decel if _ground_time > bhop_grace else 0.0
	return hvel.move_toward(wish * top, accel * delta)


## Total control: `wish`'s way at once, at `top` or as fast as you were (less `fade`); no key = still.
static func at_once(hvel: Vector3, wish: Vector3, top: float, fade := 0.0) -> Vector3:
	return wish.normalized() * maxf(top, hvel.length() - fade)


## Top speed for ordinary ground movement right now.
func max_ground_speed() -> float:
	var top := run_speed if (not sprint_mode or sprinting) else walk_speed
	for h: WeaponHandler in handlers:   # (aiming down sights, a raised guard: what each weapon says)
		top *= h.move_mult()
	return top


func _update_sprint(delta: float) -> void:
	if not sprint_mode:
		sprinting = false
		_sprint_latched = false
	else:
		var forward := Input.get_vector("move_left", "move_right", "move_forward", "move_back").y < -0.3
		var aiming: bool = buttons.aiming()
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


func _air_move(delta: float, hvel: Vector3, wish: Vector3) -> Vector3:
	var faller := abilities.faller()
	if faller != null:   # (slamming)
		return faller.fall(delta, hvel)
	var took: Variant = abilities.air(delta, hvel, wish)
	if took != null:   # (wall-running)
		return took
	var thrown_now := _thrown_t > 0.0 or _turn_wait > 0.0 or _launch_t > 0.0   # (a throw's first moment goes where it goes)
	if thrown_now:
		_carried = true
	elif wish != Vector3.ZERO:
		_carried = false
	if instant_air and not thrown_now:
		if not _carried:
			hvel = at_once(hvel, wish, air_wish_cap)
	elif wish != Vector3.ZERO:
		hvel = _air_steered(delta, hvel, wish)
	_fall(delta)
	if attack_float_time > 0.0 and (_float_t > 0.0 or _charging) and velocity.y < -attack_float_fall:
		velocity.y = minf(velocity.y + (gravity + attack_float_brake) * delta, -attack_float_fall)
	return hvel


## Your keys in the air: one rule at every speed, nothing switches at a line.
## 1. They turn your flight toward them at Air Turning and keep its speed; slower than Air Move
##    Speed it turns faster, in step (half that speed: twice as fast), so near a standstill it's at once.
##    Pointing further away than Air Turning Max Angle (S while you fly forward), they brake it instead.
## 2. Slower than Air Move Speed they also push you their way (Air Steering), up to it and no further.
## Steering never adds speed above Air Move Speed. A throw you asked for (keep_thrown) and the start
## of a wall kick (hold_air_turn) are neither turned nor braked.
func _air_steered(delta: float, hvel: Vector3, wish: Vector3) -> Vector3:
	var speed := hvel.length()
	var way := wish.normalized()
	if speed > 0.01 and not instant_air and _thrown_t <= 0.0 and _turn_wait <= 0.0:   # (instant_air is only here in a throw's first moment: it goes where it goes)
		var off := hvel.signed_angle_to(way, Vector3.UP)
		if absf(off) > deg_to_rad(air_turn_angle):
			var slower := maxf(speed - air_brake * delta, 0.0)
			hvel *= slower / speed
			speed = slower
		else:
			var step := deg_to_rad(air_turn) * maxf(1.0, air_wish_cap / speed) * delta
			hvel = hvel.rotated(Vector3.UP, clampf(off, -step, step))
	var top := air_wish_cap * minf(wish.length(), 1.0)   # (a stick pushed halfway: half of it)
	var against := instant_air and _launch_t > 0.0 and hvel.dot(way) < 0.0   # (that moment again: no pushing back against the throw either)
	if speed < top and not against:
		hvel = (hvel + way * minf(air_steer * delta, top - speed)).limit_length(top)
	return hvel

#endregion


#region Jumping, falling, landing

## The jump's speed and gravity from its height and its time to the top.
func _jump_numbers() -> void:
	jump_velocity = JumpArc.jump_speed(jump_height, jump_rise_time)
	gravity = jump_velocity / jump_rise_time


## How strongly you fall as you rise now: the normal jump's gravity, or the double jump's while that carries you.
func rise_gravity() -> float:
	return double_jump.gravity if double_jump.pulls(velocity.y) else gravity


## How strongly you're pulled down this moment.
func pull_now() -> float:
	if Engine.get_physics_frames() - _lifted <= 1:
		return JumpArc.BUILT_GRAVITY
	return double_jump.pull(velocity.y) if double_jump.pulls(velocity.y) else JumpArc.pull_at(velocity.y, gravity, fall_gravity, hang_gravity, hang_speed)


## An air column has you this tick (Updraft): it pulls you down as hard as the column was built for, so it lifts you the same with any jump.
func hold_updraft() -> void:
	_lifted = Engine.get_physics_frames()


## A throw the level gives you (a pad, a hole, lava), `v` as it was built, as it has to be with the jump you have now: as high,
## and as far by the time you're back down (JumpArc.fit). Then launch() with it.
func fit_throw(v: Vector3) -> Vector3:
	return JumpArc.fit(v, gravity, fall_gravity, hang_gravity, hang_speed, max_fall_speed)


## Gravity for one tick in the air, never faster than max_fall_speed.
func _fall(delta: float) -> void:
	velocity.y -= pull_now() * delta
	if max_fall_speed > 0.0 and velocity.y < -max_fall_speed:
		velocity.y = -max_fall_speed


func _handle_jump(hvel: Vector3, wish := Vector3.ZERO) -> Vector3:
	if _jump_buffer <= 0.0:
		return hvel
	var own: Variant = abilities.jump(hvel, wish) if _coyote <= 0.0 else null   # (a wall kick, the saved jump, the double jump)
	if _coyote > 0.0:
		_jump_rising = Input.is_action_pressed("jump") and velocity.y <= jump_velocity   # a buffered press already released = full jump (and letting go never cuts a pad's throw short)
		velocity.y = maxf(velocity.y, jump_velocity)   # (right after a jump pad or a blast threw you higher: that throw stays)
		_jump_buffer = 0.0
		jumped.emit()
		_coyote = 0.0
		hvel = abilities.jumped_off_ground(hvel)   # (spends the saved jump; stands you up out of a slide or crouch)
		if jump_boost > 0.0:
			var way := hvel if hvel.length() > 0.5 else wish
			if way.length() > 0.01:
				hvel += way.normalized() * jump_boost
	elif own != null:
		hvel = own
	return hvel


## The jump press you're still owed is gone: spent on something else (letting go of the rope), or from before you died.
func use_jump_press() -> void:
	_jump_buffer = 0.0


## A jump just happened (yours or a move's): the press is used, the jump sound plays, and
## letting go of the key early can still cut it short.
func jump_done() -> void:
	_jump_buffer = 0.0
	_jump_rising = Input.is_action_pressed("jump")   # a buffered press already released = full jump
	jumped.emit()


## Give back the jumps you have in the air (the saved air jump and the double jump): the
## grapple's release and updrafts use it, so you're never stranded up there.
func refresh_air() -> void:
	abilities.refill_air()


func _on_land() -> void:
	var fall := -_air_vy
	if landing_speed_loss > 0.0:
		velocity.x *= 1.0 - landing_speed_loss
		velocity.z *= 1.0 - landing_speed_loss
	abilities.landed(fall)   # (a slam's shockwave)
	camera.land_impulse(fall)
	if fall > 9.0 and slam.last_slam_frame != Engine.get_physics_frames():   # (a slam breaks the floor instead, and has its own shake)
		land_dust.restart()
		land_dust.emitting = true
		move_feel.play(&"land", clampf((fall - 9.0) * 0.03, 0.05, 0.4))
	landed.emit(fall)

#endregion


#region What throws you or pulls you

## Throw the player (jump pads, vents). Cancels slides, slams and dashes.
func launch(v: Vector3) -> void:
	velocity = v
	_launch_t = 0.15
	double_jump.done()   # (the throw is a throw, as high as ever)
	abilities.make_way()   # (a slam or a dash ends)
	slide.stop()


## For `seconds`, holding a key against the way you're flying doesn't brake you in the air (you
## can still turn): a throw you asked for goes where it goes, even with forward held.
func keep_thrown(seconds: float) -> void:
	_thrown_t = maxf(_thrown_t, seconds)


## No air turning for `seconds` (a wall kick takes you off the wall first).
func hold_air_turn(seconds: float) -> void:
	_turn_wait = maxf(_turn_wait, seconds)


## You count as off your feet for `seconds` more, whatever you touch: no ground friction (a rope pulls you, a blast threw you).
func stay_airborne(seconds: float) -> void:
	_launch_t = maxf(_launch_t, seconds)


## Something threw you a moment ago: you count as in the air even if the floor is still there.
func just_launched() -> bool:
	return _launch_t > 0.0


## Something draws you its way at `v` m/s this step (Knock's breath). It bends where you go and never takes speed from
## you: what of it goes against your way is left out, and your own speed stays what it is.
func draw_in(v: Vector3) -> void:
	_drawn += v


func _drawn_along(by: Vector3, delta: float, on_floor: bool) -> void:
	if by == Vector3.ZERO:
		return
	if on_floor:
		by.y = 0.0
	if velocity.length() > 1.0:
		var way := velocity.normalized()
		by -= way * minf(by.dot(way), 0.0)
	var c := move_and_collide(by * delta)
	if c != null:
		move_and_collide(c.get_remainder().slide(c.get_normal()))


## A blast of yours went off at `at` (your arrow, your bomb: Shot). Within `radius` it throws you
## away at `push` m/s (the closer, the harder: a blast jump), tipped `up_bias` toward straight up;
## `damage` hurts you at its middle (0: blast jumps are free). A wall between stops it.
func own_blast(at: Vector3, radius: float, push: float, up_bias: float, damage: float, what: String) -> void:
	own_blasted.emit(at)
	var near := clampf(1.0 - camera.global_position.distance_to(at) / 30.0, 0.0, 1.0)   # (a near one shakes you more)
	Fx.shake(0.25 + 0.4 * near)
	Telemetry.log_event("blast", {"what": what})
	var center := global_position + Vector3.UP * 0.9
	var d := center.distance_to(at)
	if radius <= 0.0 or d > radius or (push <= 0.0 and damage <= 0.0):
		return
	if is_inside_tree() and Combat.level_between(get_world_3d().direct_space_state, at, center):
		return
	var away := (center - at).normalized() if d > 0.05 else Vector3.UP
	var dir := away.lerp(Vector3.UP, up_bias).normalized()
	if dir.y < 0.2 and _standing():   # a blast above you on the ground pushes you along it, never into it
		dir.y = 0.2
		dir = dir.normalized()
	var strength := push * lerpf(1.0, 0.4, d / radius)
	var v := velocity
	if v.dot(dir) < 0.0:   # falling into it: that part of the speed goes, so the jump always lifts
		v -= dir * v.dot(dir)
	if strength > 0.0:
		launch(v + dir * strength)
	if damage > 0.0:
		take_hit(damage * lerpf(1.0, 0.35, d / radius), -away, what)


## Standing on something (a ray, not is_on_floor(): that one lags a tick after a teleport or a landing).
func _standing() -> bool:
	if is_on_floor():
		return true
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 0.25, Layers.SOLID, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

#endregion


#region Your body

## Low: sliding or crouched (shorter collider, eyes down, no sprinting).
func is_low() -> bool:
	return slide.is_low()


## Your collider's height (a slide or crouch sets it low, standing up sets it back).
func set_height(h: float) -> void:
	_shape.height = h
	collider.position.y = h * 0.5


## Your standing height changed by this much while you stand: no room for that above you, and you crouch till there is.
func _stand_taller(by: float) -> void:
	if by > 0.0 and test_move(global_transform, Vector3.UP * by):
		slide.crouching = true
		set_height(slide_height)
	else:
		set_height(stand_height)


func is_dashing() -> bool:
	return dash != null and dash.active()


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

#endregion


#region Getting hit, dying, coming back

## Called by enemy projectiles / attacks that speak in names (the old ones): the name's rules
## (the floor can't be dodged, a grab can't be blocked) become the hit's flags.
func take_hit(amount: float, from_dir: Vector3, source := "unknown") -> void:
	receive_hit(HitInfo.from_source(amount, from_dir, source))


## Every hit that reaches you lands here (docs/boss_kit.md, "Hits"). What gets you out of it reads
## the hit's flags, never who threw it: a move can dodge what's dodgeable, the guard can stop
## what's blockable.
func receive_hit(hit: HitInfo) -> void:
	if is_spared() or at_machine or abilities.untouchable() or health <= 0.0:
		return
	if abilities.evades(hit):   # (a dash: a perfect dodge, or its untouchable start)
		return
	if fist.parries(hit):   # (your fist met it)
		return
	var amount := hit.amount
	var from_dir := hit.from_dir
	var source := hit.source
	if not hit.soft:
		amount = _past_your_guard(hit)
		if amount <= 0.0:
			return
	amount *= conditions.before_hit(hit) * conditions.damage_taken_mult()   # (a reaction it sets off; exposed)
	if everything_one_shots_you and amount > 0.0:
		amount = maxf(amount, health)
	if not hit.soft:   # a hit can waste what you're drinking (not a burn ticking)
		items.hurt()
	last_hurt_source = source
	last_hurt_by = hit.by if is_instance_valid(hit.by) else null
	last_hurt_from = -Vector3(from_dir.x, 0.0, from_dir.z).normalized() if Vector2(from_dir.x, from_dir.z).length() > 0.01 else Vector3.ZERO
	if amount < health:
		fist.took(hit, amount)
	health = maxf(health - amount, 0.0)
	if not hit.soft:   # (a condition ticking doesn't shove you or shake the view)
		var push := Vector3(from_dir.x, 0.0, from_dir.z).normalized() * hurt_knockback
		velocity += push + Vector3.UP * hurt_knockback * 0.3
		velocity += from_dir * (hit.push - hit.pull) + Vector3.UP * hit.lift   # (what the hit itself does: HitPayload push / pull / lift)
		fight_feel.hurt(amount, from_dir, hit.by if is_instance_valid(hit.by) else null)
	last_hit_soft = hit.soft
	hurt.emit(amount)
	if health > 0.0:
		conditions.build_from(hit)
	else:
		conditions.clear()
	if health <= 0.0:
		_die(source)


## What's left of a hit after your guards: each weapon handler's own takes some of it (or, timed perfectly, all).
func _past_your_guard(hit: HitInfo) -> float:
	var whole := hit.amount
	for h: WeaponHandler in handlers:
		hit.amount = h.guard_hit(hit)   # (the next guard sees what's left)
		if hit.amount <= 0.0:
			break
	var left := hit.amount
	hit.amount = whole   # (the hit itself stays as it was dealt)
	return left


func _die(source: String) -> void:
	died.emit()
	if fight != null or not respawn_on_death:
		return
	if Net.online():
		Net.death.die(self, source)   # a few seconds down, looking at who did it, then back somewhere safe
		Net.score.died_here(source)   # (then the host names who took you out, if a player did: on the host, at once)
	else:
		respawn()


## Nothing can hurt you until `by` says unspare: a scene between two phases, the moment after you're back online.
func spare(by: Object) -> void:
	_spared_by[by] = true


func unspare(by: Object) -> void:
	_spared_by.erase(by)


## Nothing can hurt you now: your Invulnerable setting, or something spares you.
func is_spared() -> bool:
	return invulnerable or not _spared_by.is_empty()


## Staggered for `time` seconds (another player's hook punch), shoved along `push`. Down,
## dead or untouchable: nothing.
func stagger(time: float, push := Vector3.ZERO) -> void:
	if time <= 0.0 or health <= 0.0 or is_spared() or crawling:
		return
	stagger_left = maxf(stagger_left, time)
	stagger_time = stagger_left
	abilities.stop_all()
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() > 0.01:
		velocity += flat.normalized() * 3.0
	camera.add_trauma(0.4)
	Sfx.play("dazed")
	sync_hands()


## Out of it: no health left (online in a fight together: down, a friend can bring you back).
func is_down() -> bool:
	return health <= 0.0


## Below this height you're out from now on, until `by` drops its line (a level's FallLine, a floor that falls with you on it).
## `kills`: that's a death, not a trip back to the start.
func put_fall_line(by: Object, height: float, kills := false) -> void:
	_fall_lines[by] = [height, kills]


func drop_fall_line(by: Object) -> void:
	_fall_lines.erase(by)


## Below this height you're out now: the lowest line somebody drew, else your own Death Height.
func fall_height() -> float:
	return _fall_line()[0]


func _fall_line() -> Array:
	var lowest := []
	for line: Array in _fall_lines.values():
		if lowest.is_empty() or line[0] < lowest[0]:
			lowest = line
	return lowest if not lowest.is_empty() else [kill_plane_y, false]


## Fell off the world: back to the start, or (in a fight, or below a line that kills) a death like any other, so the fight sees it.
func _fell_out() -> void:
	if fight == null and not _fall_line()[1] or health <= 0.0:
		respawn()
		return
	last_hurt_source = "a fall"   # (what got you: the fight's "killed by")
	last_hurt_by = null
	health = 0.0
	velocity = Vector3.ZERO
	hurt.emit(0.0)
	died.emit()


## Where a respawn (a fall, a death) puts you from now on: a checkpoint, a run's start.
func set_respawn(where: Transform3D) -> void:
	_spawn = where


func respawn_point() -> Transform3D:
	return _spawn


## Back on your feet, full health, at the start (or at `where`: online, a safe spot NetDeath picks).
func respawn(where: Variant = null) -> void:
	health = max_health
	use_jump_press()   # (a jump pressed as you fell out of the world is over: it doesn't come out here)
	_thrown_t = 0.0
	_turn_wait = 0.0
	_float_t = 0.0
	_charging = false
	conditions.clear()
	if stagger_left > 0.0:
		stagger_left = 0.0
		sync_hands()
	if crawling:   # (crawled off the edge: back up, whole)
		crawling = false
		Net.down.clear_down()
	abilities.reset_all()   # (the hook lets go too: no rope from before you died pulls you back there)
	if ammo.limited():   # (ammo on: the reserve full; each gun its magazines: on_respawn)
		ammo.refill_all()
	for h: WeaponHandler in handlers:   # (each back to whole: a broken guard, magazines)
		h.on_respawn()
	items.refill_all()
	global_transform = where if where is Transform3D else _spawn
	velocity = Vector3.ZERO
	reset_physics_interpolation()   # teleport, don't smear
	respawned.emit()


## What you pressed or did a moment ago is over: no jump from before the 3-2-1 at GO.
func _forget_input() -> void:
	_jump_buffer = 0.0
	_coyote = 0.0
	_jump_rising = false
	_float_t = 0.0
	_thrown_t = 0.0

#endregion


#region Your hands and weapons

## Your hands (guns, sword, punches, the hook, using things, items) work unless locked or crawling.
## Carrying nothing (an empty loadout): no gun or blade in your hands, the rest works (the punch).
func sync_hands() -> void:
	var down := crawling or stagger_left > 0.0
	var bare := arsenal.bare()
	var weapon_parts: Array[Node] = [arsenal]
	weapon_parts.append_array(handlers)   # (every weapon handler: a new family of weapons is in here by itself)
	for part: Node in weapon_parts + [fist, grapple, interactor, items]:
		var off: bool = down or (bare and part in weapon_parts) \
			or (controls_locked and not part is WeaponHandler)   # (locked: what you hold is still drawn, it only can't act: hold_still)
		if off:
			part.process_mode = Node.PROCESS_MODE_DISABLED
		else:   # (the sword goes on while paused: its pose shows Lab changes)
			part.process_mode = Node.PROCESS_MODE_ALWAYS if part is WeaponHandler and (part as WeaponHandler).draws_when_paused() else Node.PROCESS_MODE_INHERIT
	for h: WeaponHandler in handlers:
		h.hold_still(controls_locked)
	if crawling or bare:   # (hands on the ground: no weapon in view; each shows itself again when you're up)
		for h: WeaponHandler in handlers:
			h.hide_in_hands()


func can_fire() -> bool:
	if is_using_item():
		return false
	if not conditions.acting():   # (frozen)
		return false
	if dash.stops_hits():
		return false
	if not sprint_mode or not sprint_blocks_shooting:
		return true
	return not sprinting and _since_sprint >= sprint_to_fire_delay


## Using an item that takes time (drinking a heal): slowed, can't shoot or dash. Bosses that
## punish heals read this.
func is_using_item() -> bool:
	return items.busy() != null


## Whatever hit you're in the middle of stops here.
func break_off() -> void:
	for h: WeaponHandler in handlers:
		h.break_off()
	fist.break_off()


## Your weapon handlers: the CameraRig's WeaponHandler children in the player scene (Gun, Sword,
## Swinger). A new family of weapons is a new child there: everything that asks handlers finds it.
## (The Lab's TestLauncher is a handler too, but nothing you hold: that's why it hangs on the Player.)
func _find_handlers() -> Array[WeaponHandler]:
	var out: Array[WeaponHandler] = []
	for n: Node in $Head/CameraRig.get_children():
		if n is WeaponHandler:
			out.append(n as WeaponHandler)
	return out


## Who works `d` (null: no handler works it).
func handler_of(d: WeaponDef) -> WeaponHandler:
	if d == null:
		return null
	for h in (handlers if not handlers.is_empty() else _find_handlers()):   # (before _ready: look them up)
		if h.works(d):
			return h
	return null


## Who works what's in your hands right now (null: nothing in your hands has a handler).
func held_handler() -> WeaponHandler:
	return handler_of(arsenal.def()) if arsenal != null else null


## Who works what's in your hands: one, or two while you hold two weapons (the main one first).
func hands() -> Array[WeaponHandler]:
	var out: Array[WeaponHandler] = []
	var main := held_handler()
	if main != null:
		out.append(main)
		if arsenal.paired():
			out.append(handler_of(Weapons.def(arsenal.other)))
	return out


## What friends see of your weapons (online): every weapon handler. Each has a net_event signal,
## an event_id and show_remote; Net binds them all the same way. (Your moves, the fist and the
## hook among them, go their own shared way: Ability.net_event, Abilities.show_remote.)
func event_sources() -> Array[Node]:
	var out: Array[Node] = []
	out.append_array(handlers)   # (a list of its own: Telemetry adds to it)
	return out

#endregion


#region Your view

## Turn the view: dx + = right, dy + = down (radians). The mouse passes its own camera sway;
## anything else (the controller stick, aim assist) gets it from here. (The weapons read the turn itself.)
func turn(dx: float, dy: float, sway := true) -> void:
	rotate_y(-dx)
	head.rotation.x = clampf(head.rotation.x - dy, deg_to_rad(-89.0), deg_to_rad(89.0))
	if sway:
		var px := Vector2(dx, dy) / maxf(mouse_sensitivity, 0.0001)   # as if the mouse had moved this far
		camera.add_look_delta(px.x)


## The camera that draws what you see now: your own, or the one behind you (ThirdPerson). Marks on the screen are placed by this one.
func screen_camera() -> Camera3D:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam if cam != null else camera


## Mouse turn multiplier while aiming. Zoom-matched: the picture moves across the screen
## at the same speed aimed or not (any zoom, any field of view), then your Settings
## "aim sensitivity" and the gun's own extra slow it down from there.
func look_scale() -> float:
	var z := aim_fov_mult()
	var extra := 1.0
	for h: WeaponHandler in handlers:
		extra *= h.look_mult()
	if z >= 1.0 and extra == 1.0:
		return 1.0
	var f := deg_to_rad(camera.fov) * 0.5
	var match_zoom := tan(f) / tan(minf(f / z, deg_to_rad(89.0)))
	return match_zoom * extra


## What your weapons do to your view right now: the field of view times this (aiming narrows it).
func aim_fov_mult() -> float:
	var z := 1.0
	for h: WeaponHandler in handlers:
		z *= h.fov_mult()
	return z


## A scope frames your view now (a scoped gun fully aimed).
func scoped() -> bool:
	for h: WeaponHandler in handlers:
		if h.scoped():
			return true
	return false

#endregion


#region In the Lab (LabKnobs)

## With total control on, how quickly you'd get there does nothing.
func lab_needs() -> Dictionary:
	var out := {
		"sprint_to_fire_delay": {sprint_mode = [true], sprint_blocks_shooting = [true]},
		"jump_cut": {variable_jump = [true]},
	}
	for p: String in ["ground_accel", "ground_decel"]:
		out[p] = {instant_ground = [false]}
	for p: String in ["air_turn", "air_turn_angle", "air_brake"]:   # (not air_steer: a throw's first moment still uses it)
		out[p] = {instant_air = [false]}
	for p: String in ["walk_speed", "sprint_toggle", "sprint_blocks_shooting"]:
		out[p] = {sprint_mode = [true]}
	return out

#endregion
