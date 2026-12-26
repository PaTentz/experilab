extends Node
## Autoload "Sfx": every sound but the music. Two ways to play one:
##   Sfx.play("dash")         one of the game's own sounds, by name: a BankSound file, listed in resources/sounds/bank.tres
##   Sfx.play_def(def, at)    a SoundDef (a sound set on an enemy, a move, a level piece): a file, layers, or a bank sound's name
## `at`: where it is in the world (null: right at you). Your body, your hits, the NPCs and the run are heard by
## themselves: this listens to their signals (_bind). A weapon, the fist and the hook play their own.
## A sound without a file is made from its SoundLayers (tones and noise, "sfxr" style) once and kept, on other threads:
## the bank's while the game starts, an enemy's as it appears, a level piece's as the level loads (warm).
## Volumes and one volume and pitch per sound are in the Lab's Sound tab.

const RATE := 22050       ## samples per second of the sounds made here
const MADE_AT_ONCE := 3   ## the bank's sounds being made at the same time (each up to 25 ms of work)
const BANK_FILE: SoundBank = preload("res://resources/sounds/bank.tres")   ## every one of the game's own sounds, in the order the Lab shows them
## A sound's category -> its heading in the Lab. Its volume is the setting CATEGORY_volume (play reads it by that name).
const CATEGORY_TITLE := {"weapon": "Gun sounds", "player": "Player sounds", "boss": "Enemy and boss sounds", "ui": "UI + run sounds"}

@export var enabled := true    ## game sound on (the Settings sound box turns it off)
@export_range(0.0, 1.5, 0.01) var master_volume := 1.0:   ## how loud everything is, music included (the whole mix; the Settings volume goes on top). less: quieter overall
	set(v):
		master_volume = v
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
@export_range(0.0, 1.5, 0.01) var volume := 0.4   ## overall volume of the game's sounds (not the music: Music has its own). More = louder effects over the music; less = the music stands out
@export_range(0.0, 1.5, 0.01) var weapon_volume := 0.7   ## volume of guns, the sword, and the sounds of your hits and kills
@export_range(0.0, 1.5, 0.01) var player_volume := 0.8   ## volume of your own body: jumps, landings, dashes, slams, punches, parries, the hook, getting hurt
@export_range(0.0, 1.5, 0.01) var boss_volume := 1.0   ## volume of bosses and enemies: wind-ups, their shots, stuns, lava
@export_range(0.0, 1.5, 0.01) var ui_volume := 0.8   ## volume of the countdown beeps, win and lose sounds, and recording marks
@export var pitch_jitter := 0.06            ## each sound's pitch varies a little at random so repeats don't sound robotic (0 = always the same)

var lab_section := "Sound"   ## its section in the Lab (F1)
var lab_tab := "Sound"       ## the Lab tab that section sits in

var bank := {}               ## name -> BankSound, in the bank's order
var _sound_vol := {}         ## a sound's own volume (0 = muted), shown in the Lab under its category
var _sound_pitch := {}       ## a sound's own pitch
var _last_play := {}         ## a sound -> when it last played (BankSound.min_gap)
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _bound_player: Node      ## the player being listened to (a new one after every load)

# The sounds made here. A recipe is [category, min seconds between plays, layers...] (SoundLayer.to_recipe).
var _streams := {}           ## a bank sound's name -> its stream
var _def_streams := {}       ## SoundDef instance id -> its stream
var _built := {}             ## a recipe -> its stream: the same one loaded again (a fight tried again, another place) is not made again
var _making := {}            ## a recipe -> [its task, [the stream, once made]]: being made on another thread
var _to_make: Array = []     ## the bank's sounds still to begin with
var _bank_making := {}       ## a bank sound's name -> its recipe: being made now


func _init() -> void:
	for s: BankSound in BANK_FILE.sounds:
		if s != null and s.id != "":
			bank[s.id] = s
	LabKnobs.join(self)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool2d.append(p)
	for i in 10:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 18.0          # stays loud across the arena, but you can hear where
		p3.max_db = 3.0
		p3.panning_strength = 1.0
		add_child(p3)
		_pool3d.append(p3)
	_to_make = bank.keys()


