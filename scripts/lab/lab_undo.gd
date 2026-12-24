class_name LabUndo
## What you changed in the Lab since the game started, to take back one step at a time: its Undo button (Lab.undo). A step is one
## setting you changed (a whole drag of a slider is one), or everything a reset or a preset changed at once. Each side of an A/B
## compare has its own.

const ONE_DRAG := 1000   ## the same setting changed again within this many milliseconds: still the same step


## One thing you did.
class Step:
	var said := ""   ## what it was, in words
	var was := {}   ## the numbers saved before it: {section: {setting: value}}, null = there was none
	var picks := {}   ## what you had picked in the pause menu, and the change let go of: {setting's id: value}
	var file := ""   ## a preset it wrote over...
	var text := ""   ## ...and what was in it
	var _last := 0   # when it was last added to

	## It changed one setting, this one.
	func is_only(section: String, setting: String) -> bool:
		return file == "" and was.size() == 1 and was.has(section) and (was[section] as Dictionary).size() == 1 and (was[section] as Dictionary).has(setting)


var _steps: Array[Step] = []
var _open: Step   # what changes now is all part of this one


## Everything noted until end() is one step.
func begin(said: String) -> void:
	_open = Step.new()
	_open.said = said


func end() -> void:
	if not _open.was.is_empty() or not _open.picks.is_empty():
		_steps.append(_open)
	_open = null


## A setting is about to be saved as something else: `was` is what is saved for it now (null: nothing).
func note(section: String, setting: String, was: Variant, said: String) -> void:
	var its: Dictionary = _step_for(section, setting, said).was.get_or_add(section, {})
	if not its.has(setting):
		its[setting] = was


## Changing a setting let go of what you had picked for it in the pause menu.
func note_picks(section: String, setting: String, picks: Dictionary, said: String) -> void:
	_step_for(section, setting, said).picks.merge(picks)


# The step this belongs to: what's going on now, the same drag, or a new one.
func _step_for(section: String, setting: String, said: String) -> Step:
	if _open != null:
		return _open
	var last: Step = _steps[-1] if not _steps.is_empty() else null
	if last != null and last.is_only(section, setting) and Time.get_ticks_msec() - last._last < ONE_DRAG:
		last._last = Time.get_ticks_msec()
		return last
	var step := Step.new()
	step.said = said
	step._last = Time.get_ticks_msec()
	_steps.append(step)
	return step


## A preset is about to be written over: `text` is what is in it now.
func note_file(file: String, text: String, said: String) -> void:
	var step := Step.new()
	step.said = said
	step.file = file
	step.text = text
	_steps.append(step)


## What would be taken back now, in words ("" = there is nothing).
func says() -> String:
	return _steps[-1].said if not _steps.is_empty() else ""


## How many settings the last step changed.
func last_size() -> int:
	return TuningFiles.count(_steps[-1].was) if not _steps.is_empty() else 0


## The last step, off the list (null: there is none).
func take() -> Step:
	return null if _steps.is_empty() else _steps.pop_back()


## What changes next is a step of its own, also the same setting again (a reset of it, or you went to the other A/B side).
func settle() -> void:
	if not _steps.is_empty():
		_steps[-1]._last = -ONE_DRAG


func copy() -> LabUndo:
	var out := LabUndo.new()
	out._steps = _steps.duplicate()
	return out
