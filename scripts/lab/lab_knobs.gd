class_name LabKnobs
## How anything puts its knobs in the Lab (F1) by itself: no Lab edit for a new system.
##
## A node joins GROUP (add_to_group(LabKnobs.GROUP), in its _init) and says where it goes:
##   var lab_section := "Hazards"   its section (every node with the same section shares it:
##                                  all the hazards in a level are tuned at once)
##   var lab_tab := "World"         the tab that section sits in ("" = a tab of its own)
##   var lab_fight := true          (optional) changing it changes the fight (a run with it
##                                  changed sets no best time): moves, items, weapons
##   func lab_sections() -> Array   (optional) more sections it brings, each
##                                  [section, objects, tab, fight]: things that aren't nodes
##                                  (a gun's stats files, the kill moment, the conditions);
##                                  an optional 5th entry: names of its knobs to leave out
## Its knobs are its @exports (float, int, bool, Color), each with a plain-words ## comment.
## A section's first object may have func lab_needs() -> Dictionary: {setting: {switch: [values]}},
## the settings that only do something with a switch set; the Lab shows each only then (BladeStats).
## It may have func lab_switches(setting) -> Array[String] too: other sections whose lab_needs() read that setting (Gun).
## Sections show in tree order (autoloads first); LabLayout says the tabs, their
## categories and which group of a section sits apart from it; a section it doesn't list gets a
## category of its own in the tab it names. Saved tuning and presets go by the
## section's name: renaming a section loses its saved values.

const GROUP := &"lab"


## Where `n` goes, as the Lab reads it: [section, tab, fight]. Section "" = none of
## its own (it may still bring some through lab_sections()).
static func of(n: Object) -> Array:
	var section := String(n.get("lab_section")) if "lab_section" in n else ""
	var tab := String(n.get("lab_tab")) if "lab_tab" in n else ""
	var fight: bool = n.get("lab_fight") == true if "lab_fight" in n else false
	return [section, tab, fight]
