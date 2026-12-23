@tool
class_name FighterCheck
extends RefCounted
## What is wrong with an enemy's scene or its files, in plain words: a part with the wrong name, a move without an animation, a hit that
## nothing switches on. Every way to find out asks this one list: the yellow triangle on "Check" in its scene (EnemySceneCheck), the errors
## as the first of its kind comes into the game (Fighter), and the tests (tests/smoke/kit.gd).
## In the editor an enemy's own scripts don't run: so everything here is read with get() (a list with _list), and none of their functions is
## called. tests/editor_enemies.gd tries it there.

## The parts a Fighter finds by their names: the name, and the type it has to be.
const PARTS := {"Moves": "AnimationPlayer", "Mover": "Mover", "Posture": "Posture", "Reflexes": "Reflexes", "Feel": "FighterFeel", "Tether": "Tether", "Gaze": "Gaze", "Doorway": "Doorway"}

static var _told := {}   # the scenes it has told about already


## All of it, one line each (empty: nothing is wrong). `sounds`: the names of the game's own sounds (Sfx.bank); without them a wrong name isn't found.
static func problems(root: Node, sounds := {}) -> PackedStringArray:
	var out := PackedStringArray()
	_check_parts(root, out)
	var def := root.get("def") as Resource
	if def == null:
		out.append("It has no def: put its FighterDef file in \"Def\" (under \"Placed\") on %s." % root.name)
		return out
	var all := _all_moves(def, out)
	var anims := root.get_node_or_null("Moves") as AnimationPlayer
	if anims == null:
		if not all.is_empty():
			out.append("It has no AnimationPlayer called \"Moves\": it can't do any of its moves.")
		return out
	for m in all:
		_check_move(m, anims, _shapes(root), sounds, out)
	_check_names(root, def, all, out)
	_check_wings(root, all, anims, out)
	return out


## Puts what's wrong with `f` among the errors, the first time one of its scene comes into the game. (Not in a finished exe, and not for one
## that was given a file made in code.)
static func tell(f: Node, sounds: Dictionary) -> void:
	var path := f.scene_file_path
	var def := f.get("def") as Resource
	if not OS.is_debug_build() or path == "" or _told.has(path) or (def != null and def.resource_path == ""):
		return
	_told[path] = true
	for line in problems(f, sounds):
		push_error("%s: %s" % [path.get_file(), line])


# Its parts are there, and called what a Fighter looks for. (What it can do without isn't a problem: no Mover, no Posture...)
static func _check_parts(root: Node, out: PackedStringArray) -> void:
	var shape := root.get_node_or_null("Shape") as CollisionShape3D
	if shape == null or shape.shape == null:
		out.append("It has no CollisionShape3D called \"Shape\" with a shape in it: your hits go through it.")
	if not root.get_node_or_null("Body") is Node3D:
		out.append("It has no Node3D called \"Body\": what you see of it goes in there.")
	for n in root.get_children():
		for part: String in PARTS:
			var right := _is_a(n, PARTS[part])
			if right and n.name != part and not root.has_node(part):
				out.append("\"%s\" has to be called \"%s\", or it isn't found." % [n.name, part])
			elif not right and n.name == part:
				out.append("\"%s\" isn't a %s: it isn't used." % [part, PARTS[part]])
	var seen := {}
	for s in root.find_children("*", "HitShape", true, false):
		if seen.has(s.name):
			out.append("Two of its HitShapes are called \"%s\": only one of them ever hits." % s.name)
		seen[s.name] = true
		if not s.get_children().any(func(c: Node) -> bool: return c is CollisionShape3D and (c as CollisionShape3D).shape != null):
			out.append("Its HitShape \"%s\" has no CollisionShape3D with a shape in it: it hits nothing." % s.name)


static func _is_a(n: Node, type: String) -> bool:
	if n.is_class(type):
		return true
	var s := n.get_script() as Script
	while s != null:
		if s.get_global_name() == type:
			return true
		s = s.get_base_script()
	return false


