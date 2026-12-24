class_name TapewormMover
extends Mover
## It goes exactly the way you went, a few seconds later: your jumps, your dashes and the walls you ran along too (Tapeworm). Far from your way it
## flies to where it begins. The longer it's after you the closer it comes, till it bites you as you run; then it falls back. You stand still and it's
## there at once: it stops just before you, where it bites. Several of them after you: one goes exactly your way, the others beside it, and they stop round you.

## How many seconds behind you it is at first, and after each bite. Less = you have hardly any time to turn round and cross it; more = you can stand still for longer.
@export_range(0.5, 10.0, 0.1) var behind := 2.5
## Each second it's after you it comes this much closer, in seconds, till it bites you as you run. More = you have to turn round and cut it sooner; 0 = never:
## as long as you run it doesn't get you.
@export_range(0.0, 2.0, 0.01) var creeps_up := 0.25
## It lost time (you parried it, you cut it): how much faster than you it goes to be that close behind you again, metres per second. More = it's
## there sooner; 0 = it stays further behind until you slow down.
@export_range(0.0, 60.0, 1.0) var gains_on_you := 12.0
## How fast it flies to where your way begins, while it isn't on it yet, metres per second. More = it's after you sooner.
@export_range(5.0, 80.0, 1.0) var joins_at := 32.0
## How quickly it gets up to that speed, and stops, metres per second per second. Less = it floats, more = it darts.
@export_range(5.0, 200.0, 1.0) var picks_up_by := 45.0
## It comes no nearer to you than this, metres: it bites from there. Less = its head is in your face, more = its bite has to reach further.
@export_range(1.0, 8.0, 0.1) var stops_at := 2.7
## Several of them are after you: they fly this far beside each other, metres, and hang that far apart round you when you stop. (Less, where walls
## leave no room, or where that many don't fit round you.) More = they come at you from all sides, less = they're one knot, 0 = all of them on the very same line.
@export_range(0.0, 5.0, 0.1) var apart := 2.4
## You're this much further off from one moment to the next (a teleport, a new start), metres: your way begins anew there, and it flies over to it.
@export_range(3.0, 60.0, 1.0) var lost_at := 8.0

var on_your_way := false     ## it's on your path now
var speed := 0.0             ## how fast it goes, metres per second (along your path)
var late := 2.5              ## how many seconds behind you it is by now (it creeps up)
var lane := 0                ## its place among those after you: 0 = right on your way, 1 and 2 = beside that to the right and the left, 3 and 4 = beside those...

const REMEMBERS := 1200      # places of yours it knows, one each tick (20 seconds)
const THERE := 0.6           # this near to a place it flies to, it's there (metres)
const NO_WAY := 1.2          # it came no nearer for this long, or isn't there after twice as long (seconds): it goes through the walls
const SHARP := 5.0           # going through walls it speeds up and turns this many times as quickly: else it would swing out through the outer wall or the floor
const LOOKS_ROUND := 15      # it looks this often whether a place nearer to your way is free (ticks)
const WIDE := 0.9            # its middle stays this far from walls (metres; from roofs: TapewormRig.tall)
const SOON := [-0.1, 0.0, 0.2]   # it looks for walls and roofs beside where it was, is and will be then (seconds)
const LOW := 0.4             # it looks for walls this high over the floor (metres): a step up counts as one
const SWINGS := 7.0          # how quickly it gets to its place beside your way, and round a corner of it (more = quicker)

