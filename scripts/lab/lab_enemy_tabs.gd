class_name LabEnemyTabs
extends RefCounted
## An enemy's sections in the Lab, made from its files and its scene, so a new enemy, move, phase, reflex, body part or arena
## piece shows up by itself. The Lab has one of these (Lab.enemy_tabs): it makes the sections as a level starts and keeps them up
## as enemies come and go (Fighters), with your numbers on whoever comes.
##
## Each kind of enemy (its FighterDef; NAME is its title) has a category of its own in the Enemies tab:
##   NAME              the Fighter itself: corpse time, size
##   NAME: stats       its FighterDef: health, senses, moving, rests
##   NAME: blood       how it bleeds, alive and dead (WoundLook): the colour of it, how much
##   NAME: LABEL       its parts, as Fighter.lab_parts names them: feel, posture, reflexes, movement...
##   NAME: move ID, NAME: move ID hit N   each move (MoveDef) and each of its hits (HitDef)
##   NAME: shot LABEL  each thing it fires (ShotDef), shared by every pattern that fires it
##   NAME: phase N     each phase after the first (PhaseDef)
##   NAME: reflex N    each reflex (ReflexDef)
##   NAME: cut it sends back (and: how)   what it sends at you when it parries your blade (FighterDef.guard_sends)
##   NAME: part NODE   each kind of body part, by its name (part_name; each part keeps its own numbers)
## and the arena has "Arena" (FightArena) and "Arena: NODE" for each of its pieces. All of them change the fight (no best time
## with one off MAIN). What's in a file is tuned in the file as it's loaded, so a retry's new enemy has your numbers too.

const KIT_DIR := "res://resources/enemies/"

var titles := {}   ## FighterDef -> its category's title, of the kinds that are here (another one of a kind joins its sections)
var rebuilds := 0   ## how many times all of them were made again (tests: another one of a kind mustn't do that)
var stale := false   ## a kind came or went with the Lab closed: all are made again, in order, when it opens

var _resting: Array[LabSection] = []   # of the kinds whose last one is gone, for when another comes
var _pending := false   # it's waiting for the end of the frame
var _titled := {}   # a shot's label -> the shots called that, of the enemy whose sections are being made
var _called := {}   # a phase's own version of a move it had: that one -> what its section is called, "rush in phase 2"
var _samples := {}   # its scene's path -> a Fighter that never comes into the game (_add_young)

static var _all_defs: Array[FighterDef] = []
static var _all_pairs: Array[PairDef] = []


func _init() -> void:
	Fighters.events.joined.connect(_on_fighter_joined)
	Fighters.events.left.connect(_on_fighter_left)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for f: Variant in _samples.values():
			if is_instance_valid(f):
				(f as Fighter).free()


# The Lab has a level in it. (Not so in the main menu, and as the game closes: enemies still go then.)
static func _is_up() -> bool:
	return is_instance_valid(Lab) and Lab.has_level()


# ---------------------------------------------------------------- making them

## Every section of the enemies and the arena that are here.
func build() -> void:
	titles.clear()
	_resting.clear()
	stale = false
	var arenas: Array = Lab.get_tree().get_nodes_in_group("fight_arenas").filter(func(a: Node) -> bool: return not a.is_queued_for_deletion())
	var by_def := {}   # FighterDef -> its fighters
	var pieces := {}   # an arena piece's node name -> the pieces called that
	for a: FightArena in arenas:
		for f in a.all_fighters():
			if f.def != null and not f.is_queued_for_deletion():
				(by_def.get_or_add(f.def, []) as Array).append(f)
		for n in a.find_children("*", "ArenaPiece", true, false):
			(pieces.get_or_add(n.name, []) as Array).append(n)
	# The ones outside any arena (placed in a level, brought by the console) too.
	for f: Fighter in Fighters.all():
		if _is_alive(f) and not (by_def.get_or_add(f.def, []) as Array).has(f):
			(by_def[f.def] as Array).append(f)
	_add_young(by_def)
	var same_title := {}   # (two different kinds with the same title: each gets its own, named by its file)
	for def: FighterDef in by_def:
		same_title[def.title] = int(same_title.get(def.title, 0)) + 1
	var nth := 0
	for def: FighterDef in by_def:
		nth += 1
		var t := def.title
		if int(same_title[t]) > 1:
			var file := def.resource_path.get_file().get_basename()
			t = "%s (%s)" % [t, file if file != "" else str(nth)]
		titles[def] = t
		_add_kind(def, by_def[def], t)
	# Every other kind of enemy (none here): its stats all the same, so its health can be set anywhere.
	var used := {}
	for t: String in titles.values():
		used[t] = true
	for def: FighterDef in all_defs():
		if not by_def.has(def) and not used.has(def.title):
			used[def.title] = true
			_add(def.title + ": stats", [def])
	for p in all_pairs():
		_add_pair(p)
	_add("Arena", arenas)
	for piece: StringName in pieces:
		_add("Arena: %s" % piece, pieces[piece])


