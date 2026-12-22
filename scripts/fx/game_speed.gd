class_name GameSpeed
extends Node
## How fast the game runs right now, and the only thing that sets it (Engine.time_scale): hit freezes, slow motion, the
## slow motion a move holds, the weapon wheel's and F3's. They multiply; a freeze goes on top of all of them. Asked for
## through Fx (Fx.hitstop, slowmo, hold_slow...); its settings are Fx's too (the Lab's section FX).

signal thawed   ## a hit freeze just ended

var key_slow := false          ## F3's slow motion is on

var _clock := 0.0
var _frozen := false
var _frozen_until := 0.0
var _slowmo := 1.0             ## a kill's or a dodge's slow motion, easing back to 1
var _slowmo_tween: Tween
var _held := 1.0               ## a move's own, on for as long as the move wants it
var _held_until := 0.0
var _wheel := 1.0              ## the weapon wheel's: apart, so it never cuts another slow motion short


func _process(_delta: float) -> void:
	if Fx.frame_clock:
		_clock += 1.0 / 60.0
	if _frozen and now() >= _frozen_until:
		_frozen = false
		apply()
		thawed.emit()
	if _held < 1.0 and now() >= _held_until:
		end_hold()


func _input(event: InputEvent) -> void:
	if Fx.slowmo_key and event.is_action_pressed("slowmo"):   # (F3: the project's input map)
		key_slow = not key_slow
		apply()
		Telemetry.log_event("slowmo", {"on": key_slow})
		get_viewport().set_input_as_handled()


## The clock freezes and slow motion run on, in seconds: real time in the game (slow motion mustn't slow its own end); in
## tests a 60th of a second per frame, so a freeze lasts the same frames however fast the machine runs them.
func now() -> float:
	return _clock if Fx.frame_clock else Time.get_ticks_usec() / 1000000.0


## Sets the game to the speed everything together asks for (a freeze sets its own: it's done when that ends).
func apply() -> void:
	if not _frozen:
		Engine.time_scale = _speed()


## Freezes (almost) everything for a split second. Overlapping calls extend it. `time_scale` below 0: the Lab's.
func freeze(seconds: float, time_scale: float) -> void:
	seconds *= Fx.hitstop_duration_scale
	if not Fx.hitstop_enabled or seconds <= 0.0:
		return
	_frozen_until = maxf(_frozen_until, now() + seconds)
	_frozen = true
	Engine.time_scale = (Fx.hitstop_time_scale if time_scale < 0.0 else time_scale) * _speed()


## Real seconds the freeze on now still lasts (0: none).
func freeze_left() -> float:
	return maxf(_frozen_until - now(), 0.0) if _frozen else 0.0


## Drops to `scale`, holds, then eases back to full speed (`time` in real seconds). A deeper one still running wins
## over a lighter one.
func slowmo(scale: float, time: float) -> void:
	if _slowmo_tween != null and _slowmo_tween.is_running():
		if _slowmo < scale:
			return
		_slowmo_tween.kill()
	_set_slowmo(scale)
	_slowmo_tween = create_tween().set_ignore_time_scale(true)
	_slowmo_tween.tween_interval(time * 0.35)
	_slowmo_tween.tween_method(_set_slowmo, scale, 1.0, time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _set_slowmo(scale: float) -> void:
	_slowmo = scale
	apply()


## `scale` until end_hold(), at most `most` real seconds. Next to slowmo() the slower one counts.
func hold(scale: float, most: float) -> void:
	_held = clampf(scale, 0.02, 1.0)
	_held_until = now() + most
	apply()


## Back to full speed at once (nothing held: nothing happens).
func end_hold() -> void:
	if _held < 1.0:
		_held = 1.0
		apply()


## The speed a move holds the game at (1: none does).
func held() -> float:
	return _held


## The weapon wheel's slow-down (1 = none).
func set_wheel(scale: float) -> void:
	_wheel = clampf(scale, 0.05, 1.0)
	apply()


## No freeze and no slow motion any more (a restart); F3 and the Lab's game speed stay.
func clear() -> void:
	_frozen = false
	_frozen_until = 0.0
	if _slowmo_tween != null:
		_slowmo_tween.kill()
	_slowmo = 1.0
	_held = 1.0
	_wheel = 1.0
	apply()
	thawed.emit()


func _speed() -> float:
	return Fx.world_time_scale * minf(_slowmo, _held) * _wheel * (Fx.slowmo_key_speed if key_slow else 1.0)
