extends CanvasLayer
## Autoload "Lab": the in-game Dev Lab. F1 opens a tuning window with every
## exported setting of the player, camera, weapon, targets, effects and engine.
##
## Tabs are generated from each object's exported properties, so any new
## @export (float / int / bool / Color) shows up automatically - no lab code needed.
##
## Shared with Claude: only CHANGED values are written to res://lab/active.json
## (human-readable JSON, { "Section": { "property": value } }). The game re-reads
## that file twice a second, so editing it by hand or from a tool hot-applies live.
## Presets live in res://lab/presets/*.json.
## Run with  -- --lab-defaults  to ignore saved tuning (the tests do this).

## Paths: res://lab in the editor; an exported game can't write into its own folder (and
## must not pick up the dev's tweaks baked into it), so there they move to user://lab.
var ACTIVE_PATH := "res://lab/active.json"
var PRESET_DIR := "res://lab/presets"
var FOLDS_PATH := "res://lab/folds.json"   ## which Lab groups you folded (per machine)
var AB_PATH := "res://lab/ab.json"         ## the two A/B slots (per machine)
const PANEL_WIDTH := 480.0
const EngineSettings := preload("res://scripts/lab/engine_settings.gd")
const DebugViz := preload("res://scripts/lab/debug_viz.gd")
const ConsoleCommands := preload("res://scripts/lab/console_commands.gd")
const NavPathScript := preload("res://scripts/game/nav_path.gd")
const ModesScript := preload("res://scripts/game/modes.gd")
const SUPPORTED := [TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_COLOR]
## An export group with this name holds one placed piece's own settings (a cabinet's game and
## colour, a door's mode): set in the editor per piece, never a Lab knob (one knob would set every piece).
const PLACED_GROUP := "Placed"

@export_group("Game")
@export var play_mode := 1:   ## what you play: VERTIGO, a fight or the practice arena (changing it restarts)
	set(v):
		play_mode = v
		if scene_mode >= 0 and v != scene_mode:
			_restart_scene.call_deferred()

@export_group("All doors")
@export var doors_unlocked := false:   ## every boss door is open (they all are now; this also opens any door later marked gated)
	set(v):
		doors_unlocked = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export var doors_on_touch := false   ## doors open as soon as you touch them (off: walk up and press E)

@export var door_beacons := true:   ## a beam of light in each boss door's colour rises into the sky above it in VERTIGO, so you can spot the doors from anywhere; grey = still locked (off: find them by looking around)
	set(v):
		door_beacons = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export_range(0.05, 1.0, 0.05) var door_beacon_strength := 0.1:   ## how strongly the door beams show: low = a faint hint you notice when you look for it, high = bold coloured pillars
	set(v):
		door_beacon_strength = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export var door_windows := true:   ## each door is a window into the world behind it: you see that place's sky through it, calm once its boss is beaten (off: a plain glowing pane in the door's colour)
	set(v):
		door_windows = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export_group("All enemies")
@export var pathfinding := true:   ## enemies that walk (the Fight Kit's) and the leprechauns go around walls to reach their goal, on the level's walking map; off = straight at it. Attacks still fly straight
	set(v):
		pathfinding = v
		NavPathScript.enabled = v

@export_range(0.0, 3.0, 0.05) var enemy_damage := 1.0:   ## how hard the new enemies and bosses (the fight kit) hit you, all at once: 2 = twice as hard, 0.5 = half (each hit's own number stays in its file)
	set(v):
		enemy_damage = v
		Fighter.damage_scale = v

@export_range(0.0, 3.0, 0.05) var enemy_moved_by_hits := 1.0:   ## how far hits that push, lift or pull (each hit's own push/lift/pull) move the new enemies and bosses, all at once: 2 = twice as far, 0 = they never move from hits
	set(v):
		enemy_moved_by_hits = v
		Fighter.moved_scale = v

@export_range(1.0, 60.0, 0.5) var enemy_shove_fade := 14.0:   ## how fast a shoved enemy stops sliding, in metres per second lost each second: more = a short skid, less = it slides a long way
	set(v):
		enemy_shove_fade = v
		Fighter.shove_fade = v

@export_range(0.5, 20.0, 0.1) var enemy_too_heavy := 3.0:   ## an enemy this heavy or heavier (its file's weight times its size) isn't moved by hits at all, and a pull doesn't bring it (a whip pulls you instead). Lower = more enemies stand firm
	set(v):
		enemy_too_heavy = v
		Fighter.too_heavy = v

@export_range(0, 20) var enemy_attackers := 3:   ## how many enemies may attack you at once (each normal one counts 1; a big one can count more, a boss 0): the rest keep back and wait their turn. More = a crowd that swarms you; less = one at a time, easy to read
	set(v):
		enemy_attackers = v
		Fighters.attack_tickets = v

@export_range(0.0, 2.0, 0.05) var enemy_hitstop_gap := 0.35:   ## after an enemy's hit freezes the game on you for a moment, no other enemy's hit does for this many seconds. More = a crowd hitting you doesn't keep stalling the game; 0 = every hit freezes it
	set(v):
		enemy_hitstop_gap = v
		FighterFeel.you_stop_gap = v

@export_range(0.0, 60.0, 0.5) var enemy_pack_range := 12.0:   ## when an enemy notices you, the idle ones within this many metres come too (its pack). More = whole groups wake at once; 0 = each one notices you on its own
	set(v):
		enemy_pack_range = v
		Fighters.pack_range = v

@export_range(0.25, 3.0, 0.05) var enemy_shot_speed := 1.0:   ## how fast the new enemies' and bosses' projectiles fly, all at once: 2 = twice as fast (harder to react to), 0.5 = half (easy to read and slip past); each shot's own speed stays in its file
	set(v):
		enemy_shot_speed = v
		KitShot.speed_scale = v

@export_range(20, 1000, 10) var enemy_shot_cap := 500:   ## the most enemy projectiles in the air at once (more are simply not fired): lower = lighter on slow PCs, but big patterns come out thinner
	set(v):
		enemy_shot_cap = v
		KitShot.max_alive = v

@export_group("Surfaces")
@export var surface_rules := true:   ## surfaces keep their rules (no hook, no wall-run: docs/level_pieces.md); off = you can hook and wall-run on every surface, to compare (their marks stay)
	set(v):
		surface_rules = v
		Surface.rules_on = v

@export_group("Lab panel")
@export var show_stats := false         ## shows the small fps / speed readout in the top-right corner during play
@export var pause_when_open := true   ## the game pauses while the Lab is open
@export var fold_by_default := true:   ## Lab groups, end-screen sections and the key hints start folded (whatever you open stays open)
	set(v):
		fold_by_default = v
		if _tabs != null:
			_tabs_dirty = true
			_ensure_tabs.call_deferred()

var is_open := false
## Mode the current scene was started in (set by the Run); -1 = not started yet.
var scene_mode := -1

var _use_files := true
var _player: Player
var _engine_settings: RefCounted
## Debug Draw 3D overlays ("Debug" tab, `viz` console command).
var viz: DebugViz   ## (the preloaded script above is its type)
var _console_open := false
## name -> { "objects": Array, "props": Array[Dictionary] (property infos, groups included) }
var _sections := {}
var _section_order: Array[String] = []
var _section_tab := {}                ## section -> its tab, for sections a system adds (abilities, enemy kinds)
var _fight_sections: Array[String] = []   ## sections a system marked as changing the fight (abilities, items)
## object instance id -> { prop: original value }  (per object: targets differ from each other)
var _orig := {}
## section -> { prop: value }  - the tuning that differs from the scene defaults
var _overrides := {}
## section -> { prop: value }: numbers the host holds while you're online in their game (NetTuning).
## They win over your own tuning, are never saved, and go when you leave (release_held).
var _held := {}
## section -> Label: a line some sections show over their knobs, worked out from them (lab_readout)
var _readouts := {}
## "section/prop" -> { "set_ui": Callable, "label": Label }
var _rows := {}
var _save_in := -1.0
var _poll_in := 0.5
var _last_file_text := ""
var _syncing_ui := false
var _folded := {}          ## "Section/Group" -> folded? (only what you changed; the rest follows fold_by_default)
var _fold_boxes := {}      ## "Section/Group" -> the box holding its rows
var _fold_headers := {}    ## "Section/Group" -> its header button
const PRESETS_FOLD := ["Lab panel", "Presets"]   ## the presets fold, remembered like the groups
var _presets_head: Button
var _presets_box: VBoxContainer
# The panel is built lazily: thousands of rows cost ~1 s, and every arena load re-binds.
# A load only marks the tabs stale; opening the Lab builds them, each tab's rows on first view.
var _tabs_dirty := true
var _tab_fill: Array = []  ## per tab: [its list, its sections, filled yet?]

var _panel_root: Control
var _stats_label: Label
var _panel_stats: Label
var _tabs: TabContainer
var _tab_buttons: HFlowContainer   ## every tab as a button, wrapping, so none hide in an overflow
var _tab_group := ButtonGroup.new()
var _preset_name: LineEdit
var _preset_list: OptionButton
var _mode_list: OptionButton
var _status: Label
var _search: LineEdit
var _search_view: ScrollContainer   ## replaces the tabs while you search
var _search_list: VBoxContainer
var _search_rows := {}              ## like _rows, for the rows in the search results
var _ab := {"on": "", "a": {}, "b": {}}   ## A/B compare: which slot you're on ("" = off) and each slot's tuning
var _ab_button: Button
var _ab_stop: Button
var _ab_tag: Label
var _slow_tag: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	condition_tuning = ConditionTuning.new()
	condition_tuning.name = "ConditionTuning"
	add_child(condition_tuning)
	_use_files = not OS.get_cmdline_user_args().has("--lab-defaults")
	if OS.has_feature("template"):
		for p: String in ["ACTIVE_PATH", "PRESET_DIR", "FOLDS_PATH", "AB_PATH"]:
			set(p, String(get(p)).replace("res://lab", "user://lab"))
		_drop_dev_helpers.call_deferred()
	_build_ui()
	Fighters.events.joined.connect(_on_fighter_joined)
	Fighters.events.left.connect(_on_fighter_left)
	viz = DebugViz.new()
	viz.name = "DebugViz"
	add_child(viz)
	var cmds := ConsoleCommands.new()
	cmds.name = "ConsoleCommands"
	add_child(cmds)
	if _use_files:
		_overrides = _moved(_read_json(ACTIVE_PATH))
		_last_file_text = _read_text(ACTIVE_PATH)
		var fd: Variant = _read_json(FOLDS_PATH).get("folds", {})
		if fd is Dictionary:
			for k: Variant in fd:
				var fk := String(k)
				for old: String in MOVED_SECTIONS:   # (a renamed section keeps its folds)
					if fk.begins_with(old + "/"):
						fk = MOVED_SECTIONS[old] + fk.substr(old.length())
				_folded[fk] = bool(fd[k])
			_show_presets_fold()   # (the panel was built before your folds were read)
		var ab := _read_json(AB_PATH)
		if ab.get("on", "") in ["a", "b"] and ab.get("a") is Dictionary and ab.get("b") is Dictionary:
			ab["a"] = _moved(ab["a"])
			ab["b"] = _moved(ab["b"])
			_ab = ab
	_sync_ab_ui()
	_refresh_presets()
	_set_open(false)
	_bind_globals.call_deferred()   # (once every autoload has started)


