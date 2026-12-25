class_name HeartthrobMover
extends WalkMover
## How a Heartthrob gets around: they run in small packs, in circles round you, just far enough off to throw. You run off: they run along with you. They never come
## close by themselves; turn on one and it only runs its circle on, so you have it. Something in the way: round it, and if their circle doesn't go on behind it (you
## stand by a wall, up on a ledge) the whole pack turns round. You on another floor, or out of its sight: it comes to you (WalkMover).
## Between two throws it needs a full heart again (HeartthrobRig), and never too many of their hearts are out at once.

@export_group("Its circle")
## The nearest to you it runs its circle, metres.
@export_range(2.0, 60.0, 0.5) var nearest := 9.0
## The furthest from you it runs its circle, metres. Each pack has its own between these two.
@export_range(2.0, 60.0, 0.5) var furthest := 12.0
## So many of them run together, one behind the other. More = one heart sent back gets more of them, 1 = each for itself.
@export_range(1, 20) var pack := 4
## They keep this far from each other in there, metres. Less = one heart sent back gets more of them.
@export_range(0.5, 10.0, 0.1) var gap := 2.1
## One this near to another, of any pack, gets out of its way, metres. More = you always see how many they are; 0 = they run through each other.
@export_range(0.0, 4.0, 0.1) var apart := 1.5
## Now and then a pack turns round: every so many seconds, about.
@export_range(1.0, 60.0, 0.5) var turns_every := 7.0
## On its way to you it hops over something low (a step, the side of a ramp), this high, metres. 0 = it doesn't, and may get caught on it.
@export_range(0.0, 4.0, 0.1) var hops_over := 1.0
@export_group("You run")
## You go faster than this, metres per second: they run along with you.
@export_range(0.5, 20.0, 0.5) var you_run_from := 5.0
## You run at one: it doesn't run away from you, it only goes on round you. This is how straight at it you have to run for that: 1 = exactly at it, 0 = anywhere near.
@export_range(0.0, 1.0, 0.05) var you_come_from := 0.75
@export_group("Its hearts")
## At most this many of all their hearts are out at once, those about to be thrown too, while there are eight of them or fewer. More = more bombs around you.
@export_range(1, 20) var hearts_out := 2
## They throw at least this many seconds apart, while there are eight of them or fewer. More = more time between two of them; 0 = as soon as they can.
@export_range(0.0, 10.0, 0.05) var throws_apart := 1.0
## More than eight of them throw more: this much more for every eight more. 0.5 = with sixteen half as many hearts again are out, half as often again; 0 = a bigger crowd is no
## more dangerous than eight.
@export_range(0.0, 2.0, 0.05) var crowd := 0.5

const EIGHT := 8             # (Its hearts) the numbers are for so many of them
const LOOKS := 0.2           # it looks for what's in its way, and for its pack, this often (seconds)
const SOON := 0.3            # ...this far ahead (seconds)
const OTHER_FLOOR := 1.5     # you stand this much higher or lower: another floor (metres)
const FAR := 1.6             # this many times further off than its circle it only comes to you
const BLIND := 0.5           # it hasn't seen you for this long: it comes looking (seconds)
const LOST := 0.5            # its way hasn't ended with you for this long: it can't get to you (seconds; you run faster than it looks for its way)
const NO_WAY := 3.0          # it can't get to you: it runs its circle where it is, and tries again after this (seconds)
const STUCK := 0.3           # it hardly gets on for this long: it's stuck (seconds)
const ALONE := 1.5           # then it finds its own way for this long (seconds)
const TURNED := 0.6          # a pack that turned round doesn't turn again for this long (seconds)
const NEARER := 0.7          # no way round you at all: it runs in till it's this much of its nearest off, and out again
const AHEAD: Array[float] = [0.6, 1.0, 1.5]   # past what's in its way it goes on in its circle this far round (radians)

static var _last := -100000  # when one of them last began to throw (Engine.get_physics_frames)

