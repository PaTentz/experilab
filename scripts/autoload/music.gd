extends Node
## Autoload "Music": the game's music. One track plays wherever you are (VERTIGO, a boss's
## arena); it lives above the scenes, so it carries across them and only does what this says:
##   - you appear somewhere (the game starts, a door, a restart): the track starts from the
##     beginning and fades in;
##   - you leave (any scene change: a door, a restart, the menu): it fades out;
##   - you die: it fades out; you're back (a respawn, or a friend gets you up): it fades in again.
##   - you play an arcade machine: it dips under the machine (hushed), and comes back after.
## A fight lost stays quiet until you appear somewhere new. Tuned in the Lab's "Music" section;
## the pause menu's music slider and sound box scale / silence it (Settings).
## Later: a track per place (`track`), set by whoever builds that place.

const WORLD_THEME := preload("res://assets/music/world_theme.wav")

@export var enabled := true                               ## music on (off: silent, everything else the same)
@export_range(0.0, 1.5, 0.01) var volume := 0.15          ## how loud the music is next to the game's sounds. more: it carries the mood; less: it stays in the background
@export_range(0.1, 10.0, 0.1) var fade_in := 2.5          ## seconds the music takes to come up when you appear or get back up. more: a slow swell; less: it's simply there
@export_range(0.05, 5.0, 0.05) var fade_out := 1.0        ## seconds it takes to die away when you die or leave. more: a long tail; less: it cuts out
@export_range(0.0, 1.0, 0.05) var hushed_volume := 0.2   ## how loud the music stays while you play an arcade machine (its own sounds take over). 0: silent; 1: no dip

var lab_section := "Music"   ## its section in the Lab (F1)
var lab_tab := "Sound"       ## the Lab tab that section sits in

var track: AudioStream = WORLD_THEME   ## what plays (a place may set its own; it starts at the next arrival)

var level := 0.0          ## the fade right now (0 silent .. 1 full)
var want := 0.0           ## where the fade is headed
var _restart := false     ## once silent: start the track over and fade in (a new arrival)
var _back := false        ## once silent: fade in again, same place in the track (back up after a death)
var hush := 0.0           ## the dip right now (0 none .. 1 full); hushed() sets where it goes
var _hush_want := 0.0
var _bound: Node          ## the player being followed (a new one = you appeared somewhere)
var _last_us := 0
var player: AudioStreamPlayer
var _calm: AudioStream     ## the place's track while a fight's own one plays (fight())
var _zone_base: AudioStream   ## the place's own track while a music zone's plays (zone())
var zone_level := 1.0          ## a music zone's loudness right now (1 normal .. 0 silent)
var _zone_want := 1.0


func _init() -> void:
	add_to_group(LabKnobs.GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (fades go on in the pause menu and while loading)
	_looped(track)
	player = AudioStreamPlayer.new()
	player.name = "Track"
	add_child(player)
	Transition.started.connect(leave)
	_last_us = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_us) / 1e6, 0.25)   # real time: slow-mo and pause don't stretch a fade (a loading freeze doesn't jump it)
	_last_us = now
	_bind()
	step(dt)


## Move the fades on by dt seconds (tests call this directly).
func step(dt: float) -> void:
	var rate := 1.0 / maxf(fade_in if want > level else fade_out, 0.01)
	level = move_toward(level, want, dt * rate)
	hush = move_toward(hush, _hush_want, dt * 2.0)   # (half a second either way)
	zone_level = move_toward(zone_level, _zone_want, dt)   # (a second either way)
	if level <= 0.0:
		if _restart:
			_restart = false
			_back = false
			player.stream = _looped(track)
			player.play()
			want = 1.0
		elif _back:
			_back = false
			want = 1.0
	player.volume_db = linear_to_db(maxf(gain(), 0.0001))


## How loud it plays right now (0..), everything counted: the fade, the Lab (its volume has the pause menu's music setting on top).
func gain() -> float:
	if not enabled or not Sfx.enabled:
		return 0.0
	return level * volume * lerpf(1.0, hushed_volume, hush) * zone_level


## Something else wants the room (an arcade machine you play): the music dips, and comes back
## when it's done.
func hushed(on: bool) -> void:
	_hush_want = 1.0 if on else 0.0


## You appeared somewhere: the track from the top, fading in (after the old one has faded out).
func arrive() -> void:
	_restart = true
	want = 0.0


## A fight's own music (a boss, a phase of it): the track fades out, this one fades in from
## the top. fight_over() brings the place's track back.
func fight(s: AudioStream) -> void:
	if s == null or s == track:
		return
	if _calm == null:
		_calm = track
	track = s
	_restart = true
	want = 0.0


## The fight is over: back to the place's track (fading over).
func fight_over() -> void:
	if _calm == null:
		return
	track = _calm
	_calm = null
	_restart = true
	want = 0.0


## A music zone (docs/zones.md): its own track (null: the place's), and how loud (1 normal, 0
## silent: a quiet zone, fight music too). zone(null) gives the place's track back. A fight's own
## track still plays over the zone's (the zone's comes back after it).
func zone(s: AudioStream, loud := 1.0) -> void:
	_zone_want = clampf(loud, 0.0, 1.0)
	if s != null:
		if _zone_base == null:
			_zone_base = _calm if _calm != null else track
		_set_place_track(s)
	elif _zone_base != null:
		var places_own := _zone_base
		_zone_base = null
		_set_place_track(places_own)


func _set_place_track(s: AudioStream) -> void:
	if _calm != null:   # (a fight's music is playing: this is what comes back after it)
		_calm = s
		return
	if track == s:
		return
	track = s
	_restart = true
	want = 0.0


## You're leaving (a scene change): fade out.
func leave() -> void:
	if _calm != null:   # (a fight's track doesn't follow you out)
		track = _calm
		_calm = null
	if _zone_base != null:   # (nor a music zone's)
		track = _zone_base
		_zone_base = null
	_zone_want = 1.0
	_restart = false
	_back = false
	want = 0.0


## You died: fade out.
func died() -> void:
	_back = false
	want = 0.0


## You're back up: fade in again once it has faded out (so a death is always heard as a dip).
func back() -> void:
	if not _restart:
		_back = true


func _bind() -> void:
	if is_instance_valid(_bound):
		return
	var p := Players.local()
	if p == null:
		return
	_bound = p
	p.died.connect(died)
	p.respawned.connect(back)
	arrive()


## Every track loops, whole, whatever its import settings say: a .wav is set to loop from start to end here, an .ogg or
## .mp3 on a copy of its own (its file may be a sound somewhere else that doesn't loop).
static func _looped(s: AudioStream) -> AudioStream:
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		var looping := s.duplicate() as AudioStream
		looping.set(&"loop", true)
		return looping
	var w := s as AudioStreamWAV
	if w != null and w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	return s

