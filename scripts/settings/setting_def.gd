class_name SettingDef
extends Resource
## One player setting (pause menu > Settings): one .tres in res://resources/settings/, listed
## in order in SettingDefs.LIST. Its row in the menu, its help text, its default and its range
## all come from here, and so does what it does: it works on Lab knobs (`targets`), and the
## Lab puts the setting on top of its own value whenever it sets that knob. So the game reads
## the knob as always, the Lab keeps its own number (your setting never ends up in the Lab's
## tuning), and every setting has its Lab twin by being built on one.
## A new setting = a file here + a line in SettingDefs.LIST. No code, unless it does something
## no Lab knob does (the overall volume, the window): then Settings.HOOKS has a line for it.

enum Kind { SLIDER, SWITCH, CHOICE }
## How it works on its knobs:
##   SCALE: the knob times the setting (mouse sensitivity 1.5 = the Lab's speed x 1.5).
##   ADD: the knob plus (setting - `neutral`) (field of view 100 = the Lab's base FOV + 5).
##   FLIP: an on/off knob, turned the other way when the setting is on (invert up / down).
##   BOTH: an on/off knob that's on only when the setting is on too (the crosshair ring).
##   EITHER: an on/off knob that's on when either is (always show the HUD).
##   PICK: once you've picked it, your pick replaces the knob; until then the Lab decides (sky detail).
##   NONE: works on no knob (its hook does the work).
enum How { SCALE, ADD, FLIP, BOTH, EITHER, PICK, NONE }
## How its value reads in the menu: 1.50x, 75%, 95°, or nothing (switches, choices).
enum Shown { TIMES, PERCENT, DEGREES, PLAIN }

## Saved under this name (user://settings.cfg): never rename one players already have.
@export var id := ""
@export var label := ""                  ## its name in the menu ("field of view")
@export var section := ""                ## the heading it sits under in the menu ("SCREEN")
@export_multiline var hint := ""         ## what it does, shown while it's picked or hovered
@export var kind := Kind.SLIDER

@export_group("Value")
@export var default_value := 1.0         ## sliders and choices: where it starts (a choice: which one, from 0)
@export var default_on := false          ## switches: on or off at the start
## Switches: on in the exported game (what friends get), off when run from the editor.
@export var on_in_builds := false
@export var min_value := 0.0
@export var max_value := 1.0
@export var step := 0.05
@export var shown := Shown.TIMES
@export var choices := PackedStringArray()   ## choices: their names, in order
## Choices whose knob takes other numbers than 0, 1, 2...: the knob's number for each choice, in
## the same order (frame rate limit: 30, 60, ... 0 = no limit). Empty: the choice's place is the number.
@export var choice_values := PackedFloat32Array()

@export_group("Works on")
## The Lab knobs it works on, as "Section/knob" ("Player/mouse_sensitivity"). Usually one; a
## setting that works on several (stick sensitivity: turning and looking up) lists them all.
@export var targets := PackedStringArray()
@export var how := How.SCALE
@export var neutral := 0.0               ## ADD: the setting value that adds nothing (95: the usual FOV)
@export var reset_keeps := false         ## "Defaults" leaves this one as it is (sound: on or off is yours)


func is_switch() -> bool:
	return kind == Kind.SWITCH


## Its starting value (a bool for switches, a float otherwise; choices: an int).
func start_value() -> Variant:
	match kind:
		Kind.SWITCH:
			return OS.has_feature("template") if on_in_builds else default_on
		Kind.CHOICE:
			return int(default_value)
	return default_value


## Its value as the menu shows it.
func text_of(v: Variant) -> String:
	match shown:
		Shown.TIMES:
			return "%.2fx" % float(v)
		Shown.PERCENT:
			return "%d%%" % roundi(float(v) * 100.0)
		Shown.DEGREES:
			return "%d°" % roundi(float(v))
	return str(v)


## The knob's value with this setting on top. `lab`: the Lab's value; `v`: the setting's;
## `picked`: the player has set it (PICK follows the Lab until then).
func combine(lab: Variant, v: Variant, picked: bool) -> Variant:
	match how:
		How.SCALE:
			return _like(lab, float(lab) * float(v))
		How.ADD:
			return _like(lab, float(lab) + float(v) - neutral)
		How.FLIP:
			return bool(lab) != bool(v)
		How.BOTH:
			return bool(lab) and bool(v)
		How.EITHER:
			return bool(lab) or bool(v)
		How.PICK:
			return _like(lab, knob_of(v)) if picked else lab
	return lab


## A choice's number for its knob (choice_values, if it has them).
func knob_of(v: Variant) -> Variant:
	if kind == Kind.CHOICE and not choice_values.is_empty():
		return choice_values[clampi(int(v), 0, choice_values.size() - 1)]
	return v


## The choice that gives the knob this number (the nearest one), for a choice the Lab decides.
func choice_of(knob: Variant) -> int:
	if choice_values.is_empty():
		return int(knob)
	var best := 0
	for i in choice_values.size():
		if absf(choice_values[i] - float(knob)) < absf(choice_values[best] - float(knob)):
			best = i
	return best


static func _like(lab: Variant, x: Variant) -> Variant:
	match typeof(lab):
		TYPE_INT:
			return roundi(float(x))
		TYPE_BOOL:
			return bool(x)
		TYPE_FLOAT:
			return float(x)
	return x
