class_name RopePull
extends RefCounted
## What the rope does to your speed while your hook holds: it pulls you to the hook point, or you swing on it (S held); a dash
## bursts along the swing; letting go at the sweet spot slingshots you. Grapple runs it in your step and lets go when it says
## so. Its settings are the Grapple's (Lab: Movement > Grapple hook).

var length := 0.0   ## how long the rope is now (metres): the pull shortens it, a swing keeps it
var on_for := 0.0   ## seconds on this rope
var _hook: Grapple
var _player: Player
var _swung := 0.0   ## seconds swung on this rope
var _stuck_for := 0.0   ## pulled, but no nearer for this long
var _nearest := INF   ## the least way left so far on this pull (what "no nearer" is measured by)


func _init(hook: Grapple) -> void:
	_hook = hook
	_player = hook.player


## The hook just caught: a new rope, as long as you are from the hook point.
func start() -> void:
	length = (_hook.anchor - _hook.body_point()).length()
	on_for = 0.0
	_swung = 0.0
	_stuck_for = 0.0
	_nearest = INF


## One step on the rope, instead of normal movement: sets your velocity. Says why it's over (arrived / timeout / stuck),
## "" = it holds on.
func step(delta: float, wish: Vector3) -> StringName:
	on_for += delta
	var towed := _hook.towing()
	var reeling := _hook.is_reeling()
	var swinging := _hook.swinging()
	var to := _hook.anchor - _hook.body_point()
	var dist := to.length()
	if reeling and (dist < _hook.release_distance if towed else _arrived()):   # (a tow you trail on doesn't end because it swung close)
		_arrive()
		return &"arrived"
	if swinging:
		_swung += delta
		_stuck_for = 0.0   # (after a swing the pull starts over)
		_nearest = INF
		if _hook.swing_timeout and _swung > _hook.max_swing_time:
			return &"timeout"
	if reeling and not towed and _stuck(delta):
		return &"stuck"
	var v := _player.velocity
	var dir := to / maxf(dist, 0.001)
	v.y -= _player.gravity * (_hook.gravity_scale if reeling else _hook.swing_gravity) * delta
	if _hook.swing_mode and not towed:   # (S is the swing's key here, not a push backwards)
		var back := Vector3(_player.global_basis.z.x, 0.0, _player.global_basis.z.z).normalized()
		wish -= back * maxf(wish.dot(back), 0.0)
	v += wish * (_hook.pull_steer if reeling else _hook.swing_steer) * delta
	# The rope only shortens: no moving away from the anchor past its length (= swing).
	if dist >= length:
		var away := -v.dot(dir)
		if away > 0.0:
			v += dir * away
	if reeling:   # pulling shortens the rope; swinging keeps its length (slack is fine)
		var had := v.length()
		var way := _goal() - _hook.body_point()
		v = (v + way.normalized() * _hook.pull_accel * delta).limit_length(maxf(_hook.max_speed, had))   # (what you came with is yours: the pull only never takes you past Max Pull Speed)
		v = _turned(v, way, delta)
		length = minf(length, dist)
	_player.velocity = v
	return &""


## Where the pull takes your middle: the hook point, standing height over it on a floor or a top.
## A ledge top you are still below: first up past its rim, a little off the wall.
func _goal() -> Vector3:
	if _below_rim():
		return _hook.anchor + _hook.rim_out * (_hook.ledge_in + 0.6) + Vector3.UP * 1.3
	return _hook.anchor + Vector3.UP if _hook.normal.y > 0.7 else _hook.anchor


func _below_rim() -> bool:
	return _hook.rim_out != Vector3.ZERO and _hook.body_point().y < _hook.anchor.y + 1.0


## Your speed turned toward the hook point, none of it lost: hardly at all from far (you come in on a
## curve), hard up close, so coming in fast from the side never flies past it and round it.
func _turned(v: Vector3, way: Vector3, delta: float) -> Vector3:
	var speed := v.length()
	var off := v.angle_to(way)
	if speed < 0.1 or off < 0.001 or off > PI - 0.01:
		return v
	return v.rotated(v.cross(way).normalized(), minf(off, 2.0 * speed / maxf(way.length(), 0.5) * delta))


## Are you there? Near enough to the hook point, over the rim of a ledge you came up to, up
## against an enemy (or a friend you zip to), or touching what you hooked.
func _arrived() -> bool:
	if _hook.stops_beside():
		# Pressed against them counts too (hooked its head from below...).
		return _hook.anchor.distance_to(_hook.body_point()) < _hook.enemy_release_distance or Combat.surface_distance(_hook.target, _player.camera.global_position) < 1.2
	if _below_rim():
		return false
	return _goal().distance_to(_hook.body_point()) < _hook.release_distance or (_hook.release_on_touch and _touching_anchor())


