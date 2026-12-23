@tool
class_name TuningMigrations
## Brings saved tuning up to today's settings: a file from before a setting was renamed, moved or split still lands where it
## belongs. Every tuning file goes through carry_over() as it's read (yours, presets, MAIN, both A/B sides), for the game and for
## the level builder's movement ruler.
##
## To rename or move an @export the Lab saves: a line in MOVED ("Old section/old_name": "New section/new_name"), or in
## MOVED_SECTIONS for a whole section. To drop one: GONE. To change what a number means: a step of its own in carry_over().
##
## Two rules keep it safe to run on every load, again and again:
## - A step only looks for a name that is GONE from the game, never for one that is still a setting: a file saved today must
##   come out as it went in.
## - What a step writes is fixed for good: the names and numbers of that day are written out here, never read from today's game.

## Sections renamed: old name -> new.
const MOVED_SECTIONS := {"Weapon": "Assault rifle"}

## Settings renamed or moved to another section: old place -> new place.
const MOVED := {
	"Sword/momentum": "Speed damage/speed_damage",   # 2026-12-22: one rule for every weapon
	"Sword/max_mult_speed": "Speed damage/x2_speed",
	"Sword/top_mult_speed": "Speed damage/x3_speed",
	"Sword/momentum_memory": "Speed damage/speed_memory",
	"FX/explosion_sparks": "Explosion sparks/count",   # 2026-12-16: every burst of sparks has its own settings (each explosion its own since: _split_explosions)
	"FX/explosion_spark_size": "Explosion sparks/size",
	"FX/explosion_spark_opacity": "Explosion sparks/opacity",
	"FX/explosion_spark_time": "Explosion sparks/time",
	"Loadout/swap_time": "Switching/swap_time",   # 2026-12-13: switching is the Arsenal's
	"Controller/assist_rifle": "Assault rifle/aim_assist",   # 2026-12-11: each gun's aim assist is in its stats
	"Controller/assist_shotgun": "Shotgun/aim_assist",
	"Controller/assist_rail": "Rail/aim_assist",
	"Controller/assist_sniper": "Sniper/aim_assist",
	"Player/heals": "Heal flask/charges_max",
	"Player/heal_amount": "Heal flask/amount",
	"Player/heal_time": "Heal flask/use_time",
	"Player/heal_move_mult": "Heal flask/use_move_mult",
	"Player/hit_cancels_heal": "Heal flask/hit_cancels",
	"Loadout/shotgun_enabled": "Shotgun/in_loadout",
	"Loadout/rail_enabled": "Rail/in_loadout",
	"Player/dash_speed": "Dash/dash_speed",
	"Player/dash_time": "Dash/dash_time",
	"Player/dash_exit_speed": "Dash/dash_exit_speed",
	"Player/dash_charges_max": "Dash/dash_charges_max",
	"Player/dash_recharge": "Dash/dash_recharge",
	"Player/perfect_dodge": "Dash/perfect_dodge",
	"Player/perfect_dodge_window": "Dash/perfect_dodge_window",
	"Player/perfect_dodge_slowmo": "Dash/perfect_dodge_slowmo",
	"Player/perfect_dodge_time": "Dash/perfect_dodge_time",
	"Player/perfect_dodge_refund": "Dash/perfect_dodge_refund",
	"Player/souls_dash_charges": "Dash/souls_dash_charges",
	"Player/souls_dash_recharge": "Dash/souls_dash_recharge",
	"Player/dash_iframes": "Dash/dash_iframes",
	"Player/slam_enabled": "Slam/slam_enabled",
	"Player/slam_min_height": "Slam/slam_min_height",
	"Player/slam_speed": "Slam/slam_speed",
	"Player/slam_keep_horizontal": "Slam/slam_keep_horizontal",
	"Player/slam_radius": "Slam/slam_radius",
	"Player/slam_damage": "Slam/slam_damage",
	"Player/slam_slide_ratio": "Slam/slam_slide_ratio",
	"Player/slam_slide_max": "Slam/slam_slide_max",
	"Player/mantle_enabled": "Mantle/mantle_enabled",
	"Player/mantle_reach": "Mantle/mantle_reach",
	"Player/mantle_min_height": "Mantle/mantle_min_height",
	"Player/mantle_time": "Mantle/mantle_time",
	"Player/mantle_exit_speed": "Mantle/mantle_exit_speed",
	"Player/mantle_feel": "Mantle/mantle_feel",
	"Player/mantle_nod_deg": "Mantle/mantle_nod_deg",
	"Player/mantle_roll_deg": "Mantle/mantle_roll_deg",
	"Player/wallrun_min_speed": "Wall-run/wallrun_min_speed",
	"Player/wallrun_max_time": "Wall-run/wallrun_max_time",
	"Player/wallrun_gravity_scale": "Wall-run/wallrun_gravity_scale",
	"Player/wall_kick": "Wall-run/wall_kick",
	"Player/wall_jump_up": "Wall-run/wall_jump_up",
	"Player/saved_air_jump": "Air jump/saved_air_jump",
	"Player/double_jump": "Double jump/double_jump",
	"Player/double_jump_velocity": "Double jump/double_jump_velocity",
	"Player/double_jump_steer": "Double jump/double_jump_steer",
	"Player/slide_min_speed": "Slide/slide_min_speed",
	"Player/slide_boost": "Slide/slide_boost",
	"Player/slide_boost_cooldown": "Slide/slide_boost_cooldown",
	"Player/slide_friction": "Slide/slide_friction",
	"Player/slide_steer": "Slide/slide_steer",
	"Player/slope_accel": "Slide/slope_accel",
	"Player/slide_end_speed": "Slide/slide_end_speed",
	"Player/slide_jump_bonus": "Slide/slide_jump_bonus",
	"Player/crouch_enabled": "Slide/crouch_enabled",
	"Player/crouch_speed": "Slide/crouch_speed",
}

