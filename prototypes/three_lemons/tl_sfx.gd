class_name TLSfx
extends Node
## Real recorded sounds (Kenney's CC0 packs, see art/sfx/README.md): coin, chip, stack, cups, thunk,
## press (a deck button), peg (the wheel), bigbell, and layers under clunk (a reel stops: metal) and
## ratchet (the lever). Composed offline (art/sfx/make_sounds.py, FluidSynth): fanfare, bigfanfare,
## distant (other machines in the room) and the room hum (a loop, always on, quiet).
## Everything else is a placeholder, synthesised once per run (the first TLSfx makes them; any
## more, like a host game's cabinets, share them):
## tick, ding, win, jackpot, fart, flush, boom, trombone, honk, crunch, splat, cry, lemon, burp, slide, squirt, plop,
## clunk (a reel stops), ratchet (the lever), coin (credits rolling up), tease (the last reel is about to
## land on something big), bell (the cabinet's win bell).

const RATE := 22050
const FILES := {
	"coin": ["chips-collide-1", "chips-collide-2", "chips-collide-3", "chips-collide-4"],
	"chip": ["chip-lay-1", "chip-lay-2", "chip-lay-3"],
	"stack": ["chips-stack-1", "chips-stack-2", "chips-stack-3"],
	"cups": ["dice-shake-1", "dice-shake-2"],
	"thunk": ["dice-throw-1"],
	"clunk_rec": ["impact_metal_heavy_000", "impact_metal_heavy_001", "impact_metal_medium_001"],
	"lever": ["impact_metal_light_000"],
	"press": ["switch2.wav", "switch7.wav", "switch9.wav"],
	"peg": ["tick_004.wav"],
	"bigbell": ["impact_bell_heavy_000", "impact_bell_heavy_001"],
	"fanfare": ["fanfare"],
	"bigfanfare": ["bigfanfare"],
	"distant": ["distant_1", "distant_2", "distant_3", "distant_4"],
}
## Sounds that always play together: the synthesised thump under the recorded metal, and so on.
const LAYERS := {"clunk": ["clunk_rec"], "ratchet": ["lever"]}
## How loud each sound sits against the rest (dB).
const MIX := {"clunk_rec": -5.0, "press": -8.0, "peg": -4.0, "lever": -6.0, "fanfare": -2.0, "bigfanfare": -1.0, "bigbell": -4.0}

var volume_db := -6.0
static var _synth: Dictionary = {}   ## the synthesised sounds, made by the first TLSfx of the run and shared
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()
var _room: AudioStreamPlayer
var _distant_t := 12.0


