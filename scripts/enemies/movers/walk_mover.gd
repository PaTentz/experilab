class_name WalkMover
extends Mover
## A fighter that walks (docs/boss_kit.md, "Getting around"). It goes round walls and cover on the level's
## navmesh when there is one (NavPath), straight at the goal otherwise.

@export var accel := 30.0   ## how fast it gets up to speed and stops, metres per second per second (less = heavier, slidier)
@export var arrive := 0.3   ## closer than this (metres) to where it's going counts as there

const PUSHES := 0.15   # it gets nowhere with something in its way for this long, too high to step up onto: it's stuck (seconds)

var nav := NavPath.new()
var _layers_set := false
var _want := Vector3.ZERO   # (how it goes now: drive and hold say it, keep_going keeps to it)
var _left := INF            # (metres until it has to think again: a corner, or where it was going)
var _since := 0.0           # (seconds it kept going: its path's clock runs on)
var _pushes := 0.0          # (seconds it has been getting nowhere)
var _had := 0.0             # (how fast it went before it ran into that)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if not _layers_set:
		_layers_set = true
		_set_layers(f)
	var step := nav.next(f, goal, delta + _since)
	if _stuck_at(f, step - f.global_position, speed, delta + _since):
		if _by_the_level(f, step - f.global_position):
			nav.stuck(f, step - f.global_position)
		elif nav.detour:
			nav.stuck()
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


# Something in its way holds it up: up onto it in its stride, if it's low (the side of a ramp's low end). True: it isn't, and it has been getting nowhere for a while.
func _stuck_at(f: Fighter, way: Vector3, speed: float, delta: float) -> bool:
	var goes := Vector2(f.get_real_velocity().x, f.get_real_velocity().z).length()
	if not f.is_on_wall() or goes > speed * 0.25:
		_pushes = 0.0
		_had = _had if f.is_on_wall() else goes
		return false
	if _pushes == 0.0 and FighterFloors.step_up(f, way):
		var on := Vector3(way.x, 0.0, way.z).normalized() * minf(_had, speed)
		f.velocity.x = on.x
		f.velocity.z = on.z
		return false
	_pushes += delta
	if _pushes <= PUSHES:
		return false
	_pushes = 0.0
	_had = 0.0
	return true


# One that goes in jerks, never quite straight, ran into a wall: does it stand right where it has to go (`to`), not beside its way?
func _ran_into(f: Fighter, to: Vector3) -> void:
	var on := (to - f.global_position) * Vector3(1, 0, 1) if to != Vector3.INF else Vector3.ZERO
	if on.normalized().dot(f.get_wall_normal()) < -0.5 and _by_the_level(f, on):
		nav.stuck(f, on)


# What's in its way is a piece of the level, not you or one of the others (they go on by themselves).
static func _by_the_level(f: Fighter, way: Vector3) -> bool:
	for i in f.get_slide_collision_count():
		var hit := f.get_slide_collision(i)
		for k in hit.get_collision_count():
			if not hit.get_collider(k) is CharacterBody3D and hit.get_normal(k).y < 0.7 and hit.get_normal(k).dot(way.normalized()) < -0.3:
				return true
	return false


# How it goes instead of `want`, with a wall there (TallMover).
func _off_walls(_who: Fighter, want: Vector3) -> Vector3:
	return want


func walks() -> bool:
	return true


func picks_up() -> float:
	return accel


func keep_going(f: Fighter, delta: float) -> bool:
	if _left <= 0.0 or (_pushes == 0.0 and f.is_on_wall() and Vector2(f.get_real_velocity().x, f.get_real_velocity().z).length() < _want.length() * 0.25):   # (it just ran into something: up onto it, or round it, at once)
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