## Settings that are gone with nothing in their place: a saved value for one is left out.
const GONE: PackedStringArray = [
	"Sword/one_cut_kills", "Sword/one_cut_health", "Sword/one_cut_power",   # 2026-12-23: what it killed dies of a running cut anyway
	"Your state/low_health_at",   # 2026-12-23: the HUD's Low Health Threshold is the one for everything
	"Sword/max_mult", "Sword/top_mult",   # 2026-12-22: the steps are x2, x3, x4, the same for every weapon
	"Grapple/zip_time", "Grapple/max_hook_time", "Grapple/reel_with_forward",   # 2026-12-18: the hook pulls you all the way
]

## Every explosion there was when they stopped sharing one set of settings (2026-12-16): how many metres its blast was.
const EXPLOSION_SIZES := {
	"Assault rifle grenade explosion": 3.5, "Assault rifle grenade air explosion": 6.0, "Bomb launcher explosion": 4.0, "Fire bow explosion": 2.5,
	"Barrel explosion": 4.5, "Mine explosion": 3.5, "Gunner rock explosion": 2.5, "Gunner falling star explosion": 1.8, "Gunner oil glob explosion": 2.5,
}
## The ones whose size was a setting: where it was saved.
const EXPLOSION_REACH := {
	"Assault rifle grenade explosion": ["Assault rifle grenade", "blast_radius"], "Assault rifle grenade air explosion": ["Assault rifle grenade", "air_blast_radius"],
	"Bomb launcher explosion": ["Bomb launcher shots", "blast_radius"], "Fire bow explosion": ["Fire bow shots", "blast_radius"],
}
## Every enemy there was when each got its own way to die (2026-12-16).
const ENEMIES_THEN: PackedStringArray = ["Hasp", "Winch", "Rawhide", "Hide", "Choir", "Witness", "Deepmouth", "Hatchling", "Knock", "Undertaker", "Family Reunion",
	"Headsman", "The Blade", "The Groom", "The Bride", "Gunner Dummy", "Test Dummy", "Practice targets"]