var _f: Fighter
var _rig: TapewormRig
var _at := PackedVector3Array()     # where your feet were, one after the other, round and round...
var _far := PackedFloat32Array()    # ...how far you had come there, metres...
var _when := PackedFloat32Array()   # ...and when, seconds
var _first := 0              # the oldest one it still knows, and how many there were in all
var _count := 0
var _clock := 0.0
var _own := 0                # the place it's just past itself...
var _come := 0.0             # ...and how far along your path it is, metres
var _due := 0.0              # how far it should be by now...
var _goes := 0.0             # ...and how fast that goes on: as fast as you were there
var _nearest := INF          # how near it has come to where it flies, and for how long no nearer
var _no_nearer := 0.0
var _joining := 0.0          # how long it has been on its way there
var _through := false        # it found no way: straight there, through walls
var _after := 0              # who it's after (their instance id; 0: nobody): among those after the same one it has its lane
var _many := 1               # how many are after them, itself too
var _lacks := 0.0            # how much it lacks room at its side: 0 = not at all, 1 = there's none, so it goes over the others
var _heads := INF            # which way your path goes where it is, seen from above, radians (INF: not known yet)
var _beside := Vector3.ZERO  # so far from your path it is
var _way := AirPath.Way.new()


func _ready() -> void:
	_f = get_parent() as Fighter
	_rig = _f.get_node_or_null("Body/Rig") as TapewormRig
	_at.resize(REMEMBERS)
	_far.resize(REMEMBERS)
	_when.resize(REMEMBERS)
	late = behind
	_f.move_ended.connect(func(_id: StringName) -> void: late = behind)   # (it bit: it falls back)


# It remembers where you are, every tick.
func _physics_process(delta: float) -> void:
	if _f.strings != null or _f.situation == &"idle" or _f.situation == &"dead" or _f.target == null or not is_instance_valid(_f.target):
		_after = 0
		if _count > 0:
			_forget()
		return
	if _after != _f.target.get_instance_id() or _count % LOOKS_ROUND == 0:
		_find_lane()
	_clock += delta
	if _f.is_down():
		late = behind
	elif on_your_way and _f.move == null:
		late = maxf(minf(late, behind) - creeps_up * delta, 0.0)
	var you := _f.target.global_position
	var step := 0.0 if _count == 0 else you.distance_to(_at[(_count - 1) % REMEMBERS])
	if step > lost_at:
		_forget()
		step = 0.0
	var i := _count % REMEMBERS
	_at[i] = you
	_far[i] = 0.0 if _count == 0 else _far[(_count - 1) % REMEMBERS] + step
	_when[i] = _clock
	_count += 1
	_first = maxi(_first, _count - REMEMBERS)
	_look_back(delta)
	if on_your_way and _own < _first:   # (held somewhere for so long that it forgot the way from there)
		on_your_way = false


func _forget() -> void:
	_first = 0
	_count = 0
	_own = 0
	_come = 0.0
	_due = 0.0
	_goes = 0.0
	_heads = INF
	_begin_again()
	on_your_way = false
	late = behind


func _begin_again() -> void:
	_nearest = INF
	_no_nearer = 0.0
	_joining = 0.0
	_through = false


# A lane none of the others after you has: a new one gets the first, and when one of them is dead the next one moves in. And how many there are.
func _find_lane() -> void:
	if _after != _f.target.get_instance_id():
		_after = _f.target.get_instance_id()
		lane = 0
		while _in_lane(lane) != null:
			lane += 1
	elif lane > 0 and _in_lane(maxi(lane - 2, 0)) == null:   # (the one beside it, on its own side)
		lane = maxi(lane - 2, 0)
	_many = _others().size() + 1


# The others after you.
func _others() -> Array[TapewormMover]:
	var out: Array[TapewormMover] = []
	for o in Fighters.all():
		var m := o.mover as TapewormMover
		if m != null and m != self and m._after == _after and not o.health.is_dead:
			out.append(m)
	return out


# The other one after you that has this lane (null: it's free).
func _in_lane(n: int) -> TapewormMover:
	for m in _others():
		if m.lane == n:
			return m
	return null


# How far it should be along your path now: where you were `late` seconds ago, but never nearer to you than it stops. (And how fast that goes on.)
func _look_back(delta: float) -> void:
	var i := maxi(_first, _count - 1 - int(late * Engine.physics_ticks_per_second))
	while i > _first and _when[i % REMEMBERS] > _clock - late:
		i -= 1
	var due := minf(_far[i % REMEMBERS], _far[(_count - 1) % REMEMBERS] - stops_at)
	_goes = maxf(due - _due, 0.0) / maxf(delta, 0.001)
	_due = due


