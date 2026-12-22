@tool
@icon("res://assets/editor_icons/shot_data.svg")
class_name StabDef
extends HitPayload
## Blades (or anything) that come up out of the floor in a line across where you'll be (docs/boss_kit.md, "Shots, floor blades and burning lines"): the floor burns in the
## colour of what you can only dodge (AttackColors) where they'll come, filling up until they do. A move sends one from its animation:
## stab(0). What it does when it lands is the shared HitPayload. Jump out, or be somewhere else.

@export_group("Where")
## How many in the line.
@export_range(1, 30) var count := 5
## Metres from one to the next.
@export_range(0.2, 10.0, 0.1) var spacing := 2.0
## How far from its middle each one hurts, metres. More = harder to slip between.
@export_range(0.2, 5.0, 0.05) var radius := 1.0
## How high they reach, metres: a jump over this is out of it.
@export_range(0.3, 10.0, 0.1) var height := 2.4

@export_group("When")
## Seconds the floor burns before the first comes up. More = more time to get out.
@export_range(0.1, 5.0, 0.05) var warn := 0.5
## Seconds from one to the next along the line (the way you're going). 0 = all at once.
@export_range(0.0, 1.0, 0.01) var every := 0.05
## Seconds they can hurt you as they come up.
@export_range(0.02, 1.0, 0.01) var hurts_for := 0.12
## Seconds they stay up after that; then they sink back.
@export_range(0.0, 5.0, 0.05) var stays := 0.25

@export_group("Look and sound")
## What comes up: its point along -Z, its root at its origin.
@export var mesh: Mesh
## The sound as the floor starts burning.
@export var warn_sound: SoundDef
## The sound of each coming up.
@export var up_sound: SoundDef