## Before any level (the main menu): the always-there parts' knobs, with your tuning and your
## Settings on them (the sky, sound, music, controller, window). A level with a player binds
## them again with everything else (_bind_scene).
func _bind_globals() -> void:
	if is_instance_valid(_player):
		return
	_sections.clear()
	_section_order.clear()
	if _engine_settings == null:
		_engine_settings = EngineSettings.new()
	for s: Array in [["Controller", Pad], ["FX", Fx], ["Kill moment", Fx.kill_moment], ["Transition", Transition], ["Look", Look],
			["Sky", Skies], ["Engine", _engine_settings], ["Sound", Sfx], ["Music", Music], ["Talking", Talk], ["Telemetry", Telemetry], ["Online", Net]]:
		_add_section(s[0], [s[1]])
	_apply_all()
	_tabs_dirty = true


## The exported game has no editor to talk to: take out the godot_ai editor bridge (it
## would hook every log line and input event for nothing). Its own exit cleanup unhooks it.
func _drop_dev_helpers() -> void:
	var h := get_node_or_null("/root/_mcp_game_helper")
	if h != null:
		h.queue_free()



## The PLAY list is built from Modes (the one list of ways to play), not typed out here.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "play_mode":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ModesScript.lab_hint()

# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	# (Re)bind whenever a scene with a player appears (start, reload, scene change).
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player != null:
			_bind_scene()
			_unstick_pause()

	_update_stats()
	_slow_tag.visible = Fx.key_slowmo()
	if _slow_tag.visible:
		_slow_tag.text = "slow-mo %sx   ·   F3 to stop" % String.num(Fx.slowmo_key_speed, 2)

	if _save_in > 0.0:
		_save_in -= delta
		if _save_in <= 0.0:
			_write_active()

	if _use_files:
		_poll_in -= delta
		if _poll_in <= 0.0:
			_poll_in = 0.5
			_poll_active_file()


func _input(event: InputEvent) -> void:
	var toggle: bool = event.is_action_pressed("lab_toggle") if InputMap.has_action("lab_toggle") \
		else (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F1)
	if toggle:
		_set_open(not is_open)
		get_viewport().set_input_as_handled()
	# F2 flips a running A/B; it only starts one from inside the Lab (no surprise A/B mid-game).
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F2 \
			and (ab_slot() != "" or is_open):
		ab_swap()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	is_open = open
	if open:
		_ensure_tabs()
		_warn_stale()
	_panel_root.visible = open
	_stats_label.visible = show_stats and not open
	if pause_when_open or not open:
		Net.set_paused(open and pause_when_open)
	_sync_mouse()


## Free the mouse while the lab or the console is open, capture it again after.
func _sync_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (is_open or _console_open) else Input.MOUSE_MODE_CAPTURED


func set_console_open(open: bool) -> void:
	_console_open = open
	_sync_mouse()


# ---------------------------------------------------------------- sections

func _bind_scene() -> void:
	_sections.clear()
	_section_order.clear()
	if _engine_settings == null:
		_engine_settings = EngineSettings.new()

	var p := _player
	_add_section("Player", [p])
	if p.abilities != null:   # every move with its own script: its own section (the dash, the slam...)
		for a: Ability in p.abilities.all():
			_add_section(a.lab_section, [a], a.lab_tab, true)
	_add_section("Your state", [p.state])   # (what weapons read about you; its box shows it live)
	_add_section("Camera", [p.camera])
	var gun: Gun = p.gun
	if gun != null:
		var loadout := false
		for i in Weapons.count():   # every gun: its own stats section (its WeaponDef says where), then the loadout
			var d := Weapons.def(i)
			if gun.works(d) and gun.stats_of(i) != null:
				_add_section(d.lab_section, [gun.lab_target(d)], d.lab_tab, true)
				if not loadout:   # (after the first gun, whichever slot it's in)
					_add_section("Loadout", [gun])
					loadout = true
		_add_section("Switching", [p.arsenal])   # (the holder: how long a switch takes; docs/weapons.md "The holder")
		_add_section("Carrying", [p.loadout])   # (what you carry and how you switch: docs/weapons.md "Carrying")
		_add_section("Ammo", [p.ammo])   # (beyond the magazine: own reserve, shared pool, pickups)
		_add_section("Gun motion", [gun.view])
		_add_section("Landing marker", [p.landing])   # (where a shot that drops will land: the fire bow, bombs)
	for d in Weapons.LIST:   # every other weapon: its handler's knobs (the sword: the Sword's), where its WeaponDef says
		var h := p.handler_of(d)
		if h != null and h != gun:
			_add_section(d.lab_section, [h.lab_target(d)], d.lab_tab, true)
	_add_section("Test launcher", [p.launcher])   # (your projectiles, before any weapon fires them)
	_add_section("Melee", [p.melee])
	_add_section("Grapple", [p.grapple])
	_add_section("Healing", [p.healing])
	_add_section("Style meter", [p.style])
	_add_section("Rip it out", [p.rip])
	_add_section("Using things", [p.interactor])
	if p.items != null:   # every item: its own section (the heal flask...)
		for it: Item in p.items.all():
			_add_section(it.lab_section, [it], it.lab_tab, true)
	_add_section("Controller", [Pad])
	var targets := get_tree().get_nodes_in_group("targets")
	_add_section("Targets", targets)
	var healths: Array = []
	for t in targets:
		var h: Node = t.get_node_or_null("HealthComponent")
		if h != null:
			healths.append(h)
	_add_section("Target Health", healths)
	_add_section("Reading you", [p.threat])
	_add_section("Updrafts", get_tree().get_nodes_in_group("updrafts"))
	_add_section("Hazards", get_tree().get_nodes_in_group(Hazard.GROUP))
	_add_section("Liquids", get_tree().get_nodes_in_group("liquids"))
	_add_section("Movers", get_tree().get_nodes_in_group("movers"))
	_add_section("Jump pads", get_tree().get_nodes_in_group("jump_pads"))
	_add_section("Checkpoints", get_tree().get_nodes_in_group("checkpoints"))
	_add_section("Music zones", get_tree().get_nodes_in_group("music_zones"))
	_add_section("Sky zones", get_tree().get_nodes_in_group("sky_zones"))
	_add_section("NPCs", get_tree().get_nodes_in_group("npcs"))
	_add_section("Talking", [Talk])
	_add_section("Doors", get_tree().get_nodes_in_group("portals"))
	_add_section("Leprechauns", get_tree().get_nodes_in_group("leprechaun_park"))
	_add_section("Arcade", get_tree().get_nodes_in_group("arcade_cabinets"))
	_kit_sections()
	_add_section("Run", get_tree().get_nodes_in_group("run"))
	_add_section("HUD", get_tree().get_nodes_in_group("hud"))
	_add_section("Fight UI", get_tree().get_nodes_in_group("fight_ui"))
	_add_section("Style meter UI", get_tree().get_nodes_in_group("style_ui"))
	_add_section("FX", [Fx])
	_add_section("Conditions", [condition_tuning], "Conditions")   # (docs/conditions.md: the shared numbers, then each condition and reaction file)
	for d in ConditionBook.main().conditions:
		if d != null:
			_add_section("Condition: " + d.label(), [d], "Conditions")
	for r in ConditionBook.main().reactions:
		if r != null:
			_add_section("Reaction: " + r.label(), [r], "Conditions")
	_add_section("Kill moment", [Fx.kill_moment])
	_add_section("Transition", [Transition])
	_add_section("Look", [Look])
	_add_section("Sky", [Skies])
	_add_section("Engine", [_engine_settings])
	_add_section("Sound", [Sfx])
	_add_section("Music", [Music])
	_add_section("Telemetry", [Telemetry])
	_add_section("Online", [Net])
	_add_section("Debug", [viz])
	_add_section("Lab", [self])

	_apply_all()
	_tabs_dirty = true
	_ensure_tabs()   # only builds if the Lab is open (a load with it closed costs nothing)


var _kit_names: Array[String] = []   ## the kit fight's sections now (bind_fight rebuilds them)
var _kit_titles := {}   ## FighterDef -> its tab title (the kit tabs as built: a new one of a kind joins them)

## The kit fight in the Lab, built from its files and scenes, so a new fighter, move, phase,
## reflex, body part or arena piece shows up by itself. Each fighter (by its FighterDef) gets a
## tab of its own, named after it:
##   NAME              the fighter: corpse time, size
##   NAME: stats       its FighterDef: health, senses, moving, rests
##   NAME: feel / posture / reflexes / movement   its parts of those kinds
##   NAME: move ID, NAME: move ID hit N            each move (MoveDef) and each of its hits (HitDef)
##   NAME: phase N     each phase after the first (PhaseDef)
##   NAME: reflex N    each reflex (ReflexDef)
##   NAME: part NODE   each body part, by its node name (each keeps its own numbers)
## and the arena an "Arena" tab: "Arena" (FightArena) and "Arena: NODE" for each arena piece.
## All are fight changes (a run with one changed sets no best time). Resources (defs) are tuned
## where they're loaded, so a retry's fresh fighter has the Lab's numbers too.
## A pattern's projectile (and what it splits into, and the patterns fired with it): one tab per
## projectile file, "NAME: shot LABEL", each shared by every pattern that fires it.
func _kit_shots(v: VolleyDef, t: String, seen: Dictionary, depth := 0) -> void:
	if v == null or depth > 3:
		return
	for more: Variant in v.also:
		if more is VolleyDef:
			_kit_shots(more, t, seen, depth + 1)
	var s := v.shot
	if s == null or seen.has(s):
		return
	seen[s] = true
	_kit_add("%s: shot %s" % [t, s.title()], [s], t)
	if s.split != null:
		_kit_add("%s: shot %s split" % [t, s.title()], [s.split], t)
		_kit_shots(s.split, t, seen, depth + 1)


