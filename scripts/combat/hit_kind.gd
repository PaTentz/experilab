@tool
@icon("res://assets/editor_icons/hit_data.svg")
class_name HitKind
extends Resource
## A way a hit of yours lands: a shot, a punch or cut, a hook punch, a slam, a parried shot
## (resources/hit_kinds/, one file each; HitKinds finds them). Everything that tells hits apart
## reads it here, so a new kind (a kick, a throw) is a new file, not edits in five scripts.

## Its name in code: what Combat.strike is called with (&"punch").
@export var id := &""
## Its name in plain words (codex, Lab, weapon effects).
@export var title := ""
## More than one, in plain words ("cuts and punches"). Empty: the title.
@export var plural := ""
## Words it adds to what the hit is ("melee", "hook", "slam"...): enemies, conditions and
## weapon effects answer these.
@export var tags := PackedStringArray()
## Targets that aren't on the fight kit: the first of these methods it has gets the hit
## (amount, where), in order; none of them: take_hit. ("take_hook_punch", "take_punch")
@export var answers := PackedStringArray()
## The kill feed and score names it this (a slam: "slam"). Empty: the weapon dealing it.
@export var score_name := ""
## The verb it is for the style meter's freshness and its "hit" moves ("hook", "slam", "parry").
## Empty: the weapon action that dealt it.
@export var style_verb := ""
## Its verb only counts when no weapon deals it (a punch: a swung blade lands as a punch too,
## and that one is the blade's action).
@export var verb_only_bare := false
## Does it count as a style "hit" move of its own (a hook, a slam, a parry)?
@export var style_move := false
## A body hit (the Consultant says oof, not a squeak).
@export var rough := false


func _validate_property(property: Dictionary) -> void:
	if Engine.is_editor_hint() and property["name"] == "tags":
		TagBook.suggest_hit_tags(property)
