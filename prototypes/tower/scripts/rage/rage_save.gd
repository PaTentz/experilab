class_name RageSave
extends RefCounted

# The rage tower's two saves, in one ConfigFile at user://tower_rage.cfg:
#   [run]     the climb in progress — the EXACT spot and motion, so quitting can never undo a
#             fall. Tagged with the tower version: a save of a different tower is discarded.
#   [records] survives every restart — best clear time, clears, highest point, biggest fall.

const PATH := "user://tower_rage.cfg"
const LAB_PATH := "user://tower_rage_lab.cfg"   # THE PLAYABLE LAB's own save (RageLab): never the real one
static var lab := false
static var read_only := false   # hosted on a cabinet nobody plays (RageArcade): nothing is written
static var blank := false       # a host's automated tests: nothing is read either


# The file in use: the real save, or the lab's while a lab climb runs.
static func path() -> String:
	return LAB_PATH if lab else PATH


static func load_run() -> Dictionary:
	var cfg := _read()
	if not cfg.has_section("run"):
		return {}
	if int(cfg.get_value("run", "tower_version", -1)) != RageTower.TOWER_VERSION:
		return {}
	var pos: Variant = cfg.get_value("run", "pos", null)
	var vel: Variant = cfg.get_value("run", "vel", Vector2.ZERO)
	if not (pos is Vector2) or not (vel is Vector2) or not pos.is_finite() or not vel.is_finite():
		return {}
	return {
		"pos": pos,
		"vel": vel,
		"time": _finite(cfg.get_value("run", "time", 0.0)),
		"falls": int(cfg.get_value("run", "falls", 0)),
		"biggest_fall": _finite(cfg.get_value("run", "biggest_fall", 0.0)),
		"section": int(cfg.get_value("run", "section", 0)),
		"plats": _finite_list(cfg.get_value("run", "plats", [])),   # each platform's motion state
		"rings": _finite_list(cfg.get_value("run", "rings", [])),   # sky anchors spent (tower indices)
		"charges": int(cfg.get_value("run", "charges", 1)),   # flings left (gold fills to 3)
		"wind_t": _finite(cfg.get_value("run", "wind_t", 0.0)),       # the wind cycle's clock (The Wind Shaft)
		"wind_push": _finite(cfg.get_value("run", "wind_push", 0.0)), # the wind a fling in flight carries
	}


static func save_run(run: Dictionary) -> void:
	if read_only:
		return
	var cfg := _read()
	cfg.set_value("run", "tower_version", RageTower.TOWER_VERSION)
	for key in run:
		cfg.set_value("run", key, run[key])
	cfg.save(path())


static func clear_run() -> void:
	if read_only:
		return
	var cfg := _read()
	if cfg.has_section("run"):
		cfg.erase_section("run")
		cfg.save(path())


# Records belong to ONE tower: a best height or time from a differently shaped tower means nothing
# (the HUD showed "Best 430 m" on a 416 m tower). A different tower version starts fresh records.
static func load_records() -> Dictionary:
	var cfg := _read()
	if int(cfg.get_value("records", "tower_version", -1)) != RageTower.TOWER_VERSION:
		cfg = ConfigFile.new()
	return {
		"best_time": _finite(cfg.get_value("records", "best_time", -1.0)),
		"clears": int(cfg.get_value("records", "clears", 0)),
		"best_height": int(cfg.get_value("records", "best_height", 0)),
		"biggest_fall": _finite(cfg.get_value("records", "biggest_fall", 0.0)),
	}


static func save_records(records: Dictionary) -> void:
	if read_only:
		return
	var cfg := _read()
	cfg.set_value("records", "tower_version", RageTower.TOWER_VERSION)
	for key in records:
		cfg.set_value("records", key, records[key])
	cfg.save(path())


static func has_run() -> bool:
	return not load_run().is_empty()


static func wipe() -> void:
	if read_only:
		return
	if FileAccess.file_exists(path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path()))


static func _read() -> ConfigFile:
	if blank:
		return ConfigFile.new()
	var cfg := ConfigFile.new()
	cfg.load(path())   # a missing or corrupt file simply reads as empty
	return cfg


static func _finite_list(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			out.append(_finite(x))
	return out


static func _finite(v: Variant) -> float:
	var f := float(v) if (v is float or v is int) else 0.0
	return f if is_finite(f) else 0.0
