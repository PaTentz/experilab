extends Node
## Autoload "Fx": every effect of a fight, and the game's speed. Anywhere: Fx.shake(0.3), Fx.hitstop(0.06),
## Fx.explosion(at, 4.0, color). This is the front door: the settings (the Lab's section FX), which look an effect takes
## when it's given none, and passing it on to friends online. The work is done in scripts/fx:
##   speed     GameSpeed          hit freezes and slow motion, the only thing that sets the game's speed
##   numbers   HitNumbers         the damage numbers and words over what you hit
##   stage     EffectStage        where effects hang, and the meshes and materials they share
##   sparks    SparkBurst         every burst of sparks, chunks and stones
##   shots     ShotEffects        bullets, trails, flashes, holes, empty shells
##   blasts    ExplosionEffects   explosions, rings on the ground, broken floor
##   kills     KillEffects        how what you kill goes
##   blood     Blood              blood that flies, lands and stays
## EffectBook lists the effects with settings of their own in the Lab.

signal shake_requested(amount: float)   ## the camera listens to this
signal thawed                           ## a hit freeze just ended

const NORMAL_EXPLOSION_SHAKE := 0.35      ## explosion_shake as it comes (what shakes harder or softer on its own follows the setting from here)
const FAR_BELOW := Vector3.DOWN * 5000.0  ## where nobody sees an effect being made ready
const HIT_YELLOW: Array[Color] = [Color(1.0, 0.85, 0.5)]   ## a hit's sparks, when nothing says their colours
const STEEL_WHITE := Color(1.0, 0.95, 0.85)   ## the flash of steel on steel...
const STEEL_SPARKS: Array[Color] = [Color.WHITE, Color(1.0, 0.8, 0.45)]   ## ...and its sparks

@export_group("Feel")
@export var hitstop_enabled := true   ## big hits freeze the game for a split second, to make them feel heavy
@export var hitstop_duration_scale := 1.0   ## makes every hit freeze longer or shorter (1 = normal, 0 = none)
@export var hitstop_time_scale := 0.03       ## how frozen the game gets during a hit freeze (0 = fully stopped, 1 = no slowdown)
@export var world_time_scale := 1.0:        ## the speed of the whole game (1 = normal, below 1 = slow motion)
	set(v):
		world_time_scale = clampf(v, 0.05, 4.0)
		speed.apply()

@export var slowmo_key := false:          ## F3 turns slow motion on and off, to study an attack or a timing
	set(v):
		slowmo_key = v
		if not v:
			speed.key_slow = false
		speed.apply()
@export var slowmo_key_speed := 0.3:      ## game speed while F3 slow motion is on (0.3 = 30% speed)
	set(v):
		slowmo_key_speed = clampf(v, 0.05, 1.0)
		speed.apply()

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

@export_group("Dead bodies and blood")
@export_range(1, 40) var max_dead_bodies := 10   ## the most dead bodies you can go on hitting at once (enemies with Dead Body on); one more, and the oldest that lies on the floor sinks away. More = fuller floors, slower
@export_range(50, 5000, 10) var max_blood_drops := 1000   ## the most drops of blood in the air at once; with more, the oldest are gone before they land. More = a big mess gets bigger, slower
@export var blood_marks := true   ## blood stays where it lands, on floors and walls (it goes along with one that moves). Off: it only flies
@export_range(1, 2000) var max_blood_marks := 500   ## the most small marks of blood at once; the oldest goes when a new one comes. More = a redder place. With blood that stays on (World > Comic look, or Pixel look) at least 6000: it stays till the try ends
@export_range(1, 60) var max_blood_pools := 24   ## the most big stains at once (pools under bodies, splats); the oldest goes first. More = a redder place, a bit slower
@export_range(1.0, 300.0, 1.0) var blood_time := 25.0   ## how long blood stays before it fades, in seconds. With blood that stays on (World > Comic look, or Pixel look) it stays till the try ends

@export_group("Transparency")
@export_range(0.0, 1.0, 0.05) var effects_opacity := 1.0      ## one slider over every effect of a fight (bullets, gun flashes, hits, explosions, rings, bits, the sword's arc): 1 = as they are, 0.5 = you see through them, 0 = gone. Enemies' own shots stay solid, so you can always see them coming
@export_range(0.0, 1.0, 0.05) var weapon_opacity := 1.0:      ## how solid the weapon and the arm in your hands are. Less = you see the fight through them, 0 = no weapon on screen
	set(v):
		weapon_opacity = v
		WeaponModel.hands_opacity = v
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group(WeaponModel.IN_HANDS):
				WeaponModel.see_through(n as GeometryInstance3D)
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
@export_range(1.0, 2.0, 0.05) var number_pop := 1.3          ## damage numbers start this much bigger and snap down to size (1 = no pop). A critical one starts a little bigger still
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
@export_range(1.0, 2.0, 0.05) var word_pop := 1.3       ## those words start this much bigger and snap down to size (1 = no pop)

