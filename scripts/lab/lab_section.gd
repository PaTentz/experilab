class_name LabSection
extends RefCounted
## One section of the Lab ("Sword", "Hazards", "Hasp: move leap"): the things in it and their settings, which are their exported
## numbers, switches, choices and colors. The Lab makes one for every section named by what joins it (LabKnobs, LabEnemyTabs).
##
## The things may have different scripts: a system cut into several scripts keeps its one section, and everything saved in it.
## Then the section shows the settings of all of them, one script's after the other's, groups with the same name as one, and each
## setting goes to the things that have it. One rule: two of those scripts can't both make a setting with the same name, a file
## has one number for the two. The first one's works, and `clashes` says which is in the way (the Lab prints it as an error).
## A setting they both have from the script they build on is one setting, for all of them.

const KINDS_OF_SETTING := [TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_COLOR]   ## what can be a setting
## An export group with this name holds one placed piece's own settings (a cabinet's game and
## colour, a door's mode): set in the editor per piece, never a Lab knob (one knob would set every piece).
const PLACED_GROUP := "Placed"
## ...and one with this name is how a body stands right now: its animations set it every frame.
const POSE_GROUP := "Pose"

var title: String
var objects: Array = []   ## the things in it; one may be gone already (here() leaves those out)
var settings: Array = []   ## its settings in the order they show: property infos ("declared_in": the script that makes it)
var props: Array = []   ## the same, with their group headings between them (is_heading)
var tab := ""   ## the Lab tab it asks for ("" = one of its own); LabLayout decides
var fight := false   ## changing it changes the fight: no best time with it off MAIN
var of_fight := false   ## an enemy's or its arena's (LabEnemyTabs): it comes and goes with them
var shown_as := ""   ## the name it goes by inside its category ("" = made from its title: LabLayout.short_name)
var clashes := PackedStringArray()   ## settings two of its scripts both make, in words

static var _read_before := {}   # what a kind of thing has, read once: [script, what's left out, ...] -> what _read_one says

var _needs := {}   # what lab_needs() of its things says, once asked
var _leave_out: Array   # settings that mean nothing here
var _more_needs: Dictionary   # what its settings need besides, from who brings it (LabKnobs, lab_sections); "" = all of them
var _of_script := {}   # script -> {setting: info} of the things in here that have it


func _init(its_title: String, things: Array, leave_out: Array = [], more_needs := {}) -> void:
	title = its_title
	_leave_out = leave_out
	_more_needs = more_needs
	for o: Variant in things:
		if is_instance_valid(o):
			objects.append(o)
	_read_settings()


## Read every kind of thing again from now on (a new level: an edited script may have other settings).
static func forget() -> void:
	_read_before.clear()


static func is_heading(property: Dictionary) -> bool:
	return property["usage"] & PROPERTY_USAGE_GROUP


# ---------------------------------------------------------------- the things in it

func add(o: Object) -> void:
	if objects.has(o):
		return
	sweep()
	objects.append(o)
	if not _of_script.has(o.get_script()):
		_read_settings()


func remove(o: Object) -> void:
	objects.erase(o)
	_leave_out_gone_settings()


## Lets go of what is gone, or is going this frame. True when something went.
func sweep() -> bool:
	var left := objects.filter(func(o: Variant) -> bool: return is_instance_valid(o) and not (o is Node and (o as Node).is_queued_for_deletion()))
	if left.size() == objects.size():
		return false
	objects = left
	_leave_out_gone_settings()
	return true


# The settings of a script whose last thing went go with it. (All of them gone: they stay for the next one, an enemy of that kind.)
func _leave_out_gone_settings() -> void:
	var scripts := here().map(func(o: Object) -> Script: return o.get_script())
	if not scripts.is_empty() and not _of_script.keys().all(func(script: Script) -> bool: return scripts.has(script)):
		_read_settings()


## The things one of its settings goes to: all that have it (one may be gone: check it).
func owners(setting: String) -> Array:
	if _of_script.size() == 1:
		return objects
	return objects.filter(func(o: Variant) -> bool: return is_instance_valid(o) and (_of_script[o.get_script()] as Dictionary).has(setting))


## The first thing that has it, for reading its value (null: none is here any more).
func owner(setting: String) -> Object:
	for o: Variant in owners(setting):
		if is_instance_valid(o):
			return o
	return null