# Which of the places it knows comes just before the one that far along your path.
func _find(far: float) -> int:
	var i := clampi(_own, _first, _count - 1)
	while i > _first and _far[i % REMEMBERS] > far:
		i -= 1
	while i + 1 < _count and _far[(i + 1) % REMEMBERS] <= far:
		i += 1
	return i


# The place that far along your path. (Further than you came: where you are.)
func _place(far: float) -> Vector3:
	far = maxf(far, _far[_first % REMEMBERS])
	var i := _find(far)
	if i + 1 >= _count:
		return _at[(_count - 1) % REMEMBERS]
	var a := i % REMEMBERS
	var b := (i + 1) % REMEMBERS
	return _at[a].lerp(_at[b], clampf(inverse_lerp(_far[a], _far[b], far), 0.0, 1.0))


# It gets to its place beside your path (`at`: where it is on it). Far behind you they fly side by side; the nearer to you, the more they're round you.
func _go_aside(f: Fighter, at: Vector3, delta: float) -> void:
	var on := _place(_come + stops_at) - at   # (to where you were that much further on: to you, once it has caught up)
	_heads_for(on, delta)
	var want := Vector3.ZERO
	_lacks = 0.0
	if lane > 0 and apart > 0.0 and not is_inf(_heads):
		@warning_ignore("integer_division")
		var nth := (lane + 1) / 2
		var ahead := Vector3(-sin(_heads), 0.0, -cos(_heads))
		var side := ahead.cross(Vector3.UP) * (1.0 if lane % 2 == 1 else -1.0)
		var near := 1.0 - smoothstep(stops_at * 1.5, stops_at * 4.0, _far[(_count - 1) % REMEMBERS] - _come)
		if near < 1.0:
			want = _beside_your_way(f, side, apart * nth)
		if near > 0.0:
			want = want.lerp(on + _round_you(f, at + on, ahead, side, nth, clampf(on.y / stops_at, -1.0, 1.0)), near)
	_beside = _beside.lerp(want, 1.0 - exp(-SWINGS * delta))


# So far beside your way. A wall there: as far as there's room, and over the others instead, each of them at a height of its own.
func _beside_your_way(f: Fighter, side: Vector3, out: float) -> Vector3:
	var room := out
	for when: float in SOON:
		room = minf(room, _room(f, _place(_come + speed * when), side, out))
	if room >= out:
		return side * out
	_lacks = sqrt(1.0 - pow(room / out, 2.0))
	var over := _over_each_other()
	var most := apart * over.y   # (so high the last of them would be)
	for when: float in SOON:
		most = minf(most, _room_over(f, _place(_come + speed * when) + side * room, most))
	return side * room + Vector3.UP * most / over.y * over.x * _lacks


# Those who lack room at their side: which of them it is (x: 1 = the first), and how many they are (y).
func _over_each_other() -> Vector2:
	var out := Vector2.ONE
	for m in _others():
		out += Vector2(m._lacks if m.lane < lane else 0.0, m._lacks)
	return out


# Its place round you, from you: all of them are just as far from you, the one on your way right behind you and the others each so much further round, to
# the right and to the left. You came up or down (`climbs`: 1 = straight up): so does their ring. A wall there: it's over you instead.
func _round_you(f: Fighter, you: Vector3, ahead: Vector3, side: Vector3, nth: int, climbs: float) -> Vector3:
	var flat := ahead * sqrt(1.0 - climbs * climbs)
	var back := -flat - Vector3.UP * climbs
	var front := flat + Vector3.UP * climbs if climbs > 0.0 else ahead   # (you came down: it may be level there)
	var turn := minf(2.0 * asin(minf(apart / (2.0 * stops_at), 1.0)), TAU / _many)
	var to := _turned(turn * nth, back, front, side)
	var room := _room(f, you, to, stops_at) / stops_at
	if room < 1.0:
		_lacks = sqrt(1.0 - room * room)
		to = (to * room + _over_you(f, you, ahead, climbs, turn) * _lacks).normalized()
	return to * stops_at