@export_group("Conditions on enemies")
@export_range(0.0, 1.0, 0.05) var badge_opacity := 1.0   ## how solid the names over an enemy's head are (MARKED, BURNING): 1 = solid, 0 = gone
@export_range(0.0, 2.0, 0.05) var condition_fade_in := 0.0    ## how long a condition's name and its layer over the body take to appear, in seconds. 0 = at once
@export_range(0.0, 3.0, 0.05) var condition_fade_out := 0.0   ## how long they take to go away when it ends, in seconds. 0 = at once
@export_range(0.3, 3.0, 0.05) var badge_size := 1.0      ## how big those names are (1 = normal)
@export_range(0.0, 1.0, 0.05) var meter_opacity := 1.0   ## how solid the small rings filling up beside an enemy's health bar are: 1 = solid, 0 = gone
@export_range(0.3, 3.0, 0.05) var meter_size := 1.0      ## how big those rings are (1 = normal)
@export_range(0.0, 1.0, 0.05) var coat_opacity := 1.0    ## how strong the coloured layer over an enemy's body is (ice, oil): 1 = normal, 0 = gone

var lab_section := "FX"          ## its section in the Lab (F1)
var lab_tab := "Hits & kills"    ## the Lab tab that section sits in

var speed := GameSpeed.new()
var numbers := HitNumbers.new()
var stage := EffectStage.new()
var sparks := SparkBurst.new(stage)
var shots := ShotEffects.new(stage)
var blasts := ExplosionEffects.new(stage, sparks)
var kills := KillEffects.new(stage, sparks)
var blood := Blood.new()
var kill_moment := KillMoment.new()   ## a boss kill's moment: the view turns to it, the HUD fades, the end screen waits

## Tests (run at --fixed-fps 60): now() counts frames, a 60th of a second each, not the real clock.
var frame_clock := false
## Online, host: above 0 while something the host runs acts (an enemy, the leprechauns); the effects and positional sounds made
## then are passed on to friends' screens too (Net.mirror_fx).
var mirror := 0

# How each effect looks (files in resources/fx; EffectBook: their sections in the Lab).
var hit_sparks: HitSparkLook = preload("res://resources/fx/hits/other.tres")   ## only for a hit that was given none of its own (not in the Lab)
var punch_hits: HitSparkLook = preload("res://resources/fx/hits/punch.tres")
var parried_shot_hits: HitSparkLook = preload("res://resources/fx/hits/parried_shot.tres")
var slam_hits: HitSparkLook = preload("res://resources/fx/hits/slam.tres")
var kill_look: KillLook = preload("res://resources/fx/kills/other.tres")   ## only for an enemy that was given none of its own (not in the Lab)
var explosions: ExplosionLook = preload("res://resources/fx/explosions/other_explosions.tres")   ## only for an explosion that was given no look of its own (not in the Lab)
var small_burst: BurstLook = preload("res://resources/fx/bursts/other.tres")   ## only for a burst that was given no look of its own (not in the Lab)
var heal_flask_burst: BurstLook = preload("res://resources/fx/bursts/heal_flask.tres")
var breaking_cover_burst: BurstLook = preload("res://resources/fx/bursts/breaking_cover.tres")
var lava_burn_burst: BurstLook = preload("res://resources/fx/bursts/lava_burn.tres")   ## (LiquidKind.burn)
var boss_confetti: SparkLook = preload("res://resources/fx/bursts/boss_confetti.tres")
var leprechaun_gold: SparkLook = preload("res://resources/fx/bursts/leprechaun_gold.tres")
var parry_glass: AirGlassLook = preload("res://resources/fx/parry/parry_glass.tres")   ## a parry cracks the air
var parry_sparks: SparkLook = preload("res://resources/fx/parry/parry_sparks.tres")
## The rings along the ground, each its own (a reaction's: ReactionDef.ring).
var ground_ring: RingLook = preload("res://resources/fx/rings/ground_ring.tres")   ## only for a ring that was given no look of its own (not in the Lab)
var slam_ring: RingLook = preload("res://resources/fx/slam/slam_ring.tres")
var double_jump_ring: RingLook = preload("res://resources/fx/rings/double_jump_ring.tres")
var parry_ring: RingLook = preload("res://resources/fx/parry/parry_ring.tres")
var sword_plunge_ring: RingLook = preload("res://resources/fx/rings/sword_plunge_ring.tres")
var jump_pad_ring: RingLook = preload("res://resources/fx/level/jump_pad_ring.tres")
var checkpoint_ring: RingLook = preload("res://resources/fx/level/checkpoint_ring.tres")
var falling_rock_ring: RingLook = preload("res://resources/fx/level/falling_rock_ring.tres")
var mark_ring: RingLook = preload("res://resources/fx/rings/mark_ring.tres")
var winch_crash_ring: RingLook = preload("res://resources/fx/rings/winch_crash_ring.tres")   ## (Tether.crash_ring)
## The floor breaking under a slam, and the pieces of it that jump up.
var slam_floor: FloorBreakLook = preload("res://resources/fx/slam/slam_floor.tres")
var slam_pieces: SparkLook = preload("res://resources/fx/slam/slam_pieces.tres")
## The hook's claw biting: sparks and bits of a wall, or blood.
var hook_sparks: SparkLook = preload("res://resources/fx/hook/hook_sparks.tres")
var hook_pieces: SparkLook = preload("res://resources/fx/hook/hook_pieces.tres")
var hook_blood: SparkLook = preload("res://resources/fx/hook/hook_blood.tres")