var way := 1.0               ## which way round you: 1 or -1. Its pack's: that of the first of them
var _f: Fighter
var _rig: HeartthrobRig
var _boss: HeartthrobMover   # the first of its pack: it says which way round
var _before: Fighter         # the one it runs behind (null: it leads)
var _many := 1               # so many of them are after you
var _lane := 0.5             # its circle: 0 = the nearest, 1 = the furthest
var _to := Vector3.INF       # something in its way: it goes here first (INF: nothing is)
var _shut := false           # its circle goes on neither way: it runs out and in
var _out := 1.0              # ...out (1) or in (-1)
var _turns_in := 0.0
var _turned := 0.0           # its pack turned round so many seconds ago or less
var _then := 0               # when it last thought about where to go (Engine.get_physics_frames)
var _look_in := 0.0
var _unseen := 0.0           # it hasn't seen you for this long
var _lost := 0.0             # its way hasn't ended with you for this long
var _no_way := 0.0           # there's no way to you, for this long yet
var _stuck := 0.0            # it has hardly got on for this long
var _alone := 0.0            # it still finds its own way for this long


func _ready() -> void:
	_f = get_parent() as Fighter
	_rig = _f.get_node_or_null("Body/Rig") as HeartthrobRig
	_boss = self
	way = 1.0 if randf() < 0.5 else -1.0
	_turns_in = turns_every * randf_range(0.6, 1.5)
	_look_in = randf() * LOOKS
	_f.move_started.connect(func(_id: StringName) -> void: _last = Engine.get_physics_frames())
	for o in Fighters.all():   # (they don't trip over each other)
		if o != _f and o.mover is HeartthrobMover:
			_f.add_collision_exception_with(o)
			o.add_collision_exception_with(_f)


## Only with a full heart, not too soon after another one, and not with too many of their hearts out.
func allows(f: Fighter, m: MoveDef) -> bool:
	return super(f, m) and (not m.is_attack() or (has_heart() and _may_throw()))


## Has it one to throw?
func has_heart() -> bool:
	return _rig == null or _rig.is_full()


func _may_throw() -> bool:
	var more := 1.0 + crowd * maxf(_many - EIGHT, 0.0) / EIGHT
	if Engine.get_physics_frames() - _last < throws_apart / more * Engine.physics_ticks_per_second:
		return false
	var n := HeartthrobBomb.out
	for o in Fighters.all():
		if o != _f and o.move != null and o.mover is HeartthrobMover and (o.mover as HeartthrobMover).has_heart():   # (about to throw)
			n += 1
	return n < roundi(hearts_out * more)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	var you := f.target as CharacterBody3D
	if you == null or f.situation == &"home":
		super(f, goal, speed, delta)
		return
	var out := f.global_position - you.global_position
	out.y = 0.0
	var d := maxf(out.length(), 0.1)
	out /= d
	var now := Engine.get_physics_frames()   # (it doesn't think every tick)
	var past := clampf(float(now - _then) / Engine.physics_ticks_per_second, delta, 0.3)
	_then = now
	_unseen = 0.0 if f.ground.sees else _unseen + past
	_look_in -= past
	_alone -= past
	_turned -= past
	_no_way -= past
	var looks := _look_in <= 0.0
	if looks:
		_look_in = LOOKS
		_finds_its_pack()
	if _no_way <= 0.0 and (d > furthest * FAR or _unseen > BLIND or absf(_your_floor(f, you).y - f.global_position.y) > OTHER_FLOOR):
		_comes(f, _your_floor(f, you), delta, past)
		return
	if _boss == self:
		_turns(past, you, out)
	var want := _round_you(f, you, out, d)
	_gets_unstuck(f, want.length(), past)
	if looks:
		_to = _past_it(f, you, out, want)
		_shut = false
		if _to == Vector3.ZERO:   # (its circle ends here)
			_turns_round()
			want = _round_you(f, you, out, d)
			_to = _past_it(f, you, out, want)
			_shut = _to == Vector3.ZERO
	if _to != Vector3.INF and not _shut:
		super(f, _to, maxf(want.length(), f.top_speed(f.def.circle_speed)), delta)
		_want += _from_others(f)
		return
	if _shut:
		want = _out_and_in(f, out, d)
	_want = (want + _from_others(f)) * Liquid.wade_mult(f.global_position, f)
	_left = INF
	f.velocity.x = move_toward(f.velocity.x, _want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, _want.z, accel * delta)
	fall(f, delta)


