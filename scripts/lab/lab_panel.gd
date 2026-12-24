class_name LabPanel
extends Control
## The Lab's window (F1), and the three things it writes over the game: the fps and speed corner, "on B" while you compare, the
## F3 slow-mo. The script of scenes/ui/lab_panel.tscn: its parts, their places, texts and colors are edited there, text sizes and
## row colors in its theme (resources/ui/compact_theme.tres). This fills in what comes from data: what there is to PLAY, the
## presets, the tabs with a row for every setting (where each sits: LabLayout), the search and what you changed.
##
## The Lab (autoload) makes it and holds all the numbers; this only shows them and passes on what you do. Rows are made as you unfold
## what they are in: a tab's titles the first time you open it, a title's rows the first time you unfold it. There are thousands: all of
## the Enemies tab at once stood still for 3 seconds.

const PRESETS_FOLD := ["Lab panel", "Presets"]   ## the presets fold, remembered like the groups
const OPEN_LIST_SIZE := Vector2i(480, 300)   ## the open PLAY list and that of the presets, at most (the screen is 648 high)
const SIDE_A := Color(0.4, 0.95, 1.0)   ## the "on A" / "on B" over the game
const SIDE_B := Color(1.0, 0.6, 0.25)
const CATEGORY := "tab:"   ## a category folds under "tab:Weapons/Pistol" in the folds file

var rows := {}   ## "Section/setting" -> its LabRow, of what was unfolded so far
var folds := {}   ## "Section/Group" (or "tab:Weapons/Pistol") -> its LabFold
var tab_entries := {}   ## tab -> what it shows, in order: section titles, and "Section/Group" for a group listed apart
var out_of_date := true   ## sections came or went: the tabs are made again when someone looks

var _categories := {}   # tab -> its Categories, in order
var _pages: Array[Page] = []   # per tab, in their order
var _headings := {}   # section -> its Headings, of what was unfolded so far
var _readouts := {}   # section -> the line over its settings (LabKnobs lab_readout)
var _values_changed := false   # with the Lab closed: the rows show it when it opens
var _tab_group := ButtonGroup.new()
var _stats_in := 0.0
var _counting := false   # the number on the Changed button is made again at the end of this frame
var _fade: Tween

@onready var search: LabSearch = %SearchView
@onready var tabs: TabContainer = %Tabs
@onready var _window: Control = %PanelRoot   # as big as the screen: clicks never reach the game while the Lab is open
@onready var _tab_buttons: HFlowContainer = %TabButtons   # every tab as a button, wrapping, so none hide in an overflow
@onready var _search_box: LineEdit = %Search
@onready var _changed_button: Button = %Changed   # shows what isn't as MAIN has it, in the search's place
@onready var _modes: OptionButton = %Modes
@onready var _undo: Button = %Undo
@onready var _reset_tab: Button = %ResetTab
@onready var _presets_head: Button = %PresetsHead
@onready var _presets_box: VBoxContainer = %PresetsBox
@onready var _preset_name: LineEdit = %PresetName
@onready var _presets: OptionButton = %Presets
@onready var _ab_button: Button = %AbButton
@onready var _ab_stop: Button = %AbStop
@onready var _status: Label = %Status   # (only while it says something)
@onready var _hint: Label = %KnobHint   # what the setting under the mouse does
@onready var _window_stats: Label = %PanelStats
@onready var corner_stats: Label = %Stats   ## the small numbers in the corner of the game
@onready var _ab_tag: Label = %AbTag
@onready var _slow_tag: Label = %SlowTag


# One tab: its categories are made the first time you open it.
class Page:
	var list: VBoxContainer
	var is_filled := false


# A category of a tab and what it shows (entries: as in tab_entries).
class Category:
	var title: String
	var entries: Array = []


# What goes under one title of a category, sorted out before any row is made.
class Block:
	var section: LabSection   # (of its first line; another one's settings may share the title)
	var fold_group: String   # what its fold is remembered by, with the section
	var over: String   # the title it folds under together with others ("" = none)
	var lines: Array[Line] = []


