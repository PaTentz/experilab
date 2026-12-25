class_name MilkTeethMover
extends WalkMover
## One of a wave (Milk Teeth). You run: each heads for where you'll be, in its own lane of a wide row that closes as it gets to you, and runs on
## through you. You stand: they close round you and hop about there. They go through each other, but keep apart; what's in their way they hop over.
## Now and then one trips, and you bowl over the ones you run into, as does one you punched. On another floor, or behind a wall, it finds its way (WalkMover).

@export_group("The wave")
## You go faster than this (metres per second): they come at you as a wave. Slower: they close round you.
@export_range(0.5, 20.0, 0.5) var you_run_from := 5.0
## They get to where you'll come by, up to this many seconds from now (run the same lap again and they know the rest of it). More = they're in front
## of you more often, less = they run after you.
@export_range(0.1, 8.0, 0.1) var heads_off := 5.0
## The ones you left behind don't all run after you: each cuts across to where you'll be in up to this many seconds. More = more of them come from the
## front again, 0 = they all chase you.
@export_range(0.0, 6.0, 0.1) var cuts_across := 3.4
## How wide their row is, metres. It closes as they get to you. More = they come from further to the sides.
@export_range(0.0, 40.0, 0.5) var row_width := 14.0
## They keep this far from each other, metres. More = a looser crowd, less = they run in a heap.
@export_range(0.0, 4.0, 0.05) var apart := 1.25
@export_group("Round you")
## You stand: the nearest ones keep this far from you between their bites, metres, the others stand in rows behind them. Less = they're all over you.
@export_range(0.5, 10.0, 0.1) var ring := 2.3
## How fast they run round you there, metres per second. More = a wilder heap.
@export_range(0.0, 20.0, 0.5) var mills := 5.5
## About to bite, it jumps from this far from where you'll be as it bites, metres. (Its bite's Max Range is how far from there it begins to open its
## mouth: you run, and that is well ahead of you.)
@export_range(0.5, 8.0, 0.1) var jumps_from := 3.0
@export_group("Hopping and falling")
## How fast it goes up when it hops over one in its way (metres per second): 6.5 = about 0.9 m high. 0 = it never hops.
@export_range(0.0, 15.0, 0.1) var hops := 6.4
## Running flat out, each trips over its own roots about once in this many seconds. More = fewer fall, 0 = they never do.
@export_range(0.0, 120.0, 1.0) var trips_every := 22.0
## A trip keeps it down this long, seconds.
@export_range(0.1, 5.0, 0.05) var trips_for := 0.9
## You run or dash into one faster than this (metres per second): it's bowled over. 0 = never.
@export_range(0.0, 60.0, 0.5) var bowled_from := 11.0
## You bowl over what's this near to you, metres. More = a wider path through them.
@export_range(0.2, 4.0, 0.05) var bowled_within := 1.05
## Bowled over, it stays down this long, seconds. More = running through them wins you more time.
@export_range(0.1, 5.0, 0.05) var bowled_for := 1.1
## A dead one that flies faster than this (you punched it) bowls over the ones it meets, metres per second. 0 = never.
@export_range(0.0, 60.0, 0.5) var dead_bowl_from := 7.0
## Lying down it slides on and slows by this much (metres per second per second). Less = they tumble further.
@export_range(1.0, 80.0, 0.5) var slides := 15.0

const NEAR := 9.0            # this near it goes straight to its place; from further off it finds its way (metres)
const OTHER_FLOOR := 1.5     # you stand this much higher or lower: another floor (metres)
const LOOKS := 0.2           # it looks for walls and holes in its way this often (seconds)
const DEAD_REACH := 1.1      # a flying dead one bowls over what's this near to it (metres)

static var _flying: Array = []   # the dead ones that fly now: [where, how fast]
static var _flying_at := -1

var _f: Fighter
var _lane := 0.0             # its place in the row: -1 = its left end, 1 = its right end
var _late := 0.0             # left behind, how far ahead of you it cuts across (a share of Cuts Across)
var _row := 0.0              # how far behind the nearest ones it stands, round you
var _spin := 1.0             # it goes round you this way
var _spin_for := 0.0
var _pop := 0.0              # it jumps up this fast as it next moves
var _hop_in := 0.0
var _look_in := 0.0
var _direct := true          # nothing in the way to its place
var _soon := 0.0             # seconds until it meets you, as it thinks


func lab_needs() -> Dictionary:
	return {"trips_for": {"trips_every": [LabKnobs.SOME]}, "bowled_within": {"bowled_from": [LabKnobs.SOME]}}


