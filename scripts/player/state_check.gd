@tool
class_name StateCheck
extends Resource
## "When does this apply?" about you, as a file: a weapon effect's condition ("while sliding",
## "within 0.5 s of a perfect dodge", "the first hit after switching"). Asks your PlayerState
## (docs/your_state.md). Everything left at its default doesn't matter: an empty one is "always".

## Your flags in plain words, in bit order (PlayerState's bits; the Lab's readout, these sentences).
## Kept here, not in PlayerState: weapon files load this, and PlayerState loads the player.
const TITLES: PackedStringArray = ["on the ground", "in the air", "rising", "falling", "falling fast",
	"standing still", "moving", "sprinting", "faster than you run", "crouched", "sliding", "wall-running",
	"on the rope", "dashing", "slamming", "climbing a ledge", "swimming", "wading", "aiming down sights",
	"reloading", "guard up", "using an item", "staggered", "down", "low on health", "untouchable"]

## The moments marked today, each in plain words ("within 0.5 s of a perfect dodge"). Any other
## name works too (mark it where it happens; add it here for its words and the Lab's list).
const MOMENTS := {
	&"jumped": "a jump", &"air_jump": "an air jump", &"landed": "landing", &"dashed": "a dash",
	&"dodged": "a dodge", &"perfect_dodge": "a perfect dodge", &"slam_landed": "a slam landing",
	&"hooked": "hooking something", &"slingshot": "a slingshot", &"blast_jump": "a blast jump", &"kickback": "a Kickback", &"ignited": "hitting one with your tossed bullet", &"airburst": "shooting your grenade",
	&"switched": "switching weapons", &"reloaded": "a reload", &"perfect_reload": "a perfect reload",
	&"fired": "a shot", &"swung": "a slash", &"punched": "a punch", &"punch_parry": "a punch parry", &"parry_rip": "a rip",
	&"blocked": "a block", &"perfect_guard": "a perfect guard", &"hit": "landing a hit",
	&"killed": "taking one out", &"hurt": "getting hurt", &"healed": "healing", &"cleared_shots": "popping enemy shots",
}

## Every one of these must be true.
@export_flags("On the ground", "In the air", "Rising", "Falling", "Falling fast", "Standing still", "Moving",
	"Sprinting", "Faster than you run", "Crouched", "Sliding", "Wall-running", "On the rope", "Dashing",
	"Slamming", "Climbing a ledge", "Swimming", "Wading", "Aiming down sights", "Reloading", "Guard up",
	"Using an item", "Staggered", "Down", "Low on health", "Untouchable") var all_of := 0
## At least one of these must be true (none ticked: no need).
@export_flags("On the ground", "In the air", "Rising", "Falling", "Falling fast", "Standing still", "Moving",
	"Sprinting", "Faster than you run", "Crouched", "Sliding", "Wall-running", "On the rope", "Dashing",
	"Slamming", "Climbing a ledge", "Swimming", "Wading", "Aiming down sights", "Reloading", "Guard up",
	"Using an item", "Staggered", "Down", "Low on health", "Untouchable") var any_of := 0
## None of these may be true.
@export_flags("On the ground", "In the air", "Rising", "Falling", "Falling fast", "Standing still", "Moving",
	"Sprinting", "Faster than you run", "Crouched", "Sliding", "Wall-running", "On the rope", "Dashing",
	"Slamming", "Climbing a ledge", "Swimming", "Wading", "Aiming down sights", "Reloading", "Guard up",
	"Using an item", "Staggered", "Down", "Low on health", "Untouchable") var none_of := 0

@export_group("Numbers")
## Going at least this fast (m/s, falling counts; you run 9.5). 0 = any speed.
@export_range(0.0, 60.0, 0.5, "or_greater", "suffix:m/s") var min_speed := 0.0
## Going no faster than this. 0 = no limit.
@export_range(0.0, 60.0, 0.5, "or_greater", "suffix:m/s") var max_speed := 0.0
## Coming down at least this fast. 0 = any.
@export_range(0.0, 60.0, 0.5, "or_greater", "suffix:m/s") var min_fall_speed := 0.0
## In the air at least this long. 0 = any.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var min_air_time := 0.0
## Health at or under this share (0.3 = 30%). 1 = any health.
@export_range(0.0, 1.0, 0.01) var health_below := 1.0

