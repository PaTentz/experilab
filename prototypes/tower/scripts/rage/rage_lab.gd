class_name RageLab
extends RefCounted

# THE PLAYABLE LAB (development builds only): play any section(s) of the rage tower on any layout, with the
# same overrides the bots take, in the REAL rage scene — so a playtest and the bots measure the same thing.
# Everything happens on ONE screen: the lab panel (RageLabPanel, F2) sits in the side panels beside the
# shaft, pauses the climb while open, rebuilds the tower in place and jumps to any section.
# Researched: Super Mario Maker's one-button edit/play switch (edits kept across it); live tuning while playing (GDTuner, Hot Tuner, Code Tuning: feel a change at once, then
# write the good value back); Celeste's debug map (teleport to any room); Shovel Knight's jump-to-stage dev
# menu; a SEPARATE save for testing; record where players fail (death heatmaps); keep debug UI hideable
# (it changes how testers see the game); never ship it.
#
# The real game clears all of this on entry (RageManager._lock_fairness), so lab settings never leak into
# a real climb. Saves go to user://tower_rage_lab.cfg; every lab climb writes a log to user://tower_lab_logs/.

const SETUP_PATH := "user://tower_rage_lab_setup.cfg"
const WIND_CYCLE_ON := 99   # wind_freeze value: the normal cycle

static var active := false
static var tower_seed: int = RageTower.TOWER_SEED
static var sections: Array = []        # section names to build (empty = the whole tower)
static var overrides: Dictionary = {}  # {section name: {key: value}} — RageTower.lab_set
static var overrides_text := ""        # the same, as typed (the bots' --lab-set syntax)
static var start_section := -1         # tower section index to start at (-1 = the bottom)
# live switches (no rebuild)
static var stick_landing := true       # RageTower.STICK_LANDING unless turned off
static var wind_freeze := WIND_CYCLE_ON   # or a fixed wind level (-2..2) in windy sections
static var infinite := false           # never run out of flings (try one jump many times)


static func begin() -> void:
	active = true
	RageTower.lab_only = sections.duplicate()
	RageTower.lab_set = overrides.duplicate(true)
	RageSave.lab = true


static func end() -> void:
	active = false
	RageTower.lab_only = []
	RageTower.lab_set = {}
	RageSave.lab = false


# One line for the HUD tag and the log.
static func label() -> String:
	var what := "whole tower" if sections.is_empty() else ", ".join(sections)
	return "LAB  %s  |  layout %d%s" % [what, tower_seed, "" if overrides_text == "" else "  |  " + overrides_text]


# The bots' --lab-set syntax: Name:key=value;key=value | Name2:key=value (values are JSON). Sets
# `overrides` and returns "" or an error to show.
static func parse_overrides(t: String) -> String:
	var out := {}
	for part in t.split("|", false):
		var colon := part.find(":")
		if colon < 0:
			return "Overrides need  Name:key=value  (got %s)" % part.strip_edges()
		var name := part.substr(0, colon).strip_edges()
		var known := false
		for sec in RageTower.SECTIONS:
			if sec.name == name:
				known = true
		if not known:
			return "No section called \"%s\"" % name
		var kv := {}
		for pair in part.substr(colon + 1).split(";", false):
			var eq := pair.find("=")
			if eq < 0:
				return "Overrides need key=value (got %s)" % pair.strip_edges()
			var v: Variant = JSON.parse_string(pair.substr(eq + 1))
			if v == null:
				return "Not a value: %s" % pair.substr(eq + 1).strip_edges()
			kv[pair.substr(0, eq).strip_edges()] = RageLabArgs._ints(v)
		out[name] = kv
	overrides = out
	overrides_text = t.strip_edges()
	return ""


static func save_setup() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("lab", "sections", sections)
	cfg.set_value("lab", "seed", tower_seed)
	cfg.set_value("lab", "overrides", overrides_text)
	cfg.set_value("lab", "sticky", stick_landing)
	cfg.save(SETUP_PATH)


static func load_setup() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETUP_PATH) != OK:
		return
	sections = cfg.get_value("lab", "sections", [])
	tower_seed = int(cfg.get_value("lab", "seed", RageTower.TOWER_SEED))
	if parse_overrides(str(cfg.get_value("lab", "overrides", ""))) != "":
		overrides = {}
		overrides_text = ""
	stick_landing = bool(cfg.get_value("lab", "sticky", true))