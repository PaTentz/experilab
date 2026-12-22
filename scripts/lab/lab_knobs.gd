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
##                                    each [section, things, tab, fight], and a fifth if some settings mean nothing: their names
## What is in a section (a node, or what lab_sections brings) may have these too:
##   func lab_needs() -> Dictionary   {setting: {switch: [values]}}: settings that do nothing till a switch is at one of the values.
##                                    Each shows only then (BladeStats)
##   func lab_switches(setting) -> Array[String]   other sections whose lab_needs() read that setting: they show anew too (Gun)
##   func lab_readout() -> String     a line over its settings, worked out from them (a gun: how fast it kills)
##   func lab_not_saved() -> PackedStringArray   settings for this session only: never saved (TestLauncher)
##   func lab_preview_sound(setting) -> String, func play(sound)   a play button by a sound's setting (Sfx)
##   func lab_knob_doc(setting) -> String        what a setting made in code does, which has no ## comment (Sfx)
## An enemy's sections are made for it (LabEnemyTabs). It has two more:
##   func lab_parts() -> Array        [name, node] of each part of it that gets a section (Fighter)
##   func lab_leaves_out() -> Array   settings it has from the script it builds on that do nothing on it (FighterDef, ShotDef)
##
## A number the Lab has saved for a setting lies over the one in the scene, the .tres and the script: changing it there does nothing
## till the Lab's is put back (docs/lab.md; the console's `where <setting>` tells).
##
## Sections come in tree order, the autoloads first; LabLayout says where each is shown and LabNames what each setting is called.
## Your saved tuning goes by section and setting: renaming or moving either needs a line in TuningMigrations, or what was saved for
## it is lost.

const GROUP := &"lab"   ## all that joined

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


## Where this one goes: [section, tab, changes the fight?]. Section "" = none of its own (it may still bring some: lab_sections).
static func of(n: Object) -> Array:
	var section := String(n.get("lab_section")) if "lab_section" in n else ""
	var tab := String(n.get("lab_tab")) if "lab_tab" in n else ""
	var fight: bool = n.get("lab_fight") == true if "lab_fight" in n else false
	return [section, tab, fight]
