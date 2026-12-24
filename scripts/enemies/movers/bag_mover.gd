class_name BagMover
extends WalkMover
## How a bag of air gets around (Windbag): it hops over the floor, hangs in the air for a moment and comes down soft, and drags on the floor before the next hop.
## With a hole in it (let_go) it screams off through the room like a balloon you let go of: wild turns, off walls, floor and ceiling, slower as it empties. Then
## it falls and lies there.

signal bumped(at: Vector3, normal: Vector3)   ## flying, it ran into something
signal slapped()                              ## it fell down after it flew

@export_group("Hopping")
## Seconds one hop takes, up, down and the drag on the floor after it. More = slower, floatier hops.
@export_range(0.2, 3.0, 0.05) var hop_time := 0.95
## How high a hop goes, metres. More = it bounces, less = it slides over the floor.
@export_range(0.0, 4.0, 0.05) var hop_height := 0.8
## How much it slows down while it drags on the floor between two hops: 0.6 = to four tenths. More = it lurches; its speed over a whole hop stays the same.
@export_range(0.0, 0.9, 0.05) var drags := 0.6
@export_group("Let go")
## Seconds it flies about at most. More = a longer show, and longer until you can hit it on the floor.
@export_range(0.2, 10.0, 0.1) var flies_for := 3.2
## Metres it flies at most, all its turns counted.
@export_range(5.0, 300.0, 1.0) var flies_far := 75.0
## How fast it shoots off, metres per second.
@export_range(5.0, 80.0, 0.5) var starts_at := 34.0
## How fast it still is when its air runs out, metres per second.
@export_range(1.0, 60.0, 0.5) var ends_at := 14.0
## How hard it turns as it flies, degrees per second. More = tight loops, less = long lines from wall to wall.
@export_range(0.0, 1200.0, 10.0) var turns := 330.0
## Further than this from where you popped it, it curves back, metres. Less = it stays where you see it.
@export_range(5.0, 100.0, 1.0) var stays_near := 20.0
## Seconds it lies there open, counted from when it hits the floor. More = more time to cut it.
@export_range(0.2, 10.0, 0.1) var lies_for := 3.0
@export_group("Nails sent back")
## The most nails take off him when you send them back, his own or another Windbag's, all that come in one go together, as a share of his full health: 0.5 =
## half of it. More = a guard near him hurts him more; 1 = one guard can kill him.
@export_range(0.0, 1.0, 0.05) var own_nails_most := 0.5

enum Is { HOPPING, FLYING, FALLING, LYING }

const ON_FLOOR := 0.30      ## this share of a hop it's on the floor
const ONE_GO := 1.5         ## no nail for this long (seconds), and the next ones count anew
const STANDS_AT := 0.15     ## it stands still in the middle of that

var state := Is.HOPPING
var air := 0.0              ## (flying) how much of its air is left, 1 to 0
var way := Vector3.UP       ## (flying) where it goes
var _hop := STANDS_AT       # how far through a hop it is, 0 to 1
var _for := 0.0             # (flying) seconds, and metres so far
var _far := 0.0
var _from := Vector3.ZERO
var _axis := Vector3.UP     # (flying) it turns round this, this hard, for this long
var _hard := 1.0
var _turn_in := 0.0
var _bump_ago := 9.0        # (flying) seconds since it last ran into something
var _up_there := false      # (online, a friend's) in their game it's off the floor now
var _breath := 0            # his breath (Fighter.swing) as nails last came back at him...
var _nails_took := 0.0      # ...what they took off him so far...
var _nails_ago := 9.0       # ...and how long ago the last one was, seconds


# Online, one a friend's game runs: it hops and flies as they say (shows), and works out the rest of that here.
func _physics_process(delta: float) -> void:
	_nails_ago += delta
	var f := get_parent() as Fighter
	if f == null or f.strings == null or f.health.is_dead:
		return
	match state:
		Is.HOPPING:
			if off_floor():
				_hop += delta / hop_time * (1.0 if _up_there else 2.0)
				if _hop >= 1.0:
					_hop = 0.0
		Is.FLYING:
			_for += delta
			_far += f.velocity.length() * delta
			air = clampf(1.0 - maxf(_for / flies_for, _far / flies_far), 0.0, 1.0)
			if f.velocity.length() > 1.0:
				var goes := f.velocity.normalized()
				if goes.dot(way) < 0.5 and _for > 0.1:
					bumped.emit(f.global_position, (goes - way).normalized())
				way = goes


## (Online, for the friends' games: FighterStrings) What it does, and whether a hop has it off the floor.
func tells() -> Array:
	return [state, state == Is.HOPPING and off_floor()]


func shows(what: Array) -> void:
	if not NetLink.fits(what, [TYPE_INT, TYPE_BOOL]):
		return
	var was := state
	state = clampi(what[0], 0, Is.LYING) as Is
	if state == Is.FLYING and was != Is.FLYING:
		air = 1.0
		way = Vector3.UP
		_for = 0.0
		_far = 0.0
	elif state == Is.LYING and was != Is.LYING:
		slapped.emit()
	_up_there = what[1]
	if _up_there and not off_floor():
		_hop = ON_FLOOR + 0.01


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	_stands_up(f)
	var share := 1.0 / (1.0 - ON_FLOOR * drags)
	super(f, goal, speed * share * (1.0 if off_floor() else 1.0 - drags), delta)
	_hops_on(delta, true)


