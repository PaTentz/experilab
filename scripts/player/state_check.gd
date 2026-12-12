@tool
class_name StateCheck
extends Resource
## "When does this apply?" about you, as a file: a weapon effect's condition ("while sliding",
## "within 0.5 s of a perfect dodge", "the first hit after switching"). Asks your PlayerState
## (docs/your_state.md). Everything left at its default doesn't matter: an empty one is "always".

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
## Something that must have just happened (empty: nothing). The list: PlayerState.MOMENTS.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "jumped,air_jump,landed,dashed,dodged,perfect_dodge,slam_landed,hooked,slingshot,blast_jump,switched,reloaded,perfect_reload,fired,swung,punched,punch_parry,blocked,perfect_guard,hit,killed,hurt,healed") var moment := ""
## ...within this many seconds.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var within := 0.5
## Only the first this many hits after switching weapons (the swap combo). 0 = any hit.
@export_range(0, 10, 1, "or_greater") var first_hits := 0

@export_group("On you")
## A condition that must be on you (burning, wet...). Empty: none needed.
@export var has_condition: ConditionDef


## Does it apply now? (null state: only an empty check does)
func test(s: PlayerState) -> bool:
	if s == null:
		return is_empty()
	if s.flags & all_of != all_of:
		return false
	if any_of != 0 and s.flags & any_of == 0:
		return false
	if s.flags & none_of != 0:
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
	if has_condition != null:
		var c: Conditions = s.player.conditions if s.player != null else null
		if c == null or not c.has(has_condition):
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
		parts.append("while " + " and ".join(PlayerState.names(all_of)))
	if any_of != 0:
		parts.append("while " + " or ".join(PlayerState.names(any_of)))
	if none_of != 0:
		parts.append("not while " + " or ".join(PlayerState.names(none_of)))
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
		parts.append("within %s s of %s" % [_num(within), PlayerState.MOMENTS.get(StringName(moment), moment.replace("_", " "))])
	if first_hits == 1:
		parts.append("the first hit after switching")
	elif first_hits > 1:
		parts.append("the first %d hits after switching" % first_hits)
	if has_condition != null:
		parts.append("while " + has_condition.label().to_lower())
	return ", ".join(parts)


static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")
