extends "res://tests/helpers/move_suite.gd"
## Weapons and items: the weapon list, items, the sword, threat reading, Souls rules.


func sections() -> Array:
	return [
		section("sniper", "The sniper: wide from the hip, dead on in the scope, the bolt, how its bullet drops far away", func() -> void:
			_old_guns()   # (every gun aiming and spreading on the move, behind their switches)
			await _sniper_checks(_p().gun, _hud())
			await _sniper_drop_checks(_p().gun, _hud())),
		section("souls", "The Souls rules: no healing by itself, heals you drink, one dash that can't be hit", func() -> void: await _souls_checks(_p())),
		section("items", "Every item: its place on the player, its Lab section, cooldown, charges", func() -> void: await _items_checks(_p())),
		section("weaponlist", "Every weapon file is whole, every weapon is in the list, and the rest of the game asks the list", func() -> void: await _weapon_list_checks(_p())),
		section("sword", "The sword: speed is damage, the combo, the lunge, the guard, the riposte", func() -> void: await _sword_checks(_p())),
		section("swordtrace", "Every cut, the dive and the guard, step by step, exactly as recorded (tests/golden/sword_traces.json)", func() -> void: await _sword_trace_checks(_p())),
		section("dashnohit", "The switches for not hitting, or doing nothing else, while you dash", func() -> void: await _dash_no_hit_checks(_p())),
		section("threat", "Enemies read your aim and your shots", func() -> void: await _threat_checks()).on_main(),
	]


# Souls rules (Player > Souls rules): no regen, drinkable heals, one dash with i-frames.
func _souls_checks(player) -> void:
	var inv: bool = player.invulnerable
	var delay: float = player.healing.regen_delay
	var had_regen: bool = player.healing.regen
	player.invulnerable = false
	player.healing.regen_delay = 0.05
	# Regen is a switch, off by default: off, nothing comes back; on, it does.
	_check("regen: off by default", not had_regen)
	player.health = 40.0
	await _frames(20)
	var off_held: bool = is_equal_approx(player.health, 40.0)
	player.healing.regen = true
	await _frames(20)
	_check("regen: off, health stays; on, it comes back", off_held and player.health > 40.0, player.health)
	# (regen stays on below: Souls rules must stop it by themselves)
	player.souls_rules = true
	var flask = player.items.get_item(&"heal")
	flask.refill()
	_put(player, Vector3(0, 0.05, 34))
	await _frames(3)
	player.health = 40.0
	await _frames(20)
	_check("souls: no regen", is_equal_approx(player.health, 40.0), player.health)
	var got := [0.0]
	flask.healed.connect(func(a): got[0] = a, CONNECT_ONE_SHOT)
	_check("souls: the heal flask is on the consumables belt (only with Souls rules)", player.items.current(&"use") == flask)
	_check("souls: heal starts, can't shoot while drinking", flask.use() and not player.can_fire() and int(flask.charges) == flask.charges_max - 1)
	for i in int(flask.use_time * 60.0) + 5:
		await physics_frame
	_check("souls: heal lands at the end", is_equal_approx(player.health, 40.0 + flask.amount) and got[0] > 0.0, player.health)
	player.health = 30.0
	var wasted := [false]
	flask.wasted.connect(func(): wasted[0] = true, CONNECT_ONE_SHOT)
	flask.use()
	await _frames(5)
	player.take_hit(5.0, Vector3.FORWARD, "test")
	for i in int(flask.use_time * 60.0) + 5:
		await physics_frame
	_check("souls: getting hit wastes the heal", wasted[0] and is_equal_approx(player.health, 25.0), player.health)
	# (one dash charge and its i-frames: the move traces souls_charges and souls_iframes)
	flask.charges = 0.0
	_check("souls: no heals left", not flask.use())
	player.souls_rules = false
	_check("souls: no Souls rules, no heal flask on the belt", player.items.current(&"use") == null)
	flask.refill()
	player.healing.regen_delay = delay
	player.healing.regen = had_regen
	player.health = player.max_health
	player.invulnerable = inv
	await _frames(15)


# The weapon list (Weapons / WeaponDef): every weapon is one entry, and the rest asks it.
func _weapon_list_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	var gun = player.gun
	var lab = root.get_node("Lab")
	# The weapon check: every weapon file is whole. Its own id and a title;
	# a gun has stats, a Lab section and a model in your hands (with a muzzle); every weapon has a
	# model friends see, an action on left mouse (one action per button), a category, weapon tags
	# and hit tags from the known list (resources/tags.tres), a reach, codex text, a Lab section, a
	# readout (its cost the HUD can show) and, if you carry it at the start, time-to-kill targets.
	# Two places outside its files name it too: its hit sparks' row in EffectBook.HITS, its place in LabLayout.TABS.
	var hits: Array = load("res://scripts/fx/effect_book.gd").HITS
	var lab_places: Array = load("res://scripts/lab/lab_layout.gd").places().keys()
	var WA = load("res://scripts/weapons/weapon_action.gd")
	var TB = load("res://scripts/combat/tag_book.gd")
	var ttk = load("res://tests/data/weapon_ttk.tres")
	var ids := {}
	var bad := []
	for i in W.count():
		var d = W.def(i)
		ids[d.id] = true
		var on := {}
		for a in d.actions:
			# (one action on left mouse; right mouse may have several: aiming, then its uses, WeaponStats.right_mouse picks one)
			if a == null or a.id == &"" or a.word == "" or (a.button == WA.UseButton.PRIMARY and on.has(a.button)):
				bad.append([d.id, "action", a.id if a != null else null])
			else:
				on[a.button] = a.id
		if d.action_on(WA.UseButton.PRIMARY) == null:
			bad.append([d.id, "nothing on left mouse"])
		if d.title == "" or d.codex == "" or not lab.has_section(d.lab_section):
			bad.append([d.id, "title / codex / Lab section"])
		var sparks: String = d.lab_section + " hit sparks"
		if d.hit_sparks == null or not hits.any(func(e: Array) -> bool: return e[0] == sparks and e[1] == d.hit_sparks):
			bad.append([d.id, "its own hit_sparks have no row \"%s\" in EffectBook.HITS (scripts/fx/effect_book.gd): they can't be tuned in the Lab" % sparks])
		for section: String in [d.lab_section, sparks]:
			if not lab_places.any(func(p: String) -> bool: return p == section or p.begins_with(section + "/")):
				bad.append([d.id, "\"%s\" has no place in LabLayout.TABS (scripts/lab/lab_layout.gd): the Lab puts it anywhere" % section])
		if d.stats != null and d.streak == null and not d.action_on(WA.UseButton.PRIMARY).throws():
			bad.append([d.id, "no streak of its own: its shots look like the rifle's, and tuning one tunes both"])
		if d.tags.is_empty() or not TB.unknown_weapon(d.tags).is_empty() or d.hit_tags.is_empty() or not TB.unknown_hit(d.hit_tags).is_empty():
			bad.append([d.id, "tags", TB.unknown_weapon(d.tags), TB.unknown_hit(d.hit_tags)])
		# (a ranged weapon's tags say how its left mouse fires: "tap" = one shot per click, "charge" = hold and let go)
		var left = d.action_on(WA.UseButton.PRIMARY)
		if not d.is_melee() and left != null and ((d.tags.has("tap") != (left.trigger == WA.Trigger.PRESS)) or (d.tags.has("charge") != (left.trigger == WA.Trigger.CHARGE))):
			bad.append([d.id, "tags don't say how it fires", d.tags, left.trigger])
		var h = player.handler_of(d)
		if h == null or h.reach_of(d) <= 0.0 or h.readout(d, null) == null:
			bad.append([d.id, "handler / reach"])
		if d.costs_magazine() and (d.stats == null or d.stats.magazine_size <= 0):
			bad.append([d.id, "a magazine cost with no magazine"])
		if d.starts_carried() and not ttk.ranges.has(d.id):
			bad.append([d.id, "no time-to-kill targets"])
		if not gun.works(d):
			if gun.stats_of(i) != null:   # (no gun numbers for what the Gun doesn't work)
				bad.append([d.id, "gun numbers on a non-gun"])
		elif d.stats == null or gun.stats_of(i) == null or lab.current_value(d.lab_section, "damage") != gun.stats_of(i).damage:
			bad.append([d.id, "gun stats / Lab"])
		var fm = d.make_friend_model(W.def(0).hands_model)
		if not fm is WeaponModel:
			bad.append([d.id, "no model for friends"])
		if fm != null:
			fm.free()
		if gun.works(d):
			var hm = d.hands_model.instantiate() if d.hands_model != null else null
			if not hm is WeaponModel or hm.muzzle() == hm:
				bad.append([d.id, "no hands model with a muzzle"])
			if hm != null:
				hm.free()
	_check("weapons: the weapon check: every weapon file is whole (id, title, actions, category, known weapon and hit tags, reach, codex, Lab section, readout, models in your hands and for friends, time-to-kill targets, hit sparks and shots of its own, all with a place in the Lab)",
		ids.size() == W.count() and bad.is_empty() and W.def(-1) == null and W.def(W.count()) == null and W.slot_of(&"nope") == -1, bad)
	# Every tag in every file is a known one (a typo would quietly match nothing): hit tags on hits,
	# shots, swings, effects, reactions, weak spots and posture; weapon tags on weapon files.
	var unknown := []
	var files := []
	for top in ["res://resources", "res://scenes"]:
		files.append_array(Array(_files_in(top, ".tres", 0)) + Array(_files_in(top, ".tscn", 0)))
	var list_re := RegEx.create_from_string("(?m)^(tags|hit_tags|break_tags|add_tags) = PackedStringArray\\(([^)]*)\\)")
	var dict_re := RegEx.create_from_string("(?ms)^tag_mults = Dictionary\\[String, float\\]\\(\\{(.*?)\\}\\)")
	var word_re := RegEx.create_from_string("\"([^\"]*)\"")
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		var weapon_file := text.contains("script_class=\"WeaponDef\"")
		for m in list_re.search_all(text):
			var words := PackedStringArray()
			for w in word_re.search_all(m.get_string(2)):
				words.append(w.get_string(1))
			var odd: PackedStringArray = TB.unknown_weapon(words) if weapon_file and m.get_string(1) == "tags" else TB.unknown_hit(words)
			if not odd.is_empty():
				unknown.append([path, m.get_string(1), odd])
		for m in dict_re.search_all(text):
			var keys := PackedStringArray()
			for w in word_re.search_all(m.get_string(1)):
				keys.append(w.get_string(1))
			if not TB.unknown_hit(keys).is_empty():
				unknown.append([path, "tag_mults", TB.unknown_hit(keys)])
	var pn := Posture.new()
	var posture_keys := PackedStringArray(pn.tag_mults.keys())
	pn.free()
	if not TB.unknown_hit(posture_keys).is_empty():
		unknown.append(["Posture", TB.unknown_hit(posture_keys)])
	_check("tags: every tag in every file is in the one known list (resources/tags.tres), each with its meaning in plain words",
		unknown.is_empty() and files.size() > 100 and TB.get_book().hit_tags.size() > 5, [unknown, files.size()])
	_code_tag_check(TB)
	# Number keys follow the roster's key order (1 sword, 2 pistol, 3 rifle, 4 shotgun, 5 sniper, 6 the rail in the
	# freezer, 7 fire bow, 8 bomb launcher, 9 hammer; past 9 no key: the whip, chainsaw, boomerang): each one you carry; the rail is off by default, so 6
	# picks nothing.
	var keyed := []
	var sniper: int = W.slot_of(&"sniper")
	var rail: int = W.slot_of(&"rail")
	var sword: int = W.slot_of(&"sword")
	var bow: int = W.slot_of(&"fire_bow")
	var bomb: int = W.slot_of(&"bomb_launcher")
	var pistol: int = W.slot_of(&"pistol")
	var hammer: int = W.slot_of(&"hammer")
	var whip: int = W.slot_of(&"plasma_whip")
	var saw: int = W.slot_of(&"chainsaw")
	var boom: int = W.slot_of(&"boomerang")
	var keys_ok: bool = gun.player.loadout.weapon_on_key(1) == sword and gun.player.loadout.weapon_on_key(2) == pistol and gun.player.loadout.weapon_on_key(3) == 0 and gun.player.loadout.weapon_on_key(4) == 1 \
		and gun.player.loadout.weapon_on_key(5) == sniper and gun.player.loadout.weapon_on_key(6) == bow and gun.player.loadout.weapon_on_key(7) == bomb and gun.player.loadout.weapon_on_key(8) == hammer and gun.player.loadout.weapon_on_key(9) == whip \
		and gun.player.arsenal.loadout() == [sword, pistol, 0, 1, sniper, bow, bomb, hammer, whip, saw, boom] and not gun.stats_of(rail).in_loadout and W.key_of(sniper) == 5 and W.key_of(rail) == 0 and W.key_of(whip) == 9 and W.key_of(saw) == 0 and W.key_of(boom) == 0
	keyed.append(keys_ok)
	for slot in gun.player.arsenal.loadout():
		gun.player.arsenal.switch_to(gun.player.loadout.weapon_on_key(W.key_of(slot)) if W.key_of(slot) > 0 else slot)   # (past 9: no key, picked from the wheel)
		for f in int(gun.player.arsenal.swap_time * 60.0) + 4:
			await physics_frame
		keyed.append(gun.player.arsenal.weapon == slot and gun.player.arsenal.held_stats() == gun.stats_of(slot) and (gun.stats == gun.stats_of(slot) or not gun.works(W.def(slot))) and gun.in_hand() == gun.works(W.def(slot))
			and (not gun.works(W.def(slot)) or (gun.view._shown == gun.view._models[slot] and gun.view._shown.visible
				and gun.view.muzzle.position.is_equal_approx(gun.view._shown.muzzle().position))))
	gun.player.arsenal.switch_to(0)
	for f in int(gun.player.arsenal.swap_time * 60.0) + 4:
		await physics_frame
	_check("weapons: number keys go by the roster's key order (1 sword, 2 pistol, 3 rifle, 4 shotgun, 5 sniper, 6 fire bow, 7 bomb launcher, 8 hammer, 9 plasma whip; the chainsaw and the boomerang have no key; the rail doesn't exist and leaves no gap), each slot puts its own stats in your hands (a blade stands the gun down)",
		keyed.size() == gun.player.arsenal.loadout().size() + 1 and not keyed.has(false) and gun.player.loadout.weapon_on_key(0) == -1 and gun.player.loadout.weapon_on_key(1 + W.count()) == -1, keyed)
	# Online: a weapon number past the list is refused.
	var past: Array = _frame().unpack(_frame().pack(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count()))
	var last: Array = _frame().unpack(_frame().pack(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count() - 1))
	_check("weapons: online, a weapon past the list is refused, the last one isn't", past.is_empty() and not last.is_empty() and int(last[7]) == W.count() - 1, [past.size(), last.size()])
	# The shotgun's model racks its pump after a shot, and it comes back forward.
	var sg = W.def(W.slot_of(&"shotgun")).hands_model.instantiate()
	root.add_child(sg)
	var pump: Node3D = sg.get_node("Pump")
	var rest_z := pump.position.z
	sg.fired()
	sg.show_state(0.2, 0.0, false)
	var racked := pump.position.z - rest_z
	sg.show_state(1.0, 0.0, false)
	_check("weapons: the shotgun's pump slides back after a shot and returns", racked > 0.05 and is_equal_approx(pump.position.z, rest_z), [racked, pump.position.z, rest_z])
	sg.queue_free()
	# The hand cannon shows its rounds on itself: a cell goes dark with every shot (the top one, then the drum
	# turns it aside), its screen counts with it, the prongs snap open, and a reload lights the cells again. The
	# one that was kept (half bone) still works the same. Only its looks changed: the numbers are the pistol's old ones.
	var hc_got := []
	var hc_stats = W.def(W.slot_of(&"pistol")).stats
	for path: String in ["res://scenes/weapons/models/pistol_hands.tscn", "res://scenes/weapons/models/kept/pistol_hands_bone.tscn"]:
		var hc: WeaponModel = load(path).instantiate()
		hc.stats = hc_stats
		root.add_child(hc)
		var cells := hc.get_node("%Cells") as GeometryInstance3D
		var screen := hc.get_node_or_null("%Screen") as GeometryInstance3D
		var dark := func() -> Array: return [int(cells.get_instance_shader_parameter(&"dark_from")), int(cells.get_instance_shader_parameter(&"dark_count"))]
		hc.show_rounds(12, 12)
		hc.animate(0.016)
		var full: Array = dark.call()
		hc.show_rounds(11, 12)
		hc.fired()
		hc.animate(0.025)
		var shot: Array = dark.call()
		var open: float = (hc.get_node("Claw1/Bone") as Node3D).rotation.x
		hc.animate(0.5)
		var after: Array = dark.call()
		var count: bool = screen == null or is_equal_approx(screen.get_instance_shader_parameter(&"number"), 11.0)
		hc.show_reload(true, 0.3, 0.016)
		hc.animate(0.016)
		var out: bool = (hc.get_node("Crane") as Node3D).rotation.z > 1.5
		hc.show_reload(true, 0.82, 0.016)
		hc.animate(0.016)
		var fresh: Array = dark.call()
		hc.show_reload(false, 0.0, 0.016)
		hc.show_rounds(12, 12)
		hc.animate(0.016)
		var still: bool = (hc.get_node("Crane") as Node3D).rotation.is_zero_approx() and (hc.get_node("Claw1/Bone") as Node3D).rotation.is_zero_approx()
		hc_got.append([full[1] == 0, shot == [0, 1], open > 0.5, after == [1, 1], count, out, fresh[1] == 0, still])
		hc.queue_free()
	_check("weapons: the hand cannon's cells go dark shot by shot, its screen counts, its prongs open, a reload lights it again (the kept one too); its numbers are the old ones",
		hc_got.all(func(a: Array) -> bool: return not a.has(false)) and hc_stats.damage == 10.0 and hc_stats.fire_rate == 4.0 and hc_stats.magazine_size == 12 and hc_stats.reload_time == 1.1 and not hc_stats.drops_casing, hc_got)
	# Each gun's own reload, from the "Reload" animation in its scene, in step with the reload:
	# the rifle's magazine drops and its handle is pulled, the shotgun's shells go in, the
	# sniper's bolt opens and rounds go in. Every part is back at rest after (the "Hold" too),
	# and a gun with its own reload skips the shared dip.
	var reloads := {}
	var probes := {   # gun: [[k, part, what to check]]
		&"rifle": [[0.15, "Mag", "down"], [0.76, "Handle", "back"]],
		&"shotgun": [[0.15, "Shell", "shown"], [0.55, "Shell", "shown"]],
		&"sniper": [[0.3, "Bolt", "back"], [0.3, "Round", "shown"]],
	}
	for id: StringName in probes:
		var m: WeaponModel = W.def(W.slot_of(id)).hands_model.instantiate()
		root.add_child(m)
		var rest := {}
		for n: Node in m.find_children("*", "Node3D", true, false):
			rest[n.name] = [n.position, n.rotation, n.visible]
		var got := [m.has_own_reload()]
		for p: Array in probes[id]:
			m.show_reload(true, p[0], 0.016)
			m.show_state(0.016, 0.0, false)
			var part := m.get_node(String(p[1])) as Node3D
			var was: Array = rest[part.name]
			match p[2]:
				"down": got.append(part.position.y < was[0].y - 0.1)
				"back": got.append(part.position.z > was[0].z + 0.04)
				"shown": got.append(part.visible and not was[2])
		got.append((m.hold_pose()[1] as Vector3).length() > 0.1)   # turned while reloading
		m.show_reload(false, 0.0, 0.016)
		m.show_state(0.016, 0.0, false)
		var back := true
		for n: Node in m.find_children("*", "Node3D", true, false):
			var r: Array = rest[n.name]
			back = back and n.position.is_equal_approx(r[0]) and n.rotation.is_equal_approx(r[1]) and n.visible == r[2]
		got.append(back)
		reloads[id] = got
		m.queue_free()
	_check("weapons: each gun's own reload comes from its scene's animation (rifle magazine + handle, shotgun shells, sniper bolt + rounds, the gun turned), all back at rest after",
		reloads.values().all(func(r: Array) -> bool: return not r.has(false)), reloads)
	# Shot feel: one table for every gun, by how heavy its shot is. Heavier kicks and shakes more;
	# only medium and heavy shots punch the view in; a head hit freezes only with heavy guns (a
	# fast rifle never stutters). The guns sit in order: rifle light, shotgun heavy, sniper heaviest.
	var G = load("res://scripts/weapons/gun/gun_feel.gd")
	var ws := {}
	for id in [&"rifle", &"shotgun", &"sniper"]:
		ws[id] = W.def(W.slot_of(id)).stats.shot_weight
	var table: bool = G.kick(1.0) > G.kick(0.5) and G.kick(0.5) > G.kick(0.0) \
		and G.shake(1.0) > G.shake(0.0) and G.zoom(0.3) == 0.0 and G.zoom(1.0) == 1.0 \
		and G.head_freeze(ws[&"rifle"]) == 0.0 and G.head_freeze(ws[&"sniper"]) == 1.0 \
		and G.head_freeze(ws[&"shotgun"]) > 0.0 and G.head_freeze(ws[&"shotgun"]) < 1.0
	var order: bool = ws[&"rifle"] < ws[&"shotgun"] and ws[&"shotgun"] < ws[&"sniper"]
	# Live: a rifle shot jumps the gun back by exactly the table's kick for its weight.
	var g = player.gun
	var was: int = g.player.arsenal.weapon
	g.player.arsenal.set_weapon(W.slot_of(&"rifle"))
	for i in 40:
		if not g.player.arsenal.swapping:
			break
		await _frames(1)
	g.ammo = g.stats.magazine_size
	g._cooldown = 0.0
	var shot_ok: bool = g.try_fire()
	var kick_ok: bool = absf(g.view._kick * g.stats.kick_back - g.stats.kick_back * g.shot_kick) < 0.002 and absf(g.stats.kick_back - G.kick(ws[&"rifle"])) < 0.002
	g.player.arsenal.set_weapon(was)
	_check("shot feel: one table for every gun (heavier kicks and shakes more, only medium+ shots punch the view, only heavy guns freeze on a head hit); rifle < shotgun < sniper; a rifle shot kicks by its own Kick Back (what the table gave it)",
		table and order and shot_ok and kick_ok, [table, ws, shot_ok, g.view._kick])
	# Each gun's own Kick in your hands: a twist, a bounce past its place, no kick at all.
	lab.set_value("Assault rifle", "kick_side", 10.0)
	lab.set_value("Assault rifle", "kick_bounce", 0.7)
	await _frames(40)
	g._cooldown = 0.0
	g.ammo = g.stats.magazine_size
	g.try_fire()
	var twisted: bool = g.view._kick_twist != Vector2.ZERO and absf(g.view._kick_twist.x) <= deg_to_rad(10.0) + 0.001
	var lowest := 1.0
	for i in 40:
		await physics_frame
		lowest = minf(lowest, g.view._kick)
	lab.set_value("Assault rifle", "kick_side", null)
	lab.set_value("Assault rifle", "kick_bounce", null)
	lab.set_value("Assault rifle", "kick_back", 0.0)
	lab.set_value("Assault rifle", "kick_up", 0.0)
	await _frames(40)
	var rest: Transform3D = g.view.transform
	g._cooldown = 0.0
	g.try_fire()
	await _frames(1)
	var still: bool = g.view.transform.origin.distance_to(rest.origin) < 0.01
	lab.set_value("Assault rifle", "kick_back", null)
	lab.set_value("Assault rifle", "kick_up", null)
	var own: bool = not is_equal_approx(W.def(W.slot_of(&"pistol")).stats.kick_back, W.def(W.slot_of(&"rifle")).stats.kick_back) and lab.knob_doc("Assault rifle", "kick_return") != ""
	_check("kick in your hands: each gun its own (Kick Back, Up, Side, Return, Bounce, While Aiming): Kick Side twists it, Kick Bounce springs it forward past its place, Kick Back and Up 0 = it doesn't move",
		twisted and lowest < -0.05 and still and own, [twisted, lowest, still, own])
	# Sounds: every gun has its own shot and its own reload, heard step by step in time with its
	# model (in order, all in the sound bank, none of the old click / beeps); a reload cut short by a
	# perfect one still plays its closing sound.
	var sfx = root.get_node("Sfx")
	var bank_ok := true
	for id in [&"rifle", &"shotgun", &"sniper"]:
		var dd = W.def(W.slot_of(id))
		var cues: PackedFloat32Array = dd.reload_cues
		bank_ok = bank_ok and not dd.shot_sounds.has("shot") and dd.reload_sounds.size() == cues.size() and cues.size() >= 3
		for i in cues.size():
			bank_ok = bank_ok and (i == 0 or cues[i] > cues[i - 1]) and cues[i] < 1.0
		for s in Array(dd.shot_sounds) + Array(dd.reload_sounds):
			bank_ok = bank_ok and sfx.bank.has(s)
	var heard: Array = []
	var on_cue := func(s: String) -> void: heard.append(s)
	g.player.arsenal.set_weapon(W.slot_of(&"rifle"))
	for i in 40:
		if not g.player.arsenal.swapping:
			break
		await _frames(1)
	g.reload_cue.connect(on_cue)
	var sfx_was: bool = sfx.enabled
	sfx.enabled = true
	sfx._last_play.clear()
	g.ammo = 0
	g.start_reload()
	while g.reloading:
		g.magazine.tick(0.05)
	var full_steps: bool = heard == Array(g.def().reload_sounds) and sfx._last_play.has("mag_in") and not sfx._last_play.has("reload") and not sfx._last_play.has("reloaded")
	heard.clear()
	g.ammo = 0
	g.start_reload()
	g.magazine.tick(g.magazine._seconds * 0.2)
	g.magazine._finish(true)
	var closing: bool = heard == ["mag_out", "charge_release"]
	g.reload_cue.disconnect(on_cue)
	sfx.enabled = sfx_was
	g.player.arsenal.set_weapon(was)
	_check("sounds: every gun its own shot and reload, step by step with its model (in order, all in the bank, no old beeps); a perfect reload still closes",
		bank_ok and full_steps and closing, [bank_ok, full_steps, closing, heard])
	# Placement: every gun's muzzle tip lands on the same spot on screen (long or short gun), and
	# stays there when the view widens (speed, the field-of-view setting): the gun has its own.
	var cam: Camera3D = player.camera
	var vw = g.view
	var spots := {}
	var fov_was: float = cam.base_fov
	for id in [&"rifle", &"shotgun", &"sniper"]:
		g.player.arsenal.set_weapon(W.slot_of(id))
		var at := []
		for f in [fov_was, fov_was + 25.0]:
			cam.base_fov = f
			for i in 50:
				await _frames(1)
			var half: float = cam.get_viewport().get_visible_rect().size.y * 0.5
			var px: Vector2 = cam.unproject_position(vw.muzzle.global_position) - cam.get_viewport().get_visible_rect().size * 0.5
			at.append(px / half)
		spots[id] = at
	cam.base_fov = fov_was
	g.player.arsenal.set_weapon(was)
	var on_spot := true
	for id in spots:
		for p: Vector2 in spots[id]:
			on_spot = on_spot and absf(p.x - vw.muzzle_right) < 0.04 and absf(p.y - vw.muzzle_down) < 0.04
	_check("placement: every gun's muzzle lands on the same spot, and stays there when the view widens",
		on_spot, spots)
	# Each gun's own "in loadout" switch: off while holding it, you swap to the first one you
	# still carry; saved tuning from the old Loadout switches lands on it.
	var rifle_off_ok := false
	lab.set_value("Assault rifle", "in_loadout", false)
	rifle_off_ok = gun.player.arsenal.weapon != 0 and not gun.player.arsenal.loadout().has(0) and gun.player.arsenal.loadout().size() > 0 and gun.player.arsenal.weapon == gun.player.arsenal.loadout()[0]
	lab.set_value("Assault rifle", "in_loadout", null)
	var back: bool = gun.player.arsenal.loadout().has(0) and gun.stats_of(0).in_loadout
	gun.player.arsenal.switch_to(0)
	for f in int(gun.player.arsenal.swap_time * 60.0) + 4:
		await physics_frame
	var old_keys: Dictionary = TuningMigrations.carry_over({"Loadout": {"shotgun_enabled": false, "rail_enabled": true, "swap_time": 0.2}})
	var migrated: bool = old_keys.get("Shotgun", {}).get("in_loadout") == false and old_keys.get("Rail", {}).get("in_loadout") == true \
		and not old_keys.has("Loadout") and old_keys.get("Switching", {}) == {"swap_time": 0.2}
	_check("weapons: a gun's in-loadout switch drops it (holding it: the first one you carry comes up); old saved switches migrate",
		rifle_off_ok and back and gun.player.arsenal.weapon == 0 and migrated, [rifle_off_ok, back, gun.player.arsenal.weapon, old_keys])
	await _exists_checks(gun.player, lab)
	await _in_front_checks(gun.player, lab)


