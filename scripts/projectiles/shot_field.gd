class_name ShotField
extends Node3D
## The plain enemy shots at one place, by the hundreds: lines in lists (ShotRows, one per kind) instead of a node each, so a storm of them
## costs little (docs/projectiles.md, "Hundreds at once"). They fly, hit, bounce, blast and split as a Shot does: what one meets is settled by
## Shot's own code, on a stand-in that is that shot for a moment. One your fist, guard or blade can reach becomes a real Shot first
## (Projectile.hostile), so everything you do to it is the same too.
##
## Which are plain: `plain()`. The others (flying cuts, one with a look of its own, a ribbon, an egg sack...) are Shots, always.

const HERE := &"shot_field"   # (on the place: its field)

static var on := false        ## off: every shot is a node of its own (the Lab's New Enemy Shots)
static var _all: Array[ShotField] = []   # (every place's)
static var _last_number := 0

var kinds: Array[ShotRows] = []

var _stand_in := StandIn.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _meets: Array = []          # what they met this tick (ShotRows.fly)
var _became: Array[Shot] = []   # became real Shots this tick, before it was their turn to fly
var _owed: Owed                 # what's given back at the end of this tick
var _begun := -1                # the last tick that has begun...
var _flown := -1                # ...and the last one they flew in


## One of them, for as long as something happens to it: Shot's own code runs on it.
class StandIn extends Shot:
	func _enter_tree() -> void:
		pass

	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func place() -> Node:
		return get_parent().get_parent()

	func end(at: Vector3, normal: Vector3, struck: bool) -> void:
		if not ended:
			ended = true
			ShotEnding.play(self, at, normal, struck)


## The first thing in every tick: from now on a new shot waits for the next one, like any new node.
class Opening extends Node:
	var field: ShotField

	func _init(f: ShotField) -> void:
		field = f
		process_physics_priority = -1000000

	func _physics_process(_delta: float) -> void:
		field._begun = Engine.get_physics_frames()


## What a shot that's over holds till the tick is over, as a node does: its place under Max Enemy Shots and its light. And those a fight's end took:
## they still fly this tick.
class Owed extends Node:
	var places := 0
	var lights := 0
	var going: Array = []   ## each [its rows, its slot, its number]

	func _exit_tree() -> void:
		for g: Array in going:
			if (g[0] as ShotRows).key[g[1]] == g[2]:
				(g[0] as ShotRows).end(g[1], true)
		Shot.alive -= places
		for i in lights:
			Projectile.give_back_light()


## The number of the next enemy shot, a node or not: which one was fired first.
static func next_number() -> int:
	_last_number += 1
	return _last_number


## Can a shot of this file be a line in a list? (Asked again every tick: the Lab changes files while they fly.)
static func plain(def: ShotDef) -> bool:
	return def.long <= 0.0 and def.draws <= 0.0 and def.slit == null and def.look == null and def.trail_time <= 0.0 \
		and def.hatches == "" and def.shoot_size <= 0.0 and not def is TossDef and not def is BeamDef


## An enemy's shot fired at `place`, if it's a plain one and they fly together (else false: make a Shot). `aside`, `depth`: as Shot has them.
static func fire(place: Node, def: ShotDef, shooter: Node3D, target: Node3D, from: Vector3, velocity: Vector3, depth := 0, aside := false) -> bool:
	if not on or not plain(def) or Net.online():
		return false
	_of(place)._add(def, shooter, target, from, velocity, depth, aside)
	return true


static func _of(place: Node) -> ShotField:
	var there: Variant = place.get_meta(HERE) if place.has_meta(HERE) else null
	if is_instance_valid(there) and not (there as Node).is_queued_for_deletion():
		return there
	var f := ShotField.new()
	f.name = "ShotField"
	place.add_child(f)
	place.set_meta(HERE, f)
	return f


func _ready() -> void:
	_all.append(self)
	_ray.collision_mask = Layers.SOLID
	add_child(_stand_in)
	add_child(Opening.new(self))


func _exit_tree() -> void:
	_all.erase(self)
	for k in kinds:
		k.gone()
	kinds.clear()


