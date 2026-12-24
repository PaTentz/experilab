class_name InnerBurst
extends Node
## What a fighter holds while it winds an attack up can burst inside it: put this under the fighter. Hurt it
## just then (or send its own shot back into it) and it goes off in there: it breaks, and what flies off hurts
## the other enemies near it. Never you.

signal shown()                 ## (online) friends see it too: show_it() there
signal burst_open(hurt: int)   ## it went off, and this many others were hurt

## It can burst. Off = hurting it in its wind-up is like hurting it any other time.
@export var enabled := true
## The damage it does to itself. More than its health = it always dies of it.
@export_range(0.0, 200.0, 0.5, "or_greater") var own_damage := 20.0
## The damage the pieces do to each enemy near it. 0 = none.
@export_range(0.0, 200.0, 0.5, "or_greater") var damage := 2.5
## How far they reach, in metres.
@export_range(0.0, 40.0, 0.5) var reach := 9.0
## A shot you send back into it (a parry, a punch) bursts it too, whatever it was doing.
@export var by_its_shot := true
## How it looks: its flash, its ring, the pieces that fly. Empty = nothing to see.
@export var look: BurstLook
## Its sound.
@export var sound: SoundDef

var _f: Fighter
var _holding := false
var _gone := false


func _ready() -> void:
	process_physics_priority = 2   # (what it held as this tick ended: the hits of the next one ask)
	_f = get_parent() as Fighter
	if _f != null:
		_f.hit_taken.connect(_on_hit)
	else:
		set_physics_process(false)


## Is it winding up an attack now (what bursts)?
func holding() -> bool:
	return _f != null and _f.situation == &"move" and _f.move != null and _f.move.is_attack() and _f.stage == Fighter.Stage.TELL


func _physics_process(_delta: float) -> void:
	_holding = holding()


func _on_hit(hit: HitInfo, r: HitResult) -> void:
	if not enabled or _gone or r.damage <= 0.0 or hit.soft or hit.kind == &"hazard" or hit.kind == &"condition":
		return
	if _holding or hit.has(FighterStrings.CAUGHT) or (by_its_shot and hit.kind == &"parry"):
		if _f.strings != null:   # (a friend's game runs it, and bursts it. Dead by this hit: you see it now, not when they've heard)
			if r.killed:
				_gone = true
				show_it()
			return
		_gone = true
		go_off.call_deferred(hit)   # (after the hit that did it is done)


func go_off(hit: HitInfo) -> void:
	if not _f.is_inside_tree():
		return
	show_it()
	shown.emit()
	var at := Combat.center(_f)
	var near: Array[Fighter] = []
	for o in Fighters.near(_f.global_position, reach):
		if o != _f and damage > 0.0 and Combat.can_hurt(o) and Combat.reaches(at, o):
			near.append(o)
	if not _f.health.is_dead and own_damage > 0.0:
		_f.receive_hit(_piece(hit, own_damage, at))
	for o in near:
		if is_instance_valid(o) and not o.health.is_dead:
			o.receive_hit(_piece(hit, damage, Combat.closest_point(o, at), (Combat.center(o) - at).normalized()))
	burst_open.emit(near.size())
	_gone = _f.health.is_dead   # (it lived: it can burst again)


## What you see and hear of it, and no more.
func show_it() -> void:
	var at := Combat.center(_f)
	if look != null:
		Fx.kill_burst(at, _f.feel.death_color if _f.feel != null else Color.WHITE, look)
	Sfx.play_def(sound, at, 1.0, _f.voice)


# One piece of it hitting something: yours, like the hit that set it off.
func _piece(from: HitInfo, much: float, at: Vector3, way := Vector3.ZERO) -> HitInfo:
	var h := HitInfo.make(much, way if way != Vector3.ZERO else from.from_dir, "its own note", 0, PackedStringArray(["glass"]))
	h.kind = &"hit"
	h.at = at
	h.by = from.by
	return h


## Settings of its own inside it (Fighter.lab_parts).
func lab_parts() -> Array:
	return Fighter.burst_parts(look, "burst look", "burst pieces")