## Everything in your hands is drawn in front of the world (a wall you stand against doesn't swallow it); what shares its material isn't.
func _in_front_checks(player, lab) -> void:
	var WM = load("res://scripts/weapons/models/weapon_model.gd")
	var look := func(on: bool) -> Array:
		var bad := []
		var n := 0
		for g in get_nodes_in_group(WM.IN_HANDS) + [player.gun.view.flash, player.sword.view.trail.node]:
			if not player.is_ancestor_of(g) or g is MeshInstance3D and g.mesh == null:   # (nothing there: the block fist while you have arms)
				continue
			n += 1
			var mats: Array = WM.materials_of(g)
			if mats.is_empty() and g.name != "Trail" and not g.name.begins_with("Lash"):   # (those two are made anew while you swing)
				bad.append("%s: no material" % player.get_path_to(g))
			for m in mats:
				if m is ShaderMaterial:
					var v: Variant = g.get_instance_shader_parameter(&"in_front")
					if not m.shader.code.contains("Z_CLIP_SCALE = in_front") or not m.shader.code.contains("in_front : instance_index(4)") or v == null or is_equal_approx(v, 1.0) == on:
						bad.append("%s: %s %s" % [player.get_path_to(g), m.shader.resource_path.get_file(), v])
				elif m == null or m.use_z_clip_scale != on:
					bad.append("%s: plain" % player.get_path_to(g))
		return [n, bad]
	var on: Array = look.call(true)
	lab.set_value("FX", "weapon_in_front", false)
	var off: Array = look.call(false)
	lab.set_value("FX", "weapon_in_front", null)
	var again: Array = look.call(true)
	_check("in front: every part of every weapon, your arms and the hook's launcher are drawn in front of the world; the switch turns it off and on",
		on[0] > 80 and on[1].is_empty() and off[1].is_empty() and again[1].is_empty(), [on[0], on[1], off[1], again[1]])
	var fist: MeshInstance3D = player.fist._fist
	lab.set_value(player.get_node("Body").lab_section, "arms", false)
	player.fist.punch()
	await _frames(4)
	var block: Array = look.call(true)
	_check("in front: with Arms off, the block fist too", fist.mesh != null and block[0] > on[0] - 40 and block[1].is_empty(), [fist.mesh, block])
	lab.set_value(player.get_node("Body").lab_section, "arms", null)
	await _frames(40)
	lab.set_value(player.get_node("Body").lab_section, "who", PlayerBody.HUNTER)
	await _frames(3)
	var his: Array = look.call(true)
	_check("in front: the hunter's arms too", his[0] > 80 and his[1].is_empty(), his)
	var ember: BaseMaterial3D = load("res://assets/materials/player/ember.tres")   # (the red line on the hunter's arms, and on his boots)
	var claw: GeometryInstance3D = player.grapple.gear.claw.get_node("Body/Hub")
	_check("in front: what only shares a material with your hands isn't (your boots, the claw out in the world)",
		WM._front_copies.has(ember) and not ember.use_z_clip_scale and claw.get_instance_shader_parameter(&"in_front") in [null, 1.0], [ember.use_z_clip_scale, claw.get_instance_shader_parameter(&"in_front")])
	lab.set_value(player.get_node("Body").lab_section, "who", null)
	await _frames(3)


## Lab > Weapons > Which weapons exist: one list with every weapon; off, it's gone everywhere you'd meet it.
func _exists_checks(player, lab) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var CD = load("res://scripts/ui/codex_data.gd")
	var LL = load("res://scripts/lab/lab_layout.gd")
	var N = load("res://scripts/lab/lab_names.gd")
	var sw := {}   # each weapon's switch: [section, setting, group]
	for d in W.LIST:
		sw[d.id] = [d.lab_section, "enabled", "Exists"] if d.blade != null else [d.lab_section, "in_loadout", "Loadout"]
	var listed := []
	for d in W.LIST:
		var s: Array = sw[d.id]
		var place: Array = LL.places().get("%s/%s" % [s[0], s[2]], [])
		if place != ["Weapons", "Which weapons exist"] or lab.setting_info(s[0], s[1]).is_empty() or N.of(s[0], s[1]).to_lower() != String(d.title).to_lower():
			listed.append([d.id, place, N.of(s[0], s[1])])
	var found: Array = lab.panel.search.matches("weapons exist").map(func(m) -> String: return m.section)
	_check("which weapons exist: the Lab has one list with every weapon in it, each by its name; searching \"exist\" finds them all",
		listed.is_empty() and W.LIST.all(func(d) -> bool: return found.has(d.lab_section)), [listed, found])
	var page := func(title: String) -> String:
		for e: Dictionary in CD.entries():
			if e["title"] == title:
				return e["body"]
		return ""
	var ar = player.arsenal
	var lo = player.loadout
	var shotgun: int = W.slot_of(&"shotgun")
	var sniper: int = W.slot_of(&"sniper")
	var sword: int = W.slot_of(&"sword")
	var slots_was: Array = lo._slots.duplicate()
	var was := [lo.weapon_on_key(4) == shotgun, lo.weapon_on_key(5) == sniper, page.call("Guns").contains("Shotgun"), page.call("Controls").contains("(shotgun)")]
	ar.set_weapon(shotgun)
	lab.set_value("Shotgun", "in_loadout", false)
	var off := [ar.weapon != shotgun, not ar.loadout().has(shotgun), not lo.radial_weapons().has(shotgun), lo.weapon_on_key(4) == sniper, ar.key_of(sniper) == 4, ar.key_of(shotgun) == 0,
		not page.call("Guns").contains("Shotgun"), not page.call("Controls").contains("(shotgun)"), not root.get_node("Pad").wheel_slots().filter(func(w) -> bool: return ar.loadout().has(w)).has(shotgun)]
	lab.set_value("Carrying", "carry", 1)
	lo._slots.assign([&"sword", &"shotgun"])
	var slot_empty: bool = lo.weapon_on_key(2) == -1 and lo.radial_weapons()[1] == -1
	lo._slots.assign(slots_was)
	lab.set_value("Carrying", "carry", null)
	lab.set_value("Shotgun", "in_loadout", null)
	var back: bool = lo.weapon_on_key(4) == shotgun and ar.key_of(sniper) == 5
	_check("which weapons exist: one off is out of your hands, keys (no gap), ring, wheel, loadout and guide; on again, it's all back",
		not was.has(false) and not off.has(false) and slot_empty and back, [was, off, slot_empty, back])
	for id: StringName in sw:
		lab.set_value(sw[id][0], sw[id][1], false)
	await _frames(3)
	var empty := [ar.bare(), ar.def() == null, ar.held() == null, not player.sword.can_process(), not player.gun.can_process(), player.fist.can_process(), page.call("Sword") == "", not root.get_node("Codex")._items.is_empty()]
	lab.set_value("Pistol", "in_loadout", true)
	await _frames(3)
	var one := [ar.def() != null and ar.def().id == &"pistol", player.gun.can_process(), lo.weapon_on_key(1) == W.slot_of(&"pistol"), lo.weapon_on_key(2) == -1]
	for id: StringName in sw:
		lab.set_value(sw[id][0], sw[id][1], null)
	await _frames(3)
	_check("which weapons exist: all off, your hands are empty and you can still punch; one back on, you hold it",
		not empty.has(false) and not one.has(false) and lo.weapon_on_key(1) == sword and page.call("Sword") != "", [empty, one, lo.weapon_on_key(1)])
	ar.set_weapon(0)