# One setting of a Block.
class Line:
	var section: String
	var info: Dictionary
	var small_title := ""   # one that begins with this setting ("" = none does)


# A small title or a fold, and the settings under it: it hides when none of them does anything now (its rows may not be made yet).
class Heading:
	var shown: Control
	var lines: Array[Line] = []
	var when_none := false   # the other way round: it shows then, and says why (a whole page behind one switch)


func _ready() -> void:
	_fill_play_list()
	(%Restart as Button).pressed.connect(Lab.restart_scene)
	(%Respawn as Button).pressed.connect(func() -> void:
		var you := Players.local()
		if you != null:
			you.respawn())
	_reset_tab.pressed.connect(func() -> void: Lab.reset_entries(shown_entries(), "Reset tab %s" % tabs.get_tab_title(tabs.current_tab)))
	_undo.pressed.connect(Lab.undo)
	(%ResetAll as Button).pressed.connect(Lab.reset_all)
	_presets_head.pressed.connect(func() -> void:
		Lab.set_folded(PRESETS_FOLD[0], PRESETS_FOLD[1], not Lab.is_folded(PRESETS_FOLD[0], PRESETS_FOLD[1])))
	(%SavePreset as Button).pressed.connect(func() -> void: Lab.save_preset(_preset_name.text))
	(%LoadPreset as Button).pressed.connect(func() -> void:
		if _presets.selected >= 0:
			var picked := _presets.get_item_text(_presets.selected)
			if _presets.get_item_metadata(_presets.selected) == true:
				Lab.load_backup(picked)
			else:
				Lab.load_preset(picked))
	_ab_button.pressed.connect(Lab.ab_swap)
	_ab_stop.pressed.connect(Lab.ab_stop)
	_search_box.text_changed.connect(_show_search)
	_changed_button.pressed.connect(func() -> void:
		_search_box.text = ""
		_show_search(""))
	search.pointed_at.connect(_explain)
	tabs.tab_changed.connect(_press_tab_button)
	tabs.tab_changed.connect(_on_tab_changed)
	show_fold(PRESETS_FOLD[0], PRESETS_FOLD[1])
	_presets.get_popup().max_size = OPEN_LIST_SIZE
	_presets.get_popup().add_theme_font_size_override("font_separator_size", _presets.get_popup().get_theme_font_size("font_size"))
	list_presets()
	show_ab()
	show_undo()
	show_open(false)


func _process(delta: float) -> void:
	_show_stats(delta)
	_slow_tag.visible = Fx.key_slowmo()
	if _slow_tag.visible:
		_slow_tag.text = "slow-mo %sx   ·   F3 to stop" % String.num(Fx.slowmo_key_speed, 2)


# ---------------------------------------------------------------- what the Lab tells it

func show_open(open: bool) -> void:
	_window.visible = open
	if not open:
		return
	make_tabs()
	refresh("Lab", "play_mode")   # (a door or the menu may have changed the place since)
	if _values_changed:
		refresh_all()
	else:
		list_changed()


## A line in the panel that fades after a moment.
func say(text: String) -> void:
	_status.text = text
	_status.visible = true
	_status.modulate.a = 1.0
	if _fade != null:   # (the last message's fade would hide this one early)
		_fade.kill()
	_fade = _status.create_tween()
	_fade.tween_interval(2.5)
	_fade.tween_property(_status, "modulate:a", 0.0, 0.5)
	_fade.tween_callback(_status.hide)


## Other things are here now (a new level, a fight): the tabs are made again, now if the Lab is open.
func sections_changed() -> void:
	out_of_date = true
	Lab.forget_behind()
	make_tabs()


