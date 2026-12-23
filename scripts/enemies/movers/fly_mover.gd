class_name FlyMover
extends Mover
## A fighter that flies (docs/boss_kit.md, "Getting around"): straight at where it wants to be, at its
## `height` above it, no gravity, a slow bob. Flying isn't "in the air" for the fight (rip x2,
## launches): only a hit's throw is, and falling when it's knocked down.

@export var height := 3.0   ## how high above where it heads (you, its spot) it flies, metres. More = out of reach overhead; less = at your face
@export var accel := 14.0   ## how fast it gets up to speed and stops, metres per second per second (less = floatier, drifts past)
@export var arrive := 0.4   ## closer than this (metres) to where it's going counts as there
@export var bob := 0.25     ## how far it bobs up and down as it hovers, metres (0 = dead still)

## Under a floor or a roof its feet stay at least this far below it, metres. More for a tall one, or its head goes into it.
@export var room := 1.4

## Walls, floors and roofs are kept this far from its middle, metres: for a body wider than its hit shape. 0 = it goes as near as it likes.
@export_range(0.0, 20.0, 0.1) var berth := 0.0

## After an attack it comes down and lies on the floor until it's over (your chance). Off = it stays in the air.
@export var falls_after_attack := false

var way := AirPath.Way.new()   ## its way round what's between it and where it's going
var _want := Vector3.ZERO   # how it flies now, without its bob: keep_going keeps to it
var _left := INF            # metres until it has to think again
var _since := 0.0           # seconds it kept going: its path's clock runs on
var _near: PhysicsShapeQueryParameters3D   # its berth: what of the level is in it...
var _feel_in := 0.0         # ...it feels for that again in this many seconds...
var _away := Vector3.ZERO   # ...and which way is away from that, the longer the nearer it is


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	var at := AirPath.over(f, goal, height, room)
	_steer(f, way.next(f, at, delta + _since), speed, delta)
	_since = 0.0


func drive_at(f: Fighter, point: Vector3, speed: float, delta: float) -> void:
	_steer(f, way.next(f, point, delta + _since), speed, delta)
	_since = 0.0


## It only just began to fly (WalkFlyMover): where it was heading the last time is long ago.
func starts_anew() -> void:
	way = AirPath.Way.new()
	_want = Vector3.ZERO
	_left = 0.0


func keep_going(f: Fighter, delta: float) -> bool:
	if _left <= 0.0 or _dropped(f):
		return false
	_left -= f.velocity.length() * delta
	_since += delta
	f.velocity = f.velocity.move_toward(_want + Vector3.UP * _bob_speed(f), accel * delta)
	_keep_off(f, delta)
	return true


## (The Lab) Under a WalkFlyMover it only flies: how it falls is that one's.
func lab_leaves_out() -> Array:
	return ["gravity", "falls_after_attack"] if get_parent() is WalkFlyMover else []


## It hovers where it is (it keeps its height, bobbing).
func hold(f: Fighter, delta: float) -> void:
	if _dropped(f):   # (knocked down: it can't hold itself up)
		super.hold(f, delta)
		return
	_left = 0.0   # (hovering costs next to nothing: it thinks on)
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
	f.velocity.y = move_toward(f.velocity.y, _bob_speed(f), accel * delta)
	_keep_off(f, delta)


func _steer(f: Fighter, at: Vector3, speed: float, delta: float) -> void:
	var to := at - f.global_position
	var want := to.normalized() * speed if to.length() > arrive else Vector3.ZERO
	_want = want
	_left = to.length() - arrive if want != Vector3.ZERO else INF
	want.y += _bob_speed(f)
	f.velocity = f.velocity.move_toward(want, accel * delta)
	_keep_off(f, delta)


func _bob_speed(f: Fighter) -> float:
	if bob <= 0.0:
		return 0.0
	var t := Time.get_ticks_msec() / 1000.0 + float(f.get_instance_id() % 997) * 0.1   # (each its own beat)
	return cos(t * 2.0) * bob * 2.0   # (the speed of a bob of `bob` metres, a cycle every ~3 s)


# Away from whatever of the level is nearer to its middle than its berth, the harder the nearer.
func _keep_off(f: Fighter, delta: float) -> void:
	if berth <= 0.0 or _dropped(f):
		return
	_feel_in -= delta
	if _feel_in <= 0.0:   # (the query: ten times a second is plenty)
		_feel_in = 0.1
		_away = Vector3.ZERO
		if _near == null:
			_near = PhysicsShapeQueryParameters3D.new()
			_near.shape = SphereShape3D.new()
			_near.collision_mask = Layers.SOLID
			_near.exclude = [f.get_rid()]
		(_near.shape as SphereShape3D).radius = berth
		var c := f.get_hit_capsule()
		var mid := ((c[0] as Vector3) + (c[1] as Vector3)) * 0.5
		_near.transform = Transform3D(Basis(), mid)
		var touching := f.get_world_3d().direct_space_state.collide_shape(_near, 8)
		for i in range(0, touching.size() - 1, 2):   # (pairs: on its berth, on the level; the nearer one is the level's)
			var off := mid - (touching[i] if touching[i].distance_squared_to(mid) < touching[i + 1].distance_squared_to(mid) else touching[i + 1])
			var d := off.length()
			if d > 0.01 and d < berth:
				_away += off / d * (berth - d)
	if _away != Vector3.ZERO:
		f.velocity += _away.limit_length(berth) * accel * 0.5 * delta
		var into := f.velocity.dot(_away.normalized())
		if into < 0.0:   # (no further in)
			f.velocity -= _away.normalized() * into * minf(_away.length(), 1.0)


func fall(f: Fighter, delta: float) -> void:
	if _dropped(f):   # (else it flies: no gravity, no floating in water)
		super.fall(f, delta)


## Knocked down: it falls like anything else until it gets up.
func _dropped(f: Fighter) -> bool:
	return f.is_down() or (falls_after_attack and spent(f))


func flies_at() -> float:
	return height


func picks_up() -> float:
	return accel


func airborne(f: Fighter) -> bool:
	return _dropped(f) and not f.is_on_floor()


func distance(f: Fighter, to: Vector3) -> float:
	return f.global_position.distance_to(to)   # (straight through the air: you below it are as far as you really are)
