class_name BesideMover
extends WalkMover
## One that runs with you (Sidekick): half a step ahead of you and to one side, where you see it, as fast as you go. Standing still you have it
## walking round you (FighterDef.circle_speed). Up in the air you have it right under you. It comes over the floor, round walls (WalkMover), and up or down to
## your floor. Several of them share your two sides and keep out of each other's place (FighterDef.spread). One that waits its turn does it further out
## (FighterDef.wait_distance), but never so far that its own attack doesn't reach you any more: from there it couldn't ask for its turn.

## How far ahead of you it runs, metres. More = further into your view, less = it gets out of sight beside you.
@export_range(0.0, 10.0, 0.1) var ahead := 2.1
## How far to the side of you, metres. More = its blow has to reach further.
@export_range(0.5, 10.0, 0.1) var beside := 1.9
## As it attacks it comes this much nearer: 0.8 = to eight tenths of that. Less = its blow is harder to get away from.
@export_range(0.3, 1.0, 0.05) var attacks_from := 0.75
## How much faster than you it can go to get there, metres per second. More = you shake it off for less long.
@export_range(1.0, 40.0, 0.5) var gains_on_you := 9.0
## It never goes faster than this, metres per second. Your dash is faster: that leaves it behind for a moment.
@export_range(5.0, 80.0, 0.5) var fastest := 34.0
## Below this speed you count as standing still (metres per second).
@export_range(0.5, 10.0, 0.1) var you_run_from := 4.0
## With its hands gone from under it, it slides on and slows down by this much (metres per second per second). Less = it tumbles further.
@export_range(1.0, 60.0, 0.5) var slides := 13.0
## Knocked down as it runs, it tumbles on at least this fast (metres per second). 0 = only as fast as it ran.
@export_range(0.0, 40.0, 0.5) var tumbles_at := 12.0

var side := 0.0            ## which side of you it's on: 1 = your right, -1 = your left (0: it hasn't got there yet)
var with_you := false      ## it's running with you now

const NEAR := 9.0          # this near it goes straight to its place (metres); from further off it finds its way
const LOOKS := 0.15        # it looks for walls beside you, and on its way there, this often (seconds)
const STEP := 1.5          # you this much higher or lower than it: a ramp, or you're in the air; and no floor within that much of its feet is an edge (metres)
const BODY := 0.7          # its middle stays this far from a wall and from an edge (metres)
const IN_REACH := 0.4      # it waits this much nearer than its attack reaches, so it keeps asking for its turn (metres)
var _looks_in := 0.0
var _was_down := false
var _reach := 1.0          # how much of the way to its place is free (a wall beside you: closer to you)
var _straight := true      # nothing between it and its place
var _aside := 0.0          # how far out to the side of its place there's room for it (metres)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	_was_down = false
	with_you = false
	var you := f.target as CharacterBody3D
	if you == null or not is_instance_valid(you):
		super(f, goal, speed, delta)
		return
	var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
	var up := you.global_position.y - f.global_position.y
	if f.floors.coming or (v.length() < you_run_from and up < 2.0):   # (you're on another floor: there first)
		side = 0.0
		super(f, _in_reach(f, goal), speed, delta)
		return
	var way := v.normalized() if v.length() > 0.5 else -f.flat_to_target()
	var right := way.cross(Vector3.UP)
	if side == 0.0:
		side = _picks_side(f, right)
	var attacks := f.move != null and f.move.is_attack() and f.stage != Fighter.Stage.RECOVER
	_looks_in -= delta
	var looks := _looks_in <= 0.0
	if looks:
		_looks_in = LOOKS
		_look_beside(f, you, way, right, not attacks)
	var under := smoothstep(1.2, 3.5, up)   # (you're up in the air: it runs under you, its face up)
	var at := you.global_position + (way * ahead + right * side * beside * (1.0 - under * 0.7)) * _reach * (attacks_from if attacks else 1.0)
	at.y = f.global_position.y
	if not attacks:   # (the one that strikes takes its place, the others make room)
		var out := right * side
		var room := _makes_room(f, at, out)
		if looks:
			_aside = _room_aside(f, at, out, room.dot(out))
		at += room - out * maxf(room.dot(out) - _aside, 0.0)
	if looks:
		var eye := f.global_position + Vector3.UP * 0.9
		_straight = not LevelRay.blocked(f, f.get_world_3d().direct_space_state, eye, at + Vector3.UP * (0.9 + clampf(up, -STEP, STEP)))
	var to := at - f.global_position
	with_you = _straight and to.length() < NEAR
	var fast := minf(v.length() + gains_on_you, fastest) * Liquid.wade_mult(f.global_position, f)
	if not with_you:
		super(f, at, maxf(fast, speed), delta)
		return
	var want := (v + to * 4.5).limit_length(fast)
	_want = want
	f.velocity.x = move_toward(f.velocity.x, want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, accel * delta)
	fall(f, delta)