static func _is_alive(f: Fighter) -> bool:
	return f.def != null and not f.is_queued_for_deletion() and f.health != null and not f.health.is_dead


## A pattern's projectile (and what it splits into, and the patterns fired with it): one tab per
## projectile file, "NAME: shot LABEL", each shared by every pattern that fires it. Two files with the same label: each also
## says whose it is ("flying cut from its side cut": the first move that fires it, unless that's what the move is called).
func _shots(v: VolleyDef, t: String, seen: Dictionary, depth := 0, by := "") -> void:
	if v == null or depth > 3:
		return
	for more: Variant in v.also:
		if more is VolleyDef:
			_shots(more, t, seen, depth + 1, by)
	_shot(v.shot, t, seen, depth, by)


func _shot(s: ShotDef, t: String, seen: Dictionary, depth: int, by: String) -> void:
	if s == null or seen.has(s):
		return
	var called := s.title()
	if (_titled.get(called, {}) as Dictionary).size() > 1 and by != called and by != "":
		called += " from its " + by
	if seen.values().has(called):   # (still the same: its file says which)
		called += " (%s)" % s.resource_path.get_file().get_basename()
	seen[s] = called
	_add("%s: shot %s" % [t, called], [s])
	if s.bursts != null:
		_add("%s: shot %s burst" % [t, called], [s.bursts])
		if s.bursts.sparks != null:
			_add("%s: shot %s burst sparks" % [t, called], [s.bursts.sparks])
	if s.slit != null:
		var line := "%s: shot %s line" % [t, called]
		_add(line, [s.slit], "Line left by the " + called)
	if s.spreads != null:
		_add("%s: shot %s on the floor" % [t, called], [s.spreads], "Spreads from the " + called)
	if s.raises != null:
		_add("%s: shot %s solid" % [t, called], [s.raises], "Comes up where the %s lands" % called)
	if s.split != null:
		_add("%s: shot %s split" % [t, called], [s.split])
		_shots(s.split, t, seen, depth + 1, by)


func _count_shots(v: VolleyDef, depth := 0) -> void:
	if v == null or depth > 3:
		return
	for more: Variant in v.also:
		if more is VolleyDef:
			_count_shots(more, depth + 1)
	if v.shot != null:
		_titled.get_or_add(v.shot.title(), {})[v.shot] = true
		_count_shots(v.shot.split, depth + 1)


# A move's section (its own, or a hit's, a volley's...), under the name it goes by in the Lab.
func _add_move(m: MoveDef, more: String, o: Object, t: String) -> void:
	var section := "%s: move %s%s" % [t, _called.get(m, m.id), more]
	_add(section, [o], "" if m.lab_name == "" else m.lab_name + ": " + more.strip_edges() if more != "" else m.lab_name)


# What hatches out of their shots (ShotDef.hatches) has its tabs all the time, with none alive too: one of each kind that
# never comes into the game holds them open (so nothing is rebuilt as the first one hatches).
func _add_young(by_def: Dictionary) -> void:
	for def: FighterDef in by_def.keys():
		for m in def.moves:
			for v in m.volleys if m != null else []:
				var path: String = v.shot.hatches if v != null and v.shot != null else ""
				if path == "":
					continue
				if not is_instance_valid(_samples.get(path)):
					var one := (BackgroundReader.here(path) as PackedScene).instantiate() as Fighter
					one.find_parts()
					_samples[path] = one
				var f: Fighter = _samples[path]
				if not by_def.has(f.def):
					by_def[f.def] = []
				if not (by_def[f.def] as Array).has(f):
					by_def[f.def].append(f)


