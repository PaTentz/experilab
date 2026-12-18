class_name RageLabArgs
extends RefCounted

# THE LAB's command-line options, shared by the jump bot and the climber. Development only.
#   --lab=Name,Name             build only these sections (a short lab tower: floor, them, summit)
#   --lab-set=Name:key=value;key=value|Name2:key=value
#                               override section settings; values are JSON
#                               (e.g. --lab-set='Maintenance Shaft:pieces={"pillar":1};piece_chance=1.0')
#   --tower-seed=N              another tower seed (the lab measures many seeds, not one lucky one)
# Returns the tower seed to generate with.
# --stick-landing=0  turn sticky landing (player.gd stick_landing, RageTower.STICK_LANDING) off
static var stick_landing := RageTower.STICK_LANDING


static func apply() -> int:
	var seed_v: int = RageTower.TOWER_SEED
	RageTower.lab_only = []
	RageTower.lab_set = {}
	stick_landing = RageTower.STICK_LANDING
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lab="):
			for n in a.trim_prefix("--lab=").split(",", false):
				RageTower.lab_only.append(n.strip_edges())
		elif a.begins_with("--lab-set="):
			for part in a.trim_prefix("--lab-set=").split("|", false):
				var colon := part.find(":")
				if colon < 0:
					push_error("lab-set needs Name:key=value, got %s" % part)
					continue
				var name := part.substr(0, colon).strip_edges()
				var kv: Dictionary = {}
				for pair in part.substr(colon + 1).split(";", false):
					var eq := pair.find("=")
					if eq < 0:
						continue
					kv[pair.substr(0, eq).strip_edges()] = _ints(JSON.parse_string(pair.substr(eq + 1)))
				RageTower.lab_set[name] = kv
		elif a.begins_with("--stick-landing"):
			stick_landing = a != "--stick-landing=0"
		elif a.begins_with("--tower-seed="):
			seed_v = int(a.trim_prefix("--tower-seed="))
	return seed_v


# JSON reads every number as a float; whole numbers go back to ints (a tile width or row count must be whole).
# (JSON also sorts dictionary keys, so a pieces table from --lab-set can roll different pieces than the same
# table in SECTIONS: same option, other random picks.)
static func _ints(v: Variant) -> Variant:
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return (v as Array).map(_ints)
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ints(v[k])
		return d
	return v


# A one-line description for reports.
static func label() -> String:
	if RageTower.lab_only.is_empty() and RageTower.lab_set.is_empty():
		return "official tower"
	return "LAB %s %s" % [",".join(RageTower.lab_only), JSON.stringify(RageTower.lab_set)]