## You bumped into something right at the hook point (last step's contacts).
func _touching_anchor() -> bool:
	for i in _player.get_slide_collision_count():
		var c := _player.get_slide_collision(i)
		for j in c.get_collision_count():
			if c.get_position(j).distance_to(_hook.anchor) < 1.0:
				return true
	return false


## Pulled, but no nearer for stuck_time: something is in the way.
func _stuck(delta: float) -> bool:
	var left := _goal().distance_to(_hook.body_point())
	if left < _nearest - 0.1:
		_nearest = left
		_stuck_for = 0.0
		return false
	_stuck_for += delta
	return _hook.stuck_time > 0.0 and _stuck_for > _hook.stuck_time


## Your speed as you get there. Beside an enemy or a friend: braked, so you stop in punch range. Anywhere else you keep
## arrive_keep of it: over a ledge's rim it goes on across the top, and at a wall, wherever on it you hooked, you pop up so you clear
## an edge instead of sticking (the user keeps it so, 2026-12-23).
func _arrive() -> void:
	var v := _player.velocity
	if _hook.stops_beside():
		v *= _hook.enemy_arrive_keep
	else:
		if _hook.rim_out != Vector3.ZERO:   # came up over a rim: onto the ledge, not on up past it
			var on := Vector3(v.x, 0.0, v.z)
			on = on.normalized() if on.length() > 1.0 and on.normalized().dot(-_hook.rim_out) > 0.3 else -_hook.rim_out
			v = on * v.length()
		v *= _hook.arrive_keep
		if _hook.rim_out != Vector3.ZERO or (_hook.anchor.y > _hook.body_point().y - 0.3 and _hook.normal.y > -0.5):   # a wall or a top, not a ceiling
			v.y = maxf(v.y, _hook.ledge_pop)
	_player.velocity = v


## Dash on the rope: a burst along the swing, toward where you look (the rope stays on).
func dash() -> void:
	var dir := (_hook.anchor - _hook.body_point()).normalized()
	var fwd := -_player.camera.global_transform.basis.z
	var t := fwd - dir * fwd.dot(dir)
	if t.length() < 0.2:   # looking straight along the rope: keep going the way you swing
		t = _player.velocity - dir * _player.velocity.dot(dir)
	if t.length_squared() < 0.0001:
		t = fwd
	t = t.normalized()
	var v := _player.velocity
	var before := v.length()
	v += t * (maxf(v.dot(t), 0.0) + _hook.rope_dash_speed - v.dot(t))
	_player.velocity = v.limit_length(maxf(_hook.max_speed * 1.5, before))


## How close letting go right now is to the sweet spot, 0..1: the bottom of a swing (below the
## hook, moving across the rope), or the end of a zip (rushing at the hook, nearly there).
## Needs speed; not on an enemy. On a tow: how built-up the release is.
func sweet_quality() -> float:
	if _hook.state != Grapple.HOOKED or _hook.hauling():
		return 0.0
	if _hook.towing():
		return _hook.tow_quality()
	if not _hook.slingshot or _hook.pulled_to_enemy():
		return 0.0
	var v := _player.velocity
	var speed := v.length()
	var to := _hook.anchor - _hook.body_point()
	var dist := to.length()
	if speed < 5.0 or dist < 0.01:
		return 0.0
	var dir := to / dist
	var along := v.dot(dir) / speed   # 1 = straight at the hook, 0 = across the rope
	var bottom := clampf((dir.y - 0.3) / 0.5, 0.0, 1.0) * clampf(1.0 - absf(along) / 0.6, 0.0, 1.0)
	var zip_end := clampf((along - 0.6) / 0.35, 0.0, 1.0) * clampf((8.0 - dist) / 4.0, 0.0, 1.0)
	return maxf(bottom, zip_end) * smoothstep(5.0, 10.0, speed)


func sweet_spot() -> bool:
	return sweet_quality() >= 0.5


## Letting go at this quality (sweet_quality) speeds you up and lifts you; says how much speed it added. A tow sends you off
## faster than what towed you.
func slingshot(quality: float) -> float:
	var v := _player.velocity
	var frac := _hook.friend_tow_boost if _hook.towing() else _hook.slingshot_boost
	var boost := v.length() * frac * quality
	v += v.normalized() * boost
	v.y += _hook.slingshot_up * quality
	_player.velocity = v.limit_length(maxf(_hook.max_speed * 1.5, _player.velocity.length()))
	return boost