# Where you are, on the floor you stand on or stood on last.
static func _your_floor(f: Fighter, you: CharacterBody3D) -> Vector3:
	return Vector3(you.global_position.x, f.floors.at.y if f.floors.at != Vector3.INF else you.global_position.y, you.global_position.z)


# All the way to you, till it's on your floor, sees you, and is near enough. Something low in its way: over it. There's no way there: not for a while.
func _comes(f: Fighter, at: Vector3, delta: float, past: float) -> void:
	super.drive(f, at, f.top_speed(f.def.walk_speed), delta)
	var on := _want
	_want += _from_others(f)
	var ends := nav.ends()
	_lost = _lost + past if ends == Vector3.INF or ends.distance_to(at) > 3.0 else 0.0
	var no_way := _lost > LOST
	if f.is_on_floor() and _is_stuck(f, on.length(), past):
		var over := f.global_position + Vector3.UP * (hops_over + 0.1)
		if hops_over > 0.0 and not LevelRay.blocked(f, f.get_world_3d().direct_space_state, over, over + on.normalized() * 1.2):
			f.velocity.y = sqrt(2.0 * gravity * hops_over)
		else:
			no_way = true
	if no_way:
		_lost = 0.0
		_no_way = NO_WAY * randf_range(0.8, 1.2)
		_look_in = 0.0


# How far from you its own circle is.
func _mine() -> float:
	return lerpf(nearest, maxf(furthest, nearest), _lane)


# How it wants to go: on in its circle, back into it, behind the one before it, and along with you as you run.
func _round_you(f: Fighter, you: CharacterBody3D, out: Vector3, d: float) -> Vector3:
	var top := f.top_speed(f.def.walk_speed)
	var round_ := out.cross(Vector3.UP) * -way
	var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
	var runs := smoothstep(you_run_from * 0.6, you_run_from * 1.6, Foresight.speed(you))
	var at_it := smoothstep(you_come_from - 0.2, you_come_from + 0.1, v.normalized().dot(out)) if runs > 0.0 else 0.0
	var pace := f.top_speed(f.def.circle_speed)
	if _before != null and is_instance_valid(_before):   # (its place in the pack: a little further back on the circle)
		var ahead := _before.global_position - you.global_position
		ahead.y = 0.0
		var off := out.signed_angle_to(ahead.rotated(Vector3.UP, -way * gap / _mine()), Vector3.UP) * _mine()   # (metres along the circle, against the clock)
		pace = clampf(pace + way * off * 2.5, -pace, top)
	pace *= lerpf(1.0, 0.45, runs * (1.0 - at_it))
	var back := out * clampf((_mine() - d) * 2.0, -top, top * lerpf(0.8, 0.15, at_it))
	return (v * runs * (1.0 - at_it) + round_ * pace + back).limit_length(top)


# They're lined up by who was there first, `pack` in each pack. Going one way the first of them leads, the other way the last: a pack that turns round only runs back.
func _finds_its_pack() -> void:
	var them: Array[Fighter] = []
	for o in Fighters.all():
		if o.mover is HeartthrobMover and o.target == _f.target and not o.health.is_dead and o.situation != &"idle":
			them.append(o)
	_many = them.size()
	var i := them.find(_f)
	@warning_ignore("integer_division")
	var which := maxi(i, 0) / pack
	_lane = fposmod(0.15 + which * 0.618, 1.0)
	_boss = them[which * pack].mover as HeartthrobMover if i >= 0 and _alone <= 0.0 else self
	way = _boss.way
	var next := i - 1 if way > 0.0 else i + 1
	@warning_ignore("integer_division")
	_before = them[next] if _alone <= 0.0 and i >= 0 and next >= 0 and next < _many and next / pack == which else null


