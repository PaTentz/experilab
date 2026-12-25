class_name AfterDeath
extends Node
## What it still does once it's dead, before it lies there (docs/boss_kit.md, "Feel and dying"): it runs on without its head, it kicks on its back.
## Put it under the fighter, named "AfterDeath"; its body has to be one that stays (KillLook.body). It counts as dead from your hit on, hurts nobody,
## and any hit of yours on it ends this at once: from there on it's a dead body like any other. How it moves meanwhile is its rig's, with the animation named here.

const ROOM := 0.45           ## it bumps into what's nearer than this, metres (times its size)
const STEP := 0.9            ## it runs up and down steps this high, metres

## On: it does this when it dies. Off: it goes limp at once, like the others.
@export var enabled := true
## How long it goes on, in seconds (each time up to a quarter more or less, so a crowd doesn't fall as one). More = more of them about that are dead already.
@export_range(0.1, 15.0, 0.1) var seconds := 2.0

@export_group("After which death")
## Your sword does this to it. Off: the sword cuts it in two, as its Sword kill says.
@export var after_cut := true
## A shot of yours does this to it. Off: it drops where you shot it.
@export var after_shot := true
## Its own shot, sent back at it, does this to it. Off: that's a shot like any other.
@export var after_own_shot := false

@export_group("What comes off")
## The body parts that fly off as it begins, by name.
@export var loses := PackedStringArray()
## How fast they fly the way your hit went, metres per second. 0 = only up.
@export_range(0.0, 40.0, 0.5) var loses_speed := 6.0
## How fast they fly up, metres per second. More = higher, and longer in the air.
@export_range(0.0, 40.0, 0.5) var loses_up := 6.0

@export_group("Running on")
## How fast it runs on, metres per second. 0 = it stays where it is.
@export_range(0.0, 40.0, 0.5) var runs := 0.0
## How much its way winds, degrees a second. 0 = dead straight.
@export_range(0.0, 720.0, 5.0) var wanders := 60.0
## How often it bumps into walls and into the others and runs on another way. One more and it falls over. 0 = at the first.
@export_range(0, 50) var bumps := 3
## How far it knocks the ones it bumps into, metres (light ones further, heavy ones less, very heavy ones not at all). It doesn't hurt them. 0 = they stay where they are.
@export_range(0.0, 10.0, 0.1) var shoves := 1.0

@export_group("How it looks")
## Its animation meanwhile. Empty = it only runs.
@export var animation := &""

var on := false              ## it's doing it now
var _f: Fighter
var _dead: DeadBody
var _left := 0.0
var _t := 0.0
var _way := Vector3.ZERO
var _bumped := 0
var _last: Fighter           # the one it bumped into last: not again right away


## The fighter's own, or null.
static func of(f: Node) -> AfterDeath:
	return f.get_node_or_null("AfterDeath") as AfterDeath


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]}, ["loses", "animation"])
	for setting: String in ["wanders", "bumps", "shoves"]:
		out[setting]["runs"] = [LabKnobs.SOME]
	return out


## Settings that mean nothing on this one.
func lab_leaves_out() -> Array:
	return ["loses_speed", "loses_up"] if loses.is_empty() else []


func _ready() -> void:
	process_physics_priority = 2   # (after its rig has moved)
	set_physics_process(false)


func _exit_tree() -> void:
	if on and is_instance_valid(_dead):   # (its arena is cleared away)
		stops()


## It died of `hit`, going at `speed`, and `dead` is its body: does it do this? False: that hit does to the body what it does to any.
func starts(dead: DeadBody, hit: HitInfo, speed: Vector3) -> bool:
	if not enabled or hit == null or not _is_for(hit):
		return false
	_f = get_parent() as Fighter
	_dead = dead
	_left = seconds * randf_range(0.75, 1.25)
	_t = randf() * 10.0
	var flat := Vector3(speed.x, 0, speed.z)
	_way = flat.normalized() if flat.length() > 1.0 else -_f.global_basis.z
	var along := hit.cut.travel if hit.cut != null else hit.from_dir
	along = Vector3(along.x, 0, along.z).normalized()
	for called in loses:
		dead.loses(called, speed * 0.4 + along * loses_speed + Vector3.UP * loses_up, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0)
	dead.is_moved_by(self)
	on = true
	if animation != &"":
		_f.play_through(animation)
	set_physics_process(true)
	return true


## Seconds it still goes on (0 = it isn't doing it): for its rig, whose knees go soft before it falls.
func left() -> float:
	return maxf(_left, 0.0) if on else 0.0


func _is_for(hit: HitInfo) -> bool:
	if hit.soft or hit.throws != Vector3.ZERO or hit.has("explosive") or hit.has("slam"):
		return false
	if hit.kind == &"parry" and not hit.has("melee"):
		return after_own_shot or after_shot
	return after_cut if hit.cut != null or hit.has("melee") else after_shot


## It's over: from now on its body is a dead one like any other, going as fast as it went.
func stops() -> void:
	if not on:
		return
	on = false
	set_physics_process(false)
	if is_instance_valid(_dead):
		_dead.is_let_go()
	_f.queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_dead) or _dead.is_queued_for_deletion():
		stops()
		return
	_dead.follows(delta)
	_left -= delta
	_t += delta
	if _left <= 0.0 or (runs > 0.0 and not _runs_on(delta)):
		stops()


# One step further. False: it can't any more (nothing under it, or it bumped into something once too often).
func _runs_on(delta: float) -> bool:
	_way = _way.rotated(Vector3.UP, deg_to_rad(wanders) * sin(_t * 2.6) * delta)
	var space := _f.get_world_3d().direct_space_state
	var at := _f.global_position
	var room := ROOM * _f.size
	var go := runs * delta
	var high := at + Vector3.UP * (STEP - 0.05)   # (just under what it can step up: nothing is too low for a wall and too high for a step)
	var wall := Combat.level_hit(space, high, high + _way * (go + room))
	if not wall.is_empty():
		return _bumps_into(wall["normal"] as Vector3)   # (the next step looks along its new way first)
	for o in Fighters.near(at, room * 2.0):
		var off := at - o.global_position
		if o != _f and o != _last and off.dot(_way) < 0.0:
			_last = o
			if not _bumps_into(off):
				return false
			if shoves > 0.0 and o.push.heaviness() < Fighter.too_heavy:
				o.push.drag(-off, shoves / maxf(sqrt(o.push.heaviness()), 0.3))
			return true
	var to := at + _way * go
	var under := Combat.level_hit(space, to + Vector3.UP * STEP, to + Vector3.DOWN * STEP)
	if under.is_empty():   # (over an edge: it runs out into the air, and falls)
		return false
	_f.global_position = under["position"]
	_f.global_rotation.y = lerp_angle(_f.global_rotation.y, atan2(-_way.x, -_way.z), 1.0 - exp(-12.0 * delta))
	return true


# Off what it ran into, another way. False: that was once too often.
func _bumps_into(off: Vector3) -> bool:
	_bumped += 1
	if _bumped > bumps:
		return false
	off.y = 0.0
	if off.length() > 0.01:
		_way = _way.bounce(off.normalized()) if _way.dot(off) < 0.0 else _way
	_way = Vector3(_way.x, 0, _way.z).rotated(Vector3.UP, randf_range(-0.6, 0.6)).normalized()
	return true