func _items_checks(player) -> void:
	var items = player.items
	var flask = items.get_item(&"heal")
	var lab = root.get_node("Lab")
	var IT = load("res://scripts/items/items.gd")
	var hz := float(Engine.physics_ticks_per_second)
	# Every kind: its own id, its own Lab section, a number online that reads back.
	var ids := {}
	var sections_ok := true
	var numbers_ok := true
	for it in items.all():
		ids[it.id] = true
		sections_ok = sections_ok and it.lab_section != "" and lab.current_value(it.lab_section, "charges_max") == it.charges_max
		numbers_ok = numbers_ok and IT.id_of_number(IT.number_of(it)) == it.id
	_check("items: every kind is on the player (in KINDS' order), with its own id, Lab section and online number",
		items.all().size() == IT.KINDS.size() and range(IT.KINDS.size()).all(func(i: int) -> bool: return items.all()[i].get_script() == IT.KINDS[i]) and ids.size() == IT.KINDS.size() and sections_ok and numbers_ok
		and IT.number_of(null) == 0 and IT.id_of_number(0) == &"" and IT.id_of_number(99) == &"",
		[items.all().size(), ids.keys(), sections_ok, numbers_ok])
	# Lab tuning saved before the move still lands on the new knobs.
	var moved: Dictionary = TuningMigrations.carry_over({"Player": {"heals": 5, "fov": 90}})
	_check("items: old saved Lab knobs (heals on the player) load onto the heal flask",
		moved.get("Heal flask", {}).get("charges_max") == 5 and not moved["Player"].has("heals") and moved["Player"].get("fov") == 90, moved)
	_put(player, Vector3(-30, 0.05, 40))
	await _hitstop_over()   # (a slow-motion left over from earlier tests)
	await _frames(3)
	# The shared item rules no item of today uses (the explosive had them; throwables will): a
	# cooldown and charges that come back on their own. The flask is given them for the test.
	player.souls_rules = true
	var kept: Array = [flask.cooldown, flask.use_time, flask.refill_time]
	flask.cooldown = 0.5
	flask.use_time = 0.0
	flask.refill()
	var sent := []
	var on_net := func(kind: String, _args: Array) -> void: sent.append(kind)
	flask.net_event.connect(on_net)
	player.health = 30.0
	var first: bool = items.use(&"use")
	player.health = 30.0
	var again: bool = items.use(&"use")
	var waited := 0   # (game time: a slow-motion from earlier tests stretches it)
	while flask._cd > 0.0 and waited < 300:
		await physics_frame
		waited += 1
	player.health = 30.0
	var later: bool = items.use(&"use")
	_check("items: the cooldown refuses a use right after one, not after it's over", first and not again and later and waited >= int(flask.cooldown * hz) - 1, [first, again, later, waited])
	flask.refill_time = 8.0
	flask.charges = 0.0
	for i in 20:
		await physics_frame
	var back: float = flask.charges
	_check("items: charges come back over time (refill_time)", back > 0.0 and back < 1.0 and back <= 20.0 / hz / flask.refill_time + 0.01, back)
	flask.cooldown = kept[0]
	flask.use_time = kept[1]
	flask.refill_time = kept[2]
	flask.net_event.disconnect(on_net)
	_check("items: an item tells friends what it did (the heal flask: each drink)", sent.count("healed") == 2, sent)
	# Hands busy: while drinking you can't use another, you're slowed, and bosses see it.
	flask.refill()
	player.health = 30.0
	var drank: bool = items.use(&"use")
	var twice: bool = items.use(&"use")
	var slow: float = items.move_mult()
	var seen: bool = player.is_using_item()
	for i in int(flask.use_time * hz) + 4:
		await physics_frame
	_check("items: while drinking you can't use another, you're slowed, and bosses can see it (then it's over)",
		drank and not twice and is_equal_approx(slow, flask.use_move_mult) and seen and not player.is_using_item() and items.move_mult() == 1.0,
		[drank, twice, slow, seen])
	# A respawn fills every belt.
	flask.charges = 0.0
	player.respawn()
	_check("items: a respawn fills every item", flask.charges == float(flask.charges_max), flask.charges)
	player.souls_rules = false
	player.health = player.max_health
	await _frames(3)


## The sword: weapon 4. Swap, speed = damage, front only, combo, lunge, guard (shots, body
## hits, perfect, from behind, lava), riposte, sword only, turning it off.
## Hit While Dashing off (the user, 2026-12-22: "so that i CANNOT hit while i dash"): a slash, a punch, a shot does nothing in a dash,
## a slash you're in stops as it starts, and a click in it comes out after it, as a normal one.
func _dash_no_hit_checks(player) -> void:
	var sw = player.sword
	var pad = _test_box(Vector3(300, -0.5, 0), Vector3(30, 1, 60))
	var tgt = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(tgt)
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	var place := func(yaw: float) -> void:
		player.global_position = Vector3(300, 0.05, 0)
		player.rotation.y = yaw
		player.head.rotation.x = 0.0
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	place.call(0.0)
	player.arsenal.switch_to(3)
	await _frames(int(player.arsenal.swap_time * 60.0) + 6)
	var no_hit := {}
	player.buttons.always_read = true
	for can: bool in [true, false]:
		player.dash.hit_while_dashing = can
		place.call(0.0)
		tgt.global_position = Vector3(301.5, 0, -6.0)
		await _frames(2)
		var before: float = tgt.health.health
		player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
		sw.slash()
		no_hit["slash %s" % can] = sw.swinging()
		no_hit["fire %s" % can] = player.can_fire()
		player.fist.since_punch = 9.0
		player.fist.punch()
		no_hit["punch %s" % can] = player.fist.since_punch < 0.1
		await _frames(2)
		no_hit["still dashing %s" % can] = player.is_dashing()
		await _frames(int(sw.swing.length * 60.0) + 10)
		await _hitstop_over()
		no_hit["hurt %s" % can] = before - tgt.health.health > 0.0
		await _frames(int(sw.st.combo_window * 60.0) + 6)
	place.call(0.0)
	sw.slash()
	no_hit["in a slash"] = sw.swinging()
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	no_hit["stopped"] = not sw.swinging()
	sw._click_left = 0.4   # (a click in the dash)
	await _frames(2)
	no_hit["waits"] = not sw.swinging() and player.is_dashing()
	for i in 30:
		await physics_frame
		if sw.swinging():
			break
	no_hit["after"] = sw.swinging() and not player.is_dashing() and sw.swing.move == ""
	player.dash.hit_while_dashing = true
	player.buttons.always_read = false
	_check("Hit While Dashing off: no slash, punch or shot in a dash, it stops a slash you're in, and a click in it comes out after it, a normal slash; on: all as ever",
		no_hit["slash true"] and no_hit["fire true"] and no_hit["hurt true"] and no_hit["punch true"] and no_hit["still dashing true"]
		and not no_hit["slash false"] and not no_hit["fire false"] and not no_hit["hurt false"] and not no_hit["punch false"] and no_hit["still dashing false"]
		and no_hit["in a slash"] and no_hit["stopped"] and no_hit["waits"] and no_hit["after"], no_hit)
	await _frames(int(sw.swing.length * 60.0) + 8)
	# Nothing Else While Dashing (the user, 2026-12-22: "while dash, you are not allowed to do something else until its done"): with the real keys,
	# all pressed as the dash starts. Held, the guard and the hook come as it ends; a switch of weapon pressed in it doesn't happen,
	# nor one picked on the ring you had open and let go of in it.
	var wall = _test_box(Vector3(300, 4, -26), Vector3(30, 10, 1))
	var only := {}
	var ring_key := func(down: bool) -> void:
		var b := InputEventKey.new()
		b.physical_keycode = KEY_B
		b.pressed = down
		player.loadout._input(b)
	player.dash.dash_time = 0.3
	player.buttons.always_read = true
	for alone: bool in [false, true]:
		player.dash.dash_only = alone
		var seen := {"guard": 0, "hook": 0, "switch": 0, "ring": 0, "slash": 0, "jump": 0, "dash": 0}
		for what: String in ["guard", "hook", "switch", "ring", "slash", "jump"]:
			player.arsenal.switch_to(3)
			place.call(0.0)
			tgt.global_position = Vector3(330, 0, 40)
			await _frames(int(player.arsenal.swap_time * 60.0) + 40)
			if what == "ring":   # (open, another weapon picked: let go in the dash)
				ring_key.call(true)
				var mouse := InputEventMouseMotion.new()
				mouse.relative = Vector2(120, 0)
				player.loadout._input(mouse)
				seen["picked"] = player.loadout.radial_pick
			player.dash.charges = 1.0
			player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
			await physics_frame
			match what:
				"ring": ring_key.call(false)
				"guard": Input.action_press("aim")
				"hook": Input.action_press("grapple")
				"slash": Input.action_press("fire")
				"jump": Input.action_press("jump")
				"switch":
					var wheel := InputEventMouseButton.new()
					wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
					wheel.pressed = true
					player.loadout._unhandled_input(wheel)
			var after := 0
			for i in 40:
				await physics_frame
				var did: bool = {"guard": sw.guard.up, "hook": player.grapple.state != player.grapple.IDLE, "slash": sw.swinging(), "jump": player.velocity.y > 1.0,
					"switch": player.arsenal.swapping or player.arsenal.weapon != 3, "ring": player.arsenal.swapping or player.arsenal.weapon != 3}[what]
				if player.is_dashing():
					seen["dash"] += 1
					seen[what] += int(did)
				elif after < 12:
					after += 1
					seen[what + " after"] = seen.get(what + " after", false) or did
			for a: String in ["aim", "grapple", "fire", "jump"]:
				Input.action_release(a)
			player.grapple.release()
			await _frames(20)
		only[alone] = seen
	player.dash.dash_only = false
	player.dash.dash_time = 0.13
	player.buttons.always_read = false
	_check("Nothing Else While Dashing: no guard, hook, slash or weapon switch (the wheel, the ring let go of) in a dash; the guard, the hook, the slash and a jump come as it ends, the switch doesn't; off: all of them work in it",
		["guard", "hook", "slash", "switch", "ring"].all(func(k: String) -> bool: return only[false][k] > 0 and only[true][k] == 0) and only[true]["dash"] > 40
		and only[true]["guard after"] and only[true]["hook after"] and only[true]["slash after"] and only[true]["jump after"] and only[true]["jump"] == 0 and not only[true]["switch after"]
		and not only[true]["ring after"] and only[true]["picked"] >= 0 and only[true]["picked"] != 3 and not player.loadout.radial_open, only)
	wall.queue_free()
	tgt.queue_free()
	pad.queue_free()
	player.respawn()


