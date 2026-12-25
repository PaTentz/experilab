class_name WalkMover
extends Mover
## A fighter that walks (docs/boss_kit.md, "Getting around"). It goes round walls and cover on the level's
## navmesh when there is one (NavPath), straight at the goal otherwise.

@export var accel := 30.0   ## how fast it gets up to speed and stops, metres per second per second (less = heavier, slidier)
@export var arrive := 0.3   ## closer than this (metres) to where it's going counts as there

const PUSHES := 0.15   # it gets nowhere with something in its way for this long: it's stuck (seconds)

var nav := NavPath.new()
var _layers_set := false
var _want := Vector3.ZERO   # (how it goes now: drive and hold say it, keep_going keeps to it)
var _left := INF            # (metres until it has to think again: a corner, or where it was going)
var _since := 0.0           # (seconds it kept going: its path's clock runs on)
var _pushes := 0.0          # (seconds it has been getting nowhere)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if not _layers_set:
		_layers_set = true
		_set_layers(f)
	var goes := f.get_real_velocity()
	_pushes = _pushes + delta + _since if nav.detour and f.is_on_wall() and Vector2(goes.x, goes.z).length() < speed * 0.25 else 0.0
	if _pushes > PUSHES:
		_pushes = 0.0
		nav.stuck()
	var step := nav.next(f, goal, delta + _since)
	_since = 0.0
	if nav.leap:   # (the way goes over an enemy jump it can't take: it heads straight at the goal instead of waiting at the take-off)
		step = goal
	var to := step - f.global_position
	to.y = 0.0
	speed *= Liquid.wade_mult(f.global_position, f)   # (wading: slower)
	var want := _off_walls(f, to.normalized() * speed if to.length() > arrive else Vector3.ZERO)
	_want = want
	_left = to.length() - (nav.passes_at() if nav.detour else arrive) if want != Vector3.ZERO else INF
	f.velocity.x = move_toward(f.velocity.x, want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, accel * delta)
	fall(f, delta)


# How it goes instead of `want`, with a wall there (TallMover).
func _off_walls(_who: Fighter, want: Vector3) -> Vector3:
	return want


func walks() -> bool:
	return true


func picks_up() -> float:
	return accel


func keep_going(f: Fighter, delta: float) -> bool:
	if _left <= 0.0:
		return false
	_left -= Vector2(f.velocity.x, f.velocity.z).length() * delta
	_since += delta
	f.velocity.x = move_toward(f.velocity.x, _want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, _want.z, accel * delta)
	fall(f, delta)
	return true


func hold(f: Fighter, delta: float) -> void:
	_want = Vector3.ZERO
	_left = INF
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
	fall(f, delta)


# Lava (or another liquid you stand on) listed in its data's unaffected_by: its paths go
# across it (LevelNav.layers_for). Checked on its first step (its level is there by then).
func _set_layers(f: Fighter) -> void:
	if not f.def.unaffected_by.is_empty():
		nav.layers = LevelNav.layers_for(f)
