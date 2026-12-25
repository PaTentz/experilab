class_name MarchMover
extends WalkMover
## They march in step, in a triangle with its point at you (Tenpin; any enemy can have it). One that falls is replaced by one of the row behind it, so it stays a
## triangle; more of them than it holds make another one, fewer a smaller one. Reaching you they go on until you're in the middle of it.
## They only strike on the beat, all of them at once, and that lands as one blow: it does the damage of every one that reaches you, and one parry answers it.

@export_group("The triangle")
## How many rows a triangle has: 4 = ten of them (1, 2, 3 and 4). More = bigger triangles, and fewer of them.
@export_range(1, 8) var rows := 4
## Metres from one to the next. More = a wider triangle with room between them, less = a tight wedge.
@export_range(0.5, 6.0, 0.05) var gap := 1.45
## How fast the triangle turns its point to you, in degrees per second. More = you can't get round it, less = you get at its side.
@export_range(10.0, 720.0, 5.0) var wheels := 110.0
## One that isn't in its place goes up to this many times as fast as they march. More = a gap closes sooner.
@export_range(1.0, 4.0, 0.05) var catches_up := 1.8
## Round you they keep this far from your middle, in metres: none of them comes nearer by itself, not in a corner either. Less = they press up against you.
@export_range(0.0, 5.0, 0.05) var room_for_you := 1.25
## Two triangles of them keep this far from each other, middle to middle, in metres. More = they come from two sides, less = one behind the other, and one slide takes both.
@export_range(0.0, 40.0, 0.5) var two_apart := 7.5
## They hop up onto anything up to this high on their way, in metres. Higher than that they go round.
@export_range(0.0, 1.5, 0.05) var hops_up := 0.6
@export_group("The beat")
## Seconds from one step to the next, the same step for all of them. Less = a hurried march.
@export_range(0.1, 2.0, 0.01) var beat := 0.36
## How much they surge between two steps: 0 = they glide on evenly, 1 = they stop dead with every step. How far they get stays the same.
@export_range(0.0, 1.0, 0.05) var surges := 0.65
## They strike on every how manieth step: 4 = step, step, step, blow. More = more time between their blows.
@export_range(1, 16) var blow_every := 4

const LOOKS := 0.2           # it looks for walls and holes on the way to its place this often (seconds)
const OTHER_FLOOR := 2.0     # you, or the point of their triangle, are this much higher or lower: each finds its own way
const TURNS_ABOUT := 100.0   # you're this far round (degrees): they turn on the spot, and the other end is the point now
const APART := 0.85          # so far from each other they keep, middle to middle (metres; a belly is 0.8 wide): nearer than that they push each other away with every step
const GIVES_WAY := 4.0       # you walk into one: it goes out of your way this fast (metres per second)
const TALL := 2.0            # you're this much higher or lower than one: it isn't in your way (metres)
const SQUEEZED := 0.25       # it stands in you with a wall behind it for this long (seconds): it slips through you, out into the open
const EARLY := 0.62          # a blow may start this much sooner, or later, than its wind-up is long (a share of it): it's hurried or drawn out to fall on the beat
const LATE := 1.35
const NEAR_YOU := 8.0         # whoever strikes on this beat is at most this far from each other (metres)