func _ready() -> void:
	_f = get_parent() as Fighter
	_lane = randf_range(-1.0, 1.0)
	_late = randf()
	_row = randf() * randf() * 3.2
	_spin = 1.0 if randf() < 0.5 else -1.0
	_look_in = randf() * LOOKS
	for o in Fighters.all():   # (they don't bump into each other: hundreds of bumps a tick, and none could hop over another)
		if o != _f and o.mover is MilkTeethMover:
			_f.add_collision_exception_with(o)
			o.add_collision_exception_with(_f)


## (Online, for the friends' games: FighterStrings) Which tooth it is.
func tells() -> Array:
	var rig := _f.get_node_or_null("Body/Rig") as MilkTeethRig
	return rig.looks_like() if rig != null else []


func shows(what: Array) -> void:
	var rig := _f.get_node_or_null("Body/Rig") as MilkTeethRig
	if rig != null and NetLink.fits(what, [TYPE_INT, NetLink.NUMBER, NetLink.NUMBER]):
		rig.look_like(what[0], float(what[1]), float(what[2]))


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	var you := f.target as CharacterBody3D
	if you == null or f.situation == &"home" or (f.floors.at != Vector3.INF and absf(f.floors.at.y - f.global_position.y) > OTHER_FLOOR):
		super(f, goal, speed, delta)
		return
	var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
	var to := you.global_position - f.global_position
	to.y = 0.0
	var d := to.length()
	var at: Vector3
	if f.move != null and f.move.is_attack() and f.stage != Fighter.Stage.RECOVER:   # (going for you: into its jump)
		at = f.aim.point()   # (where you'll be as it bites: FighterDef.aims_ahead)
		speed = clampf((distance(f, at) - jumps_from) * 7.0, 0.0, speed)
	elif v.length() > you_run_from:
		at = _ahead_of_you(f, you, v, d, speed)
	else:
		at = _round_you(you.global_position, to, d, delta)
		speed = mills if d < ring + _row + 1.6 else speed
	at.y = f.global_position.y
	_look_in -= maxf(delta, Fighter.think_gap)
	if _look_in <= 0.0:
		_look_in = LOOKS
		_direct = d < NEAR and _way_free(f, at) and not nav.knows_better()
	if not _direct:
		super(f, at, speed, delta)
		_want += _from_others(f)
	else:
		var way := at - f.global_position
		_want = way.limit_length(1.0) * speed * Liquid.wade_mult(f.global_position, f) + _from_others(f)
		_left = INF
		_go(f, delta)
		fall(f, delta)
	_hop_over(f, d)


## On as it was going. (Its path has a corner: it thinks again there, as every walker.)
func keep_going(f: Fighter, delta: float) -> bool:
	if not _direct:
		return super(f, delta)
	_go(f, delta)
	fall(f, delta)
	return true


## Down, it slides on.
func hold(f: Fighter, delta: float) -> void:
	var falls := f.is_down() or f.health.is_dead
	_want = Vector3.ZERO
	_left = INF
	var stops := slides if falls else accel
	f.velocity.x = move_toward(f.velocity.x, 0.0, stops * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, stops * delta)
	fall(f, delta)


## It falls, or jumps up.
func fall(f: Fighter, delta: float) -> void:
	super(f, delta)
	if _pop > 0.0:
		f.velocity.y = _pop
		_pop = 0.0


func _physics_process(delta: float) -> void:
	_hop_in -= delta
	if _f == null or _f.strings != null or _f.situation == &"dead" or _f.is_down() or _f.flight != null or not _f.brain_on:
		return
	_gets_bowled_over()
	if trips_every > 0.0 and _f.situation == &"fight" and _f.velocity.length_squared() > 81.0 and _f.is_on_floor() and randf() < delta / trips_every:
		_falls(_f.velocity, trips_for, 2.6)


# To where you'll come by, in its own lane: the row is wide far off and closes as it gets to you.
func _ahead_of_you(f: Fighter, you: Node3D, v: Vector3, d: float, speed: float) -> Vector3:
	var in_front := (f.global_position - you.global_position).dot(v) > 0.35 * d * v.length()
	var meets := Foresight.meet(f, you, speed, maxf(_soon - 0.7, 0.0 if in_front else _late * cuts_across), heads_off)   # (it looks on from about where it was last time)
	if meets == Vector3.INF:   # (you're gone before it's there: after you, for when you turn)
		meets = Foresight.at(you, minf(heads_off, 1.0))
		_soon = 0.0
	else:
		_soon = f.mover.distance(f, meets) / speed
	return meets + v.normalized().cross(Vector3.UP) * _lane * row_width * 0.5 * clampf(d / 16.0, 0.10, 1.0)