static func _shapes(root: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	for s in root.find_children("*", "HitShape", true, false):
		out.append(s.name)
	return out


# Everything it can ever do: its file's moves and its phases'. (A phase may bring its own version of a move under the same id.)
static func _all_moves(def: Resource, out: PackedStringArray) -> Array[Resource]:
	var all: Array[Resource] = []
	var lists := [["its def", _list(def, "moves")]]
	for ph: Resource in _list(def, "phases"):
		if ph != null:
			lists.append(["a phase of it", _list(ph, "add_moves")])
	for list: Array in lists:
		var ids := {}
		for m: Resource in list[1]:
			if m == null:
				out.append("There is an empty place among the moves of %s." % list[0])
				continue
			if ids.has(m.get("id")):
				out.append("Two moves of %s have the id \"%s\": only the last one is ever used." % [list[0], m.get("id")])
			ids[m.get("id")] = true
			all.append(m)
	return all


static func _check_move(m: Resource, anims: AnimationPlayer, shapes: Array[StringName], sounds: Dictionary, out: PackedStringArray) -> void:
	var id: StringName = m.get("id")
	var who := "Move \"%s\"" % id
	var when := _list(m, "situations")
	if not when.is_empty() and not when.has("fight"):
		out.append("%s: its Situations say \"%s\", so it never picks it: only \"fight\" means anything there." % [who, ", ".join(PackedStringArray(when))])
	if not anims.has_animation(id):
		out.append("%s: \"Moves\" has no animation called \"%s\" (it has to be called like the move's id)." % [who, id])
		return
	var hits: Array = _list(m, "hits").filter(func(h: Resource) -> bool: return h != null)
	var volleys := _list(m, "volleys")
	var on := {}
	var calls := _calls(anims.get_animation(id))
	for c: Array in calls:
		var what: Variant = (c[1] as Array)[0] if not (c[1] as Array).is_empty() else null
		match c[0]:
			&"strike_on":
				var shape := StringName(str(what))
				on[shape] = true
				if not shapes.has(shape):
					out.append("%s: its animation calls strike_on(\"%s\"), and there is no HitShape with that name." % [who, shape])
				elif not hits.any(func(h: Resource) -> bool: return h.get("shape") == shape) and not (hits.is_empty() and not volleys.is_empty()):   # (a blade that only sends a cut has no hit of its own)
					out.append("%s: its animation calls strike_on(\"%s\"), and none of its hits has that shape." % [who, shape])
			&"shoot":
				_check_place(who, "shoot", what, volleys, "volleys", out)
			&"stab":
				_check_place(who, "stab", what, _list(m, "stabs"), "stabs", out)
			&"leap":
				if int(m.get("spot")) < 0:
					out.append("%s: its animation calls leap(), but the move has no Spot to leap to (leap_at_you() leaps at you)." % who)
	for needed: StringName in [&"tell", &"recover"]:
		if not calls.any(func(c: Array) -> bool: return c[0] == needed):
			out.append("%s: its animation never calls %s()." % [who, "tell" if needed == &"tell" else "recover"] + (" (where its wind-up starts)" if needed == &"tell" else " (where its blow is over and it's your turn)"))
	for h: Resource in hits:
		if not on.has(h.get("shape")):
			out.append("%s: it has a hit on \"%s\", but its animation never calls strike_on(\"%s\")." % [who, h.get("shape"), h.get("shape")])
	var tell_sound := m.get("tell") as Resource
	if tell_sound == null or (_only_named(tell_sound) and tell_sound.get("named") == ""):
		out.append("%s: its wind-up has no sound (Tell)." % who)
	if not sounds.is_empty():
		for s: Resource in [tell_sound, m.get("swing")]:
			if s != null and _only_named(s) and s.get("named") != "" and not sounds.has(s.get("named")):
				out.append("%s: there is no sound called \"%s\" in the game." % [who, s.get("named")])


# Has this sound no file and no recipe of its own: only the name of one of the game's?
static func _only_named(sound: Resource) -> bool:
	return sound.get("file") == null and _list(sound, "layers").is_empty()


# shoot(2), stab(0)...: is there one at that place in the move's list?
static func _check_place(who: String, called: String, place: Variant, list: Array, list_name: String, out: PackedStringArray) -> void:
	var i := int(place) if place != null else 0
	if i < 0 or i >= list.size() or list[i] == null:
		out.append("%s: its animation calls %s(%d), and it has nothing at place %d of its %s (the first is 0)." % [who, called, i, i, list_name])


# Everything an animation calls: [[what, with], ...].
static func _calls(a: Animation) -> Array:
	var out := []
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_METHOD:
			for k in a.track_get_key_count(t):
				out.append([a.method_track_get_name(t, k), a.method_track_get_params(t, k)])
	return out


# One that walks and flies needs a move that takes it up and one that brings it down; on any other those calls, and moves from the air, do nothing.
static func _check_wings(root: Node, all: Array[Resource], anims: AnimationPlayer, out: PackedStringArray) -> void:
	var mover := root.get_node_or_null("Mover")
	var both := mover != null and _is_a(mover, "WalkFlyMover")
	var flies := both or (mover != null and _is_a(mover, "FlyMover"))
	var called := {}
	for m in all:
		var id: StringName = m.get("id")
		if anims.has_animation(id):
			for c: Array in _calls(anims.get_animation(id)):
				if c[0] == &"take_off" or c[0] == &"land":
					called[c[0]] = true
					if not both:
						out.append("Move \"%s\": its animation calls %s(), and its \"Mover\" isn't a WalkFlyMover: nothing happens." % [id, c[0]])
		var from := int(m.get("only_from")) if m.get("only_from") != null else 0
		if not both and from != 0 and (from == 2) != flies:   # (MoveDef.From: GROUND, AIR)
			out.append("Move \"%s\" is Only From %s, and it's never there." % [id, "the air" if from == 2 else "the ground"])
	if both and not called.has(&"take_off"):
		out.append("It walks and flies (WalkFlyMover), and none of its moves calls take_off(): it never flies.")
	if both and not called.has(&"land"):
		out.append("It walks and flies (WalkFlyMover), and none of its moves calls land(): once up it stays there.")


# Moves that are named somewhere else: follow-ups, reflexes, what it does when it gets up...
static func _check_names(root: Node, def: Resource, all: Array[Resource], out: PackedStringArray) -> void:
	var named := []   # [where it says so, the move's id]
	for m in all:
		for id: StringName in _list(m, "followups"):
			named.append(["A follow-up of \"%s\"" % m.get("id"), id])
		named.append(["After Miss of \"%s\"" % m.get("id"), m.get("after_miss")])
	for of_def: Array in [["After Down", "after_down"], ["Guard Move", "guard_move"], ["Guard Answer", "guard_answer"]]:
		named.append(["%s in its def" % of_def[0], def.get(of_def[1])])
	for ph: Resource in _list(def, "phases"):
		if ph == null:
			continue
		named.append(["The Opening Move of a phase", ph.get("opening_move")])
		for id: StringName in _list(ph, "remove_moves"):
			named.append(["A move a phase takes away", id])
	for p in root.find_children("*", "BodyPart", true, false):
		for id: StringName in _list(p, "removes_moves"):
			named.append(["A move that goes when its \"%s\" breaks" % p.name, id])
	var reflexes := root.get_node_or_null("Reflexes")
	for r: Resource in _list(reflexes, "reflexes") if reflexes != null else []:
		if r != null:
			named.append(["One of its Reflexes", r.get("move")])
	var feel := root.get_node_or_null("Feel")
	if feel != null:
		named.append(["The Entrance Move of its Feel", feel.get("entrance_move")])
	for n: Array in named:
		if n[1] != null and n[1] != &"" and not all.any(func(m: Resource) -> bool: return m.get("id") == n[1]):
			out.append("%s is \"%s\", and it has no move with that id." % [n[0], n[1]])


# A list of `of`'s. In the editor one that was never touched can come back as nothing (the default isn't worked out there): empty then.
static func _list(of: Object, called: String) -> Array:
	var v: Variant = of.get(called)
	return Array(v) if v != null else []