## A setting has another value.
func refresh(section: String, setting: String) -> void:
	if section == "Lab" and setting == "play_mode":   # (on the main menu too, where the Lab's own section isn't here)
		_modes.select(_modes.get_item_index(Lab.effective_play_mode() if PlayAlone.place == null else GameFlow.mode))   # (a scene tried from the editor: where you are, not the saved pick)
	_count_changed()
	search.refresh_away(section, setting)
	var its := Lab.find_section(section)
	if its == null:   # (an enemy's tab whose last one is gone: the row goes when the tabs are made again)
		return
	for title: String in _readouts:   # (an enemy's attack speed changes what every one of its moves says)
		if title == section or (section.contains(": ") and title.get_slice(": ", 0) == section.get_slice(": ", 0)):
			_refresh_readout(title)
	var key := "%s/%s" % [section, setting]
	for row: LabRow in [rows.get(key), search.rows.get(key)]:
		if row != null:
			row.refresh()
	if its.is_switch(setting):
		_show_what_applies(its)
	for other: String in Lab.sections_behind(section, setting):
		if Lab.has_section(other):
			_show_what_applies(Lab.find_section(other))


## Any of them may have another value (a preset, the other A/B side, the host's numbers).
func refresh_all() -> void:
	_values_changed = not Lab.is_open   # (F2 in the middle of a fight: nobody sees the rows, they wait till the Lab opens)
	if _values_changed:
		return
	refresh("Lab", "play_mode")
	list_changed()
	var seen := {}
	for row: LabRow in rows.values() + search.rows.values():
		if Lab.find_section(row.section) != null:
			row.refresh()
			seen[row.section] = true
	for title: String in _readouts:
		_refresh_readout(title)
	seen.merge(_headings)   # (a title over rows not made yet hides too)
	for title: String in seen:
		if Lab.has_section(title):
			_show_what_applies(Lab.find_section(title))


## What isn't as MAIN has it: how many there are, on its button, and the list if you're looking at it. (Not when one row changes: that
## one stays in the list, to change again or put back.)
func list_changed() -> void:
	if not Lab.is_open:   # (nobody sees it: it's made as the Lab opens)
		return
	_count_changed()
	if _changed_button.button_pressed:
		_show_search("")


# (Once a frame: a drag of a slider changes a setting many times.)
func _count_changed() -> void:
	if _counting or not Lab.is_open:
		return
	_counting = true
	(func() -> void:
		_counting = false
		_changed_button.text = "Changed (%d)" % Lab.changed().values().reduce(func(n: int, its: Array) -> int: return n + its.size(), 0)).call_deferred()


func show_fold(section: String, group: String) -> void:
	var folded := Lab.is_folded(section, group)
	if [section, group] == PRESETS_FOLD:
		_presets_box.visible = not folded
		_presets_head.text = LabFold.title_text("PRESETS", folded)
	elif folds.has("%s/%s" % [section, group]):
		(folds["%s/%s" % [section, group]] as LabFold).show_folded(folded)


## Your presets, then the copies the Lab kept by itself.
func list_presets() -> void:
	var was_on := _presets.get_item_text(_presets.selected) if _presets.selected >= 0 else ""
	_presets.clear()
	for preset in Lab.preset_names():
		_presets.add_item(preset)
	var kept := Lab.backup_names()
	if not kept.is_empty():
		_presets.add_separator("backups the Lab made, newest first")
	for backup in kept:
		_presets.add_item(backup)
		_presets.set_item_metadata(_presets.item_count - 1, true)
	for i in _presets.item_count:
		if _presets.get_item_text(i) == was_on:
			_presets.select(i)


## What Undo takes back, on its button.
func show_undo() -> void:
	var said := Lab.undo_says()
	_undo.disabled = said == ""
	_undo.text = "Undo" if said == "" else "Undo: %s" % said.left(1).to_upper() + said.substr(1)


func show_ab() -> void:
	var side := Lab.ab_slot().to_upper()
	_ab_button.text = "start A/B compare  (F2)" if side == "" else "on %s   ·   F2: go to %s" % [side, "A" if side == "B" else "B"]
	_ab_stop.visible = side != ""
	_ab_tag.visible = side != ""
	_ab_tag.text = "on %s   ·   F2 swaps" % side
	_ab_tag.add_theme_color_override("font_color", SIDE_A if side == "A" else SIDE_B)