@export_group("Just happened")
## Something that must have just happened (empty: nothing). The list: MOMENTS.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "jumped,air_jump,landed,dashed,dodged,perfect_dodge,slam_landed,hooked,slingshot,blast_jump,kickback,ignited,airburst,switched,reloaded,perfect_reload,fired,swung,punched,punch_parry,parry_rip,blocked,perfect_guard,hit,killed,hurt,healed,cleared_shots") var moment := ""
## ...within this many seconds.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var within := 0.5
## Only the first this many hits after switching weapons (the swap combo). 0 = any hit.
@export_range(0, 10, 1, "or_greater") var first_hits := 0

@export_group("On you")
## A condition that must be on you (burning, wet...). Empty: none needed.
@export var has_condition: ConditionDef


## Does it apply? `s`: your PlayerState (now), or a PlayerState.Frozen copy (what you were doing
## when a thrown or flying thing left you: everything is read from back then). Null: only an
## empty check applies. `flags`: only the flags from back then (HitInfo.moves); -1 = from `s`.
func test(s: Variant, flags := -1) -> bool:   # (s: untyped so weapon files don't load the player)
	if s == null:
		return is_empty()
	var f: int = s.flags if flags < 0 else flags
	if f & all_of != all_of:
		return false
	if any_of != 0 and f & any_of == 0:
		return false
	if f & none_of != 0:
		return false
	if min_speed > 0.0 and s.speed < min_speed:
		return false
	if max_speed > 0.0 and s.speed > max_speed:
		return false
	if min_fall_speed > 0.0 and s.fall_speed < min_fall_speed:
		return false
	if min_air_time > 0.0 and s.air_time < min_air_time:
		return false
	if health_below < 1.0 and s.health > health_below:
		return false
	if moment != "" and not s.within(StringName(moment), within):
		return false
	if first_hits > 0 and s.hits_since_switch >= first_hits:
		return false
	if has_condition != null and not s.has_condition(has_condition):
		return false
	return true


## Nothing set: always applies.
func is_empty() -> bool:
	return all_of == 0 and any_of == 0 and none_of == 0 and min_speed <= 0.0 and max_speed <= 0.0 \
		and min_fall_speed <= 0.0 and min_air_time <= 0.0 and health_below >= 1.0 and moment == "" \
		and first_hits <= 0 and has_condition == null


## It in plain words: "while sliding, going at least 12 m/s, within 0.5 s of a perfect dodge".
func describe() -> String:
	if is_empty():
		return "always"
	var parts := PackedStringArray()
	if all_of != 0:
		parts.append("while " + " and ".join(names(all_of)))
	if any_of != 0:
		parts.append("while " + " or ".join(names(any_of)))
	if none_of != 0:
		parts.append("not while " + " or ".join(names(none_of)))
	if min_speed > 0.0 and max_speed > 0.0:
		parts.append("going %s to %s m/s" % [_num(min_speed), _num(max_speed)])
	elif min_speed > 0.0:
		parts.append("going at least %s m/s" % _num(min_speed))
	elif max_speed > 0.0:
		parts.append("going no faster than %s m/s" % _num(max_speed))
	if min_fall_speed > 0.0:
		parts.append("coming down at least %s m/s" % _num(min_fall_speed))
	if min_air_time > 0.0:
		parts.append("after %s s in the air" % _num(min_air_time))
	if health_below < 1.0:
		parts.append("at %d%% health or less" % roundi(health_below * 100.0))
	if moment != "":
		parts.append("within %s s of %s" % [_num(within), MOMENTS.get(StringName(moment), moment.replace("_", " "))])
	if first_hits == 1:
		parts.append("the first hit after switching")
	elif first_hits > 1:
		parts.append("the first %d hits after switching" % first_hits)
	if has_condition != null:
		parts.append("while " + has_condition.label().to_lower())
	return ", ".join(parts)


static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")


## Flag bits in plain words (TITLES), in bit order.
static func names(bits: int) -> PackedStringArray:
	var out := PackedStringArray()
	for i in TITLES.size():
		if bits & (1 << i):
			out.append(TITLES[i])
	return out
