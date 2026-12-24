@tool
class_name SpreadDef
extends HitPayload
## Something that spreads over the floor from where a shot lands (ShotDef.spreads; docs/projectiles.md, "What a shot leaves"): blood, rot, frost...
## It creeps out from there, over steps and slopes, round walls and not through them, stays a while and dries up the way it came. Standing in it
## hurts; jumping over it doesn't. What it does to you is the shared HitPayload. A new one = a new file in resources/enemies/spreads/.

## Its name for you ("Killed by: the ... rot").
@export var label := "puddle"
## Its colour. (One you can't parry is always the red of that, like every attack: AttackColors.)
@export var color := Color(0.6, 0.02, 0.05)
## A look of its own (a drawn pool), instead of that plain colour. Empty = the plain colour.
@export var material: Material

@export_group("How it spreads")
## How far it gets from its middle, in metres.
@export_range(0.5, 40.0, 0.5, "or_greater") var reach := 5.0
## How fast it creeps, in metres a second. More = harder to outrun.
@export_range(0.2, 60.0, 0.1) var spreads_at := 4.0
## How uneven its edge is: 0 = nearly round, 1 = ragged, with bits sticking out and some spots coming later (so it takes longer to get all the way).
@export_range(0.0, 1.0, 0.05) var ragged := 0.4
## Seconds every spot of it stays, from when it got there.
@export_range(0.2, 120.0, 0.1) var stays := 5.0

@export_group("When you stand in it")
## Seconds between two hits while you stand in it. (Two puddles of the same kind over each other hit you once, not twice.)
@export_range(0.05, 5.0, 0.05) var hit_every := 0.5
## This high over it you're out of it, in metres. More = you have to jump higher.
@export_range(0.05, 5.0, 0.05) var high := 0.4


func _init() -> void:
	tags = PackedStringArray(["floor"])
	flags = HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE
	damage = 5.0


## The Lab leaves out what does nothing on it: it isn't thrown at you from anywhere, so it can't drag you there; and one with a look of its own has no plain colour.
func lab_leaves_out() -> Array:
	return ["pull"] + (["color"] if material != null else [])