func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	if _synth.is_empty():   # (made once per run: every machine shares them; it takes ~0.2 s)
		_streams["tick"] = _make(0.03, func(t: float, _i: int): return _sq(t, 900.0) * _decay(t, 0.03) * 0.3)
		_streams["ding"] = _make(0.25, func(t: float, _i: int): return sin(TAU * 1320.0 * t) * _decay(t, 0.25) * 0.5)
		_streams["win"] = _arp([523.0, 659.0, 784.0], 0.08, 0.4)
		_streams["jackpot"] = _arp([523.0, 659.0, 784.0, 1047.0, 784.0, 1047.0, 1319.0], 0.09, 0.45)
		_streams["fart"] = _fart()
		_streams["flush"] = _noise_sweep(1.1, 3000.0, 200.0, 0.5)
		_streams["boom"] = _noise_sweep(0.9, 900.0, 60.0, 0.9)
		_streams["trombone"] = _trombone()
		_streams["honk"] = _make(0.35, func(t: float, _i: int): return (_sq(t, 330.0) * 0.5 + _sq(t, 336.0) * 0.5) * (1.0 if fmod(t, 0.18) < 0.13 else 0.0) * 0.35)
		_streams["crunch"] = _make(0.25, func(t: float, _i: int): return _rng.randf_range(-1, 1) * (1.0 if fmod(t, 0.06) < 0.03 else 0.2) * _decay(t, 0.25) * 0.5)
		_streams["splat"] = _noise_sweep(0.3, 1200.0, 100.0, 0.7)
		_streams["cry"] = _make(0.8, func(t: float, _i: int): return _saw(t, 600.0 + 120.0 * sin(TAU * 5.0 * t)) * 0.25 * (1.0 - t / 0.8))
		_streams["burp"] = _burp()
		_streams["slide"] = _make(0.7, func(t: float, _i: int): return sin(TAU * (400.0 + 2400.0 * t * (1.4 - t))) * 0.35 * _decay(t, 0.7))
		_streams["clunk"] = _make(0.16, func(t: float, _i: int): return (sin(TAU * 70.0 * t) * 0.8 + _rng.randf_range(-1, 1) * 0.35 * _decay(t, 0.02)) * _decay(t, 0.16))
		_streams["ratchet"] = _make(0.3, func(t: float, _i: int): return _rng.randf_range(-1, 1) * (1.0 if fmod(t, 0.025) < 0.006 else 0.0) * 0.7)
		_streams["coin"] = _make(0.07, func(t: float, _i: int): return (sin(TAU * 2600.0 * t) + sin(TAU * 3900.0 * t) * 0.5) * 0.25 * _decay(t, 0.07))
		_streams["tease"] = _make(1.3, func(t: float, _i: int): return _sq(t, 220.0 + 500.0 * t * t) * 0.18 * (0.6 + 0.4 * sin(TAU * 12.0 * t)))
		_streams["bell"] = _make(1.0, func(t: float, _i: int): return (sin(TAU * 1760.0 * t) * 0.4 + sin(TAU * 2637.0 * t) * 0.25) * (1.0 if fmod(t, 0.1) < 0.07 else 0.3) * _decay(t, 1.0))
		_streams["plop"] = _make(0.18, func(t: float, _i: int): return sin(TAU * (520.0 - 1800.0 * t) * t) * 0.6 * _decay(t, 0.18))
		_streams["squirt"] = _noise_sweep(0.25, 6000.0, 1500.0, 0.5)
		_streams["lemon"] = _make(0.5, func(t: float, _i: int): return _sq(t, 220.0 if t < 0.25 else 165.0) * 0.3 * _decay(fmod(t, 0.25), 0.25))
		_synth = _streams.duplicate()
	else:
		_streams = _synth.duplicate()
	for key in FILES:
		var takes: Array = []
		for f in FILES[key]:
			var st = load("res://prototypes/three_lemons/art/sfx/%s" % (f if "." in f else f + ".ogg"))
			if st != null:
				takes.append(st)
		if not takes.is_empty():
			_streams[key] = takes
	# the room: a quiet hum and air, always on (a seamless loop)
	var room = load("res://prototypes/three_lemons/art/sfx/room.ogg")
	if room != null:
		room.loop = true
		_room = AudioStreamPlayer.new()
		_room.stream = room
		_room.volume_db = volume_db - 24.0
		_room.autoplay = true
		add_child(_room)


## Other machines in the room pay out now and then, far away.
func _process(delta: float) -> void:
	_distant_t -= delta
	if _distant_t <= 0.0:
		_distant_t = _rng.randf_range(9.0, 26.0)
		play("distant", _rng.randf_range(0.85, 1.15), -17.0)


func play(name: String, pitch := 1.0, db := 0.0) -> void:
	for extra in LAYERS.get(name, []):
		play(extra, pitch, db)
	if not _streams.has(name):
		return
	for p in _players:
		if not p.playing:
			var st = _streams[name]
			p.stream = st.pick_random() if st is Array else st
			p.pitch_scale = pitch * randf_range(0.97, 1.03)
			p.volume_db = volume_db + db + MIX.get(name, 0.0)
			p.play()
			return


# --- synthesis helpers ---

