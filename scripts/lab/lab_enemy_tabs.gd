class_name LabEnemyTabs
extends RefCounted
## The Lab's kit-fight tabs (split out of lab.gd): built from the fighters' files and scenes, kept
## up as fighters come and go (Fighters). The Lab owns one (Lab.kit) and hands it its sections.

var lab: Node   ## the Lab (its sections, numbers and tabs)
var names: Array[String] = []   ## the kit fight's sections now (bind_fight rebuilds them)
var titles := {}   ## FighterDef -> its tab title (the kit tabs as built: a new one of a kind joins them)
var rebuilds := 0   ## how many times the kit tabs were rebuilt (tests: a new one of a kind mustn't rebuild them)
var stale := false   ## a kind came or went with the Lab closed: the tabs are built anew when it opens (Lab._ensure_tabs)
var _resting := {}   # a kind whose last one is gone: its own sections, for when another comes (section -> what the Lab had)
var _pending := false


func _init(owner: Node) -> void:
	lab = owner
	# (Fighters' events outlive the Lab as the game closes: each handler checks it's still there.)
	Fighters.events.joined.connect(_on_fighter_joined)
	Fighters.events.left.connect(_on_fighter_left)


## The kit fight in the Lab, built from its files and scenes, so a new fighter, move, phase,
## reflex, body part or arena piece shows up by itself. Each fighter (by its FighterDef) gets a
## tab of its own, named after it:
##   NAME              the fighter: corpse time, size
##   NAME: stats       its FighterDef: health, senses, moving, rests
##   NAME: feel / posture / reflexes / movement   its parts of those kinds
##   NAME: move ID, NAME: move ID hit N            each move (MoveDef) and each of its hits (HitDef)
##   NAME: phase N     each phase after the first (PhaseDef)
##   NAME: reflex N    each reflex (ReflexDef)
##   NAME: cut it sends back (and: how)   what it sends at you when it parries your blade (FighterDef.guard_sends)
##   NAME: part NODE   each kind of body part, by its name (part_name; each part keeps its own numbers)
## and the arena an "Arena" tab: "Arena" (FightArena) and "Arena: NODE" for each arena piece.
## All are fight changes (a run with one changed sets no best time). Resources (defs) are tuned
## where they're loaded, so a retry's fresh fighter has the Lab's numbers too.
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
	_add("%s: shot %s" % [t, called], [s], t)
	if s.bursts != null:
		_add("%s: shot %s burst" % [t, called], [s.bursts], t)
		if s.bursts.sparks != null:
			_add("%s: shot %s burst sparks" % [t, called], [s.bursts.sparks], t)
	if s.slit != null:
		var line := "%s: shot %s line" % [t, called]
		LabLayout.shown_as[line] = "Line left by the " + called
		_add(line, [s.slit], t)
	if s.split != null:
		_add("%s: shot %s split" % [t, called], [s.split], t)
		_shots(s.split, t, seen, depth + 1, by)


var _titled := {}   # a shot's label -> the shots called that, of the fighter whose tabs are being built

func _count_shots(v: VolleyDef, depth := 0) -> void:
	if v == null or depth > 3:
		return
	for more: Variant in v.also:
		if more is VolleyDef:
			_count_shots(more, depth + 1)
	if v.shot != null:
		_titled.get_or_add(v.shot.title(), {})[v.shot] = true
		_count_shots(v.shot.split, depth + 1)


var _called := {}   # (a phase's own version of a move it had: that one -> what its section is called, "rush in phase 2")


# A move's section (its own, or a hit's, a volley's...), under the name it goes by in the Lab.
func _add_move(m: MoveDef, more: String, o: Object, t: String) -> void:
	var section := "%s: move %s%s" % [t, _called.get(m, m.id), more]
	if m.lab_name != "":
		LabLayout.shown_as[section] = m.lab_name + (": " + more.strip_edges() if more != "" else "")
	_add(section, [o], t)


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
					var one := (load(path) as PackedScene).instantiate() as Fighter
					one.as_sample()
					_samples[path] = one
				var f: Fighter = _samples[path]
				if not by_def.has(f.def):
					by_def[f.def] = []
				if not (by_def[f.def] as Array).has(f):
					by_def[f.def].append(f)