## It works out where you are every tick: a step behind and it would run beside where you were.
func keep_going(_f: Fighter, _delta: float) -> bool:
	return false


## Down, it slides on.
func hold(f: Fighter, delta: float) -> void:
	var falls := f.is_down() or f.health.is_dead
	var v := Vector3(f.velocity.x, 0.0, f.velocity.z)
	if falls and not _was_down and v.length() > 2.0 and v.length() < tumbles_at:
		v = v.normalized() * tumbles_at
		f.velocity = Vector3(v.x, f.velocity.y, v.z)
	_was_down = falls
	with_you = false
	var stops := slides if falls else accel
	f.velocity.x = move_toward(f.velocity.x, 0.0, stops * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, stops * delta)
	fall(f, delta)


# The side of you with fewer others like it; as many on both: the one it's nearer to.
func _picks_side(f: Fighter, right: Vector3) -> float:
	var there := _others(f)
	if there != 0.0:
		return -signf(there)
	return 1.0 if (f.global_position - f.target.global_position).dot(right) >= 0.0 else -1.0


# How many others like it run on your right, less those on your left.
func _others(f: Fighter) -> float:
	var there := 0.0
	for o in Fighters.all():
		if o != f and o.target == f.target and o.mover is BesideMover and not o.health.is_dead:
			there += (o.mover as BesideMover).side
	return there


# How far out of its place (`at`) it keeps for the others near it (never toward you), and further out while it waits its turn.
func _makes_room(f: Fighter, at: Vector3, out: Vector3) -> Vector3:
	var room := Fighters.push_apart(f, f.def.spread).limit_length(f.def.spread * 0.6)
	room += out * maxf(-room.dot(out), 0.0)
	if f._waiting:
		var from_you := (at + room - f.target.global_position) * Vector3(1, 0, 1)
		room += out * clampf(_waits_at(f) - from_you.length(), 0.0, f.def.wait_distance)
	return room


# (you stand still) Where it wants to go, while it waits its turn no further from you than its attack reaches.
func _in_reach(f: Fighter, goal: Vector3) -> Vector3:
	if not f._waiting or not f.ground.sees or f.floors.coming:
		return goal
	var from_you := (goal - f.target.global_position) * Vector3(1, 0, 1)
	return goal - from_you + from_you.limit_length(_waits_at(f))


# The furthest from you it waits for its turn, metres.
static func _waits_at(f: Fighter) -> float:
	var reaches := 0.0
	for m in f.moves:
		if m.is_attack():
			reaches = maxf(reaches, m.max_range)
	return reaches - IN_REACH


# How far out to the side of its place there's room for it: up to a wall, and none if going `far` that way takes it over an edge.
func _room_aside(f: Fighter, at: Vector3, out: Vector3, far: float) -> float:
	var space := f.get_world_3d().direct_space_state
	var most := f.def.spread * 0.6 + f.def.wait_distance
	var eye := at + Vector3.UP * 0.9
	var wall := LevelRay.hit(f, space, eye, eye + out * (most + BODY))
	var free := most if wall.is_empty() else maxf(eye.distance_to(wall["position"]) - BODY, 0.0)
	return free if _floor_at(f, space, at + out * (minf(far, free) + BODY)) else 0.0


# A wall or a drop on its side of you: over to the other one, or closer to you when there's a wall there too. Neither, and more of them on its side
# (`shares`): over too.
func _look_beside(f: Fighter, you: Node3D, way: Vector3, right: Vector3, shares: bool) -> void:
	var space := f.get_world_3d().direct_space_state
	var from := you.global_position + Vector3.UP * 0.9
	var out := right * side * beside
	var on := Vector3(you.global_position.x, f.global_position.y, you.global_position.z) + way * ahead
	var mine := _free(f, space, from, way * ahead + out)
	var drop := f.is_on_floor() and not _floor_at(f, space, on + out)
	var crowded := shares and side * _others(f) > 0.0
	if mine < 0.8 or drop or crowded:
		var other := _free(f, space, from, way * ahead - out)
		if (other > mine + 0.15 or (other > 0.9 and (drop or crowded))) and _floor_at(f, space, on - out * 1.3):
			side = -side
			mine = other
	_reach = mine


static func _free(f: Fighter, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> float:
	var hit := LevelRay.hit(f, space, from, from + to * 1.25)
	return 1.0 if hit.is_empty() else clampf((from.distance_to(hit["position"]) - BODY) / to.length(), 0.25, 1.0)


# Is there a floor there, on the one it runs on?
static func _floor_at(f: Fighter, space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	return not LevelRay.hit(f, space, at + Vector3.UP * STEP, at + Vector3.DOWN * STEP).is_empty()
