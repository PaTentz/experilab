extends Node
## Sounds and music. Every rune family is an instrument, every rune a note of the same scale: your ring plays a riff.
## Files in art/../sound: n_<family>_<note>.ogg, s_<name>.ogg, m_<name>.ogg. A missing file is silence, never an error.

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
	if _old.playing:
		var tw := create_tween()
		tw.tween_property(_old, "volume_db", -50.0, 0.7)
		tw.tween_callback(_old.stop)
	if name_ == "":
		return
	var st := _get_stream("m_" + name_)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		st.loop = name_ not in ["dead", "dawn"]
	_music.stream = st
	_music.volume_db = linear_to_db(maxf(0.0001, _mvol * _mvol))
	_music.play()