func _fill_play_list() -> void:
	for choice: Array in LabSection.choices({"hint_string": Modes.lab_hint()}):
		_modes.add_item(choice[0], choice[1])
	_modes.allow_reselect = true   # (on the main menu the one it shows can be picked too: you aren't there)
	_modes.item_selected.connect(func(i: int) -> void: GameFlow.pick(_modes.get_item_id(i)))
	var open_list := _modes.get_popup()
	open_list.max_size = OPEN_LIST_SIZE
	open_list.about_to_popup.connect(func() -> void:   # (the first opening scrolls before the list has its size: again once it has)
		for i in 2:   # (a click comes in before that frame's layout: one is too few)
			await get_tree().process_frame
		if _modes.selected >= 0:
			open_list.scroll_to_item(_modes.selected))


# ---------------------------------------------------------------- the tabs

## What the tab you see shows (Reset tab puts these back).
func shown_entries() -> Array:
	return tab_entries.get(tabs.get_tab_title(tabs.current_tab), []) if tabs.current_tab >= 0 else []


## Makes the tabs anew if what's here changed, but only when someone will see them: the Lab is open, or `all` (tests: every
## tab with all its rows, folded or not).
func make_tabs(all := false) -> void:
	if not (Lab.is_open or all):
		return
	if Lab.enemy_tabs.stale:   # (enemies came and went while it was closed)
		Lab.bind_fight()
	Lab.sweep_sections()
	if out_of_date:
		_make_empty_tabs()
	if all:
		for i in _pages.size():
			fill_whole_tab(i)


func _on_tab_changed(i: int) -> void:
	Lab.sweep_sections()
	if out_of_date:   # (things left with the Lab open, the game running on)
		make_tabs.call_deferred()   # (not now: that takes away the button you're pressing)
	else:
		_fill_tab(i)


# Every tab and its button, without their rows; the one you were on gets them now.
func _make_empty_tabs() -> void:
	out_of_date = false
	var was_on := tabs.get_tab_title(tabs.current_tab) if tabs.current_tab >= 0 else ""   # (by name: the tabs may come in another order)
	_pages.clear()   # (first: taking a tab away moves to another, and that must not fill it with what's gone: an enemy that left)
	for old in _tab_buttons.get_children() + tabs.get_children():
		old.get_parent().remove_child(old)
		old.queue_free()
	rows.clear()
	folds.clear()
	_headings.clear()
	_readouts.clear()
	var order := _lay_out()
	for i in order.size():
		var scroll := ScrollContainer.new()
		scroll.name = order[i]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var page := Page.new()
		page.list = VBoxContainer.new()
		page.list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(page.list)
		tabs.add_child(scroll)
		_pages.append(page)
		var button := Button.new()
		button.text = order[i]
		button.toggle_mode = true
		button.button_group = _tab_group
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: tabs.current_tab = i)
		_tab_buttons.add_child(button)
	if order.has(was_on):
		tabs.current_tab = order.find(was_on)
	_press_tab_button(tabs.current_tab)
	_fill_tab(tabs.current_tab)
	if search.visible:
		_show_search(_search_box.text)   # (the results too, on what's here now)
	_count_changed()


# Sorts everything that's here into its tab and category (LabLayout). Returns the tabs in order: the listed ones, then any a
# level's own things name.
func _lay_out() -> Array[String]:
	tab_entries.clear()
	_categories.clear()
	var entries: Array[String] = []
	for entry: String in LabLayout.places():   # (the layout's own order first)
		if Lab.find_section(LabLayout.section_of(entry)) != null:
			entries.append(entry)
	for title: String in Lab.section_titles():
		if not LabLayout.places().has(title):
			entries.append(title)
	var by_place := {}   # [tab, category's title] -> that Category
	for entry in entries:
		if Lab.find_section(LabLayout.section_of(entry)).settings_at(entry).is_empty():
			continue
		var place := Lab.place_of(entry)
		if not by_place.has(place):
			var category := Category.new()
			category.title = place[1]
			by_place[place] = category
			(_categories.get_or_add(place[0], []) as Array).append(category)
		(by_place[place] as Category).entries.append(entry)
	if _categories.has("Enemies"):
		_categories["Enemies"] = _enemies_first(_categories["Enemies"])
	for tab: String in _categories:
		tab_entries[tab] = []
		for category: Category in _categories[tab]:
			(tab_entries[tab] as Array).append_array(category.entries)
	var out: Array[String] = LabLayout.tab_names().filter(func(tab: String) -> bool: return _categories.has(tab))
	for tab: String in _categories:
		if not out.has(tab):
			out.append(tab)
	return out