func _add(def: ShotDef, shooter: Node3D, target: Node3D, from: Vector3, velocity: Vector3, depth: int, aside: bool) -> void:
	if (def.circles > 0.0 or def.returns_after > 0.0) and is_instance_valid(shooter) and shooter.get_parent() == get_parent() and shooter.get_index() > get_index():
		get_parent().move_child(self, -1)   # (they go by where it is: after it moved, as a Shot of its would)
		set_physics_process(false)   # (Godot only looks at the order again when somebody comes or goes)
		set_physics_process(true)
	var waits := Engine.is_in_physics_frame() and _begun == Engine.get_physics_frames()   # (fired in the middle of a tick: it flies from the next on)
	_rows_of(def).add(next_number(), from, velocity, shooter, target, depth, aside, _begun if waits else -1)


func _rows_of(def: ShotDef) -> ShotRows:
	var c := def.color if Shot.sendable(def) else AttackColors.LOOK.only_dodge
	for k in kinds:
		if k.same(def, c):
			return k
	for k: ShotRows in kinds.duplicate():   # (its colour or body was changed: the ones from before are gone by now, or go on as they are)
		if k.def == def and k.count == 0:
			k.gone()
			kinds.erase(k)
	kinds.append(ShotRows.new(self, def, c))
	return kinds[-1]


# ---------------------------------------------------------------- one tick

func _physics_process(delta: float) -> void:
	var tick := Engine.get_physics_frames()
	for k in kinds:
		if k.count > 0 and not plain(k.def):   # (the Lab gave it something only a Shot can do)
			for i in k.top:
				if k.key[i] != 0:
					_make_real(k, i)
	_flown = tick
	_became.sort_custom(func(a: Shot, b: Shot) -> bool: return a.number < b.number)
	for s in _became:   # (a new node doesn't fly in the tick it's made: these would have)
		if is_instance_valid(s) and s.is_inside_tree():
			s._physics_process(delta)
	_became.clear()
	var you := PackedVector3Array()
	for p in Players.targets():
		you.append(p.global_position + Vector3.UP * 0.9)
	var space := get_world_3d().direct_space_state
	for k in kinds:
		if k.count > 0:
			k.fly(delta, tick, space, _ray, you, AttackZones.on, _meets)
	if _meets.is_empty():
		return
	_meets.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])   # (the one fired first comes first, as with Shots)
	for m: Array in _meets:
		var k: ShotRows = m[1]
		if k.key[m[2]] == m[0]:   # (still there: what another one did may have ended it)
			_settle(k, m)
	_meets.clear()


# What one met on its way: you, then the level. Shot's own code says what comes of it.
func _settle(k: ShotRows, m: Array) -> void:
	var i: int = m[2]
	var s := _as(k, i)
	if m.size() == 3:
		s.time_up()
		if k.key[i] == m[0]:
			k.end(i)
		return
	var from: Vector3 = m[3]
	var to: Vector3 = m[4]
	var wall: Dictionary = m[5]
	if not s._meets_you(from, to if wall.is_empty() else wall["position"]):
		if wall.is_empty():
			s.global_position = to
		else:
			s._meets_level(wall)
	if k.key[i] != m[0]:   # (what it did took it away)
		return
	if s.ended:
		k.end(i)
		return
	_take_back(k, i, s)
	var bounces := s._bounced > k.bounced[i]
	k.bounced[i] = s._bounced
	k.passed[i] = s.passed if not s.passed.is_empty() else null
	k.show(i, not bounces)   # (it turns as it flies on)


# How it's going, back from the stand-in.
func _take_back(k: ShotRows, i: int, s: Shot) -> void:
	k.at[i] = s.global_position
	k.path[i] = s._path
	k.velocity[i] = s.velocity
	if s.stayed:
		if k.does[i] != ShotRows.Does.STAYS:
			k.does[i] = ShotRows.Does.STAYS
			k.clock[i] = s.waking
			k.side[i] = s.stays_on
			k.held_by[i] = s.held_by
			k.held_at[i] = s.held_at
			k.life[i] = s.life
			k.way_kept[i] = s.way_kept if s.way_kept != Vector3.ZERO else k.way_kept[i]
	elif s.coming_back and k.does[i] != ShotRows.Does.COMES_BACK:
		k.does[i] = ShotRows.Does.COMES_BACK
		k.clock[i] = s._back_at


## (ShotRows) one that stops in the air, or on the floor it ran along, and stays there (ShotDef.stays).
func stops(k: ShotRows, i: int) -> void:
	var s := _as(k, i)
	k.was[i] = k.at[i]
	s.way_kept = s.way()
	s._stay(s.global_position, s.surface, s.lies_on())
	_take_back(k, i, s)
	k.show(i, true)