## One triangle of them.
class Troop:
	extends RefCounted
	var kind := ""                 ## they're all of this kind
	var them: Array[Fighter] = []  ## who stands where: the point first, then row by row
	var way := Vector3.ZERO        ## the way its point points (flat)
	var point := Vector3.ZERO      ## where its point is: the place of the first of them, that goes on whatever he does
	var goes := Vector3.ZERO       ## how fast that goes
	var middle := Vector3.ZERO     ## where the middle of them is
	var late := 0.0                ## how far they are from their places, on average (metres)
	var ticked := -1

	## The place of the one with number `i`, from the point: how far to the side, how far behind (metres).
	func place(i: int, gap_: float) -> Vector2:
		var row := row_of(i)
		@warning_ignore("integer_division")
		var before := row * (row + 1) / 2
		var wide := mini(row + 1, them.size() - before)   # (the last row may be a short one: in the middle)
		return Vector2(i - before - (wide - 1) * 0.5, row * 0.866) * gap_

	static func row_of(i: int) -> int:
		return int((sqrt(8.0 * i + 1.0) - 1.0) * 0.5)

	## Where that is now.
	func spot(i: int, gap_: float) -> Vector3:
		var p := place(i, gap_)
		return point + way.cross(Vector3.UP) * p.x - way * p.y

	## How far its middle is behind its point.
	func depth(gap_: float) -> float:
		var all := 0.0
		for i in them.size():
			all += place(i, gap_).y
		return all / maxi(them.size(), 1)

	## Number `i` is gone: the nearest of the row behind steps up, one of the row behind that takes its place, and so on.
	func close_up(i: int, at: Vector3) -> void:
		while true:
			var row := row_of(i) + 1
			@warning_ignore("integer_division")
			var first := row * (row + 1) / 2
			if first >= them.size():
				them.remove_at(i)
				return
			var best := first
			for k in range(first, mini(first + row + 1, them.size())):
				if them[k].global_position.distance_squared_to(at) < them[best].global_position.distance_squared_to(at):
					best = k
			them[i] = them[best]
			at = them[i].global_position
			i = best

	## Everybody to the place he's nearest to, the front ones first.
	func fall_in(gap_: float) -> void:
		var left := them.duplicate()
		var mid := Vector3.ZERO
		for f in them:
			mid += f.global_position / them.size()
		middle = mid
		point = mid + way * depth(gap_)
		for i in them.size():
			var at := spot(i, gap_)
			var best := 0
			for k in left.size():
				if left[k].global_position.distance_squared_to(at) < left[best].global_position.distance_squared_to(at):
					best = k
			them[i] = left[best]
			left.remove_at(best)


static var _troops: Array[Troop] = []
static var _now := 0.0       # seconds, for the beat all of them keep
static var _now_at := -1

var troop: Troop             ## the triangle it's in (null: none, it isn't fighting)
var _f: Fighter
var _pin: KnockedOver        # what sends it flying when you slide into it (null: nothing does)
var _speed := 0.0            # how fast they march, as it was last told
var _marches := false        # it's on its way to its place (not finding a way of its own)
var _direct := true          # nothing between it and its place
var _look_in := 0.0
var _past := 0.0             # the point of the triangle: how far past you it goes
var _side := 1.0             # it goes round you this way
var _at := Vector3.INF       # where its last step ended
var _squeezed := 0.0         # how long it has stood in you with a wall behind it (seconds); below 0: it slips through you
var _picks_at := -1          # the tick it chose what to do next in


func _ready() -> void:
	_f = get_parent() as Fighter
	_look_in = randf() * LOOKS
	_side = 1.0 if randf() < 0.5 else -1.0
	if _f == null:
		return
	_pin = _f.get_node_or_null("KnockedOver") as KnockedOver
	for o in Fighters.all():   # (they don't bump into each other)
		if o != _f and o.mover is MarchMover:
			_f.add_collision_exception_with(o)
			o.add_collision_exception_with(_f)
	_f.move_started.connect(_on_the_beat)
	_f.struck.connect(_lands_for_all)
	_f.knocked_down.connect(_answered)


func _physics_process(delta: float) -> void:
	if Engine.get_physics_frames() != _now_at:
		_now_at = Engine.get_physics_frames()
		_now += delta
	if _f == null or _f.strings != null:
		return
	if troop == null and _f.target != null and (_f.situation == &"fight" or _f.situation == &"move"):
		_joins()
	if troop != null and troop.ticked != _now_at:
		troop.ticked = _now_at
		_leads(delta)
	_keeps_clear(delta)


func _exit_tree() -> void:
	if troop != null and troop.them.has(_f):
		troop.close_up(troop.them.find(_f), _f.global_position)
	troop = null


## Steps so far, all of them together: a whole number = they just came down.
func steps() -> float:
	return _now / maxf(beat, 0.05)


# ---------------------------------------------------------------- the triangle

func _full() -> int:
	@warning_ignore("integer_division")
	return rows * (rows + 1) / 2


# Into the nearest triangle of its kind that has a place, else it's the point of a new one.
func _joins() -> void:
	var best: Troop = null
	for t: Troop in _troops.duplicate():
		if t.them.is_empty():
			_troops.erase(t)
		elif t.kind == _f.title and t.them.size() < _full() and (best == null or t.middle.distance_squared_to(_f.global_position) < best.middle.distance_squared_to(_f.global_position)):
			best = t
	if best == null:
		best = Troop.new()
		best.kind = _f.title
		best.middle = _f.global_position
		_troops.append(best)
	troop = best
	troop.them.append(_f)
	if troop.way == Vector3.ZERO:
		troop.way = _f.flat_to_target()
	troop.fall_in(gap)