# One kind's tabs (`t`: their title), from its file and the ones of it that are here.
func _add_kind(def: FighterDef, fs: Array, t: String) -> void:
	_add(t, fs)
	_add(t + ": stats", [def])
	if def.wounds != null:
		_add(t + ": blood", [def.wounds])
	if def.way_in != null:
		_add(t + ": way in", [def.way_in])
	var its := (fs[0] as Fighter).arena
	if its != null and is_instance_valid(its):   # (its places too, the one you're not in as well)
		for pair: Array in [["hall", "WallCuts"], ["fall", "PitRoom"]]:
			var found := its.parts_like(pair[1]).filter(func(n: Node) -> bool: return not n.get_parent() is PitRoom)   # (the fall's scars of light: under the fall)
			if not found.is_empty():
				_add("%s: %s" % [t, pair[0]], [found[0]])
	var rallies := []   # (the same rally in two phases: one page)
	for ph in def.phases:
		if ph != null and ph.last_act != null:
			_add(t + ": breaks the floor", [ph.last_act])
		if ph != null and ph.sheds != null:
			_add(t + ": sheds its hide", [ph.sheds])
		if ph != null and ph.rally != null and not rallies.has(ph.rally):
			rallies.append(ph.rally)
			_add(t + ": rally", [ph.rally])
	var kinds := {}   # (each part kind any of them has: label -> those parts)
	for f: Fighter in fs:
		for pair: Array in f.lab_parts():
			if not kinds.has(pair[0]):
				kinds[pair[0]] = []
			kinds[pair[0]].append(pair[1])
	for label: String in kinds:
		_add("%s: %s" % [t, label], kinds[label])
	var shots_seen := {}   # (a shot used by many patterns: one tab)
	var moves: Array[MoveDef] = []
	for m in def.moves:
		if m != null and not moves.has(m):
			moves.append(m)
	for i in def.phases.size():
		var ph := def.phases[i]
		if ph != null:
			for m in ph.add_moves:
				if m != null and not moves.has(m):
					if moves.any(func(had: MoveDef) -> bool: return had.id == m.id):
						_called[m] = "%s in phase %d" % [m.id, i + 2]
					moves.append(m)
	_titled.clear()
	for m in moves:
		for v: VolleyDef in m.volleys + [m.at_your_dash]:
			_count_shots(v)
	for m in moves:
		m.timeline = (fs[0] as Fighter).timeline(m.id)
		m.whose = weakref(def)
		m.flies_too = (fs[0] as Fighter).mover is WalkFlyMover
		_add_move(m, "", m, t)
		for i in m.hits.size():
			_add_move(m, " hit %d" % (i + 1), m.hits[i], t)
		for i in m.stabs.size():
			if m.stabs[i] != null:
				_add_move(m, " floor stab %d" % (i + 1), m.stabs[i], t)
		for i in m.volleys.size():
			if m.volleys[i] != null:
				_add_move(m, " volley %d" % (i + 1), m.volleys[i], t)
				_shots(m.volleys[i], t, shots_seen, 0, (m.lab_name if m.lab_name != "" else m.label).to_lower())
	for m in moves:   # (one for all the moves that use it)
		if m.at_your_dash != null and m.at_your_dash.shot != null and not shots_seen.has(m.at_your_dash.shot):
			_add(t + ": second cut, at your dash, how", [m.at_your_dash])
			_shots(m.at_your_dash, t, shots_seen)
	if def.guard_sends != null:
		_add(t + ": cut it sends back", [def.guard_sends.shot])
		_add(t + ": cut it sends back, how", [def.guard_sends])
	for i in def.phases.size():
		_add("%s: phase %d" % [t, i + 2], [def.phases[i]])
	var rx: Reflexes = fs[0].reflexes
	if rx != null:
		for i in rx.reflexes.size():
			_add("%s: reflex %d" % [t, i + 1], [rx.reflexes[i]])
	var parts := {}
	for f: Fighter in fs:
		for p in f.parts:
			var pname := part_name(p)
			if not parts.has(pname):
				parts[pname] = []
			parts[pname].append(p)
	for pname: String in parts:
		_add("%s: part %s" % [t, pname], parts[pname])


