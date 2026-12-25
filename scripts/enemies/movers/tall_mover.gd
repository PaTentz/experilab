class_name TallMover
extends WalkMover
## A walker much taller than the others (High Horse): it goes round what hangs too low for it, a gate, a bridge, a ledge, instead of through the
## stone. You in there: it stands as near to you as it gets. Where there's room is a map of its own (LevelNav.map_with_room).

const HEIGHTS: Array[float] = [3.0, 6.5, 9.5]   # it looks for walls this high over its floor (by turns, one each time it thinks), up to needs_room
const SQUEEZES_AFTER := 0.4                     # held up this long it squeezes by, nearer to the walls (seconds)
const WAYS := 8                                 # ...this many ways round

## It only goes where there's this much room over the floor, metres. More = it goes round higher things too; 0 = it walks wherever the others do,
## its legs through the stone.
@export_range(0.0, 20.0, 0.25) var needs_room := 0.0
## It keeps its middle this far from walls when it can, metres. More = its legs stay clear of them, but it comes less near to you beside one; 0 = it
## brushes along them.
@export_range(0.0, 8.0, 0.1) var keeps_off := 0.0

var _room := 0.0                        # (what its paths are for now)
var _walls: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]   # (at each of HEIGHTS, each of WAYS round: where the wall there is; INF: none near)
var _looks := 0
var _squeezes := 0.0                    # (walls hold it up and it has to get by: 0 = it keeps its distance, 1 = it goes as near as its paths do)
var _held_up := false
var _waits := 0.0                       # (seconds it has been held up)
var _goes_to := Vector3.ZERO
var _ends := Vector3.INF                # (where its way ends, short of you...)
var _low := Vector3.ZERO                # (...at something too low for it, that way; ZERO: at an edge)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if needs_room != _room or (needs_room > 0.0 and not nav.own_map.is_valid()):   # (its level may not have its paths yet)
		_room = needs_room
		var was := nav.own_map
		nav.own_map = LevelNav.map_with_room(f, _room) if _room > 0.0 else RID()
		if nav.own_map != was:
			nav.reset()
	nav.corner_reached = maxf(0.7, keeps_off - LevelNav.TALL_RADIUS + 0.7) if needs_room > 0.0 else 0.7
	_goes_to = goal
	var since := delta + _since   # (it doesn't think every tick)
	super(f, goal, speed, delta)
	_waits = clampf(_waits + (since if _held_up else -since * 0.25), 0.0, SQUEEZES_AFTER * 2.0)
	var on := _waits > SQUEEZES_AFTER
	_squeezes = move_toward(_squeezes, 1.0 if on else 0.0, since * (3.0 if on else 0.5))


func lab_needs() -> Dictionary:
	return {"keeps_off": {"needs_room": [LabKnobs.SOME]}}


# Standing too near to a wall, it steps off it.
func hold(f: Fighter, delta: float) -> void:
	var off := _off_walls(f, Vector3.ZERO)
	if off.length() < 0.3:
		super(f, delta)
		return
	_want = off
	_left = INF
	f.velocity.x = move_toward(f.velocity.x, off.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, off.z, accel * delta)
	fall(f, delta)


# No faster at a wall than it can still stop where it keeps from it, and off it when it's nearer than that.
func _off_walls(f: Fighter, want: Vector3) -> Vector3:
	if keeps_off <= 0.0:
		return want
	_looks = (_looks + 1) % HEIGHTS.size()
	_look_round(f, _looks)
	var push := Vector3.ZERO
	var fast := want.length()
	var ends := nav.ends() if not nav.path.is_empty() else _goes_to
	var between := false   # (a wall between it and where it goes: it has to get by)
	for i in WAYS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / WAYS)
		var near := INF
		for at in _walls:
			if at.size() > i and at[i] != Vector3.INF:
				near = minf(near, (at[i] - f.global_position).dot(way))
		if near == INF:
			continue
		var keeps := keeps_off
		if nav.detour or (ends - f.global_position).dot(way) > near:
			keeps = lerpf(keeps_off, minf(keeps_off, LevelNav.TALL_RADIUS), _squeezes)
			between = true
		want -= way * maxf(want.dot(way) - sqrt(2.0 * accel * maxf(near - keeps, 0.0)), 0.0)
		push -= way * maxf(keeps - near, 0.0)
	want += (push * 3.0).limit_length(5.0)
	_held_up = between and fast > 1.0 and want.length() < fast * 0.3
	return _before_its_end(f, want)


# Its way ends before it gets to you: it brakes for that, and stands as far from what hangs too low there as from a wall.
func _before_its_end(f: Fighter, want: Vector3) -> Vector3:
	var gap := nav.to_its_end(f.global_position)
	if gap == INF:
		return want
	if _ends != nav.ends():
		_ends = nav.ends()
		_low = ((_goes_to - _ends) * Vector3(1, 0, 1)).normalized()
		var under := _ends + _low * (LevelNav.TALL_RADIUS + 0.75) + Vector3.UP
		if not LevelRay.blocked(f, f.get_world_3d().direct_space_state, under, under + Vector3.UP * maxf(needs_room - 1.0, 0.1)):   # (an edge, not a stone)
			_low = Vector3.ZERO
	if _low != Vector3.ZERO:
		gap -= maxf(keeps_off - LevelNav.TALL_RADIUS, 0.0)
	want = want.limit_length(sqrt(2.0 * accel * maxf(gap - want.length() * Fighter.think_gap, 0.0)))
	return want - _low * clampf((-gap - 0.3) * 3.0, 0.0, 4.0) if not nav.detour else want


# Where the walls round it are, HEIGHTS[n] over its floor: as far off as it takes it to stop. A wall along its way, seen at a slant, only counts where it's
# nearest: straight across.
func _look_round(f: Fighter, n: int) -> void:
	var there := PackedVector3Array()
	var faces := PackedVector3Array()
	if needs_room > 0.0 and (n == 0 or HEIGHTS[n] < needs_room):
		var space := f.get_world_3d().direct_space_state
		var from := f.global_position + Vector3.UP * HEIGHTS[n]
		for i in WAYS:
			var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / WAYS)
			var wall := LevelRay.hit(f, space, from, from + way * (keeps_off + 0.3 + pow(maxf(f.velocity.dot(way), 0.0), 2.0) / (2.0 * accel)))
			if not wall.is_empty() and (wall["normal"] as Vector3).y > cos(deg_to_rad(LevelNav.MAX_SLOPE)):   # (a ramp it can walk up)
				wall = {}
			there.append(wall["position"] if not wall.is_empty() else Vector3.INF)
			faces.append(-wall["normal"] if not wall.is_empty() else way)
		for i in WAYS:
			var across := wrapi(roundi(faces[i].signed_angle_to(Vector3.FORWARD, Vector3.DOWN) * WAYS / TAU), 0, WAYS)
			if across != i and there[across] != Vector3.INF:
				there[i] = Vector3.INF
	_walls[n] = there
