extends Node
## Skies: every place's sky and light. A place says Skies.use(self, its SkyLook) and the sky
## shader (assets/shaders/sky.gdshader) goes up with that world's numbers; the world gets the
## look's ambient light and moonlight (the sky doesn't light it, so a dark sky stays a mood,
## not murk); the moon sits where the light comes from, so shadows fall from it.
##
## While a sky is up it lives:
##   - each visit gets a seed: the veins, the skyline and the moon's spot differ a little
##   - a slow tide (minutes long) swells and calms the moon and the veins
##   - rare events (the look lists which): blood moon, aurora storm, eclipse, lightning
##   - moods: anything can lay a short change over the sky (mood()); events are moods too
## Online, the host's sky decides: friends get its seed and its events.
##
## Places without a look keep the main scene's environment. Skies owns that environment: env_for() is the
## one way a place gets its own copy (Look's haze uses it too), put back when it leaves. The light that
## casts the shadows is the one in the group "sun" (scenes/main.tscn).

signal event_started(what: String)
signal changed   ## another sky is up, or it was switched on or off (Look's haze takes its colour from it)

const SHADER := preload("res://assets/shaders/sky.gdshader")

## The rare events: how long, how they fade, what they set (`set`) or scale (`mul`).
const EVENTS := {
	"blood_moon": {"time": 75.0, "fade": 8.0, "set": {
		"moon_color": Color(1.0, 0.03, 0.08), "halo_color": Color(0.9, 0.0, 0.1), "vein_mix": 0.0,
		"ambient_color": Color(0.55, 0.28, 0.3), "moon_light_color": Color(1.0, 0.3, 0.32)},
		"mul": {"moon_bright": 1.5, "moon_halo": 2.5, "vein_glow": 1.5, "speed": 2.0, "moon_size": 1.15}},
	"aurora_storm": {"time": 60.0, "fade": 10.0, "set": {"aurora": 1.4},
		"mul": {"veins": 0.35, "stars": 1.6, "ambient_energy": 1.15}},
	"eclipse": {"time": 50.0, "fade": 12.0, "set": {"eclipse": 1.0},
		"mul": {"moon_light_energy": 0.25, "ambient_energy": 0.8, "veins": 1.3, "stars": 1.8, "moon_halo": 0.5}},
	"lightning": {"time": 14.0, "fade": 1.5, "set": {}, "mul": {"veins": 1.3, "speed": 1.6}},
}

@export var enabled := true:   ## the worlds' skies (off: every place keeps the old plain bright sky)
	set(v):
		enabled = v
		_refit()