func _kit_sections() -> void:
	_kit_names.clear()
	_kit_titles.clear()
	var arenas: Array = get_tree().get_nodes_in_group("fight_arenas").filter(func(a: Node) -> bool: return not a.is_queued_for_deletion())
	var by_def := {}   # FighterDef -> its fighters
	var pieces := {}   # piece node name -> pieces
	for a: FightArena in arenas:
		for f in a.all_fighters():
			if f.def != null and not f.is_queued_for_deletion():
				if not by_def.has(f.def):
					by_def[f.def] = []
				by_def[f.def].append(f)
		for n in a.find_children("*", "ArenaPiece", true, false):
			if not pieces.has(n.name):
				pieces[n.name] = []
			pieces[n.name].append(n)
	# Kit enemies outside any arena (placed in a level, sent by the console): their tabs too.
	for f: Fighter in Fighters.all():
		var fi := f as Fighter
		if fi == null or fi.def == null or fi.is_queued_for_deletion() or fi.health == null or fi.health.is_dead:
			continue
		if not by_def.has(fi.def):
			by_def[fi.def] = []
		if not (by_def[fi.def] as Array).has(fi):
			by_def[fi.def].append(fi)
	var titles := {}   # (two different kinds with the same title: each gets its own tabs, by its file)
	for def: FighterDef in by_def:
		titles[def.title] = int(titles.get(def.title, 0)) + 1
	var nth := 0
	for def: FighterDef in by_def:
		var fs: Array = by_def[def]
		nth += 1
		var t: String = def.title
		if int(titles[t]) > 1:
			var file := def.resource_path.get_file().get_basename()
			t = "%s (%s)" % [t, file if file != "" else str(nth)]
		_kit_titles[def] = t
		_kit_add(t, fs, t)
		_kit_add(t + ": stats", [def], t)
		for kind: Array in [["feel", "feel"], ["posture", "posture"], ["reflexes", "reflexes"], ["movement", "_mover"]]:
			_kit_add("%s: %s" % [t, kind[0]], fs.map(func(f: Fighter) -> Variant: return f.get(kind[1])), t)
		var shots_seen := {}   # (a shot used by many patterns: one tab)
		var moves: Array[MoveDef] = []
		for m in def.moves:
			if m != null and not moves.has(m):
				moves.append(m)
		for ph in def.phases:
			if ph != null:
				for m in ph.add_moves:
					if m != null and not moves.has(m):
						moves.append(m)
		for m in moves:
			_kit_add("%s: move %s" % [t, m.id], [m], t)
			for i in m.hits.size():
				_kit_add("%s: move %s hit %d" % [t, m.id, i + 1], [m.hits[i]], t)
			for i in m.volleys.size():
				if m.volleys[i] != null:
					_kit_add("%s: move %s volley %d" % [t, m.id, i + 1], [m.volleys[i]], t)
					_kit_shots(m.volleys[i], t, shots_seen)
		for i in def.phases.size():
			_kit_add("%s: phase %d" % [t, i + 2], [def.phases[i]], t)
		var rx: Reflexes = fs[0].reflexes
		if rx != null:
			for i in rx.reflexes.size():
				_kit_add("%s: reflex %d" % [t, i + 1], [rx.reflexes[i]], t)
		var parts := {}
		for f: Fighter in fs:
			for p in f.parts:
				if not parts.has(p.name):
					parts[p.name] = []
				parts[p.name].append(p)
		for pname in parts:
			_kit_add("%s: part %s" % [t, pname], parts[pname], t)
	_kit_add("Arena", arenas, "Arena")
	for pname in pieces:
		_kit_add("Arena: %s" % pname, pieces[pname], "Arena")


func _kit_add(section: String, objects: Array, tab: String) -> void:
	_add_section(section, objects, tab, true)
	if _sections.has(section) and not _kit_names.has(section):
		_kit_names.append(section)


## A kit enemy came (Fighters): one of a kind that already has its tabs just joins them (its
## numbers put on it); a new kind rebuilds the kit tabs once this frame.
func _on_fighter_joined(f: Fighter) -> void:
	if not is_instance_valid(_player) or f.def == null:
		return
	var t: Variant = _kit_titles.get(f.def)
	if t == null or not _kit_join(String(t), f):
		fighters_changed()


## A kit enemy went: it leaves its tabs; the last of its kind takes them away.
func _on_fighter_left(f: Fighter) -> void:
	if not is_instance_valid(_player) or not _kit_titles.has(f.def):
		return
	var empty := false
	for sec: Array in _kit_objects_of(String(_kit_titles[f.def]), f):
		if _sections.has(sec[0]):
			var objs: Array = _sections[sec[0]]["objects"]
			objs.erase(sec[1])
			empty = empty or objs.is_empty()
	if empty:
		fighters_changed()


## [section, object] for each of `f`'s own parts in its kind's tabs (itself, its feel, posture,
## reflexes, mover, body parts).
func _kit_objects_of(t: String, f: Fighter) -> Array:
	var out := [[t, f]]
	for kind: Array in [["feel", "feel"], ["posture", "posture"], ["reflexes", "reflexes"], ["movement", "_mover"]]:
		var o: Variant = f.get(kind[1])
		if o != null:
			out.append(["%s: %s" % [t, kind[0]], o])
	for p in f.parts:
		out.append(["%s: part %s" % [t, p.name], p])
	return out


## Puts `f` into its kind's tabs and gives it their numbers. False when a tab it needs isn't
## there (a part the others don't have): the tabs get rebuilt instead.
func _kit_join(t: String, f: Fighter) -> bool:
	var secs := _kit_objects_of(t, f)
	for sec: Array in secs:
		if not _sections.has(sec[0]):
			return false
	for sec: Array in secs:
		var objs: Array = _sections[sec[0]]["objects"]
		_remember(sec[1], _sections[sec[0]]["props"])
		if not objs.has(sec[1]):
			objs.append(sec[1])
		_apply_section(sec[0])
	return true


## Rebuilds the kit tabs once this frame.
func fighters_changed() -> void:
	if not _fighters_pending:
		_fighters_pending = true
		(func() -> void:
			_fighters_pending = false
			bind_fight()).call_deferred()


var _fighters_pending := false
var condition_tuning: ConditionTuning   ## the Conditions tab's shared numbers (Conditions' statics)


## A kit fight was built (or built again by a retry) after the scene was bound: its parts get
## their sections now, with the Lab's numbers on them.
var kit_rebuilds := 0   ## how many times the kit tabs were rebuilt (tests: a new one of a kind mustn't rebuild them)


func bind_fight() -> void:
	if not is_instance_valid(_player):   # (not bound yet: _bind_scene picks the fight up)
		return
	for s: String in _kit_names:
		_sections.erase(s)
		while _section_order.has(s):
			_section_order.erase(s)
	for id: int in _orig.keys():   # (the fighters and parts of a fight that's gone)
		if not is_instance_id_valid(id):
			_orig.erase(id)
	kit_rebuilds += 1
	_kit_sections()
	for s: String in _kit_names:
		_apply_section(s)
	_tabs_dirty = true


## An enemy sent in after the scene was bound: it joins the section its stand-in is in,
## so live changes reach it too (it already copied the stand-in's numbers).
func adopt(template: Object, obj: Object) -> void:
	for section: String in _section_order:
		var objs: Array = (_sections[section]["objects"] as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o))
		if objs.has(template):
			objs.append(obj)
			_orig[obj.get_instance_id()] = _orig[template.get_instance_id()]
		_sections[section]["objects"] = objs


## `tab`: the Lab tab it sits in (empty: TAB_OF, else a tab of its own). `fight`: changing it
## changes the fight itself (a run with it changed sets no best time).
func _add_section(section: String, objects: Array, tab := "", fight := false) -> void:
	var objs := objects.filter(func(o: Variant) -> bool: return o != null and is_instance_valid(o))
	if objs.is_empty():
		return
	if tab != "":
		_section_tab[section] = tab
	if fight and not _fight_sections.has(section):
		_fight_sections.append(section)
	# Godot lists a derived script's properties before its base script's; flip the script
	# blocks so shared settings (e.g. every boss's Body / Rhythm / Stun) come first.
	var cur: Array = []
	var blocks: Array = [cur]
	var script_blocks: Array = []
	var placed := false   # inside a "Placed" group: that one piece's own settings, not tuning
	for info: Dictionary in (objs[0] as Object).get_property_list():
		var usage: int = info["usage"]
		if usage & PROPERTY_USAGE_CATEGORY:   # a class/script boundary ends any engine group (e.g. "Editor Description")
			placed = false
			cur = [{"name": "", "usage": PROPERTY_USAGE_CATEGORY}]
			if String(info.get("hint_string", "")).ends_with(".gd"):
				script_blocks.push_front(cur)
			else:
				blocks.append(cur)
			continue
		if usage & PROPERTY_USAGE_GROUP:
			placed = info["name"] == PLACED_GROUP
			if not placed:
				cur.append(info)
		elif placed:
			continue
		elif usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR and SUPPORTED.has(info["type"]):
			cur.append(info)
	var props: Array[Dictionary] = []
	for block: Array in blocks + script_blocks:
		for info: Dictionary in block:
			props.append(info)
	# Drop group headers with nothing under them (engine groups like "Process", "Transform").
	var cleaned: Array[Dictionary] = []
	for i in props.size():
		var is_group: bool = props[i]["usage"] & PROPERTY_USAGE_GROUP
		var next_is_prop: bool = i + 1 < props.size() and not (props[i + 1]["usage"] & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_CATEGORY))
		if props[i]["usage"] & PROPERTY_USAGE_CATEGORY:
			continue
		if not is_group or next_is_prop:
			cleaned.append(props[i])
	props = cleaned
	for o: Object in objs:
		_remember(o, props)
	_sections[section] = {"objects": objs, "props": props}
	_section_order.append(section)


## Keeps `o`'s own values of these knobs the first time it's seen (null in the Lab = back to them;
## the Lab itself survives reloads).
func _remember(o: Object, props: Array) -> void:
	if _orig.has(o.get_instance_id()):
		return
	var vals := {}
	for info: Dictionary in props:
		if not (info["usage"] & PROPERTY_USAGE_GROUP):
			vals[info["name"]] = o.get(info["name"])
	_orig[o.get_instance_id()] = vals


func _prop_info(section: String, prop: String) -> Dictionary:
	if not _sections.has(section):
		return {}
	for info: Dictionary in _sections[section]["props"]:
		if info["name"] == prop and not (info["usage"] & PROPERTY_USAGE_GROUP):
			return info
	return {}


## Set one property on every object in a section (null value = back to each object's original).
func _apply(section: String, prop: String, value: Variant) -> void:
	if _held.has(section) and (_held[section] as Dictionary).has(prop):   # (online: the host's number)
		value = _held[section][prop]
	for o: Variant in _sections[section]["objects"]:   # untyped: an enemy in it may be gone
		if not is_instance_valid(o):
			continue
		var v: Variant = value
		if v == null:
			v = _orig[o.get_instance_id()].get(prop)
		v = Settings.on_top(section, prop, v)   # (a player setting on this knob goes on top: SettingDef)
		o.set(prop, v)


## Scene defaults + current overrides, for every known property.
func _apply_all() -> void:
	for section: String in _section_order:
		_apply_section(section)


## Every knob of one section on the game: its Lab value, or the original.
func _apply_section(section: String) -> void:
	var ov: Dictionary = _overrides.get(section, {})
	for info: Dictionary in _sections[section]["props"]:
		if info["usage"] & PROPERTY_USAGE_GROUP:
			continue
		var prop: String = info["name"]
		_apply(section, prop, _from_json(ov[prop], info["type"]) if ov.has(prop) else null)


## The knob's value as the Lab has it (a player setting on it is not counted: the game gets
## the two together, the Lab shows and saves its own).
func current_value(section: String, prop: String) -> Variant:
	if Settings.works_on(section, prop):
		return lab_value(section, prop)
	var objs: Array = _sections[section]["objects"]
	return (objs[0] as Object).get(prop)


