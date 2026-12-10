class_name FightArena
extends Node3D
## A fight's arena (docs/boss_kit.md, 4), designed with its fighter: the root of an arena
## scene. Its geometry, its ArenaSpots (where you start, where fighters come in, perches,
## cover...), its ArenaPieces (what breaks or changes), and its events:
##
##   Events   an AnimationPlayer: each animation is a named arena event ("floor_falls",
##            "lights_out") - pieces move, lights change, spots switch on and off, on the
##            timeline, like a move. A fighter's phase fires them (PhaseDef.events), a
##            breaking piece can too (ArenaPiece.event_on_break).
##
## Its fighters come in at its SPAWN spots when it starts (fighters, in order); fighters
## already placed in the scene stay as they are.

signal event_fired(event: String)

## Fighters that come in at its SPAWN spots, in order.
@export var fighters: Array[PackedScene] = []

var _events: AnimationPlayer


func _ready() -> void:
	add_to_group("fight_arenas")
	_events = get_node_or_null("Events") as AnimationPlayer
	var spawn := spots(ArenaSpot.Kind.SPAWN)
	for i in mini(fighters.size(), spawn.size()):
		if fighters[i] == null:
			continue
		var f := fighters[i].instantiate() as Node3D
		add_child(f)
		f.global_transform = spawn[i].global_transform
	for f in find_children("*", "Fighter", true, false):
		_hook(f)


func _hook(f: Node) -> void:
	if f.has_signal("phase_event") and not f.is_connected("phase_event", fire):
		f.connect("phase_event", fire)


## The arena around `n` (it sits inside one), or null.
static func of(n: Node) -> FightArena:
	var p := n.get_parent()
	while p != null:
		if p is FightArena:
			return p
		p = p.get_parent()
	return null


## Its spots of this kind that are switched on, in scene order.
func spots(kind: int) -> Array[ArenaSpot]:
	var out: Array[ArenaSpot] = []
	for s in find_children("*", "ArenaSpot", true, false):
		var a := s as ArenaSpot
		if a.kind == kind and a.active:
			out.append(a)
	return out


## The spot of this kind for `who` standing at `from`: "nearest", "farthest" or "random"
## (`rng`); one another fighter stands on is skipped. Null if none.
func pick_spot(kind: int, from: Vector3, how := "nearest", who: Node = null, rng: RandomNumberGenerator = null) -> ArenaSpot:
	var free := spots(kind).filter(func(s: ArenaSpot) -> bool: return s.taken_by == null or s.taken_by == who or not is_instance_valid(s.taken_by))
	if free.is_empty():
		return null
	if how == "random":
		return free[(rng.randi() if rng != null else randi()) % free.size()]
	free.sort_custom(func(a: ArenaSpot, b: ArenaSpot) -> bool: return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	return free[0] if how != "farthest" else free[-1]


## An arena event: plays its animation in Events (if it has one). Each event happens once
## (a floor only falls once) unless `again`.
func fire(event: String, again := false) -> void:
	if not again and has_meta("fired_" + event):
		return
	set_meta("fired_" + event, true)
	if _events != null and _events.has_animation(event):
		_events.play(event)
	event_fired.emit(event)


## Has this event happened?
func fired(event: String) -> bool:
	return has_meta("fired_" + event)