## The things in it that are still there.
func here() -> Array[Object]:
	var out: Array[Object] = []
	for o: Variant in objects:
		if is_instance_valid(o):
			out.append(o)
	return out


## Never two things of one kind in it: what's here is one player's, one gun's (not all the hazards of a level).
func is_one_of_each() -> bool:
	var seen := []
	for o in here():
		if seen.has(o.get_script()):
			return false
		seen.append(o.get_script())
	return not seen.is_empty()


# ---------------------------------------------------------------- their settings

func info(setting: String) -> Dictionary:
	for made: Dictionary in _of_script.values():
		if made.has(setting):
			return made[setting]
	return {}


func has(setting: String) -> bool:
	return not info(setting).is_empty()


## [name, number] of each item of a choice (@export_enum): "Name:5" says its number, else they count up.
static func choices(property: Dictionary) -> Array:
	var out := []
	var next := 0
	for item in String(property.get("hint_string", "")).split(",", false):
		var number := int(item.get_slice(":", 1)) if item.contains(":") else next
		out.append([item.get_slice(":", 0), number])
		next = number + 1
	return out


## The group heading it's under ("" = none).
func group_of(setting: String) -> String:
	var group := ""
	for i: Dictionary in props:
		if is_heading(i):
			group = i["name"]
		elif i["name"] == setting:
			return group
	return ""


## The names of the settings this one of its things has.
func settings_of(o: Object) -> Array:
	return (_of_script[o.get_script()] as Dictionary).keys()


## The settings a place of the layout shows: `entry` is this section (all of it but the groups listed apart from it), or one such
## group of it ("Section/Group").
func settings_at(entry: String) -> Array[String]:
	var apart := LabLayout.groups_apart(title)
	var only := entry.trim_prefix(title + "/") if entry != title else ""
	var out: Array[String] = []
	var group := ""
	for i: Dictionary in props:
		if is_heading(i):
			group = i["name"]
		elif (group == only) if only != "" else not apart.has(group):
			out.append(String(i["name"]))
	return out


# Every setting of the things in it: one script's, then the next one's, sorted into groups (LabLayout).
func _read_settings() -> void:
	_needs.clear()
	_of_script.clear()
	clashes.clear()
	var firsts: Array[Object] = []   # one of each script
	for o in here():
		if not _of_script.has(o.get_script()):
			_of_script[o.get_script()] = {}
			firsts.append(o)
	if firsts.size() == 1:
		var read := _read_one(firsts[0])
		props = read[0]
		settings = (read[1] as Dictionary).values()
		_of_script[firsts[0].get_script()] = read[1]
		return
	var all: Array = []
	var by := {}   # setting -> its info
	for o in firsts:
		all.append({"name": "", "usage": PROPERTY_USAGE_GROUP})   # (what the last script's last group was ends here)
		for i in _settings_on(o):
			var setting := String(i["name"])
			if is_heading(i):
				all.append(i)
				continue
			if not by.has(setting):
				by[setting] = i
				all.append(i)
			elif by[setting]["declared_in"] != i["declared_in"]:
				clashes.append("Lab: %s and %s both make a setting called \"%s\" in the section \"%s\". One saved number can't be two: only the first one's shows and is saved. Rename one of them, or give it a section of its own." % [
					by[setting]["declared_in"], i["declared_in"], setting, title])
				continue
			(_of_script[o.get_script()] as Dictionary)[setting] = i
	props = LabLayout.regroup(title, all)
	settings = _by_name(props).values()


# [props, {setting: info}] of a section with only this script in it. The same for everything with the same script (20 enemies bring
# several sections each, all of the same few kinds): read once. (Not of a node that shows other ones by how it's
# set, a hazard: _validate_property. A body part has that for the editor only.)
func _read_one(o: Object) -> Array:
	var key := [o.get_script(), _leave_out, title if LabLayout.has_own_order(title) else "", _its_own_out(o)]
	if _read_before.has(key):
		return _read_before[key]
	var grouped := LabLayout.regroup(title, _settings_on(o))
	var read := [grouped, _by_name(grouped)]
	if o is Resource or o is BodyPart or not o.has_method("_validate_property"):
		_read_before[key] = read
	return read


# What a node leaves out itself. (A resource's: who brings its section asks it.)
static func _its_own_out(o: Object) -> Array:
	return o.call("lab_leaves_out") if o is Node and o.has_method("lab_leaves_out") else []