## The Lab's own value for a knob: online, the host's; else your tuning; else the default.
## Null if the knob isn't known yet (its section not bound) and you haven't tuned it.
func lab_value(section: String, prop: String) -> Variant:
	if _held.has(section) and (_held[section] as Dictionary).has(prop):
		return _held[section][prop]
	var info := _prop_info(section, prop)
	var ov: Dictionary = _overrides.get(section, {})
	if ov.has(prop):
		return _from_json(ov[prop], info["type"]) if not info.is_empty() else ov[prop]
	return default_value(section, prop) if not info.is_empty() else null


## Set a knob again as the Lab has it (a player setting on it changed: Settings).
func reapply(section: String, prop: String) -> void:
	var info := _prop_info(section, prop)
	if info.is_empty():
		return
	var ov: Dictionary = _overrides.get(section, {})
	_apply(section, prop, _from_json(ov[prop], info["type"]) if ov.has(prop) else null)


func default_value(section: String, prop: String) -> Variant:
	var objs: Array = _sections[section]["objects"]
	return _orig[(objs[0] as Object).get_instance_id()].get(prop)


## Public: change a setting from code (tests, tools). Same path as the UI.
func set_value(section: String, prop: String, value: Variant) -> void:
	var info := _prop_info(section, prop)
	if info.is_empty():
		push_warning("Lab: unknown setting %s/%s" % [section, prop])
		return
	_apply(section, prop, value)
	if _not_saved(section, prop):   # (a switch that's only for now: the next start has it as it was)
		_refresh_row(section, prop)
		return
	var ov: Dictionary = _overrides.get(section, {})
	if value == null or _same(value, default_value(section, prop)):
		ov.erase(prop)
	else:
		ov[prop] = _to_json(value)
	if ov.is_empty():
		_overrides.erase(section)
	else:
		_overrides[section] = ov
	_refresh_row(section, prop)
	_save_in = 0.3




## A knob its object keeps for this session only (its lab_not_saved() lists it): changing it is
## never written to active.json, so the game always starts with it as its script has it.
func _not_saved(section: String, prop: String) -> bool:
	var objs: Array = (_sections.get(section, {}) as Dictionary).get("objects", [])
	for o: Object in objs:
		if is_instance_valid(o) and o.has_method("lab_not_saved") and (o.call("lab_not_saved") as PackedStringArray).has(prop):
			return true
	return false

## Online in someone else's game: their numbers ({ "Section/knob": value }) win over yours
## until release_held(). Knobs that aren't yours (or don't exist here) are skipped.
func hold(values: Dictionary) -> void:
	var had := _held
	_held = {}
	for key: String in values:
		var section := key.get_slice("/", 0)
		var prop := key.get_slice("/", 1)
		if _is_players(section) and not _prop_info(section, prop).is_empty():
			(_held.get_or_add(section, {}) as Dictionary)[prop] = values[key]
	for section: String in had:   # (a knob the host no longer sends: back to yours)
		for prop: String in had[section]:
			if _sections.has(section) and not (_held.get(section, {}) as Dictionary).has(prop):
				_apply(section, prop, _from_json(_overrides[section][prop], _prop_info(section, prop)["type"]) if (_overrides.get(section, {}) as Dictionary).has(prop) else null)
	for section: String in _held:
		for prop: String in _held[section]:
			_apply(section, prop, null)
	_refresh_all_rows()


## Back to your own numbers (you left their game).
func release_held() -> void:
	if _held.is_empty():
		return
	_held = {}
	_apply_all()
	_refresh_all_rows()


func held(section: String, prop: String) -> bool:
	return (_held.get(section, {}) as Dictionary).has(prop)


## Your numbers (the player's own sections: you, your guns, sword, punches, moves, items)
## for these knob names: { "Section/knob": value }.
func player_values(knobs: Array) -> Dictionary:
	var out := {}
	for section: String in _section_order:
		if not _is_players(section):
			continue
		for info: Dictionary in _sections[section]["props"]:
			if not (info["usage"] & PROPERTY_USAGE_GROUP) and knobs.has(String(info["name"])):
				out["%s/%s" % [section, info["name"]]] = current_value(section, String(info["name"]))
	return out


## A section of the player's own (you, a gun's stats, the sword, a move, an item).
func _is_players(section: String) -> bool:
	if not _sections.has(section) or _player == null:
		return false
	var objs: Array = _sections[section]["objects"]
	if objs.size() != 1 or not is_instance_valid(objs[0]):
		return false
	var o: Object = objs[0]
	return o is WeaponStats or o == _player or (o is Node and _player.is_ancestor_of(o as Node))

func reset_section(section: String) -> void:
	if not _sections.has(section):   # (not in this scene: its knobs can't be set, so drop its changes directly)
		if _overrides.erase(section):
			_save_in = 0.3
		return
	for prop: String in (_overrides.get(section, {}) as Dictionary).keys():
		set_value(section, prop, null)


func reset_all() -> void:
	for section: String in _overrides.keys():
		reset_section(section)


# ---------------------------------------------------------------- json

func _to_json(v: Variant) -> Variant:
	if v is Color:
		return "#" + (v as Color).to_html(true)
	return v


func _from_json(v: Variant, type: int) -> Variant:
	match type:
		TYPE_INT:
			return int(v)
		TYPE_FLOAT:
			return float(v)
		TYPE_BOOL:
			return bool(v)
		TYPE_COLOR:
			return Color.html(str(v)) if Color.html_is_valid(str(v)) else Color.WHITE
	return v