# Once a tick for all of them: who's gone, which way its point points, who's where.
func _leads(delta: float) -> void:
	var t := troop
	for i in range(t.them.size() - 1, -1, -1):
		var o: Variant = t.them[i]
		if not is_instance_valid(o):
			t.them.remove_at(i)
		elif (o as Fighter).health.is_dead or (o as Fighter).situation == &"home":
			((o as Fighter).mover as MarchMover).troop = null
			t.close_up(i, (o as Fighter).global_position)
	if t.them.is_empty():
		_troops.erase(t)
		return
	_two_make_one(t)
	t.middle = Vector3.ZERO
	for o in t.them:
		t.middle += o.global_position / t.them.size()
	var you := t.them[0].target
	if you == null or not is_instance_valid(you):
		return
	var first := t.them[0].mover as MarchMover
	if first.troop != t:   # (just taken in: next tick)
		return
	_moves_the_point(t, delta)
	var to := you.global_position - t.middle
	if not first._direct:   # (round a corner: the way it goes)
		to = t.them[0].velocity
	to.y = 0.0
	if to.length() > (room_for_you + 0.6 if first._direct else 0.5):   # (else you're in the middle of them)
		var round_to := t.way.signed_angle_to(to.normalized(), Vector3.UP)
		if absf(round_to) > deg_to_rad(TURNS_ABOUT):
			t.way = to.normalized()
			t.fall_in(gap)
		else:
			t.way = t.way.rotated(Vector3.UP, clampf(round_to, -deg_to_rad(wheels) * delta, deg_to_rad(wheels) * delta))


# Its point goes on by itself, so that they come round you though the first of them can't: till you're in the middle of them. It waits for those behind.
func _moves_the_point(t: Troop, delta: float) -> void:
	var first := t.them[0].mover as MarchMover
	t.late = 0.0
	for i in t.them.size():
		t.late += minf(_flat(t.them[i].global_position - t.spot(i, gap)), 4.0) / t.them.size()
	if not first._direct or not first._marches:   # (he's finding a way round something: they follow him)
		t.goes = Vector3.ZERO
		t.point = t.them[0].global_position
		return
	var to := first._ends_at() - t.point
	to.y = 0.0
	t.goes = (to * 5.0).limit_length(first._speed * clampf(1.4 - t.late / maxf(gap, 0.1), 0.0, 1.0))
	t.point += t.goes * delta
	t.point.y = t.them[0].global_position.y


# Two that fit in one triangle are one.
func _two_make_one(t: Troop) -> void:
	for o: Troop in _troops:
		if o != t and o.kind == t.kind and not o.them.is_empty() and o.them.size() + t.them.size() <= _full():
			for f in o.them:
				(f.mover as MarchMover).troop = t
			t.them.append_array(o.them)
			o.them.clear()
			t.fall_in(gap)
			return


# ---------------------------------------------------------------- how it goes

func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	_speed = speed
	_marches = troop != null and f.target != null and absf(troop.point.y - f.global_position.y) < OTHER_FLOOR \
			and (f.floors.at == Vector3.INF or absf(f.floors.at.y - f.global_position.y) < OTHER_FLOOR)
	if not _marches:
		super(f, goal, speed, delta)
		_hops_up(f, _want)
		return
	_look_in -= maxf(delta, Fighter.think_gap)
	if _look_in <= 0.0:
		_look_in = LOOKS
		_direct = _way_free(f, _place() if troop.them[0] != f else f.target.global_position)
		if troop.them[0] == f:
			_past = _free_past_you(f)
	if _direct:
		_march(f, delta)
	elif _is_at_you(f):   # (its place is behind a wall: it stays in front of you)
		hold(f, delta)
	else:   # (round what's in the way: the first to you, the others after the first)
		super(f, f.target.global_position if troop.them[0] == f else troop.point, speed, delta)
		_hops_up(f, _want)


func keep_going(f: Fighter, delta: float) -> bool:
	if not _marches or troop == null or not _direct:
		_hops_up(f, _want)
		return super(f, delta)
	_march(f, delta)
	return true


# Its place in the triangle.
func _place() -> Vector3:
	return troop.spot(troop.them.find(_f), gap)


