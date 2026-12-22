class_name FighterPush
extends RefCounted
## What moves a fighter besides its own legs (Fighter.push): your hits push it, pull it and throw it up, a cord drags it off or reels it in,
## it slides on after a leap. A push rides on top of its own movement and fades (Fighter.shove_fade). The heavier it is the less your hits
## move it, and the heavy ones (Fighter.too_heavy) not at all.

const PULL_STOP := 1.5       ## a pull brings it to you and stops this far (metres) in front of you, never past
const LEAVES_FLOOR := 0.1    ## just thrown up it isn't held down on the floor for this long (seconds)

var f: Fighter
var _shove := Vector3.ZERO   # the flat speed it was given, on top of its own movement
var _up := 0.0               # a hit throws it up this fast as it next moves
var _leaves_floor := 0.0     # seconds since a throw that it still isn't held down
var _tow := Vector3.ZERO     # where a cord pulls it this tick


func _init(of: Fighter) -> void:
	f = of


# ---------------------------------------------------------------- what moves it

## How heavy it is for hits that push, lift or pull: its file's weight times its size.
func heaviness() -> float:
	return f.def.weight * f.size if f.def != null else f.size


## A hit that pushes, lifts or pulls (HitPayload) moves it; `r` says how, or that it's too heavy.
func by_hit(hit: HitInfo, r: HitResult) -> void:
	if hit.push <= 0.0 and hit.lift <= 0.0 and hit.pull <= 0.0:
		return
	var heavy := heaviness()
	if heavy >= Fighter.too_heavy or Fighter.moved_scale <= 0.0:
		r.too_heavy = heavy >= Fighter.too_heavy
		return
	var k := Fighter.moved_scale / maxf(heavy, 0.1)
	var flat := Vector3(hit.from_dir.x, 0.0, hit.from_dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.ZERO
	var pull_v := hit.pull * k
	var puller := hit.by as Node3D
	if pull_v > 0.0 and puller != null and is_instance_valid(puller):   # (it stops PULL_STOP in front of you)
		var gap := Vector2(puller.global_position.x - f.global_position.x, puller.global_position.z - f.global_position.z).length() - PULL_STOP
		pull_v = minf(pull_v, _speed_for(maxf(gap, 0.0)))
	var v := flat * (hit.push * k - pull_v)
	_shove += v
	if hit.lift > 0.0:
		_up = maxf(_up, hit.lift * k)
	r.moved = v + Vector3.UP * hit.lift * k


## Thrown straight up at `v` m/s (launched): it leaves the floor this tick.
func lift(v: float) -> void:
	f.velocity.y = v
	_leaves_floor = LEAVES_FLOOR
	f.thrown_up.emit(v)


## Dragged `metres` along the ground that way, fading to a stop (walls stop it).
func drag(way: Vector3, metres: float) -> void:
	way.y = 0.0
	if way.length() > 0.01 and metres > 0.0:
		_shove = way.normalized() * _speed_for(metres)


## Pulled along at `v` this tick, whatever its own movement (call it every tick it lasts).
func tow(v: Vector3) -> void:
	_tow = v


## It slides off at `v` m/s from now on, fading, whatever pushed it before.
func slide(v: Vector3) -> void:
	_shove = v


## No push or throw is left on it.
func stop() -> void:
	_shove = Vector3.ZERO
	_up = 0.0


# How fast a push has to start to fade out after this many metres.
static func _speed_for(metres: float) -> float:
	return sqrt(2.0 * Fighter.shove_fade * metres)


# ---------------------------------------------------------------- its ticks

## Is anything moving it, or about to?
func moves_it() -> bool:
	return _shove != Vector3.ZERO or _up != 0.0 or _leaves_floor > 0.0


## Was it thrown up a moment ago?
func just_lifted() -> bool:
	return _leaves_floor > 0.0


## The same, and that moment runs out: ask it once a tick.
func leaves_floor(delta: float) -> bool:
	if _leaves_floor <= 0.0:
		return false
	_leaves_floor -= delta
	return true


## A cord has it this tick: it goes that way, whatever it was doing. False: none has.
func follow_cord() -> bool:
	if _tow == Vector3.ZERO:
		return false
	f.velocity = _tow
	_tow = Vector3.ZERO
	stop()
	f.move_and_slide()
	return true


## Its step: its own movement with the push on top, which is taken off again after (its own speed is left as its moves set it).
func step(delta: float) -> void:
	if _up > 0.0:
		f.velocity.y = _up
		f.thrown_up.emit(_up)
		_up = 0.0
	if _shove == Vector3.ZERO:
		f.move_and_slide()
		return
	var own := Vector3(f.velocity.x, 0.0, f.velocity.z)
	f.velocity.x += _shove.x
	f.velocity.z += _shove.z
	f.move_and_slide()
	for i in f.get_slide_collision_count():
		var n := f.get_slide_collision(i).get_normal()
		if absf(n.y) < 0.7:   # (a wall: neither part goes on into it)
			var wall := Vector3(n.x, 0.0, n.z).normalized()
			if _shove.dot(wall) < 0.0:
				_shove = _shove.slide(wall)
			if own.dot(wall) < 0.0:
				own = own.slide(wall)
	f.velocity.x = own.x
	f.velocity.z = own.z
	_shove = _shove.move_toward(Vector3.ZERO, Fighter.shove_fade * delta)