@export_enum("plain", "light", "full") var detail := 2   ## how much of the sky is drawn. full: everything. light: no marbled veins, aurora or cloud sea (cheapest with stars). plain: the colours and the moon only. Settings > sky detail picks this for players
@export_range(0.0, 4.0) var speed_scale := 1.0   ## how fast the veins drift, times the world's own speed (0: frozen)
@export_range(0.0, 2.0) var tide := 1.0          ## the slow swell of the moon and veins over minutes, times the world's own (0: always calm)
@export var events := true                       ## the rare sky events (blood moon, aurora storm, eclipse, lightning) where the world allows them
@export_range(1.0, 60.0) var event_minutes := 9.0   ## on average, minutes between rare events (each visit's first one waits at least half that)
@export_range(0.0, 2.0) var veins_scale := 1.0   ## the marbled veins' strength, times the world's (0: none)
@export_range(0.0, 2.0) var stars_scale := 1.0   ## the stars' brightness, times the world's
@export_range(0.0, 1.0) var moon_scale := 1.0    ## the moon, times the world's (0: none - the light still comes from there)
@export_range(0.0, 1.0) var skyline_scale := 1.0 ## the far spires on the horizon, times the world's
@export_range(0.0, 3.0) var world_light := 1.0   ## how lit everything is under the sky (the ambient light), times the world's: raise it if fights get hard to read
@export_range(0.0, 3.0) var moon_light := 1.0    ## the moonlight's strength (it casts the shadows), times the world's
@export_range(0.0, 10.0) var fade_time := 2.0    ## seconds one world's sky takes to turn into the next one's
@export_range(0.0, 3.0) var hand_light := 0.9   ## a soft light on what's in your hands only (your gun, sword, fist), so it stays readable in dark worlds (0: lit like the world)
@export_group("Fights")
@export var fight_sky := true                        ## the sky follows the fight: darker and faster each boss phase, a held breath and a bright pulse at the kill, calm once cleared; warnings before big attacks; colour draining when you're low on health
@export_range(0.0, 0.8) var phase_dark := 0.3     ## how much darker the sky's top gets each boss phase (0: no change)
@export_range(0.0, 2.0) var phase_speed := 0.6    ## how much faster the veins drift each boss phase
@export_range(0.0, 2.0) var kill_freeze := 0.7    ## seconds the veins stop dead when the boss dies, before the sky lets go
@export_range(0.0, 2.0) var kill_flare := 1.0     ## how bright the pulse is when the sky lets go after the kill (0: none)
@export_range(0.0, 1.0) var cleared_calm := 0.6   ## how calm the sky gets once the boss is beaten (it stays like that until you leave)
@export var flares := true                       ## a boss can flush the sky as a warning before a big attack (Skies.flare), only ever on top of its own warnings. No boss does it yet
@export_range(0.0, 1.0) var low_health_at := 0.35 ## under this share of your health the sky's colour starts draining (0.35 = 35%, 0: never). Only the sky: the dark edge and the ring go by Low Health Threshold
@export_range(0.0, 1.0) var low_health_drain := 0.6   ## how much colour it loses at the very end
@export_group("")

var lab_section := "Sky"        ## its section in the Lab (F1)
var lab_tab := "World"          ## the Lab tab that section sits in

var look: SkyLook               ## the sky up now (null: none - the main scene's own)
var fight: SkyFight             ## the sky in a fight (phases, the kill, cleared, low health)
var visit_seed := 0             ## this visit's seed (online: the host's)
var event := ""                 ## the rare event on now ("": none)
var event_count := 0            ## events started since the game began (online: how friends know a new one began)

# What draws it.
var _mat: ShaderMaterial
var _sky: Sky
var _noise: NoiseTexture2D
var _hand: OmniLight3D          ## the hand light (on the camera, lighting the view layer only)

# The place it's on.
var _env: Environment           ## the place's environment copy (env_for)
var _env_node: WorldEnvironment
var _env_was: Environment
var _env_owner: Node
var _level: Node
var _sun: DirectionalLight3D
var _sun_was := {}

# How it lives.
var _from := {}                 ## the values being faded from (the last world's)
var _cur := {}                  ## the values on screen now
var _fade := 1.0
var _released_at := -100000     ## (msec) when the last sky went: a new one soon after fades from it
var _age := 0.0                 ## seconds this sky has been up
var _clock := 0.0               ## how far its veins have drifted
var _moods: Array = []          ## {name, set, mul, t, fade, time}
var _next_event := 0.0
var _flash := 0.0
var _flash_in := -1.0           ## a flare's flash comes in this many seconds (-1: none)
var _strike_in := 0.0
var _host_sync := []            ## (joined online) the host's [seed, event, event_count] last heard
var _window_knobs := []         ## the knobs the door windows were last drawn with


func _init() -> void:
	LabKnobs.join(self)


## The settings that only do something with a switch on: the Lab shows each only then. (The strengths, the drift, the detail and the calm
## after a win always do: the skies seen through the doors have them too.)
func lab_needs() -> Dictionary:
	var out := {}
	for setting: String in ["tide", "events", "world_light", "moon_light", "skyline_scale", "fade_time", "hand_light", "fight_sky"]:
		out[setting] = {enabled = [true]}
	out["event_minutes"] = {enabled = [true], events = [true]}
	for setting: String in ["phase_dark", "phase_speed", "kill_freeze", "kill_flare", "low_health_at"]:
		out[setting] = {enabled = [true], fight_sky = [true]}
	out["low_health_drain"] = {enabled = [true], fight_sky = [true], low_health_at = [LabKnobs.SOME]}
	return out