# Two that are one boss (PairDef): what the two of them do together, here or not. Each of them has its own page besides.
func _add_pair(p: PairDef) -> void:
	var t := p.title.capitalize()
	_add(t, [p])
	for i in p.strings.size():
		var s := p.strings[i]
		if s == null:
			continue
		var section := "%s: string %d" % [t, i + 1]
		_add(section, [s], "String: " + s.label)
		for k in s.beats.size():
			if s.beats[k] != null and k > 0:   # (the first one comes when the string begins)
				var blow := "%s blow %d" % [section, k + 1]
				_add(blow, [s.beats[k]], "String: %s: its blow number %d" % [s.label, k + 1])


## Every two that are one boss: their file, resources/enemies/NAME/NAME.tres.
static func all_pairs() -> Array[PairDef]:
	all_defs()
	return _all_pairs


## The pair one called that belongs to (PairDef.both), or null.
static func pair_of(its_title: String) -> PairDef:
	for p in all_pairs():
		if p.both.any(func(d: FighterDef) -> bool: return d != null and d.title == its_title):
			return p
	return null


## Every kind of enemy there is: its file, resources/enemies/NAME/NAME.tres (loaded once: the Lab tunes
## these, and every fighter of that kind loads the same one). Read once, then kept (the Lab binds on every load).
static func all_defs() -> Array[FighterDef]:
	if not _all_defs.is_empty():
		return _all_defs
	var out: Array[FighterDef] = _all_defs
	for dir: String in ResourceLoader.list_directory(KIT_DIR):
		if not dir.ends_with("/"):
			continue
		var path := KIT_DIR + dir + dir.trim_suffix("/") + ".tres"
		if ResourceLoader.exists(path):
			var r := BackgroundReader.here(path)
			if r is FighterDef:
				out.append(r)
			elif r is PairDef:
				_all_pairs.append(r)
	return out


func _add(section: String, objects: Array, shown_as := "") -> void:
	var leave_out: Array = []   # (settings it has from its base that do nothing on it)
	if not objects.is_empty() and objects[0] != null and (objects[0] as Object).has_method("lab_leaves_out"):
		leave_out = (objects[0] as Object).call("lab_leaves_out")
		if objects[0] is FighterDef and pair_of((objects[0] as FighterDef).title) != null:
			leave_out = leave_out + Array(PairDef.NOT_THEIR_OWN)
	var needs := {}
	var feel := objects[0] as FighterFeel if not objects.is_empty() else null
	if feel != null and feel.kill != null and feel.kill.body != null:   # (a body that stays doesn't burst: these two do nothing with it)
		for setting: String in ["death_pieces", "death_color"]:
			needs[setting] = {"%s: dead body/enabled" % section.get_slice(": ", 0): [false]}
	var made := Lab.add_section(section, objects, "Enemies", true, leave_out, needs)
	if made != null:
		made.of_fight = true
		made.shown_as = shown_as


# ---------------------------------------------------------------- enemies come and go

# One came: of a kind that has its sections, it just joins them (your numbers go on it); a new kind gets its own this frame.
# With the Lab open they're all made again, in order.
func _on_fighter_joined(f: Fighter) -> void:
	if not _is_up() or f.def == null:
		return
	var t: Variant = titles.get(f.def)
	if t == null and not Lab.is_open:
		_kinds_changed()
	elif t == null or not _join(String(t), f):
		fighters_changed()