# Where the point of it is going: so far past you that you're in the middle; with another triangle there already, in front of that.
func _ends_at() -> Vector3:
	var t := troop
	var you := _f.target.global_position
	var past := _past
	var aside := Vector3.ZERO
	for o in _troops:
		if o == t or o.kind != t.kind or o.them.is_empty():
			continue
		var near := _flat(o.middle - you)
		if near < _flat(t.middle - you) and near < rows * gap:
			past = -rows * gap * 0.75
		var from := t.middle - o.middle
		from.y = 0.0
		if from.length() < two_apart:
			aside += (from.normalized() if from.length() > 0.1 else t.way.cross(Vector3.UP)) * (two_apart - from.length())
	return you + t.way * past + aside


# One tick of it: to its place, in step, and round you if you're in its way.
func _march(f: Fighter, delta: float) -> void:
	var t := troop
	var to := _beside_you(f, _place()) - f.global_position
	to.y = 0.0
	var surge := 1.0 - surges * cos(steps() * TAU)
	var v := (t.goes + to * 5.0).limit_length(_speed * catches_up)
	v = _past_you(f, v) * surge * Liquid.wade_mult(f.global_position, f)
	f.velocity.x = move_toward(f.velocity.x, v.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, v.z, accel * delta)
	fall(f, delta)
	_hops_up(f, v)


# A low edge in its way: up onto it.
func _hops_up(f: Fighter, way: Vector3) -> void:
	if hops_up <= 0.0 or not f.is_on_wall() or not f.is_on_floor():
		return
	way.y = 0.0
	way = way.normalized() * 0.35
	var at := f.global_transform
	if way == Vector3.ZERO or not f.test_move(at, way) or f.test_move(at, Vector3.UP * hops_up):
		return
	at.origin += Vector3.UP * hops_up
	if f.test_move(at, way):
		return
	at.origin += way
	var lands := KinematicCollision3D.new()
	if f.test_move(at, Vector3.DOWN * hops_up, lands):
		f.global_position = at.origin + lands.get_travel()


# A place too near to you: as far from you as it has to be, on the side it's on itself.
func _beside_you(f: Fighter, place: Vector3) -> Vector3:
	var you := f.target.global_position
	if _flat(place - you) >= room_for_you or absf(f.global_position.y - you.y) > TALL or _you_knock_it():
		return place
	var mine := f.global_position - you
	mine.y = 0.0
	return you + mine.normalized() * room_for_you


# You come sliding: it stays in your way like a pin.
func _you_knock_it() -> bool:
	return _pin != null and _pin.you_come()


func _is_at_you(f: Fighter) -> bool:
	return _flat(f.global_position - f.target.global_position) < room_for_you + 0.3 and absf(f.global_position.y - f.target.global_position.y) < TALL


# Its step is over, put right: by itself it's never nearer to you than Room For You, and whoever stands in another one is pushed out of it.
func _keeps_clear(delta: float) -> void:
	var was := _at
	_at = _f.global_position
	if _f.target == null or _f.flight != null or not _f.is_on_floor() or _f.is_down() or not (_f.situation == &"fight" or _f.situation == &"move"):
		return
	var out := Fighters.push_apart(_f, APART) * minf(delta * 30.0, 0.5)   # (hardly at all while the game is frozen)
	var off := _at - _f.target.global_position
	var near := room_for_you > 0.0 and absf(off.y) < TALL and not _you_knock_it()
	off.y = 0.0
	var far := off.length()
	if near and far < room_for_you + 0.1:
		var way := off / far if far > 0.02 else _f.global_basis.z
		if _squeezed < 0.0:
			_squeezed = minf(_squeezed + delta, 0.0)
			_steps_aside(_to_the_open() * _f.def.walk_speed * catches_up * delta)
			return
		if out.dot(way) < 0.0:   # (the others don't push it into you)
			out = out.slide(way)
		var by_itself := minf(_flat(was - _f.target.global_position) if was != Vector3.INF else far, room_for_you) - far
		out += way * clampf(maxf(by_itself, 0.0) + GIVES_WAY * delta, 0.0, maxf(room_for_you - far, 0.0))
	elif _squeezed < 0.0:
		_squeezed = 0.0
	if out.length() < 0.01:
		return
	var walled := _steps_aside(out)
	_squeezed = _squeezed + delta if walled and near and far < room_for_you * 0.6 else 0.0
	if _squeezed > SQUEEZED:
		_squeezed = -SQUEEZED


# From you to where the rest of them are.
func _to_the_open() -> Vector3:
	var to := (troop.middle if troop != null else _f.home) - _f.target.global_position
	to.y = 0.0
	return to.normalized()