## Not in the Lab: no boss warns with the sky yet.
func lab_leaves_out() -> Array:
	return ["flares"]


func _ready() -> void:
	_noise = NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 3
	_noise.noise = n
	_noise.width = 256
	_noise.height = 256
	_noise.seamless = true
	_noise.generate_mipmaps = true
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("noise", _noise)
	_sky = Sky.new()
	_sky.sky_material = _mat
	_sky.radiance_size = Sky.RADIANCE_SIZE_32   # (nothing is lit or reflects from it: the smallest)
	_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	fight = SkyFight.new()
	fight.name = "Fight"
	add_child(fight)


# ---------------------------------------------------------------- places

## The place's own copy of the environment (made once per place, put back when it leaves).
## Null when there's no WorldEnvironment.
func env_for(level: Node) -> Environment:
	if _env_owner == level and env_now() != null:
		return _env
	var here := level.get_tree().root.find_children("*", "WorldEnvironment", true, false)
	var we := here[0] as WorldEnvironment if not here.is_empty() else null
	if we == null or we.environment == null:
		return null
	_env_was = we.environment
	_env = _env_was.duplicate() as Environment
	_env_node = we
	_env_owner = level
	we.environment = _env
	level.tree_exiting.connect(_put_back.bind(level), CONNECT_ONE_SHOT)
	return _env


## The copy on the screen now (null: no place has one).
func env_now() -> Environment:
	return _env if is_instance_valid(_env_node) and _env_node.environment == _env else null


func _put_back(level: Node) -> void:
	if _level == level:
		_release()
	if _env_owner != level:
		return
	if env_now() != null:
		_env_node.environment = _env_was
	_env = null
	_env_node = null
	_env_owner = null


## This place's sky is `world`'s. Returns false when there's no environment to put it on.
func use(level: Node, world: SkyLook) -> bool:
	var env := env_for(level)
	if env == null or world == null:
		return false
	_from = _cur.duplicate() if not _cur.is_empty() and (look != null or Time.get_ticks_msec() - _released_at < 3000) else {}
	_fade = 0.0 if not _from.is_empty() else 1.0
	look = world
	_level = level
	_age = 0.0
	_moods.clear()
	event = ""
	visit_seed = int(_host_sync[0]) if _joined() and not _host_sync.is_empty() else randi()
	_next_event = event_minutes * 60.0 * randf_range(0.5, 1.5)
	_sun = level.get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	if _sun != null and _sun_was.is_empty():
		_sun_was = {"energy": _sun.light_energy, "color": _sun.light_color, "basis": _sun.global_basis}
	_place_moon()
	_hand_light_on(level)
	_refit()
	_tick(0.0)
	return true


## A new variation of this sky now (a new seed: the moon moves, the veins and skyline change).
func reseed() -> void:
	if look == null:
		return
	visit_seed = randi()
	_place_moon()


## The hand light: on the camera, behind and above it, lighting only the view layer
## (Layers.HANDS) - your own weapon - and nothing in the world.
func _hand_light_on(level: Node) -> void:
	var you := Players.local()
	var cam: Camera3D = you.camera if you != null and you.camera != null and you.camera.is_inside_tree() else level.get_viewport().get_camera_3d()   # (your own, also while the picture is from behind you: ThirdPerson)
	if cam == null:
		return
	if _hand == null or not is_instance_valid(_hand):
		_hand = OmniLight3D.new()
		_hand.name = "HandLight"
		_hand.light_cull_mask = Layers.HANDS
		_hand.shadow_enabled = false
		_hand.omni_range = 2.5
		_hand.light_specular = 0.2
	if _hand.get_parent() != cam:
		if _hand.get_parent() != null:
			_hand.get_parent().remove_child(_hand)
		cam.add_child(_hand)
	_hand.position = Vector3(-0.3, 0.5, 0.6)