# The Enemies tab: what goes for all of them, then the ones that are here, then the rest. In each that is here its numbers and
# moves come first, then how it dies.
func _enemies_first(categories: Array) -> Array:
	var is_here := func(entry: String) -> bool: return Lab.find_section(LabLayout.section_of(entry)).of_fight
	var here: Array = categories.filter(func(category: Category) -> bool: return category.entries.any(is_here))
	if here.is_empty():
		return categories
	for category: Category in here:
		category.entries = category.entries.filter(is_here) + category.entries.filter(func(entry: String) -> bool: return not is_here.call(entry))
	var rest: Array = categories.filter(func(category: Category) -> bool: return not here.has(category))
	return rest.slice(0, 1) + here + rest.slice(1)


## A tab with every row it has, folded or not (tests).
func fill_whole_tab(i: int) -> void:
	_fill_tab(i)
	for fold: LabFold in _pages[i].list.get_children():
		fold.fill_whole()


# Puts a tab's categories in, once.
func _fill_tab(i: int) -> void:
	if i < 0 or i >= _pages.size() or _pages[i].is_filled:
		return
	_pages[i].is_filled = true
	var tab := tabs.get_tab_title(i)
	for category: Category in _categories.get(tab, []):
		_add_fold(_pages[i].list, CATEGORY + tab, category.title, category.title.to_upper(), &"LabCategory", _fill_category.bind(category))


# What's under a category's title: its groups, each folding too (its settings straight under the title when there's only one group).
func _fill_category(box: VBoxContainer, category: Category) -> void:
	var blocks := {}   # title -> its Block
	for entry: String in category.entries:
		var its := Lab.find_section(LabLayout.section_of(entry))
		if not LabLayout.is_group(entry) and not Lab.is_nested(its.title):   # (a group shown apart from its section: just its settings)
			_add_readout(box, its)
		var shown := its.settings_at(entry)
		var things: int = shown.map(func(setting: String) -> int: return its.owners(setting).size()).max()
		if things > 1:
			_add_label(box, &"", "(applies to all %d)" % things)
		_sort_into_blocks(blocks, its, shown, category)
	var under := {}   # a title over several -> {title: Block}
	var all: Array[Line] = []
	for title: String in blocks:
		var block: Block = blocks[title]
		all.append_array(block.lines)
		if block.over != "":
			(under.get_or_add(block.over, {}) as Dictionary)[title] = block
		elif blocks.size() > 1:
			_add_block(box, title, block)
		else:
			_fill_block(box, block)
	for over: String in under:   # (last: an enemy's numbers and moves, then how it dies)
		_add_title_over(box, category.title, over, under[over])
	var why := _add_label(box, &"LabReadout", "")
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_heading("", why, all).when_none = true
	for entry: String in category.entries:
		_show_what_applies(Lab.find_section(LabLayout.section_of(entry)))


# A title and what folds under it.
func _add_block(box: VBoxContainer, title: String, block: Block) -> void:
	_add_heading(block.section.title, _add_fold(box, block.section.title, block.fold_group, title, &"LabGroup", _fill_block.bind(block)), block.lines)


