class_name LabKnobs
## How anything puts its knobs in the Lab (F1) by itself: no Lab edit for a new system.
##
## A node joins GROUP (add_to_group(LabKnobs.GROUP), in its _init) and says where it goes:
##   var lab_section := "Hazards"   its section (every node with the same section shares it:
##                                  all the hazards in a level are tuned at once)
##   var lab_tab := "World"         the tab that section sits in ("" = a tab of its own)
##   var lab_fight := true          (optional) changing it changes the fight (a run with it
##                                  changed sets no best time): moves, items, weapons
##   var lab_group_tabs := {"Mouse": "Controls"}   (optional) one of its @export_groups shown
##                                  in another tab, under the group's name
##   func lab_sections() -> Array   (optional) more sections it brings, each
##                                  [section, objects, tab, fight]: things that aren't nodes
##                                  (a gun's stats files, the kill moment, the conditions);
##                                  an optional 5th entry: names of its knobs to leave out
## Its knobs are its @exports (float, int, bool, Color), each with a plain-words ## comment.
## Sections show in tree order (autoloads first); the Lab's TAB_ORDER orders the tabs and
## TAB_FIRST puts the shared rules at the top of theirs. Saved tuning and presets go by the
## section's name: renaming a section loses its saved values.

const GROUP := &"lab"


## Where `n` goes, as the Lab reads it: [section, tab, fight, group tabs]. Section "" = none of
## its own (it may still bring some through lab_sections()).
static func of(n: Object) -> Array:
	var section := String(n.get("lab_section")) if "lab_section" in n else ""
	var tab := String(n.get("lab_tab")) if "lab_tab" in n else ""
	var fight: bool = n.get("lab_fight") == true if "lab_fight" in n else false
	var groups: Dictionary = n.get("lab_group_tabs") if "lab_group_tabs" in n and n.get("lab_group_tabs") is Dictionary else {}
	return [section, tab, fight, groups]
