class_name MoveFeel
extends PlayerPart
## How your movement FEELS (it never changes how you move): each move's shake and view kick, the
## view and the speed lines past your usual top speed, and the wind. A move plays its own with
## play(&"dash"): its numbers are the settings named after it, dash_shake and dash_kick. (Nothing else names them in the code,
## so a search for "dash_shake" finds only the setting: it's used.)
## (The view at ordinary speeds, tilts and the landing dip: Camera. The streaks: HUD, Speed lines.)

@export_range(0.0, 2.0, 0.05) var move_feel := 1.0   ## how strong everything in this section is at once: 0 = speed and moves do nothing to your view and make no wind, 1 = as set below, 2 = double

@export_group("Each move: shake")
@export_range(0.0, 1.0, 0.01) var dash_shake := 0.25   ## how much a dash shakes the view. More = rougher, harder to aim through; 0 = smooth
@export_range(0.0, 1.0, 0.01) var rope_dash_shake := 0.2   ## how much a dash on the hook's rope shakes the view
@export_range(0.0, 1.0, 0.01) var hook_shake := 0.15   ## how much the view shakes when your hook catches
@export_range(0.0, 1.0, 0.01) var slingshot_shake := 0.12   ## how much a perfect slingshot shakes the view (a poor one a third of it)
@export_range(0.0, 1.0, 0.01) var wall_kick_shake := 0.15   ## how much jumping off a wall shakes the view
@export_range(0.0, 1.0, 0.01) var slam_shake := 0.1   ## how much the view shakes as a slam starts
@export_range(0.0, 1.0, 0.01) var slam_land_shake := 0.75   ## how much the view shakes when a slam hits the floor (Landing Shake isn't added to it). More = a heavier hit, 0 = no shake
@export_range(0.0, 3.0, 0.05) var land_shake := 1.0   ## how much hard landings shake the view (1 = normal, 0 = not at all). A slam has its own: Slam Land Shake. The dip of the view is in Camera, Landing

@export_group("Each move: view kick")
@export_range(-20.0, 20.0, 0.5) var dash_kick := 8.0   ## how many degrees the view snaps wider on a dash. More = a bigger rush, 0 = none, below 0 = it zooms in instead
@export_range(-20.0, 20.0, 0.5) var rope_dash_kick := 8.0   ## the same, for a dash on the hook's rope
@export_range(-20.0, 20.0, 0.5) var hook_kick := 6.0   ## the same, when your hook catches
@export_range(-20.0, 20.0, 0.5) var slingshot_kick := 9.0   ## the same, for a perfect slingshot (a poor one a third of it)
@export_range(-20.0, 20.0, 0.5) var wall_kick_kick := 4.0   ## the same, for jumping off a wall
@export_range(-20.0, 20.0, 0.5) var slide_kick := 3.0   ## the same, for a slide's push
@export_range(-20.0, 20.0, 0.5) var slam_kick := -4.0   ## the same, as a slam starts (below 0: the view pulls in)

@export_group("Very fast")
@export_range(20.0, 150.0, 1.0) var fast_full := 80.0   ## the speed (m/s) where the view is at its very widest (Extra FOV At Top Speed). Less = you get there sooner, more = it keeps widening for longer. The speed lines have their own: Extra Lines Full Speed
@export_range(0.0, 20.0, 0.5) var fast_view := 6.0   ## how many more degrees the view widens between its usual most (Camera) and fast_full. 0 = it stops widening there
@export_range(0.0, 3.0, 0.05) var fast_lines := 1.0   ## how much stronger the speed lines get between Speed Lines Full Speed and Extra Lines Full Speed: 1 = twice as many and as bright, 0 = they stop growing

@export_group("Wind")
@export_range(0.0, 2.0, 0.05) var wind_volume := 0.6   ## how loud the rush of air is at full speed. 0 = no wind
@export_range(0.0, 60.0, 0.5) var wind_from := 17.0   ## the speed (m/s) where you start to hear it, falling counts too. Less = you hear it already running; more = only when really fast
@export_range(10.0, 150.0, 1.0) var wind_full := 60.0   ## the speed (m/s) where it's at its loudest and highest
@export_range(0.5, 3.0, 0.05) var wind_pitch := 1.7   ## how much higher it sounds at full speed than when it starts. More = it whistles, 1 = always the same low rush
@export_range(1.0, 30.0, 0.5) var wind_follow := 8.0   ## how quickly the wind follows your speed. More = it jumps with every dash, less = it swells and fades slowly

var wind := 0.0   ## how strong the wind is now, 0..1

@onready var _air: AudioStreamPlayer = $Wind   ## (its sound: assets/sounds/wind_loop.res, made by tools/wind_loop.gd)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (paused or dead you stand still: the wind has to hear about it to die down)


## A move's shake and kick (`amount`: how much of them, 0..1 or more).
func play(move: StringName, amount := 1.0) -> void:
	var shake: Variant = get(String(move) + "_shake")
	var kick: Variant = get(String(move) + "_kick")
	assert(shake != null or kick != null, "MoveFeel has no setting for the move '%s'" % move)
	if shake != null:
		player.camera.add_trauma(float(shake) * amount * move_feel)
	if kick != null and float(kick) != 0.0:
		player.camera.punch_fov(float(kick) * amount * move_feel)


## How far `speed` is from `from` (the usual most) to fast_full, 0..1.
func past(speed: float, from: float) -> float:
	return clampf((speed - from) / maxf(fast_full - from, 0.1), 0.0, 1.0)


func _process(delta: float) -> void:
	var speed := player.velocity.length() if player.health > 0.0 and player.can_process() else 0.0
	var want := clampf((speed - wind_from) / maxf(wind_full - wind_from, 0.1), 0.0, 1.0)
	wind = lerpf(wind, want, 1.0 - exp(-wind_follow * delta))
	var loud := wind_loudness()
	if loud < 0.002:
		if _air.playing:
			_air.stop()
		return
	_air.volume_db = linear_to_db(loud)
	_air.pitch_scale = lerpf(1.0, wind_pitch, wind)
	if not _air.playing:
		_air.play(randf() * _air.stream.get_length())


## How loud it is now (0 = silent), with the Sound tab's volumes.
func wind_loudness() -> float:
	return wind * wind_volume * move_feel * Sfx.volume * Sfx.player_volume * 2.0 if Sfx.enabled else 0.0


func _init() -> void:
	lab_section = "Movement feel"
	lab_tab = "Movement"
