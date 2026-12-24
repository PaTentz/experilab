class_name HatchedInside
extends Node
## Its own egg sack sent back into it hatches in there: what comes out eats it from inside while it lies open. Put this
## under a fighter whose shots hatch (ShotDef "Hatching").

signal shown     ## (online) friends see it too: show_it() there
signal hatched   ## a sack came back into it

## Off = a sack sent back into it is only a hit, like any other.
@export var enabled := true
## The damage they do to it in there, all bites together. It lies open meanwhile, and its mouth is soft, so it counts for more.
@export_range(0.0, 200.0, 0.5, "or_greater") var damage := 2.5
## How many bites that is.
@export_range(1, 60) var bites := 12
## Seconds they're at it.
@export_range(0.1, 10.0, 0.1) var lasts := 2.2
## Seconds it lies open, from when the sack lands in it.
@export_range(0.0, 15.0, 0.1) var open_for := 3.4
## What flies out of it at each bite. Empty = nothing to see.
@export var look: BurstLook
## The sound of a bite.
@export var sound: SoundDef
## The sack landing in it.
@export var splash: SoundDef
## What you see of them meanwhile (a node of its body, hidden otherwise).
@export var young: NodePath
## Where they come out of it.
@export var mouth: NodePath

var _f: Fighter
var _left := 0
var _wait := 0.0
var _by: Player
var _young: Node3D
var _mouth: Node3D


func _ready() -> void:
	_f = get_parent() as Fighter
	_young = get_node_or_null(young) as Node3D
	_mouth = get_node_or_null(mouth) as Node3D
	if _young != null:
		_young.visible = false
	set_physics_process(false)


## Are they eating it now?
func busy() -> bool:
	return _left > 0


## One of its own sacks came back into it (Shot), sent by `by`.
func back_in(by: Player) -> void:
	if not enabled or _f == null or _f.health.is_dead:
		return
	_by = by
	_f.fall_open(open_for)
	Telemetry.count("hatched_inside")
	show_it()
	shown.emit()
	hatched.emit()


## They're in there and eat: what you see and hear of it. (The bites hurt it only where its own game runs it.)
func show_it() -> void:
	_left = bites
	_wait = 0.25
	if _young != null:
		_young.visible = true
	Sfx.play_def(splash, _at(), 1.0, _f.voice)
	set_physics_process(true)


func _at() -> Vector3:
	return _mouth.global_position if _mouth != null else Combat.center(_f)


func _physics_process(delta: float) -> void:
	if _f.health.is_dead:
		_stop()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if _left <= 0:
		_stop()
		return
	_left -= 1
	_wait += lasts / bites
	var at := _at()
	if look != null:
		Fx.kill_burst(at, _f.feel.death_color if _f.feel != null else Color.WHITE, look)
	Sfx.play_def(sound, at, 1.0, randf_range(0.8, 1.25))
	if _f.strings != null:
		return
	var h := HitInfo.make(damage / bites, Vector3.UP, "its own young", 0)
	h.kind = &"hit"
	h.at = at
	h.by = _by if is_instance_valid(_by) else null
	_f.receive_hit(h)


func _stop() -> void:
	_left = 0
	if _young != null:
		_young.visible = false
	set_physics_process(false)


## Settings of its own inside it (Fighter.lab_parts).
func lab_parts() -> Array:
	return Fighter.burst_parts(look, "hatched bite", "hatched bite sparks")
