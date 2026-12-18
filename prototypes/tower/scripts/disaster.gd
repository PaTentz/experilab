class_name Disaster
extends RefCounted

# ------------------------------------------------------------------------------
#  DISASTERS — the ONE source of truth for the disaster SET + SCHEDULE (O-4).
#
#  What disasters exist, and how each is scheduled, is defined HERE — nowhere else.
#  Both consumers build off this single table:
#    - disaster_manager.gd -> the GAME (a "Couple of Disasters" rotation: exactly
#                              two live at once, one swaps out every SWAP).
#    - menu_storm.gd       -> the MENU showcase (all disasters at once, purely
#                              visual).
#  So adding a disaster = add ONE entry to ID + METADATA, then wire its visuals in
#  each file. The set and the interval schedule are NEVER hand-synced twice.
#
#  The per-disaster BEHAVIOUR (player hits in the game, visual-only in the menu)
#  stays where it is — it genuinely differs between the two, and the shared
#  particle/telegraph/bolt drawing already lives in DisasterFX. What is shared
#  (identity + schedule) lives here.
# ------------------------------------------------------------------------------

# The disaster set. Order defines the ids; do NOT reorder — ids are baked into
# saved behavior state and the `opening_disasters` Inspector array.
enum ID { WIND, RAIN, HAIL, LIGHTNING, EMBER, BLACKOUT }

# Per-disaster schedule. For timer-driven disasters (LIGHTNING, BLACKOUT) min/max are
# the seconds between beats (a random value is rolled each beat). Continuous
# disasters (WIND/RAIN/HAIL/EMBER) don't beat on a timer — min=max=0.
const METADATA := {
	ID.WIND:      { "name": "Wind",      "min": 0.0, "max": 0.0 },
	ID.RAIN:      { "name": "Rain",      "min": 0.0, "max": 0.0 },
	ID.HAIL:      { "name": "Hail",      "min": 0.0, "max": 0.0 },
	ID.LIGHTNING: { "name": "Lightning", "min": 5.0, "max": 9.0 },
	ID.EMBER:     { "name": "Embers",    "min": 0.0, "max": 0.0 },
	ID.BLACKOUT:  { "name": "Blackout",  "min": 9.0, "max": 14.0 },
}


# Lower bound of a disaster's beat interval (seconds).
static func min_interval(id: int) -> float:
	return float(METADATA[id].min)


static func campaign_min_interval(id: int, tower: int) -> float:
	var progress: float = clampf(float(clampi(tower, 1, 30) - 10) / 19.0, 0.0, 1.0)
	if id == ID.LIGHTNING:
		return lerpf(6.0, 3.0, progress)
	if id == ID.BLACKOUT:
		return lerpf(6.0, 5.0, progress)
	return min_interval(id)


static func campaign_max_interval(id: int, tower: int) -> float:
	var progress: float = clampf(float(clampi(tower, 1, 30) - 10) / 19.0, 0.0, 1.0)
	if id == ID.LIGHTNING:
		return lerpf(9.0, 5.0, progress)
	if id == ID.BLACKOUT:
		return lerpf(10.0, 6.0, progress)
	return max_interval(id)


static func interval_for_campaign(id: int, tower: int) -> float:
	return randf_range(campaign_min_interval(id, tower), campaign_max_interval(id, tower))


# Upper bound of a disaster's beat interval (seconds).
static func max_interval(id: int) -> float:
	return float(METADATA[id].max)


# A random interval between two beats for a timer-driven disaster.
static func interval(id: int) -> float:
	return randf_range(min_interval(id), max_interval(id))


# Human-readable name (for the mode blurb / any future UI).
static func disaster_name(id: int) -> String:
	return String(METADATA[id].name)
