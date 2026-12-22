@icon("res://assets/editor_icons/piece.svg")
class_name ArenaPiece
extends AnimatableBody3D
## A part of a fight arena that breaks or changes (docs/boss_kit.md, "Arenas"): cover your hits (or
## its fighter's) wear down, a pillar, a floor that falls. Its looks and shapes are its
## children. Use them sparingly: an arena is mostly still, so the few things that change
## are read as big moments.
## An arena event (its Events animation) can call break_now() or set_there(false/true).

signal broke(piece: ArenaPiece)

## Your hits wear it down and break it (cover that doesn't last forever).
@export var breakable := false
## How much damage breaks it.
@export var max_health := 75.0
## Only hits with one of these tags count ("explosive": only explosions break it). Empty = any.
@export var break_tags := PackedStringArray()
## An arena event fired when it breaks (another piece falls with it, the light changes);
## empty = none.
@export var event_on_break := ""

var health := 0.0
var is_broken := false


func _ready() -> void:
	health = max_health
	add_to_group("arena_pieces")


## Your hits (Combat.strike: a HitInfo).
func receive_hit(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	r.prop = true
	if not breakable or is_broken:
		return r
	if not break_tags.is_empty() and not Array(break_tags).any(func(t: String) -> bool: return hit.has(t)):
		r.armored = true
		return r
	r.damage = hit.amount
	health -= hit.amount
	if health <= 0.0:
		break_now()
	return r


## The old way in (anything that calls take_hit directly).
func take_hit(amount: float, at: Vector3) -> HitResult:
	return receive_hit(Combat.hit_info(&"hit", amount, at))


## It breaks now: gone (looks and shapes), a burst, its event.
func break_now() -> void:
	if is_broken:
		return
	is_broken = true
	Fx.kill_burst(global_position + Vector3.UP, Color(0.6, 0.58, 0.55), Fx.breaking_cover_burst)
	set_there(false)
	broke.emit(self)
	if event_on_break != "":
		var a := FightArena.of(self)
		if a != null:
			a.fire(event_on_break)


## There or gone (looks and collision together).
func set_there(on: bool) -> void:
	visible = on
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)
