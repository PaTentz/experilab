class_name LabSearch
extends ScrollContainer
## What the Lab's search box finds: every setting whose name, group or section has the words you typed, under where it sits, the
## best match first. A word may also be its tab's ("enemy health"), but not all of them: "world" isn't everything in World.
## Nothing goes by that name: the ones whose explanation has the words.
## The same list shows what you changed (show_changed): all that isn't as MAIN has it.
## Its place in the panel is in scenes/ui/lab_panel.tscn; LabPanel shows it instead of the tabs while there's something typed, or
## Changed is on.

signal pointed_at(row: LabRow)

const MOST_ROWS := 120   ## more found than this: one line per place, click it for its settings (never cut off)

## A word people use -> what the Lab calls it (it finds both).
const CALLED := {
	"hp": ["health"], "dmg": ["damage"], "bleed": ["blood"], "bleeding": ["blood"], "gore": ["blood", "body pieces", "pieces of the body", "chunks"],
	"invincible": ["untouchable", "invulnerable"], "invincibility": ["untouchable", "invulnerable"], "iframes": ["untouchable"], "i-frames": ["untouchable"],
	"color": ["colour"], "colour": ["color"], "colors": ["color", "colour"], "colours": ["color"], "transparent": ["transparency"], "wallrun": ["wall-run"], "walljump": ["wall jump"],
	"slowmo": ["slow motion"], "slow-mo": ["slow motion"],
}
## With one of these you are after how enemies die: that comes first then. With any other word it comes last: it is most of what
## there is, and every enemy has it.
const DEATH_WORDS := ["die", "dies", "dying", "dead", "death", "deaths", "kill", "kills", "spark", "sparks", "chunk", "chunks", "ember", "embers",
	"blood", "bleed", "bleeding", "gore", "burst", "explosion", "explosions"]

var rows := {}   ## "Section/setting" -> its LabRow, of those shown

var _away := {}   # "Section/setting" -> its AwayRow
var _words := {}   # "Section/Group/setting" -> [what it is found by, its tab's words, its explanation] (made once: every key you type asks all)
var _by_explanation := false   # nothing goes by that name: these say it in their explanation

@onready var _list: VBoxContainer = %SearchList


## One setting it found.
class Hit:
	var section: String
	var group: String
	var info: Dictionary   # (its property info: LabSection.settings)
	var off := 0   # how far its name is from what you typed: 0 = exactly that

	func _init(its_section: String, its_group: String, its_info: Dictionary) -> void:
		section = its_section
		group = its_group
		info = its_info

	## Where to find it again (Lab.path_of).
	func path() -> String:
		return Lab.path_of(section, group)

	## How an enemy dies ("Hasp: kill sparks", "Hasp: sword kill")...
	func is_death() -> bool:
		return LabLayout.title_over(section, group) == LabLayout.DEATH

	## ...or a boss ("Boss kill confetti").
	func is_boss_death() -> bool:
		return section.begins_with("Boss kill")


## A changed setting of something that isn't in this place (another enemy's): its numbers, and "R" to put it back.
class AwayRow extends HBoxContainer:
	var _section: String
	var _setting: String
	var _said := Label.new()

	func _init(section: String, setting: String) -> void:
		_section = section
		_setting = setting
		var called := Label.new()
		called.theme_type_variation = &"LabNameIdle"
		called.custom_minimum_size.x = LabRow.NAME_WIDTH
		called.clip_text = true
		called.text = LabNames.of(section, setting)
		called.tooltip_text = "%s/%s" % [section, setting]
		called.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(called)
		_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(_said)
		var reset := Button.new()
		reset.text = "R"
		reset.flat = true
		reset.tooltip_text = "back to %s" % Lab.meant_is()
		reset.pressed.connect(func() -> void: Lab.reset_setting(_section, _setting))
		add_child(reset)
		refresh()

	func refresh() -> void:
		var numbers := Lab.saved_values(_section, _setting).map(func(value: Variant) -> String:
			return Lab.in_words(_section, _setting, value) if value != null else "not set")
		_said.text = "%s     %s %s" % [numbers[0], Lab.meant_is(), numbers[1]]


## Every setting that has all these words, the best match first and what sits together kept together.
func matches(query: String) -> Array[Hit]:
	var asked := _asked(query)
	_by_explanation = false
	var out: Array[Hit] = []
	if asked.is_empty():
		return out
	out = _having(asked, false)
	if out.is_empty():
		out = _having(asked, true)
		_by_explanation = not out.is_empty()
	return _best_first(out, asked)