# The new kinds' own sections, once this frame; the others' stay as they are. (Making all of them again takes 30 to 45 ms, in the
# middle of a fight, each time a kind comes or its last one dies.)
func _kinds_changed() -> void:
	if _pending:
		return
	_pending = true
	(func() -> void:
		_pending = false
		if not _is_up():
			return
		var by_def := {}
		for f: Fighter in Fighters.all():
			if _is_alive(f) and not titles.has(f.def):
				by_def.get_or_add(f.def, []).append(f)
		_add_young(by_def)
		for def: FighterDef in by_def:
			if titles.has(def):
				continue
			if titles.values().has(def.title):   # (two kinds with one title: each is named by its file, so all anew)
				bind_fight()
				return
			Lab.drop_section(def.title + ": stats")   # (it had that one with none here)
			var had := Lab.section_titles().size()
			titles[def] = def.title
			_add_kind(def, by_def[def], def.title)
			for section: String in Lab.section_titles().slice(had):
				Lab.apply_section(section)
		stale = true).call_deferred()


# One went: it leaves its sections; the last of its kind takes them away.
func _on_fighter_left(f: Fighter) -> void:
	if not _is_up() or not titles.has(f.def):
		return
	var empty: Array[LabSection] = []
	for part: Array in _objects_of(String(titles[f.def]), f):
		var its := Lab.find_section(part[0])
		if its != null:
			its.remove(part[1])
			if its.objects.is_empty() and not empty.has(its):
				empty.append(its)
	if empty.is_empty():
		return
	if Lab.is_open:
		fighters_changed()
		return
	for its in empty:   # (set aside till another of its kind comes, or the Lab opens)
		_resting.append(its)
		Lab.drop_section(its.title)
	Lab.sweep_own_values()
	stale = true
	(func() -> void:   # (what went along with it: its arena, the arena's pieces)
		if _is_up():
			Lab.sweep_sections()).call_deferred()


# All that build made.
static func _its_sections() -> Array[LabSection]:
	var out: Array[LabSection] = []
	for title: String in Lab.section_titles():
		if Lab.find_section(title).of_fight:
			out.append(Lab.find_section(title))
	return out


# [section, object] for each of its own parts in its kind's sections: itself, its Fighter.lab_parts, its body parts.
func _objects_of(t: String, f: Fighter) -> Array:
	var out := [[t, f]]
	for pair: Array in f.lab_parts():
		out.append(["%s: %s" % [t, pair[0]], pair[1]])
	for p in f.parts:
		out.append(["%s: part %s" % [t, part_name(p)], p])
	return out


## What a body part is called here: its node's name; a plain "Part" goes by what it sits on, left, right and
## numbered ones together ("ArmL", "ArmR" -> Arm; "Petal0".. -> Petal). So a weak head never shares the legs' numbers.
static func part_name(p: Node) -> String:
	if p.name != &"Part" or p.get_parent() == null:
		return String(p.name)
	var on := String(p.get_parent().name).rstrip("0123456789")
	return on.left(-1) if on.length() > 2 and (on.ends_with("L") or on.ends_with("R")) else on


# Puts it into its kind's sections and gives it their numbers. False when one it needs isn't there (a part the others don't
# have): all are made again instead.
func _join(t: String, f: Fighter) -> bool:
	var parts := _objects_of(t, f)
	for part: Array in parts:
		if Lab.find_section(part[0]) == null and not _resting.any(func(s: LabSection) -> bool: return s.title == part[0]):
			return false
	for part: Array in parts:
		for its: LabSection in _resting.filter(func(s: LabSection) -> bool: return s.title == part[0]):
			_resting.erase(its)
			Lab.put_section(its)
		Lab.join_section(part[0], part[1])
	return true


## Makes all of them again at the end of this frame.
func fighters_changed() -> void:
	if not _pending:
		_pending = true
		(func() -> void:
			_pending = false
			bind_fight()
			if Lab.is_open and Lab.panel.search.visible:   # (a list of settings is up: a row of what left would do nothing)
				Lab.panel.make_tabs()).call_deferred()


## Makes all of them again (a new fight, a new kind of enemy), with your numbers on what they hold.
func bind_fight() -> void:
	if not _is_up():   # (no level yet: the Lab makes them as it starts)
		return
	for its in _its_sections():
		Lab.drop_section(its.title)
	Lab.sweep_own_values()   # (what the enemies of a fight that's over came with)
	rebuilds += 1
	build()
	for its in _its_sections():
		Lab.apply_section(its.title)
	Lab.panel.out_of_date = true