# A title over several (its: title -> Block), each folding under it.
func _add_title_over(box: VBoxContainer, category: String, over: String, its: Dictionary) -> void:
	var lines: Array[Line] = []
	var sections := {}
	for block: Block in its.values():
		lines.append_array(block.lines)
		for line in block.lines:
			sections[line.section] = true
	var fill := func(inside: VBoxContainer) -> void:
		for title: String in its:
			_add_block(inside, title, its[title])
		for section: String in sections:
			_show_what_applies(Lab.find_section(section))
	_add_heading("", _add_fold(box, category, over, over, &"LabGroup", fill), lines)


# Under which title, and which small one in it, each of these settings of a section goes.
func _sort_into_blocks(blocks: Dictionary, its: LabSection, shown: Array[String], category: Category) -> void:
	var nested := Lab.is_nested(its.title)
	var group := ""
	var last_small := ""
	for info: Dictionary in its.props:
		if LabSection.is_heading(info):
			group = info["name"]
			continue
		if not shown.has(String(info["name"])):
			continue
		var full := LabLayout.group_name(its.title, group)
		var title := full.get_slice(" > ", 0)
		var small := full.get_slice(" > ", 1) if full.contains(" > ") else ""
		if LabLayout.stands_apart(its.title, group):
			small = ""
			title = full
		elif nested:
			small = full
			title = Lab.short_name(its.title) if its.title != category.title else "General"
		elif title == "":
			title = its.title if category.entries.size() > 1 and its.title != category.title else "General"
		if not blocks.has(title):
			var block := Block.new()
			block.section = its
			block.over = LabLayout.title_over(its.title, group)
			block.fold_group = group if group != "" and (not nested or LabLayout.stands_apart(its.title, group)) else "General"
			blocks[title] = block
		var line := Line.new()
		line.section = its.title
		line.info = info
		line.small_title = small if small != last_small else ""
		last_small = small
		(blocks[title] as Block).lines.append(line)


# A group's rows, under small titles.
func _fill_block(box: VBoxContainer, block: Block) -> void:
	var its := block.section
	if Lab.is_nested(its.title):   # (inside its own fold: an enemy has one for every move)
		_add_readout(box, its)
	var over: Array[Line] = []   # the lines of the small title the next row is under
	var sections := {}
	for line in block.lines:
		if line.small_title != "":
			over = []
			_add_heading(its.title, _add_label(box, &"LabHeading", line.small_title), over)
		over.append(line)
		sections[line.section] = true
		var row := LabRow.new(line.section, line.info)
		row.pointed_at.connect(_explain)
		box.add_child(row)
		row.refresh()
		rows["%s/%s" % [row.section, row.setting]] = row
	for section: String in sections:
		_show_what_applies(Lab.find_section(section))


# A title over these lines (more of its section's may come): it hides when none of them does anything.
func _add_heading(section: String, shown: Control, lines: Array[Line]) -> Heading:
	var heading := Heading.new()
	heading.shown = shown
	heading.lines = lines
	var sections := {} if section == "" else {section: true}
	for line in lines:
		sections[line.section] = true
	for its: String in sections:
		(_headings.get_or_add(its, []) as Array).append(heading)
	return heading


# `fill` puts what's in it into its box, the first time it's unfolded.
func _add_fold(into: Control, section: String, group: String, title: String, look: StringName, fill: Callable) -> LabFold:
	var fold := LabFold.new(title, look, 12)
	fold.fill = func() -> void:
		Lab.sweep_sections()
		if out_of_date:   # (things left with the Lab open: its settings may be gone)
			make_tabs.call_deferred()   # (not now: that takes away the title you're pressing)
		else:
			fill.call(fold.box)
	fold.clicked.connect(func() -> void: Lab.set_folded(section, group, not Lab.is_folded(section, group)))
	into.add_child(fold)
	folds["%s/%s" % [section, group]] = fold
	show_fold(section, group)
	return fold


func _add_label(into: Control, look: StringName, text: String) -> Label:
	var line := Label.new()
	line.theme_type_variation = look
	line.text = text
	into.add_child(line)
	return line


