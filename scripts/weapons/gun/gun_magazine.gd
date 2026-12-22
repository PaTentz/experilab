class_name GunMagazine
extends RefCounted
## Reloading: the gun in your hands reloads, with its sweet spot and its jam (the active reload) and its
## sounds step by step; a gun put away empty reloads in its holster (hot swap). The rounds stay with each
## weapon (WeaponInstance.ammo). The Gun has one and asks it every tick; the HUD reads it through the Gun.

const DRY_EVERY_MS := 400   ## out of ammo, the dry click sounds at most this often

var reloading := false      ## the gun in your hands is reloading
var progress := 0.0         ## 0..1 along the reload bar
var dry_ms := -10000        ## when the last dry click was

var _gun: Gun
var _seconds := 1.0         ## how long the reload under way takes in all
var _cue := 0               ## the next reload sound to play (WeaponDef.reload_cues)
var _left_at := -1.0        ## how far the reload was when a switch stopped it (-1: there was none)


func _init(gun: Gun) -> void:
	_gun = gun


## Every tick: the reload in your hands goes on. No magazine now: it's always full.
func tick(delta: float) -> void:
	if not _gun.in_hand():   # (put away, its rounds stay as they are)
		return
	var size := _gun.stats.magazine_size
	if not _gun.has_magazine():
		_gun.ammo = size
		reloading = false
		return
	_gun.ammo = mini(_gun.ammo, size)
	if reloading:
		progress += delta / _seconds
		_play_cues()
		if progress >= 1.0:
			_finish(false)


## Every tick: the guns put away empty go on reloading; one that's done has its magazine full.
func tick_holstered(delta: float) -> void:
	var arsenal := _gun.player.arsenal
	for slot in Weapons.count():
		var w := arsenal.instance(slot)
		if w.bg_reload <= 0.0 or slot == arsenal.weapon:
			continue
		w.bg_reload -= delta
		if w.bg_reload <= 0.0:
			w.bg_reload = 0.0
			w.ammo = _filled(slot)
			_gun.hot_reloaded.emit(slot)


## The reload key: starts a reload, or (during one) is your active-reload attempt.
func press() -> void:
	if not _gun.has_magazine():
		return
	var stats := _gun.stats
	if not reloading:
		start()
	elif stats.active_reload_enabled and not _gun.inst.tried:
		_gun.inst.tried = true
		if progress >= stats.perfect_start and progress <= stats.perfect_start + stats.perfect_width:
			_finish(true)
		else:
			_gun.inst.jammed = true
			_gun.jammed.emit()
			_seconds *= stats.jam_slowdown


func start() -> void:
	if reloading or _gun.switching() or not _gun.has_magazine() or _gun.ammo >= _gun.stats.magazine_size:
		return
	if _gun.player.ammo.rounds(_gun.inst.slot) == 0:   # (no ammo left to reload with)
		_dry()
		return
	reloading = true
	progress = 0.0
	_gun.inst.tried = false
	_gun.inst.jammed = false
	_seconds = maxf(_gun.stats.reload_time, 0.05)
	_gun.reload_started.emit()
	_cue = 0
	_play_cues()


## The reload in your hands ends here, the magazine as it was.
func stop() -> void:
	reloading = false
	progress = 0.0


# ---------------------------------------------------------------- switching weapons

## A switch away started: the reload stops where it is.
func put_away() -> void:
	if reloading:
		_left_at = progress
		stop()


## The switch was called off: the reload carries on.
func kept() -> void:
	if _left_at >= 0.0:
		reloading = true
		progress = _left_at
	_left_at = -1.0


## Your hands changed from slot `old` to slot `now`: the gun you put away empty (or in the middle of its
## reload) reloads in the holster; the one you raise, if that isn't done, carries on in your hands.
func hands_changed(old: int, now: int) -> void:
	stop()
	_reload_in_holster(old)
	var w := _gun.player.arsenal.instance(now)
	if w.bg_reload > 0.0:   # (mid-switch, so set up directly: start refuses while switching)
		reloading = true
		progress = 1.0 - w.bg_reload / w.bg_total
		w.bg_reload = 0.0
		_seconds = maxf(w.stats.reload_time, 0.05) * (w.stats.jam_slowdown if w.jammed else 1.0)
		_gun.reload_started.emit()
	_cue = 0   # (the steps you already heard don't play again)
	while _cue < w.def.reload_cues.size() and progress > w.def.reload_cues[_cue]:
		_cue += 1


func _reload_in_holster(slot: int) -> void:
	var from := _left_at
	_left_at = -1.0
	var w := _gun.player.arsenal.instance(slot)
	if not _gun.hot_swap or w.stats == null or not w.stats.magazine_enabled or not w.def.costs_magazine():
		return
	if w.ammo >= w.stats.magazine_size or (w.ammo > 0 and from < 0.0) or _gun.player.ammo.rounds(slot) == 0:
		return
	if from < 0.0:   # (a reload from its start: your try is still to come, an old jam is over)
		w.tried = false
		w.jammed = false
	w.bg_total = maxf(w.stats.reload_time * _gun.hot_swap_time_mult, 0.05)
	w.bg_reload = w.bg_total * (1.0 - maxf(from, 0.0))


## Every magazine full, no reload going on anywhere.
func refill_all() -> void:
	for slot in Weapons.count():
		var w := _gun.player.arsenal.instance(slot)
		if w.stats != null:
			w.ammo = w.stats.magazine_size
		w.bg_reload = 0.0
	stop()


# ---------------------------------------------------------------- inside

func _finish(perfect: bool) -> void:
	var sounds := _gun.def().reload_sounds
	if _cue < sounds.size():   # (cut short by a perfect one: its closing sound still plays)
		_gun.reload_cue.emit(sounds[sounds.size() - 1])
	stop()
	_gun.ammo = _filled(_gun.inst.slot)
	if perfect:
		_gun.perfect_buff = _gun.stats.perfect_buff_time
		_gun.player.camera.punch_fov(3.0)
		Fx.shake(0.15)
	_gun.reloaded.emit(perfect)


## That slot's magazine after a reload: full, or as full as the ammo left allows (Ammo).
func _filled(slot: int) -> int:
	var w := _gun.player.arsenal.instance(slot)
	return w.ammo + _gun.player.ammo.take(slot, maxi(w.stats.magazine_size - w.ammo, 0))


## The reload's sounds whose moment has come (each gun's own, WeaponDef.reload_cues).
func _play_cues() -> void:
	var d := _gun.def()
	var n := mini(d.reload_sounds.size(), d.reload_cues.size())
	while _cue < n and progress >= d.reload_cues[_cue]:
		_gun.reload_cue.emit(d.reload_sounds[_cue])
		_cue += 1


## Out of ammo: a dry click, and the recordings hear it.
func _dry() -> void:
	if Time.get_ticks_msec() - dry_ms < DRY_EVERY_MS:
		return
	dry_ms = Time.get_ticks_msec()
	Sfx.play("dry_click", _gun.global_position)
	_gun.player.ammo.ran_dry.emit(_gun.inst.slot)
