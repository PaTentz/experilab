class_name LabKnobs
## How anything puts its settings in the Lab (F1) by itself: no Lab code for a new system.
##
## A node calls LabKnobs.join(self), in its _init or as it comes into the level. Its settings are its @exports (float, int, bool,
## Color), each with a plain ## comment beside it: the Lab shows that. One that comes later (a fight started again builds its arena
## anew) gets your numbers too. It says where they go with these, all optional but the first:
##   var lab_section := "Hazards"     its section. All with the same one share it: one number for all the hazards of a level. They
##                                    may have different scripts (a system in several scripts keeps one section): each setting goes
##                                    to those that have it, and no two scripts may make one with the same name (LabSection)
##   var lab_tab := "World"           the tab it's in if LabLayout doesn't list it ("" = a tab of its own). One that is listed goes
##                                    where LabLayout says; a test fails when the two say something else
##   var lab_fight := true            changing it changes the fight: a run with it off MAIN sets no best time (moves, items, weapons)
##   func lab_sections() -> Array     more sections it brings, of things that aren't nodes (a gun's stats files, the kill moment):
##                                    each [section, things, tab, fight], and a fifth if some settings mean nothing: their names.
##                                    A sixth: what more its settings need, said as in lab_needs(), when only who brings it knows
##                                    (what goes with a gun's Right Mouse: GunLab). "" for all of them. It adds to their own needs.
##                                    A section another brings can get needs this way too: name it with no things
## What is in a section (a node, or what lab_sections brings) may have these too:
##   func lab_needs() -> Dictionary   {setting: {switch: [values]}}: settings that do nothing till a switch is at one of the values.
##                                    Each shows only then (BladeStats). All its switches have to be right; {LabKnobs.ANY: [{...}, {...}]}
##                                    in it: one of these is enough. A switch of another section goes by both names ("Ammo/endless").
##                                    It says the same every time (asked once). A number has LabKnobs.SOME for "anything more than 0" (MORE_THAN_ONE: more than 1). One switch for nearly all: all_behind()
##   func lab_readout() -> String     a line over its settings, worked out from them (a gun: how fast it kills)
##   func lab_not_saved() -> PackedStringArray   settings for this session only: never saved (TestLauncher)
##   func lab_preview_sound(setting) -> String, func play(sound)   a play button by a sound's setting (Sfx)
##   func lab_knob_doc(setting) -> String        what a setting made in code does, which has no ## comment (Sfx)
##   func lab_leaves_out() -> Array   settings that aren't in the Lab at all: nothing uses them yet, or they do nothing on this one
##                                    (a node; an enemy's files: FighterDef, ShotDef)
## An enemy's sections are made for it (LabEnemyTabs). It has one more:
##   func lab_parts() -> Array        [name, node] of each part of it that gets a section (Fighter)
##
## A number the Lab has saved for a setting lies over the one in the scene, the .tres and the script: changing it there does nothing
## till the Lab's is put back (docs/lab.md; the console's `where <setting>` tells).
##
## Sections come in tree order, the autoloads first; LabLayout says where each is shown and LabNames what each setting is called.
## Your saved tuning goes by section and setting: renaming or moving either needs a line in TuningMigrations, or what was saved for
## it is lost.

const GROUP := &"lab"   ## all that joined
const ANY := "any of"   ## (lab_needs) one of the needs listed is enough
const SOME := "more than 0"   ## (lab_needs) any number above 0
const MORE_THAN_ONE := "more than 1"   ## (lab_needs) any number above 1 (how many of something)

static var latecomers := Callable()   ## the Lab's: told of each one as it comes into the game (Lab.take_in). It's not called by its name here: what has settings may be loaded before the autoloads are there

## `n` has settings for the Lab.
static func join(n: Node) -> void:
	n.add_to_group(GROUP)
	if n.is_inside_tree():
		_came(n)
	else:
		n.tree_entered.connect(_came.bind(n), CONNECT_ONE_SHOT)


# The Lab looks through the group as a level starts; one that comes after that is told to it.
static func _came(n: Node) -> void:
	if latecomers.is_valid():
		latecomers.call(n)


## For lab_needs(): every setting of this thing only does something with this need met, but the ones in `except` (the switch itself is one).
static func all_behind(o: Object, need: Dictionary, except: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	for p: Dictionary in (o.get_script() as Script).get_script_property_list():
		var setting: String = p["name"]
		if p["usage"] & PROPERTY_USAGE_EDITOR and p["type"] != TYPE_NIL and not need.has(setting) and not except.has(setting):
			out[setting] = need.duplicate()
	return out


## One need that asks for both of these.
static func both(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for switch: String in b:
		if not out.has(switch):
			out[switch] = b[switch]
		elif switch == ANY:   # (one of each list: every pair of them)
			var pairs := []
			for one: Dictionary in a[ANY]:
				for other: Dictionary in b[ANY]:
					pairs.append(both(one, other))
			out[ANY] = pairs
		else:
			out[switch] = (a[switch] as Array).filter(func(value: Variant) -> bool: return (b[switch] as Array).has(value))
	return out


## Every switch a need of lab_needs() looks at.
static func switches_of(need: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for switch: String in need:
		if switch == ANY:
			for one: Dictionary in need[ANY]:
				out.append_array(switches_of(one))
		else:
			out.append(switch)
	return out


## Where this one goes: [section, tab, changes the fight?]. Section "" = none of its own (it may still bring some: lab_sections).
static func of(n: Object) -> Array:
	var section := String(n.get("lab_section")) if "lab_section" in n else ""
	var tab := String(n.get("lab_tab")) if "lab_tab" in n else ""
	var fight: bool = n.get("lab_fight") == true if "lab_fight" in n else false
	return [section, tab, fight]