func _sword_checks(player) -> void:
	# Untyped on purpose: naming Gun / Sword here would compile them before the autoloads exist.
	var g = player.gun
	var sw = player.sword
	const SWORD := 3
	const RIFLE := 0
	_check("sword exists, in the loadout (a blade in the weapon list)", sw != null and g.player.arsenal.loadout().has(SWORD) and load("res://scripts/weapons/weapons.gd").def(SWORD).id == &"sword" and player.handler_of(load("res://scripts/weapons/weapons.gd").def(SWORD)) == sw)
	# Its numbers are data: your copy of its WeaponDef's BladeStats; the Lab's "Sword" section
	# edits your copy, never the file.
	var sdef = load("res://scripts/weapons/weapons.gd").def(SWORD)
	var lab = root.get_node("Lab")
	var from_file: bool = sdef.blade != null and sw.st == sw.stats_of(SWORD) and sw.st != sdef.blade and is_equal_approx(sw.st.damage, sdef.blade.damage) \
		and is_equal_approx(sw.st.reach, sdef.blade.reach) and is_equal_approx(sw.reach_of(sdef), sw.st.reach) and sw.lab_target(sdef) == sw.st
	lab.set_value("Sword", "damage", 77.0)
	var lab_copy: bool = is_equal_approx(sw.st.damage, 77.0) and not is_equal_approx(sdef.blade.damage, 77.0) and is_equal_approx(sw.st.cut_damage(1.0, 1.0), 77.0)
	lab.set_value("Sword", "damage", null)
	_check("sword: its numbers are its WeaponDef's BladeStats (your copy, how far it reaches too); the Lab edits your copy, not the file", from_file and lab_copy and is_equal_approx(sw.st.damage, sdef.blade.damage), [from_file, lab_copy, sw.st.damage])
	# A combo of one has no finisher, the third slash of four isn't one: the Lab's line over the settings (how many slashes
	# take out the usual enemy, how long that is) and what the recording calls each slash say so.
	var ttk = load("res://scripts/combat/time_to_kill.gd")
	var single: Resource = sdef.blade.duplicate()
	single.combo_hits = 1
	single.damage = ttk.health() / 4.0
	var says: String = single.lab_readout()
	var four: String = "running %s: 4 slashes, %.2f s" % [ttk.text(single.damage), 3.0 * single.swing_time + single.first_hit()]
	var combo0: int = sw.st.combo_hits
	var step0_was: int = sw.swing.step
	var move_was: String = sw.swing.move   # (a dive a check before this one left)
	sw.swing.move = ""
	sw.st.combo_hits = 4
	var names := []
	for i in 4:
		sw.swing.step = i
		names.append(sw.swing.label())
	sw.st.combo_hits = combo0
	sw.swing.step = step0_was
	sw.swing.move = move_was
	_check("sword: with a combo of one no slash counts as the finisher in the Lab's line, and the recording names only the last of four \"overhead\"",
		says.contains(four) and single.first_hit() < single.hit_start and names == ["right", "left", "right", "overhead"], [says, four, names])
	# Its look and its poses are data: the model is scenes/weapons/models/sword.tscn (yours and a
	# friend's, this sword's own blade and edge colours), its holds come from sword_poses.tres.
	var piv: Node3D = sw.get_node("Pivot")
	var friend_sword: Node3D = sdef.make_friend_model()
	root.add_child(friend_sword)
	var fm = friend_sword.get_node_or_null("Muzzle")
	var pose_data: Resource = load("res://resources/weapons/sword/sword_poses.tres")
	var was_rest: Vector3 = pose_data.rest_pos
	var was_grip: int = sw.st.grip
	var was_hold: int = sw.st.hold
	sw.st.grip = 0
	sw.st.hold = 0
	pose_data.rest_pos = Vector3(0.5, -0.1, -0.7)
	var from_data: bool = sw.path.rest(0.0).hand.is_equal_approx(Vector3(0.5, -0.1, -0.7))
	pose_data.rest_pos = was_rest
	sw.st.grip = was_grip
	sw.st.hold = was_hold
	var edge_node := piv.find_child("Edge", true, false) as MeshInstance3D
	_check("sword: its model is the scene (the burning blade: its fire, the metal it lights, the guard's cells, the Muzzle at the tip; a friend's is the same), its own edge colour; its poses come from sword_poses.tres",
		piv.find_child("Grip", true, false) != null and sw.view.model.fires.size() == 1 and sw.view.model.iron.size() == 2 and sw.view.model.cells != null \
		and fm != null and is_equal_approx(fm.position.y, sw.path.blade_len) and friend_sword.scene_file_path == sw.view.model.scene_file_path and friend_sword.basis == Basis.IDENTITY and (friend_sword.transform * friend_sword.get_node("Hand").position).length() < 0.001 and edge_node != null and sw.view.model.edge == edge_node.material_override \
		and sw.view.model.blade == null and from_data, [piv.get_child_count(), fm != null, sw.path.blade_len, from_data, sw.view.model.fires.size(), sw.view.model.iron.size()])
	var keep_meter: float = sw.guard.meter
	sw.guard.meter = sw.st.guard_meter * 0.5
	sw.view._burn(sw.view.model, 0.0)
	var fire_slow := [sw.view.model.fires[0].get_instance_shader_parameter(&"life"), sw.view.model.cells.get_instance_shader_parameter(&"dark_count")]
	sw.guard.meter = sw.st.guard_meter
	sw.view._burn(sw.view.model, 1.0)
	var fire_fast := [sw.view.model.fires[0].get_instance_shader_parameter(&"life"), sw.view.model.cells.get_instance_shader_parameter(&"dark_count")]
	sw.guard.meter = keep_meter
	_check("sword: the fire in its blade smoulders while you are slow (Fire At Rest) and burns full at x2 damage; the guard's five cells go dark as the guard meter empties (half: 2 dark, full: none)",
		is_equal_approx(fire_slow[0], sw.st.fire_rest) and is_equal_approx(fire_slow[1], 2.0) and is_equal_approx(fire_fast[0], 1.0) and is_equal_approx(fire_fast[1], 0.0), [fire_slow, fire_fast])
	friend_sword.queue_free()
	# The old plain sword, picked as its Model: taken in hand, it's the one you hold, its blade in Blade Color, cutting at its own length.
	var burning_long: float = sw.path.blade_len
	sw.st.model = load("res://scenes/weapons/models/kept/sword_plain.tscn")
	sw.hands_changed(0, SWORD)
	var old_one = sw.view.model
	var old_one_ok: bool = old_one.scene_file_path == sw.st.model.resource_path and piv.get_child_count() == 1 and old_one.blade != null and old_one.blade.albedo_color == sw.st.blade_color \
		and is_equal_approx(sw.path.blade_len, old_one.muzzle().position.y) and sw.path.blade_len < burning_long and sw.hand_hold() == null
	await _frames(2)   # (drawn without a hand, a fire or cells of its own)
	sw.st.model = null
	sw.hands_changed(0, SWORD)
	_check("sword: another Model (the kept plain sword) is the one you hold, with its own length; none: the burning blade again",
		old_one_ok and sw.view.model.fires.size() == 1 and is_equal_approx(sw.path.blade_len, burning_long) and piv.get_child_count() == 1, [old_one_ok, burning_long, sw.path.blade_len, piv.get_child_count()])
	# In your hands: the grip / view knobs act on what's drawn, on top of every pose.
	var pose_xf := Transform3D(Basis(), Vector3(0.3, -0.3, -0.4))
	var as_posed: Transform3D = sw.view.shown(pose_xf)
	sw.st.reverse_grip = true
	var rev: Transform3D = sw.view.shown(pose_xf)
	sw.st.reverse_grip = false
	sw.st.blade_turn = 180.0
	var turned: Transform3D = sw.view.shown(pose_xf)
	sw.st.blade_turn = 0.0
	sw.st.grip_lean = 90.0
	var leaned: Transform3D = sw.view.shown(pose_xf)
	sw.st.grip_lean = 0.0
	sw.st.view_right = 0.1; sw.st.view_size = 1.5
	var placed: Transform3D = sw.view.shown(pose_xf)
	sw.st.view_right = 0.0; sw.st.view_size = 1.0
	_check("sword: Flip The Sword turns the blade end for end, edge still leading; View Right / Size move and grow it",
		as_posed == pose_xf and rev.basis.y.is_equal_approx(Vector3.DOWN) and rev.basis.x.is_equal_approx(Vector3.RIGHT) \
		and placed.origin.is_equal_approx(pose_xf.origin + Vector3(0.1, 0, 0)) and is_equal_approx(placed.basis.y.length(), 1.5), [rev.basis, placed])
	_check("sword: Blade Turn 180 puts the edge where the back was (the blade still points the same way); Grip Lean 90 leans it toward you",
		turned.basis.y.is_equal_approx(Vector3.UP) and turned.basis.x.is_equal_approx(Vector3.LEFT) and leaned.basis.y.is_equal_approx(Vector3.BACK), [turned.basis, leaned.basis])
	# The model hangs the right way round: its blade runs from the fist out to the tip (Muzzle), the handle the other way.
	var model: Node3D = load("res://scenes/weapons/models/sword.tscn").instantiate()
	var blade_mid: Vector3 = (model.get_node("Body") as Node3D).transform * (model.find_child("Blade") as MeshInstance3D).mesh.get_aabb().get_center()
	var grip_mid: Vector3 = (model.get_node("Body") as Node3D).transform * (model.find_child("Grip") as MeshInstance3D).mesh.get_aabb().get_center()
	var tip_y: float = (model.get_node("Muzzle") as Node3D).position.y
	model.free()
	_check("sword model: the blade points out of the fist toward its tip, the handle the other way (a model turned round looked like cutting with the wrong end)", blade_mid.y > 0.3 and tip_y > 0.9 and grip_mid.y < 0.0, [blade_mid, grip_mid, tip_y])
	player.respawn()
	var pad = _test_box(Vector3(300, -0.5, 0), Vector3(30, 1, 60))
	var tgt = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(tgt)
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	tgt.global_position = Vector3(300, 0, -2.0)
	var place := func(yaw: float) -> void:
		player.global_position = Vector3(300, 0.05, 0)
		player.rotation.y = yaw
		player.head.rotation.x = 0.0
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	place.call(0.0)
	g.player.arsenal.switch_to(SWORD)
	await _frames(int(g.player.arsenal.swap_time * 60.0) + 6)
	await process_frame
	_check("swap to sword: gun hides, blade shows", g.player.arsenal.weapon == SWORD and not g.view.visible and sw.view.pivot.visible and g.player.arsenal.held_stats() == null)
	# The Lab pauses the game while open: the blade still shows a change at once (nothing else moves on).
	paused = true
	sw.st.reverse_grip = true
	for i in 3:
		await process_frame
	var paused_flip: bool = sw.view.pivot.transform.basis.y.dot(sw.view.pose.basis.y) < -0.9
	var held_still: float = sw.swing.time
	sw.st.reverse_grip = false
	paused = false
	await process_frame
	_check("sword: paused (the Lab open), the blade still shows a hold change at once (the gun stands still)", paused_flip and sw.process_mode == Node.PROCESS_MODE_ALWAYS and player.gun.process_mode == Node.PROCESS_MODE_INHERIT,
		[paused_flip, sw.process_mode, player.gun.process_mode, held_still])
	var hud = get_first_node_in_group("hud")
	if hud != null:
		await process_frame
	if hud != null:
		await _own_crosshair_check(player, sw, g, hud)
		await _sword_crosshair_checks(player, sw, hud)
	# Count speed once: moves that are speed get no bonus on top; skill moves keep theirs; one cap on the total.
	var once: bool = sw.move_bonus("dash") == 1.0 and sw.move_bonus("sweep") == 1.0 and sw.move_bonus("plunge") == 1.0 \
		and sw.move_bonus("grapple", false, true) == sw.st.grapple_strike_mult and sw.move_bonus("", true) == sw.st.finisher_mult
	sw.st.count_speed_once = false
	var stacked: bool = sw.move_bonus("dash") == sw.st.dash_slash_mult and sw.move_bonus("plunge") == sw.st.plunge_mult
	sw.st.count_speed_once = true
	var capped: bool = is_equal_approx(sw.st.cut_damage(3.0, sw.st.grapple_strike_mult, true), sw.st.damage * sw.st.max_total) \
		and is_equal_approx(sw.st.cut_damage(1.0, 1.0), sw.st.damage)
	var mt: float = sw.st.max_total
	sw.st.max_total = 0.0
	capped = capped and sw.st.cut_damage(3.0, sw.st.grapple_strike_mult, true) > sw.st.damage * mt
	sw.st.max_total = mt
	_check("sword damage: speed counts once (off = the old stacking), one cap on the total", once and stacked and capped, [once, stacked, capped])
	_check("sword glow: cyan, orange at x2, gold at x3", sw.top_heat(2.0) == 0.0 and sw.top_heat(3.0) == 1.0 \
		and sw.glow_color(1.0) == sw.st.edge_color and sw.glow_color(2.0) == sw.st.hot_color and sw.glow_color(3.0) == sw.st.top_color)
	var slash_dmg := func() -> float:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw.swing.length * 60.0) + 4)
		await _hitstop_over()
		await _frames(int(sw.st.combo_window * 60.0) + 4)   # let the combo lapse
		return h0 - tgt.health.health
	sw._peak = 0.0
	var still: float = await slash_dmg.call()
	_check("standing slash hits what's in front", still > 0.0, still)
	place.call(0.0)
	player.momentum.speed_memory = 0.35   # (long enough for the slash to have it)
	sw._peak = player.momentum.x2_speed   # as if you'd just dashed
	var fast: float = await slash_dmg.call()
	_check("a fast slash hits much harder", fast > still * 2.5, "%.1f vs %.1f" % [fast, still])
	place.call(PI)
	sw._peak = 0.0
	var behind: float = await slash_dmg.call()
	_check("nothing behind you gets cut", behind == 0.0, behind)
	# Combo: right, back across, overhead finisher; a pause starts it over.
	place.call(0.0)
	var steps: Array = []
	for i in 3:
		sw.slash()
		steps.append(sw.swing.step)
		await _frames(int(sw.swing.length * 60.0) + 2)
		await _hitstop_over()
	_check("combo: 0, 1, finisher", steps == [0, 1, 2] and sw.swing.is_finisher(), steps)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	sw.slash()
	_check("combo starts over after a pause", sw.swing.step == 0, sw.swing.step)
	await _frames(int(sw.st.hit_end * 60.0))
	await _hitstop_over()
	var view: Vector3 = player.camera.swing_view
	_check("the view rolls with the cut", absf(view.z) > 0.01, view)
	await _frames(int(sw.swing.length * 60.0) + int(sw.st.combo_window * 60.0) + 6)
	await _hitstop_over()
	view = player.camera.swing_view
	_check("...and settles back after it", view.length() < 0.002, view)
	# A slash that meets only a wall bounces off it: the cut ends early, the blade rebounds.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)
	var wall = _test_box(Vector3(300, 1.5, -1.6), Vector3(4, 3, 0.3))
	await _frames(3)
	var clang := [false]
	sw.clanged.connect(func() -> void: clang[0] = true, CONNECT_ONE_SHOT)
	sw.slash()
	for i in int(sw.swing.length * 60.0):
		await physics_frame
		if clang[0]:
			break
	_check("a wall bounces the blade back (cut ends early)", clang[0] and not sw.swinging() and sw.since_swing < sw.swing.length and sw.view.action != null, [clang[0], sw.since_swing])
	wall.queue_free()
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	tgt.global_position = Vector3(300, 0, -2.0)
	# Lunge: out of reach but in lunge range, straight ahead -> carried in, and it connects.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -5.4)
	await _frames(3)
	var z0: float = player.global_position.z
	var lunge_hit: float = await slash_dmg.call()
	_check("lunge carries you in and connects", player.global_position.z < z0 - 1.0 and lunge_hit > 0.0, "moved %.2f, dmg %.1f" % [z0 - player.global_position.z, lunge_hit])
	tgt.global_position = Vector3(330, 0, 0)   # (no one to lunge at)
	# Slash Step: a slash at no one steps you forward (Slash Step metres, flat, speed unchanged);
	# not off a ledge, not at 0, and a lunge takes its place when someone is in your aim.
	var stepped := func(z: float) -> Array:
		await _frames(int(sw.st.combo_window * 60.0) + 6)
		place.call(0.0)
		player.global_position.z = z
		await _frames(3)
		var at: Vector3 = player.global_position
		sw.slash()
		var v_max := 0.0
		for i in int(sw.swing.length * 60.0) + 2:
			await physics_frame
			v_max = maxf(v_max, Vector2(player.velocity.x, player.velocity.z).length())
		await _hitstop_over()
		return [at.z - player.global_position.z, absf(player.global_position.x - at.x), v_max]
	var step_open: Array = await stepped.call(0.0)
	var step_ledge: Array = await stepped.call(-29.6)
	var step0: float = sw.st.slash_step
	sw.st.slash_step = 0.0
	var step_off: Array = await stepped.call(0.0)
	sw.st.slash_step = step0
	_check("slash step: a slash at no one steps you Slash Step forward, flat, at no speed; not off a ledge; 0 = no step",
		absf(step_open[0] - sw.st.slash_step) < 0.1 and step_open[1] < 0.02 and step_open[2] < 0.5 and absf(step_ledge[0]) < 0.05 and absf(step_off[0]) < 0.02,
		[step_open, step_ledge, step_off])
	# You die in the middle of a lunge, or of that step: your body stops and leaves the physics (the arenas
	# switch it off), so the pull ends with it. (It went on, an error a frame: run_smoke fails on those.)
	var died_mid := func(z: float) -> Array:
		await _frames(int(sw.st.combo_window * 60.0) + 6)
		place.call(0.0)
		tgt.global_position = Vector3(300, 0, z) if z < 0.0 else Vector3(330, 0, 0)
		await _frames(3)
		sw.slash()
		await physics_frame
		var seen: Array = [sw.swing.lunge_left > 0.0, sw.swing.step_left > 0.0]
		player.process_mode = Node.PROCESS_MODE_DISABLED
		var at: Vector3 = player.global_position
		await _frames(3)
		seen.append_array([sw.swing.lunge_left <= 0.0 and sw.swing.step_left <= 0.0, player.global_position.is_equal_approx(at)])
		await _frames(int(sw.swing.length * 60.0) + 2)
		player.process_mode = Node.PROCESS_MODE_INHERIT
		await _hitstop_over()
		return seen
	var died_lunge: Array = await died_mid.call(-5.4)
	var died_step: Array = await died_mid.call(0.0)
	_check("sword: dying in the middle of a lunge or a slash step ends it", died_lunge == [true, false, true, true] and died_step == [false, true, true, true], [died_lunge, died_step])
	# Back at the spawn point with the lunge still on: it's over, it doesn't pull you off the spot.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -5.4)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	sw.slash()
	await _frames(2)
	var lunging: bool = sw.swing.lunge_left > 0.0 and player.global_position.z < -0.2
	player.respawn(Transform3D(Basis(), Vector3(300, 0.05, 0)))
	await _frames(20)
	_check("sword: coming back in the middle of a lunge leaves you on the spawn point, the slash over", lunging and not sw.swinging() and player.global_position.distance_to(Vector3(300, 0.05, 0)) < 0.1, [lunging, player.global_position])
	# Paused in the middle of a cut: the arc doesn't go on growing where the blade stands.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	sw.slash()
	for i in 20:
		await process_frame
		if sw.view.trail.points.size() >= 2:
			break
	paused = true
	await process_frame
	var arc: int = sw.view.trail.points.size()
	for i in 30:
		await process_frame
	var arc_after: int = sw.view.trail.points.size()
	paused = false
	_check("sword: paused in the middle of a cut, its arc stays as long as it was", arc >= 2 and arc_after == arc, [arc, arc_after])
	await _frames(int(sw.swing.length * 60.0) + 4)
	tgt.global_position = Vector3(300, 0, -2.0)
	# Guard vs a shot from the front, raised just in time: a PERFECT deflect.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)   # out of the way
	await _frames(int(sw.st.guard_rearm * 60.0) + 4)
	var proj = load("res://scripts/projectiles/projectile.gd").new()   # loaded, not named (see top)
	proj.velocity = Vector3(0, 0, 14)
	proj.damage = 12.0
	root.add_child(proj)
	proj.global_position = Vector3(300, 1.6, -9)
	var got := [0, false]
	sw.deflected.connect(func(n: int, perfect: bool) -> void:
		got[0] += n
		got[1] = perfect, CONNECT_ONE_SHOT)
	for i in 80:
		await physics_frame
		if not sw.guard.up and proj.global_position.distance_to(player.camera.global_position) < 5.0:
			sw.force_guard = true
		if got[0] > 0:
			break
	_check("guard deflects a shot in front, perfect when just raised", got[0] == 1 and got[1] and proj.is_parried and sw.guard.riposte_ready, got)
	_check("...and the blade flicks (a parry motion: its flick pose)", sw.view.action != null and sw.view.action.keys.size() > 1 and sw.view.action.keys[1].hand == sw.path.POSES.flick_pos, sw.view.action != null)
	await _hitstop_over()
	# Held guard (past the perfect window): body hits from the front are mostly blocked.
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "test")   # pushed toward +z: it came from in front
	_check("held guard blocks most of a hit from the front", is_equal_approx(player.health, player.max_health - 20.0 * (1.0 - sw.st.guard_block)), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, -1), "test")
	_check("...but not from behind", is_equal_approx(player.health, player.max_health - 20.0), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "lava")
	player.take_hit(20.0, Vector3(0, 0, 1), "duelist grab")
	_check("...and not lava or grabs", is_equal_approx(player.health, player.max_health - 40.0), player.health)
	# Lower, wait, raise and get hit at once: perfect body block.
	sw.force_guard = false
	await _frames(int(sw.st.guard_rearm * 60.0) + 4)
	sw.force_guard = true
	await _frames(2)
	player.health = player.max_health
	player.take_hit(30.0, Vector3(0, 0, 1), "test")
	_check("perfect guard takes nothing and readies a riposte", player.health == player.max_health and sw.guard.riposte_ready, player.health)
	await _hitstop_over()
	# Guard meter: each block uses up what it stopped, sounds like what it stopped (a shot, a
	# heavy hit, a blade) and moves the blade to another pose; a hit bigger than what's left
	# breaks it: the rest gets through, no guard or slash for a moment; lowered, it fills back.
	var kinds: Array = []
	var on_block := func(kind: String, _left: float) -> void: kinds.append(kind)
	sw.block_landed.connect(on_block)
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)
	sw.guard.meter = sw.st.guard_meter
	var poses: Array = [sw.guard._pose]
	for hit: Array in [[20.0, "test"], [30.0, "test"], [20.0, "Pal (sword)"]]:
		player.health = player.max_health
		player.take_hit(hit[0], Vector3(0, 0, 1), hit[1])
		poses.append(sw.guard._pose)
	sw.block_landed.disconnect(on_block)
	var used: float = sw.st.guard_meter - sw.guard.meter
	var moved := true
	for i in range(1, poses.size()):
		moved = moved and poses[i] != poses[i - 1]
	_check("guard meter: a block uses up what it stopped, each kind sounds its own (shot, heavy, blade), every block moves the blade to a new pose",
		is_equal_approx(used, 70.0 * sw.st.guard_block) and kinds == ["shot", "heavy", "cut"] and moved, [used, kinds, poses])
	await _hitstop_over()
	sw.guard.meter = 10.0
	player.health = player.max_health
	var broke := [false]
	sw.guard_broken.connect(func() -> void: broke[0] = true, CONNECT_ONE_SHOT)
	player.take_hit(40.0, Vector3(0, 0, 1), "test")
	var through: float = player.max_health - player.health
	await _hitstop_over()
	await _frames(2)
	var stays_down: bool = broke[0] and not sw.guard.up and sw.guard.broken()
	sw.slash()
	var no_slash: bool = not sw.swinging()
	await create_timer(sw.st.guard_break_time + 0.1).timeout
	await _frames(2)
	var back_up: bool = sw.guard.up and not sw.guard.broken()
	sw.force_guard = false
	await _frames(2)
	var m0: float = sw.guard.meter
	await create_timer(sw.st.guard_refill_delay + 0.3).timeout
	var refilled: bool = sw.guard.meter > m0 + sw.st.guard_refill * 0.15
	_check("guard meter: a hit bigger than what's left breaks it (the rest gets through), no guard or slash for a moment, then it comes back; lowered, it fills back up",
		is_equal_approx(through, 30.0) and stays_down and no_slash and back_up and refilled, [through, stays_down, no_slash, back_up, m0, sw.guard.meter])
	# Shots bouncing off it use it up too; the one that breaks it plays the break (no block
	# knock or block sound after it), and it and the rest get through.
	sw.guard.meter = sw.st.guard_meter
	sw.force_guard = true
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)
	var eye: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_basis.z
	var volley: Array = []
	for k in 3:
		var sp = load("res://scripts/projectiles/projectile.gd").new()
		sp.damage = 20.0
		root.add_child(sp)
		sp.global_position = eye + fwd * 1.5 + Vector3.RIGHT * (0.1 * k)
		volley.append(sp)
	sw.guard.meter = 20.0
	var after_break := [0]
	var broke2 := [false]
	var on_block2 := func(_kind: String, _left: float) -> void:
		if broke2[0]:
			after_break[0] += 1
	sw.block_landed.connect(on_block2)
	sw.guard_broken.connect(func() -> void: broke2[0] = true, CONNECT_ONE_SHOT)
	sw.guard._meet_shots()
	sw.block_landed.disconnect(on_block2)
	var bounced: int = volley.filter(func(p) -> bool: return p.is_parried).size()
	_check("guard meter: bounced shots use it up; the one that breaks it plays the break (no block after it) and it and the rest get through",
		broke2[0] and after_break[0] == 0 and sw.view.action.keys.size() == 4 and bounced == 1 and sw.guard.broken(), [broke2[0], after_break[0], sw.view.action.keys.size(), bounced])
	for sp in volley:
		sp.queue_free()
	await _hitstop_over()
	# A kit shot that can't be parried (the heavy orb) stops on a held guard instead of bouncing
	# back; a plain one still bounces; a perfect guard doesn't send the heavy one back either.
	await create_timer(sw.st.guard_break_time + 0.5).timeout
	sw.guard.meter = sw.st.guard_meter
	sw.force_guard = true
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)
	eye = player.camera.global_position
	fwd = -player.camera.global_basis.z
	var KS = load("res://scripts/projectiles/shot.gd")
	var mk := func(n: String, side: float):
		var k = KS.new()
		k.def = load("res://resources/enemies/shots/%s.tres" % n)
		k.spawn_at = eye + fwd * 1.5 + Vector3.RIGHT * side
		root.add_child(k)
		return k
	var heavy_k = mk.call("heavy", -0.2)
	var orb_k = mk.call("orb", 0.2)
	sw.guard._meet_shots()
	await _frames(1)
	var held_ok: bool = not is_instance_valid(heavy_k) and is_instance_valid(orb_k) and orb_k.is_parried
	if is_instance_valid(orb_k):
		orb_k.queue_free()
	sw.force_guard = false
	await _frames(int(sw.st.guard_rearm * 60.0) + 4)
	sw.force_guard = true
	await _frames(1)
	var heavy2 = mk.call("heavy", 0.0)
	var perfect_now: bool = sw.guard.perfect()
	var got_p := [false]
	sw.deflected.connect(func(_n: int, p: bool) -> void: got_p[0] = p, CONNECT_ONE_SHOT)
	sw.guard._meet_shots()
	await _frames(1)
	var perfect_ok: bool = perfect_now and not is_instance_valid(heavy2) and not got_p[0]
	_check("guard vs kit shots: one that can't be parried stops on the guard (held or perfect: never sent back, no perfect guard for it); a plain one bounces",
		held_ok and perfect_ok, [held_ok, perfect_now, got_p[0]])
	await _hitstop_over()
	# One that is already on you when the guard stops it is stopped for good: it doesn't fly on that tick (the guard paid twice, its blast went off).
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)
	var stops := []
	for near_you: float in [0.7, 1.6]:
		sw.guard.meter = sw.st.guard_meter
		player.health = player.max_health
		eye = player.camera.global_position
		fwd = -player.camera.global_basis.z
		var rock = KS.new()
		rock.def = load("res://resources/enemies/shots/rock.tres")
		rock.spawn_at = eye + fwd * near_you
		rock.velocity = -fwd * 17.0
		root.add_child(rock)
		var should: float = rock.damage_to_you() * clampf(sw.st.guard_block, 0.0, 1.0)
		var met_n := [0]
		var on_met := func(n: int, _p: bool) -> void: met_n[0] += n
		sw.deflected.connect(on_met)
		for i in 4:
			await physics_frame
			if met_n[0] > 0:
				break
		var paid: float = sw.st.guard_meter - sw.guard.meter
		await _frames(2)
		sw.deflected.disconnect(on_met)
		stops.append([met_n[0], snappedf(paid, 0.01), snappedf(should, 0.01), player.health == player.max_health, is_instance_valid(rock)])
	_check("guard vs kit shots: one that can't be parried is gone the moment the guard stops it, right up against you too: the guard pays once, its blast doesn't go off",
		stops.all(func(s: Array) -> bool: return s[0] == 1 and is_equal_approx(s[1], s[2]) and s[3] and not s[4]), stops)
	await _hitstop_over()
	# Enemy Damage counts for a shot stopped on the guard as it does for one that gets you.
	var FI = load("res://scripts/enemies/fighter/fighter.gd")
	await _frames(int(sw.st.guard_perfect_window * 60.0) + 4)   # (held: no perfect guard any more)
	var plain_guard: bool = sw.guard.up and not sw.guard.perfect()
	var cost := []
	for much: float in [0.5, 1.0, 2.0]:
		FI.damage_scale = much
		sw.guard.meter = sw.st.guard_meter
		var one = mk.call("orb", 0.0)
		sw.guard._meet_shots()
		cost.append((sw.st.guard_meter - sw.guard.meter) / (one.def.damage * sw.st.guard_block))
		one.queue_free()
	FI.damage_scale = 1.0
	_check("guard meter: a shot it stops uses it up by what that shot would do to you, Enemy Damage counted (x0.5, x1, x2)",
		plain_guard and is_equal_approx(cost[0], 0.5) and is_equal_approx(cost[1], 1.0) and is_equal_approx(cost[2], 2.0), [plain_guard, cost])
	await _frames(2)
	# Coming back (dying, a restart): the guard is whole again.
	sw.force_guard = false
	player.respawn()
	await _frames(2)
	_check("guard meter: coming back gives you a full, unbroken guard", is_equal_approx(sw.guard.meter, sw.st.guard_meter) and not sw.guard.broken(), [sw.guard.meter, sw.guard._broken_left])
	await _sent_back_checks(player, sw, tgt, place)
	sw.guard.meter = sw.st.guard_meter
	sw.force_guard = false
	await _frames(2)
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	sw._peak = 0.0
	sw.guard.riposte_ready = true
	sw.guard._riposte_left = 1.0
	var rip_mult: float = sw.st.riposte_mult
	var told := [0]   # (the style meter's RIPOSTE line hears this)
	var tell := func(w: StringName) -> void:
		if w == &"riposte":
			told[0] += 1
	player.did.connect(tell)
	var rip: float = await slash_dmg.call()
	var told_rip: int = told[0]
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	await slash_dmg.call()
	player.did.disconnect(tell)
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	sw._peak = 0.0
	sw.st.riposte_mult = 2.0
	sw.guard.riposte_ready = true
	sw.guard._riposte_left = 1.0
	var rip_double: float = await slash_dmg.call()
	sw.st.riposte_mult = rip_mult
	var rip_fast: float = sw.st.cut_damage(3.0, 1.0, true)
	_check("riposte: a cut like any other (your speed counts, nothing on top), and tells the style meter once (a plain slash after it doesn't); Riposte Damage 2 doubles it",
		rip_mult == 1.0 and absf(rip - still) < still * 0.1 and is_equal_approx(rip_fast, sw.st.cut_damage(3.0, 1.0)) and rip_double > still * 1.8 and not sw.guard.riposte_ready and told_rip == 1 and told[0] == 1,
		["%.2f vs %.2f, at 2: %.2f" % [rip, still, rip_double], rip_fast, told_rip, told[0]])
	_check("hits leave cut marks", sw.hits.marks_made > 0, sw.hits.marks_made)
	# The overhead finisher cuts a strip down the middle: a target off to the side is skipped.
	place.call(0.0)
	tgt.global_position = Vector3(302.3, 0, -1.8)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	var side_dmg: Array = []
	for i in 3:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw.swing.length * 60.0) + 2)
		await _hitstop_over()
		side_dmg.append(h0 - tgt.health.health)
	_check("combo cuts reach the side, the finisher's strip doesn't", side_dmg[0] > 0.0 and side_dmg[2] == 0.0, side_dmg)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	# Dash-slash, the old way (Dash Slash Style: held back): slash as the dash starts; the cut runs along the path.
	var dash_style: int = sw.st.dash_style
	sw.st.dash_style = 0
	place.call(0.0)
	tgt.global_position = Vector3(301.5, 0, -6.0)
	await _frames(2)
	var h_dash: float = tgt.health.health
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	var dash_move: String = sw.swing.move
	var held: bool = sw.swing.held_back()
	await _frames(3)
	var held_dmg: float = h_dash - tgt.health.health
	_check("dash cut: blade held back while dashing, nothing cut yet", held and sw.swing.held_back() and held_dmg == 0.0, [held, held_dmg])
	await _frames(int(sw.swing.length * 60.0) + 4)
	await _hitstop_over()
	_check("dash-slash: cuts along the dash path, at dash speed", dash_move == "dash" and h_dash - tgt.health.health > sw.st.damage * sw.st.dash_slash_mult * 1.5, "%s %.1f" % [dash_move, h_dash - tgt.health.health])
	sw.st.dash_style = dash_style
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	# Slide sweep: wide and low; it reaches beside / a little behind you, where a normal cut can't.
	place.call(0.0)
	sw._peak = 0.0
	tgt.global_position = Vector3(301.8, 0, 0.4)
	await _frames(2)
	var plain: float = await slash_dmg.call()
	place.call(0.0)
	sw._peak = 0.0
	player.sliding = true
	var sweep: float = await slash_dmg.call()
	var sweep_move: String = sw.swing.move
	player.sliding = false
	_check("slide sweep reaches beside you (a plain cut doesn't)", plain == 0.0 and sweep > 0.0 and sweep_move == "sweep", "%.1f / %.1f %s" % [plain, sweep, sweep_move])
	# Grapple strike: on the rope to it, it's a huge hit; flying in from afar, it waits till you're there.
	place.call(0.0)
	sw._peak = 0.0
	tgt.global_position = Vector3(300, 0, -2.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 0.5
	var strike: float = await slash_dmg.call()
	_check("grapple strike hits harder (its bonus on top of the rope speed)", sw.swing.move == "grapple" and strike > still * (sw.st.grapple_strike_mult - 0.1) and player.grapple.hooked_enemy() == null, "%.1f vs %.1f" % [strike, still])
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -8.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 2.0
	await _frames(2)
	sw.slash()
	var waiting: bool = sw._strike_wait > 0.0 and not sw.swinging()
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(3)
	_check("...flying in, it waits and strikes on arrival", waiting and sw.swinging() and sw.swing.move == "grapple", waiting)
	await _frames(int(sw.swing.length * 60.0) + 4)
	await _hitstop_over()
	player.grapple.consume_hook_punch()
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	# Plunge: in the air looking down, a slash dives blade-first; landing hits round you.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -1.6)
	player.global_position = Vector3(300, 6.0, 0)
	player.reset_physics_interpolation()
	player.head.rotation.x = -1.0
	await _frames(2)
	var h_pl: float = tgt.health.health
	sw.slash()
	var dove: bool = sw.swing.diving and player.slam.active()
	for i in 90:
		await physics_frame
		if not sw.swing.diving:
			break
	await _hitstop_over()
	_check("plunge: dives and hits hard on landing", dove and not sw.swing.diving and h_pl - tgt.health.health > sw.st.damage * sw.st.plunge_mult * 0.5, "%s %.1f" % [dove, h_pl - tgt.health.health])
	player.head.rotation.x = 0.0
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	await _sword_feel_checks(player, sw, tgt, place, slash_dmg)
	# Sword only: no guns at all; off again gives the guns back. Turning the sword off drops it.
	sw.st.sword_only = true
	_check("sword only: just the sword", g.player.arsenal.loadout() == [SWORD] and g.player.arsenal.weapon == SWORD, g.player.arsenal.loadout())
	sw.st.sword_only = false
	_check("sword only off: guns back", g.player.arsenal.loadout().has(RIFLE) and g.player.arsenal.loadout().has(SWORD))
	sw.st.enabled = false
	var W9 = load("res://scripts/weapons/weapons.gd")
	_check("sword off while held: the first one you still carry (the pistol) comes up", g.player.arsenal.weapon == W9.slot_of(&"pistol") and not g.player.arsenal.loadout().has(SWORD), g.player.arsenal.weapon)
	sw.st.enabled = true
	await process_frame
	await process_frame   # process_frame fires before the nodes' _process: wait one more
	_check("rifle back: gun model shows, blade hides", g.view.visible and not sw.view.pivot.visible)
	g.player.arsenal.set_weapon(RIFLE)
	tgt.queue_free()
	pad.queue_free()
	if is_instance_valid(proj):
		proj.queue_free()
	player.respawn()
	await _frames(5)


## The HUD names no weapon: it asks whoever works what you hold to draw its own crosshair and meters (WeaponHandler.draw_crosshair,
## draw_meter). Seen as it really draws: the sword's drawing is swapped for one that says where it was asked to draw what.
func _own_crosshair_check(player, sw, gun, hud) -> void:
	var asked := GDScript.new()   # (made here: the tests load before the game does)
	asked.source_code = "extends SwordHud\nvar drawn := {}\nfunc draw_crosshair(on: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:\n\tdrawn[\"crosshair\"] = cv\n\tsuper(on, cv, c, outline)\nfunc draw_meter(cv: CanvasItem, c: Vector2, outline: Color) -> void:\n\tdrawn[\"meter\"] = cv\n\tsuper(cv, c, outline)\n"
	asked.reload()
	var was = sw.hud
	sw.hud = asked.new(sw)
	# What each answers (true: it drew its own, no plain cross), asked while the crosshair draws: only then may it be drawn on.
	var own := {}
	hud.crosshair.draw.connect(func() -> void:
		own["sword"] = sw.draw_crosshair(hud, hud.crosshair, hud.crosshair.middle(), Color.BLACK)
		own["gun"] = gun.draw_crosshair(hud, hud.crosshair, hud.crosshair.middle(), Color.BLACK)
		sw.hud.drawn.erase("crosshair"), CONNECT_ONE_SHOT)   # (that was us: the HUD's own drawing comes after this)
	await process_frame
	await process_frame
	var drawn: Dictionary = sw.hud.drawn
	sw.hud = was
	_check("sword crosshair: its file says its own, and the HUD has it draw that on the crosshair and its guard meter on the rings; a gun has none of its own; the hook is asked for its ring",
		hud.crosshair.style() == 3 and drawn == {"crosshair": hud.crosshair, "meter": hud.gauges} and own == {"sword": true, "gun": false}
		and hud.gauges.drawers() == [sw, player.grapple], [hud.crosshair.style(), drawn, own, hud.gauges.drawers()])


## Enemy shots the sword sends back: they aim themselves by the sword's own Sent Back Aim Assist (the punch's changes nothing), and a
## slashed one does Slashed Shot Damage, or Deflected Shot Damage if that is higher.
func _sent_back_checks(player, sw, tgt, place: Callable) -> void:
	var lab = root.get_node("Lab")
	var got := {}
	for c: Array in [["slash", "slash", {}], ["slash, strict", "slash", {"send_back_aim": 0.999}], ["guard", "guard", {}], ["guard, strict", "guard", {"send_back_aim": 0.999}],
			["slash x5", "slash", {"cut_shot_damage": 5.0}], ["slash x1, block x3", "slash", {"cut_shot_damage": 1.0, "deflect_damage_mult": 3.0}]]:
		for k: String in c[2]:
			lab.set_value("Sword", k, c[2][k])
		lab.set_value("Melee", "parry_aim_assist", 0.0 if String(c[0]).ends_with("strict") else 1.0)   # (never the sword's)
		await _frames(40)   # (the last slash is over, the guard can be perfect again)
		place.call(0.0)
		tgt.global_position = Vector3(300, 0, 0) + Vector3(0, 0, -12).rotated(Vector3.UP, deg_to_rad(-10.0))
		var shot = load("res://scripts/projectiles/projectile.gd").new()
		shot.velocity = Vector3(0, 0, 4)
		shot.damage = 10.0
		root.add_child(shot)
		shot.global_position = Vector3(300, 1.6, -2.2)
		if c[1] == "slash":
			sw.slash()
		else:
			sw.force_guard = true
		await _until(func() -> bool: return not is_instance_valid(shot) or shot.is_parried, 30)
		sw.force_guard = false
		if is_instance_valid(shot) and shot.is_parried:
			var way: Vector3 = shot.velocity.normalized()
			got[c[0]] = ["at it" if way.dot((load("res://scripts/combat/combat.gd").center(tgt) - shot.global_position).normalized()) > 0.995 else "ahead" if way.dot(-player.camera.global_basis.z) > 0.995 else "?", snappedf(shot.damage, 0.1)]
			shot.queue_free()
		for k: String in c[2]:
			lab.set_value("Sword", k, null)
		lab.set_value("Melee", "parry_aim_assist", null)
	await _hitstop_over()
	await _frames(60)   # (the last slash's combo is over)
	_check("sword: shots it sends back (a slash, a perfect guard) aim themselves by its own Sent Back Aim Assist, not by the punch's",
		got.size() == 6 and got["slash"][0] == "at it" and got["guard"][0] == "at it" and got["slash, strict"][0] == "ahead" and got["guard, strict"][0] == "ahead", got)
	_check("sword: a slashed shot does Slashed Shot Damage (x2 as it comes), or Deflected Shot Damage if that is higher",
		got.size() == 6 and got["slash"][1] == 20.0 and got["slash x5"][1] == 50.0 and got["slash x1, block x3"][1] == 30.0, got)


## Its crosshair: the small cross, no curves; the curves come with their switch, each setting
## changes only its own thing, and they open up with your speed's damage.
func _sword_crosshair_checks(player, sw, hud) -> void:
	var lab: Node = root.get_node("Lab")
	var sword: Object = sw.st
	var fresh: bool = sword.crosshair == 4 and not sword.curves
	var needs: Dictionary = sword.lab_needs()
	var mine := []
	for p: Dictionary in sword.get_property_list():
		if String(p.name).begins_with("curves_"):
			mine.append(p.name)
	var fades := {curves = [true], curves_always = [false]}
	var more := {"curves_fade_after": fades, "curves_fade_in": fades, "curves_fade_out": fades, "curves_empty_color": {curves = [true], curves_fill = [true]}}
	var hidden: bool = mine.size() == 15 and mine.all(func(p: String) -> bool: return needs.get(p) == more.get(p, {curves = [true]}) and lab.knob_doc("Sword", p) != "")
	lab.set_value("Sword", "curves", true)
	var was_v: Vector3 = player.velocity
	var at := func(s: float) -> Dictionary:
		sw._peak = 0.0
		player.velocity = Vector3(s, 0, 0)
		var k = sw.hud.curves()
		return {radius = k.radius, width = k.width, span = k.span, turn = k.turn, full = k.full}
	var slow: Dictionary = at.call(0.0)
	var dash: Dictionary = at.call(player.momentum.x2_speed)
	var top: Dictionary = at.call(player.momentum.x3_speed)
	var opens: bool = is_equal_approx(slow.radius, 13.0) and is_equal_approx(slow.width, 2.0) and dash.radius > slow.radius + 3.0 \
		and is_equal_approx(top.radius, 24.0) and is_equal_approx(top.width, 4.5)
	var only := []
	for c: Array in [["curves_distance", 30.0, "radius"], ["curves_spread", 0.0, "radius"], ["curves_length", 40.0, "span"], ["curves_thickness", 5.0, "width"], ["curves_thicker", 0.0, "width"], ["curves_turn", 90.0, "turn"]]:
		lab.set_value("Sword", c[0], c[1])
		var now: Dictionary = at.call(player.momentum.x3_speed)
		for k: String in top:
			if is_equal_approx(now[k], top[k]) == (k == c[2]):
				only.append([c[0], k, top[k], now[k]])
		lab.set_value("Sword", c[0], null)
	# The combo's dots: gone as it comes; switched on, they show for a slash and a moment after.
	var since_was: float = sw.since_swing
	var dots := []
	for on: bool in [false, true]:
		lab.set_value("Sword", "combo_dots", on)
		for since: float in [0.1, 9.0]:
			sw.since_swing = since
			dots.append(sw.hud.dots_show())
	sw.since_swing = since_was
	lab.set_value("Sword", "combo_dots", null)
	_check("sword crosshair: Combo Dots off as it comes; on = they show while you slash and a moment after", dots == [false, false, true, false]
		and not sword.combo_dots and lab.knob_doc("Sword", "combo_dots") != "", dots)
	# Like the health and dash ring: filling up, and showing only for a moment when the damage changes.
	var whole: float = at.call(player.momentum.x2_speed).full
	lab.set_value("Sword", "curves_fill", true)
	var fills := []
	for s: float in [0.0, player.run_speed, player.momentum.x2_speed, player.momentum.x3_speed]:
		fills.append(snappedf(at.call(s).full, 0.01))
	var fill_ok: bool = whole == 1.0 and fills == [0.0, 0.0, 0.5, 1.0]
	var seen := [sw.hud.curves_seen(hud)]   # (always, as it comes)
	lab.set_value("Sword", "curves_always", false)
	at.call(0.0)
	sw.hud.curves_seen(hud)
	hud._clock += 20.0
	seen.append(sw.hud.curves_seen(hud))   # nothing changed for long: gone
	at.call(player.run_speed)
	seen.append(sw.hud.curves_seen(hud))   # (up to running the damage bonus hasn't begun: still gone)
	at.call(player.momentum.x2_speed)
	seen.append(sw.hud.curves_seen(hud))   # the damage went up: there
	hud._clock += sword.curves_fade_after - 0.1
	seen.append(sw.hud.curves_seen(hud))   # still there
	hud._clock += 0.1 + sword.curves_fade_out + 0.1
	seen.append(sw.hud.curves_seen(hud))   # the same speed for longer than that: gone
	# After a dash: speed lost on the way down doesn't start the time again (they stayed, empty, long after the ring was gone).
	at.call(0.0)
	sw.hud.curves_seen(hud)
	at.call(player.momentum.x3_speed)
	var drop := [sw.hud.curves_seen(hud)]
	var step: float = (sword.curves_fade_after + sword.curves_fade_out + 0.1) / 10.0
	for i in 10:
		hud._clock += step
		at.call(player.momentum.x3_speed * (1.0 - (i + 1) / 10.0))
		drop.append(snappedf(sw.hud.curves_seen(hud), 0.1))
	var drop_ok: bool = drop[3] == 1.0 and drop[-1] == 0.0
	var fade_ok: bool = seen == [1.0, 0.0, 0.0, 1.0, 1.0, 0.0]
	# Their own fade in and out; the ring keeps the HUD's.
	lab.set_value("Sword", "curves_fade_in", 0.4)
	lab.set_value("Sword", "curves_fade_out", 2.0)
	at.call(0.0)
	sw.hud.curves_seen(hud)
	hud._clock += 20.0
	sw.hud.curves_seen(hud)
	at.call(player.momentum.x3_speed)
	var ring_was: Variant = hud._changed.get("ring_dash")
	hud.note("ring_dash")
	var own := []   # [the curves, the ring's dashes]
	for wait: float in [0.0, 0.2, 0.2, sword.curves_fade_after - 0.4, 1.0, 1.1]:   # (0, 0.2 and 0.4 s in; the time up; 1 s later; gone)
		hud._clock += wait
		own.append([snappedf(sw.hud.curves_seen(hud), 0.01), snappedf(hud.shown("ring_dash", sword.curves_fade_after), 0.01)])
	if ring_was != null:
		hud._changed["ring_dash"] = ring_was
	else:
		hud._changed.erase("ring_dash")
	for p: String in ["curves_fade_in", "curves_fade_out"]:
		lab.set_value("Sword", p, null)
	var own_ok: bool = own.map(func(o: Array) -> float: return o[0]) == [0.0, 0.5, 1.0, 1.0, 0.5, 0.0] and own.map(func(o: Array) -> float: return o[1]) == [1.0, 1.0, 1.0, 1.0, 0.0, 0.0]
	_check("sword crosshair: the curves' own Fade In and Fade Out times: they come and go by them, the ring still by the HUD's", own_ok, own)
	player.velocity = was_v
	sw._peak = 0.0
	await process_frame   # (drawn once with them on)
	for p: String in ["curves", "curves_fill", "curves_always"]:
		lab.set_value("Sword", p, null)
	_check("sword crosshair: the curves like the health ring: Fill Up fills them from running to top-speed damage (off: whole); Always Show off = only for Fade After seconds when the damage goes up (losing speed doesn't keep them longer)",
		fill_ok and fade_ok and drop_ok and sword.curves_always and not sword.curves_fill, [whole, fills, seen, drop])
	_check("sword crosshair: the small cross and no curves; their switch brings them, they open and thicken with your speed's damage, each setting changes one thing, and shows only with the switch on",
		fresh and hidden and opens and only.is_empty() and not sword.curves, [fresh, hidden, mine.size(), opens, slow, dash, top, only])


## A slash that is this cut (SwordPath.Cut; a flick's starts on `steer`), to ask the sword's path where its blade goes.
func _a_cut(sw, cut: int, steer := Vector3.RIGHT) -> RefCounted:
	var s = load("res://scripts/weapons/sword/sword_swing.gd").new(sw.path, {3: "sweep", 4: "dash", 5: "grapple"}.get(cut, ""), {1: 1, 2: sw.st.combo_hits - 1}.get(cut, 0))
	s.steered = cut == 6
	s.steer = steer
	return s


# Swing Style lines (the default): each cut one clean arc, edge first, crossing the crosshair along
# its angle; Cut Time, Speed Curve, Cut Distance, Hand Move and Follow Through each change it.
func _lines_checks(player, sw) -> void:
	# Each slash's tip, as drawn, stays on its line through the middle of the screen (the plane through
	# your eye along it) and crosses the crosshair partway: as held, and held every odd way at once.
	var odd := {grip_tilt = 40.0, grip_lean = 30.0, blade_turn = 90.0, view_right = 0.2, view_down = -0.1, view_roll = 20.0, view_size = 1.3, hand_move = 0.4}
	var off := 0.0
	var miss := 0.0
	for hold: Dictionary in [{}, odd]:
		var was := {}
		for key: String in hold:
			was[key] = sw.st.get(key)
			sw.st.set(key, hold[key])
		for i in [0, 1, 2]:
			var s = _a_cut(sw, i)
			var n: Vector3 = sw.path.screen_line(s).cross(Vector3.FORWARD)
			for j in 11:
				var tip: Vector3 = sw.view.shown(sw.path.pose(s, j / 10.0).transform(), 0.0, 1.0) * Vector3(0, sw.path.blade_len, 0)
				off = maxf(off, absf(tip.dot(n)))
			var at: Vector3 = sw.view.shown(sw.path.pose(s, sw.path.before_crosshair(i)).transform(), 0.0, 1.0) * Vector3(0, sw.path.blade_len, 0)
			miss = maxf(miss, Vector2(at.x, at.y).length() / -at.z)
		for key: String in was:
			sw.st.set(key, was[key])
	var flat := off < 0.005
	var aim := miss < 0.01
	# The lines are clock hours: First Slash Line from 3 to 9 starts at the right; a flick 20 degrees off
	# straight up snaps to the nearest half hour (15 degrees).
	sw.st.cut1_line = 6
	var right: Vector3 = sw.path.screen_line(_a_cut(sw, 0))
	sw.st.cut1_line = 5
	var snapped: Vector3 = sw.path.screen_line(_a_cut(sw, 6, Vector3(sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0)), 0.0)))
	_check("lines: a slash's tip stays on its clock line through the crosshair however the sword is held (tilt, lean, turn, moved, rolled, bigger); a flick snaps to a half hour", flat and aim and right.is_equal_approx(Vector3.RIGHT) and snapped.is_equal_approx(Vector3(sin(PI / 12.0), cos(PI / 12.0), 0.0)), [off, miss, right, snapped])
	sw.swing.step = 0
	sw.slash()
	var window: float = sw.swing.cuts_till() - sw.swing.cuts_from()
	var want: float = sw.st.cut_time * sw.swing.length / sw.st.swing_time
	sw.swing.time = -1.0
	_check("lines: it cuts for Cut Time", is_equal_approx(window, want), [window, want])
	# In the game, at a steep Grip Tilt: the edge leads in every frame of the cut.
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	var tilt: float = sw.st.grip_tilt
	sw.st.grip_tilt = 56.0
	sw.st.view_roll = 20.0
	var lead := 0
	var trail := 0
	var astray := 0.0
	for c in 3:
		sw.slash()
		var last := Vector3.INF
		while sw.swinging() and sw.swing.time <= sw.swing.cuts_till():
			var cutting: bool = sw.swing.time >= sw.swing.cuts_from()   # (this frame draws the cut, not the trip to its start)
			await process_frame
			if cutting:
				var local: Vector3 = sw.view.pivot.transform * Vector3(0, sw.path.blade_len, 0)
				astray = maxf(astray, absf(local.dot(sw.path.screen_line(sw.swing).cross(Vector3.FORWARD))))
			var g: Transform3D = sw.view.pivot.global_transform
			var tip: Vector3 = g * Vector3(0, sw.path.blade_len * 0.7, 0)
			if last != Vector3.INF and (tip - last).length() > 0.01:
				if (tip - last).normalized().dot(g.basis.x.normalized()) > 0.3:
					lead += 1
				else:
					trail += 1
			last = tip
		await _frames(int(sw.st.combo_window * 30.0))
	sw.st.grip_tilt = tilt
	sw.st.view_roll = 0.0
	_check("lines: in the game the edge leads through every cut and the tip stays on its line, even at Grip Tilt 56 and View Roll 20", lead >= 6 and trail == 0 and astray < 0.01, [lead, trail, astray])
	# Each knob changes what it says.
	var k_even: float = 0.0
	var k_curve: float = 0.0
	sw.slash()
	sw.swing.time = lerpf(sw.swing.cuts_from(), sw.swing.cuts_till(), 0.2)
	sw.st.speed_curve = 0.0
	k_even = sw.swing.along()
	sw.st.speed_curve = 1.0
	k_curve = sw.swing.along()
	sw.st.speed_curve = 0.6
	sw.swing.time = -1.0
	var hand0: Vector3 = sw.path.pose(_a_cut(sw, 0), 0.0).hand
	sw.st.hand_move = 0.4
	var hand_far: Vector3 = sw.path.pose(_a_cut(sw, 0), 0.0).hand
	sw.st.hand_move = 0.15
	var f0: Vector3 = sw.path.plane(_a_cut(sw, 3)).ahead
	sw.st.cut_distance = 2.4
	var f_far: Vector3 = sw.path.plane(_a_cut(sw, 3)).ahead
	sw.st.cut_distance = 1.4
	sw.swing.step = 0
	sw.slash()
	sw.swing.time = sw.swing.length * 0.99
	var ends := []
	for ft in [0.0, 0.3]:
		sw.st.follow_through = ft
		var e: float = sw.swing.cuts_till()
		var k: float = 1.0 + ft * sin(clampf((sw.swing.time - e) / maxf(sw.swing.length - e, 0.001), 0.0, 1.0) * PI * 0.5)
		ends.append(sw.path.pose(_a_cut(sw, 0), k).dir)
	sw.st.follow_through = 0.12
	sw.swing.time = -1.0
	_check("lines: Speed Curve (slow start), Hand Move (the fist starts further out), Cut Distance (the slide sweep crosses further out) and Follow Through (carries on) each change the cut",
		k_curve < k_even - 0.05 and hand_far.distance_to(hand0) > 0.1 and f_far.dot(f0) < 0.9999 and (ends[0] as Vector3).angle_to(ends[1]) > 0.3, [k_even, k_curve, hand_far - hand0, f_far, ends])
	await _frames(int(sw.st.combo_window * 60.0) + 6)


