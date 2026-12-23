@tool
class_name TuningFiles
## The files saved tuning lives in: where they are, reading and writing them, and which one the game starts with. A tuning is
## {"Section": {"setting": value}}, only what isn't the files' own number, and what MAIN has (in an exported game: only what isn't
## MAIN's). Used by the Lab, and by the level builder's movement ruler.
##
## In the project they are in res://lab, readable and made to be edited by hand too: active.json (yours, not in git), presets/
## (MAIN.json is how the game is meant to be), folds.json and ab.json (this PC's), backups/ (copies the Lab makes by itself). An exported
## game can't write into its own folder: there they are in user://lab, and it has MAIN inside it.

const BACKUPS_KEPT := 40   ## the newest this many stay, as with the recordings (lab/runs)
const MAIN_PACKED := "res://main_tuning.json"   ## the MAIN preset in an exported game (addons/build_stamp puts it in)


# ---------------------------------------------------------------- where they are

static func folder() -> String:
	return "user://lab" if OS.has_feature("template") else "res://lab"


## Your numbers. (In an exported game under another name: an older version of it kept changes to other defaults.)
static func active_path() -> String:
	return folder() + ("/changes.json" if OS.has_feature("template") else "/active.json")


static func preset_folder() -> String:
	return folder() + "/presets"


## Copies the Lab keeps before something changes a lot at once (back_up).
static func backup_folder() -> String:
	return folder() + "/backups"


## Which groups of the Lab you folded.
static func folds_path() -> String:
	return folder() + "/folds.json"


## The two A/B slots.
static func ab_path() -> String:
	return folder() + ("/ab_changes.json" if OS.has_feature("template") else "/ab.json")


# ---------------------------------------------------------------- what the game starts with

## Your tuning as the game starts: active.json, whatever it holds. A project fresh from GitHub has none yet, and one with a typo
## in it won't read: then it's the MAIN preset. (Not in an exported game: it has MAIN underneath already, Lab.start_from.)
static func starting_tuning(active := active_path(), presets := preset_folder()) -> Dictionary:
	if reads(active):
		return read_tuning(active)
	return {} if OS.has_feature("template") else main_preset(presets)


## How the game is meant to be: the MAIN preset ({} when there is none).
static func main_preset(presets := preset_folder()) -> Dictionary:
	return without_place(read_tuning(presets + "/MAIN.json"))


## A tuning less the place you were in when it was saved: that is where you were, not a number.
static func without_place(tuning: Dictionary) -> Dictionary:
	var its_own: Variant = tuning.get("Lab", {})
	if its_own is Dictionary:
		(its_own as Dictionary).erase("play_mode")
	return tuning


## How many settings a tuning holds.
static func count(tuning: Dictionary) -> int:
	var n := 0
	for section: String in tuning:
		if tuning[section] is Dictionary:
			n += (tuning[section] as Dictionary).size()
	return n


# ---------------------------------------------------------------- reading and writing

## The saved tuning in a file, old names brought up to today's ({} when it isn't there or won't read).
static func read_tuning(path: String) -> Dictionary:
	return TuningMigrations.carry_over(read(path))


static func read(path: String) -> Dictionary:
	var data: Variant = parse(text_of(path))
	if data == null:
		push_warning("Lab: could not parse %s" % path)
		return {}
	return data


## What is in the file ("" when it isn't there).
static func text_of(path: String) -> String:
	var file := SafeFile.json_file(path)
	return FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""


## What is written in this text: an empty one is nothing ({}), one with a mistake in it is null.
static func parse(text: String) -> Variant:
	if text.strip_edges().is_empty():
		return {}
	var json := JSON.new()   # (not JSON.parse_string: a typo in a file edited by hand is no error of the game's)
	return json.data if json.parse(text) == OK and json.data is Dictionary else null


## The file is there (an empty one too) and it reads.
static func reads(path: String) -> bool:
	return FileAccess.file_exists(SafeFile.json_file(path)) and not is_broken(path)


## There is something in the file, and it won't read.
static func is_broken(path: String) -> bool:
	return parse(text_of(path)) == null


## Returns the text it wrote ("" when it couldn't).
static func write(path: String, data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var text := JSON.stringify(data, "  ", true) + "\n"
	return text if SafeFile.write_text(path, text) else ""


## Keeps a copy in this folder, named after the time and what came next ("2026-12-23 14.05.12 before Reset ALL.json"). Not when
## the newest one there holds the same.
static func back_up(into: String, data: Dictionary, why: String) -> void:
	var kept := backups(into)
	if not kept.is_empty() and read("%s/%s.json" % [into, kept[0]]) == data:
		return
	var time := Time.get_datetime_string_from_system(false, true).replace(":", ".")
	if not kept.is_empty() and kept[0].begins_with(time):   # (more in one second: numbered, so by name they stay in order)
		time += "-%02d" % (maxi(kept[0].trim_prefix(time + "-").get_slice(" ", 0).to_int(), 1) + 1 if kept[0].begins_with(time + "-") else 2)
	var name_of := "%s %s" % [time, why.validate_filename()]
	if write("%s/%s.json" % [into, name_of], data) == "":
		return
	for old in backups(into).slice(BACKUPS_KEPT):
		DirAccess.remove_absolute("%s/%s.json" % [into, old])


## The backups in this folder by name, the newest first.
static func backups(from: String) -> PackedStringArray:
	var out := names_in(from)
	out.sort()
	out.reverse()
	return out


## The tunings in a folder, by name.
static func names_in(from: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(from) if DirAccess.dir_exists_absolute(from) else PackedStringArray():
		if file.ends_with(".json"):
			out.append(file.get_basename())
	return out


# ---------------------------------------------------------------- values

## A setting's value as it goes into a file.
static func to_json(value: Variant) -> Variant:
	return "#" + (value as Color).to_html(true) if value is Color else value


## A value from a file, as a setting of this type (TYPE_...) takes it.
static func from_json(value: Variant, type: int) -> Variant:
	match type:
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_BOOL:
			return bool(value)
		TYPE_COLOR:
			return Color.html(str(value)) if Color.html_is_valid(str(value)) else Color.WHITE
	return value


## The same value, give or take what a file or a slider rounds off.
static func same(a: Variant, b: Variant) -> bool:
	const NUMBERS := [TYPE_FLOAT, TYPE_INT, TYPE_BOOL]
	if NUMBERS.has(typeof(a)) and NUMBERS.has(typeof(b)):
		return is_equal_approx(float(a), float(b))
	if a is Color and b is Color:
		return (a as Color).is_equal_approx(b)
	return typeof(a) == typeof(b) and a == b