## (ShotRows) one that stops, or goes on: true while it hangs.
func pauses(k: ShotRows, i: int) -> bool:
	var s := _as(k, i)
	var hangs := s._pauses()
	k.waits[i] = ShotRows.Waits.WENT_ON if s._resumed else ShotRows.Waits.HANGS if s._paused else ShotRows.Waits.NOT_YET
	k.way_kept[i] = s._dir_kept
	k.velocity[i] = s.velocity
	return hangs


# The stand-in is this one now.
func _as(k: ShotRows, i: int) -> Shot:
	_stand_in.ended = false
	_put_into(_stand_in, k, i)
	return _stand_in


# Everything one of them is, but its light and its looks.
func _put_into(s: Shot, k: ShotRows, i: int) -> void:
	s.def = k.def
	s.shooter = k.shooter[i] if is_instance_valid(k.shooter[i]) else null
	s.shooter_lost = typeof(k.shooter[i]) == TYPE_OBJECT and not is_instance_valid(k.shooter[i])
	s.source = s.shooter
	s.target = k.target[i] if is_instance_valid(k.target[i]) else null
	s.depth = k.depth[i]
	s.aside = k.aside[i] != 0
	s.velocity = k.velocity[i]
	s.age = k.age[i]
	s.life = k.life[i]
	s.radius = k.radius[i]
	s.damage = k.damage[i]
	s.speed_k = k.speed_k[i]
	s.passed = k.passed[i] if k.passed[i] != null else {}
	s.global_position = k.at[i]
	s._path = k.path[i]
	s._bounced = k.bounced[i]
	s._paused = k.waits[i] != ShotRows.Waits.NOT_YET
	s._resumed = k.waits[i] == ShotRows.Waits.WENT_ON
	s._dir_kept = k.way_kept[i]
	var does := k.does[i]
	s.circling = k.clock[i] if does == ShotRows.Does.CIRCLES else -1.0
	s.circle_out = k.side[i]
	if s.circling >= 0.0:
		s.spawn_at = k.held_at[i]
	s.coming_back = does == ShotRows.Does.COMES_BACK
	s._back_at = k.clock[i]
	s.stayed = does == ShotRows.Does.STAYS
	s.waking = k.clock[i] if s.stayed else ShotStay.ASLEEP
	s.stays_on = k.side[i] if s.stayed else Vector3.ZERO
	s.surface = k.side[i] if k.def.crawls and does == ShotRows.Does.FLIES else Vector3.ZERO
	s.held_by = k.held_by[i]
	s.held_at = k.held_at[i]
	s.way_kept = k.way_kept[i] if s.stayed else Vector3.ZERO


## What this tick owes (ShotRows.end, leave).
func owed() -> Owed:
	if not is_instance_valid(_owed) or not _owed.is_inside_tree():
		_owed = Owed.new()
		add_child(_owed)
		_owed.queue_free()
	return _owed


## Did they fly already in the tick that is now?
func flew() -> bool:
	return _flown == Engine.get_physics_frames()


# ---------------------------------------------------------------- one becomes a real Shot

func _make_real(k: ShotRows, i: int) -> Shot:
	var s := Shot.new()
	var tick := Engine.get_physics_frames()
	var flies_yet := Engine.is_in_physics_frame() and _begun == tick and _flown != tick
	s.def = k.def
	s.spawn_at = k.at[i]
	s.velocity = k.velocity[i]
	s.number = k.key[i]
	s.unlit = k.light[i] == null
	var now := k.at[i]
	var before := k.was[i] if _flown == tick else now
	var waits := k.born[i] == tick
	var reach: float = (k.light[i] as OmniLight3D).omni_range if k.light[i] != null else 0.0
	k.unlight(i, true)   # (the Shot takes it over)
	get_parent().add_child(s)
	_in_line(s)
	_put_into(s, k, i)
	s.looks_like(k.color, reach, k.way_kept[i])
	var goes := k.going[i] != 0
	k.end(i, true)
	if goes:
		s.queue_free()
	if flies_yet:
		if not waits:
			s.reset_physics_interpolation()   # (it's drawn on its way from here)
			_became.append(s)
	elif not waits:   # (it's drawn on its way from where it was a tick ago, as it was)
		s.global_position = before
		s.reset_physics_interpolation()
		s.global_position = now
	return s