# How a cut feels (Sword > Feel): the snap swing, one-cut kills, flick-steered cuts, the reach glint,
# a dash that cuts each body as you pass it.
func _sword_feel_checks(player, sw, tgt, place: Callable, slash_dmg: Callable) -> void:
	# Snap and classic (and their Hand Path, Hold whip...) are still there to pick: these try snap.
	sw.st.swing_style = 1
	# Snap: the blade is fastest in the middle of the cut (where it crosses the crosshair), not at the start.
	sw.st.quick_cut = false
	sw.slash()
	var s: float = sw.st.hit_start * sw.swing.length / sw.st.swing_time
	var e: float = sw.st.hit_end * sw.swing.length / sw.st.swing_time
	var speeds: Array = []
	var prev := 0.0
	for i in 11:
		sw.swing.time = lerpf(s, e, i / 10.0)
		var k: float = sw.swing.along()
		if i > 0:
			speeds.append(k - prev)
		prev = k
	var fastest: int = speeds.find(speeds.max())
	_check("snap cut: coils back first, fastest mid-cut", sw.st.swing_style == 1 and sw.path.wound_up() < 0.0 and fastest >= 3 and fastest <= 6, [fastest, speeds.size()])
	# Quick cut: no coil, the blade crosses the crosshair within ~3 frames of the click.
	sw.st.quick_cut = true
	var cross_t := -1.0
	for i in 30:
		sw.swing.time = i * 0.004
		if sw.swing.along() >= sw.path.before_crosshair(0):
			cross_t = sw.swing.time
			break
	_check("quick cut: no coil, crosses the crosshair within 0.05 s", sw.path.wound_up() == 0.0 and cross_t > 0.0 and cross_t <= 0.05, cross_t)
	# Sway: the blade trails a turn (turning left, it drifts right, tip yawed right), drops behind a
	# jump, is pulled back by running; standing still with a still view it sits at rest.
	var sway = load("res://scripts/weapons/held_motion.gd")
	var turn: Array = sway.sway_target(Vector2(3.0, 0.0), Vector3.ZERO, sw.st.look_lag, sw.st.move_lean)
	var jump: Array = sway.sway_target(Vector2.ZERO, Vector3(0, 8.0, 0), sw.st.look_lag, sw.st.move_lean)
	var run: Array = sway.sway_target(Vector2.ZERO, Vector3(0, 0, -20.0), sw.st.look_lag, sw.st.move_lean)
	var still: Array = sway.sway_target(Vector2.ZERO, Vector3.ZERO, sw.st.look_lag, sw.st.move_lean)
	_check("sway: trails the look, drops on a jump, pulled back by speed, still at rest", turn[0].x > 0.01 and turn[1].y < -0.05 and jump[0].y < -0.02 and run[0].z > 0.03 and still[0] == Vector3.ZERO and still[1] == Vector3.ZERO, [turn, jump, run])
	_held_motion_checks(player)
	# Trailing hold: the fist leads; the blade starts streaming back behind you and has whipped
	# round to point ahead by the time it crosses the crosshair. Raised: no lag.
	var t_start: Vector3 = sw.path.pose(_a_cut(sw, 0), sw.path.wound_up()).dir
	var t_hit: Vector3 = sw.path.pose(_a_cut(sw, 0), sw.path.before_crosshair(0)).dir
	sw.st.hold = 0
	var r_start: Vector3 = sw.path.pose(_a_cut(sw, 0), sw.path.wound_up()).dir
	sw.st.hold = 1
	_check("trailing hold: blade trails back, whips ahead by the hit (raised: no lag)", t_start.z > 0.2 and t_hit.z < -0.5 and r_start.z < 0.0, [t_start, t_hit, r_start])
	# Through: the hands carry the handle across, right to left, passing the middle (out in front)
	# as the blade crosses the crosshair.
	var h0: Vector3 = sw.path.pose(_a_cut(sw, 0), 0.0).hand
	var hm: Vector3 = sw.path.pose(_a_cut(sw, 0), sw.path.before_crosshair(0)).hand
	var h1: Vector3 = sw.path.pose(_a_cut(sw, 0), 1.0).hand
	_check("through cut: the handle crosses the screen at arm's length", h0.x > 0.25 and absf(hm.x) < 0.12 and hm.z < -0.4 and h1.x < -0.2, [h0, hm, h1])
	# Near grip: at rest the hilt sits low and close, in the corner, like a gun's grip (far: out in front).
	sw.st.grip = 0
	var far_at: Vector3 = sw.path.rest(0.0).hand
	sw.st.grip = 1
	var near_at: Vector3 = sw.path.rest(0.0).hand
	_check("near grip: the hilt rests low and close in the corner (far: out in front)", near_at.y < far_at.y - 0.06 and near_at.z > far_at.z + 0.08, [near_at, far_at])
	# ...the same up and down: the overhead brings the handle down, the second cut and an upward
	# flick carry it up; the slide sweep and grapple strike travel too.
	var ys := []
	for c in [2, 1, 6, 3, 5]:
		var as_cut = _a_cut(sw, c, Vector3(0, -1, 0))
		ys.append([sw.path.pose(as_cut, 0.0).hand, sw.path.pose(as_cut, 1.0).hand])
	_check("through cut: down (overhead), up (second cut, flick up), the sweep and grapple strike travel", ys[0][0].y - ys[0][1].y > 0.4 and ys[1][1].y - ys[1][0].y > 0.25 and ys[2][1].y - ys[2][0].y > 0.4 and ys[3][0].x - ys[3][1].x > 0.4 and ys[4][0].distance_to(ys[4][1]) > 0.5, ys)
	# Far wind-up: a cut starting by the cocked rest is instant; one starting on the far side gets time.
	sw.swing.time = -1.0
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	var at_rest: Transform3D = sw.path.rest(0.0).transform()
	sw.view.pose = at_rest
	sw.swing.step = 2   # -> cut 0 (starts on the right, by the rest)
	sw.since_end = 0.0
	sw.slash()
	var near_wind: float = sw.swing.windup
	sw.view.pose = at_rest
	sw.slash()   # -> cut 1 (rises from low on the left)
	var far_wind: float = sw.swing.windup
	# Body dip: the view sinks into the cut, then comes back up.
	var dip_max := 0.0
	for i in 12:
		await process_frame
		dip_max = maxf(dip_max, player.camera.swing_dip)
	_check("far wind-up: instant from the cocked rest, a moment from the far side", near_wind < 0.01 and far_wind > 0.015 and far_wind <= sw.st.far_windup, [near_wind, far_wind])
	sw.swing.time = -1.0
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	sw.st.swing_style = 2
	await _lines_checks(player, sw)
	await _hitstop_over()
	await _frames(30)
	_check("body dip: the view sinks into a cut and comes back up", dip_max > 0.02 and player.camera.swing_dip < 0.005, [dip_max, player.camera.swing_dip])
	# Recovery under: on the way back to rest the blade passes below the view (no sweep across it).
	sw.view._end = sw.path.pose(_a_cut(sw, 0), 1.1)
	sw.since_end = sw.st.recover_time * 0.5
	sw.view.pose = Transform3D()
	await _frames(2)
	var mid_y: float = player.camera.unproject_position(sw.view.pivot.global_position).y - root.get_visible_rect().size.y   # (+: below the bottom of the screen)
	sw.since_end = 99.0
	_check("recovery: the blade drops out of view on the way back to rest (the hand below the bottom of the screen)", mid_y > 0.0, mid_y)
	# What dies in one cut is only the cut's damage, so your speed: standing still 9 health is left standing, running it isn't, 20 health is left standing by both.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	var cuts := []
	for c: Array in [[20.0, player.run_speed], [9.0, 0.0], [9.0, player.run_speed]]:   # (the one that dies last)
		tgt.health.max_health = c[0]
		tgt.health.health = c[0]
		place.call(0.0)
		sw._peak = c[1]
		cuts.append([snappedf(await slash_dmg.call(), 0.1), tgt.health.is_dead])
	_check("what dies in one cut goes by the cut's damage alone: 9 health of a running one, not of one standing still; 20 health of neither",
		cuts[0][0] > 9.0 and cuts[1][0] > 0.0 and cuts.map(func(c: Array) -> bool: return c[1]) == [false, false, true], cuts)
	tgt.health.revive()
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	# Steering: a flick to the right as you click: the cut starts on the left and runs right.
	place.call(0.0)
	await _frames(3)
	sw._turned = Vector2(20.0, 0.0)
	sw.slash()
	var steered: bool = sw.swing.cut() == 6 and sw.path.plane(sw.swing).side.x < -0.9
	sw.swing.time = -1.0
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	sw._turned = Vector2.ZERO
	sw.slash()
	var plain_cut: int = sw.swing.cut()
	_check("a mouse flick steers the cut its way; no flick, the combo cut", steered and plain_cut != 6, [steered, plain_cut])
	await _frames(int(sw.swing.length * 60.0) + 4)
	await _hitstop_over()
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	# Reach glint: something in cutting reach in front lights the edge; nothing there, it doesn't.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(10)
	var lit: bool = sw.in_reach
	tgt.global_position = Vector3(330, 0, 0)
	await _frames(10)
	_check("the edge glints when something is in reach", lit and not sw.in_reach, [lit, sw.in_reach])
	# Dash, held back: each body is cut as you pass it (blade still drawn), before the release.
	var dash_style: int = sw.st.dash_style
	sw.st.dash_style = 0
	place.call(0.0)
	tgt.global_position = Vector3(301.2, 0, -3.0)
	await _frames(2)
	var during := [false]
	sw.slashed.connect(func(_r) -> void: during[0] = sw.swing.held_back(), CONNECT_ONE_SHOT)
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	for i in 40:
		await physics_frame
		if not sw.swinging():
			break
	await _hitstop_over()
	_check("dash cut: each body is cut as you pass it", during[0], during)
	sw.st.dash_style = dash_style
	tgt.global_position = Vector3(330, 0, 0)
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	await _dash_through_checks(player, sw, place)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(int(sw.st.combo_window * 60.0) + 6)