# What you typed: for each word, every way the Lab may say it.
func _asked(query: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for word in query.to_lower().replace("_", " ").split(" ", false):
		out.append(PackedStringArray([word] + (CALLED.get(word, []) as Array)))
	return out


func _having(asked: Array[PackedStringArray], in_explanations: bool) -> Array[Hit]:
	var out: Array[Hit] = []
	for title: String in Lab.section_titles():
		var group := ""
		for info: Dictionary in Lab.find_section(title).props:
			if LabSection.is_heading(info):
				group = info["name"]
				continue
			var words := _words_of(title, group, info)
			var said := words[0]
			if in_explanations:
				if words[2] == "":
					words[2] = " " + Lab.knob_doc(title, info["name"]).to_lower()
				said += words[2]
			var its_own := false   # (at least one word is about the setting itself, not only about its tab)
			var all := true
			for ways in asked:
				if _says(said, ways):
					its_own = true
				elif not _says(words[1], ways):
					all = false
					break
			if all and its_own:
				out.append(Hit.new(title, group, info))
	return out


static func _says(text: String, ways: PackedStringArray) -> bool:
	for way in ways:
		if text.contains(way):
			return true
	return false


# What a setting is found by (see _words).
func _words_of(title: String, group: String, info: Dictionary) -> Array[String]:
	var setting: String = info["name"]
	var key := "%s/%s/%s" % [title, group, setting]
	if _words.has(key):
		return _words[key]
	var entry := "%s/%s" % [title, group]   # (a group shown apart from its section: found by where it is)
	var place := Lab.place_of(entry if LabLayout.is_group(entry) else title)
	var out := " ".join([title, place[1], group, LabLayout.group_name(title, group), setting.replace("_", " "), LabNames.of(title, setting)]).to_lower()
	out += " " + LabLayout.title_over(title, group).to_lower()
	if title.contains(": kill") or title.begins_with("Boss kill"):   # (what an enemy does when it dies, in any words)
		out += " enemy enemies die dies dying death deaths dead"
	if int(info["type"]) == TYPE_COLOR:   # ("color" finds every colour there is, whatever it's called)
		out += " color"
	if setting.contains("opacity") or setting.contains("_fade") or setting.begins_with("fade_") or setting == "trail_strength":
		out += " transparency"
	var all: Array[String] = [out, String(place[0]).to_lower() + (" enemy" if place[0] == "Enemies" else ""), ""]
	_words[key] = all
	return all


# The places in order of the best match in them, each with its settings in that order too.
func _best_first(found: Array[Hit], asked: Array[PackedStringArray]) -> Array[Hit]:
	var deaths_first := asked.any(func(ways: PackedStringArray) -> bool: return DEATH_WORDS.has(ways[0]))
	var places := {}   # place -> its Hits
	var best := {}   # place -> [not wanted first, how far off its best one is, its tab's turn, its own]
	var tabs := LabLayout.tab_names()
	for hit in found:
		hit.off = _how_far(LabNames.of(hit.section, hit.info["name"]).to_lower(), asked)
		var where := hit.path()
		if not places.has(where):
			places[where] = []
			var wanted := hit.is_death() if deaths_first else not (hit.is_death() or hit.is_boss_death())
			best[where] = [0 if wanted else 1, hit.off, tabs.find(where.get_slice("  ›  ", 0)), places.size()]
		best[where][1] = mini(best[where][1], hit.off)
		(places[where] as Array).append(hit)
	var order := places.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return best[a] < best[b])
	var out: Array[Hit] = []
	for where: String in order:
		var its: Array = places[where]
		for off: int in _in_order(its.map(func(hit: Hit) -> int: return hit.off)):
			out.append_array(its.filter(func(hit: Hit) -> bool: return hit.off == off))
	return out


# Each number once, the smallest first.
static func _in_order(numbers: Array) -> Array:
	var once := {}
	for n: int in numbers:
		once[n] = true
	var out := once.keys()
	out.sort()
	return out


# How far a name is from what you typed: first how many of your words it doesn't have (its place has them), then how many it has besides.
static func _how_far(shown: String, asked: Array[PackedStringArray]) -> int:
	var missing := asked.filter(func(ways: PackedStringArray) -> bool: return not _says(shown, ways)).size()
	var besides := Array(shown.split(" ", false)).filter(func(word: String) -> bool:
		return not asked.any(func(ways: PackedStringArray) -> bool: return _says(word, ways))).size()
	return missing * 100 + besides


func _empty() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	rows.clear()
	_away.clear()