# It stands among the shots of its place as it was fired: what meets several meets the one fired first first.
func _in_line(s: Shot) -> void:
	var place_ := get_parent()
	var before := -1
	for i in range(place_.get_child_count() - 2, -1, -1):
		var other := place_.get_child(i) as Shot
		if other == null or other.number == 0:
			continue
		if other.number < s.number:
			break
		before = i
	if before >= 0:
		place_.move_child(s, before)


## Those within `reach` of `at` become real Shots: something of yours is there to meet them (Projectile.hostile).
static func make_real(at: Vector3, reach: float) -> void:
	for found: Array in _where(func(k: ShotRows, i: int) -> bool: return k.at[i].distance_to(at) <= reach):
		(found[1] as ShotField)._make_real(found[2], found[3])


# ---------------------------------------------------------------- what others ask of them

## Those `which` says yes to (these rows, the slot), as [key, field, rows, slot], the one fired first first.
static func _where(which: Callable) -> Array:
	var out := []
	for f in _all:
		for k in f.kinds:
			if k.count == 0:
				continue
			for i in k.top:
				if k.key[i] != 0 and k.going[i] == 0 and which.call(k, i):
					out.append([k.key[i], f, k, i])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## Those that get to `me` within so many seconds if both go on like this: [its number, where, velocity, can it be sent back, what it flies in].
static func closing(me: Vector3, seconds: float) -> Array:
	var out := []
	for f in _all:
		for k in f.kinds:
			if k.count == 0:
				continue
			var at := k.at
			var velocity := k.velocity
			var key := k.key
			for i in k.top:
				var to := me - at[i]
				if key[i] != 0 and k.going[i] == 0 and to.length_squared() <= velocity[i].dot(to) * seconds:
					out.append([key[i], at[i], velocity[i], Shot.sendable(k.def), f.get_parent()])
	return out


## Those near `me` that are about to go off by themselves (ShotStay.waking): [its number, where, its flags].
static func about_to_go_off(me: Vector3, reach: float) -> Array:
	return _where(func(k: ShotRows, i: int) -> bool:
		return k.does[i] == ShotRows.Does.STAYS and k.clock[i] >= 0.0 and k.at[i].distance_to(me) <= reach).map(func(found: Array) -> Array:
			return [found[0], (found[2] as ShotRows).at[found[3]], (found[2] as ShotRows).def.flags])


## How many of `shooter`'s are on their way to `target`.
static func coming_from(shooter: Node3D, target: Node3D) -> int:
	return _where(func(k: ShotRows, i: int) -> bool:
		return k.shooter[i] == shooter and k.aside[i] == 0 and k.velocity[i].dot(target.global_position - k.at[i]) > 0.0).size()


## All of `shooter`'s are stopped dead (Shot.absorb).
static func absorb_from(shooter: Node3D) -> void:
	for found: Array in _where(func(k: ShotRows, i: int) -> bool: return k.shooter[i] == shooter):
		var k: ShotRows = found[2]
		Shot.puff_absorbed(k.at[found[3]], k.color, 0.8)
		k.end(found[3])


## Those that `which` says yes to (where it is, its size, its file) are popped (Shot.pop). Returns how many.
static func pop(which: Callable) -> int:
	var them := _where(func(k: ShotRows, i: int) -> bool: return which.call(k.at[i], k.radius[i], k.def))
	for found: Array in them:
		var k: ShotRows = found[2]
		Shot.puff_popped(k.at[found[3]], k.color, k.radius[found[3]])
		k.end(found[3])
	return them.size()


## Gone when this tick is over, with nothing to see: all of them, or those of `owners` and of shooters that are gone (Volley.clear_all).
static func clear(owners: Array = []) -> void:
	for found: Array in _where(func(k: ShotRows, i: int) -> bool: return owners.is_empty() or not is_instance_valid(k.shooter[i]) or owners.has(k.shooter[i])):
		(found[2] as ShotRows).leave(found[3])


## What flies now, the one fired first first (tests): each {key, def, at, velocity, age, depth, shooter}.
static func list() -> Array:
	return _where(func(_k: ShotRows, _i: int) -> bool: return true).map(func(found: Array) -> Dictionary:
		var k: ShotRows = found[2]
		var i: int = found[3]
		return {"key": k.key[i], "def": k.def, "at": k.at[i], "velocity": k.velocity[i], "age": k.age[i], "depth": k.depth[i], "shooter": k.shooter[i]})