func _init() -> void:
	StartupLog.begin()   # (the first autoload: from here every startup step is written down, startup_log.gd)
	LabKnobs.join(self)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Swarm.begins(get_tree())
	LetGo.begins(get_tree())
	speed.thawed.connect(thawed.emit)
	for part: Node in [speed, numbers, kill_moment, stage, blood]:   # (in this order every frame: a freeze ends before anything reads it)
		add_child(part)
	if DisplayServer.get_name() != "headless":
		_warm_up.call_deferred()


## Its other sections in the Lab.
func lab_sections() -> Array:
	return EffectBook.lab_sections()


## A boss's kill moment (Kill Moment in its Feel, finisher()) isn't in the Lab: no boss has it on, each waits for a real end of its own.
## The day one uses it: this goes, FighterFeel's too, and EffectBook.lab_sections() gets back "Kill moment" (kill_moment) and
## "Boss kill confetti" (boss_confetti), both in "Hits & kills", with a place in LabLayout: Hits & kills > When you kill a boss.
func lab_leaves_out() -> Array:
	return ["finisher_enabled", "finisher_slowmo", "finisher_time"]


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := {}
	var of_switch := {
		"hitstop_enabled": ["hitstop_duration_scale", "hitstop_time_scale"],
		"slowmo_key": ["slowmo_key_speed"],
		"impacts_enabled": ["hit_flash_opacity", "hit_flash_fade_out"],
		"bullet_holes_enabled": ["max_bullet_holes", "bullet_hole_time"],
		"casings_enabled": ["max_casings", "casing_time"],
		"blood_marks": ["max_blood_marks", "max_blood_pools", "blood_time"],
		"soft_flashes": ["glow_softness"],
		"damage_numbers": ["number_size", "number_crit_scale", "number_rise", "number_time", "number_pop", "number_opacity", "number_fade_in", "number_fade_from",
			"number_join", "number_scatter", "number_outline", "number_color", "number_crit_color"],
		"words": ["word_opacity", "word_fade_in", "word_fade_from", "word_size", "word_time", "word_rise", "word_pop"],
	}
	for switch: String in of_switch:
		for setting: String in of_switch[switch]:
			out[setting] = {switch: [true]}
	for setting: String in ["glow_core", "glow_power"]:   # (soft bullets have them too)
		out[setting] = {LabKnobs.ANY: [{"soft_flashes": [true]}, {"soft_bullets": [true]}]}
	for setting: String in ["pop_opacity", "pop_size"]:
		out[setting] = {LabKnobs.ANY: [{"damage_numbers": [true]}, {"words": [true]}]}
	return out


## Every effect gone, no freeze, no slow motion and no kill moment any more (a restart).
func clear() -> void:
	stage.clear()
	clear_dead()
	numbers.clear()
	shots.clear()
	blasts.clear()
	kills.clear()
	speed.clear()
	kill_moment.stop()