func _same(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return is_equal_approx(float(a), float(b))
	if a is Color and b is Color:
		return (a as Color).is_equal_approx(b)
	return a == b


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _read_json(path: String) -> Dictionary:
	var text := _read_text(path)
	if text.strip_edges().is_empty():
		return {}
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		return data
	push_warning("Lab: could not parse %s" % path)
	return {}


func _write_json(path: String, data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var text := JSON.stringify(data, "  ", true) + "\n"
	if not SafeFile.write_text(path, text):
		return ""
	return text


func _write_active() -> void:
	if _use_files:
		var text := _write_json(ACTIVE_PATH, _overrides)
		# A failed write must not look like an outside edit (the poll would reload the old file).
		_last_file_text = text if text != "" else _read_text(ACTIVE_PATH)


func _poll_active_file() -> void:
	var text := _read_text(ACTIVE_PATH)
	if text == _last_file_text:
		return
	_last_file_text = text
	var data: Variant = JSON.parse_string(text) if not text.strip_edges().is_empty() else {}
	if not data is Dictionary:
		_flash_status("active.json has a JSON error - ignored")
		return
	_overrides = _moved(data)   # (old knob names in it: renamed, as at startup)
	if is_instance_valid(_player):
		_apply_all()
		_refresh_all_rows()
	_flash_status("Reloaded tuning from active.json")


# ---------------------------------------------------------------- stale tuning

var _all_names := {}        ## every property name the project's scripts declare (built once, on demand)
var _stale_warned := false


## Saved values whose setting doesn't exist anymore (renamed or removed): "Section/prop".
## A value for something that isn't in this scene (another boss's knob) is fine: only a
## name that no script in the project has counts. Stale values stay in the file (nothing
## is lost) until drop_stale(). `overrides`: a preset's data (default: the live tuning).
func stale_keys(overrides: Variant = null) -> Array:
	var data: Dictionary = overrides if overrides is Dictionary else _overrides
	var out := []
	for section: String in data:
		if not data[section] is Dictionary:
			continue
		for prop: String in data[section]:
			if _prop_info(section, prop).is_empty() and not _project_names().has(prop):
				out.append("%s/%s" % [section, prop])
	return out


## Forget the stale values (console: stale_drop). Returns how many went.
func drop_stale() -> int:
	var gone := stale_keys()
	for key: String in gone:
		var parts := key.split("/")
		(_overrides[parts[0]] as Dictionary).erase(parts[1])
		if (_overrides[parts[0]] as Dictionary).is_empty():
			_overrides.erase(parts[0])
	if not gone.is_empty():
		_write_active()
	_stale_warned = false
	return gone.size()


## Once a session, when the Lab opens: say so if saved tuning points at nothing.
func _warn_stale() -> void:
	if _stale_warned or not is_instance_valid(_player):   # (main menu: nothing bound to check against)
		return
	_stale_warned = true
	var st := stale_keys()
	if not st.is_empty():
		_flash_status("%d saved value(s) match no setting anymore (renamed?): %s  -  console: stale_drop" % [st.size(), ", ".join(st.slice(0, 4))])


func _project_names() -> Dictionary:
	if _all_names.is_empty():
		_scan_names("res://scripts")
	return _all_names


func _scan_names(dir_path: String) -> void:
	for d: String in DirAccess.get_directories_at(dir_path):
		_scan_names(dir_path.path_join(d))
	for f: String in DirAccess.get_files_at(dir_path):
		# Exported games list scripts as .gdc / .gd.remap: load them by their .gd name.
		var file := f.trim_suffix(".remap")
		if file.ends_with(".gdc"):
			file = file.trim_suffix(".gdc") + ".gd"
		if not file.ends_with(".gd"):
			continue
		var s := load(dir_path.path_join(file)) as Script
		if s == null:
			continue
		for p: Dictionary in s.get_script_property_list():
			_all_names[String(p["name"])] = true


# ---------------------------------------------------------------- presets

func _refresh_presets() -> void:
	_preset_list.clear()
	var dir := DirAccess.open(PRESET_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".json"):
			_preset_list.add_item(f.get_basename())


func _save_preset() -> void:
	save_preset(_preset_name.text)


func _load_preset() -> void:
	if _preset_list.selected >= 0:
		load_preset(_preset_list.get_item_text(_preset_list.selected))


## Knobs that moved (section/name) -> where they are now. Saved tuning and presets made
## before the move still load: the old key becomes the new one.
## Sections renamed: old name -> new (saved tuning under the old name moves over).
const MOVED_SECTIONS := {"Weapon": "Assault rifle"}

const MOVED := {
	"Loadout/swap_time": "Switching/swap_time",   # (2026-12-13: switching is the holder's, the Arsenal)
	"Controller/assist_rifle": "Assault rifle/aim_assist",   # (2026-12-11: each gun's aim assist is in its stats)
	"Controller/assist_shotgun": "Shotgun/aim_assist",
	"Controller/assist_rail": "Rail/aim_assist",
	"Controller/assist_sniper": "Sniper/aim_assist",
	"Player/heals": "Heal flask/charges_max",
	"Player/heal_amount": "Heal flask/amount",
	"Player/heal_time": "Heal flask/use_time",
	"Player/heal_move_mult": "Heal flask/use_move_mult",
	"Player/hit_cancels_heal": "Heal flask/hit_cancels",
	"Loadout/shotgun_enabled": "Shotgun/in_loadout",
	"Loadout/rail_enabled": "Rail/in_loadout",
	"Player/dash_speed": "Dash/dash_speed",
	"Player/dash_time": "Dash/dash_time",
	"Player/dash_exit_speed": "Dash/dash_exit_speed",
	"Player/dash_charges_max": "Dash/dash_charges_max",
	"Player/dash_recharge": "Dash/dash_recharge",
	"Player/perfect_dodge": "Dash/perfect_dodge",
	"Player/perfect_dodge_window": "Dash/perfect_dodge_window",
	"Player/perfect_dodge_slowmo": "Dash/perfect_dodge_slowmo",
	"Player/perfect_dodge_time": "Dash/perfect_dodge_time",
	"Player/perfect_dodge_refund": "Dash/perfect_dodge_refund",
	"Player/souls_dash_charges": "Dash/souls_dash_charges",
	"Player/souls_dash_recharge": "Dash/souls_dash_recharge",
	"Player/dash_iframes": "Dash/dash_iframes",
	"Player/slam_enabled": "Slam/slam_enabled",
	"Player/slam_min_height": "Slam/slam_min_height",
	"Player/slam_speed": "Slam/slam_speed",
	"Player/slam_keep_horizontal": "Slam/slam_keep_horizontal",
	"Player/slam_radius": "Slam/slam_radius",
	"Player/slam_damage": "Slam/slam_damage",
	"Player/slam_slide_ratio": "Slam/slam_slide_ratio",
	"Player/slam_slide_max": "Slam/slam_slide_max",
	"Player/mantle_enabled": "Mantle/mantle_enabled",
	"Player/mantle_reach": "Mantle/mantle_reach",
	"Player/mantle_min_height": "Mantle/mantle_min_height",
	"Player/mantle_time": "Mantle/mantle_time",
	"Player/mantle_exit_speed": "Mantle/mantle_exit_speed",
	"Player/mantle_feel": "Mantle/mantle_feel",
	"Player/mantle_nod_deg": "Mantle/mantle_nod_deg",
	"Player/mantle_roll_deg": "Mantle/mantle_roll_deg",
	"Player/wallrun_min_speed": "Wall-run/wallrun_min_speed",
	"Player/wallrun_max_time": "Wall-run/wallrun_max_time",
	"Player/wallrun_gravity_scale": "Wall-run/wallrun_gravity_scale",
	"Player/wall_kick": "Wall-run/wall_kick",
	"Player/wall_jump_up": "Wall-run/wall_jump_up",
	"Player/saved_air_jump": "Air jump/saved_air_jump",
	"Player/double_jump": "Double jump/double_jump",
	"Player/double_jump_velocity": "Double jump/double_jump_velocity",
	"Player/double_jump_steer": "Double jump/double_jump_steer",
	"Player/slide_min_speed": "Slide/slide_min_speed",
	"Player/slide_boost": "Slide/slide_boost",
	"Player/slide_boost_cooldown": "Slide/slide_boost_cooldown",
	"Player/slide_friction": "Slide/slide_friction",
	"Player/slide_steer": "Slide/slide_steer",
	"Player/slope_accel": "Slide/slope_accel",
	"Player/slide_end_speed": "Slide/slide_end_speed",
	"Player/slide_jump_bonus": "Slide/slide_jump_bonus",
	"Player/crouch_enabled": "Slide/crouch_enabled",
	"Player/crouch_speed": "Slide/crouch_speed",
}


static func _moved(ov: Dictionary) -> Dictionary:
	for old: String in MOVED_SECTIONS:   # (a whole section renamed: its tuning comes along)
		var was: Variant = ov.get(old)
		if was is Dictionary:
			if not ov.get(MOVED_SECTIONS[old]) is Dictionary:
				ov[MOVED_SECTIONS[old]] = {}
			for k: Variant in was:
				if not (ov[MOVED_SECTIONS[old]] as Dictionary).has(k):
					ov[MOVED_SECTIONS[old]][k] = was[k]
			ov.erase(old)
	for old: String in MOVED:
		var o := old.split("/")
		var n := String(MOVED[old]).split("/")
		var sec: Variant = ov.get(o[0])
		if sec is Dictionary and (sec as Dictionary).has(o[1]):
			if not ov.get(n[0]) is Dictionary:
				ov[n[0]] = {}
			ov[n[0]][n[1]] = sec[o[1]]
			(sec as Dictionary).erase(o[1])
			if (sec as Dictionary).is_empty():
				ov.erase(o[0])
	return ov


## Public (console, tools). Returns false if the name is empty.
func save_preset(preset_name: String) -> bool:
	var preset := preset_name.strip_edges().validate_filename()
	if preset.is_empty():
		_flash_status("Type a preset name first")
		return false
	_write_json("%s/%s.json" % [PRESET_DIR, preset], _overrides)
	_refresh_presets()
	_flash_status("Saved preset '%s'" % preset)
	return true


## Public. Returns false if the preset doesn't exist.
func load_preset(preset_name: String) -> bool:
	var path := "%s/%s.json" % [PRESET_DIR, preset_name.strip_edges()]
	if not FileAccess.file_exists(path):
		return false
	_overrides = _moved(_read_json(path))
	_apply_all()
	_refresh_all_rows()
	_write_active()
	_flash_status("Loaded preset '%s'" % preset_name)
	return true


func preset_names() -> PackedStringArray:
	var names := PackedStringArray()
	for i in _preset_list.item_count:
		names.append(_preset_list.get_item_text(i))
	return names


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	_stats_label = Label.new()
	_stats_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_stats_label.offset_left = -330.0
	_stats_label.offset_right = -16.0
	_stats_label.offset_top = 12.0
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_label.add_theme_font_size_override("font_size", 13)
	_stats_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	add_child(_stats_label)

	# Full-screen catcher so clicks never reach the game while the lab is open.
	_panel_root = Control.new()
	_panel_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_root.theme = UiStyle.compact_theme()
	add_child(_panel_root)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -PANEL_WIDTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # if anything ever needs more room, the panel widens leftward, never off the screen
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.11, 0.94)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	_panel_root.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var title := Label.new()
	var head := HBoxContainer.new()
	v.add_child(head)
	title.text = "LAB"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UiStyle.INK)
	title.add_theme_constant_override("outline_size", 6)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_hint := UiStyle.line("F1 / Esc to close", 12)
	head.add_child(close_hint)

	_panel_stats = Label.new()
	_panel_stats.add_theme_font_size_override("font_size", 12)
	_panel_stats.add_theme_color_override("font_color", Color(0.75, 0.75, 0.85))
	v.add_child(_panel_stats)

	var row0 := HBoxContainer.new()
	v.add_child(row0)
	var play := Label.new()
	play.text = "PLAY"
	play.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	row0.add_child(play)
	_mode_list = OptionButton.new()
	_mode_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fit_list(_mode_list)
	for pair: Array in _enum_pairs(_own_prop("play_mode")):
		_mode_list.add_item(pair[0], pair[1])
	_mode_list.item_selected.connect(func(i: int) -> void:
		if not _syncing_ui:
			set_value("Lab", "play_mode", _mode_list.get_item_id(i)))
	row0.add_child(_mode_list)
	row0.add_child(_button("Restart", _restart_scene))

	var row1 := HBoxContainer.new()
	v.add_child(row1)
	row1.add_child(_button("Respawn", func() -> void:
		if is_instance_valid(_player):
			(_player as Player).respawn()))
	var push := Control.new()   # the resets sit apart on the right, away from Respawn
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(push)
	row1.add_child(_button("Reset tab", func() -> void:
		for s: String in current_tab_sections():
			reset_entry(s)))
	row1.add_child(_button("Reset ALL", reset_all))

	# Presets fold away (two rows the knobs get back); the A/B row stays out.
	_presets_head = Button.new()
	_presets_head.flat = true
	_presets_head.focus_mode = Control.FOCUS_NONE
	_presets_head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_presets_head.add_theme_font_size_override("font_size", 13)
	for st: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		_presets_head.add_theme_color_override(st, Color(1.0, 0.55, 0.3))
	_presets_head.add_theme_color_override("font_hover_color", Color(1.0, 0.75, 0.5))
	_presets_head.tooltip_text = "save the whole tuning under a name, or load one back"
	_presets_head.pressed.connect(func() -> void:
		set_folded(PRESETS_FOLD[0], PRESETS_FOLD[1], not is_folded(PRESETS_FOLD[0], PRESETS_FOLD[1]))
		_show_presets_fold())
	v.add_child(_presets_head)
	_presets_box = VBoxContainer.new()
	v.add_child(_presets_box)

	var row2 := HBoxContainer.new()
	_presets_box.add_child(row2)
	_preset_name = LineEdit.new()
	_preset_name.placeholder_text = "preset name"
	_preset_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_preset_name)
	row2.add_child(_button("Save preset", _save_preset))

	var row3 := HBoxContainer.new()
	_presets_box.add_child(row3)
	_preset_list = OptionButton.new()
	_preset_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fit_list(_preset_list)
	row3.add_child(_preset_list)
	row3.add_child(_button("Load preset", _load_preset))

	var row4 := HBoxContainer.new()
	v.add_child(row4)
	_ab_button = _button("", ab_swap)
	_ab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ab_button.tooltip_text = "compare two tunings: A keeps what you have now, B starts as a copy.\nchange things on B, then F2 flips between them (also mid-fight)."
	row4.add_child(_ab_button)
	_ab_stop = _button("stop, keep this", ab_stop)
	row4.add_child(_ab_stop)

	_ab_tag = Label.new()   # on the game screen, under the stats
	_ab_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_ab_tag.offset_left = -300.0
	_ab_tag.offset_right = -16.0
	_ab_tag.offset_top = 84.0
	_ab_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ab_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ab_tag.add_theme_font_size_override("font_size", 17)
	_ab_tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_ab_tag.add_theme_constant_override("shadow_offset_x", 2)
	_ab_tag.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_ab_tag)
	_slow_tag = _ab_tag.duplicate() as Label   # F3 slow-mo, under the A/B tag
	_slow_tag.offset_top = 106.0
	_slow_tag.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_slow_tag.visible = false
	add_child(_slow_tag)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	_status.visible = false   # only while it says something (an empty line still took a row)
	v.add_child(_status)
	_show_presets_fold()

	_search = LineEdit.new()
	_search.placeholder_text = "search all settings   (e.g. jump, hook, gravity)"
	_search.clear_button_enabled = true
	_search.text_changed.connect(_show_search)
	v.add_child(_search)

	_tab_buttons = HFlowContainer.new()
	_tab_buttons.add_theme_constant_override("h_separation", 2)
	_tab_buttons.add_theme_constant_override("v_separation", 2)
	v.add_child(_tab_buttons)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tabs_visible = false
	_tabs.tab_changed.connect(_sync_tab_buttons)
	_tabs.tab_changed.connect(_fill_tab)
	v.add_child(_tabs)

	_search_view = ScrollContainer.new()
	_search_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_search_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_search_view.visible = false
	_search_list = VBoxContainer.new()
	_search_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_view.add_child(_search_list)
	v.add_child(_search_view)

	_knob_hint = Label.new()   # what the knob under the mouse does
	_knob_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_knob_hint.custom_minimum_size = Vector2(0, 36)
	_knob_hint.add_theme_font_size_override("font_size", 12)
	_knob_hint.add_theme_color_override("font_color", Color(UiStyle.CYAN, 0.9))
	_knob_hint.text = "point at a knob to see what it does"
	v.add_child(_knob_hint)