func _process(_delta: float) -> void:
	_make_bank()
	_bind()


func _exit_tree() -> void:
	for spec: Array in _making:
		WorkerThreadPool.wait_for_task_completion(_making[spec][0])
	_making.clear()


# ---------------------------------------------------------------- play

## Play a sound by name; at = world position for positional (boss) sounds.
func play(sound: String, at: Variant = null, gain := 1.0, pitch := 1.0) -> void:
	if Fx.mirror > 0 and at is Vector3:   # (online, host: an enemy's sound, heard by friends too)
		Net.mirror_fx("sound", [sound, at, gain, pitch])
	if not enabled or not bank.has(sound):
		return
	var bs: BankSound = bank[sound]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(sound, -9.0)) < bs.min_gap:
		return
	_last_play[sound] = now
	if not _streams.has(sound):
		_streams[sound] = _stream_of(bs)
	_start(_streams[sound], at, volume * gain * float(get(bs.category + "_volume")) * float(_sound_vol.get(sound, 1.0)), pitch * float(_sound_pitch.get(sound, 1.0)))


## Play a SoundDef (a file, layers, or one of the bank's sounds by name), as an enemy's sound.
func play_def(d: SoundDef, at: Variant = null, gain := 1.0, pitch := 1.0) -> void:
	if d == null or not d.is_set():
		return
	if d.file == null and d.layers.is_empty():
		play(d.named, at, gain * d.volume, pitch * d.pitch)
		return
	if not enabled:
		return
	var stream: AudioStream = d.file
	if stream == null:
		var key := d.get_instance_id()
		if not _def_streams.has(key):
			_def_streams[key] = _built_from(_spec_of(d))
		stream = _def_streams[key]
	_start(stream, at, volume * gain * d.volume * boss_volume, pitch * d.pitch)


## A weapon's shot sounds (yours: `at` null; a friend's: where they are).
func play_shot(d: WeaponDef, charge: float, at: Variant = null) -> void:
	if d == null:
		return
	for i in d.shot_sounds.size():
		if i == 0 and d.sound_by_charge:
			play(d.shot_sounds[i], at, lerpf(0.55, 1.0, charge), lerpf(1.3, 1.0, charge))
		else:
			play(d.shot_sounds[i], at)


## Cut a sound that's still playing (the rail hum when you let go or it's cancelled).
func stop(sound: String) -> void:
	if not _streams.has(sound):
		return
	for p in _pool2d:
		if p.playing and p.stream == _streams[sound]:
			p.stop()


# At a spot in the world, or right at you.
func _start(stream: AudioStream, at: Variant, vol: float, pitch: float) -> void:
	if vol <= 0.001:
		return
	pitch *= 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	if at is Vector3 and get_viewport().get_camera_3d() != null:
		var there := _free3d()
		there.stream = stream
		there.volume_db = linear_to_db(vol)
		there.pitch_scale = pitch
		there.global_position = at
		there.play()
	else:
		var here := _free2d()
		here.stream = stream
		here.volume_db = linear_to_db(vol)
		here.pitch_scale = pitch
		here.play()


func _free2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[randi() % _pool2d.size()]   # all busy: steal one


func _free3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	return _pool3d[randi() % _pool3d.size()]


# ---------------------------------------------------------------- lab: one volume + pitch per sound

## Lab groups in order: [title, [sound, ...]].
func sound_groups() -> Array:
	var out := []
	for cat: String in CATEGORY_TITLE:
		var own := []
		for sound: String in bank:
			if (bank[sound] as BankSound).category == cat:
				own.append(sound)
		out.append([CATEGORY_TITLE[cat], own])
	return out


