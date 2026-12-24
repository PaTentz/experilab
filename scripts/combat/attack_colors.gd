class_name AttackColors
extends Resource
## What the colour of an attack tells you, the same for every enemy and boss: red = get out, you can only dodge it;
## anything else you can parry, when it glints white; light blue = a boss lies open: hit it now. One file
## (resources/ui/attack_colors.tres): the enemies' bodies, what they shoot, the glint and the ring round the crosshair
## (ThreatRing) all ask it, by what the hit really is (its flags).

static var LOOK: AttackColors:   # (read when first asked: the file is made of this script)
	get:
		if _look == null:
			_look = BackgroundReader.here("res://resources/ui/attack_colors.tres")
		return _look
static var _look: AttackColors

## An attack you can only dodge: the enemy's whole body and its weapon burn in it from the first moment, so do its shots, and so
## does its mark on the ring.
@export var only_dodge := Color(1.0, 0.02, 0.02)
## An attack you can parry: the glint on what's about to hit you, and its mark on the ring.
@export var parry := Color(1.0, 1.0, 1.0)
## Where a boss is that you can't see: its mark on the ring round the crosshair (ThreatRing), the same for every boss.
@export var boss := Color(0.68, 0.32, 1.0)
## You just got hit from there, on that ring (off unless you turn on its Got Hit Mark).
@export var hit := Color(1.0, 0.86, 0.1)
## A boss you've opened (a parry, or whatever else drops it) lights up in the Open Color all over for exactly as long as it's open, fainter as
## its time runs out; its mark on the ring turns that colour too while you don't see it. Off = only its body tells you.
@export var open_light := true
## A boss that's open: hit it now.
@export var open := Color(0.2, 0.85, 1.0)
## How strongly an open boss lights up at first. More = you see it at once, from far too, less = you see more of the boss under it.
@export_range(0.0, 1.0, 0.05) var open_strength := 0.65
## While one you can parry winds up at you, a thin line of light fills the edge of what will hit you, from its root out, and is full as it
## glints: you see it coming and how soon. Off = only the glint.
@export var edge_light := true
## How bright that line is when it's full. Keep it under the glint: the glint is when you parry.
@export_range(0.05, 1.0, 0.05) var edge_strength := 0.8
## How strongly a body burns while it winds up one you can only dodge. More = you see it at once, less = you see more of the enemy
## under it. 0 = it doesn't burn.
@export_range(0.0, 1.0, 0.05) var burn := 0.55


## Settings that only do something with a switch on (the Lab).
func lab_needs() -> Dictionary:
	return {"open": {"open_light": [true]}, "open_strength": {"open_light": [true]}, "edge_strength": {"edge_light": [true]}}


## You can't parry it (nor guard it, some of them).
static func is_only_dodge(flags: int) -> bool:
	return flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) != 0


## Is a light over a body this colour the red one?
static func is_red(c: Color) -> bool:
	return c.a > 0.0 and c.r > 1.6 * maxf(c.g, c.b)


## A body painted for the pixel look burns in its own drawing (burning_red.gdshaderinc): how red, for a burn this strong. 1 = as it holds with Body Burn
## Strength at 0.55, more = brighter: it flares up, or you want it stronger.
static func painted_red(strength: float) -> float:
	return snappedf(strength / 0.55, 0.04)


## ... and in which colour: Only Dodge Color, as its shader wants it.
static func painted_colour() -> Vector3:
	var c := LOOK.only_dodge.srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


## The colour of a hit with these flags.
static func of(flags: int) -> Color:
	return LOOK.only_dodge if is_only_dodge(flags) else LOOK.parry