# Which way round: one way for a while and then the other. As you run, round to where you're going.
func _turns(past: float, you: CharacterBody3D, out: Vector3) -> void:
	_turns_in -= past
	if _turned > 0.0:
		return
	var ahead := out.cross(Vector3.UP).dot(Vector3(you.velocity.x, 0.0, you.velocity.z))   # (how fast you go along its circle)
	if absf(ahead) > you_run_from * 1.5:
		way = -signf(ahead)
	elif _turns_in <= 0.0:
		_turns_round()


# Its whole pack turns round, if it didn't just do that; then it alone does.
func _turns_round() -> void:
	if _boss._turned > 0.0:
		_alone = ALONE
		_boss = self
		_before = null
	_boss.way = -way
	_boss._turned = TURNED
	_boss._turns_in = _boss.turns_every * randf_range(0.6, 1.5)
	way = _boss.way


# It wants to go this fast, and has hardly got on for a while.
func _is_stuck(f: Fighter, pace: float, past: float) -> bool:
	var v := f.get_real_velocity()
	_stuck = _stuck + past if Vector2(v.x, v.z).length() < maxf(pace, 3.0) * 0.3 and _turned <= 0.0 else 0.0
	if _stuck <= STUCK:
		return false
	_stuck = 0.0
	return true


# It hardly gets on: the other way round, by itself for a while.
func _gets_unstuck(f: Fighter, pace: float, past: float) -> void:
	if _is_stuck(f, pace, past):
		_alone = ALONE
		_boss = self
		_before = null
		_turns_round()


# Something in its way (a wall, a pillar, an edge): the next place on its circle it can walk to. INF: nothing is. ZERO: its circle ends here.
func _past_it(f: Fighter, you: CharacterBody3D, out: Vector3, want: Vector3) -> Vector3:
	if _alone <= 0.0 and _way_free(f, f.global_position + want * SOON):
		return Vector3.INF
	for on in AHEAD:
		var at := you.global_position + out.rotated(Vector3.UP, way * on) * _mine()
		at.y = f.global_position.y
		if _walks_to(f, at):
			return at
	return Vector3.ZERO


# Neither way: out from you and in again.
func _out_and_in(f: Fighter, out: Vector3, d: float) -> Vector3:
	var pace := f.top_speed(f.def.circle_speed)
	if d > furthest:
		_out = -1.0
	elif d < nearest * NEARER:
		_out = 1.0
	elif not _way_free(f, f.global_position + out * _out * pace * SOON):
		_out = -_out
	return out * _out * pace


func _from_others(f: Fighter) -> Vector3:
	return (Fighters.push_apart(f, apart) * 8.0).limit_length(6.0) if apart > 0.0 else Vector3.ZERO


# Is there floor to walk on at that place, as high as where it stands? (By the level's paths; off them: straight there.)
static func _walks_to(f: Fighter, at: Vector3) -> bool:
	var map := f.get_world_3d().navigation_map
	if not NavPath.enabled or NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, f.global_position).distance_to(f.global_position) > 2.5:
		return _way_free(f, at)
	var on := NavigationServer3D.map_get_closest_point(map, at)
	return Vector2(on.x - at.x, on.z - at.z).length() < 0.7 and absf(on.y - at.y) < OTHER_FLOOR and not _in_the_level(f, at)


# Is that place inside a solid part of the level? (The level's paths know the floor in there too.)
static func _in_the_level(f: Fighter, at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at + Vector3.UP
	q.collision_mask = Layers.SOLID
	return f.get_world_3d().direct_space_state.intersect_point(q).any(func(d: Dictionary) -> bool: return not (d["collider"] is CharacterBody3D))


# Nothing of the level between it and there, from its knees to its top, and a floor under it. (What it can walk up is no wall.)
static func _way_free(f: Fighter, at: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	for high: float in [0.6, 1.9]:
		var hit := LevelRay.hit(f, space, f.global_position + Vector3.UP * high, at + Vector3.UP * high)
		if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.7:
			return false
	return LevelRay.blocked(f, space, at + Vector3.UP * 1.9, at + Vector3.DOWN * 1.9)
