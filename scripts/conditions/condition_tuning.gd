class_name ConditionTuning
extends Node
## The Lab's Status effects tab (docs/conditions.md): the numbers every condition shares. Each
## condition and reaction has its own section next to this one (its file's numbers).

@export var conditions_on := true:   ## conditions build up and start (off: nothing new starts; what's on runs out). Turn off to feel the fight without them
	set(v):
		conditions_on = v
		Conditions.on = v

@export_group("On you")
@export_range(0.0, 2.0, 0.05) var on_you := 0.6:   ## how strong conditions are on you (how much they hurt, how long they last) compared with on an enemy: 1 = the same, less = they bother you less
	set(v):
		on_you = v
		Conditions.on_you = v
@export_range(0.25, 5.0, 0.05) var your_meters := 1.0:   ## how much it takes to start a condition on you: more = it takes longer to set you burning or freeze you, less = you catch things quickly
	set(v):
		your_meters = v
		Conditions.you_meter = v
@export_range(0.0, 1.0, 0.05) var own_reactions := 0.35:   ## how much your own reactions hurt you (your shock jumping through the water you stand in): 0 = never, 1 = as much as an enemy's
	set(v):
		own_reactions = v
		Conditions.own_reactions = v

@export_group("Enemy tiers")
@export_range(0.1, 10.0, 0.05) var normal_meters := 0.4:   ## how much it takes to start a condition on a normal enemy (times each condition's meter): less = almost the first hit does it
	set(v):
		normal_meters = v
		Conditions.tier_meter[0] = v
@export_range(0.1, 10.0, 0.05) var strong_meters := 0.8:   ## the same for a stronger enemy
	set(v):
		strong_meters = v
		Conditions.tier_meter[1] = v
@export_range(0.1, 10.0, 0.05) var mini_boss_meters := 1.5:   ## the same for a mini-boss
	set(v):
		mini_boss_meters = v
		Conditions.tier_meter[2] = v
@export_range(0.1, 10.0, 0.05) var boss_meters := 2.5:   ## the same for a boss: more = you have to really work to freeze or burn it
	set(v):
		boss_meters = v
		Conditions.tier_meter[3] = v
@export_range(0.0, 2.0, 0.05) var normal_strength := 1.0:   ## how strong conditions are on a normal enemy (damage, how long they last)
	set(v):
		normal_strength = v
		Conditions.tier_strength[0] = v
@export_range(0.0, 2.0, 0.05) var strong_strength := 0.85:   ## the same for a stronger enemy
	set(v):
		strong_strength = v
		Conditions.tier_strength[1] = v
@export_range(0.0, 2.0, 0.05) var mini_boss_strength := 0.65:   ## the same for a mini-boss
	set(v):
		mini_boss_strength = v
		Conditions.tier_strength[2] = v
@export_range(0.0, 2.0, 0.05) var boss_strength := 0.5:   ## the same for a boss: less = it shakes conditions off sooner (a freeze is shorter)
	set(v):
		boss_strength = v
		Conditions.tier_strength[3] = v

@export_group("Control (frozen, shocked, launched)")
@export_range(0.0, 3.0, 0.05) var control_grow := 0.75:   ## each control condition that lands makes the next one this much harder to build (0.75 = 75% more each time): more = you can't lock anything down for long
	set(v):
		control_grow = v
		Conditions.control_grow = v
@export_range(1, 10) var control_limit := 3:   ## after this many in a row, none can land for a while
	set(v):
		control_limit = v
		Conditions.control_limit = v
@export_range(0.0, 30.0, 0.5) var control_rest := 8.0:   ## that while, in seconds after the last one ends: more = longer windows where it can't be frozen or stopped
	set(v):
		control_rest = v
		Conditions.control_rest = v
@export_range(1.0, 60.0, 1.0) var control_window := 20.0:   ## control conditions further apart than this (seconds) don't count as in a row
	set(v):
		control_window = v
		Conditions.control_window = v

@export_group("Limits")
@export_range(0.05, 1.0, 0.05) var speed_floor := 0.25:   ## the slowest conditions can make anything when many slow it at once (frozen still stops it)
	set(v):
		speed_floor = v
		Conditions.speed_floor = v
@export_range(1.0, 5.0, 0.1) var taken_cap := 2.5:   ## the most "takes more damage" conditions can add up to (2.5 = two and a half times)
	set(v):
		taken_cap = v
		Conditions.taken_cap = v
@export_range(0, 6) var chain_depth := 3:   ## how many jumps a reaction can make from body to body (a shock through a line of wet enemies): more = longer chains
	set(v):
		chain_depth = v
		Conditions.chain_depth = v
@export_range(0.0, 5.0, 0.1) var reaction_rest := 1.0:   ## the same reaction can't go off on the same body again sooner than this (seconds)
	set(v):
		reaction_rest = v
		Conditions.reaction_rest = v

@export_group("Looks")
@export var show_build_up := true:   ## an enemy shows each condition building up on it as a small ring right of its health bar, filling round (the assault rifle's rattle, burning about to start). Off: you only see a condition once it starts
	set(v):
		show_build_up = v
		Conditions.show_meters = v

@export_group("Test")
## Every hit of yours also builds this condition (to try them before weapons have them). None = off.
@export_enum("None", "Burning", "Wet", "Shocked", "Chilled", "Frozen", "Oiled", "Marked", "Exposed", "Slowed", "Launched", "Rattled") var test_condition := 0:
	set(v):
		test_condition = v
		_apply_test()
@export_range(0.0, 300.0, 5.0) var test_amount := 60.0:   ## how much each hit of yours builds it (about 40 starts it on a normal enemy, 250 on a boss): more = it starts sooner
	set(v):
		test_amount = v
		Conditions.test_amount = v


func _apply_test() -> void:
	if test_condition <= 0:
		Conditions.test_build = null
		return
	var names := (get_script() as Script).get_script_property_list().filter(func(p: Dictionary) -> bool: return p["name"] == "test_condition")
	var label := ""
	if not names.is_empty():
		var opts := String(names[0]["hint_string"]).split(",")
		if test_condition < opts.size():
			label = opts[test_condition].get_slice(":", 0).strip_edges().to_lower()
	Conditions.test_build = ConditionBook.main().find(StringName(label))