## Where this visit's moon sits (and so where the light comes from), from the seed.
func _place_moon() -> void:
	if _sun == null or look == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = visit_seed
	var yaw := rng.randf() * TAU
	if look.moon_yaw >= 0.0:
		yaw = deg_to_rad(look.moon_yaw - 90.0)
	var up := deg_to_rad(rng.randf_range(minf(look.moon_low, look.moon_high), maxf(look.moon_low, look.moon_high)))
	var to_moon := Vector3(cos(up) * cos(yaw), sin(up), cos(up) * sin(yaw))
	_sun.global_basis = Basis.looking_at(-to_moon, Vector3.UP)   # (light travels from the moon)
	_mat.set_shader_parameter("seed", Vector2(rng.randf() * 50.0, rng.randf() * 50.0))


func _release() -> void:
	if _hand != null and is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null
	if _sun != null and is_instance_valid(_sun) and not _sun_was.is_empty():
		_sun.light_energy = _sun_was["energy"]
		_sun.light_color = _sun_was["color"]
		_sun.global_basis = _sun_was["basis"]
	_sun_was = {}
	_sun = null
	look = null
	_level = null
	_moods.clear()
	event = ""
	_released_at = Time.get_ticks_msec()


## Put the sky on (or take it off) the place's environment, by the knobs.
func _refit() -> void:
	if _env == null or look == null:
		return
	if enabled:
		_env.background_mode = Environment.BG_SKY
		_env.sky = _sky
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	else:
		_take_off()
	changed.emit()


# The place's own plain sky and light, as they were.
func _take_off() -> void:
	for p: StringName in [&"background_mode", &"sky", &"ambient_light_source", &"ambient_light_color", &"ambient_light_energy", &"reflected_light_source", &"glow_intensity"]:
		_env.set(p, _env_was.get(p))
	if _hand != null and is_instance_valid(_hand):
		_hand.light_energy = 0.0
	if _sun != null and not _sun_was.is_empty():
		_sun.light_energy = _sun_was["energy"]
		_sun.light_color = _sun_was["color"]


func active() -> bool:
	return enabled and look != null and _env != null


## The haze colour of the sky up now (Look's haze takes it).
func haze_color() -> Color:
	return _cur.get("haze_color", look.haze_color if look != null else Color.BLACK)


## The noise every sky is drawn with (the windows into other worlds use it too).
func noise() -> Texture2D:
	return _noise


## A sky's `values` with the Lab's strengths and the sky detail on top (the windows into other worlds use it too).
func as_set(values: Dictionary) -> Dictionary:
	var v := values.duplicate()
	v["veins"] *= veins_scale * float(detail == 2)
	v["aurora"] *= float(detail == 2)
	v["cloud_sea"] *= float(detail == 2)
	v["stars"] *= stars_scale * float(detail >= 1)
	v["skyline"] *= skyline_scale * float(detail >= 1)
	v["moon"] *= moon_scale
	return v


# ---------------------------------------------------------------- moods and events

## Lay a change over the sky for a while: `set` puts values in, `mul` scales them (SkyLook's
## names, and "eclipse"/"pulse"/"drain"). It fades in over `fade`, stays `time` (INF: until
## end_mood), fades out over `fade_out` (negative: the same as `fade`). The same name again
## restarts it; one that lasts until end_mood, asked for again just the same, carries on from as far in as it is.
func mood(what: String, set_values: Dictionary, mul: Dictionary, time: float, fade := 1.0, fade_out := -1.0) -> void:
	var new := {"name": what, "set": set_values, "mul": mul, "t": 0.0, "time": time, "fade": maxf(fade, 0.01),
		"out": maxf(fade if fade_out < 0.0 else fade_out, 0.01)}
	if time == INF:
		for m: Dictionary in _moods:
			if m["name"] == what and m["set"] == set_values and m["mul"] == mul:
				new["t"] = _how_far_in(m) * float(new["fade"])
				m.merge(new, true)
				return
	drop_mood(what)
	_moods.append(new)


