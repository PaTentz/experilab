@tool
class_name ReactionDef
extends Resource
## Two things meeting on one body (docs/conditions.md): a condition and another condition
## (wet + shocked: the shock jumps to everything wet around), or a condition and a kind of hit
## (frozen + a heavy hit: it shatters). One .tres each in res://resources/conditions/reactions/,
## listed in the book. Whichever arrives second sets it off.

## Stable, never reused or renamed.
@export var id := &""
@export var title := "Reaction"   ## its name (the codex)
## The word that pops up where it happens ("SHATTER"). Empty: none.
@export var word := ""
@export_multiline var about := ""   ## what it does, in a sentence (the codex)

@export_group("When")
## The body has this condition...
@export var has: ConditionDef
## ...and this one starts on it (or it has this one and `has` starts). Empty: a hit instead.
@export var meets: ConditionDef
## ...or a hit with any of these tags lands on it ("slam", "explosive", "precise"...). Used
## when `meets` is empty.
@export var hit_tags := PackedStringArray()

@export_group("What happens")
@export var removes_has := true     ## the condition that has to be on it ends when this goes off. Off = it stays on
@export var removes_meets := false  ## the second condition (Meets) ends too, or never really starts. Off = it stays on
## This starts on the body (frozen, wet...). Empty: nothing.
@export var adds: ConditionDef
## Damage to the body (times its strength). 0 = none.
@export_range(0.0, 500.0, 1.0, "or_greater") var damage := 0.0
## The hit that set it off does this much more (a critical, a shatter). 1 = the same.
@export_range(1.0, 5.0, 0.05) var hit_mult := 1.0
## Posture damage to the body.
@export_range(0.0, 500.0, 1.0, "or_greater") var posture := 0.0
## Its damage shows as a critical.
@export var crit := false
## It reaches others around the body this far (metres). 0 = only the body.
@export_range(0.0, 30.0, 0.5) var radius := 0.0
## Only those around that have this (wet). Empty: everyone in reach.
@export var reaches_with: ConditionDef
## What those it reaches get (shocked). Empty: only the damage below.
@export var reaches_give: ConditionDef
## Damage to each one it reaches.
@export_range(0.0, 500.0, 1.0, "or_greater") var reach_damage := 0.0
## Something left where it happened: a cloud of steam, burning ground (a scene). Empty: nothing.
@export var leave: PackedScene

@export_group("Look")
@export var color := Color(1, 1, 1)   ## its colour: the word that pops up, the ring that bursts out, the line a chain draws
@export var sound := ""   ## played where it happens (a sound in the Sfx bank)
## A ring of its colour bursts out (the size of its reach, or 1.5 m).
@export var burst := true
## How that ring looks, its own (a RingLook file: resources/fx/reaction_rings/). Empty: the plain one.
@export var ring: RingLook


func label() -> String:
	return title if title != "" else String(id)


## (The Lab) Its settings that do nothing on this one: only a hit can be made stronger, only a second condition can end.
func lab_leaves_out() -> Array:
	return ["hit_mult"] if meets != null else ["removes_meets"]


## (The Lab) What a setting does, with the names of its own two conditions.
func lab_knob_doc(setting: String) -> String:
	var ends: ConditionDef = {"removes_has": has, "removes_meets": meets}.get(setting)
	return "%s ends when this goes off. Off = it stays on" % ends.label() if ends != null else ""


func _validate_property(property: Dictionary) -> void:
	if Engine.is_editor_hint() and property["name"] == "hit_tags":
		TagBook.suggest_hit_tags(property)
