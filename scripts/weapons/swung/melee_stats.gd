@icon("res://assets/editor_icons/weapon_data.svg")
class_name MeleeStats
extends Resource
## A swung weapon's numbers (the hammer, the whip, the chainsaw; not the sword: BladeStats, not your fist: Fist):
## what its Lab section edits. The guns have WeaponStats (fire rate, magazine, spread); a swung weapon has none of
## those, so it gets its own file instead of a section full of knobs that do nothing. Each hit's own damage, push,
## lift and pull are in its swing files (SwingDef); these scale them all.

signal loadout_changed   ## in_loadout was flipped (the Arsenal drops it from your hands if you held it)

@export_group("Loadout")
## This weapon exists in the game. Off: it's gone. No number key (the ones after it move up), not on the wheel or
## in the ring, not on the LOADOUT page, not in the guide; holding it, the first one left comes up. Its settings stay
## here, so you can still tune it.
@export var in_loadout := true:
	set(v):
		if v != in_loadout:
			in_loadout = v
			loadout_changed.emit()

@export_group("Hits")
## Times every hit's damage (1 = as its swing files say). More = every swing hurts more.
@export_range(0.1, 4.0, 0.05) var damage_mult := 1.0
## How fast its swings play (1 = as animated). More = quicker swings and recoveries, less = slower
## and heavier.
@export_range(0.3, 3.0, 0.05) var speed := 1.0
## Seconds after a swing ends in which pressing again goes on to the next swing of the combo
## (later: the combo starts over from its first swing).
@export_range(0.0, 2.0, 0.05) var combo_window := 0.45

@export_group("Charge")
## (A charge action) seconds of holding for a full charge; let go to swing. 0 = no charge.
@export_range(0.0, 3.0, 0.05) var charge_time := 0.0
## (A charge action) damage of a swing let go at once, against a full charge (0.35 = 35%).
@export_range(0.0, 1.0, 0.05) var charge_min := 0.35

@export_group("Moving you")
## How fast you move while swinging (0.6 = 60% of your speed). Less = heavy swings plant you.
@export_range(0.1, 1.0, 0.05) var swing_move_mult := 0.75
## How fast you move while charging (0.5 = half your speed).
@export_range(0.1, 1.0, 0.05) var charge_move_mult := 0.6
## A pull that catches something too heavy to move pulls YOU to it instead, this fast (metres per
## second). 0 = it just doesn't move.
@export_range(0.0, 40.0, 0.5) var pull_you_speed := 0.0
## How much of that pull points up (0 = straight at it, 1 = straight up): a little lifts you over
## the floor so you fly.
@export_range(0.0, 1.0, 0.05) var pull_you_up := 0.25

@export_group("Heat")
## (A held swing: the chainsaw) how fast it heats while it runs, of its heat bar per second (0.2 =
## full in 5 s). Full, it overheats: it stops and can't run until it has cooled right down. 0 = it
## never heats.
@export_range(0.0, 2.0, 0.01) var heat_per_s := 0.0
## How fast it cools when it isn't running, of its heat bar per second (more = back sooner).
@export_range(0.05, 3.0, 0.05) var cool_per_s := 0.5

@export_group("Handling")
## How heavy it feels in your hands: more = it follows your turns and moves slower, swings wider
## and settles later (1 = medium, the sword).
@export_range(0.5, 2.5, 0.05) var handling_weight := 1.0