## Let a mood go now: it fades out over its own fade-out, from as far in as it is.
func end_mood(what: String) -> void:
	for m: Dictionary in _moods:
		if m["name"] == what:
			m["t"] = float(m["fade"]) + (1.0 - _how_far_in(m)) * float(m["out"])
			m["time"] = 0.0


## Gone at once, without its fade.
func drop_mood(what: String) -> void:
	_moods = _moods.filter(func(m: Dictionary) -> bool: return m["name"] != what)


func has_mood(what: String) -> bool:
	return _moods.any(func(m: Dictionary) -> bool: return m["name"] == what)


# How much of a mood shows now: 0 (not yet, or no more) to 1.
func _how_far_in(m: Dictionary) -> float:
	return clampf(float(m["t"]) / float(m["fade"]), 0.0, 1.0) * clampf((_mood_end(m) - float(m["t"])) / float(m["out"]), 0.0, 1.0)


func _mood_end(m: Dictionary) -> float:
	return float(m["fade"]) + float(m["time"]) + float(m["out"])


## Start a rare event now (EVENTS' names). Online, only the host's start it for everyone.
func start_event(what: String) -> bool:
	if not EVENTS.has(what) or look == null:
		return false
	var e: Dictionary = EVENTS[what]
	mood("event", e["set"], e["mul"], float(e["time"]), float(e["fade"]))
	event = what
	event_count += 1
	_strike_in = 0.5
	event_started.emit(what)
	return true


## A boss's warning before a big attack: the horizon floods `color` over `build` seconds,
## holds a moment and drops (`then_flash`: and the sky flashes as it lands - lightning).
## Online, the runner's flare shows on everyone's sky (Fx.mirror).
func flare(color: Color, build: float, strength := 1.0, then_flash := false) -> void:
	if Fx.mirror > 0:
		Net.mirror_fx("sky", ["flare", color, build, strength, then_flash])
	if not flares or not fight_sky or look == null:
		return
	_flash_in = build if then_flash else -1.0
	mood("flare", {"horizon_color": color}, {"horizon_glow": 1.0 + 1.5 * strength, "vein_glow": 1.0 + 0.5 * strength}, 0.25, maxf(build, 0.05), 0.6)


## A boss's lightning: the sky flashes once (online too, like flare).
func strike(strength := 1.0) -> void:
	if Fx.mirror > 0:
		Net.mirror_fx("sky", ["strike", strength])
	if not flares or not fight_sky or look == null:
		return
	_flash = maxf(_flash, clampf(strength, 0.0, 1.5))


## (online) The host's sky: [seed, event, event_count]. A joiner takes its seed and its events.
func sync_state() -> Array:
	return [visit_seed, event, event_count]


func apply_sync(s: Array) -> void:
	if s.size() < 3 or not (s[0] is int) or not (s[1] is String) or not (s[2] is int):
		return
	var was := _host_sync
	_host_sync = s
	if look == null:
		return
	if was.is_empty() or int(was[0]) != int(s[0]):
		visit_seed = int(s[0])
		_place_moon()
	if String(s[1]) != "" and (was.is_empty() or int(was[2]) != int(s[2])) and String(s[1]) != event:
		start_event(String(s[1]))


func _joined() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.online() and not net.is_host()


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	var knobs := [detail, veins_scale, stars_scale, moon_scale, speed_scale, cleared_calm]
	if knobs != _window_knobs:   # (the windows into other worlds follow these too)
		_window_knobs = knobs
		get_tree().call_group("portals", "refresh_window")
	if look == null or _env == null:
		return
	_age += delta
	if events and not _joined() and not look.events.is_empty():
		_next_event -= delta
		if _next_event <= 0.0:
			_next_event = event_minutes * 60.0 * randf_range(0.5, 1.5)
			start_event(look.events[randi() % look.events.size()])
	_tick(delta)