## The dead bodies and the blood gone (the same fight again, the main menu).
func clear_dead() -> void:
	DeadBodies.clear()
	blood.clear()


## Where a new effect goes (its position there is the world's).
func world() -> Node3D:
	return stage


# The first explosion's, parry's, slam's and burning body's shaders are made ready now, far under the world: in the
# middle of a fight it stuttered for a tenth of a second.
func _warm_up() -> void:
	explosion(FAR_BELOW, 1.0, Color.WHITE)
	explosion(FAR_BELOW, 1.0, Color.WHITE, preload("res://resources/fx/explosions/grenade_explosion.tres"))   # (a sooty one, with splinters)
	var glass := AirGlass.make(parry_glass, Color.WHITE, 1.0)
	stage.add_child(glass)
	glass.global_position = FAR_BELOW
	var body := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	body.add_child(m)
	stage.add_child(body)
	body.global_position = FAR_BELOW
	burn_away(body, body.global_position)
	spray(slam_pieces, FAR_BELOW, Vector3.UP, [Color.WHITE], 1.0, 4, 1.0, 1.0, 1.0, FloorBreak.lump())
	var cracks := FloorBreak.make(slam_floor, 1.0, Color.WHITE)
	stage.add_child(cracks)
	cracks.global_position = FAR_BELOW
	cracks.go(slam_floor)
	body.queue_free()
	var cut_open := ShaderMaterial.new()   # (a dead body's insides, and its blood)
	cut_open.shader = DeadCut.INSIDE
	stage.add_mesh(stage.ball, cut_open).queue_free()
	blood.bleed(FAR_BELOW, Vector3.UP, 1, 1.0, Color.BLACK)
	blood.mark(FAR_BELOW, Vector3.UP, Vector3.RIGHT, 0.1, 0.1, Color.BLACK)
	blood.splash(FAR_BELOW, Vector3.UP, 1.0, Color.BLACK)


# ---------------------------------------------------------------- the speed of the game, the camera

## The clock freezes, slow motion and the kill moment run on, in seconds: real time in the game, frames in tests.
func now() -> float:
	return speed.now()


## Freezes (almost) everything for a split second. Overlapping calls extend it. `time_scale` below 0: the Lab's. A hit that
## lets nothing freeze (Strike.no_freeze) is landing now: nothing happens.
func hitstop(seconds: float, time_scale := -1.0) -> void:
	if not Combat.now.no_freeze:
		speed.freeze(seconds, time_scale)


## Real seconds the freeze on now still lasts (0: none).
func freeze_left() -> float:
	return speed.freeze_left()


## Drops the game to `scale` (0.2 = 20% speed), holds, then eases back to full speed (`time` in real seconds). A deeper one
## still running wins over a lighter one.
func slowmo(scale: float, time: float) -> void:
	speed.slowmo(scale, time)


## Holds the game at `scale` until end_slow(), at most `most` real seconds. Next to slowmo() the slower one counts.
func hold_slow(scale: float, most: float) -> void:
	speed.hold(scale, most)


## Back to full speed at once (nothing held: nothing happens).
func end_slow() -> void:
	speed.end_hold()


func slow_held() -> bool:
	return speed.held() < 1.0


## The speed a move holds the game at (1: none does).
func held_scale() -> float:
	return speed.held()


## The weapon wheel's slow-down (1 = none). Multiplies with every other one.
func set_wheel_slow(scale: float) -> void:
	speed.set_wheel(scale)


## F3's slow motion is on.
func key_slowmo() -> bool:
	return speed.key_slow


## Shakes the camera (added to what it still shakes).
func shake(amount: float) -> void:
	shake_requested.emit(amount)


## A boss dies at `at`: your view turns to it, slow motion eases back to full speed, confetti everywhere, the camera zooms in.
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


# ---------------------------------------------------------------- numbers and words

## A damage number over a hit: the whole damage it did (head bonus included).
func damage_number(at: Vector3, amount: float, crit: bool, scale_mult := 1.0) -> void:
	if damage_numbers:
		numbers.add_damage(at, amount, crit, scale_mult)


## A word rising from a spot (a condition starting, a reaction: "SHATTER"), in its colour.
func word(at: Vector3, text: String, color: Color) -> void:
	if words and text != "":
		numbers.add_word(at, text, color)


# ---------------------------------------------------------------- shots