## Shows every setting that isn't as MAIN has it, each with MAIN's number, under where it sits; then those of what isn't in this place.
func show_changed() -> void:
	_empty()
	var found: Array[Hit] = []
	var away := []
	var all := Lab.changed()
	for section: String in all:
		var its := Lab.find_section(section)
		for setting: String in all[section]:
			if its != null and its.has(setting):
				found.append(Hit.new(section, its.group_of(setting), its.info(setting)))
			else:
				away.append([section, setting])
	_add_heading(_list, &"LabCount", "everything is as %s has it" % Lab.meant_is() if all.is_empty() else
		"what isn't as %s has it. R puts one back, Reset ALL all of them" % Lab.meant_is())
	var tabs := LabLayout.tab_names()   # (in the order of the tabs, what sits together kept together)
	var turn := func(hit: Hit) -> Array: return [tabs.find(hit.path().get_slice("  ›  ", 0)), hit.path(), LabNames.of(hit.section, hit.info["name"])]
	found.sort_custom(func(a: Hit, b: Hit) -> bool: return turn.call(a) < turn.call(b))
	_add_rows(found, true)
	if not away.is_empty():
		_add_heading(_list, &"LabCount", "not in this place: here you can only put them back")
	var last := ""
	var places := {}   # [section, setting] -> where it sits
	for it: Array in away:
		places[it] = Lab.path_of(it[0], LabLayout.group_when_away(it[0], it[1]))
	away.sort_custom(func(a: Array, b: Array) -> bool: return places[a] < places[b])
	for it: Array in away:
		var where: String = places[it]
		if where != last:
			last = where
			_add_heading(_list, &"LabPlace", where.to_upper())
		var row := AwayRow.new(it[0], it[1])
		_list.add_child(row)
		_away["%s/%s" % it] = row


## A setting of something that isn't in this place has another number saved.
func refresh_away(section: String, setting: String) -> void:
	var row: AwayRow = _away.get("%s/%s" % [section, setting])
	if row != null:
		row.refresh()


## Shows what these words find (none: empties the list).
func show_results(query: String) -> void:
	_empty()
	if query.strip_edges() == "":
		return
	var found := matches(query)
	_add_heading(_list, &"LabCount", "nothing found" if found.is_empty() else "%d found%s%s" % [found.size(),
		"  -  none by that name, these say it in their explanation" if _by_explanation else "",
		"  -  click a place to see its settings" if found.size() > MOST_ROWS else ""])
	if found.size() > MOST_ROWS:
		_list_places(found)
		return
	_add_rows(found)


# A row for each, under where it sits.
func _add_rows(found: Array[Hit], with_mains := false) -> void:
	var last := ""
	for hit in found:
		var where := hit.path()
		if where != last:
			last = where
			_add_heading(_list, &"LabPlace", where.to_upper())
		var row := _add_row(_list, hit)
		if with_mains:
			row.show_meant()


# Too many to list at once: every place that has some, one line each ("ENEMIES > HASP > HOW IT DIES  (24)"), in the order they
# were found (matches: the best first); click one and its settings open under it.
func _list_places(found: Array[Hit]) -> void:
	var places := {}   # place -> the Hits there, in order
	for hit in found:
		var where := "  ›  ".join(hit.path().split("  ›  ").slice(0, 3))
		(places.get_or_add(where, []) as Array).append(hit)
	for where: String in places:
		var its: Array = places[where]
		var fold := LabFold.new("%s  (%d)" % [where.to_upper(), its.size()], &"LabGroup")
		fold.fill = _fill_place.bind(fold.box, its)
		fold.show_folded(true)
		fold.clicked.connect(func() -> void: fold.show_folded(not fold.is_folded()))
		_list.add_child(fold)


# The settings found in one place, under small headings (first those that have none).
func _fill_place(box: VBoxContainer, found: Array) -> void:
	var part_of := func(hit: Hit) -> String: return "  ›  ".join(hit.path().split("  ›  ").slice(3))
	var last := ""
	for hit: Hit in found.filter(func(h: Hit) -> bool: return part_of.call(h) == "") + found.filter(func(h: Hit) -> bool: return part_of.call(h) != ""):
		var part: String = part_of.call(hit)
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


func _add_row(into: Control, hit: Hit) -> LabRow:
	var row := LabRow.new(hit.section, hit.info)
	row.greys_out = true
	row.pointed_at.connect(pointed_at.emit)
	into.add_child(row)
	row.refresh()
	rows["%s/%s" % [row.section, row.setting]] = row
	return row