func _tick(delta: float) -> void:
	if not enabled:
		return
	var v := look.values()
	v["pulse"] = 0.0
	v["drain"] = fight.drain()   # (low on health: the colour drains)
	_swell(v)
	v = _with_moods(v, delta)
	_beat_and_flash(v, delta)
	if _fade < 1.0 and not _from.is_empty():   # (one world turning into the next)
		_fade = minf(_fade + delta / maxf(fade_time, 0.01), 1.0)
		v = SkyLook.blend(_from, v, smoothstep(0.0, 1.0, _fade))
	_cur = v
	_draw_sky(delta)
	_light_world()


# The tide: minutes long, the moon and the veins swell and calm.
func _swell(v: Dictionary) -> void:
	var s := sin(TAU * _age / maxf(look.tide_period, 1.0)) * look.tide_depth * tide
	v["veins"] *= 1.0 + 0.35 * s
	v["moon_bright"] *= 1.0 + 0.25 * s
	v["horizon_glow"] *= 1.0 + 0.15 * s
	v["speed"] *= 1.0 + 0.5 * s


# The moods laid over it (events among them), each as far in as it is now; the ones that are over go.
func _with_moods(v: Dictionary, delta: float) -> Dictionary:
	var keep: Array = []
	for m: Dictionary in _moods:
		m["t"] = float(m["t"]) + delta
		if float(m["t"]) < _mood_end(m):
			keep.append(m)
		var target: Dictionary = (m["set"] as Dictionary).duplicate()
		for k: String in m["mul"]:
			if v.has(k):
				target[k] = v[k] * float(m["mul"][k])
		v = SkyLook.blend(v, target, _how_far_in(m))
	_moods = keep
	if event != "" and not has_mood("event"):
		event = ""
	return v


# The blood moon's heartbeat, and every flash: lightning's strikes, a boss's.
func _beat_and_flash(v: Dictionary, delta: float) -> void:
	if event == "blood_moon":
		var beat := fmod(_age, 1.4)
		v["pulse"] = 0.9 * (exp(-beat * 9.0) + 0.6 * exp(-maxf(beat - 0.25, 0.0) * 9.0) * float(beat > 0.25))
	_flash = maxf(_flash - delta * 5.0, 0.0)
	if _flash_in >= 0.0:
		_flash_in -= delta
		if _flash_in < 0.0:
			_flash = 1.0
	if event == "lightning":
		_strike_in -= delta
		if _strike_in <= 0.0:
			_flash = randf_range(0.6, 1.0)
			_strike_in = randf_range(0.15, 2.5) if randf() < 0.7 else 0.08
	v["flash"] = _flash
	v["ambient_energy"] = float(v["ambient_energy"]) * (1.0 + _flash * 0.8)


func _draw_sky(delta: float) -> void:
	var v := as_set(_cur)
	_clock += delta * float(v["speed"]) * speed_scale
	for k: String in SkyLook.SHADER_KEYS + ["pulse", "flash", "drain"]:
		_mat.set_shader_parameter(k, v[k])
	_mat.set_shader_parameter("clock", _clock)


func _light_world() -> void:
	_env.ambient_light_color = _cur["ambient_color"]
	_env.ambient_light_energy = float(_cur["ambient_energy"]) * world_light
	_env.glow_intensity = _cur["glow_intensity"]
	if _env.fog_enabled and not Look.fog_is_own_color():
		_env.fog_light_color = _cur["haze_color"]
	if _sun != null and is_instance_valid(_sun):
		_sun.light_color = _cur["moon_light_color"]
		_sun.light_energy = float(_cur["moon_light_energy"]) * moon_light * (1.0 + _flash * 0.5)
	if _hand != null and is_instance_valid(_hand):
		_hand.light_color = (_cur["moon_light_color"] as Color).lerp(Color.WHITE, 0.5)
		_hand.light_energy = hand_light