# The dash cut with the blade going through with you: it sweeps across for the whole dash, no body stops you (one short
# freeze as it ends). From three in your way: slow motion, and what it kills stands until time snaps back, then all of
# it comes apart at once.
func _dash_through_checks(player, sw, place: Callable) -> void:
	_check("dash slash: the blade goes through with you (the default)", sw.st.dash_style == 1)
	var dash_were: Array = [player.dash.dash_speed, player.dash.dash_time]   # (the default dash is 3 m: too short for a group)
	player.dash.dash_speed = 60.0
	player.dash.dash_time = 0.15
	var none: Dictionary = await _dash_through(player, sw, place, 0)
	_check("dash slash, nobody there: the blade sweeps from one side to the other, then flicks; no freeze, no slow motion",
		none.first_side * none.last_side < 0.0 and none.flicked and none.slowest == 1.0, none)
	var one: Dictionary = await _dash_through(player, sw, place, 1)
	_check("dash slash, one: cut on the way through at full speed, it comes apart right away, one freeze after the dash",
		one.cut == 1 and one.dead == 1 and one.slow_frames == 0 and one.frozen_dashing == 0 and one.frozen > 0 and one.frozen <= 5 and one.gone_at.size() == 1 and one.gone_at[0] <= one.cut_at + 1, one)
	var many: Dictionary = await _dash_through(player, sw, place, 4)
	_check("dash slash, four: time drops to the set speed while you go through them, never a freeze on the way",
		many.cut == 4 and many.dead == 4 and many.slow_frames > 5 and many.frozen_dashing == 0, many)
	_check("dash slash, four: the dead stand until time snaps back, then all come apart in the same frame",
		many.most_standing >= 2 and many.gone_at.size() == 4 and many.gone_at.max() - many.gone_at.min() <= 1 and many.gone_slow == 0, many)
	_check("dash slash, four: full speed again when it's over", many.after == 1.0 and not root.get_node("Fx").slow_held(), many.after)
	sw.st.dash_together = false
	var each: Dictionary = await _dash_through(player, sw, place, 4)
	sw.st.dash_together = true
	_check("dash slash, Come Apart All At Once off: each comes apart as you cut it, still in slow motion", each.slow_frames > 5 and each.most_standing <= 1 and each.gone_slow >= 2, each)
	# Dash Back On Kill: one dash back for a dash slash that kills, however many; none if nothing dies. Off at first.
	var off_back: bool = not sw.st.dash_kill_refund and one.dashes_back == 0 and many.dashes_back == 0
	sw.st.dash_kill_refund = true
	var back: Array = []
	for how: Array in [[1, false], [4, false], [1, true], [0, false]]:   # [how many, too tough to die]
		var r: Dictionary = await _dash_through(player, sw, place, how[0], false, how[1])
		back.append([r.cut, r.dead, r.dashes_back])
	sw.st.dash_kill_refund = false
	_check("dash slash, Dash Back On Kill: off by default and gives nothing; on, one dash for one kill or four, none for a cut that doesn't kill or a miss",
		off_back and back == [[1, 1, 1], [4, 4, 1], [1, 0, 0], [0, 0, 0]], [off_back, back])
	sw.st.dash_slow = false
	var fast: Dictionary = await _dash_through(player, sw, place, 4)
	sw.st.dash_slow = true
	_check("dash slash, Slow Motion off: the same four at full speed", fast.cut == 4 and fast.slow_frames == 0, fast)
	# Put away in the middle of it: time is back at once, nobody is left standing cut.
	var swap: float = player.arsenal.swap_time
	player.arsenal.swap_time = 0.01
	var away: Dictionary = await _dash_through(player, sw, place, 4, true)
	_check("dash slash: the sword put away in the middle of the slow motion, time is back and nobody stands cut",
		away.slow_frames >= 5 and away.slow_frames < many.slow_frames / 2 and away.most_standing > 0 and away.after == 1.0 and away.standing_after == 0, away)
	player.arsenal.swap_time = swap
	# A dash cut's arc is a thin line; what the blade does next leaves its own full one again.
	var thin := []
	for after: String in ["perfect guard", "dive"]:
		await _dash_through(player, sw, place, 0)
		thin.append(sw.view.trail.thin)
		if after == "dive":
			player.global_position.y = 6.0
			player.head.rotation.x = -1.0
			await _frames(2)
			sw.slash()
			thin.append(sw.swing.diving)
		else:
			sw.guard._perfect()
		thin.append(sw.view.trail.thin)
		await _until(func() -> bool: return not sw.swing.diving and sw.view.action == null)
	player.head.rotation.x = 0.0
	sw.guard.reset()
	_check("dash slash: the perfect guard's flick and a dive after it leave a full arc, not its thin line", thin == [true, false, true, true, false], thin)
	player.dash.dash_speed = dash_were[0]
	player.dash.dash_time = dash_were[1]