## A straight line that thins out over `life` seconds (`width` 1 = 3.5 cm). It goes by itself; you get it to take it away sooner (null: none).
func tracer(from: Vector3, to: Vector3, color := Color(1.0, 0.92, 0.45), width := 1.0, life := 0.07, whose := ComicWorld.Whose.FLIES) -> MeshInstance3D:
	if mirror > 0:
		Net.mirror_fx("tracer", [from, to, color, width, life])
	return shots.tracer(from, to, color, width, life, null, null, whose) if tracers_enabled else null


## A gun's shot on its way, along the points of `way`, as its StreakDef says: a flying bullet and its trail, or a beam (it hangs on `barrel`, if there is one).
func streak(way: PackedVector3Array, look: StreakDef, color: Color, width: float, barrel: Node3D = null) -> void:
	if tracers_enabled:
		shots.streak(way, look, color, width, barrel)


## The round flash where something gets hit.
func impact(at: Vector3, color := Color(1.0, 1.0, 0.85), size := 1.0) -> void:
	if mirror > 0:
		Net.mirror_fx("impact", [at, color, size])
	if impacts_enabled and size > 0.0:
		shots.impact(at, color, size)


## A parry's white flash, `size` times a hit's: Parry Burst sets it, the settings of the flash where a hit lands don't.
func parry_flash(at: Vector3, color: Color, size: float) -> void:
	if mirror > 0:
		Net.mirror_fx("impact", [at, color, size])
	blasts.parry_flash(at, color, size)


## Small bits knocked off what you hit: `count` of them along `way`, at about `how_fast` m/s. `look`: what hit it has its own.
func hit_bits(at: Vector3, way: Vector3, count: int, how_fast: float, colors: Array = [], look: HitSparkLook = null) -> void:
	if impacts_enabled:
		throw_bits(at, way, count, how_fast, colors, look)


## The same with Hit Sparks off too: for what has a switch of its own (the blood of a rip).
func throw_bits(at: Vector3, way: Vector3, count: int, how_fast: float, colors: Array = [], look: HitSparkLook = null) -> void:
	if look == null:
		look = hit_sparks
	spray(look, at, way, colors if not colors.is_empty() else HIT_YELLOW, 1.0, count, how_fast / maxf(look.speed, 0.01), 1.0, 1.0)


## `on`: what was hit; a moving floor or wall takes the hole along.
func bullet_hole(at: Vector3, normal: Vector3, on: Object = null) -> void:
	if bullet_holes_enabled:
		shots.bullet_hole(at, normal, on)


## A spent shell out of a gun at `from`; `b`: how the gun is held; `gun`: whose, for its own shell (WeaponModel.casing).
func casing(from: Vector3, b: Basis, gun_velocity: Vector3, gun: WeaponModel = null) -> void:
	if casings_enabled:
		shots.casing(from, b, gun_velocity, gun)


# ---------------------------------------------------------------- sparks

## A burst of sparks at `at`, as `look` says. `way`: where a jet of them goes. `colors`: used unless the look has its own
## (8 at most). `count`: instead of the look's (below 0: the look's). `faster`: times its speeds, `farther` its max distance
## (below 0: as `faster`). `reach`: what its start distance is a share of, in metres. `mesh`: what flies, instead of the
## sparks (1 m across; its colour comes from its vertices). Solid things: they stop turning as they come to rest.
func spray(look: SparkLook, at: Vector3, way: Vector3, colors: Array, opacity := 1.0, count := -1, faster := 1.0, reach := 1.0, farther := -1.0, mesh: Mesh = null) -> GPUParticles3D:
	return sparks.throw(look, at, way, colors, opacity, count, faster, reach, farther, mesh)


## Steel on steel at `at`: a white flash, `count` sparks along `way`, a clang (`pitch`: 1 = as it is).
func clash(at: Vector3, way: Vector3, size := 1.8, count := 22, pitch := 1.0) -> void:
	impact(at, STEEL_WHITE, size)
	spray(parry_sparks, at, way, STEEL_SPARKS, 1.0, count)
	Sfx.play("sword_clang", at, 1.0, pitch)


## A burst of sparks in `colors` (none: all the colours there are).
func confetti(center: Vector3, look: SparkLook, colors: Array = []) -> void:
	sparks.confetti(center, look, colors)


# ---------------------------------------------------------------- explosions, the ground, the air

## An explosion as big as what it hurts (`radius`, metres).
func explosion(at: Vector3, radius: float, color: Color, look: ExplosionLook = null) -> void:
	if mirror > 0:
		Net.mirror_fx("explosion", [at, radius, color])
	blasts.explode(at, radius, color, look if look != null else explosions)


