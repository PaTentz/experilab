class_name LastDodge
extends RefCounted
## The last thing you did to get out of the way: a dash, a jump, a slide, and when. An enemy with moves that answer one
## (MoveDef.answers) reads it here, worked out once a tick however many ask. It only knows what you did, seen from outside: never
## your keys, never what you're about to do.

const JUMP_FROM := 3.0   ## up at least this fast as you leave the floor (m/s): a jump, not a bump
const AIR_JUMP := 5.0    ## this much faster up from one tick to the next, in the air: another jump (off a wall, a second one)

var what := &""          ## &"dash", &"jump", &"slide"; empty = nothing yet
var n := 0               ## which one it is, counted up: an enemy answers each once
var at := -1000          ## the tick it began

var dashes := 0          ## how many dashes of theirs are over...
var from := Vector3.ZERO ## ...and the last one: where it started,
var went := Vector3.ZERO ## how far it took them (metres),
var took := 0.0          ## and for how long (seconds)

var _tick := -1              # the last tick it looked, and what they were doing then
var _dashing := false
var _sliding := false
var _floor := true
var _vy := 0.0
var _was := Vector3.ZERO     # where they were a tick ago
var _from := Vector3.ZERO    # the dash they're in: where it started, and the tick
var _from_at := 0

static var _all := {}    # instance id -> LastDodge


static func of(who: Node3D) -> LastDodge:
	var id := who.get_instance_id()
	var d := _all.get(id) as LastDodge
	if d == null:
		for k: int in _all.keys():   # (the ones that are gone)
			if not is_instance_id_valid(k):
				_all.erase(k)
		d = LastDodge.new()
		_all[id] = d
	var now := Engine.get_physics_frames()
	if d._tick != now:
		d._look(who, now)
	return d


## Seconds since it began.
func since() -> float:
	return float(Engine.get_physics_frames() - at) / Engine.physics_ticks_per_second


func _look(who: Node3D, now: int) -> void:
	var body := who as CharacterBody3D
	var seen := _tick >= 0 and now - _tick < 6   # (nobody looked for a while: what it was doing isn't news)
	_tick = now
	var dashing: bool = who.has_method("is_dashing") and who.call("is_dashing")
	var sliding: bool = "sliding" in who and who.get("sliding") == true
	var on_floor := body == null or body.is_on_floor()
	var vy := body.velocity.y if body != null else 0.0
	if seen:
		if _dashing and not dashing:
			dashes += 1
			from = _from
			went = who.global_position - _from
			took = float(now - _from_at) / Engine.physics_ticks_per_second
		if dashing and not _dashing:
			_from = _was
			_from_at = now
			_did(&"dash", now)
		elif sliding and not _sliding:
			_did(&"slide", now)
		elif not dashing and not on_floor and ((_floor and vy > JUMP_FROM) or (not _floor and vy - _vy > AIR_JUMP and vy > JUMP_FROM)):
			_did(&"jump", now)
	_dashing = dashing
	_sliding = sliding
	_floor = on_floor
	_vy = vy
	_was = who.global_position


func _did(w: StringName, now: int) -> void:
	what = w
	n += 1
	at = now