## Pick what to play from outside a fight (the main menu): no scene sections needed.
## Saved like the PLAY dropdown. Always stored, every mode: the next scene puts back the value
## the Lab first saw where there's no override (a VERTIGO start, then a fight's door, bounced back).
func choose_mode(mode: int) -> void:
	play_mode = mode
	var ov: Dictionary = _overrides.get("Lab", {})
	ov["play_mode"] = mode
	_overrides["Lab"] = ov
	_save_in = 0.3


## Mode to play: the saved choice wins over the live value (it is applied on bind, after the Run starts).
func effective_play_mode() -> int:
	return int((_overrides.get("Lab", {}) as Dictionary).get("play_mode", play_mode))


## A new scene came in: if nothing that pauses the game is open, it must not stay paused
## (a mode switch from an open Lab once left the game frozen).
func _unstick_pause() -> void:
	var held: bool = is_open or Pause.is_open   # (the Codex never pauses)
	if Net.is_paused() and not held:
		Net.set_paused(false)


## PLAY (or Restart): close the Lab and go - you picked something to play.
func _restart_scene() -> void:
	if is_open:
		_set_open(false)
	Fx.clear()
	if get_tree().current_scene != null:
		Transition.reload()


func _own_prop(prop: String) -> Dictionary:
	for info: Dictionary in get_property_list():
		if info["name"] == prop:
			return info
	return {}


## [label, value] of each @export_enum item; "Label:5" sets an explicit value, else values count up.
func _enum_pairs(info: Dictionary) -> Array:
	var out := []
	var next := 0
	for part: String in String(info.get("hint_string", "")).split(",", false):
		var val := int(part.get_slice(":", 1)) if part.contains(":") else next
		out.append([part.get_slice(":", 0), val])
		next = val + 1
	return out


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b


func _flash_status(text: String) -> void:
	_status.text = text
	_status.visible = true
	var tw := _status.create_tween()
	_status.modulate.a = 1.0
	tw.tween_interval(2.5)
	tw.tween_property(_status, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_status.hide)


## A drop-down sized by the panel, not by its longest entry (long fight names used to push
## the whole Lab past the right edge of the screen); a long name is cut, the list shows it whole.
func _fit_list(list: OptionButton) -> void:
	list.fit_to_longest_item = false
	list.clip_text = true
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.custom_minimum_size.x = 120.0


func _show_presets_fold() -> void:
	var folded := is_folded(PRESETS_FOLD[0], PRESETS_FOLD[1])
	_presets_box.visible = not folded
	_presets_head.text = ("▸  PRESETS" if folded else "▾  PRESETS")


# ---------------------------------------------------------------- folding groups

## Is this group (e.g. "Grapple", "Swing") folded in the Lab?
func is_folded(section: String, group: String) -> bool:
	return bool(_folded.get("%s/%s" % [section, group], fold_by_default))


## Fold / unfold one group. Remembered (lab/folds.json) between runs.
func set_folded(section: String, group: String, folded: bool) -> void:
	var key := "%s/%s" % [section, group]
	_folded[key] = folded
	if _fold_boxes.has(key) and is_instance_valid(_fold_boxes[key]):
		(_fold_boxes[key] as Control).visible = not folded
		_fold_title(key)
	if _use_files:
		_write_json(FOLDS_PATH, {"folds": _folded})


## A group title you can click to fold, and the box its rows go in.
func _add_fold_group(list: Control, section: String, group: String) -> VBoxContainer:
	var key := "%s/%s" % [section, group]
	var box := VBoxContainer.new()
	box.visible = not is_folded(section, group)
	var h := Button.new()
	h.flat = true
	h.focus_mode = Control.FOCUS_NONE
	h.alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_theme_font_size_override("font_size", 13)
	for st: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		h.add_theme_color_override(st, Color(1.0, 0.55, 0.3))
	h.add_theme_color_override("font_hover_color", Color(1.0, 0.75, 0.5))
	h.tooltip_text = "click to fold / unfold"
	h.pressed.connect(func() -> void: set_folded(section, group, not is_folded(section, group)))
	list.add_child(h)
	list.add_child(box)
	_fold_headers[key] = h
	_fold_boxes[key] = box
	return box


func _fold_title(key: String) -> void:
	var h: Button = _fold_headers.get(key)
	var box: Control = _fold_boxes.get(key)
	if h == null or box == null:
		return
	var group := key.get_slice("/", 1).to_upper()
	h.text = ("▸  %s   (%d)" % [group, box.get_child_count()]) if is_folded(key.get_slice("/", 0), key.get_slice("/", 1)) else "▾  " + group


## Where things sit is display only: saved tuning, presets and Settings still use the section
## names, so moving a section or a group to another tab loses nothing.
## Tabs by what you're changing, in this order. Tabs not listed (a boss level's fighters, its
## arena) come right after Enemies.
const TAB_ORDER := ["Movement", "Grapple", "Weapons", "Melee", "Health", "Enemies", "World", "Game",
	"Screen", "Visuals", "Sound", "Controls", "Conditions", "Tech"]
## Each section's tab (systems that add sections say their own: abilities, weapons, enemy kinds, items).
const TAB_OF := {"Player": "Movement",
	"Carrying": "Weapons", "Switching": "Weapons", "Loadout": "Weapons", "Ammo": "Weapons", "Gun motion": "Weapons", "Landing marker": "Weapons",
	"Melee": "Melee", "Grapple": "Grapple", "Healing": "Health", "Style meter": "Health", "Rip it out": "Health",
	"Reading you": "Enemies", "Targets": "Enemies", "Target Health": "Enemies",
	"Updrafts": "World", "Hazards": "World", "Liquids": "World", "Movers": "World", "Jump pads": "World", "Checkpoints": "World",
	"Music zones": "World", "Sky zones": "World", "Doors": "World", "NPCs": "World", "Talking": "World", "Leprechauns": "World", "Arcade": "World",
	"Lab": "Game", "Run": "Game",
	"Camera": "Screen", "HUD": "Screen", "Fight UI": "Screen", "Style meter UI": "Screen",
	"Look": "Visuals", "Sky": "Visuals", "FX": "Visuals", "Kill moment": "Visuals", "Transition": "Visuals",
	"Sound": "Sound", "Music": "Sound",
	"Controller": "Controls", "Using things": "Controls",
	"Engine": "Tech", "Debug": "Tech", "Telemetry": "Tech", "Online": "Tech", "Your state": "Tech", "Test launcher": "Tech"}
## One group of a section shown in another tab, under the group's name ("Section/Group" -> tab):
## your health with the healing, the mouse with the controls, the Lab's world-wide knobs where
## they act. The section's own tab leaves that group out.
const GROUP_TAB := {"Player/Health": "Health", "Player/Mouse": "Controls",
	"Lab/All doors": "World", "Lab/Surfaces": "World", "Lab/All enemies": "Enemies", "Lab/Lab panel": "Tech"}
## What leads its tab, in this order: the rules every weapon shares before each weapon, what acts on
## every enemy or door before each one, the play mode, the Lab panel (fps readout) and the engine.
const TAB_FIRST := ["Carrying", "Switching", "Loadout", "Ammo", "Gun motion", "Landing marker", "Melee", "Lab/All enemies",
	"Lab/Surfaces", "Lab/All doors", "Doors", "Lab", "Lab/Lab panel", "Engine"]
## A section's shown title when its name says less than it should (its saved name stays).
const SECTION_TITLE := {"Loadout": "Firing", "Switching": "Swap speed", "Lab": "Play"}
var _tab_sections := {}   ## tab title -> what it shows, in order: section names, and "Section/Group" for a moved group


## The tab a section is shown in.
func tab_of(section: String) -> String:
	return String(_section_tab.get(section, TAB_OF.get(section, section)))


## The tab a knob is shown in (its group may sit somewhere else than its section).
func tab_of_group(section: String, group: String) -> String:
	return String(GROUP_TAB.get("%s/%s" % [section, group], tab_of(section)))


func _title_of(entry: String) -> String:
	return entry.get_slice("/", 1) if GROUP_TAB.has(entry) else String(SECTION_TITLE.get(entry, entry))


## The groups of a section shown in another tab.
func _moved_groups(section: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in GROUP_TAB:
		if key.begins_with(section + "/"):
			out.append(key.get_slice("/", 1))
	return out


## The knobs one tab entry shows: a whole section (less its moved groups), or one moved group.
func _entry_props(entry: String) -> Array[String]:
	var section := entry.get_slice("/", 0) if GROUP_TAB.has(entry) else entry
	var only := entry.get_slice("/", 1) if GROUP_TAB.has(entry) else ""
	var skip := _moved_groups(section)
	var out: Array[String] = []
	var group := ""
	for info: Dictionary in _sections.get(section, {}).get("props", []):
		if info["usage"] & PROPERTY_USAGE_GROUP:
			group = String(info["name"])
		elif (only == "" and not skip.has(group)) or (only != "" and group == only):
			out.append(String(info["name"]))
	return out


## Reset tab: puts back just what this tab shows (a section whose group sits in another tab
## keeps that group's changes).
func reset_entry(entry: String) -> void:
	var section := entry.get_slice("/", 0) if GROUP_TAB.has(entry) else entry
	if not _sections.has(section):
		reset_section(section)
		return
	var shown := _entry_props(entry)
	for prop: String in (_overrides.get(section, {}) as Dictionary).keys():
		if shown.has(prop):
			set_value(section, prop, null)


## Build the panel if it's stale, but only when someone will see it (the Lab is open), or
## `all` (tests: every tab filled, closed or not).
func _ensure_tabs(all := false) -> void:
	if _tabs == null or not (is_open or all):
		return
	if _tabs_dirty:
		_rebuild_tabs()
	if all:
		for i in _tab_fill.size():
			_fill_tab(i)


## The tabs as empty shells (cheap); the shown tab gets its rows now, the rest when opened.
func _rebuild_tabs() -> void:
	_tabs_dirty = false
	var keep := _tabs.get_tab_title(_tabs.current_tab) if _tabs.current_tab >= 0 else ""   # (by name: the tabs may come in another order)
	for b in _tab_buttons.get_children():
		_tab_buttons.remove_child(b)
		b.queue_free()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	_rows.clear()
	_readouts.clear()
	_fold_boxes.clear()
	_fold_headers.clear()
	_tab_sections.clear()
	_tab_fill.clear()
	var tab_order: Array[String] = []
	var put := func(tab: String, entry: String) -> void:
		if not _tab_sections.has(tab):
			_tab_sections[tab] = []
			tab_order.append(tab)
		_tab_sections[tab].append(entry)
	for section: String in _section_order:
		if not _entry_props(section).is_empty() or _moved_groups(section).is_empty():
			put.call(tab_of(section), section)
		for g: String in _moved_groups(section):
			if not _entry_props("%s/%s" % [section, g]).is_empty():
				put.call(GROUP_TAB["%s/%s" % [section, g]], "%s/%s" % [section, g])
	for tab: String in _tab_sections:   # the shared rules lead (stable: the rest keep their order)
		var entries: Array = _tab_sections[tab]
		var lead := entries.filter(func(e: String) -> bool: return TAB_FIRST.has(e))
		lead.sort_custom(func(a: String, b: String) -> bool: return TAB_FIRST.find(a) < TAB_FIRST.find(b))
		_tab_sections[tab] = lead + entries.filter(func(e: String) -> bool: return not TAB_FIRST.has(e))
	var at_enemies := TAB_ORDER.find("Enemies") + 0.5
	var rank := func(t: String) -> float: return float(TAB_ORDER.find(t)) if TAB_ORDER.has(t) else at_enemies
	var by_rank := tab_order.duplicate()
	for i in by_rank.size():   # (stable insertion sort: unlisted tabs keep the order they came in)
		var j := i
		while j > 0 and float(rank.call(by_rank[j - 1])) > float(rank.call(by_rank[j])):
			var t: String = by_rank[j - 1]
			by_rank[j - 1] = by_rank[j]
			by_rank[j] = t
			j -= 1
	tab_order = by_rank
	for tab: String in tab_order:
		var scroll := ScrollContainer.new()
		scroll.name = tab
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		_tabs.add_child(scroll)
		_tab_fill.append([list, _tab_sections[tab], false])
		var tb := Button.new()
		tb.text = tab
		tb.toggle_mode = true
		tb.button_group = _tab_group
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 13)
		var idx := _tabs.get_tab_count() - 1
		tb.pressed.connect(func() -> void: _tabs.current_tab = idx)
		_tab_buttons.add_child(tb)
	if tab_order.has(keep):
		_tabs.current_tab = tab_order.find(keep)
	_sync_tab_buttons(_tabs.current_tab)
	_fill_tab(_tabs.current_tab)
	if _search != null and _search.text.strip_edges() != "":
		_show_search(_search.text)   # the scene reloaded: rebuild the results on the new objects