## A flat ring that runs out over the ground to `radius` (metres), and a puff of dust.
func shockwave(at: Vector3, radius: float, color: Color, look: RingLook = null) -> void:
	if mirror > 0:
		Net.mirror_fx("shockwave", [at, radius, color])
	blasts.shockwave(at, radius, color, look if look != null else ground_ring)


## The floor breaks where something heavy lands at `at`: cracks `radius` metres out (times the look's size), glowing
## `hot`, and pieces of that floor jumping up out of it. `share` (0..1): how big this one is (FloorBreakLook.share). `pieces`:
## how those fly (null: none). Landed on someone: the floor under them. Nothing under you, or the look switched off: nothing.
func break_floor(at: Vector3, radius: float, hot: Color, share: float, look: FloorBreakLook, pieces: SparkLook = null) -> FloorBreak:
	return blasts.break_floor(at, radius, hot, share, look, pieces)


## The hook's claw bites at `at`; `out`: the way off it. A wall or a floor: sparks, and pieces of it (`body`: what it's the
## colour of). `flesh`: an enemy, it bleeds.
func hook_bite(at: Vector3, out: Vector3, body: Node3D, flesh: bool) -> void:
	if flesh:
		spray(hook_blood, at, out, [])
	else:
		blasts.hook_bite(at, out, body, hook_sparks, hook_pieces)


## The air cracks like glass in front of you, toward `at` (a parry), in `tone`.
func crack_air(at: Vector3, tone: Color) -> AirGlass:
	var cam := get_viewport().get_camera_3d()
	var solid := parry_glass.opacity * effects_opacity
	return AirGlass.crack(stage, cam, parry_glass, at, tone, solid) if parry_glass.enabled and cam != null and solid > 0.0 else null


# ---------------------------------------------------------------- kills (`look`, `dies`: that enemy's own; none: `kill_look`)

## A small burst with sparks in all colours (null: `small_burst`).
func kill_burst(at: Vector3, color: Color, look: BurstLook = null) -> void:
	kills.burst(at, color, look if look != null else small_burst)


## An enemy dies: a small flash, a ring and a few sparks or, with its `big_explosion` on, a flash, a ring punched out the way
## your hit went (`way`), glowing streaks that way in its colours (`bits`), chunks of it that bounce, embers that hang in the air.
func kill(at: Vector3, color: Color, bits: Array = [], way := Vector3.ZERO, look: KillLook = null) -> void:
	kills.kill(at, color, bits, way, look if look != null else kill_look)


## Its body breaks into its own parts, that fly off at about `how_fast` m/s, mostly along `way`.
func shatter(body: Node3D, way: Vector3, how_fast: float, look: KillLook = null) -> void:
	kills.shatter(body, way, how_fast, look if look != null else kill_look)


## A blade killed it: two halves that slide apart along the cut.
func cut_apart(body: Node3D, cut: BladeCut, way: Vector3, dies: KillLook = null) -> Array[RigidBody3D]:
	return kills.cut_apart(body, cut, way, (dies if dies != null else kill_look).cut)


## A fist killed it: its body flies off whole along `way` (its length: how much harder than normal) and breaks on what it
## hits: pieces, its burst in `color` and `bits`, and `then` (where).
func throw_body(body: Node3D, way: Vector3, color: Color, bits: Array = [], then := Callable(), dies: KillLook = null) -> ThrownBody:
	return kills.throw_body(body, way, color, bits, then, dies if dies != null else kill_look)


## An explosion killed it: its whole body burns away like paper, from where the blast hit it (`at`).
func burn_away(body: Node3D, at: Vector3, dies: KillLook = null) -> BurntBody:
	return kills.burn_away(body, at, (dies if dies != null else kill_look).burn)


## Blood out of `at` along `way`: `count` drops at up to `how_fast` m/s, that stay where they land. `wide`: how far they stray (0 = all one way),
## `big`: how big they are (1 = normal).
func bleed(at: Vector3, way: Vector3, count: int, how_fast: float, color: Color, wide := 0.3, big := 1.0) -> void:
	blood.bleed(at, way, count, how_fast, color, wide, big)


# ---------------------------------------------------------------- materials other scripts take

## A see-through plain colour, its own, so its alpha can fade.
func fading(color: Color) -> StandardMaterial3D:
	return stage.fading(color)


## Gives a soft glow material what the Lab's Soft glow is set to now.
func fit_soft(m: ShaderMaterial) -> void:
	stage.fit_soft(m)