func keep_going(f: Fighter, delta: float) -> bool:
	if not super(f, delta):
		return false
	_hops_on(delta, true)
	return true


func hold(f: Fighter, delta: float) -> void:
	_stands_up(f)
	match state:
		Is.FLYING:
			_fly(f, delta)
			return
		Is.FALLING:
			if f.is_on_floor():
				state = Is.LYING
				f.open_no_longer_than(lies_for)
				slapped.emit()
	_hops_on(delta, false)
	super(f, delta)


## A hole in it: off it goes, that way.
func let_go(f: Fighter, toward: Vector3) -> void:
	state = Is.FLYING
	air = 1.0
	way = toward.normalized()
	_for = 0.0
	_far = 0.0
	_from = f.global_position
	_hop = STANDS_AT
	_turn_in = 0.16   # (the first moment it goes straight, away from your hit)
	_hard = 0.0
	_bump_ago = 9.0


## How high over the floor its hop has it now, metres.
func height() -> float:
	return hop_height * pow(sin(PI * (_hop - ON_FLOOR) / (1.0 - ON_FLOOR)), 0.8) if off_floor() else 0.0


## Is it in the air, in a hop?
func off_floor() -> bool:
	return _hop > ON_FLOOR


## One guard near him sends dozens of nails back at once: together they do no more than own_nails_most. Any other shot lands as on anyone.
func lets_hit(f: Fighter, hit: HitInfo) -> bool:
	if hit.kind != &"parry" or not _is_a_nail(f, hit.at):
		return true
	if _breath != f.swing or _nails_ago > ONE_GO:
		_breath = f.swing
		_nails_took = 0.0
	_nails_ago = 0.0
	var counts := maxf(f.conditions.damage_taken_mult() * (f.def.open_damage if f.is_open() else 1.0), 0.01)   # (this many times its damage comes off him)
	hit.amount = clampf((f.health.max_health * own_nails_most - _nails_took) / counts, 0.0, hit.amount)
	_nails_took += hit.amount * counts
	return hit.amount > 0.01


# Is it a nail, sent back, that lands there: his, or another one's like him? (The hit doesn't say whose shot it is, but that nail is on its way through
# there this very tick.)
func _is_a_nail(f: Fighter, at: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("shots"):
		var s := n as Shot
		if s == null or not s.is_parried or s.ended or not is_instance_valid(s.shooter):
			continue
		if s.shooter != f and not (s.shooter is Fighter and s.shooter.mover is BagMover):
			continue
		var to := s.global_position + s.velocity * get_physics_process_delta_time()
		if Geometry3D.get_closest_point_to_segment(at, s.global_position, to).distance_to(at) < s.radius:
			return true
	return false


func can_rest(f: Fighter) -> bool:
	return state == Is.HOPPING and super(f)


# (up again: it hops as before)
func _stands_up(f: Fighter) -> void:
	if state != Is.HOPPING and not f.is_down():
		state = Is.HOPPING
		air = 0.0


func _hops_on(delta: float, moves: bool) -> void:
	if not moves and _hop <= ON_FLOOR:
		_hop = move_toward(_hop, STANDS_AT, delta)
		return
	_hop += delta / hop_time * (1.0 if moves else 1.7)   # (told to stand still: down with it)
	if _hop >= 1.0:
		_hop = _hop - 1.0 if moves else 0.0


func _fly(f: Fighter, delta: float) -> void:
	_for += delta
	_far += f.velocity.length() * delta
	air = 1.0 - maxf(_for / flies_for, _far / flies_far)
	if air <= 0.0:
		air = 0.0
		state = Is.FALLING
		f.velocity *= 0.3
		return
	for i in f.get_slide_collision_count():
		var hit := f.get_slide_collision(i)
		var n := hit.get_normal()
		if way.dot(n) < 0.0:
			bumped.emit(hit.get_position(), n)
			var on := way.slide(n)
			if _bump_ago < 0.35 and on.length() > 0.05:   # (no room here: on along it, so a corridor doesn't hold it)
				way = (on.normalized() + n * 0.1).normalized()
				_turn_in = 0.35
			else:
				way = way.bounce(n).slerp(n, 0.2).normalized()
				_turn_in = randf_range(0.08, 0.2)   # (a moment straight on, away from it)
			_hard = 0.0
			_bump_ago = 0.0
	_bump_ago += delta
	_turn_in -= delta
	if _turn_in <= 0.0:
		_turn_in = randf_range(0.18, 0.6)
		_hard = randf_range(0.45, 1.3)
		_axis = way.cross(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))).normalized()
		if _axis.length() < 0.5:
			_axis = Vector3.UP
	way = way.rotated(_axis, deg_to_rad(turns) * _hard * delta)
	var back := _from + Vector3.UP * 5.0 - f.global_position
	if back.length() > stays_near and way.dot(back.normalized()) < 0.95:
		way = way.slerp(back.normalized(), 1.0 - exp(-5.0 * delta)).normalized()
	f.velocity = way * lerpf(ends_at, starts_at, air)
