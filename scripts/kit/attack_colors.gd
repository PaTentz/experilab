class_name AttackColors
extends Resource
## What the colour of an attack tells you, everywhere (the user, 2026-12-18: "its clear what is what"): red = get out, you can
## only dodge it; anything else you can parry, when it glints white. One file (resources/ui/attack_colors.tres): the enemies'
## bodies, what they shoot, the glint and the ring round the crosshair (ThreatRing) all ask it, by what the hit really is (its flags).

static var LOOK: AttackColors:   # (read when first asked: the file is made of this script)
	get:
		if _look == null:
			_look = load("res://resources/ui/attack_colors.tres")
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
## How strongly a body burns while it winds up one you can only dodge. More = you see it at once, less = you see more of the enemy
## under it. 0 = it doesn't burn.
@export_range(0.0, 1.0, 0.05) var burn := 0.55


## You can't parry it (nor guard it, some of them).
static func is_only_dodge(flags: int) -> bool:
	return flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) != 0


## The colour of a hit with these flags.
static func of(flags: int) -> Color:
	return LOOK.only_dodge if is_only_dodge(flags) else LOOK.parry