# Its place round you: near you, or in the rows behind; it runs round you there, one way and then the other.
func _round_you(you: Vector3, to: Vector3, d: float, delta: float) -> Vector3:
	_spin_for -= maxf(delta, Fighter.think_gap)
	if _spin_for <= 0.0:
		_spin_for = randf_range(0.5, 2.2)
		_spin = -_spin if randf() < 0.6 else _spin
	var out := -to / maxf(d, 0.1)
	return you + (out * (ring + _row)).rotated(Vector3.UP, _spin * clampf(2.2 / maxf(d, 1.0), 0.0, 1.0))


func _go(f: Fighter, delta: float) -> void:
	if _stuck_at(f, _want, _want.length(), delta) and _by_the_level(f, _want):   # (it sees over it, but can't step up onto it: by its path, and round that)
		nav.stuck(f, _want, true)
		_direct = false
	f.velocity.x = move_toward(f.velocity.x, _want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, _want.z, accel * delta)


func _from_others(f: Fighter) -> Vector3:
	return (Fighters.push_apart(f, apart) * 7.0).limit_length(7.0) if apart > 0.0 else Vector3.ZERO


# Nothing of the level between it and there, and floor under it on the way.
func _way_free(f: Fighter, at: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	var from := f.global_position + Vector3.UP * 0.6
	var to := at + Vector3.UP * 0.6
	if LevelRay.blocked(f, space, from, to):
		return false
	var soon := from + (to - from).limit_length(3.0)
	return LevelRay.blocked(f, space, soon, soon + Vector3.DOWN * 2.6)


# One in its way, slower than it or lying there: over it. Round you they hop for the joy of it.
func _hop_over(f: Fighter, d: float) -> void:
	if hops <= 0.0 or _hop_in > 0.0 or not f.is_on_floor() or (f.move != null and f.move.is_attack()):
		return
	var v := Vector3(f.velocity.x, 0.0, f.velocity.z)
	var fast := v.length()
	if fast < 3.0:
		return
	var there := f.global_position + v / fast * (0.6 + fast * 0.11)
	var over := Fighters.any_near(there, 1.0, func(o: Fighter) -> bool: return o != f and (o.is_down() or o.velocity.dot(v) < fast * fast * 0.6))
	if over or (d < NEAR and randf() < 0.04):
		_hop_in = randf_range(0.7, 1.4)
		_pop = hops * randf_range(0.85, 1.1)


# You run into it, or a dead one flies into it.
func _gets_bowled_over() -> void:
	var at := _f.global_position
	var you := _f.target as CharacterBody3D
	if you != null and bowled_from > 0.0:
		var off := at - you.global_position
		if absf(off.y) < 1.3 and off.x * off.x + off.z * off.z < bowled_within * bowled_within:
			var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
			if v.length() > bowled_from:
				var way := v.normalized()
				off.y = 0.0
				var aside := off - way * off.dot(way)
				aside = aside.normalized() if aside.length() > 0.05 else way.cross(Vector3.UP) * _spin
				_falls(v * 0.55 + aside * 8.0, bowled_for, 5.0)
				return
	if dead_bowl_from <= 0.0 or not DeadBodies.any():
		return
	for e: Array in _dead_flying(dead_bowl_from):
		if (e[0] as Vector3).distance_squared_to(at + Vector3.UP * 0.5) < DEAD_REACH * DEAD_REACH:
			_falls((e[1] as Vector3) * 0.6, bowled_for, 5.0)
			return


# Over it goes, on at `v`, thrown up a little.
func _falls(v: Vector3, how_long: float, up: float) -> void:
	_f.knock_down(how_long)
	if _f.is_down():
		_f.velocity = Vector3(v.x, 0.0, v.z)
		_pop = up


# The dead ones that fly (worked out once a tick for all of them).
static func _dead_flying(faster: float) -> Array:
	var tick := Engine.get_physics_frames()
	if tick != _flying_at:
		_flying_at = tick
		_flying.clear()
		for b in DeadBodies.all:
			if is_instance_valid(b.first) and b.first.linear_velocity.length_squared() > faster * faster:
				_flying.append([b.first.middle(), b.first.linear_velocity])
	return _flying
