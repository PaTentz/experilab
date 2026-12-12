class_name HitDef
extends Resource
## One hit of a fighter's move (docs/boss_kit.md, 4): which of its hit shapes deals it, how
## much it hurts, what it is and what it allows. The move's animation switches the shape on
## and off (strike_on / strike_off); while it's on, the shape hits you at most once.

## The name of the HitShape node that deals this hit (an Area3D under the fighter, often on
## the limb that swings, so it follows the animation).
@export var shape := &""
## Damage to you. For a sense of scale: a light hit 8-12% of your health, a medium one
## 20-30%, a heavy one 40-60% (never a one-shot from full).
@export var damage := 15.0
## What the hit IS, in the shared language: "melee" (a blade or a fist: your guard answers
## it as a cut), "heavy", "fire"... Your side reads these words, never the move's name.
@export var tags := PackedStringArray(["melee"])
## What it allows. Can't dodge: the dash's perfect dodge doesn't get you out of it. Can't
## block: the guard lets it straight through (a grab). Can't parry: the guard only ever
## blocks it, a perfect guard doesn't send it back.
@export_flags("Can't dodge", "Can't block", "Can't parry") var flags := 0
## Extra shove when it lands, in metres per second, away from the fighter (0 = only the
## usual flinch). More = it throws you back further.
@export var knockback := 0.0
## Conditions it builds up on you when it lands (burning, wet...: docs/conditions.md), and how
## much each (a condition's meter is about 100 on you; more = it starts sooner).
@export var builds: Dictionary[ConditionDef, float] = {}