var _samples := {}   # its scene's path -> the Fighter


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for f: Variant in _samples.values():
			if is_instance_valid(f):
				(f as Fighter).free()


## Builds the kit tabs (the Lab calls it as it binds a scene; bind_fight again for a new fight).
func build() -> void:
	names.clear()
	titles.clear()
	_resting.clear()
	stale = false
	var arenas: Array = lab.get_tree().get_nodes_in_group("fight_arenas").filter(func(a: Node) -> bool: return not a.is_queued_for_deletion())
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
	_add_young(by_def)
	var same_title := {}   # (two different kinds with the same title: each gets its own tabs, by its file)
	for def: FighterDef in by_def:
		same_title[def.title] = int(same_title.get(def.title, 0)) + 1
	var nth := 0
	for def: FighterDef in by_def:
		var fs: Array = by_def[def]
		nth += 1
		var t: String = def.title
		if int(same_title[t]) > 1:
			var file := def.resource_path.get_file().get_basename()
			t = "%s (%s)" % [t, file if file != "" else str(nth)]
		titles[def] = t
		_add_kind(def, fs, t)
	# Every other kind of enemy (none here): its stats all the same, so its health can be set anywhere.
	var used := {}
	for def: FighterDef in titles:
		used[String(titles[def])] = true
	for def: FighterDef in all_defs():
		if not by_def.has(def) and not used.has(def.title):
			used[def.title] = true
			_add(def.title + ": stats", [def], def.title)
	for p in all_pairs():
		_add_pair(p)
	_add("Arena", arenas, "Arena")
	for pname in pieces:
		_add("Arena: %s" % pname, pieces[pname], "Arena")


# One kind's tabs (`t`: their title), from its file and the ones of it that are here.
func _add_kind(def: FighterDef, fs: Array, t: String) -> void:
	_add(t, fs, t)
	_add(t + ": stats", [def], t)
	if def.way_in != null:
		_add(t + ": way in", [def.way_in], t)
	var its := (fs[0] as Fighter).arena
	if its != null and is_instance_valid(its):   # (its places too, the one you're not in as well)
		for pair: Array in [["hall", "WallCuts"], ["fall", "PitRoom"]]:
			var found := its.parts_like(pair[1]).filter(func(n: Node) -> bool: return not n.get_parent() is PitRoom)   # (the fall's scars of light: under the fall)
			if not found.is_empty():
				_add("%s: %s" % [t, pair[0]], [found[0]], t)
	var rallies := []   # (the same rally in two phases: one page)
	for ph in def.phases:
		if ph != null and ph.last_act != null:
			_add(t + ": breaks the floor", [ph.last_act], t)
		if ph != null and ph.sheds != null:
			_add(t + ": sheds its hide", [ph.sheds], t)
		if ph != null and ph.rally != null and not rallies.has(ph.rally):
			rallies.append(ph.rally)
			_add(t + ": rally", [ph.rally], t)
	var kinds := {}   # (each part kind any of them has: label -> those parts)
	for f: Fighter in fs:
		for pair: Array in f.lab_parts():
			if not kinds.has(pair[0]):
				kinds[pair[0]] = []
			kinds[pair[0]].append(pair[1])
	for label: String in kinds:
		_add("%s: %s" % [t, label], kinds[label], t)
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
		for v in m.volleys + [m.at_your_dash]:
			_count_shots(v)
	for m in moves:
		m.calls = fs[0].calls_of(m.id)
		m.winds_until = fs[0].winds_until(m.id)
		m.acts_at = fs[0].acts_at(m.id)
		m.stops_at = fs[0].stops_at(m.id)
		m.ends_at = fs[0].ends_at(m.id)
		m.whose = weakref(def)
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
			_add(t + ": second cut, at your dash, how", [m.at_your_dash], t)
			_shots(m.at_your_dash, t, shots_seen)
	if def.guard_sends != null:
		_add(t + ": cut it sends back", [def.guard_sends.shot], t)
		_add(t + ": cut it sends back, how", [def.guard_sends], t)
	for i in def.phases.size():
		_add("%s: phase %d" % [t, i + 2], [def.phases[i]], t)
	var rx: Reflexes = fs[0].reflexes
	if rx != null:
		for i in rx.reflexes.size():
			_add("%s: reflex %d" % [t, i + 1], [rx.reflexes[i]], t)
	var parts := {}
	for f: Fighter in fs:
		for p in f.parts:
			var pname := part_name(p)
			if not parts.has(pname):
				parts[pname] = []
			parts[pname].append(p)
	for pname in parts:
		_add("%s: part %s" % [t, pname], parts[pname], t)


