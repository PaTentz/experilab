class_name HangMover
extends Mover
## A fighter that hangs from whatever is above it on a rope of its own (docs/boss_kit.md, 4): it goes
## anywhere under a ceiling, keeping itself over you. Its rope cut, or knocked down, it falls; after an
## attack it stays on the floor until its opening is over, then pulls itself back up.

@export var hang := 6.5        ## how high over you it hangs, metres. More = more time to get away as it drops, harder to notice
@export var accel := 24.0      ## how fast it gets up to speed and stops, metres per second per second
@export var climb := 13.0      ## how fast it pulls itself up and lets itself down, metres per second
@export var rope_length := 40.0   ## the longest its rope can be, metres (no ceiling that near: it hangs from the dark)
@export var rope: NodePath     ## the body part that is its rope: broken, it falls until it's whole again

const ROOM := 2.6              ## it stays at least this far (metres) under the ceiling

var anchor := Vector3.ZERO     ## where its rope holds on
var way := AirPath.Way.new()   ## its way round what's between it and over you
var _part: BodyPart


func _ready() -> void:
	_part = get_node_or_null(rope) as BodyPart


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	_find_anchor(f)
	if _loose(f):
		super.hold(f, delta)
		return
	var over := AirPath.over(f as Fighter, goal, hang, ROOM)
	goal = way.next(f as Fighter, over, delta + _since)
	_since = 0.0
	var flat := Vector3(goal.x - f.global_position.x, 0.0, goal.z - f.global_position.z)
	var want := flat.limit_length(1.0) * speed if flat.length() > 0.15 else Vector3.ZERO
	f.velocity.x = move_toward(f.velocity.x, want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, accel * delta)
	_want = want
	_left = flat.length() - 0.15 if want != Vector3.ZERO else INF
	_height = minf(goal.y, anchor.y - (ROOM if not way.detour else 1.0))
	var up := _height - f.global_position.y
	if not way.detour and f.is_on_wall() and flat.length() > 1.0:   # (something in its way: over it if there's room, else under)
		up = climb if anchor.y - f.global_position.y > ROOM + 0.5 else -climb
	f.velocity.y = move_toward(f.velocity.y, clampf(up * 4.0, -climb, climb), 60.0 * delta)


var _want := Vector3.ZERO   # (how it goes now: keep_going keeps to it)
var _left := 0.0            # (metres until it has to think again)
var _height := 0.0          # (how high it hangs now)
var _since := 0.0           # (seconds it kept going: its path's clock runs on)

func keep_going(f: CharacterBody3D, delta: float) -> bool:
	if _left <= 0.0 or _loose(f) or f.is_on_wall():   # (something in its way: over it or under it, drive)
		return false
	_left -= Vector2(f.velocity.x, f.velocity.z).length() * delta
	_since += delta
	f.velocity.x = move_toward(f.velocity.x, _want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, _want.z, accel * delta)
	f.velocity.y = move_toward(f.velocity.y, clampf((_height - f.global_position.y) * 4.0, -climb, climb), 60.0 * delta)
	return true


func hold(f: CharacterBody3D, delta: float) -> void:
	_left = 0.0   # (it thinks on)
	_find_anchor(f)
	if _loose(f):
		super.hold(f, delta)
		return
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * 1.5 * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * 1.5 * delta)
	f.velocity.y = move_toward(f.velocity.y, 0.0, 60.0 * delta)


func fall(f: CharacterBody3D, delta: float) -> void:
	if _loose(f):
		super.fall(f, delta)


func flies_at() -> float:
	return hang


func airborne(f: CharacterBody3D) -> bool:
	return _loose(f) and not f.is_on_floor()


func cut() -> bool:
	return _part != null and _part.is_broken


# Nothing holds it up now: its rope is cut, it's knocked down, or it just dropped on you.
func _loose(f: CharacterBody3D) -> bool:
	return cut() or spent(f)


# The ceiling right over it.
func _find_anchor(f: CharacterBody3D) -> void:
	var from := f.global_position + Vector3.UP * 1.6
	var hit := FighterLeaps.level_hit(f as Fighter, f.get_world_3d().direct_space_state, from, from + Vector3.UP * rope_length)
	anchor = hit["position"] if not hit.is_empty() else from + Vector3.UP * rope_length
