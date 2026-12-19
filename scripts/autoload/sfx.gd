extends Node
## Sound effects, synthesized (retro "sfxr" style: tones + noise with pitch slides and
## envelopes). Every sound is its own file in resources/sounds/ (a BankSound: layers, or a
## sound file), listed in resources/sounds/bank.tres; each is built once into an
## AudioStreamWAV at startup.
##
## Gameplay code doesn't call this directly: Sfx listens to the signals the
## player, gun, melee, bosses (attack_started / cue) and the run already emit,
## and rebinds after every scene reload. Volumes live in the Lab ("Sound" tab).

const RATE := 22050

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

## Every sound, by name (resources/sounds/bank.tres, each sound a BankSound file; edit them in
## the Inspector). Inside, a recipe is [category, min seconds between plays, layers...]; a
## layer: w (sine/square/saw/tri/noise), f0 -> f1 Hz (exponential slide), dur, vol, a (attack),
## d (delay), vib (Hz), vd (vibrato depth), lp (noise smoothing 0..1): SoundLayer.to_recipe().
const BANK_FILE: SoundBank = preload("res://resources/sounds/bank.tres")
var bank := {}   ## name -> BankSound, in the bank's order

var _streams := {}
var _pending: Array = []
var _last_play := {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _bound_player: Node
var _bound_run: Node
var _sound_vol := {}     ## per-sound volume (0 = muted), shown in the Lab under each category
var _sound_pitch := {}   ## per-sound pitch
var _def_streams := {}   ## SoundDef instance id -> its synthesized recipe (fight kit sounds)
var _built := {}         ## a recipe -> its sound: the same one loaded again (a fight tried again, another place) is not built again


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
	_pending = bank.keys()


func _process(_delta: float) -> void:
	# Build a few sounds per frame so startup doesn't hitch.
	var budget := Time.get_ticks_usec() + 3000
	while not _pending.is_empty() and Time.get_ticks_usec() < budget:
		var n: String = _pending.pop_back()
		if not _streams.has(n):
			_streams[n] = _stream_of(bank[n])
	_bind()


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
	var vol := volume * gain * float(get(bs.category + "_volume")) * float(_sound_vol.get(sound, 1.0))
	if vol <= 0.001:
		return
	var db := linear_to_db(vol)
	var ps := pitch * float(_sound_pitch.get(sound, 1.0)) * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	if at is Vector3 and get_viewport().get_camera_3d() != null:
		var p3 := _free3d()
		p3.stream = _streams[sound]
		p3.volume_db = db
		p3.pitch_scale = ps
		p3.global_position = at
		p3.play()
	else:
		var p := _free2d()
		p.stream = _streams[sound]
		p.volume_db = db
		p.pitch_scale = ps
		p.play()


## Play a SoundDef (fight kit data: a file, a recipe of layers, or one of the bank's sounds by name), as
## a boss sound. A recipe is synthesized once and kept.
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
	var vol := volume * gain * d.volume * boss_volume
	if vol <= 0.001:
		return
	var ps := pitch * d.pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	if at is Vector3 and get_viewport().get_camera_3d() != null:
		var p3 := _free3d()
		p3.stream = stream
		p3.volume_db = linear_to_db(vol)
		p3.pitch_scale = ps
		p3.global_position = at
		p3.play()
	else:
		var p := _free2d()
		p.stream = stream
		p.volume_db = linear_to_db(vol)
		p.pitch_scale = ps
		p.play()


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

const CATEGORY_TITLE := {"weapon": "Gun sounds", "player": "Player sounds", "boss": "Enemy and boss sounds", "ui": "UI + run sounds"}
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


## The Lab puts a play button on these rows.
## What a per-sound knob does, for the Lab's description line.
func lab_knob_doc(prop: String) -> String:
	var snd := lab_preview_sound(prop)
	if snd == "":
		return ""
	var nice := snd.replace("_", " ")
	if prop.ends_with("_vol"):
		return "volume of the \"%s\" sound (1 = normal, 0 = silent); press ▶ to hear it" % nice
	return "pitch of the \"%s\" sound (1 = normal, higher = higher and shorter); press ▶ to hear it" % nice


func lab_preview_sound(prop: String) -> String:
	for suf: String in ["_vol", "_pitch"]:
		if prop.ends_with(suf) and bank.has(prop.trim_suffix(suf)):
			return prop.trim_suffix(suf)
	return ""


# ---------------------------------------------------------------- synth

## A sound's stream: its file, else its layers synthesized.
func _stream_of(s: BankSound) -> AudioStream:
	return s.file if s.file != null else _build(s.recipe())


static func _spec_of(d: SoundDef) -> Array:
	var spec: Array = ["boss", 0.0]
	for l in d.layers:
		if l != null:
			spec.append(l.to_recipe())
	return spec


# A recipe's sound: the one already built, or built now.
func _built_from(spec: Array) -> AudioStream:
	if _making.has(spec):   # (begun ahead: at worst its last bit is waited for)
		WorkerThreadPool.wait_for_task_completion(_making[spec][0])
		_built[spec] = _making[spec][1][0]
		_making.erase(spec)
	elif not _built.has(spec):
		_built[spec] = _build(spec)
	return _built[spec]


var _making := {}   ## a recipe -> [its task, [the sound, once made]]: being built ahead (warm)


## Everything `o` can sound like starts being built now, on other threads (building one takes up to 25 ms:
## a hitch when it was done as it first played). `o`: a SoundDef, or anything that holds some.
func warm(o: Object, deep := 3, seen := {}) -> void:
	if o == null or seen.has(o):
		return
	seen[o] = true
	if o is SoundDef:
		var d := o as SoundDef
		if d.file != null or d.layers.is_empty():
			return
		var spec := _spec_of(d)
		if _built.has(spec) or _making.has(spec):
			return
		var made := [null]
		_making[spec] = [WorkerThreadPool.add_task(func() -> void: made[0] = _build(spec)), made]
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


func _exit_tree() -> void:
	for spec: Array in _making:
		WorkerThreadPool.wait_for_task_completion(_making[spec][0])
	_making.clear()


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

## (Re)connect to the scene's player / boss / run after every load.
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
	_bound_run = run
	if run != null:
		run.countdown_tick.connect(func(n: int) -> void: play("go" if n <= 0 else "beep"))
		run.state_changed.connect(func(s: int) -> void:
			if s == Run.State.WON:
				play("win")
			elif s == Run.State.LOST:
				play("lose"))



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


func _on_hit(r: HitResult) -> void:
	if r.killed:
		play("kill")
	elif r.armored:
		play("armor")
	elif r.crit:
		play("crit")
	else:
		play("hit")


func _init() -> void:
	for s: BankSound in BANK_FILE.sounds:
		if s != null and s.id != "":
			bank[s.id] = s
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Sound"   ## its section in the Lab (F1)
var lab_tab := "Sound"   ## the Lab tab that section sits in