## Every kind of hit sparks there was when each weapon got its own (2026-12-16).
const HIT_SPARKS_THEN: PackedStringArray = [
	"Pistol hit sparks", "Assault rifle hit sparks", "Shotgun hit sparks", "Rail hit sparks", "Sniper hit sparks", "Sword hit sparks", "Fire bow hit sparks",
	"Bomb launcher hit sparks", "Boomerang hit sparks", "Hammer hit sparks", "Plasma whip hit sparks", "Chainsaw hit sparks", "Test launcher hit sparks",
	"Pistol burning bullet hit sparks", "Assault rifle grenade hit sparks", "Assault rifle grenade air hit sparks", "Punch hit sparks", "Parried shot hit sparks",
	"Slam hit sparks",
]


## This saved tuning ({section: {setting: value}}) under today's names. Changes the dictionary it's given and returns it.
static func carry_over(tuning: Dictionary) -> Dictionary:
	_drop_gone(tuning)
	_move_sections(tuning)
	_move_settings(tuning)
	_grenade_times_ten(tuning)
	_split_explosions(tuning)
	_split_effects(tuning)
	_jump_in_metres(tuning)
	_double_jump_in_metres(tuning)
	_split_air_steering(tuning)
	_widths_in_degrees(tuning)
	_split_rope_steering(tuning)
	return tuning


static func _drop_gone(tuning: Dictionary) -> void:
	for place in GONE:
		_take(tuning, place.get_slice("/", 0), place.get_slice("/", 1))


static func _move_sections(tuning: Dictionary) -> void:
	for old: String in MOVED_SECTIONS:
		var was: Variant = tuning.get(old)
		if was is Dictionary:
			tuning[MOVED_SECTIONS[old]] = _section(tuning, MOVED_SECTIONS[old]).merged(was)   # (tuned under the new name already: that one stays)
			tuning.erase(old)


static func _move_settings(tuning: Dictionary) -> void:
	for old: String in MOVED:
		var value: Variant = _take(tuning, old.get_slice("/", 0), old.get_slice("/", 1))
		if value != null:
			var to: String = MOVED[old]
			_put(tuning, to.get_slice("/", 0), to.get_slice("/", 1), value)


# 2026-12-22, all your damage x10: what was tuned for the grenade shot in the air too. The new name says it's done.
static func _grenade_times_ten(tuning: Dictionary) -> void:
	var damage: Variant = _take(tuning, "Assault rifle grenade", "air_blast_damage")
	if damage != null:
		_put_new(tuning, "Assault rifle grenade", "air_hit_damage", float(damage) * 10.0)


# 2026-12-16, every explosion got its own settings (they shared one set): what was tuned for all goes to each, so they look as
# they did.
static func _split_explosions(tuning: Dictionary) -> void:
	var look := {}
	for setting: String in _section(tuning, "FX").keys():
		if setting.begins_with("explosion_"):
			look[setting] = _take(tuning, "FX", setting)
	var sparks := _section(tuning, "Explosion sparks")
	tuning.erase("Explosion sparks")
	if look.is_empty() and sparks.is_empty():
		return
	var grenade := _section(tuning, "Assault rifle grenade")
	for setting: String in ["self_push", "self_push_up", "self_damage"]:   # (its two explosions threw you the same)
		if grenade.has(setting) and not grenade.has("air_" + setting):
			grenade["air_" + setting] = grenade[setting]
	for explosion: String in EXPLOSION_SIZES:
		_hand_to(tuning, explosion, look)
		_hand_to(tuning, explosion + " sparks", _sparks_of_size(tuning, sparks, explosion))