# Which way from you it is if they hang over you, one after the other from the one on your way (behind you; over you if you came straight down) to before you.
# A low roof, or a wall before you: they share what's left; not enough, and you came down: the last of them hang behind you. (All angles from flat behind you, up and over: 0.5 PI = right over you.)
func _over_you(f: Fighter, you: Vector3, ahead: Vector3, climbs: float, turn: float) -> Vector3:
	var starts := -asin(climbs)
	var ends := PI - maxf(-starts, 0.0)
	var front := _at_angle(ends, ahead)
	var on := _room(f, you, front, stops_at)
	var up := stops_at
	for at: Vector3 in [you, you + _at_angle(starts, ahead) * stops_at, you + front * on]:
		up = minf(up, _room_over(f, at, stops_at))
	var rises := maxf(asin(up / stops_at), starts)   # (from there so far up, and before you so far down again)
	var sinks := maxf(ends - acos(on / stops_at) - (PI - rises), 0.0)
	var over := _over_each_other()
	var before := rises - starts + sinks
	if before < turn * over.y and starts > 0.0:
		var back := maxf(starts - acos(_room(f, you, -ahead, stops_at) / stops_at), 0.0)
		var each := minf(turn, (before + back) / over.y)
		var fit := floorf(before / each + 0.01) if each > 0.0 else 0.0   # (so many before you)
		if over.x > fit:
			return _at_angle(starts - each * (over.x - fit), ahead)
		turn = each
	var at_angle := starts + minf(turn, before / over.y if starts <= 0.0 else turn) * over.x
	return _at_angle(at_angle if at_angle < rises + 0.01 else at_angle + PI - 2.0 * rises, ahead)


static func _at_angle(by: float, ahead: Vector3) -> Vector3:
	return Vector3.UP * sin(by) - ahead * cos(by)


# So far round (radians) from behind you to before you, by way of `over`.
func _turned(by: float, back: Vector3, front: Vector3, over: Vector3) -> Vector3:
	return (back if cos(by) > 0.0 else front) * absf(cos(by)) + over * sin(by)


# How far it can go that way from there, `far` at the most, and stay `keeps` away from what's there.
func _room(f: Fighter, from: Vector3, way: Vector3, far: float, keeps := WIDE) -> float:
	from += Vector3.UP * LOW
	var hit := LevelRay.hit(f, f.get_world_3d().direct_space_state, from, from + way * (far + keeps)) if far > 0.0 else {}
	return far if hit.is_empty() else clampf(from.distance_to(hit["position"]) - keeps, 0.0, far)


# The same up, with all of its body under the roof.
func _room_over(f: Fighter, from: Vector3, far: float) -> float:
	return _room(f, from, Vector3.UP, far, _rig.tall() - LOW if _rig != null else WIDE)


# The way it heads turns with this one (flat; none: it stays).
func _heads_for(way: Vector3, delta: float) -> void:
	if Vector2(way.x, way.z).length() > 0.3:
		var to := atan2(-way.x, -way.z)
		_heads = to if is_inf(_heads) else lerp_angle(_heads, to, 1.0 - exp(-SWINGS * delta))


## (Online, for the friends' games: FighterStrings) How long it still is: cut there, it's cut here.
func tells() -> Array:
	return [_rig.segments()] if _rig != null else []


func shows(what: Array) -> void:
	if _rig != null and NetLink.fits(what, [TYPE_INT]) and what[0] < _rig.segments() and not _f.health.is_dead:
		_rig.let_go(what[0], HitInfo.make(0.0, -_f.global_basis.z, ""))


## Wherever it's told to go: it goes your way.
func drive(f: Fighter, _goal: Vector3, _speed: float, delta: float) -> void:
	if _count < 2:
		hold(f, delta)
	elif on_your_way:
		_follow(f, delta)
	else:
		_join(f, delta)


