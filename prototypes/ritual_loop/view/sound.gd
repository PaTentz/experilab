extends Node
## Sounds and music. Every rune family is an instrument, every rune a note of the same scale: your ring plays a riff.
## Files in art/../sound: n_<family>_<note>.ogg, s_<name>.ogg, m_<name>.ogg. There are two
## soundtracks (settings): the slow one is the files with _slow at the end: the same songs, slower. What has none is the same in both. A missing file is silence, never an error.

const DIR := "res://prototypes/ritual_loop/sound/"
const R = preload("res://prototypes/ritual_loop/data/runes.gd")

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _old: AudioStreamPlayer
var _playing := ""
var _cache := {}
var _vol := 1.0
var _mvol := 1.0
var _last := {}
var _fade: Tween
var slow := false                # the slow soundtrack


func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_old = AudioStreamPlayer.new()
	add_child(_music)
	add_child(_old)


func _get_stream(name_: String) -> AudioStream:
	if not _cache.has(name_):
		var path := DIR + name_ + ".ogg"
		_cache[name_] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name_]


## Which soundtrack. What's playing now changes over at once.
func soundtrack(slower: bool) -> void:
	if slower == slow:
		return
	var was := _file("m_" + _playing)
	slow = slower
	if _playing != "" and _file("m_" + _playing) != was:
		var name_ := _playing
		_playing = ""
		music(name_)


func _file(name_: String) -> String:
	return name_ + "_slow" if slow and ResourceLoader.exists(DIR + name_ + "_slow.ogg") else name_


func volume(s: int, m: int) -> void:
	_vol = s / 10.0
	_mvol = m / 10.0
	if _music != null:
		_music.volume_db = linear_to_db(maxf(0.0001, _mvol * _mvol))


func _shoot(name_: String, loud := 1.0, pitch := 1.0) -> void:
	if _vol <= 0.0 or not is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name_, -1000)) < 25:        # the same sound twice at once is only noise
		return
	_last[name_] = now
	var st := _get_stream(name_)
	if st == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = st
	p.volume_db = linear_to_db(maxf(0.0001, _vol * _vol * loud))
	p.pitch_scale = pitch
	p.play()


func play(name_: String) -> void:
	_shoot("s_" + name_, 1.0, randf_range(0.96, 1.04) if name_ in ["hit", "hit_small", "hit_big", "hurt", "clang", "swing"] else 1.0)


## A rune fires: its note. Runes that set each other off climb up.
func rune(r: int, chain: int) -> void:
	if r >= R.CURSE:
		return
	var f := R.fam(r)
	var note := ((r & 63) - 1) % 8
	_shoot("n_%d_%d" % [f, note], 1.15, pow(2.0, mini(chain, 6) * 2.0 / 12.0) if chain > 0 else 1.0)


func music(name_: String) -> void:
	if name_ == _playing:
		return
	_playing = name_
	if not is_inside_tree():
		return
	var t := _old
	_old = _music
	_music = t
	if _fade != null:                # the last change isn't over: or it would fade out the new music too
		_fade.kill()
	_music.stop()
	if _old.playing:
		_fade = create_tween()
		_fade.tween_property(_old, "volume_db", -50.0, 0.7)
		_fade.tween_callback(_old.stop)
	if name_ == "":
		return
	var st := _get_stream(_file("m_" + name_))
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		st.loop = name_ not in ["dead", "dawn"]
	_music.stream = st
	_music.volume_db = linear_to_db(maxf(0.0001, _mvol * _mvol))
	_music.play()
