class_name HudLook
extends Resource
## The look of everything drawn over the game and of the menus' accents, in one file
## (resources/ui/hud_look.tres; UiStyle reads it): colours that each mean one thing, the three
## text sizes and the outline. Change a colour here and every HUD part that means it follows.

@export_group("Menus")
## Titles, a focused button's glow, your best.
@export var gold := Color(1.0, 0.85, 0.3)
## The deep purple behind gold text (outlines).
@export var ink := Color(0.2, 0.05, 0.3)
## Cool accents: online, highlights.
@export var cyan := Color(0.3, 0.95, 1.0)
## Hints and secondary lines in menus.
@export var dim_text := Color(1, 1, 1, 0.55)

@export_group("What colours mean")
## Your dashes (the ring round the crosshair, the box at the bottom left) and the frame round the screen on a perfect dodge.
@export var move := Color(0.3, 0.95, 1.0)
## The small ammo number by the crosshair when the magazine runs low. (The heal flask has its own colour.)
@export var use := Color(1.0, 0.68, 0.22)
## Danger: your health when it's nearly gone, the ammo number when it's nearly empty, "no ammo", a jammed reload, the end of the
## health bar you can't heal back.
@export var danger := Color(1.0, 0.27, 0.3)
## A perfect reload: the ammo number after it, the word "perfect", and the gold part of the reload bar at the bottom left. (The ring round
## the crosshair has its own: Sweet Spot Color. Coins and your best on the death screen don't use it.)
@export var reward := Color(1.0, 0.84, 0.32)
## Plain information at the bottom left: the ammo number, the weapon in your hands in the list, the mark on the reload bar.
@export var info := Color(1, 1, 1, 0.92)
## The dimmer words at the bottom left: the weapon's name, the magazine's size, the heal key, the other weapons in the list.
@export var dim := Color(1, 1, 1, 0.5)
## Your health while it's fine (it turns the danger colour when low).
@export var health := Color(0.42, 1.0, 0.6)
## Your health on its way down, between fine and nearly dead.
@export var health_hurt := Color(1.0, 0.85, 0.25)
## The light backing behind grouped HUD parts (the bottom-left panel).
@export var panel := Color(0.04, 0.03, 0.08, 0.42)

@export_group("Text")
## Labels, hints, names (pixels).
@export_range(8, 40) var small := 13
## Numbers you read (health), the death screen's lines.
@export_range(8, 60) var mid := 16
## The number you check most (ammo), titles.
@export_range(8, 96) var big := 28
## The colour of the outline round text over the game. More solid = reads better on busy ground, looks heavier.
@export var outline := Color(0, 0, 0, 0.85)
## How thick that outline is, in pixels (read once, as the game starts).
@export_range(0, 12) var outline_px := 4


## In the Lab (LabKnobs): the ammo numbers and the reload's colours need ammo that runs out; the low ammo number, all that takes `use`, can be off.
func lab_needs() -> Dictionary:
	return {"use": {"Ammo/endless": [false], "HUD/low_ammo_at": [LabKnobs.SOME]}, "reward": {"Ammo/endless": [false]}}
