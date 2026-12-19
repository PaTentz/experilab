class_name TowerSettings

# Player-facing gameplay settings, persisted to user://tower_settings.cfg.
#
# The mode is a single 3-state selector: CHILDREN (calm), REAL_MEN (disaster) and
# MASOCHISTS (endless procedural tower + disaster, no summit). Disaster is ON for
# the two "disaster" modes, OFF for CHILDREN (derived via load_disasters()).
#
# MASOCHISTS was RETIRED (generator + Continue deleted) and its saved `mode=2`
# used to map to REAL_MEN; it is now LIVE again (step 4: endless sliding-window
# tower) with save/resume (step 5: the menu's Continue button + RunSave).

const PATH := "user://tower_settings.cfg"

# The master volume slider's resting position: 50%.
const DEFAULT_VOLUME := 0.5

# Game mode. Single source of truth — read via load_mode(), set via save_mode().
enum Mode { CHILDREN = 0, REAL_MEN = 1, MASOCHISTS = 2 }


static func load_mode() -> int:
	# REAL Men campaign is now the only supported mode. Deliberately ignore old
	# CHILDREN/MASOCHISTS values and missing/deleted settings files.
	return Mode.REAL_MEN


static func save_mode(_mode: int) -> void:
	# Compatibility for older callers: never persist a different mode.
	var config := ConfigFile.new()
	config.load(PATH)   # keep volume and other saved values
	config.set_value("settings", "mode", Mode.REAL_MEN)
	config.save(PATH)


# Disaster is ON for the two "disaster" modes. Kept so music / storm / disaster
# manager keep working unchanged.
static func load_disasters() -> bool:
	return true


# Backward-compat setter (a plain disaster toggle maps to CHILDREN/REAL_MEN).
static func save_disasters(enabled: bool) -> void:
	save_mode(Mode.REAL_MEN if enabled else Mode.CHILDREN)


# Master volume (0..1), applied on top of every editor-tuned sound level.
static func load_volume() -> float:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		return clampf(float(config.get_value("settings", "volume", DEFAULT_VOLUME)), 0.0, 1.0)
	return DEFAULT_VOLUME


static func save_volume(scale: float) -> void:
	var config := ConfigFile.new()
	config.load(PATH)   # keep the other saved values
	config.set_value("settings", "volume", clampf(scale, 0.0, 1.0))
	config.save(PATH)


# The fling aim visual: 0 = CLASSIC (the old band + colour wedge), 1 = ARROW (the launch arrow
# from the knight, 2026-12-04). Read through PlayerVisuals.get_aim_style(); default ARROW.
static func load_aim_style() -> int:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		return clampi(int(config.get_value("settings", "aim_style", 1)), 0, 1)
	return 1


static func save_aim_style(style: int) -> void:
	var config := ConfigFile.new()
	config.load(PATH)   # keep the other saved values
	config.set_value("settings", "aim_style", clampi(style, 0, 1))
	config.save(PATH)


# The rage tower's ARCADE LOOK (ArcadeLook): its dev switch, F6: 0 off, 1 dots, 2 tube (the default).
# (It was a yes/no before the tube: yes now means the tube.)
static func load_arcade_look() -> int:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		var v: Variant = config.get_value("settings", "arcade_look", 2)
		return (2 if v else 0) if v is bool else clampi(int(v), 0, 2)
	return 2


static func save_arcade_look(look: int) -> void:
	var config := ConfigFile.new()
	config.load(PATH)   # keep the other saved values
	config.set_value("settings", "arcade_look", look)
	config.save(PATH)
