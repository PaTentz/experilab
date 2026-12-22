@tool
@icon("res://assets/editor_icons/enemy_spot.svg")
class_name EnemyGroup
extends Node3D
## A group of enemies out in a level (a level part: scenes/level_kit/enemies/enemy_group.tscn; see
## docs/level_parts.md). It brings its fighters in when its trigger says, and it is their
## encounter: its music while they fight you, what they fired and left cleared when the last one
## dies, and it brings them back later if asked. Its fighters stand at its EnemySpot children
## (in order, round again if more fighters than spots), else in a ring round it.

signal spawned(fighters: Array)   ## its fighters came in
signal cleared                    ## the last of them died

enum Trigger { START, NEAR, CALLED }

const LOOK_EVERY := 0.25   ## how often it checks its trigger (seconds)

## Who comes: one entry per kind of enemy (its scene, its data, how many). A mixed pack = a few
## entries (two walkers and a sniper). Empty = nothing comes.
@export var pack: Array[PackEntry] = []:
	set(v):
		pack = v
		if Engine.is_editor_hint():
			for e in pack:
				if e != null and not e.changed.is_connected(update_configuration_warnings):
					e.changed.connect(update_configuration_warnings)
			update_configuration_warnings()
## When they come: START = when the level starts; NEAR = when a player comes within
## trigger_range; CALLED = only when something calls bring_in() (a door, a switch, a script).
@export var trigger := Trigger.START:
	set(v):
		trigger = v
		update_configuration_warnings()
		if get_parent() is Encounter:   # (it wants its groups set to CALLED)
			get_parent().update_configuration_warnings()
## (NEAR) How close a player has to come (metres). More = they come in sooner, further off.
@export var trigger_range := 30.0
## Never brought in while a player is nearer than this (metres), except the first time with
## NEAR (an ambush). More = they come back further out of your way; 0 = right in front of you.
@export var unseen_range := 15.0
## With no EnemySpot children, they stand in a ring this wide round it (radius, metres).
@export var ring := 3.0
## A spot nearer to a player than this (metres) isn't used if there's another one for the same kind of enemy
## (EnemySpot.slot): nothing comes in on top of you. 0 = every spot, wherever you are.
@export var keep_off := 0.0
## After the last one dies, this many seconds until the group may come back (by its trigger,
## out of your sight). 0 = never: once cleared, it's gone for good.
@export var respawn_after := 0.0
## With a Path3D under the group, they walk it until they notice you (closed: round and round; open: up and back).
## A path under one EnemySpot is walked only by who stands there. This many metres between two of them. 0 = spread evenly along all of it; more = one behind the other, so far apart.
@export_range(0.0, 50.0, 0.5) var round_gap := 0.0
## How many of its fighters come in per physics tick (each is ~1 ms to make). Less = a smaller
## hitch as a big group comes, but the last ones show up a few frames later; more = all at once.
@export_range(1, 20) var per_tick := 3
## Its fight music while any of them fights you (over theirs; a boss phase's own still wins).
## Empty = theirs (or the place's).
@export var music: AudioStream

var fighters: Array[Fighter] = []   ## the ones it brought in this time (living and dead until freed)
var waves := 0                      ## how many times it brought them in
var _ready_again := true            ## it may bring them in (the first time, or its respawn time passed)
var _back_in := 0.0
var _look := 0.0
var _coming: Array = []            # [scene, data] still to bring in (per_tick a tick)
var _count := 0
var _spots: Array[Node3D] = []


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if size() == 0:
		out.append("No enemies in it: add an entry to Pack and give it a Fighter (a scene from scenes/enemies).")
	elif pack.any(func(e: PackEntry) -> bool: return e == null or e.fighter == null):
		out.append("An entry of its Pack has no Fighter: nothing comes for that one.")
	if trigger == Trigger.CALLED and not get_parent() is Encounter and owner != null:
		out.append("Nobody calls it: put it under an Encounter, or choose another Trigger. (Fine if a script calls bring_in().)")
	var at := get_parent()
	while at != null and not at is Level:
		at = at.get_parent()
	if at != null and not (at as Level).wants_nav:
		out.append("Its enemies can't find their way: turn on Wants Nav on the level (the top node).")
	return out


func _ready() -> void:
	_look = randf() * LOOK_EVERY   # (groups don't all look on the same frame)
	if Engine.is_editor_hint():
		set_physics_process(false)
	elif trigger != Trigger.START:
		for e: PackEntry in pack:
			if e != null and e.fighter != null:
				FighterWarmup.get_ready(e.fighter, e.def)


func _physics_process(delta: float) -> void:
	if not _coming.is_empty():
		_bring_some()
		return
	if not _ready_again:
		if _back_in > 0.0 and alive() == 0:
			_back_in -= delta
			if _back_in <= 0.0:
				_ready_again = true
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK_EVERY
	if trigger == Trigger.CALLED:
		return
	var d := _nearest_player()
	if trigger == Trigger.NEAR and d > trigger_range:
		return
	if (waves > 0 or trigger != Trigger.NEAR) and d < unseen_range:
		return   # (not in front of you)
	bring_in()