## One dash slash through `n` enemies in a row, frame by frame.
func _dash_through(player, sw, place: Callable, n: int, put_away := false, tough := false) -> Dictionary:
	place.call(0.0)
	player.dash.charges = player.dash.max_charges()
	var fs: Array = []
	for i in n:
		fs.append(_spawn_fighter(Vector3(300.7 if i % 2 else 299.3, 0, -3.0 - 1.1 * i), {"max_health": 1000.0 if tough else 0.1, "tier": 0}))   # (0: a normal one; the dummy is a boss, and those never wait)
	await _frames(3)
	var out := {dashes_back = 0, cut = 0, cut_at = 999, dead = 0, slow_frames = 0, frozen = 0, frozen_dashing = 0, slowest = 1.0, most_standing = 0, gone_at = [], gone_slow = 0,
		first_side = 0.0, last_side = 0.0, flicked = false, after = 0.0, standing_after = 0}
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	player.dash.charges = 0.0   # (room for more than one to come back)
	var had := 0.0
	var gone := {}
	for i in 110:
		await process_frame
		var s: float = Engine.time_scale
		out.slowest = minf(out.slowest, s)
		out.dashes_back += roundi(player.dash.charges - had)   # (a whole one at once; the slow refill is far less a frame)
		had = player.dash.charges
		if s < 0.1:
			out.frozen += 1
			out.frozen_dashing += 1 if sw.swing.held_back() else 0   # (still on its way through)
		elif s < 0.9:
			out.slow_frames += 1
		if sw.swinging() and sw.swing.goes_through():
			var side: float = sw.path.dash(clampf(sw.swing.dash.place(), 0.0, 1.0)).dir.x
			if out.first_side == 0.0:
				out.first_side = side
			out.last_side = side
			out.flicked = out.flicked or sw.swing.dash.place() > 1.9
		out.cut = maxi(out.cut, sw.swing.hits)
		if out.cut > 0:
			out.cut_at = mini(out.cut_at, i)
		var standing := 0
		for k in n:
			var f = fs[k]
			if gone.has(k) or not is_instance_valid(f) or not f.health.is_dead:
				continue
			if f.get_node("Body").visible:
				standing += 1
			else:
				gone[k] = i
				out.gone_at.append(i)
				out.gone_slow += 1 if s > 0.1 and s < 0.9 else 0   # (the freeze as it ends is not the slow motion)
		out.most_standing = maxi(out.most_standing, standing)
		out.standing_after = standing
		if put_away and out.slow_frames == 5:
			player.arsenal.switch_to(0)
	out.after = Engine.time_scale
	out.dead = fs.filter(func(f: Variant) -> bool: return not is_instance_valid(f) or f.health.is_dead).size()
	if put_away:
		await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	for f: Variant in fs:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(int(sw.st.combo_window * 60.0) + 6)
	return out


# ---------------------------------------------------------------- the sword's moves, recorded
# Every kind of cut, the dive, the guard, frame by frame: where the hand and the tip are, which slash of the combo it is, how
# many it cut and how hard, how the view and the body go along. Kept in tests/golden/sword_traces.json: every run must match
# it, so tidying the sword can't change how it feels. After a change to it you meant, save them anew:
# bash tests/run_smoke.sh --only=swordtrace --record-traces.
const SWORD_TRACES := "res://tests/golden/sword_traces.json"


func _sword_trace_checks(player) -> void:
	var sw = player.sword
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	_test_box(Vector3(300, -0.5, 0), Vector3(60, 1, 80))
	player.buttons.always_read = true   # (the clicks below count without a mouse)
	# (No sway: its breathing goes on from whatever ran before.)
	var kept := {}
	var give := func(values: Dictionary) -> void:
		for k: String in values:
			if not kept.has(k):
				kept[k] = sw.st.get(k)
			sw.st.set(k, values[k])
	give.call({sway = false, cut_freeze = 0.055, dash_end_freeze = 0.055})   # (freezes that don't end right on a frame: which side of it they'd fall is chance)
	var traces := {}
	var click := func() -> void: sw._click_left = 0.05
	var dash := func() -> void: player.dash.start(Vector3.ZERO, Vector3.FORWARD)
	var hit := func(amount: float, from: Vector3) -> Callable: return func() -> void:
		seed(1)   # (a block's next pose is picked by chance)
		player.take_hit(amount, from, "test")
	var guard := func(on: bool) -> Callable: return func() -> void: sw.force_guard = on
	var combo := {2: click, 30: click, 58: click}
	traces["combo"] = await _sword_trace(player, combo, 100, [Vector3(0, 0, -2.0)])
	var fast := func() -> void:   # (Speed Swing: wider, more turn of the view)
		sw._peak = 40.0
		sw._peak_t = 0.0
		click.call()
	traces["combo at top speed"] = await _sword_trace(player, {2: fast, 30: fast, 58: fast}, 100, [Vector3(0, 0, -2.0)])
	traces["steered by a flick"] = await _sword_trace(player, {2: func() -> void:
		sw._turned = Vector2(20.0, 8.0)
		click.call()}, 35)
	traces["lunge"] = await _sword_trace(player, {2: click}, 35, [Vector3(0, 0, -5.4)])
	var wall := _test_box(Vector3(300, 1.5, -1.6), Vector3(4, 3, 0.3))
	traces["off a wall"] = await _sword_trace(player, {2: click, 24: click}, 50)
	wall.free()
	traces["slide"] = await _sword_trace(player, {2: func() -> void:
		player.sliding = true
		click.call()}, 30, [Vector3(1.6, 0, -1.6)])
	traces["dash, through them"] = await _sword_trace(player, {2: dash, 3: click}, 55, [Vector3(0.7, 0, -2.0), Vector3(-0.7, 0, -3.0)])
	give.call({dash_style = 0})
	traces["dash, held back"] = await _sword_trace(player, {2: dash, 3: click}, 55, [Vector3(0.7, 0, -2.0)])
	give.call({dash_style = 1})
	traces["on the hook"] = await _sword_trace(player, {2: func() -> void:
		player.grapple._punch_target = get_nodes_in_group("fighters").back()
		player.grapple._punch_t = 0.5
		click.call()}, 40, [Vector3(0, 0, -2.0)])
	traces["dive"] = await _sword_trace(player, {2: click}, 95, [Vector3(0, 0, -1.6)], 6.0)
	traces["guard"] = await _sword_trace(player, {2: guard.call(true), 4: hit.call(30.0, Vector3.BACK), 40: hit.call(20.0, Vector3.BACK), 60: hit.call(12.0, Vector3(1, 0, 0.5)), 80: hit.call(90.0, Vector3.BACK), 82: guard.call(false)}, 135)
	give.call({guard_look = 1})
	traces["guard, spun up"] = await _sword_trace(player, {2: guard.call(true), 30: guard.call(false)}, 60)
	give.call({guard_look = 0, swing_style = 1})
	traces["snap"] = await _sword_trace(player, combo, 100)
	give.call({swing_style = 0, quick_cut = false})
	traces["classic"] = await _sword_trace(player, combo, 100)
	for k: String in kept:
		sw.st.set(k, kept[k])
	player.buttons.always_read = false
	# Each has to be what it's called: the blade moved, how many it cut, which slashes of the combo there were.
	var cuts := {}
	var steps := {}
	var idle := []
	for k: String in traces:
		cuts[k] = traces[k].reduce(func(most: int, r: Array) -> int: return maxi(most, r[1]), 0)
		steps[k] = traces[k].reduce(func(most: int, r: Array) -> int: return maxi(most, r[0]), 0)
		if traces[k].all(func(r: Array) -> bool: return Vector3(r[6], r[7], r[8]).distance_to(Vector3(traces[k][0][6], traces[k][0][7], traces[k][0][8])) < 0.5):
			idle.append(k)
	_check("sword traces: every cut, the dive and the guard happened (the blade moved, the combo went to its third slash, whoever stood there was cut)",
		idle.is_empty() and [steps["combo"], steps["combo at top speed"], steps["snap"], steps["classic"]] == [2, 2, 2, 2] and cuts["combo"] == 1 and cuts["combo at top speed"] == 1 and cuts["lunge"] == 1 and cuts["slide"] == 1 and cuts["dash, through them"] == 2
		and cuts["dash, held back"] == 1 and cuts["on the hook"] == 1 and cuts["dive"] == 1 and cuts["off a wall"] == 0, [idle, steps, cuts])
	_compare_traces(SWORD_TRACES, traces, "swordtrace", "sword traces: every cut, the dive and the guard are exactly as recorded")


## One of them: `plan` = {frame: what happens then}, enemies standing at `foes` (from your feet), `up` metres above the floor (looking
## down). A row a frame: the slash of the combo, how many it has cut, the damage done, hand, tip, how the view turns, how far it sinks.
func _sword_trace(player, plan: Dictionary, frames: int, foes: Array = [], up := 0.0) -> Array:
	var sw = player.sword
	player.respawn()
	player.global_position = Vector3(300, 0.05, 0)
	player.rotation = Vector3.ZERO
	player.head.rotation.x = 0.0
	await _hitstop_over()
	var fs: Array = foes.map(func(at: Vector3): return _spawn_fighter(Vector3(300, 0, 0) + at, {"max_health": 1000.0, "tier": 0}))
	await _frames(90)   # (at rest, the combo forgotten)
	player.global_position = Vector3(300, 0.05 + up, 0)
	player.head.rotation.x = -1.0 if up > 0.0 else 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.dash.charges = player.dash.max_charges()
	sw._peak = 0.0
	sw.guard._strain_clock = 0.0   # (the tremble of a guard that is nearly through)
	var health := func() -> float: return fs.reduce(func(sum: float, f) -> float: return sum + f.health.health, 0.0)
	var full: float = health.call()
	var rows := []
	for i in frames:
		if plan.has(i):
			plan[i].call()
		await physics_frame
		var hand: Transform3D = sw.view.pivot.transform
		var lately: bool = sw.since_swing < 1.0   # (else that's still the one before this run)
		var row := [sw.swing.step if lately else 0, sw.swing.hits if lately else 0, snappedf(full - health.call(), 0.01)]
		for v: Vector3 in [hand.origin, hand * Vector3(0.0, sw.path.blade_len, 0.0), player.camera.swing_view]:
			row.append_array([snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)])
		row.append(snappedf(player.camera.swing_dip, 0.001))
		rows.append(row)
	player.sliding = false
	for f in fs:
		f.queue_free()
	return rows


## Reading your attacks (ThreatReader): a held aim counts, a quick one doesn't; a rail charge
## and a shot are seen at once; the master switch off = nobody reads you. (On the kit's test
## dummy, standing still; the old foes' hop and swerve checks are in legacy/tests/smoke/.)
func _threat_checks() -> void:
	var o := Vector3(700, 0, 0)
	var lvl = await _leap_level(o)
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	player.invulnerable = true
	var reader = player.threat
	var gun = player.gun
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var r = load("res://scenes/enemies/test_dummy.tscn").instantiate()
	r.brain_on = false   # a still target
	r.position = Vector3(-8, 0.05, -4)
	lvl.add_child(r)
	await _frames(20)   # (it lands)
	r.health.max_health = 100000.0
	r.health.health = 100000.0
	_put(player, o + Vector3(-8, 0.05, 8))
	_aim_at(player, _combat().center(r))
	await _frames(8)
	var early: int = reader.read(r)
	await _frames(20)
	var held: int = reader.read(r)
	player.rotation.y += 1.2
	await _frames(2)
	var away: int = reader.read(r)
	_check("reading: a held aim counts, a quick one doesn't, looking away ends it", (early & player.threat.AIM) == 0 \
		and (held & player.threat.AIM) != 0 and away == 0, [early, held, away])
	_aim_at(player, _combat().center(r))
	gun.set_physics_process(false)   # hold a charge without the mouse
	gun.charging = true
	await _frames(2)
	var charged: int = reader.read(r)
	gun.charging = false
	gun.set_physics_process(true)
	gun.shoot()
	await physics_frame
	var shot: int = reader.read(r)
	await _frames(int(reader.flash_time * 60.0) + 3)
	_check("reading: a rail charge at it is seen at once, a shot flashes briefly", (charged & player.threat.CHARGE) != 0 \
		and (shot & player.threat.SHOT) != 0 and (reader.read(r) & player.threat.SHOT) == 0, [charged, shot, reader.read(r)])
	lab.set_value("Reading you", "enabled", false)
	for i in 30:
		_aim_at(player, _combat().center(r))
		await physics_frame
	var off_bits: int = reader.read(r)
	lab.set_value("Reading you", "enabled", null)
	_check("reading: off = no enemy reads you", off_bits == 0, off_bits)
	r.queue_free()
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	lvl.queue_free()
	await _frames(3)


