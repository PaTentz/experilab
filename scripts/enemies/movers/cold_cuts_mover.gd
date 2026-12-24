class_name ColdCutsMover
extends Mover
## How Cold Cuts gets around: it hangs in the air ahead of you, in the way you go, as fast as you go. After a blow it lets you come nearer. Out of your way (you
## passed it, a wall is between) or now and then between two attacks, all of it shuts, and it opens again ahead of you.

@export_group("Ahead of you")
## How far ahead of you it hangs, metres. More = harder to get at with the sword.
@export_range(2.0, 30.0, 0.5) var ahead := 7.0
## How high over the floor its lowest slice hangs, metres.
@export_range(0.0, 10.0, 0.05) var height := 0.25
## How much it goes up with you when you are in the air: 1 = as high as you, 0 = it stays at the floor.
@export_range(0.0, 1.0, 0.05) var goes_up := 0.85
## How far it drifts from side to side before you, metres.
@export_range(0.0, 10.0, 0.1) var sways := 1.3
## How much faster than you it can go to get there, metres per second. More = you gain on it for less long.
@export_range(0.0, 40.0, 0.5) var gains_on_you := 7.0
## It never goes faster than this, metres per second.
@export_range(1.0, 80.0, 0.5) var fastest := 26.0
## How fast it gets up to speed and stops, metres per second per second. Less = it drifts.
@export_range(1.0, 200.0, 1.0) var accel := 60.0
## When its blow has fallen it goes on at this share of your speed until its arm is back: 1 = you never get nearer, 0.3 = you run right into it.
@export_range(0.0, 1.0, 0.05) var waits_for_you := 0.35
## Below this speed you count as standing still: it stays before you where you look (metres per second).
@export_range(0.5, 10.0, 0.1) var you_run_from := 4.0

@export_group("Somewhere else")
## Seconds between two times it shuts all of itself and opens somewhere else ahead of you, at least.
@export_range(0.5, 60.0, 0.1) var leaves_min := 3.5
## ...and at most. More = it stays longer.
@export_range(0.5, 60.0, 0.1) var leaves_max := 6.0
## Seconds it takes to shut before it is gone.
@export_range(0.05, 3.0, 0.01) var shuts_for := 0.26
## Seconds it takes to open again before it can attack.
@export_range(0.05, 3.0, 0.01) var opens_for := 0.42
## Out of your way for this long, it comes back before you like that, in seconds.
@export_range(0.05, 10.0, 0.05) var lost_for := 0.5
## The sound of it shutting.
@export var shuts_sound: SoundDef
## The sound of it opening again.
@export var opens_sound: SoundDef

enum Is { HERE, SHUTTING, OPENING }

const LOOKS := 0.12                          # it looks for room before you this often (seconds)
const TRIES: Array[float] = [0.0, 28.0, -28.0, 55.0, -55.0, 90.0, -90.0, 135.0, -135.0]   # degrees off your way
const OFF := 65.0                            # this many degrees off it, it's out of your way...
const OFF_ITS_PLACE := 25.0                  # ...unless the only room is there: then this many further off than that
const FROM_WALLS := 1.7                      # its middle stays this far from a wall (metres)
const OPENS_NEAR := 2.5                      # (online) this near to where it opened, it's there (metres)

var state := Is.HERE
var _left := 0.0             # seconds of shutting or opening
var _leaves_in := 4.0
var _lost := 0.0             # seconds it's been out of your way
var _looks_in := 0.0
var _place := Vector3.ZERO   # where it wants to be, from you
var _under := 0.0            # the floor there
var _was_down := false
var _opened := Vector3.ZERO  # where it last opened
var _opens := false          # online: in the friend's game that runs it, it has opened there, and here it isn't there yet
var _t := randf() * 10.0
var _room: PhysicsShapeQueryParameters3D


func drive(f: Fighter, _goal: Vector3, _speed: float, delta: float) -> void:
	_go(f, delta)


func hold(f: Fighter, delta: float) -> void:
	var you := f.target
	if f.is_down() or f.health.is_dead or f.situation == &"idle" or f.situation == &"held" or you == null or not is_instance_valid(you):
		_was_down = _was_down or f.is_down()
		if f.is_down():
			state = Is.HERE
		f.velocity = f.velocity.move_toward(Vector3.ZERO, accel * 2.0 * delta)
		return
	_go(f, delta)