## Bring its fighters in now (whatever its trigger), unless they're already here.
func bring_in() -> Array[Fighter]:
	var count := size()
	if count == 0 or alive() > 0 or not _coming.is_empty():
		return []
	_ready_again = false
	fighters.clear()
	_spots.clear()
	for c in get_children():
		if c is EnemySpot:
			_spots.append(c)
	_count = count
	for e: PackEntry in pack:
		if e != null and e.fighter != null:
			for k in e.count:
				_coming.append([e.fighter, e.def])
	waves += 1
	_bring_some()   # (the first per_tick now; the rest over the next ticks, see _physics_process)
	return fighters


## The next per_tick of them in; `spawned` once the last is.
func _bring_some() -> void:
	for n in per_tick:
		if _coming.is_empty():
			break
		var e: Array = _coming.pop_front()
		var f := (e[0] as PackedScene).instantiate() as Fighter
		if f == null:
			continue
		if e[1] != null:
			f.def = e[1]
		_place(f, fighters.size(), _count, _spots)
	if _coming.is_empty():
		spawned.emit(fighters)


## How many it brings in (all its entries).
func size() -> int:
	var n := 0
	for e: PackEntry in pack:
		if e != null and e.fighter != null:
			n += e.count
	return n


## One of them in: at its spot (in order, round again), else on the ring.
func _place(f: Fighter, i: int, count: int, spots: Array[Node3D]) -> void:
	f.group_music = music
	add_child(f)
	var at := _spot_for(i, spots) if not spots.is_empty() \
		else global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / float(count)) * (ring if count > 1 else 0.0)
	var path := round_path()
	var own := _round_under(spots[i % spots.size()]) if not spots.is_empty() else null   # (a path under its spot is its alone)
	if path != null or own != null:
		path = own if own != null else path
		var long := path.curve.get_baked_length()
		var along := fposmod(round_gap * i if round_gap > 0.0 else long * i / float(count), long) if own == null else 0.0
		FighterPatrol.put(f, path, along)
		at = path.to_global(path.curve.sample_baked(along))
	f.place_at(at)   # (its home: it walks back here when it gives up)
	f.died.connect(_on_died)
	fighters.append(f)


# Its spot (in order, round again), or, with a player standing too near it, the furthest one like it.
func _spot_for(i: int, spots: Array[Node3D]) -> Vector3:
	var mine: Node3D = spots[i % spots.size()]
	if keep_off <= 0.0:
		return mine.global_position
	var far := func(s: Node3D) -> float:
		var t := Players.nearest_target(s.global_position)
		return s.global_position.distance_to(t.global_position) if t != null else INF
	if float(far.call(mine)) >= keep_off:
		return mine.global_position
	var best := mine
	for s in spots:
		if s.get("slot") == mine.get("slot") and float(far.call(s)) > float(far.call(best)):
			best = s
	return best.global_position + (Vector3.RIGHT * 1.5).rotated(Vector3.UP, i * 2.4)   # (it may be someone else's too)


## The path its fighters walk (the Path3D under it), or null.
func round_path() -> Path3D:
	return _round_under(self)


static func _round_under(n: Node) -> Path3D:
	for c in n.get_children():
		if c is Path3D and (c as Path3D).curve != null and (c as Path3D).curve.point_count > 1:
			return c
	return null


## How many of its fighters are alive.
func alive() -> int:
	var n := 0
	for f in fighters:
		if is_instance_valid(f) and not f.health.is_dead:
			n += 1
	return n


## How many are still to beat: alive, or still on their way in.
func left() -> int:
	return alive() + _coming.size()


## All of them gone, as if they never came: it can bring them in again (its fight starts over).
func take_back() -> void:
	_coming.clear()
	var mine: Array = fighters.filter(func(f: Variant) -> bool: return is_instance_valid(f))
	Volley.clear_all(get_tree(), mine)
	for f: Fighter in mine:
		f.queue_free()
	fighters.clear()
	_ready_again = true
	_back_in = 0.0


func _on_died() -> void:
	if alive() > 0 or not _coming.is_empty():   # (killed before the rest came in: not cleared yet)
		return
	var mine: Array = fighters.filter(func(f: Variant) -> bool: return is_instance_valid(f))
	Volley.clear_all(get_tree(), mine)   # (what they fired and left; an enemy's whose maker is gone goes too)
	if respawn_after > 0.0:
		_back_in = respawn_after
	cleared.emit()


func _nearest_player() -> float:
	var t := Players.nearest_target(global_position)
	return global_position.distance_to(t.global_position) if t != null else INF