# The shared sparks as they flew from this explosion: their speeds and reach were for a 3.5 m one, a bigger one threw them that
# much further.
static func _sparks_of_size(tuning: Dictionary, sparks: Dictionary, explosion: String) -> Dictionary:
	var out := sparks.duplicate()
	var size: float = EXPLOSION_SIZES[explosion]
	if EXPLOSION_REACH.has(explosion):
		var place: Array = EXPLOSION_REACH[explosion]
		var tuned := float(_section(tuning, place[0]).get(place[1], size))
		if not is_equal_approx(tuned, size):   # (its own size was tuned: as fast as they flew at that size)
			out.merge({"speed": 26.0, "upward": 3.0})
			size = tuned
	for setting: String in ["speed", "upward", "max_distance"]:
		if out.has(setting):
			out[setting] = snappedf(float(out[setting]) * size / 3.5, 0.1)
	return out


# 2026-12-16, every enemy got its own way to die, every weapon its own hit sparks, most rings and small bursts their own look:
# what was tuned for all goes to each.
static func _split_effects(tuning: Dictionary) -> void:
	var dying := ["kill_bursts_enabled", "kill_size", "kill_opacity", "kill_fade_out", "kill_light", "kill_ring_size", "kill_ring_width", "bits_opacity", "body_piece_time"]
	for part: Array in [["FX", dying, ": kill"], ["Kill sparks", [], ": kill sparks"], ["Kill chunks", [], ": kill chunks"], ["Kill embers", [], ": kill embers"],
			["Clean cut", [], ": sword kill"], ["Punch kill", [], ": punch kill"], ["Burnt kill", [], ": explosion kill"]]:
		var to := PackedStringArray()
		for enemy in ENEMIES_THEN:
			to.append(enemy + String(part[2]))
		_hand_out(tuning, part[0], part[1], to)
	_hand_out(tuning, "Fight feel", ["hit_bits", "hit_bits_speed"], HIT_SPARKS_THEN)
	_hand_out(tuning, "Hit sparks", [], HIT_SPARKS_THEN)
	_hand_out(tuning, "Other ground rings", [], ["Sword plunge ring", "Jump pad ring", "Checkpoint ring", "Falling rock ring", "Recording mark ring", "Winch: crash ring",
		"Reaction: Chain shock ring", "Reaction: Flare ring", "Reaction: Shatter ring", "Reaction: Spike ring", "Reaction: Steam ring", "Reaction: Thaw ring"])
	_hand_out(tuning, "FX", ["bullet_softness"], ["Pistol shots", "Assault rifle shots", "Shotgun shots", "Sniper shots", "Rail shots"])   # 2026-12-17
	_hand_out(tuning, "Small bursts", [], ["Heal flask burst sparks", "Lava burn burst sparks", "Breaking cover burst sparks", "Leprechaun gold sparks"])


# 2026-12-17, Jump Strength and Gravity became Jump Height and Time To Top: the same jump.
static func _jump_in_metres(tuning: Dictionary) -> void:
	var player := _section(tuning, "Player")
	if not player.has("jump_velocity") and not player.has("gravity"):
		return
	var speed := float(player.get("jump_velocity", 8.8))
	var gravity := maxf(float(player.get("gravity", 24.0)), 0.01)
	player.merge({"jump_height": _height_reached(speed, gravity), "jump_rise_time": speed / gravity})
	player.erase("jump_velocity")
	player.erase("gravity")


# 2026-12-19, Double Jump Strength became a height and a time to top, with a fall and a hang of its own (it had the normal
# jump's): the same double jump.
static func _double_jump_in_metres(tuning: Dictionary) -> void:
	var double := _section(tuning, "Double jump")
	if not double.has("double_jump_velocity"):
		return
	var jump := _section(tuning, "Player")
	var rise_time := float(jump.get("jump_rise_time", 0.3666667))
	var gravity := 2.0 * float(jump.get("jump_height", 1.6866667)) / (rise_time + 1.0 / Engine.physics_ticks_per_second) / rise_time
	var speed := float(double["double_jump_velocity"])
	double.merge({"double_jump_height": _height_reached(speed, gravity), "double_jump_rise_time": speed / gravity})
	var same := {"fall_gravity": "double_jump_fall", "hang_gravity": "double_jump_hang", "hang_speed": "double_jump_hang_speed", "variable_jump": "double_jump_short", "jump_cut": "double_jump_cut"}
	for setting: String in same:
		if jump.has(setting) and not double.has(same[setting]):
			double[same[setting]] = jump[setting]
	double.erase("double_jump_velocity")