## The sniper (key 4): from the hip it sprays wide; fully scoped it's dead on, standing,
## running or in the air. A scoped head hit takes out a 100-health target in one shot (x3), a body
## hit does its plain damage, and nothing goes through. After the shot the bolt works: you
## drop out of the scope, the casing flies as the bolt comes back, the gun can't fire again
## until the bolt is home, and holding aim puts you back in the scope.
func _sniper_checks(gun, hud_x) -> void:
	var player = gun.player
	var W = load("res://scripts/weapons/weapons.gd")
	var SNIPER: int = W.slot_of(&"sniper")
	root.get_node("Lab").set_value("Loadout", "steady_on_the_move", false)   # (the old spread on the move, behind its switch: the scope takes it all away)
	var pad := _test_box(Vector3(260, -0.5, 0), Vector3(20, 1, 80))
	var near = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	var behind = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(near)
	root.add_child(behind)
	near.health.max_health = 5.0
	near.health.health = 5.0
	behind.health.max_health = 100000.0
	behind.health.health = 100000.0
	near.global_position = Vector3(260, 0, -30)
	behind.global_position = Vector3(260, 0, -36)
	player.global_position = Vector3(260, 0.05, 0)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(5)
	gun.player.arsenal.switch_to(SNIPER)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var on_sniper: bool = gun.player.arsenal.weapon == SNIPER and gun.def().id == &"sniper" and gun.stats.bolt_action and gun.stats.magazine_size == 5 \
		and gun.stats.pierce == 0 and gun.stats.damage * gun.stats.head_mult >= 5.0
	await _frames(40)
	# From the hip: standing still settles tight, crouched and still tighter, moving is wild;
	# the steadiness builds over still_settle_time after you stop.
	var hip: float = gun.current_spread()
	Input.action_press("slide")   # (held while still: a crouch)
	await _frames(60)
	var hip_low: float = gun.current_spread()
	Input.action_release("slide")
	await _frames(40)
	Input.action_press("move_left")
	await _frames(40)
	var hip_run: float = gun.current_spread()
	Input.action_release("move_left")
	player.velocity = Vector3.ZERO
	await _frames(4)
	var hip_stopped: float = gun.current_spread()   # (just stopped: not settled yet)
	await _frames(50)
	var hip_ok: bool = absf(hip - 0.03) < 0.003 and absf(hip_low - 0.012) < 0.002 and hip_run >= 0.12 and hip_stopped > hip * 1.5
	player.global_position = Vector3(260, 0.05, 0)
	player.reset_physics_interpolation()
	await _frames(10)
	Input.action_press("aim")
	await _frames(int(gun.stats.ads_time * 60.0) + 6)
	var still: float = gun.current_spread()
	var scope_ok: bool = gun.aim_amount >= 0.95 and not gun.view.visible and hip_ok and still < 0.002 and hud_x.crosshair.style() == 2
	# Scoped, on the run and in the air: still dead on (the hip spread there is wide).
	Input.action_press("move_left")
	await _frames(30)
	var running: float = gun.current_spread()
	var run_raw: float = gun.spread.moving
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(12)
	var airborne: bool = not player.is_on_floor() and gun.spread.in_air > 0.03
	var flying: float = gun.current_spread()
	Input.action_release("move_left")
	for f in 120:
		if player.is_on_floor():
			break
		await physics_frame
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(260, 0.05, 0)
	player.reset_physics_interpolation()
	await _frames(40)
	var run_ok: bool = run_raw > 0.005 and running < 0.0001 and airborne and flying < 0.0001
	# A scoped head shot: one shot, one kill; nothing behind it is touched.
	var results := []
	var grab := func(r: HitResult) -> void: results.append(r)
	player.hit_confirmed.connect(grab)
	var sfx = root.get_node("Sfx")
	var sfx_was: bool = sfx.enabled
	sfx.enabled = true
	sfx._last_play.clear()
	var pulls := [0]
	var on_pull := func() -> void: pulls[0] += 1
	gun.bolt_pulled.connect(on_pull)
	var behind_h: float = behind.health.health
	var fired: bool = gun.try_fire()
	var head: bool = fired and results.size() == 1 and results[0].crit and results[0].killed and is_equal_approx(results[0].damage, gun.stats.damage * gun.stats.head_mult) \
		and behind.health.health == behind_h
	var sounds: bool = sfx._last_play.has("sniper") and sfx._last_play.has("bolt") and not sfx._last_play.has("shot")
	sfx.enabled = sfx_was
	# The bolt: out of the scope at once, the casing at the pull, no second shot before it's home.
	var cycle: float = 1.0 / gun.stats.fire_rate
	var hitstop: bool = Engine.time_scale < 1.0   # (a head kill freezes a beat: crit_hitstop)
	var until_bolt := func(k: float) -> void:
		for f in 400:
			if gun.bolt_progress() >= k or gun.bolt_progress() < 0.0:
				return
			await physics_frame
	await until_bolt.call(0.3)
	var out_of_scope: bool = gun.aim_amount < 0.95 and gun.view.visible and gun.bolt_unscoped() and pulls[0] == 0
	var tilted: bool = (gun.view._shown.hold_pose()[1] as Vector3).z > 0.1
	await until_bolt.call(gun.BOLT_PULL + 0.03)
	var mid: float = gun.bolt_progress()
	var bolt_back: bool = (gun.view._shown.get_node("Bolt") as Node3D).position.z > -0.03 + 0.05 and pulls[0] == 1   # (rest: z -0.03)
	var early: bool = gun.try_fire()
	await until_bolt.call(1.0)
	await physics_frame
	var home: bool = gun.bolt_progress() < 0.0 and gun._cooldown <= 0.0
	await _frames(int(gun.stats.ads_time * 60.0) + 4)
	var rescoped: bool = gun.aim_amount >= 0.95 and not gun.view.visible and gun.ammo == gun.stats.magazine_size - 1
	var bolt_ok: bool = out_of_scope and tilted and bolt_back and not early and rescoped and home and hitstop
	# A body shot (aimed at the chest of the target behind): its plain damage, no crit.
	player.head.rotation.x = -atan2(1.0, 36.0)
	await _frames(3)
	results.clear()
	var body_h: float = behind.health.health
	gun.try_fire()
	var body: bool = results.size() == 1 and not results[0].crit and is_equal_approx(body_h - behind.health.health, gun.stats.damage)
	Input.action_release("aim")
	# Swapped away mid-bolt and back: the bolt (and its arc) carries on where it got to.
	await _hitstop_over()
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var away_clean: bool = gun.bolt_progress() < 0.0   # (the rifle has no bolt)
	gun.player.arsenal.switch_to(SNIPER)
	await _frames(int(gun.player.arsenal.swap_time * 0.5 * 60.0) + 2)
	var back_k: float = gun.bolt_progress()
	var resumed: bool = away_clean and back_k > 0.3 and back_k < 1.0 and absf(gun.view._shown.shot_phase() - back_k) < 0.05 and not gun.try_fire()
	body = body and resumed
	player.hit_confirmed.disconnect(grab)
	gun.bolt_pulled.disconnect(on_pull)
	await _frames(int(cycle * 60.0) + 5)
	_check("sniper: hip fire 0.03 still, 0.012 crouched still, wild moving, settling after a stop; fully scoped dead on (still, running, in the air); scoped head shot one-shots 5 health (x3), body = plain damage, nothing goes through; the bolt unscopes, throws the casing at the pull, blocks a 2nd shot till home, rescopes; own sounds",
		on_sniper and scope_ok and run_ok and head and sounds and bolt_ok and body,
		[on_sniper, scope_ok, hip, hip_low, hip_run, hip_stopped, still, run_ok, run_raw, running, airborne, flying, head, results.size(), sounds, out_of_scope, tilted, bolt_back, early, rescoped, home, hitstop, mid, body])
	near.queue_free()
	behind.queue_free()
	pad.queue_free()
	player.head.rotation.x = 0.0
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	player.respawn()
	await _frames(5)


## Sniper bullet drop: dead straight to 150 m; past that a level shot lands drop_at(d) low (a
## wall at 140 m and one at 230 m). Holding the scope's 200 m tick on a head 200 m away hits it;
## the same shot aimed level goes under.
func _sniper_drop_checks(gun, hud_x) -> void:
	var player = gun.player
	var W = load("res://scripts/weapons/weapons.gd")
	var s = gun.stats_of(W.slot_of(&"sniper"))
	var curve_ok: bool = s.drop_at(150.0) == 0.0 and absf(s.drop_at(200.0) - 0.6) < 0.01 and s.drop_at(250.0) > 1.5 and s.drop_at(300.0) > 2.8
	var lane := _test_box(Vector3(600, -0.5, -150), Vector3(20, 1, 340))
	player.global_position = Vector3(600, 0.05, 0)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	gun.player.arsenal.switch_to(W.slot_of(&"sniper"))
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	gun.ammo = gun.stats.magazine_size   # (four shots here; the last test used some)
	Input.action_press("aim")
	await _frames(40)
	var ends := []
	var grab := func(_from: Vector3, to: Vector3, _t: bool, _w: bool) -> void: ends.append(to)
	gun.shot.connect(grab)
	var eye_y: float = player.camera.global_position.y
	# Walls: one inside the straight part, one well past it.
	var lows := []
	for dist: float in [140.0, 230.0]:   # (past ~250 m a level shot from eye height meets the floor first)
		var wall := _test_box(Vector3(600, 5, -dist), Vector3(10, 20, 0.5))
		await _frames(3)
		ends.clear()
		gun.try_fire()
		lows.append(eye_y - (ends[0] as Vector3).y if not ends.is_empty() else -99.0)
		wall.queue_free()
		await _until_bolt_home(gun)
	var walls_ok: bool = absf(lows[0]) < 0.05 and absf(lows[1] - s.drop_at(230.0 - 0.25)) < 0.08
	# A target 200 m off: level aim goes under its head; the 200 m tick on its head hits it.
	var far = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(far)
	far.health.max_health = 100000.0
	far.health.health = 100000.0
	far.global_position = Vector3(600, 0, -200)
	await _frames(5)
	var results := []
	var grab_hit := func(r: HitResult) -> void: results.append(r)
	player.hit_confirmed.connect(grab_hit)
	ends.clear()
	gun.try_fire()
	var level_crit: bool = results.size() == 1 and results[0].crit
	var level_end: Vector3 = ends[0] if not ends.is_empty() else Vector3.ZERO
	await _until_bolt_home(gun)
	await _frames(int(gun.stats.ads_time * 60.0) + 30)   # (back in the scope, the kick settled)
	var half_fov: float = deg_to_rad(player.camera.fov) * 0.5
	var tick_px: float = hud_x.scope.holdover_px(200.0)
	player.head.rotation.x = atan(tick_px / (hud_x.size.y * 0.5) * tan(half_fov))   # the 200 m tick put where the dot was
	await _frames(3)
	results.clear()
	ends.clear()
	gun.try_fire()
	var tick_crit: bool = results.size() == 1 and results[0].crit
	var tick_end: Vector3 = ends[0] if not ends.is_empty() else Vector3.ZERO
	Input.action_release("aim")
	gun.shot.disconnect(grab)
	player.hit_confirmed.disconnect(grab_hit)
	_check("sniper drop: none to 150 m, 0.6 m at 200, more past it; a level shot lands that low on walls; the 200 m scope tick on a head 200 m off hits it, level aim doesn't",
		curve_ok and walls_ok and not level_crit and tick_crit and tick_px > 0.0,
		[curve_ok, lows, s.drop_at(150.0), level_crit, level_end, tick_crit, tick_end, tick_px, eye_y, far.global_position, player.camera.global_position, player.head.rotation.x])
	await _until_bolt_home(gun)
	far.queue_free()
	await _drop_streak_check(gun)
	lane.queue_free()
	player.head.rotation.x = 0.0
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	player.respawn()
	await _frames(5)


## The streak bends with the drop you set in the Lab, not with the file's: ten times the drop, and its highest piece
## stands as far above the straight line from the muzzle to the hole as those numbers say.
func _drop_streak_check(gun) -> void:
	var lab = root.get_node("Lab")
	var file: WeaponStats = gun.def().stats
	lab.set_value("Sniper", "drop_at_200", file.drop_at_200 * 10.0)
	for spread: String in ["spread_first", "spread_max"]:   # (dead straight from the hip: at this range the spread could meet the floor before the wall)
		lab.set_value("Sniper", spread, 0.0)
	var wall := _test_box(Vector3(600, 5, -230), Vector3(10, 40, 0.5))
	gun.player.head.rotation.x = atan(file.drop_at(230.0) * 10.0 / 230.0)
	gun.ammo = gun.stats.magazine_size
	await _frames(3)
	var ends := []
	var grab := func(_from: Vector3, to: Vector3, _t: bool, _w: bool) -> void: ends.append(to)
	gun.shot.connect(grab)
	var fx = root.get_node("Fx")
	var before: Array = fx.world().get_children()
	gun.try_fire()
	gun.shot.disconnect(grab)
	var pieces := 0
	var bend := 0.0   # (the highest a joint of the streak stands above the straight line)
	var asked := 0.0
	var by_file := 0.0
	if not ends.is_empty():
		var from: Vector3 = gun.view.muzzle.global_position
		var total: float = from.distance_to(ends[0])
		for n: Node in fx.world().get_children():
			if before.has(n) or not n is MeshInstance3D or (n as MeshInstance3D).global_basis.z.length() < 5.0:
				continue
			pieces += 1
			var at: Vector3 = (n as MeshInstance3D).global_position - (n as MeshInstance3D).global_basis.z * 0.5   # (its far end)
			var t: float = clampf(from.distance_to(at) / total, 0.0, 1.0)
			bend = maxf(bend, at.y - from.lerp(ends[0], t).y)
			asked = maxf(asked, gun.stats.drop_at(total) * t - gun.stats.drop_at(total * t))
			by_file = maxf(by_file, file.drop_at(total) * t - file.drop_at(total * t))
	_check("sniper drop: its streak bends by the drop set in the Lab (ten times the file's), as the shot does",
		ends.size() == 1 and (ends[0] as Vector3).z < -229.0 and pieces >= 3 and by_file > 0.1 and asked > by_file * 5.0 and absf(bend - asked) < asked * 0.1,
		[ends, pieces, bend, asked, by_file])
	for p: String in ["drop_at_200", "spread_first", "spread_max"]:
		lab.set_value("Sniper", p, null)
	wall.queue_free()
	await _until_bolt_home(gun)


func _until_bolt_home(gun) -> void:
	await _hitstop_over()
	for f in 200:
		if gun.bolt_progress() < 0.0 and gun._cooldown <= 0.0:
			return
		await physics_frame


## The shared motion every weapon in your hands uses (HeldMotion): a heavier weapon trails a turn
## wider and settles later; a big fall dips it more than a hop; a hit from the left knocks it
## right; standing still it breathes (a small drift, never frozen, never big). Each gun has its
## own weight (sniper > shotgun > rifle) and its own sprint carry.
func _held_motion_checks(player) -> void:
	var HM = load("res://scripts/weapons/held_motion.gd")
	var make := func(w: float):
		var m = HM.new()
		m.player = player
		m.weight = w
		m.breathing = 0.0
		m.steps = 0.0
		return m
	var vel_was: Vector3 = player.velocity
	var yaw_was: float = player.rotation.y
	player.velocity = Vector3.ZERO
	var light = make.call(1.0)
	var heavy = make.call(1.6)
	var dt := 1.0 / 60.0
	for i in 20:   # turn left at 3 rad/s for a third of a second
		player.rotation.y += 3.0 * dt
		light.tick(dt)
		heavy.tick(dt)
	var wider: bool = heavy.offset.x > light.offset.x and light.offset.x > 0.005
	var settled := [-1, -1]
	for i in 120:   # stop: how long each takes to settle
		light.tick(dt)
		heavy.tick(dt)
		if settled[0] < 0 and light.offset.length() < 0.0015 and light._pv.length() < 0.01:
			settled[0] = i
		if settled[1] < 0 and heavy.offset.length() < 0.0015 and heavy._pv.length() < 0.01:
			settled[1] = i
	var later: bool = settled[0] >= 0 and settled[1] > settled[0]
	var hop = make.call(1.0)
	var fall = make.call(1.0)
	hop.tick(dt)
	fall.tick(dt)
	hop._on_land(4.0)
	fall._on_land(25.0)
	var dips := [0.0, 0.0]
	for i in 20:
		hop.tick(dt)
		fall.tick(dt)
		dips[0] = minf(dips[0], hop.offset.y)
		dips[1] = minf(dips[1], fall.offset.y)
	var landing: bool = dips[1] < dips[0] * 2.5 and dips[0] < -0.001
	var hit = make.call(1.0)
	hit.tick(dt)
	player.last_hurt_from = -player.camera.global_basis.x   # (it came from your left)
	hit._on_hurt(10.0)
	for i in 5:
		hit.tick(dt)
	var knocked: bool = hit.offset.x > 0.003
	var calm = make.call(1.0)
	calm.breathing = 1.0
	var lo := 1.0
	var hi := -1.0
	var floor_ok: bool = player.is_on_floor()
	for i in 240:
		calm.tick(dt)
		lo = minf(lo, calm.offset.y)
		hi = maxf(hi, calm.offset.y)
	var breathes: bool = floor_ok and hi - lo > 0.001 and hi - lo < 0.012
	player.velocity = vel_was
	player.rotation.y = yaw_was
	var rifle = load("res://resources/weapons/rifle/rifle_stats.tres")
	var shotgun = load("res://resources/weapons/shotgun/shotgun_stats.tres")
	var sniper = load("res://resources/weapons/sniper/sniper_stats.tres")
	var weights: bool = sniper.handling_weight > shotgun.handling_weight and shotgun.handling_weight > rifle.handling_weight
	var carries: bool = rifle.carry_turn != shotgun.carry_turn and shotgun.carry_turn != sniper.carry_turn and rifle.carry_turn != sniper.carry_turn
	_check("held motion: a heavier weapon trails a turn wider and settles later; a big fall dips it more than a hop; a hit from the left knocks it right; still, it breathes; each gun its own weight and sprint carry",
		wider and later and landing and knocked and breathes and weights and carries,
		[wider, light.offset.x, heavy.offset.x, settled, dips, knocked, hit.offset.x, floor_ok, hi - lo, weights, carries])


## The tag words typed in code are known ones too (a typo there would quietly switch a rule off), and the book's words for
## code only (TagBook.code_tags) are all really used, and aren't words a file may use.
func _code_tag_check(TB) -> void:
	var book = TB.get_book()
	var paths := _files_in("res://scripts", ".gd", 300)
	var word_re := RegEx.create_from_string("\\.tag\\(\"([^\"]+)\"\\)|\\bhit\\.has\\(\"([^\"]+)\"\\)|\\btags\\.(?:has|append)\\(\"([^\"]+)\"\\)|\\.source = &\"([^\"]+)\"|HitInfo\\.make\\([^\\n]*PackedStringArray\\(\\[\"([^\"]+)\"")
	var odd := []
	var seen := 0
	var unused: Array = book.code_tags.keys()
	for path in paths:
		var text := FileAccess.get_file_as_string(path)
		for m in word_re.search_all(text):
			var w := "".join(m.strings.slice(1))
			seen += 1
			if not (book.hit_tags.has(w) or book.weapon_tags.has(w) or book.code_tags.has(w)):
				odd.append([path.get_file(), w])
		unused = unused.filter(func(w) -> bool: return not text.contains("\"%s\"" % w))
	var both: Array = book.code_tags.keys().filter(func(w) -> bool: return book.hit_tags.has(w))
	_check("tags: every tag word typed in code is known too; the book's code-only words are all in use, and no file may use them",
		odd.is_empty() and unused.is_empty() and both.is_empty() and seen > 20, [odd, unused, both, seen])
	# What the Inspector offers (TagBook.suggest): the known words, for one word or a list of them.
	var one := {"name": "tag", "type": TYPE_STRING, "hint": 0, "hint_string": ""}
	var many := {"name": "tags", "type": TYPE_PACKED_STRING_ARRAY, "hint": 0, "hint_string": ""}
	var each := {"name": "tag_mults", "type": TYPE_DICTIONARY, "hint": 0, "hint_string": ""}
	TB.suggest_hit_tags(one)
	TB.suggest_hit_tags(many)
	TB.suggest_hit_tags(each)
	var words := ",".join(PackedStringArray(book.hit_tags.keys()))
	var word := "%d/%d:%s" % [TYPE_STRING, PROPERTY_HINT_ENUM_SUGGESTION, words]
	# ...and the scripts that have such a setting ask for them (only a @tool can, and a script doesn't get that from the one it extends).
	var tag_export := RegEx.create_from_string("(?m)^@export var (tags|hit_tags|break_tags|add_tags|tag_mults)\\b")
	var asks := []
	var blind := []
	for path in paths:
		if path.get_file() in ["tag_book.gd", "arena_piece.gd", "posture.gd"]:   # (the book itself; these two don't)
			continue
		var text := FileAccess.get_file_as_string(path)
		var own := tag_export.search(text) != null
		if own or text.contains("\nextends HitPayload"):
			asks.append(path.get_file())
			if not text.begins_with("@tool") or (own and not text.contains("TagBook.suggest")):
				blind.append(path.get_file())
	_check("tags: where a file wants a tag, the Inspector offers the known ones",
		one["hint"] == PROPERTY_HINT_ENUM_SUGGESTION and one["hint_string"] == words
		and many["hint"] == PROPERTY_HINT_TYPE_STRING and many["hint_string"] == word
		and each["hint"] == PROPERTY_HINT_TYPE_STRING and each["hint_string"] == "%s;%d:" % [word, TYPE_FLOAT]
		and blind.is_empty() and asks.size() > 8, [one, many, each, blind, asks])