func _follow(f: Fighter, delta: float) -> void:
	f.collision_mask = 0   # (you went through there: so can it)
	var left := maxf(_due - _come, 0.0)
	speed = _goes if left <= _goes * delta * 1.05 else maxf(_goes, 1.0) + minf(left * 2.0, gains_on_you)
	speed *= f.pace()
	if f.move != null:   # (biting: you can dash away from it)
		speed = minf(speed, joins_at)
	_go_aside(f, _place(_come), delta)
	_go_on(f, minf(speed * delta, left), delta)


# That much further along your path, as far beside it as it is.
func _go_on(f: Fighter, far: float, delta: float) -> void:
	_come += far
	_own = _find(_come)
	f.velocity = (_place(_come) + _beside - f.global_position) / maxf(delta, 0.001)


# To where your path begins, or to where it should be on it by now if that's further on. You never moved: to you.
func _join(f: Fighter, delta: float) -> void:
	var you := f.target.global_position
	var begins := _far[_first % REMEMBERS]
	var there_is := _far[(_count - 1) % REMEMBERS] - begins > stops_at
	var goal := you + (f.global_position - you).limit_length(stops_at)
	var first := _in_lane(0) if lane > 0 and not there_is else null
	_come = maxf(_due, begins)
	_own = _find(_come)
	if there_is:
		goal = _place(_come)
	elif first != null and not is_inf(first._heads):   # (round you, beside the one that goes straight at you)
		_heads = first._heads
		goal = you + Vector3(sin(_heads), 0.0, cos(_heads)) * stops_at
	_go_aside(f, goal, delta)
	goal += _beside
	var off := f.global_position.distance_to(goal)
	if there_is and off < maxf(THERE, speed * delta):
		on_your_way = true
		_begin_again()
		_go_on(f, 0.0, delta)
		return
	_no_nearer += delta
	_joining += delta
	if off < 1.0 and not there_is:   # (else it goes on till it's there: something may be in its way for just the last bit)
		_begin_again()
	elif off < _nearest - 0.5:
		_nearest = off
		_no_nearer = 0.0
	_through = _through or _no_nearer > NO_WAY or _joining > NO_WAY * 2.0
	f.collision_mask = 0 if _through else Layers.SOLID
	var to := (goal if _through else _way.next(f, goal, delta)) - f.global_position
	var fast := minf(joins_at * f.pace(), (_goes if there_is else 0.0) + sqrt(2.0 * picks_up_by * maxf(off - 0.2, 0.0)))   # (the place it flies to goes on as you did)
	f.velocity = f.velocity.move_toward(to.normalized() * fast if off > 0.25 else Vector3.ZERO, picks_up_by * (SHARP if _through else 1.0) * delta)
	speed = f.velocity.length()


## It works out where you were every tick, whatever else it thinks about.
func keep_going(f: Fighter, delta: float) -> bool:
	drive(f, Vector3.ZERO, 0.0, delta)
	return true


## It stops, still on your path and as far beside it as it is now, and hangs there: it never falls.
func hold(f: Fighter, delta: float) -> void:
	speed = move_toward(speed, 0.0, picks_up_by * 1.5 * delta)
	if on_your_way and _count > 1:
		_go_on(f, minf(speed * delta, maxf(_far[(_count - 1) % REMEMBERS] - stops_at - _come, 0.0)), delta)
		return
	f.velocity = f.velocity.move_toward(Vector3.ZERO, picks_up_by * 1.5 * delta)


func fall(_who: Fighter, _delta: float) -> void:
	pass


func placed(f: Fighter) -> void:
	_forget()
	speed = 0.0
	f.collision_mask = Layers.SOLID
	if _rig != null:
		_rig.coil_up()


func picks_up() -> float:
	return picks_up_by


func airborne(_who: Fighter) -> bool:
	return false


func distance(f: Fighter, to: Vector3) -> float:
	return f.global_position.distance_to(to)


## (The Lab) It never falls.
func lab_leaves_out() -> Array:
	return ["gravity"]
