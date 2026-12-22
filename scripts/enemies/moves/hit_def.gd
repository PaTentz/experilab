@tool
class_name HitDef
extends HitPayload
## One hit of a fighter's move (docs/boss_kit.md, "Hits"): which of its hit shapes deals it, and
## what it does when it lands (the shared HitPayload: damage, tags, flags, conditions, push,
## lift, pull). The move's animation switches the shape on and off (strike_on / strike_off);
## while it's on, the shape hits you at most once.

## The name of the HitShape node that deals this hit (an Area3D under the fighter, often on
## the limb that swings, so it follows the animation).
@export var shape := &""
## Still in it, it hits you again after this many seconds, for as long as it's on (a beam, a fire): those only hurt, they
## don't shove you. 0 = once each time it's on.
@export_range(0.0, 5.0, 0.05) var again_after := 0.0


func _init() -> void:
	# A hit of a move is "melee" unless its file says otherwise: that's what your parry meets. Adding a word ("heavy")? Keep "melee" beside it.
	# (Never a number here: Godot leaves out of a saved file what equals HitPayload's own default, so a
	# hit saved at 10 damage would come back as this one's.)
	tags = PackedStringArray(["melee"])