func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Array in sound_groups():
		out.append({"name": g[0], "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP, "hint_string": ""})
		for sound: String in g[1]:
			for kind: String in ["vol", "pitch"]:
				out.append({"name": "%s_%s" % [sound, kind], "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE,
					"hint_string": "0,2,0.01" if kind == "vol" else "0.25,3,0.01",
					"usage": PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE})
	return out


func _get(property: StringName) -> Variant:
	var p := String(property)
	if p.ends_with("_vol") and bank.has(p.trim_suffix("_vol")):
		return float(_sound_vol.get(p.trim_suffix("_vol"), 1.0))
	if p.ends_with("_pitch") and bank.has(p.trim_suffix("_pitch")):
		return float(_sound_pitch.get(p.trim_suffix("_pitch"), 1.0))
	return null


func _set(property: StringName, value: Variant) -> bool:
	var p := String(property)
	if p.ends_with("_vol") and bank.has(p.trim_suffix("_vol")):
		_sound_vol[p.trim_suffix("_vol")] = float(value)
		return true
	if p.ends_with("_pitch") and bank.has(p.trim_suffix("_pitch")):
		_sound_pitch[p.trim_suffix("_pitch")] = float(value)
		return true
	return false


## What a per-sound knob does, for the Lab's description line.
func lab_knob_doc(prop: String) -> String:
	var snd := lab_preview_sound(prop)
	if snd == "":
		return ""
	var nice := snd.replace("_", " ")
	if prop.ends_with("_vol"):
		return "volume of the \"%s\" sound (1 = normal, 0 = silent); press ▶ to hear it" % nice
	return "pitch of the \"%s\" sound (1 = normal, higher = higher and shorter); press ▶ to hear it" % nice


## The sound a per-sound knob is for ("": it isn't one). The Lab puts a play button on these rows.
func lab_preview_sound(prop: String) -> String:
	for suf: String in ["_vol", "_pitch"]:
		if prop.ends_with(suf) and bank.has(prop.trim_suffix(suf)):
			return prop.trim_suffix(suf)
	return ""


# ---------------------------------------------------------------- making them

# The bank's, a few at a time while the game starts. One that's played before its turn is made then.
func _make_bank() -> void:
	for sound: String in _bank_making.keys():
		var spec: Array = _bank_making[sound]
		if not _making.has(spec) or WorkerThreadPool.is_task_completed(_making[spec][0]):
			_streams[sound] = _built_from(spec)
			_bank_making.erase(sound)
	while _bank_making.size() < MADE_AT_ONCE and not _to_make.is_empty():
		var next: String = _to_make.pop_back()
		var bs: BankSound = bank[next]
		if bs.file != null:
			_streams[next] = bs.file
		elif not _streams.has(next):
			_bank_making[next] = bs.recipe()
			_make(_bank_making[next])


## Everything `o` can sound like starts being made now, on other threads (making one takes up to 25 ms:
## a hitch when it was done as it first played; the ceiling's, 60). `o`: a SoundDef, or anything that holds some. `deep`: how many files inside
## each other it looks through (a fighter > a phase > a move > a volley > its shot > its slit).
func warm(o: Object, deep := 6, seen := {}) -> void:
	if o == null or seen.has(o):
		return
	seen[o] = true
	if o is SoundDef:
		var d := o as SoundDef
		if d.file == null and not d.layers.is_empty():
			_make(_spec_of(d))
		return
	if deep <= 0:
		return
	for info: Dictionary in o.get_property_list():
		if not (info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_STORAGE):
			continue
		var v: Variant = o.get(info["name"])
		for x: Variant in (v if v is Array else [v]):
			if x is Resource and (x as Resource).get_script() != null:
				warm(x, deep - 1, seen)


# Begins a recipe on another thread (unless it's made, or begun).
func _make(spec: Array) -> void:
	if _built.has(spec) or _making.has(spec):
		return
	var made := [null]
	_making[spec] = [WorkerThreadPool.add_task(func() -> void: made[0] = _build(spec)), made]


# A recipe's sound: the one already made, or made now.
func _built_from(spec: Array) -> AudioStream:
	if _making.has(spec):   # (begun ahead: at worst its last bit is waited for)
		WorkerThreadPool.wait_for_task_completion(_making[spec][0])
		_built[spec] = _making[spec][1][0]
		_making.erase(spec)
	elif not _built.has(spec):
		_built[spec] = _build(spec)
	return _built[spec]


func _stream_of(s: BankSound) -> AudioStream:
	return s.file if s.file != null else _built_from(s.recipe())


static func _spec_of(d: SoundDef) -> Array:
	var spec: Array = ["boss", 0.0]
	for l in d.layers:
		if l != null:
			spec.append(l.to_recipe())
	return spec


func _build(spec: Array) -> AudioStreamWAV:
	var total := 0.0
	for i in range(2, spec.size()):
		var l: Dictionary = spec[i]
		total = maxf(total, float(l.get("d", 0.0)) + float(l["dur"]))
	var n := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(2, spec.size()):
		_mix_layer(buf, spec[i])
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := tanh(buf[i] * 1.2)   # soft clip
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _mix_layer(buf: PackedFloat32Array, l: Dictionary) -> void:
	var w: String = l["w"]
	var f0: float = l.get("f0", 440.0)
	var f1: float = l.get("f1", f0)
	var dur: float = l["dur"]
	var vol: float = l.get("vol", 0.3)
	var att: float = maxf(l.get("a", 0.004), 0.001)
	var start := int(float(l.get("d", 0.0)) * RATE)
	var vib: float = l.get("vib", 0.0)
	var vd: float = l.get("vd", 0.0)
	var lp: float = l.get("lp", 0.0)
	var count := int(dur * RATE)
	var phase := 0.0
	var prev := 0.0
	var noise := RandomNumberGenerator.new()   # (its own: it may be on another thread)
	for i in count:
		var idx := start + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var k := t / dur
		var f := f0 * pow(f1 / f0, k)
		if vib > 0.0:
			f *= 1.0 + sin(TAU * vib * t) * vd
		phase = fmod(phase + f / RATE, 1.0)
		var s := 0.0
		match w:
			"sine":
				s = sin(TAU * phase)
			"square":
				s = 1.0 if phase < 0.5 else -1.0
			"saw":
				s = phase * 2.0 - 1.0
			"tri":
				s = 1.0 - absf(phase * 4.0 - 2.0)
			"noise":
				s = noise.randf_range(-1.0, 1.0)
				s = lerpf(s, prev, lp)
				prev = s
		var env := minf(t / att, 1.0) * pow(1.0 - k, 2.0)
		buf[idx] += s * env * vol


# ---------------------------------------------------------------- listening

# To the scene's player, NPCs and run, after every load.
func _bind() -> void:
	if is_instance_valid(_bound_player):
		return
	var player := Players.local()
	if player == null:
		return
	_bound_player = player
	player.jumped.connect(func() -> void: play("jump"))
	player.double_jumped.connect(func() -> void: play("jump", null, 0.8, 1.45))
	player.dashed.connect(func() -> void: play("dash"))
	player.mantled.connect(func() -> void:
		if player.mantle.mantle_feel:
			play("mantle"))
	player.perfect_dodged.connect(func() -> void: play("perfect_dodge"))
	player.landed.connect(func(fall: float) -> void:
		if fall > 6.0:
			play("land", null, clampf(fall / 20.0, 0.3, 1.0)))
	player.slammed.connect(func(_fall: float) -> void: play("slam"))
	player.hurt.connect(func(_a: float) -> void: if not player.last_hit_soft: play("hurt"))
	player.died.connect(func() -> void: play("death"))
	player.hit_confirmed.connect(_on_hit)
	# (Your weapons, the fist and the hook play their own sounds: their _bind_sounds.)
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n.has_signal("cue"):
			n.cue.connect(func(c: StringName) -> void: play(String(c), (n as Node3D).global_position))
	var run := get_tree().get_first_node_in_group("run") as Run
	if run != null:
		run.countdown_tick.connect(func(n: int) -> void: play("go" if n <= 0 else "beep"))
		run.state_changed.connect(func(s: int) -> void:
			if s == Run.State.WON:
				play("win")
			elif s == Run.State.LOST:
				play("lose"))


func _on_hit(r: HitResult) -> void:
	if r.killed:
		play("kill")
	elif r.armored:
		play("armor")
	elif r.crit:
		play("crit")
	else:
		play("hit")