# The line some sections show over their settings (a gun: how fast it takes out a player).
func _add_readout(into: VBoxContainer, its: LabSection) -> void:
	var says := its.readout()
	if not _readouts.has(its.title) and says != "":   # (nothing to say: a move with no blow)
		_readouts[its.title] = _add_label(into, &"LabReadout", says)
		(_readouts[its.title] as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _refresh_readout(title: String) -> void:
	if is_instance_valid(_readouts[title]) and Lab.find_section(title) != null:
		(_readouts[title] as Label).text = Lab.find_section(title).readout()


# A section's rows whose switches make them do something, not the others, nor a title with nothing left under it.
func _show_what_applies(its: LabSection) -> void:
	for setting: String in its.needs():
		var key := "%s/%s" % [its.title, setting]
		if rows.has(key):
			(rows[key] as LabRow).visible = Lab.needs_met(its.title, setting)
		if search.rows.has(key):   # (there it stays, grey)
			(search.rows[key] as LabRow).refresh()
	for heading: Heading in _headings.get(its.title, []):
		var works := heading.lines.any(func(line: Line) -> bool: return Lab.needs_met(line.section, line.info["name"]))
		heading.shown.visible = works != heading.when_none
		if heading.when_none and not works:
			(heading.shown as Label).text = "nothing here does anything now: it needs %s" % Lab.needs_text(heading.lines[0].section, heading.lines[0].info["name"])


func _press_tab_button(i: int) -> void:
	if i >= 0 and i < _tab_buttons.get_child_count():
		(_tab_buttons.get_child(i) as Button).button_pressed = true   # (the group lets go of the last one)


func _explain(row: LabRow) -> void:
	var does := Lab.knob_doc(row.section, row.setting)
	_hint.text = "%s  ·  %s" % [LabNames.of(row.section, row.setting), does if does != "" else "(no description yet)"]
	if not Lab.needs_met(row.section, row.setting):
		_hint.text += "  ·  (does nothing now, and its place hides it: it needs %s)" % Lab.needs_text(row.section, row.setting)


# ---------------------------------------------------------------- the search

## As if you typed it in the search box.
func search_for(query: String) -> void:
	_search_box.text = query
	_show_search(query)


# What you typed finds this; nothing typed: what you changed, with its button on, else the tabs.
func _show_search(query: String) -> void:
	Lab.sweep_sections()
	if query.strip_edges() != "":
		_changed_button.set_pressed_no_signal(false)
	if _changed_button.button_pressed:
		search.show_changed()
	else:
		search.show_results(query)
	search.visible = query.strip_edges() != "" or _changed_button.button_pressed
	tabs.visible = not search.visible
	_reset_tab.disabled = search.visible   # (you don't see the tab it would reset)
	_tab_buttons.visible = not search.visible


# ---------------------------------------------------------------- the numbers in the corner

func _show_stats(delta: float) -> void:
	corner_stats.visible = _corner_wanted()
	if not (corner_stats.visible or Lab.is_open):
		return
	_stats_in -= delta   # (4 times a second is plenty to read: less text layout)
	if _stats_in > 0.0:
		return
	_stats_in = 0.25
	var text := "%d fps   %.1f ms   %d nodes   %d draws" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	var you := Players.local()
	if you != null:
		var doing := PackedStringArray()
		for what: Array in [["sprinting", you.sprinting], ["sliding", you.sliding], ["crouching", you.crouching],
				["wallrunning", you.wallrun.active()], ["dashing", you.is_dashing()], ["air", not you.is_on_floor()]]:
			if what[1]:
				doing.append(what[0])
		text += "\nspeed %.1f   dash %.1f   time x%.2f\n%s" % [you.velocity.length(), you.dash.charges, Engine.time_scale, " ".join(doing)]
	corner_stats.text = text
	_window_stats.text = text


# It's for fights: hidden while any menu (the Lab, pause, settings, codex, the main menu) is up, so it never draws over one.
func _corner_wanted() -> bool:
	return Lab.show_stats and not (Lab.is_open or Pause.is_open or Codex.is_open or get_tree().get_first_node_in_group("main_menu") != null)