# {setting: info}, in their order, without the headings.
static func _by_name(infos: Array) -> Dictionary:
	var out := {}
	for i: Dictionary in infos:
		if not i["usage"] & PROPERTY_USAGE_GROUP:
			out[i["name"]] = i
	return out


# What of this thing can be a setting, under its group headings. Godot lists a script's own before what the script it builds on
# has: turned round, so what every enemy or every weapon has comes first.
func _settings_on(o: Object) -> Array[Dictionary]:
	var its_own_out := _its_own_out(o)
	var part: Array = []
	var parts: Array = [part]
	var script_parts: Array = []
	var declared_in := ""
	var hidden := false   # inside a group that isn't for tuning
	for i: Dictionary in o.get_property_list():
		var usage: int = i["usage"]
		if usage & PROPERTY_USAGE_CATEGORY:   # a class or script begins (it ends any group of the last)
			hidden = false
			part = [{"name": "", "usage": PROPERTY_USAGE_CATEGORY}]
			declared_in = String(i.get("hint_string", ""))
			if declared_in.ends_with(".gd"):
				script_parts.push_front(part)
			else:
				parts.append(part)
		elif usage & PROPERTY_USAGE_GROUP:
			hidden = i["name"] in [PLACED_GROUP, POSE_GROUP]
			if not hidden:
				part.append(i)
		elif not hidden and usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR and i["type"] in KINDS_OF_SETTING \
				and not String(i["name"]) in _leave_out and not String(i["name"]) in its_own_out:
			i["declared_in"] = declared_in
			part.append(i)
	var all: Array = []
	for p: Array in parts + script_parts:
		all.append_array(p)
	var out: Array[Dictionary] = []
	for n in all.size():
		var i: Dictionary = all[n]
		var usage: int = i["usage"]
		if usage & PROPERTY_USAGE_GROUP and (n + 1 == all.size() or all[n + 1]["usage"] & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_CATEGORY)):
			continue   # (no heading over nothing: the engine's own groups)
		if not usage & PROPERTY_USAGE_CATEGORY:
			out.append(i)
	return out


# ---------------------------------------------------------------- what its things say about them (LabKnobs lists the methods)

## {setting: {switch: [the values of it that setting works with]}}: the ones that do nothing without a switch set.
## (Asked once: what a thing answers there never changes.)
func needs() -> Dictionary:
	if _needs.is_empty():
		_needs[&"asked"] = true
		var all := {}
		for o in _that_have(&"lab_needs"):
			all.merge(o.call("lab_needs"))
		for setting: String in all.keys():
			if _leave_out.has(setting):   # (not here)
				all.erase(setting)
				continue
			var need: Dictionary = (all[setting] as Dictionary).duplicate()
			for switch: String in need.keys():
				if _leave_out.has(switch):   # (nor is this switch: it can't be in the way)
					need.erase(switch)
			if need.is_empty():
				all.erase(setting)
			else:
				all[setting] = need
		if not _more_needs.is_empty():
			for its: Dictionary in settings:
				var setting := String(its["name"])
				var need := LabKnobs.both(LabKnobs.both(all.get(setting, {}), _more_needs.get("", {})), _more_needs.get(setting, {}))
				if not need.is_empty():
					all[setting] = need
		_needs[&"all"] = all
	return _needs[&"all"]


## Other settings only do something with this one set right.
func is_switch(setting: String) -> bool:
	return needs().values().any(func(need: Dictionary) -> bool: return LabKnobs.switches_of(need).has(setting))


## The line over its settings, worked out from them ("" = none).
func readout() -> String:
	var lines := PackedStringArray()
	for o in _that_have(&"lab_readout"):
		var line := str(o.call("lab_readout"))
		if line != "":
			lines.append(line)
	return "\n".join(lines)


## Only for this session: never written to a file, the game always starts with it as its script has it.
func is_not_saved(setting: String) -> bool:
	return _that_have(&"lab_not_saved").any(func(o: Object) -> bool: return (o.call("lab_not_saved") as PackedStringArray).has(setting))


# The first thing of each script that has this method (all with one script say the same).
func _that_have(method: StringName) -> Array[Object]:
	var out: Array[Object] = []
	var asked := []
	for o: Variant in objects:
		if asked.size() == _of_script.size():
			break
		if is_instance_valid(o) and not asked.has(o.get_script()):
			asked.append(o.get_script())
			if o.has_method(method):
				out.append(o)
	return out
