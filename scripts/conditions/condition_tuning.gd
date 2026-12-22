class_name ConditionTuning
extends Node
## The Lab's Status effects tab (docs/conditions.md): the numbers every condition shares. They live on Conditions
## (their normal values too); these read and write them there. Each condition and reaction has its own section next to
## this one (its file's numbers).

@export var conditions_on: bool:   ## conditions build up and start (off: nothing new starts; what's on runs out). Turn off to feel the fight without them
	get: return Conditions.on
	set(v): Conditions.on = v

@export_group("On you")
@export_range(0.0, 2.0, 0.05) var on_you: float:   ## how strong conditions are on you (how much they hurt, how long they last) compared with on an enemy: 1 = the same, less = they bother you less
	get: return Conditions.on_you
	set(v): Conditions.on_you = v
@export_range(0.25, 5.0, 0.05) var your_meters: float:   ## how much it takes to start a condition on you: more = it takes longer to set you burning or freeze you, less = you catch things quickly
	get: return Conditions.you_meter
	set(v): Conditions.you_meter = v
@export_range(0.0, 1.0, 0.05) var own_reactions: float:   ## how much your own reactions hurt you (your shock jumping through the water you stand in): 0 = never, 1 = as much as an enemy's
	get: return Conditions.own_reactions
	set(v): Conditions.own_reactions = v

@export_group("Enemy tiers")
@export_range(0.1, 10.0, 0.05) var normal_meters: float:   ## how much it takes to start a condition on a normal enemy (times each condition's meter): less = almost the first hit does it
	get: return Conditions.tier_meter[0]
	set(v): Conditions.tier_meter[0] = v
@export_range(0.1, 10.0, 0.05) var strong_meters: float:   ## the same for a stronger enemy
	get: return Conditions.tier_meter[1]
	set(v): Conditions.tier_meter[1] = v
@export_range(0.1, 10.0, 0.05) var mini_boss_meters: float:   ## the same for a mini-boss
	get: return Conditions.tier_meter[2]
	set(v): Conditions.tier_meter[2] = v
@export_range(0.1, 10.0, 0.05) var boss_meters: float:   ## the same for a boss: more = you have to really work to freeze or burn it
	get: return Conditions.tier_meter[3]
	set(v): Conditions.tier_meter[3] = v
@export_range(0.0, 2.0, 0.05) var normal_strength: float:   ## how strong conditions are on a normal enemy (damage, how long they last)
	get: return Conditions.tier_strength[0]
	set(v): Conditions.tier_strength[0] = v
@export_range(0.0, 2.0, 0.05) var strong_strength: float:   ## the same for a stronger enemy
	get: return Conditions.tier_strength[1]
	set(v): Conditions.tier_strength[1] = v
@export_range(0.0, 2.0, 0.05) var mini_boss_strength: float:   ## the same for a mini-boss
	get: return Conditions.tier_strength[2]
	set(v): Conditions.tier_strength[2] = v
@export_range(0.0, 2.0, 0.05) var boss_strength: float:   ## the same for a boss: less = it shakes conditions off sooner (a freeze is shorter)
	get: return Conditions.tier_strength[3]
	set(v): Conditions.tier_strength[3] = v

@export_group("Control (frozen, shocked, launched)")
@export_range(0.0, 3.0, 0.05) var control_grow: float:   ## each control condition that lands makes the next one this much harder to build (0.75 = 75% more each time): more = you can't lock anything down for long
	get: return Conditions.control_grow
	set(v): Conditions.control_grow = v
@export_range(1, 10) var control_limit: int:   ## after this many in a row, none can land for a while
	get: return Conditions.control_limit
	set(v): Conditions.control_limit = v
@export_range(0.0, 30.0, 0.5) var control_rest: float:   ## that while, in seconds after the last one ends: more = longer windows where it can't be frozen or stopped
	get: return Conditions.control_rest
	set(v): Conditions.control_rest = v
@export_range(1.0, 60.0, 1.0) var control_window: float:   ## control conditions further apart than this (seconds) don't count as in a row
	get: return Conditions.control_window
	set(v): Conditions.control_window = v

@export_group("Limits")
@export_range(0.05, 1.0, 0.05) var speed_floor: float:   ## the slowest conditions can make anything when many slow it at once (frozen still stops it)
	get: return Conditions.speed_floor
	set(v): Conditions.speed_floor = v
@export_range(1.0, 5.0, 0.1) var taken_cap: float:   ## the most "takes more damage" conditions can add up to (2.5 = two and a half times)
	get: return Conditions.taken_cap
	set(v): Conditions.taken_cap = v
@export_range(0, 6) var chain_depth: int:   ## how many jumps a reaction can make from body to body (a shock through a line of wet enemies): more = longer chains
	get: return Conditions.chain_depth
	set(v): Conditions.chain_depth = v
@export_range(0.0, 5.0, 0.1) var reaction_rest: float:   ## the same reaction can't go off on the same body again sooner than this (seconds)
	get: return Conditions.reaction_rest
	set(v): Conditions.reaction_rest = v

@export_group("Looks")
@export var show_build_up: bool:   ## an enemy shows each condition building up on it as a small ring right of its health bar, filling round (the assault rifle's rattle, burning about to start). Off: you only see a condition once it starts
	get: return Conditions.show_meters
	set(v): Conditions.show_meters = v

@export_group("Test")
## Every hit of yours also builds this condition (to try them before weapons have them). None = off.
@export_enum("None") var test_condition := 0:
	set(v):
		test_condition = v
		var all := ConditionBook.main().conditions
		Conditions.test_build = all[v - 1] if v > 0 and v <= all.size() else null
@export_range(0.0, 300.0, 5.0) var test_amount: float:   ## how much each hit of yours builds it (about 40 starts it on a normal enemy, 250 on a boss): more = it starts sooner
	get: return Conditions.test_amount
	set(v): Conditions.test_amount = v


## The conditions to pick from are the book's, in its order (what is saved is the number in this list: a new one goes at
## the end of the book).
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "test_condition":
		var names := PackedStringArray(["None"])
		for d in ConditionBook.main().conditions:
			names.append(String(d.id).capitalize())
		property["hint_string"] = ",".join(names)