## All of it is shut, or shutting: nothing of it is to be seen.
func is_away() -> bool:
	return state == Is.SHUTTING or _opens


## It leaves now, and opens somewhere else ahead of you.
func leave(f: Fighter) -> void:
	if state != Is.HERE or f.is_down() or f.health.is_dead:
		return
	state = Is.SHUTTING
	_left = shuts_for
	Sfx.play_def(shuts_sound, f.global_position + Vector3.UP * 2.0)


func settled(_f: Fighter) -> bool:
	return state == Is.HERE


## Only what is big can be hurt: a hit that finds nothing but small slices goes through.
func lets_hit(f: Fighter, hit: HitInfo) -> bool:
	var rig := f.get_node_or_null("Body/Rig") as ColdCutsRig
	return hit.kind == &"hazard" or hit.kind == &"condition" or rig == null or rig.can_be_hurt()


func airborne(_f: Fighter) -> bool:   # (it hangs there: that isn't being thrown up)
	return false


func fall(_f: Fighter, _delta: float) -> void:
	pass


func picks_up() -> float:
	return accel


func placed(_f: Fighter) -> void:
	state = Is.HERE
	_looks_in = 0.0


## (Online, for the friends' games: FighterStrings) Whether it's shut, and where it opened.
func tells() -> Array:
	return [state, Transform3D(Basis.IDENTITY, _opened)]


func shows(what: Array) -> void:
	if not NetLink.fits(what, [TYPE_INT, TYPE_TRANSFORM3D]) or not (what[1] as Transform3D).is_finite():
		return
	var was := state
	state = clampi(what[0], 0, Is.OPENING) as Is
	_opened = (what[1] as Transform3D).origin
	_opens = state == Is.OPENING and (was == Is.SHUTTING or _opens)
	if state == Is.SHUTTING and was != state:
		Sfx.play_def(shuts_sound, (get_parent() as Node3D).global_position + Vector3.UP * 2.0)


# Online, one a friend's game runs: you hear that it opened a moment before you see it there. Till then nothing of it is to be seen.
func _physics_process(_delta: float) -> void:
	var f := get_parent() as Fighter
	if not _opens or f == null:
		return
	if f.strings == null:   # (yours before it got there: it goes on from there)
		f.global_position = _opened
		f.reset_physics_interpolation()
	elif f.global_position.distance_to(_opened) >= OPENS_NEAR:
		return
	_opens = false
	Sfx.play_def(opens_sound, _opened + Vector3.UP * 2.0)


## (The Lab) It never falls.
func lab_leaves_out() -> Array:
	return ["gravity"]


func _go(f: Fighter, delta: float) -> void:
	_t += delta
	var you := f.target as Node3D
	var v: Vector3 = you.velocity if you is CharacterBody3D else Vector3.ZERO
	var flat := Vector3(v.x, 0.0, v.z)
	var runs := flat.length() > you_run_from
	var looks := FighterSenses.way_of_view(you) * Vector3(1, 0, 1)
	var way := flat.normalized() if runs else (looks.normalized() if looks.length() > 0.1 else -f.flat_to_target())
	_leaves_in -= delta
	if _was_down:   # (free again: away from here)
		_was_down = false
		leave(f)
	if state != Is.HERE:
		_left -= delta
		if _left <= 0.0 and state == Is.SHUTTING:
			_opens_elsewhere(f, you, way, flat)
		elif _left <= 0.0:
			state = Is.HERE
	_looks_in -= delta
	if _looks_in <= 0.0:
		_looks_in = LOOKS
		_look_for_room(f, you, way, runs)
	var from := f.global_position - you.global_position
	from.y = 0.0
	var off := from.length() > 0.5 and rad_to_deg(from.angle_to(way)) > maxf(OFF, rad_to_deg((_place * Vector3(1, 0, 1)).angle_to(way)) + OFF_ITS_PLACE)
	_lost = _lost + delta if off or from.length() > ahead * 2.0 + 4.0 or not f.sees(you) else 0.0
	if state == Is.HERE and f.situation == &"fight" and (_lost > lost_for or _leaves_in <= 0.0):
		leave(f)
	var to := you.global_position + _place + Fighters.push_apart(f, f.def.spread) - f.global_position
	if not runs and not off and from.length() < ahead + 1.0 and from.length() > ahead * 0.5:   # (you stand there: it stays where it is, swaying a little)
		to = way.cross(Vector3.UP) * cos(_t * 1.3) * sways * 0.4
	to.y = _high(f, you) - f.global_position.y
	var fast := minf(flat.length() + gains_on_you, fastest)
	var want := (flat + to * 4.0).limit_length(fast)
	if f.move != null and f.move.is_attack() and f.stage == Fighter.Stage.RECOVER:
		want = Vector3(flat.x * waits_for_you, want.y, flat.z * waits_for_you)
	f.velocity = f.velocity.move_toward(want, accel * delta)