# Two that are one boss (PairDef): what the two of them do together, here or not. Each of them has its own page besides.
func _add_pair(p: PairDef) -> void:
	var t := p.title.capitalize()
	_add(t, [p], t)
	for i in p.strings.size():
		var s := p.strings[i]
		if s == null:
			continue
		var section := "%s: string %d" % [t, i + 1]
		LabLayout.shown_as[section] = "String: " + s.label
		_add(section, [s], t)
		for k in s.beats.size():
			if s.beats[k] != null and k > 0:   # (the first one comes when the string begins)
				var blow := "%s blow %d" % [section, k + 1]
				LabLayout.shown_as[blow] = "String: %s: its blow number %d" % [s.label, k + 1]
				_add(blow, [s.beats[k]], t)


## Every two that are one boss: their file, resources/enemies/NAME/NAME.tres.
static func all_pairs() -> Array[PairDef]:
	all_defs()
	return _all_pairs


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
			var r := load(path)
			if r is FighterDef:
				out.append(r)
			elif r is PairDef:
				_all_pairs.append(r)
	return out

const KIT_DIR := "res://resources/enemies/"
static var _all_defs: Array[FighterDef] = []
static var _all_pairs: Array[PairDef] = []


func _add(section: String, objects: Array, _of: String) -> void:
	if not objects.is_empty() and objects[0] != null and objects[0].has_method("lab_leaves_out"):   # (settings it has from its base that do nothing on it)
		lab._left_out[section] = objects[0].lab_leaves_out()
	lab._add_section(section, objects, "Enemies", true)   # (LabLayout: in a category named after the enemy)
	if lab._sections.has(section) and not names.has(section):
		names.append(section)


## A kit enemy came (Fighters): one of a kind that already has its tabs just joins them (its
## numbers put on it); a new kind gets its own this frame. With the Lab open they're all built anew, in order.
func _on_fighter_joined(f: Fighter) -> void:
	if not is_instance_valid(lab) or not is_instance_valid(lab._player) or f.def == null:
		return
	var t: Variant = titles.get(f.def)
	if t == null and not lab.is_open:
		_kinds_changed()
	elif t == null or not _join(String(t), f):
		fighters_changed()


# The new kinds' own tabs, once this frame; the others' stay as they are. (Building all of them took 30 to 45 ms, in the
# middle of a fight, each time a kind came or its last one died.)
func _kinds_changed() -> void:
	if _pending:
		return
	_pending = true
	(func() -> void:
		_pending = false
		if not is_instance_valid(lab) or not is_instance_valid(lab._player):
			return
		var by_def := {}
		for f: Fighter in Fighters.all():
			if f.def != null and not titles.has(f.def) and not f.is_queued_for_deletion() and f.health != null and not f.health.is_dead:
				by_def.get_or_add(f.def, []).append(f)
		_add_young(by_def)
		for def: FighterDef in by_def:
			if titles.has(def):
				continue
			if titles.values().has(def.title):   # (two kinds with one title: each is named by its file, so all anew)
				bind_fight()
				return
			lab._sections.erase(def.title + ": stats")   # (it had that one with none here)
			lab._section_order.erase(def.title + ": stats")
			names.erase(def.title + ": stats")
			var had := names.size()
			titles[def] = def.title
			_add_kind(def, by_def[def], def.title)
			for s: String in names.slice(had):
				lab._apply_section(s)
		stale = true).call_deferred()