# Over by `way`, along the walls. True: one was in the way.
func _steps_aside(way: Vector3) -> bool:
	var met := _f.move_and_collide(way)
	if met != null:
		_f.move_and_collide(met.get_remainder().slide(met.get_normal()))
	_at = _f.global_position
	return met != null


# `v`, but round you where it would go into you.
func _past_you(f: Fighter, v: Vector3) -> Vector3:
	var off := f.global_position - f.target.global_position
	if absf(off.y) > TALL or room_for_you <= 0.0 or _you_knock_it():
		return v
	off.y = 0.0
	var far := off.length()
	if far > room_for_you + 0.6 or far < 0.01:
		return v
	var out := off / far
	if v.dot(out) < 0.0:
		var by := v.slide(out)
		v = by if by.length() > v.length() * 0.3 else out.cross(Vector3.UP) * _side * v.length() * 0.7
	return v


# Nothing of the level between it and there, and floor on the way.
func _way_free(f: Fighter, at: Vector3) -> bool:
	at.y = f.global_position.y
	var space := f.get_world_3d().direct_space_state
	var from := f.global_position + Vector3.UP * 0.6
	var to := at + Vector3.UP * 0.6
	if LevelRay.blocked(f, space, from, to):
		return false
	var soon := from + (to - from).limit_length(2.0)
	return LevelRay.blocked(f, space, soon, soon + Vector3.DOWN * 2.6)


# How far past you its point can go: till you're in the middle of them, or as far as there's room behind you.
func _free_past_you(f: Fighter) -> float:
	var far := troop.depth(gap)
	var from := f.target.global_position + Vector3.UP * 0.6
	var hit := Combat.level_hit(f.get_world_3d().direct_space_state, from, from + troop.way * (far + 0.5))
	return far if hit.is_empty() else maxf(from.distance_to(hit["position"]) - 0.5, 0.0)


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# ---------------------------------------------------------------- the blow

## (It chooses its next move now.)
func settled(f: Fighter) -> bool:
	_picks_at = Engine.get_physics_frames()
	return super(f)


## It only chooses an attack whose blow can fall on the beat. (One it's told to do, it does: Fighter.force_move.)
func allows(f: Fighter, m: MoveDef) -> bool:
	if not super(f, m):
		return false
	if not m.is_attack() or troop == null or _picks_at != Engine.get_physics_frames() or not Engine.is_in_physics_frame():
		return true
	var left := _next_blow() * beat
	var takes := f.takes(m.id)
	return left > takes * EARLY and left < takes * LATE


# Steps until the next one they strike on.
func _next_blow() -> float:
	return blow_every - fposmod(steps(), blow_every)


func _on_the_beat(id: StringName) -> void:
	if _f.move_by_id(id).is_attack():
		_shapes_on(true)
		if troop != null:
			var left := _next_blow() * beat
			_f.hurry_to(left if left > _f.takes(id) * EARLY else left + blow_every * beat)


# Its blow reached you, the first of this beat: it does what all that reach you do together, and theirs are over. It comes from the one that's most in
# front of you: so your guard meets it when you look at any of them.
func _lands_for_all(hit: HitInfo) -> void:
	if hit.soft:
		return
	var looks := -_f.target.global_basis.z
	var most := -hit.from_dir.dot(looks)
	for o in _strike_with_it():
		for h in o.move.hits:
			var shape := o.hit_shape(h.shape)
			if not shape.players_inside().has(_f.target):
				continue
			hit.amount += h.damage * Fighter.damage_scale
			var way := o.flat_to_target()
			if -way.dot(looks) > most:
				most = -way.dot(looks)
				hit.from_dir = way
				hit.by = o
				hit.at = shape.global_position
			break
		(o.mover as MarchMover)._shapes_on(false)
	hit.posture = hit.amount


# You parried one: that answers all that struck with it, they go down too.
func _answered(time: float) -> void:
	if _f.was_parried:
		for o in _strike_with_it():
			o.knock_down(time)


# The others of its kind that strike on this beat.
func _strike_with_it() -> Array[Fighter]:
	return Fighters.near(_f.global_position, NEAR_YOU).filter(func(o: Fighter) -> bool:
		return o != _f and o.mover is MarchMover and o.title == _f.title and o.move != null and o.move.is_attack() and o.stage != Fighter.Stage.RECOVER)


# Off: its blow doesn't land any more (one of the others landed it).
func _shapes_on(on: bool) -> void:
	for h in _f.move.hits:
		for c in _f.hit_shape(h.shape).get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = not on