## Put a tab's rows in (once per build).
func _fill_tab(i: int) -> void:
	if i < 0 or i >= _tab_fill.size() or bool(_tab_fill[i][2]):
		return
	_tab_fill[i][2] = true
	var list: VBoxContainer = _tab_fill[i][0]
	var sections: Array = _tab_fill[i][1]
	var shared := sections.size() > 1
	for entry: String in sections:
		if shared or GROUP_TAB.has(entry):   # a title per section in a shared tab (a moved group always: it's not the tab's name)
			var t := Label.new()
			t.text = _title_of(entry).to_upper()
			t.add_theme_font_size_override("font_size", 15)
			t.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
			if list.get_child_count() > 0:
				var gap := Control.new()
				gap.custom_minimum_size.y = 8.0
				list.add_child(gap)
			list.add_child(t)
		_add_section_rows(list, entry)
	for entry: String in sections:
		var section := entry.get_slice("/", 0) if GROUP_TAB.has(entry) else entry
		for prop: String in _entry_props(entry):
			_refresh_row(section, prop)
	for key: String in _fold_boxes:
		_fold_title(key)


## One tab entry's rows into a tab's list: a section in its groups (less the groups shown in
## another tab), or one moved group ("Section/Group": its rows straight under its title).
func _add_section_rows(list: VBoxContainer, entry: String) -> void:
	if GROUP_TAB.has(entry):
		var sec := entry.get_slice("/", 0)
		var shown := _entry_props(entry)
		for info: Dictionary in _sections[sec]["props"]:
			if not (info["usage"] & PROPERTY_USAGE_GROUP) and shown.has(String(info["name"])):
				list.add_child(_make_row(sec, info))
		return
	var section := entry
	var skip := _moved_groups(section)
	var props: Array = (_sections[section]["props"] as Array).filter(func(p: Dictionary) -> bool:
		return not (p["usage"] & PROPERTY_USAGE_GROUP and skip.has(String(p["name"]))))
	if not skip.is_empty():   # (drop the moved groups' rows too)
		var shown := _entry_props(section)
		props = props.filter(func(p: Dictionary) -> bool: return p["usage"] & PROPERTY_USAGE_GROUP or shown.has(String(p["name"])))
	var objs: Array = _sections[section]["objects"]
	if not objs.is_empty() and is_instance_valid(objs[0]) and (objs[0] as Object).has_method("lab_readout"):   # (e.g. a gun: how fast it takes out a player)
		var line := Label.new()
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 12)
		line.add_theme_color_override("font_color", Color(0.55, 1.0, 0.8))
		line.text = str((objs[0] as Object).call("lab_readout"))
		list.add_child(line)
		_readouts[section] = line
	var group_box: VBoxContainer = null   # rows of the current group (folds as one)
	# Rows above the first group get a "General" group (only in sections that have groups).
	var has_groups := props.any(func(p: Dictionary) -> bool: return p["usage"] & PROPERTY_USAGE_GROUP)
	if has_groups and not props.is_empty() and not (props[0]["usage"] & PROPERTY_USAGE_GROUP):
		group_box = _add_fold_group(list, section, "General")
	for info: Dictionary in props:
		if info["usage"] & PROPERTY_USAGE_GROUP:
			group_box = _add_fold_group(list, section, String(info["name"]))
		else:
			(group_box if group_box != null else list).add_child(_make_row(section, info))
	if (_sections[section]["objects"] as Array).size() > 1:
		var note := Label.new()
		note.text = "(applies to all %d)" % (_sections[section]["objects"] as Array).size()
		note.add_theme_font_size_override("font_size", 11)
		list.add_child(note)


## The tab title the current tab shows -> its sections (Reset tab resets them all).
func current_tab_sections() -> Array:
	var title := _tabs.get_tab_title(_tabs.current_tab)
	return _tab_sections.get(title, [title])


# ---------------------------------------------------------------- A/B compare

## "a" / "b" while comparing, "" when off.
func ab_slot() -> String:
	return String(_ab["on"])


## F2. First press: A keeps your tuning now, you go to B (a copy) to change things.
## After that each press stores what you have in this slot and loads the other one.
## The Lab's own settings (what you play, folding...) stay out of it.
func ab_swap() -> void:
	if ab_slot() == "":
		_ab = {"on": "b", "a": _tuning_only(_overrides), "b": _tuning_only(_overrides)}
		_flash_status("A/B on: A = your tuning, you're on B (a copy). change things, F2 flips")
	else:
		var other := "a" if ab_slot() == "b" else "b"
		_ab[ab_slot()] = _tuning_only(_overrides)
		var lab_part: Dictionary = (_overrides.get("Lab", {}) as Dictionary).duplicate()   # (the Lab's own settings stay; its tuning knobs come from the slot)
		for k: String in LAB_TUNING:
			lab_part.erase(k)
		_overrides = (_ab[other] as Dictionary).duplicate(true)
		var lab_now: Dictionary = (_overrides.get("Lab", {}) as Dictionary).duplicate()
		lab_now.merge(lab_part, true)
		if lab_now.is_empty():
			_overrides.erase("Lab")
		else:
			_overrides["Lab"] = lab_now
		_ab["on"] = other
		_apply_all()
		_refresh_all_rows()
		_save_in = 0.3
		_flash_status("now on %s" % other.to_upper())
	_sync_ab_ui()
	_write_ab()


## Stop comparing and keep the slot you're on.
func ab_stop() -> void:
	if ab_slot() == "":
		return
	_flash_status("A/B off: kept %s" % ab_slot().to_upper())
	_ab = {"on": "", "a": {}, "b": {}}
	_sync_ab_ui()
	_write_ab()


## Changed sections that change the fight itself (looks, sound, camera, debug don't count).
## (A fight's best time only counts with none of these: FightArena.)
## (every weapon's, ability's and item's own section is one too: they say so when added)
const FIGHT_SECTIONS := ["Player", "Loadout", "Melee", "Grapple"]

func tweaked() -> Array:
	var out := (FIGHT_SECTIONS + _fight_sections).filter(func(s: String) -> bool: return not (_overrides.get(s, {}) as Dictionary).is_empty())
	var lab_ov: Dictionary = _overrides.get("Lab", {})
	if lab_ov.has("enemy_damage") or lab_ov.has("enemy_shot_speed"):   # (the fight knobs among the Lab's own)
		out.append("Lab")
	return out


## The Lab's own knobs that change the game (A/B compares them like any tuning); the rest of
## the Lab section (what you play, folding...) stays out of A/B.
const LAB_TUNING := ["enemy_damage", "enemy_shot_speed", "enemy_shot_cap", "surface_rules", "pathfinding"]

func _tuning_only(ov: Dictionary) -> Dictionary:
	var out := ov.duplicate(true)
	var lab: Dictionary = out.get("Lab", {})
	out.erase("Lab")
	var keep := {}
	for k: String in LAB_TUNING:
		if lab.has(k):
			keep[k] = lab[k]
	if not keep.is_empty():
		out["Lab"] = keep
	return out


func _sync_ab_ui() -> void:
	var on := ab_slot()
	_ab_button.text = "start A/B compare  (F2)" if on == "" else "on %s   ·   F2: go to %s" % [on.to_upper(), "A" if on == "b" else "B"]
	_ab_stop.visible = on != ""
	_ab_tag.visible = on != ""
	_ab_tag.text = "on %s   ·   F2 swaps" % on.to_upper()
	_ab_tag.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0) if on == "a" else Color(1.0, 0.6, 0.25))


func _write_ab() -> void:
	if _use_files:
		_write_json(AB_PATH, _ab)


# ---------------------------------------------------------------- search

const SEARCH_MAX := 120   ## rows shown at most (type more to narrow it down)


## Every setting whose name, group or section has all the typed words: [[section, group, info], ...]
func search_matches(query: String) -> Array:
	var words := query.to_lower().replace("_", " ").split(" ", false)
	var out := []
	if words.is_empty():
		return out
	for section: String in _section_order:
		var group := ""
		for info: Dictionary in _sections[section]["props"]:
			if info["usage"] & PROPERTY_USAGE_GROUP:
				group = String(info["name"])
				continue
			var hay := ("%s %s %s %s" % [section, _title_of(section), group, String(info["name"]).replace("_", " ")]).to_lower()
			if Array(words).all(func(w: String) -> bool: return hay.contains(w)):
				out.append([section, group, info])
	return out


## Public (tests, console): type into the search box.
func search(query: String) -> void:
	_search.text = query
	_show_search(query)


