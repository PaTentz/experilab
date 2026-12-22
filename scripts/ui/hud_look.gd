@icon("res://assets/editor_icons/look_data.svg")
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
## Movement: dash, grapple, perfect dodge.
@export var move := Color(0.3, 0.95, 1.0)
## Things you use up: the heal flask, explosives.
@export var use := Color(1.0, 0.68, 0.22)
## Danger and damage: low health, low ammo, hits on you.
@export var danger := Color(1.0, 0.27, 0.3)
## Rewards: coins, the finisher, your best.
@export var reward := Color(1.0, 0.84, 0.32)
## Plain information.
@export var info := Color(1, 1, 1, 0.92)
## Secondary information (dimmer).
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
## The outline round text over the game: its colour and thickness (pixels). Thicker = reads
## better on busy ground, looks heavier.
@export var outline := Color(0, 0, 0, 0.85)
@export_range(0, 12) var outline_px := 4