## A kit enemy went: it leaves its tabs; the last of its kind takes them away.
func _on_fighter_left(f: Fighter) -> void:
	if not is_instance_valid(lab) or not is_instance_valid(lab._player) or not titles.has(f.def):
		return
	var empty: Array[String] = []
	for sec: Array in _objects_of(String(titles[f.def]), f):
		if lab._sections.has(sec[0]):
			var objs: Array = lab._sections[sec[0]]["objects"]
			objs.erase(sec[1])
			if objs.is_empty() and not empty.has(sec[0]):
				empty.append(sec[0])
	if empty.is_empty():
		return
	if lab.is_open:
		fighters_changed()
		return
	for s in empty:   # (set aside till another of its kind comes, or the Lab opens)
		_resting[s] = lab._sections[s]
		lab._sections.erase(s)
		lab._section_order.erase(s)
	for id: int in lab._orig.keys():   # (what the ones long gone had)
		if not is_instance_id_valid(id):
			lab._orig.erase(id)
	stale = true
	_sweep.call_deferred()


# What went along with it (its arena, the arena's pieces) leaves its tabs too, or the Lab would ask things that are gone.
func _sweep() -> void:
	if not is_instance_valid(lab):
		return
	for s: String in names:
		if not lab._sections.has(s):
			continue
		var objs: Array = lab._sections[s]["objects"]
		for i in range(objs.size() - 1, -1, -1):
			if not is_instance_valid(objs[i]) or (objs[i] is Node and (objs[i] as Node).is_queued_for_deletion()):
				objs.remove_at(i)
		if objs.is_empty():
			lab._sections.erase(s)
			lab._section_order.erase(s)


## [section, object] for each of `f`'s own parts in its kind's tabs (itself, its Fighter.lab_parts,
## body parts).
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


## Puts `f` into its kind's tabs and gives it their numbers. False when a tab it needs isn't
## there (a part the others don't have): the tabs get rebuilt instead.
func _join(t: String, f: Fighter) -> bool:
	var secs := _objects_of(t, f)
	for sec: Array in secs:
		if not lab._sections.has(sec[0]) and not _resting.has(sec[0]):
			return false
	for sec: Array in secs:
		if _resting.has(sec[0]):
			lab._sections[sec[0]] = _resting[sec[0]]
			lab._section_order.append(sec[0])
			_resting.erase(sec[0])
		var objs: Array = lab._sections[sec[0]]["objects"]
		lab._remember(sec[1], lab._sections[sec[0]]["props"])
		if not objs.has(sec[1]):
			objs.append(sec[1])
		lab._apply_section(sec[0])
	return true


## Rebuilds the kit tabs once this frame.
func fighters_changed() -> void:
	if not _pending:
		_pending = true
		(func() -> void:
			_pending = false
			bind_fight()).call_deferred()


## The kit tabs anew (a new fight, a new kind of fighter), with the Lab's numbers on them.
func bind_fight() -> void:
	if not is_instance_valid(lab) or not is_instance_valid(lab._player):   # (not bound yet: _bind_scene picks the fight up)
		return
	for s: String in names:
		lab._sections.erase(s)
		while lab._section_order.has(s):
			lab._section_order.erase(s)
	for id: int in lab._orig.keys():   # (the fighters and parts of a fight that's gone)
		if not is_instance_id_valid(id):
			lab._orig.erase(id)
	rebuilds += 1
	build()
	for s: String in names:
		lab._apply_section(s)
	lab._tabs_dirty = true