# 2026-12-17, Air Steering went to m/s² and its braking became Air Braking: the same flight.
static func _split_air_steering(tuning: Dictionary) -> void:
	var player := _section(tuning, "Player")
	if not player.has("air_accel"):
		return
	var push := float(player["air_accel"]) * float(player.get("air_wish_cap", 9.0))
	player.merge({"air_steer": push, "air_brake": push})
	player.erase("air_accel")


# 2026-12-23, how wide a slash, the guard, the slide sweep and a punch reach is in degrees across, more = wider (it was the
# cosine of half that, so less was wider): the same width.
static func _widths_in_degrees(tuning: Dictionary) -> void:
	for was: Array in [["Sword", "arc", "slash_width"], ["Sword", "guard_cone", "guard_width"], ["Sword", "sweep_arc", "sweep_width"], ["Melee", "cone", "punch_width"]]:
		var cosine: Variant = _take(tuning, was[0], was[1])
		if cosine != null:
			_put_new(tuning, was[0], was[2], snappedf(2.0 * rad_to_deg(acos(clampf(float(cosine), -1.0, 1.0))), 0.1))


# 2026-12-23, steering on the hook's rope is two settings, the pull's and the swing's: what was tuned for both goes to each.
static func _split_rope_steering(tuning: Dictionary) -> void:
	var steer: Variant = _take(tuning, "Grapple", "steer_accel")
	if steer != null:
		_hand_to(tuning, "Grapple", {"pull_steer": steer, "swing_steer": steer})


# ---------------------------------------------------------------- helpers

# How high a jump really got: the first step up came before any gravity.
static func _height_reached(speed: float, gravity: float) -> float:
	return speed * speed / (2.0 * gravity) + speed * 0.5 / Engine.physics_ticks_per_second


# A section's saved values, the dictionary itself ({} when there are none: a file edited by hand may hold anything).
static func _section(tuning: Dictionary, section: String) -> Dictionary:
	var values: Variant = tuning.get(section)
	return values if values is Dictionary else {}


# A saved value, taken out of the tuning (its section too when nothing is left in it). Null: there was none.
static func _take(tuning: Dictionary, section: String, setting: String) -> Variant:
	var values := _section(tuning, section)
	if not values.has(setting):
		return null
	var value: Variant = values[setting]
	values.erase(setting)
	if values.is_empty():
		tuning.erase(section)
	return value


static func _put(tuning: Dictionary, section: String, setting: String, value: Variant) -> void:
	var values := _section(tuning, section)
	values[setting] = value
	tuning[section] = values


# The same, unless it was already tuned in its new place.
static func _put_new(tuning: Dictionary, section: String, setting: String, value: Variant) -> void:
	if not _section(tuning, section).has(setting):
		_put(tuning, section, setting, value)


# What was tuned in `from` (these settings of it; none named = all) goes to every section in `to` and is gone from there.
static func _hand_out(tuning: Dictionary, from: String, settings: Array, to: PackedStringArray) -> void:
	var moving := {}
	for setting: String in _section(tuning, from).keys():
		if settings.is_empty() or settings.has(setting):
			moving[setting] = _take(tuning, from, setting)
	for section in to:
		_hand_to(tuning, section, moving)


# These values into a section; one already tuned there stays.
static func _hand_to(tuning: Dictionary, section: String, values: Dictionary) -> void:
	for setting: String in values:
		_put_new(tuning, section, setting, values[setting])