# How high its feet are to be: over the floor under it, or up with you.
func _high(f: Fighter, you: Node3D) -> float:
	var low := _under + height * f.size
	return lerpf(low, maxf(low, you.global_position.y + height * f.size - 0.8), goes_up)


# The place before you with room for it: straight ahead, else the nearest way round that is free.
func _look_for_room(f: Fighter, you: Node3D, way: Vector3, runs: bool) -> void:
	var space := f.get_world_3d().direct_space_state
	var eye := you.global_position + Vector3.UP * 1.3
	var best := 0.0
	for a in TRIES:
		var dir := way.rotated(Vector3.UP, deg_to_rad(a))
		var hit := LevelRay.hit(f, space, eye, eye + dir * (ahead + FROM_WALLS))
		var free := ahead if hit.is_empty() else eye.distance_to(hit["position"]) - FROM_WALLS
		if free > best + 0.5:
			best = free
			_place = dir * free + (dir.cross(Vector3.UP) * sin(_t * 1.3) * sways if runs and hit.is_empty() else Vector3.ZERO)
		if free >= ahead * 0.75:
			break
	_place = _off_walls(f, space, eye + _place) - eye
	var over := f.global_position + Vector3.UP * 1.5
	var floor_there := LevelRay.hit(f, space, over, over + Vector3.DOWN * 14.0)
	_under = (floor_there["position"] as Vector3).y if not floor_there.is_empty() else you.global_position.y


# Shut: from here on it's before you again. No room anywhere: it opens where it was.
func _opens_elsewhere(f: Fighter, you: Node3D, way: Vector3, flat: Vector3) -> void:
	state = Is.OPENING
	_left = opens_for
	_leaves_in = f.rng.randf_range(leaves_min, maxf(leaves_max, leaves_min))
	_lost = 0.0
	var space := f.get_world_3d().direct_space_state
	var eye := you.global_position + Vector3.UP * 1.3
	for a: float in TRIES.slice(0, 7):   # (beside you if there's no room before you, never behind you)
		for far: float in [1.0, 0.7, 0.5]:
			var at := _off_walls(f, space, eye + way.rotated(Vector3.UP, deg_to_rad(a)) * ahead * far) - Vector3.UP * 1.3
			if LevelRay.blocked(f, space, eye, at + Vector3.UP * 1.3):
				continue
			var under := LevelRay.hit(f, space, at + Vector3.UP * 1.3, at + Vector3.DOWN * 14.0)
			_under = (under["position"] as Vector3).y if not under.is_empty() else you.global_position.y
			at.y = _high(f, you)
			if not _fits(f, space, at):
				continue
			f.global_position = at
			f.velocity = flat
			f.reset_physics_interpolation()
			_place = at - you.global_position
			_looks_in = LOOKS
			_has_opened(at)
			return
	_has_opened(f.global_position)


func _has_opened(at: Vector3) -> void:
	_opened = at
	Sfx.play_def(opens_sound, at + Vector3.UP * 2.0)


# `at`, moved away from the walls beside it.
func _off_walls(f: Fighter, space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var hit := LevelRay.hit(f, space, at, at + dir * FROM_WALLS)
		if not hit.is_empty():
			at -= dir * (FROM_WALLS - at.distance_to(hit["position"]))
	return at


func _fits(f: Fighter, space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	if f.body.shape == null:
		return true
	if _room == null:
		_room = PhysicsShapeQueryParameters3D.new()
		_room.collision_mask = Layers.SOLID
	_room.shape = f.body.shape.shape
	_room.exclude = [f.get_rid()]
	_room.transform = Transform3D(Basis.from_scale(Vector3.ONE * f.size), at + (f.body.shape.global_position - f.global_position))
	return space.intersect_shape(_room, 1).is_empty()