func _make(seconds: float, f: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: float = clampf(f.call(float(i) / RATE, i), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


func _sq(t: float, hz: float) -> float:
	return 1.0 if fmod(t * hz, 1.0) < 0.5 else -1.0


func _saw(t: float, hz: float) -> float:
	return fmod(t * hz, 1.0) * 2.0 - 1.0


func _decay(t: float, length: float) -> float:
	return clampf(1.0 - t / length, 0.0, 1.0)


func _arp(notes: Array, step: float, tail: float) -> AudioStreamWAV:
	var total := notes.size() * step + tail
	return _make(total, func(t: float, _i: int):
		var k := mini(int(t / step), notes.size() - 1)
		var local := t - k * step
		return (_sq(t, notes[k]) * 0.25 + sin(TAU * notes[k] * 2.0 * t) * 0.15) * _decay(local, step + (tail if k == notes.size() - 1 else 0.0)))


## A wet, wobbly low buzz: a sawtooth whose pitch drifts and stutters, through a crude low-pass.
func _fart() -> AudioStreamWAV:
	var st := [0.0, 0.0]  # phase, low-pass (an Array: lambdas capture locals by value)
	var len := 0.9
	return _make(len, func(t: float, _i: int):
		var hz := 95.0 - 40.0 * (t / len) + 18.0 * sin(TAU * 7.0 * t) + _rng.randf_range(-12.0, 12.0)
		st[0] = fmod(st[0] + hz / RATE, 1.0)
		var raw: float = (st[0] * 2.0 - 1.0) + _rng.randf_range(-0.35, 0.35)
		st[1] += (raw - st[1]) * 0.18
		var lp: float = st[1]
		var flutter := 0.6 + 0.4 * sin(TAU * 23.0 * t)
		return lp * flutter * clampf(t * 30.0, 0.0, 1.0) * _decay(t, len) * 1.6)


## A long, low, gurgly belch.
func _burp() -> AudioStreamWAV:
	var st := [0.0, 0.0]
	var len := 0.7
	return _make(len, func(t: float, _i: int):
		var hz := 70.0 + 25.0 * sin(TAU * 3.0 * t) + _rng.randf_range(-8.0, 8.0)
		st[0] = fmod(st[0] + hz / RATE, 1.0)
		var raw: float = (1.0 if st[0] < 0.3 else -0.4) + _rng.randf_range(-0.5, 0.5)
		st[1] += (raw - st[1]) * 0.12
		var lp: float = st[1]
		return lp * clampf(t * 20.0, 0.0, 1.0) * _decay(t, len) * 1.4 * (0.7 + 0.3 * sin(TAU * 31.0 * t)))


func _noise_sweep(len: float, from_hz: float, to_hz: float, amp: float) -> AudioStreamWAV:
	var st := [0.0]
	return _make(len, func(t: float, _i: int):
		var cutoff := lerpf(from_hz, to_hz, t / len)
		var a := clampf(TAU * cutoff / RATE, 0.0, 1.0)
		st[0] += (_rng.randf_range(-1, 1) - st[0]) * a
		return st[0] * amp * 2.0 * _decay(t, len))


## The sad trombone: four descending notes, the last one wobbling.
func _trombone() -> AudioStreamWAV:
	var notes := [294.0, 277.0, 262.0, 247.0]
	var lens := [0.3, 0.3, 0.3, 0.9]
	var total := 1.8
	return _make(total, func(t: float, _i: int):
		var start := 0.0
		for k in 4:
			if t < start + lens[k] or k == 3:
				var local := t - start
				var hz: float = notes[k] * (1.0 + (0.03 * sin(TAU * 6.0 * local) if k == 3 else 0.0))
				var env := clampf(local * 20.0, 0.0, 1.0) * clampf((lens[k] - local) * 8.0, 0.0, 1.0)
				return (_saw(t, hz) * 0.25 + _sq(t, hz * 0.5) * 0.1) * env
			start += lens[k]
		return 0.0)