## Typing in the search box: results from every tab in one list; empty = the tabs again.
func _show_search(query: String) -> void:
	for c in _search_list.get_children():
		_search_list.remove_child(c)
		c.queue_free()
	_search_rows.clear()
	var on := query.strip_edges() != ""
	_search_view.visible = on
	_tabs.visible = not on
	_tab_buttons.visible = not on
	if not on:
		return
	var found := search_matches(query)
	var count := Label.new()
	count.add_theme_font_size_override("font_size", 12)
	count.add_theme_color_override("font_color", Color(0.75, 0.75, 0.85))
	count.text = "nothing found" if found.is_empty() else "%d found%s" % [found.size(),
		"  (showing %d - type more)" % SEARCH_MAX if found.size() > SEARCH_MAX else ""]
	_search_list.add_child(count)
	var last := ""
	for f: Array in found.slice(0, SEARCH_MAX):
		var where := "%s  ›  %s" % [tab_of_group(f[0], f[1]), f[1]] if GROUP_TAB.has("%s/%s" % [f[0], f[1]]) \
			else "%s  ›  %s" % [tab_of(f[0]), _title_of(f[0])] + ("  ›  %s" % f[1] if f[1] != "" else "")   # (the tab first: where to find it again)
		if where != last:
			last = where
			var h := Label.new()
			h.text = where.to_upper()
			h.add_theme_font_size_override("font_size", 12)
			h.add_theme_color_override("font_color", Color(1.0, 0.55, 0.3))
			_search_list.add_child(h)
		_search_list.add_child(_make_row(f[0], f[2], _search_rows))
	for f: Array in found.slice(0, SEARCH_MAX):
		_refresh_row(f[0], String(f[2]["name"]))


func _make_row(section: String, info: Dictionary, into: Variant = null) -> Control:
	var prop: String = info["name"]
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = prop.capitalize()
	label.custom_minimum_size.x = 180.0
	label.clip_text = true
	label.tooltip_text = "%s/%s" % [section, prop]
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.add_theme_font_size_override("font_size", 13)
	row.add_child(label)

	var set_ui: Callable
	match int(info["type"]):
		TYPE_BOOL:
			var cb := CheckButton.new()
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.toggled.connect(func(on: bool) -> void:
				cb.text = "on" if on else "off"
				if not _syncing_ui:
					set_value(section, prop, on))
			row.add_child(cb)
			set_ui = func(val: Variant) -> void:
				cb.set_pressed_no_signal(bool(val))
				cb.text = "on" if bool(val) else "off"
		TYPE_INT when int(info["hint"]) == PROPERTY_HINT_ENUM:
			var ob := OptionButton.new()
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_fit_list(ob)
			for pair: Array in _enum_pairs(info):
				ob.add_item(pair[0], pair[1])
			ob.item_selected.connect(func(i: int) -> void:
				if not _syncing_ui:
					set_value(section, prop, ob.get_item_id(i)))
			row.add_child(ob)
			set_ui = func(val: Variant) -> void: ob.select(ob.get_item_index(int(val)))
		TYPE_COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(60, 24)
			cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cp.color_changed.connect(func(c: Color) -> void:
				if not _syncing_ui:
					set_value(section, prop, c))
			row.add_child(cp)
			set_ui = func(val: Variant) -> void: cp.color = val
		_:
			var is_int := int(info["type"]) == TYPE_INT
			var r := _range_for(default_value(section, prop), info, is_int)
			var slider := HSlider.new()
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var spin := SpinBox.new()
			spin.custom_minimum_size.x = 92.0
			for rng: Range in [slider, spin]:
				rng.min_value = r.x
				rng.max_value = r.y
				rng.step = r.z
				rng.allow_greater = true
				rng.allow_lesser = true
			slider.share(spin)
			spin.value_changed.connect(func(val: float) -> void:
				if not _syncing_ui:
					set_value(section, prop, int(round(val)) if is_int else val))
			row.add_child(slider)
			row.add_child(spin)
			set_ui = func(val: Variant) -> void: spin.set_value_no_signal(float(val))

	# Sound rows get a play button.
	var sfx_obj: Object = (_sections[section]["objects"] as Array)[0]
	if sfx_obj.has_method("lab_preview_sound"):
		var snd: String = sfx_obj.call("lab_preview_sound", prop)
		if snd != "":
			var play_b := Button.new()
			play_b.text = "▶"
			play_b.tooltip_text = "Play %s" % snd
			play_b.flat = true
			play_b.focus_mode = Control.FOCUS_NONE
			play_b.pressed.connect(func() -> void: sfx_obj.call("play", snd))
			row.add_child(play_b)

	var reset := Button.new()
	reset.text = "R"
	reset.tooltip_text = "Reset to default"
	reset.flat = true
	reset.pressed.connect(func() -> void: set_value(section, prop, null))
	row.add_child(reset)

	for c: Node in [row] + row.get_children():   # pointing at any part of the row explains it
		(c as Control).mouse_entered.connect(_show_knob.bind(section, prop))
		(c as Control).focus_entered.connect(_show_knob.bind(section, prop))
	(into if into != null else _rows)["%s/%s" % [section, prop]] = {"set_ui": set_ui, "label": label}
	return row


## (min, max, step) - from @export_range if present, else guessed from the default.
func _range_for(def: Variant, info: Dictionary, is_int: bool) -> Vector3:
	if int(info["hint"]) == PROPERTY_HINT_RANGE:
		var parts := String(info["hint_string"]).split(",")
		if parts.size() >= 2:
			var step := float(parts[2]) if parts.size() >= 3 and parts[2].is_valid_float() else (1.0 if is_int else 0.01)
			return Vector3(float(parts[0]), float(parts[1]), step)
	var d := float(def)
	if is_int:
		return Vector3(minf(0.0, d * 4.0), maxf(10.0, d * 4.0), 1.0)
	if is_zero_approx(d):
		return Vector3(0.0, 1.0, 0.001)
	var mag := absf(d)
	var step := maxf(pow(10.0, floorf(log(mag) / log(10.0)) - 2.0), 0.00001)
	return Vector3(minf(0.0, d * 4.0), maxf(0.0, d * 4.0), step)


func _refresh_row(section: String, prop: String) -> void:
	if section == "Lab" and prop == "play_mode" and _mode_list != null:
		_syncing_ui = true
		_mode_list.select(_mode_list.get_item_index(effective_play_mode()))
		_syncing_ui = false
	if _readouts.has(section) and is_instance_valid(_readouts[section]):
		var objs: Array = _sections[section]["objects"]
		if not objs.is_empty() and is_instance_valid(objs[0]):
			(_readouts[section] as Label).text = str((objs[0] as Object).call("lab_readout"))
	var key := "%s/%s" % [section, prop]
	var changed := (_overrides.get(section, {}) as Dictionary).has(prop)
	for rows: Dictionary in [_rows, _search_rows]:
		if not rows.has(key):
			continue
		var row: Dictionary = rows[key]
		_syncing_ui = true
		(row["set_ui"] as Callable).call(current_value(section, prop))
		_syncing_ui = false
		(row["label"] as Label).add_theme_color_override("font_color", Color(0.45, 0.9, 1.0) if held(section, prop) else Color(1.0, 0.75, 0.3) if changed else Color(0.9, 0.9, 0.95))   # (blue: the host's number, online)


func _refresh_all_rows() -> void:
	for key: String in _rows.keys() + _search_rows.keys().filter(func(k: String) -> bool: return not _rows.has(k)):
		var parts := key.split("/")
		_refresh_row(parts[0], parts[1])


var _stats_t := 0.0


func _update_stats() -> void:
	_stats_label.visible = stats_wanted()
	if not (_stats_label.visible or is_open):
		return
	_stats_t -= get_process_delta_time()   # (4 times a second is plenty to read: less text layout)
	if _stats_t > 0.0:
		return
	_stats_t = 0.25
	var text := "%d fps   %.1f ms   %d nodes   %d draws" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if is_instance_valid(_player):
		var p := _player
		var flags: Array[String] = []
		for f: String in ["sprinting", "sliding", "crouching"]:
			if p.get(f):
				flags.append(f)
		if p.wallrun.active():
			flags.append("wallrunning")
		if p.is_dashing():
			flags.append("dashing")
		if not p.is_on_floor():
			flags.append("air")
		text += "\nspeed %.1f   dash %.1f   time x%.2f\n%s" % [
			p.get_horizontal_speed(), p.dash.charges, Engine.time_scale, " ".join(flags)]
	_stats_label.text = text
	_panel_stats.text = text


func _sync_tab_buttons(i: int) -> void:
	if _tab_buttons != null and i >= 0 and i < _tab_buttons.get_child_count():
		(_tab_buttons.get_child(i) as Button).button_pressed = true   # toggles the group, unpressing the old tab


## The corner stats overlay is for fights: hidden while any menu (Lab, pause, settings,
## codex, main menu) is up, so it never draws over one.
func stats_wanted() -> bool:
	if not show_stats or is_open:
		return false
	var tree := get_tree()
	if tree.get_first_node_in_group("main_menu") != null:
		return false
	var pause := get_node_or_null("/root/Pause")
	var codex := get_node_or_null("/root/Codex")
	return not ((pause != null and pause.is_open) or (codex != null and codex.is_open))


# ---------------------------------------------------------------- knob docs

var _docs := {}   ## script path -> {prop: its ## comment}

## What a knob does, from the ## comment by its @export in the code ("" if it has none,
## or in an export build where the source isn't shipped).
func knob_doc(section: String, prop: String) -> String:
	if not _sections.has(section):
		return ""
	var obj: Object = (_sections[section]["objects"] as Array)[0]
	if obj.has_method("lab_knob_doc"):   # knobs made in code (e.g. one per sound) describe themselves
		var own: String = obj.call("lab_knob_doc", prop)
		if own != "":
			return own
	var s := obj.get_script() as Script
	while s != null:
		var d := _script_docs(s)
		if d.has(prop):
			return d[prop]
		s = s.get_base_script()
	return ""


func _script_docs(s: Script) -> Dictionary:
	if _docs.has(s.resource_path):
		return _docs[s.resource_path]
	var out := {}
	var above: Array[String] = []   # ## lines just above a declaration
	var re := RegEx.create_from_string(r"^\s*(?:@export\w*(?:\((?:[^()]|\([^()]*\))*\))?\s+)+var\s+(\w+)[^#]*(?:##\s*(.*))?$")
	var held := ""   # an @export whose brackets are still open (its list goes on over more lines)
	for raw: String in s.source_code.split("\n"):
		var line := held + (" " + raw.strip_edges() if held != "" else raw)
		var t := line.strip_edges()
		if t.begins_with("@export") and t.count("(") > t.count(")"):
			held = line
			continue
		held = ""
		if t.begins_with("##"):
			above.append(t.trim_prefix("##").strip_edges())
			continue
		var m := re.search(line)
		if m != null:
			var doc := m.get_string(2).strip_edges()
			if doc == "" and not above.is_empty():
				doc = " ".join(above)
			if doc != "":
				out[m.get_string(1)] = doc
		if not t.begins_with("@export_group") and not t.begins_with("@export_subgroup"):
			above.clear()
	_docs[s.resource_path] = out
	return out


var _knob_hint: Label

func _show_knob(section: String, prop: String) -> void:
	if _knob_hint == null:
		return
	var doc := knob_doc(section, prop)
	_knob_hint.text = "%s  ·  %s" % [prop.capitalize(), doc if doc != "" else "(no description yet)"]
