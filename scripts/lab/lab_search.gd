class_name LabSearch
extends ScrollContainer
## What the Lab's search box finds: every setting whose name, group or section has all the words you typed, under where it sits.
## Its place in the panel is in scenes/ui/lab_panel.tscn; LabPanel shows it instead of the tabs while there's something typed.

signal pointed_at(row: LabRow)

const MOST_ROWS := 120   ## more found than this: one line per place, click it for its settings (never cut off)

var rows := {}   ## "Section/setting" -> its LabRow, of those shown

@onready var _list: VBoxContainer = %SearchList


## One setting it found.
class Hit:
	var section: String
	var group: String
	var info: Dictionary   # (its property info: LabSection.settings)

	func _init(its_section: String, its_group: String, its_info: Dictionary) -> void:
		section = its_section
		group = its_group
		info = its_info

	## Where to find it again (Lab.path_of).
	func path() -> String:
		return Lab.path_of(section, group)


## Every setting that has all these words.
func matches(query: String) -> Array[Hit]:
	var words := query.to_lower().replace("_", " ").replace("colour", "color").replace("transparent", "transparency").split(" ", false)
	var out: Array[Hit] = []
	if words.is_empty():
		return out
	for title: String in Lab.section_titles():
		var group := ""
		for info: Dictionary in Lab.find_section(title).props:
			if LabSection.is_heading(info):
				group = info["name"]
				continue
			var said := _words_of(title, group, info)
			if Array(words).all(func(word: String) -> bool: return said.contains(word)):
				out.append(Hit.new(title, group, info))
	return out


# What a setting is found by.
func _words_of(title: String, group: String, info: Dictionary) -> String:
	var setting: String = info["name"]
	var entry := "%s/%s" % [title, group]   # (a group shown apart from its section: found by where it is)
	var category: String = Lab.place_of(entry if LabLayout.is_group(entry) else title)[1]
	var out := " ".join([title, category, group, LabLayout.group_name(title, group), setting.replace("_", " "), LabNames.of(title, setting)]).to_lower()
	if title.contains(": kill") or title.begins_with("Boss kill"):   # (what an enemy does when it dies, in any words)
		out += " enemy enemies die dies dying death deaths dead"
	if int(info["type"]) == TYPE_COLOR:   # ("color" finds every colour there is, whatever it's called)
		out += " color"
	if setting.contains("opacity") or setting.contains("_fade") or setting.begins_with("fade_") or setting == "trail_strength":
		out += " transparency"
	return out


## Shows what these words find (none: empties the list).
func show_results(query: String) -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	rows.clear()
	if query.strip_edges() == "":
		return
	var found := matches(query)
	_add_heading(_list, &"LabCount", "nothing found" if found.is_empty() else "%d found%s" % [found.size(),
		"  -  click a place to see its settings" if found.size() > MOST_ROWS else ""])
	if found.size() > MOST_ROWS:
		_list_places(found)
		return
	var last := ""
	for hit in found:
		var where := hit.path()
		if where != last:
			last = where
			_add_heading(_list, &"LabPlace", where.to_upper())
		_add_row(_list, hit)


# Too many to list at once: every place that has some, one line each ("ENEMIES > HASP > KILL SPARKS  (24)"), how
# enemies die first; click one and its settings open under it.
func _list_places(found: Array[Hit]) -> void:
	var places := {}   # place -> the Hits there, in order
	for hit in found:
		var where := "  ›  ".join(hit.path().split("  ›  ").slice(0, 3))
		(places.get_or_add(where, []) as Array).append(hit)
	var is_death := func(where: String) -> bool: return (places[where][0] as Hit).section.contains(": kill")
	for where: String in places.keys().filter(is_death) + places.keys().filter(func(w: String) -> bool: return not is_death.call(w)):
		var its: Array = places[where]
		var fold := LabFold.new("%s  (%d)" % [where.to_upper(), its.size()], &"LabGroup")
		fold.show_folded(true)
		fold.clicked.connect(func() -> void:
			fold.show_folded(not fold.is_folded())
			if fold.box.get_child_count() == 0:   # (its rows are made the first time it's opened)
				_fill_place(fold.box, its))
		_list.add_child(fold)


# The settings found in one place, under small headings.
func _fill_place(box: VBoxContainer, found: Array) -> void:
	var last := ""
	for hit: Hit in found:
		var part := "  ›  ".join(hit.path().split("  ›  ").slice(3))
		if part != last:
			last = part
			_add_heading(box, &"LabPart", part)
		_add_row(box, hit)


func _add_heading(into: Control, look: StringName, text: String) -> void:
	var line := Label.new()
	line.theme_type_variation = look
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (a long one never widens the panel)
	into.add_child(line)


func _add_row(into: Control, hit: Hit) -> void:
	var row := LabRow.new(hit.section, hit.info)
	row.greys_out = true
	row.pointed_at.connect(pointed_at.emit)
	into.add_child(row)
	row.refresh()
	rows["%s/%s" % [row.section, row.setting]] = row
