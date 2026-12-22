@icon("res://assets/editor_icons/decor.svg")
class_name FxPreview
extends Node3D
## See any effect without playing: open scenes/fx/fx_preview.tscn and press F6. It plays every file in resources/fx, one
## after the other, with the game's own effects (Fx), as the Lab has them now. Left and right: the one before and the next.
## Up and down: bigger and smaller. Space: again, now. Only for looking: the game never loads it.

const FOLDER := "res://resources/fx/"
const COLOR := Color(1.0, 0.45, 0.2)          ## of what takes its colour from whoever makes it
const HIT_WAY := Vector3(0.6, 0.15, -0.8)     ## the way the hit goes
const HIT_DAMAGE := 100.0                     ## how big that hit is (a big one throws more sparks, as in the game)
const PIECES := 6.0                           ## how fast a body breaks up (FighterFeel.death_pieces)

@export var only: Resource                                           ## see just this one: drop a file from resources/fx here (empty: all of them)
@export_range(0.3, 20.0, 0.1, "suffix:s") var every := 2.5           ## how long until it plays again
@export_range(0.5, 30.0, 0.5, "suffix:m") var size := 4.0            ## how big: an explosion's or a ring's radius, how far the floor breaks

var shows: Array[Array] = []   ## [what it's called, what plays it]
var at := 0                    ## the one on now
var _wait := 0.0

@onready var spot: Marker3D = $Spot       ## where it happens
@onready var body: Node3D = $Body         ## who dies, for the kill looks
@onready var camera: Camera3D = $Camera
@onready var told: Label = $Screen/Told


func _ready() -> void:
	if only != null:
		_add(only)
	else:
		_add_folder(FOLDER)
	turn_to(0)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		play()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	match (event as InputEventKey).keycode:
		KEY_RIGHT:
			turn_to(at + 1)
		KEY_LEFT:
			turn_to(at - 1)
		KEY_UP:
			size = minf(size + 0.5, 30.0)
			turn_to(at)
		KEY_DOWN:
			size = maxf(size - 0.5, 0.5)
			turn_to(at)
		KEY_SPACE:
			play()


## Shows that one (past the end: the first).
func turn_to(which: int) -> void:
	at = posmod(which, maxi(shows.size(), 1))
	Fx.clear()
	play()


## Plays the one it's on.
func play() -> void:
	_wait = every
	if shows.is_empty():
		told.text = "Nothing here that can be shown"
		return
	told.text = "%d / %d   %s\nsize %.1f m      left, right: another      up, down: size      space: again" % [at + 1, shows.size(), shows[at][0], size]
	body.visible = false
	(shows[at][1] as Callable).call()


func _add_folder(folder: String) -> void:
	for file: String in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			_add_folder(folder + file)
		else:
			_add(BackgroundReader.here(folder + file))


# Every way this file is seen in the game.
func _add(look: Resource) -> void:
	var called := look.resource_path.trim_prefix(FOLDER)
	if look is ExplosionLook:
		shows.append([called, func() -> void: Fx.explosion(_up(1.0), size, COLOR, look as ExplosionLook)])
	elif look is RingLook:
		shows.append([called, func() -> void: Fx.shockwave(_up(0.1), size, COLOR, look as RingLook)])
	elif look is FloorBreakLook:
		shows.append([called, func() -> void: Fx.break_floor(_up(0.0), size, COLOR, 1.0, look as FloorBreakLook, Fx.slam_pieces)])
	elif look is AirGlassLook:
		shows.append([called, func() -> void: AirGlass.crack(Fx.world(), camera, look as AirGlassLook, _up(1.2), COLOR, (look as AirGlassLook).opacity)])
	elif look is BurstLook:
		shows.append([called, func() -> void: Fx.kill_burst(_up(1.2), COLOR, look as BurstLook)])
	elif look is KillLook:
		_add_deaths(called, look as KillLook)
	elif look is HitSparkLook:   # (a SparkLook too: asked first)
		shows.append([called, _hit.bind(look as HitSparkLook)])
	elif look is SparkLook:
		shows.append([called, func() -> void: Fx.spray(look as SparkLook, _up(0.3), Vector3.UP, [COLOR])])


func _hit(look: HitSparkLook) -> void:
	Fx.hit_bits(_up(1.2), -HIT_WAY, look.count_for(HIT_DAMAGE), look.hit_bits_speed, [], look)


func _add_deaths(called: String, look: KillLook) -> void:
	var die := func(how: Callable) -> void:
		body.visible = true   # (what's hidden doesn't come apart)
		how.call()
		body.visible = false
	shows.append([called + ", shot", die.bind(func() -> void:
		Fx.shatter(body, HIT_WAY, PIECES, look)
		Fx.kill(_up(1.2), COLOR, [], HIT_WAY, look))])
	shows.append([called + ", killed by a sword", die.bind(func() -> void:
		Fx.cut_apart(body, BladeCut.make(_up(1.2), Vector3(0.3, 1.0, 0.0), Vector3.RIGHT, COLOR), HIT_WAY, look))])
	shows.append([called + ", killed by a fist", die.bind(func() -> void: Fx.throw_body(body, HIT_WAY, COLOR, [], Callable(), look))])
	shows.append([called + ", killed by an explosion", die.bind(func() -> void: Fx.burn_away(body, _up(1.0) - HIT_WAY, look))])


func _up(metres: float) -> Vector3:
	return spot.global_position + Vector3.UP * metres
