class_name HitDef
extends HitPayload
## One hit of a fighter's move (docs/boss_kit.md, 4): which of its hit shapes deals it, and
## what it does when it lands (the shared HitPayload: damage, tags, flags, conditions, push,
## lift, pull). The move's animation switches the shape on and off (strike_on / strike_off);
## while it's on, the shape hits you at most once.

## The name of the HitShape node that deals this hit (an Area3D under the fighter, often on
## the limb that swings, so it follows the animation).
@export var shape := &""


func _init() -> void:
	damage = 15.0
	tags = PackedStringArray(["melee"])
