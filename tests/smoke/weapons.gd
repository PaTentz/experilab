extends "res://tests/smoke/movement.gd"
## Smoke test, part: Weapons and items: the weapon list, items, the sword, threat reading, explosives, Souls rules.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.


# Souls rules (Player > Souls rules): no regen, drinkable heals, one dash with i-frames.
func _souls_checks(player) -> void:
	var inv: bool = player.invulnerable
	var delay: float = player.regen_delay
	player.invulnerable = false
	player.souls_rules = true
	player.regen_delay = 0.05
	var flask = player.items.get_item(&"heal")
	flask.refill()
	_put(player, Vector3(0, 0.05, 34))
	await _frames(3)
	_check("souls: one dash charge", player.dash.max_charges() == 1)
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
	player.dash.start(Vector3.ZERO, Vector3.FORWARD)
	var hp: float = player.health
	player.take_hit(10.0, Vector3.FORWARD, "test")
	_check("souls: dash i-frames", is_equal_approx(player.health, hp))
	flask.charges = 0.0
	_check("souls: no heals left", not flask.use())
	player.souls_rules = false
	_check("souls: no Souls rules, no heal flask on the belt", player.items.current(&"use") == null)
	flask.refill()
	player.regen_delay = delay
	player.health = player.max_health
	player.invulnerable = inv
	await _frames(15)


# The weapon list (Weapons / WeaponDef): every weapon is one entry, and the rest asks it.
func _weapon_list_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	var N2 = load("res://scripts/autoload/net.gd")
	var gun = player.gun
	var lab = root.get_node("Lab")
	# The weapon check (weapons_plan 14f K): every weapon file is whole. Its own id and a title;
	# a gun has stats, a Lab section and a model in your hands (with a muzzle); every weapon has a
	# model friends see, an action on left mouse (one action per button), a category, weapon tags
	# and hit tags from the known list (resources/tags.tres), a reach, codex text, a Lab section, a
	# readout (its cost the HUD can show) and, if you carry it at the start, time-to-kill targets.
	var WA = load("res://scripts/weapons/weapon_action.gd")
	var TB = load("res://scripts/combat/tag_book.gd")
	var ttk = load("res://resources/kit/weapon_ttk.tres")
	var ids := {}
	var bad := []
	for i in W.count():
		var d = W.def(i)
		ids[d.id] = true
		var on := {}
		for a in d.actions:
			if a == null or a.id == &"" or a.word == "" or on.has(a.button):
				bad.append([d.id, "action", a.id if a != null else null])
			else:
				on[a.button] = true
		if d.action_on(WA.UseButton.PRIMARY) == null:
			bad.append([d.id, "nothing on left mouse"])
		if d.title == "" or d.codex == "" or not lab._sections.has(d.lab_section):
			bad.append([d.id, "title / codex / Lab section"])
		if d.tags.is_empty() or not TB.unknown_weapon(d.tags).is_empty() or d.hit_tags.is_empty() or not TB.unknown_hit(d.hit_tags).is_empty():
			bad.append([d.id, "tags", TB.unknown_weapon(d.tags), TB.unknown_hit(d.hit_tags)])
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
	_check("weapons: the weapon check: every weapon file is whole (id, title, actions, category, known weapon and hit tags, reach, codex, Lab section, readout, models in your hands and for friends, time-to-kill targets)",
		ids.size() == W.count() and bad.is_empty() and W.def(-1) == null and W.def(W.count()) == null and W.slot_of(&"nope") == -1, bad)
	# Every tag in every file is a known one (a typo would quietly match nothing): hit tags on hits,
	# shots, swings, effects, reactions, weak spots and posture; weapon tags on weapon files.
	var unknown := []
	var files := []
	for top in ["res://resources", "res://scenes"]:
		files.append_array(_data_files(top))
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
	# Number keys follow Weapons.ORDER (1 sword, 2 rifle, 3 shotgun, 4 sniper, 5 the rail in the
	# freezer): each one you carry; the rail is off by default, so 5 picks nothing.
	var keyed := []
	var sniper: int = W.slot_of(&"sniper")
	var rail: int = W.slot_of(&"rail")
	var sword: int = W.slot_of(&"sword")
	var keys_ok: bool = gun.player.arsenal.slot_for_key(KEY_1) == sword and gun.player.arsenal.slot_for_key(KEY_2) == 0 and gun.player.arsenal.slot_for_key(KEY_3) == 1 and gun.player.arsenal.slot_for_key(KEY_4) == sniper \
		and gun.player.arsenal.slot_for_key(KEY_5) == rail and gun.player.arsenal.loadout() == [sword, 0, 1, sniper] and not gun.stats_of(rail).in_loadout and W.key_of(sniper) == 4
	keyed.append(keys_ok)
	for slot in gun.player.arsenal.loadout():
		gun.player.arsenal.switch_to(gun.player.arsenal.slot_for_key(KEY_1 + W.key_of(slot) - 1))
		for f in int(gun.player.arsenal.swap_time * 60.0) + 4:
			await physics_frame
		keyed.append(gun.player.arsenal.weapon == slot and gun.player.arsenal.held_stats() == gun.stats_of(slot) and (gun.stats == gun.stats_of(slot) or not gun.works(W.def(slot))) and gun.in_hand() == gun.works(W.def(slot))
			and (not gun.works(W.def(slot)) or (gun.view._shown == gun.view._models[slot] and gun.view._shown.visible
				and gun.view.muzzle.position.is_equal_approx(gun.view._shown.muzzle().position))))
	gun.player.arsenal.switch_to(0)
	for f in int(gun.player.arsenal.swap_time * 60.0) + 4:
		await physics_frame
	_check("weapons: number keys go by Weapons.ORDER (1 sword, 2 rifle, 3 shotgun, 4 sniper; the frozen rail off), each slot puts its own stats in your hands (a blade stands the gun down)",
		keyed.size() == gun.player.arsenal.loadout().size() + 1 and not keyed.has(false) and gun.player.arsenal.slot_for_key(KEY_0) == -1 and gun.player.arsenal.slot_for_key(KEY_1 + W.count()) == -1, keyed)
	# Online: a weapon number past the list is refused.
	var past: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count()))
	var last: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count() - 1))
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
	var G = load("res://scripts/weapons/gun.gd")
	var ws := {}
	for id in [&"rifle", &"shotgun", &"sniper"]:
		ws[id] = W.def(W.slot_of(id)).stats.shot_weight
	var table: bool = G.feel_kick(1.0) > G.feel_kick(0.5) and G.feel_kick(0.5) > G.feel_kick(0.0) \
		and G.feel_shake(1.0) > G.feel_shake(0.0) and G.feel_zoom(0.3) == 0.0 and G.feel_zoom(1.0) == 1.0 \
		and G.feel_head_freeze(ws[&"rifle"]) == 0.0 and G.feel_head_freeze(ws[&"sniper"]) == 1.0 \
		and G.feel_head_freeze(ws[&"shotgun"]) > 0.0 and G.feel_head_freeze(ws[&"shotgun"]) < 1.0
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
	var kick_ok: bool = absf(g.view._kick - G.feel_kick(ws[&"rifle"]) * g.shot_kick) < 0.002
	g.player.arsenal.set_weapon(was)
	_check("shot feel: one table for every gun (heavier kicks and shakes more, only medium+ shots punch the view, only heavy guns freeze on a head hit); rifle < shotgun < sniper; a rifle shot kicks by the table",
		table and order and shot_ok and kick_ok, [table, ws, shot_ok, g.view._kick])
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
			bank_ok = bank_ok and sfx.BANK.has(s)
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
		g._tick_reload(0.05)
	var full_steps: bool = heard == Array(g.def().reload_sounds) and sfx._last_play.has("mag_in") and not sfx._last_play.has("reload") and not sfx._last_play.has("reloaded")
	heard.clear()
	g.ammo = 0
	g.start_reload()
	g._tick_reload(g._reload_duration * 0.2)
	g._finish_reload(true)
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
	var old_keys: Dictionary = lab._moved({"Loadout": {"shotgun_enabled": false, "rail_enabled": true, "swap_time": 0.2}})
	var migrated: bool = old_keys.get("Shotgun", {}).get("in_loadout") == false and old_keys.get("Rail", {}).get("in_loadout") == true \
		and not old_keys.has("Loadout") and old_keys.get("Switching", {}) == {"swap_time": 0.2}
	_check("weapons: a gun's in-loadout switch drops it (holding it: the first one you carry comes up); old saved switches migrate",
		rifle_off_ok and back and gun.player.arsenal.weapon == 0 and migrated, [rifle_off_ok, back, gun.player.arsenal.weapon, old_keys])


func _items_checks(player) -> void:
	var items = player.items
	var bomb = items.get_item(&"explosive")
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
	_check("items: every kind is on the player, with its own id, Lab section and online number",
		items.all().size() == IT.KINDS.size() and ids.size() == IT.KINDS.size() and sections_ok and numbers_ok
		and IT.number_of(null) == 0 and IT.id_of_number(0) == &"" and IT.id_of_number(99) == &"",
		[items.all().size(), ids.keys(), sections_ok, numbers_ok])
	# Lab tuning saved before the move still lands on the new knobs.
	var moved: Dictionary = lab._moved({"Player": {"heals": 5, "fov": 90}, "Explosives": {"throw_cooldown": 0.5}})
	_check("items: old saved Lab knobs (heals on the player, the throw cooldown) load onto the items",
		moved.get("Heal flask", {}).get("charges_max") == 5 and moved.get("Explosives", {}).get("cooldown") == 0.5
		and not moved["Player"].has("heals") and moved["Player"].get("fov") == 90 and not moved["Explosives"].has("throw_cooldown"), moved)
	_put(player, Vector3(-30, 0.05, 40))
	player.rotation.y = PI   # (throws go away from everything)
	await _hitstop_over()   # (a slow-motion left over from earlier tests)
	await _frames(3)
	# The cooldown: a second throw right after the first is refused, one later works.
	bomb.refill()
	var sent := []
	var on_net := func(kind: String, _args: Array) -> void: sent.append(kind)
	bomb.net_event.connect(on_net)
	var first: bool = items.use(&"throw")
	var again: bool = items.use(&"throw")
	var waited := 0   # (game time: a slow-motion from earlier tests stretches it)
	while bomb._cd > 0.0 and waited < 300:
		await physics_frame
		waited += 1
	var later: bool = items.use(&"throw")
	_check("items: the cooldown refuses a use right after one, not after it's over", first and not again and later and waited >= int(bomb.cooldown * hz) - 1, [first, again, later, waited])
	# Charges come back on their own (refill_time).
	await _hitstop_over()
	bomb.charges = 0.0
	for i in 20:
		await physics_frame
	var back: float = bomb.charges
	_check("items: charges come back over time", back > 0.0 and back < 1.0 and back <= 20.0 / hz / bomb.refill_time + 0.01, back)
	for i in 120:   # (let both blasts go off)
		await physics_frame
	await _hitstop_over()
	bomb.net_event.disconnect(on_net)
	_check("items: an item tells friends what it did (the explosive: the throws and the blasts)", sent.count("throw") == 2 and sent.count("blast") == 2, sent)
	# Hands busy: while drinking you can't throw, you're slowed, and bosses see it.
	player.souls_rules = true
	flask.refill()
	bomb.refill()
	player.health = 30.0
	var drank: bool = items.use(&"use")
	var threw: bool = items.use(&"throw")
	var slow: float = items.move_mult()
	var seen: bool = player.is_using_item()
	for i in int(flask.use_time * hz) + 4:
		await physics_frame
	_check("items: while drinking you can't throw, you're slowed, and bosses can see it (then it's over)",
		drank and not threw and is_equal_approx(slow, flask.use_move_mult) and seen and not player.is_using_item() and items.move_mult() == 1.0,
		[drank, threw, slow, seen])
	# A respawn fills every belt.
	bomb.charges = 0.0
	flask.charges = 0.0
	player.respawn()
	_check("items: a respawn fills every item", bomb.charges == float(bomb.charges_max) and flask.charges == float(flask.charges_max), [bomb.charges, flask.charges])
	player.souls_rules = false
	player.health = player.max_health
	await _frames(3)


## The sword: weapon 4. Swap, speed = damage, front only, combo, lunge, guard (shots, body
## hits, perfect, from behind, lava), riposte, sword only, turning it off.
func _sword_checks(player) -> void:
	# Untyped on purpose: naming Gun / Sword here would compile them before the autoloads exist.
	var g = player.gun
	var sw = player.sword
	const SWORD := 3
	const RIFLE := 0
	_check("sword exists, in the loadout (a blade in the weapon list)", sw != null and g.player.arsenal.loadout().has(SWORD) and load("res://scripts/weapons/weapons.gd").def(SWORD).id == &"sword" and player.handler_of(load("res://scripts/weapons/weapons.gd").def(SWORD)) == sw)
	player.respawn()
	var pad = _test_box(Vector3(300, -0.5, 0), Vector3(30, 1, 60))
	var tgt = load("res://scenes/enemies/target.tscn").instantiate()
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
	_check("swap to sword: gun hides, blade shows", g.player.arsenal.weapon == SWORD and not g.view.visible and sw._pivot.visible and g.player.arsenal.held_stats() == null)
	var hud = get_first_node_in_group("hud")
	_check("sword crosshair", hud == null or hud.crosshair_style() == 3, hud.crosshair_style() if hud else -1)
	var mid: float = sw.power_at((sw.max_mult_speed + sw.top_mult_speed) * 0.5)
	_check("momentum: still / run / dash speed / climbing slower to top speed / no further", is_equal_approx(sw.power_at(0.0), sw.still_mult) \
		and is_equal_approx(sw.power_at(player.run_speed), 1.0) and is_equal_approx(sw.power_at(sw.max_mult_speed), sw.max_mult) \
		and mid > sw.max_mult and mid < sw.top_mult and is_equal_approx(sw.power_at(sw.top_mult_speed), sw.top_mult) \
		and is_equal_approx(sw.power_at(200.0), sw.top_mult), mid)
	# Count speed once: moves that are speed get no bonus on top; skill moves keep theirs; one cap on the total.
	var once: bool = sw.move_bonus("dash") == 1.0 and sw.move_bonus("sweep") == 1.0 and sw.move_bonus("plunge") == 1.0 \
		and sw.move_bonus("grapple", false, true) == sw.grapple_strike_mult and sw.move_bonus("", true) == sw.finisher_mult
	sw.count_speed_once = false
	var stacked: bool = sw.move_bonus("dash") == sw.dash_slash_mult and sw.move_bonus("plunge") == sw.plunge_mult
	sw.count_speed_once = true
	var capped: bool = is_equal_approx(sw.cut_damage(sw.top_mult, sw.grapple_strike_mult, true), sw.damage * sw.max_total) \
		and is_equal_approx(sw.cut_damage(1.0, 1.0), sw.damage)
	var mt: float = sw.max_total
	sw.max_total = 0.0
	capped = capped and sw.cut_damage(sw.top_mult, sw.grapple_strike_mult, true) > sw.damage * mt
	sw.max_total = mt
	_check("sword damage: speed counts once (off = the old stacking), one cap on the total", once and stacked and capped, [once, stacked, capped])
	_check("sword glow: cyan, orange at dash speed, gold at top speed", sw.top_heat(sw.max_mult) == 0.0 and sw.top_heat(sw.top_mult) == 1.0 \
		and sw.glow_color(1.0) == sw.edge_color and sw.glow_color(sw.max_mult) == sw.hot_color and sw.glow_color(sw.top_mult) == sw.top_color)
	var slash_dmg := func() -> float:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw._swing_len * 60.0) + 4)
		await _hitstop_over()
		await _frames(int(sw.combo_window * 60.0) + 4)   # let the combo lapse
		return h0 - tgt.health.health
	sw._peak = 0.0
	var still: float = await slash_dmg.call()
	_check("standing slash hits what's in front", still > 0.0, still)
	place.call(0.0)
	sw._peak = sw.max_mult_speed   # as if you'd just dashed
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
		steps.append(sw.step)
		await _frames(int(sw._swing_len * 60.0) + 2)
		await _hitstop_over()
	_check("combo: 0, 1, finisher", steps == [0, 1, 2] and sw.is_finisher(), steps)
	await _frames(int(sw.combo_window * 60.0) + 6)
	sw.slash()
	_check("combo starts over after a pause", sw.step == 0, sw.step)
	await _frames(int(sw.hit_end * 60.0))
	await _hitstop_over()
	var view: Vector3 = player.camera.melee_view
	_check("the view rolls with the cut", absf(view.z) > 0.01, view)
	await _frames(int(sw._swing_len * 60.0) + int(sw.combo_window * 60.0) + 6)
	await _hitstop_over()
	view = player.camera.melee_view
	_check("...and settles back after it", view.length() < 0.002, view)
	# A slash that meets only a wall bounces off it: the cut ends early, the blade rebounds.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)
	var wall = _test_box(Vector3(300, 1.5, -1.6), Vector3(4, 3, 0.3))
	await _frames(3)
	var clang := [false]
	sw.clanged.connect(func() -> void: clang[0] = true, CONNECT_ONE_SHOT)
	sw.slash()
	for i in int(sw._swing_len * 60.0):
		await physics_frame
		if clang[0]:
			break
	_check("a wall bounces the blade back (cut ends early)", clang[0] and not sw.swinging() and sw.since_swing < sw._swing_len and sw._act_t >= 0.0, [clang[0], sw.since_swing])
	wall.queue_free()
	await _frames(int(sw.combo_window * 60.0) + 6)
	tgt.global_position = Vector3(300, 0, -2.0)
	# Lunge: out of reach but in lunge range, straight ahead -> carried in, and it connects.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -5.4)
	await _frames(3)
	var z0: float = player.global_position.z
	var lunge_hit: float = await slash_dmg.call()
	_check("lunge carries you in and connects", player.global_position.z < z0 - 1.0 and lunge_hit > 0.0, "moved %.2f, dmg %.1f" % [z0 - player.global_position.z, lunge_hit])
	tgt.global_position = Vector3(300, 0, -2.0)
	# Guard vs a shot from the front, raised just in time: a PERFECT deflect.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)   # out of the way
	await _frames(int(sw.guard_rearm * 60.0) + 4)
	var proj = load("res://scripts/enemies/projectile.gd").new()   # loaded, not named (see top)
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
		if not sw.guarding and proj.global_position.distance_to(player.camera.global_position) < 5.0:
			sw.force_guard = true
		if got[0] > 0:
			break
	_check("guard deflects a shot in front, perfect when just raised", got[0] == 1 and got[1] and proj.is_parried and sw.riposte_ready, got)
	_check("...and the blade flicks (a parry motion)", sw._act_t >= 0.0, sw._act_t)
	await _hitstop_over()
	# Held guard (past the perfect window): body hits from the front are mostly blocked.
	await _frames(int(sw.guard_perfect_window * 60.0) + 4)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "test")   # pushed toward +z: it came from in front
	_check("held guard blocks most of a hit from the front", is_equal_approx(player.health, player.max_health - 20.0 * (1.0 - sw.guard_block)), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, -1), "test")
	_check("...but not from behind", is_equal_approx(player.health, player.max_health - 20.0), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "lava")
	player.take_hit(20.0, Vector3(0, 0, 1), "duelist grab")
	_check("...and not lava or grabs", is_equal_approx(player.health, player.max_health - 40.0), player.health)
	# Lower, wait, raise and get hit at once: perfect body block.
	sw.force_guard = false
	await _frames(int(sw.guard_rearm * 60.0) + 4)
	sw.force_guard = true
	await _frames(2)
	player.health = player.max_health
	player.take_hit(30.0, Vector3(0, 0, 1), "test")
	_check("perfect guard takes nothing and readies a riposte", player.health == player.max_health and sw.riposte_ready, player.health)
	await _hitstop_over()
	# Guard meter: each block uses up what it stopped, sounds like what it stopped (a shot, a
	# heavy hit, a blade) and moves the blade to another pose; a hit bigger than what's left
	# breaks it: the rest gets through, no guard or slash for a moment; lowered, it fills back.
	var kinds: Array = []
	var on_block := func(kind: String, _left: float) -> void: kinds.append(kind)
	sw.block_landed.connect(on_block)
	await _frames(int(sw.guard_perfect_window * 60.0) + 4)
	sw.meter = sw.guard_meter
	var poses: Array = [sw._pose_i]
	for hit: Array in [[20.0, "test"], [30.0, "test"], [20.0, "Pal (sword)"]]:
		player.health = player.max_health
		player.take_hit(hit[0], Vector3(0, 0, 1), hit[1])
		poses.append(sw._pose_i)
	sw.block_landed.disconnect(on_block)
	var used: float = sw.guard_meter - sw.meter
	var moved := true
	for i in range(1, poses.size()):
		moved = moved and poses[i] != poses[i - 1]
	_check("guard meter: a block uses up what it stopped, each kind sounds its own (shot, heavy, blade), every block moves the blade to a new pose",
		is_equal_approx(used, 70.0 * sw.guard_block) and kinds == ["shot", "heavy", "cut"] and moved, [used, kinds, poses])
	await _hitstop_over()
	sw.meter = 10.0
	player.health = player.max_health
	var broke := [false]
	sw.guard_broken.connect(func() -> void: broke[0] = true, CONNECT_ONE_SHOT)
	player.take_hit(40.0, Vector3(0, 0, 1), "test")
	var through: float = player.max_health - player.health
	await _hitstop_over()
	await _frames(2)
	var stays_down: bool = broke[0] and not sw.guarding and sw.guard_broken_now()
	sw.slash()
	var no_slash: bool = not sw.swinging()
	await create_timer(sw.guard_break_time + 0.1).timeout
	await _frames(2)
	var back_up: bool = sw.guarding and not sw.guard_broken_now()
	sw.force_guard = false
	await _frames(2)
	var m0: float = sw.meter
	await create_timer(sw.guard_refill_delay + 0.3).timeout
	var refilled: bool = sw.meter > m0 + sw.guard_refill * 0.15
	_check("guard meter: a hit bigger than what's left breaks it (the rest gets through), no guard or slash for a moment, then it comes back; lowered, it fills back up",
		is_equal_approx(through, 30.0) and stays_down and no_slash and back_up and refilled, [through, stays_down, no_slash, back_up, m0, sw.meter])
	# Shots bouncing off it use it up too; the one that breaks it plays the break (no block
	# knock or block sound after it), and it and the rest get through.
	sw.meter = sw.guard_meter
	sw.force_guard = true
	await _frames(int(sw.guard_perfect_window * 60.0) + 4)
	var eye: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_basis.z
	var volley: Array = []
	for k in 3:
		var sp = load("res://scripts/enemies/projectile.gd").new()
		sp.damage = 20.0
		root.add_child(sp)
		sp.global_position = eye + fwd * 1.5 + Vector3.RIGHT * (0.1 * k)
		volley.append(sp)
	sw.meter = 20.0
	var after_break := [0]
	var broke2 := [false]
	var on_block2 := func(_kind: String, _left: float) -> void:
		if broke2[0]:
			after_break[0] += 1
	sw.block_landed.connect(on_block2)
	sw.guard_broken.connect(func() -> void: broke2[0] = true, CONNECT_ONE_SHOT)
	sw._guard_shots()
	sw.block_landed.disconnect(on_block2)
	var bounced: int = volley.filter(func(p) -> bool: return p.is_parried).size()
	_check("guard meter: bounced shots use it up; the one that breaks it plays the break (no block after it) and it and the rest get through",
		broke2[0] and after_break[0] == 0 and sw._act_keys.size() == 4 and bounced == 1 and sw.guard_broken_now(), [broke2[0], after_break[0], sw._act_keys.size(), bounced])
	for sp in volley:
		sp.queue_free()
	await _hitstop_over()
	# A kit shot that can't be parried (the heavy orb) stops on a held guard instead of bouncing
	# back; a plain one still bounces; a perfect guard doesn't send the heavy one back either.
	await create_timer(sw.guard_break_time + 0.5).timeout
	sw.meter = sw.guard_meter
	sw.force_guard = true
	await _frames(int(sw.guard_perfect_window * 60.0) + 4)
	eye = player.camera.global_position
	fwd = -player.camera.global_basis.z
	var KS = load("res://scripts/kit/kit_shot.gd")
	var mk := func(n: String, side: float):
		var k = KS.new()
		k.def = load("res://resources/kit/shots/%s.tres" % n)
		k.spawn_at = eye + fwd * 1.5 + Vector3.RIGHT * side
		root.add_child(k)
		return k
	var heavy_k = mk.call("heavy", -0.2)
	var orb_k = mk.call("orb", 0.2)
	sw._guard_shots()
	await _frames(1)
	var held_ok: bool = not is_instance_valid(heavy_k) and is_instance_valid(orb_k) and orb_k.is_parried
	if is_instance_valid(orb_k):
		orb_k.queue_free()
	sw.force_guard = false
	await _frames(int(sw.guard_rearm * 60.0) + 4)
	sw.force_guard = true
	await _frames(1)
	var heavy2 = mk.call("heavy", 0.0)
	var perfect_now: bool = sw.guard_perfect()
	var got_p := [false]
	sw.deflected.connect(func(_n: int, p: bool) -> void: got_p[0] = p, CONNECT_ONE_SHOT)
	sw._guard_shots()
	await _frames(1)
	var perfect_ok: bool = perfect_now and not is_instance_valid(heavy2) and not got_p[0]
	_check("guard vs kit shots: one that can't be parried stops on the guard (held or perfect: never sent back, no perfect guard for it); a plain one bounces",
		held_ok and perfect_ok, [held_ok, perfect_now, got_p[0]])
	await _hitstop_over()
	# Coming back (dying, a restart): the guard is whole again.
	sw.force_guard = false
	player.respawn()
	await _frames(2)
	_check("guard meter: coming back gives you a full, unbroken guard", is_equal_approx(sw.meter, sw.guard_meter) and not sw.guard_broken_now(), [sw.meter, sw._broken_t])
	sw.meter = sw.guard_meter
	sw.force_guard = false
	await _frames(2)
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	sw._peak = 0.0
	sw.riposte_ready = true
	sw._riposte_t = 1.0
	var rip: float = await slash_dmg.call()
	_check("riposte hits twice as hard", rip > still * 1.8 and not sw.riposte_ready, "%.1f vs %.1f" % [rip, still])
	_check("hits leave cut marks", sw.marks_made > 0, sw.marks_made)
	# The overhead finisher cuts a strip down the middle: a target off to the side is skipped.
	place.call(0.0)
	tgt.global_position = Vector3(302.3, 0, -1.8)
	await _frames(int(sw.combo_window * 60.0) + 6)
	var side_dmg: Array = []
	for i in 3:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw._swing_len * 60.0) + 2)
		await _hitstop_over()
		side_dmg.append(h0 - tgt.health.health)
	_check("combo cuts reach the side, the finisher's strip doesn't", side_dmg[0] > 0.0 and side_dmg[2] == 0.0, side_dmg)
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Dash-slash: slash as the dash starts; the cut runs along the path.
	place.call(0.0)
	tgt.global_position = Vector3(301.5, 0, -6.0)
	await _frames(2)
	var h_dash: float = tgt.health.health
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	var dash_move: String = sw.move
	var held: bool = sw._hold_draw
	await _frames(3)
	var held_dmg: float = h_dash - tgt.health.health
	_check("dash cut: blade held back while dashing, nothing cut yet", held and sw._hold_draw and held_dmg == 0.0, [held, held_dmg])
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	_check("dash-slash: cuts along the dash path, at dash speed", dash_move == "dash" and h_dash - tgt.health.health > sw.damage * sw.dash_slash_mult * 1.5, "%s %.1f" % [dash_move, h_dash - tgt.health.health])
	await _frames(int(sw.combo_window * 60.0) + 6)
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
	var sweep_move: String = sw.move
	player.sliding = false
	_check("slide sweep reaches beside you (a plain cut doesn't)", plain == 0.0 and sweep > 0.0 and sweep_move == "sweep", "%.1f / %.1f %s" % [plain, sweep, sweep_move])
	# Grapple strike: on the rope to it, it's a huge hit; flying in from afar, it waits till you're there.
	place.call(0.0)
	sw._peak = 0.0
	tgt.global_position = Vector3(300, 0, -2.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 0.5
	var strike: float = await slash_dmg.call()
	_check("grapple strike hits harder (its bonus on top of the rope speed)", sw.move == "grapple" and strike > still * (sw.grapple_strike_mult - 0.1) and player.grapple.hooked_enemy() == null, "%.1f vs %.1f" % [strike, still])
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -8.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 2.0
	await _frames(2)
	sw.slash()
	var waiting: bool = sw._strike_wait > 0.0 and not sw.swinging()
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(3)
	_check("...flying in, it waits and strikes on arrival", waiting and sw.swinging() and sw.move == "grapple", waiting)
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	player.grapple.consume_hook_punch()
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Plunge: in the air looking down, a slash dives blade-first; landing hits round you.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -1.6)
	player.global_position = Vector3(300, 6.0, 0)
	player.reset_physics_interpolation()
	player.head.rotation.x = -1.0
	await _frames(2)
	var h_pl: float = tgt.health.health
	sw.slash()
	var dove: bool = sw._plunging and player.slam.active()
	for i in 90:
		await physics_frame
		if not sw._plunging:
			break
	await _hitstop_over()
	_check("plunge: dives and hits hard on landing", dove and not sw._plunging and h_pl - tgt.health.health > sw.damage * sw.plunge_mult * 0.5, "%s %.1f" % [dove, h_pl - tgt.health.health])
	player.head.rotation.x = 0.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	await _sword_feel_checks(player, sw, tgt, place, slash_dmg)
	# Sword only: no guns at all; off again gives the guns back. Turning the sword off drops it.
	sw.sword_only = true
	_check("sword only: just the sword", g.player.arsenal.loadout() == [SWORD] and g.player.arsenal.weapon == SWORD, g.player.arsenal.loadout())
	sw.sword_only = false
	_check("sword only off: guns back", g.player.arsenal.loadout().has(RIFLE) and g.player.arsenal.loadout().has(SWORD))
	sw.enabled = false
	_check("sword off while held: back to the rifle", g.player.arsenal.weapon == RIFLE and not g.player.arsenal.loadout().has(SWORD), g.player.arsenal.weapon)
	sw.enabled = true
	await process_frame
	await process_frame   # process_frame fires before the nodes' _process: wait one more
	_check("rifle back: gun model shows, blade hides", g.view.visible and not sw._pivot.visible)
	tgt.queue_free()
	pad.queue_free()
	if is_instance_valid(proj):
		proj.queue_free()
	player.respawn()
	await _frames(5)


# How a cut feels (Sword > Feel): the snap swing, one-cut kills, flick-steered cuts, the reach glint,
# a dash that cuts each body as you pass it.
func _sword_feel_checks(player, sw, tgt, place: Callable, slash_dmg: Callable) -> void:
	# Snap: the blade is fastest in the middle of the cut (where it crosses the crosshair), not at the start.
	sw.quick_cut = false
	sw.slash()
	var s: float = sw.hit_start * sw._swing_len / sw.swing_time
	var e: float = sw.hit_end * sw._swing_len / sw.swing_time
	var speeds: Array = []
	var prev := 0.0
	for i in 11:
		sw._swing_t = lerpf(s, e, i / 10.0)
		var k: float = sw._cut_k()
		if i > 0:
			speeds.append(k - prev)
		prev = k
	var fastest: int = speeds.find(speeds.max())
	_check("snap cut: coils back first, fastest mid-cut", sw.swing_style == 1 and sw._coil_k() < 0.0 and fastest >= 3 and fastest <= 6, [fastest, speeds.size()])
	# Quick cut: no coil, the blade crosses the crosshair within ~3 frames of the click.
	sw.quick_cut = true
	var cross_t := -1.0
	for i in 30:
		sw._swing_t = i * 0.004
		if sw._cut_k() >= sw._arc_start(0):
			cross_t = sw._swing_t
			break
	_check("quick cut: no coil, crosses the crosshair within 0.05 s", sw._coil_k() == 0.0 and cross_t > 0.0 and cross_t <= 0.05, cross_t)
	# Sway: the blade trails a turn (turning left, it drifts right, tip yawed right), drops behind a
	# jump, is pulled back by running; standing still with a still view it sits at rest.
	var turn: Array = sw.sway_target(Vector2(3.0, 0.0), Vector3.ZERO)
	var jump: Array = sw.sway_target(Vector2.ZERO, Vector3(0, 8.0, 0))
	var run: Array = sw.sway_target(Vector2.ZERO, Vector3(0, 0, -20.0))
	var still: Array = sw.sway_target(Vector2.ZERO, Vector3.ZERO)
	_check("sway: trails the look, drops on a jump, pulled back by speed, still at rest", turn[0].x > 0.01 and turn[1].y < -0.05 and jump[0].y < -0.02 and run[0].z > 0.03 and still[0] == Vector3.ZERO and still[1] == Vector3.ZERO, [turn, jump, run])
	_held_motion_checks(player)
	# Trailing hold: the fist leads; the blade starts streaming back behind you and has whipped
	# round to point ahead by the time it crosses the crosshair. Raised: no lag.
	var t_start: Vector3 = sw._arc_pose(0, sw._coil_k())[1]
	var t_hit: Vector3 = sw._arc_pose(0, sw._arc_start(0))[1]
	sw.hold = 0
	var r_start: Vector3 = sw._arc_pose(0, sw._coil_k())[1]
	sw.hold = 1
	_check("trailing hold: blade trails back, whips ahead by the hit (raised: no lag)", t_start.z > 0.2 and t_hit.z < -0.5 and r_start.z < 0.0, [t_start, t_hit, r_start])
	# Through: the hands carry the handle across, right to left, passing the middle (out in front)
	# as the blade crosses the crosshair.
	var h0: Vector3 = sw._arc_pose(0, 0.0)[0]
	var hm: Vector3 = sw._arc_pose(0, sw._arc_start(0))[0]
	var h1: Vector3 = sw._arc_pose(0, 1.0)[0]
	_check("through cut: the handle crosses the screen at arm's length", h0.x > 0.25 and absf(hm.x) < 0.12 and hm.z < -0.4 and h1.x < -0.2, [h0, hm, h1])
	# Near grip: at rest the hilt sits low and close, in the corner, like a gun's grip (far: out in front).
	sw.grip = 0
	var far_at: Vector3 = sw.rest_pose(0.0)[0]
	sw.grip = 1
	var near_at: Vector3 = sw.rest_pose(0.0)[0]
	_check("near grip: the hilt rests low and close in the corner (far: out in front)", near_at.y < far_at.y - 0.06 and near_at.z > far_at.z + 0.08, [near_at, far_at])
	# ...the same up and down: the overhead brings the handle down, the second cut and an upward
	# flick carry it up; the slide sweep and grapple strike travel too.
	sw._steer_u = Vector3(0, -1, 0)
	var ys := []
	for c in [2, 1, 6, 3, 5]:
		ys.append([sw._arc_pose(c, 0.0)[0], sw._arc_pose(c, 1.0)[0]])
	_check("through cut: down (overhead), up (second cut, flick up), the sweep and grapple strike travel", ys[0][0].y - ys[0][1].y > 0.4 and ys[1][1].y - ys[1][0].y > 0.25 and ys[2][1].y - ys[2][0].y > 0.4 and ys[3][0].x - ys[3][1].x > 0.4 and ys[4][0].distance_to(ys[4][1]) > 0.5, ys)
	# Far wind-up: a cut starting by the cocked rest is instant; one starting on the far side gets time.
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	var rp: Array = sw.rest_pose(0.0)
	sw._pose_xf = Transform3D(sw._blade_basis(rp[1], rp[2]), rp[0])
	sw.step = 2   # -> cut 0 (starts on the right, by the rest)
	sw._since_end = 0.0
	sw.slash()
	var near_wind: float = sw._windup
	sw._pose_xf = Transform3D(sw._blade_basis(rp[1], rp[2]), rp[0])
	sw.slash()   # -> cut 1 (rises from low on the left)
	var far_wind: float = sw._windup
	# Body dip: the view sinks into the cut, then comes back up.
	var dip_max := 0.0
	for i in 12:
		await process_frame
		dip_max = maxf(dip_max, player.camera.melee_dip)
	_check("far wind-up: instant from the cocked rest, a moment from the far side", near_wind < 0.01 and far_wind > 0.015 and far_wind <= sw.far_windup, [near_wind, far_wind])
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	await _hitstop_over()
	await _frames(30)
	_check("body dip: the view sinks into a cut and comes back up", dip_max > 0.02 and player.camera.melee_dip < 0.005, [dip_max, player.camera.melee_dip])
	# Recovery under: on the way back to rest the blade passes below the view (no sweep across it).
	var ep: Array = sw._arc_pose(0, 1.1)
	sw._end_hand = ep[0]
	sw._end_dir = ep[1]
	sw._recover_ok = true
	sw._since_end = sw.recover_time * 0.5
	sw._pose_xf = Transform3D()
	await _frames(2)
	var mid_y: float = sw._pose_xf.origin.y
	sw._since_end = 99.0
	_check("recovery: the blade drops out of view on the way back to rest", mid_y < -0.6, mid_y)
	# One cut, one kill: a running slash drops a regular enemy; standing still it doesn't.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	tgt.health.max_health = 60.0
	tgt.health.health = 60.0
	sw._peak = 0.0
	var weak: float = await slash_dmg.call()
	var alive_after_still: bool = tgt.health.health > 0.0
	tgt.health.health = 60.0
	place.call(0.0)
	sw._peak = player.run_speed
	await slash_dmg.call()
	_check("one cut kills a regular enemy on the move (not standing)", alive_after_still and weak < 60.0 and tgt.health.is_dead, [weak, tgt.health.health])
	tgt.health.revive()
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Steering: a flick to the right as you click: the cut starts on the left and runs right.
	place.call(0.0)
	await _frames(3)
	sw._flick = Vector2(20.0, 0.0)
	sw.slash()
	var steered: bool = sw._cut() == 6 and sw._cut_axis(6).x < -0.9
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	sw._flick = Vector2.ZERO
	sw.slash()
	var plain_cut: int = sw._cut()
	_check("a mouse flick steers the cut its way; no flick, the combo cut", steered and plain_cut != 6, [steered, plain_cut])
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Reach glint: something in cutting reach in front lights the edge; nothing there, it doesn't.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(10)
	var lit: bool = sw._in_reach
	tgt.global_position = Vector3(330, 0, 0)
	await _frames(10)
	_check("the edge glints when something is in reach", lit and not sw._in_reach, [lit, sw._in_reach])
	# Dash: each body is cut as you pass it (blade still drawn), before the release.
	place.call(0.0)
	tgt.global_position = Vector3(301.2, 0, -3.0)
	await _frames(2)
	var during := [false]
	sw.slashed.connect(func(_r) -> void: during[0] = sw._hold_draw, CONNECT_ONE_SHOT)
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	for i in 40:
		await physics_frame
		if not sw.swinging():
			break
	await _hitstop_over()
	_check("dash cut: each body is cut as you pass it", during[0], during)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(int(sw.combo_window * 60.0) + 6)


## Reading your attacks (ThreatReader + ThreatSense): a held aim counts, a quick one
## doesn't; a rail charge and a shot are seen at once; a hunter hops out of a held aim
## (then cools down) but never mid-lunge; a floater swerves from a rail charge; the
## master switch off = nobody reads you.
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
	var r = load("res://scripts/enemies/foes/rusher.gd").new()
	r.position = Vector3(-8, 0.05, -4)
	lvl.add_child(r)
	await physics_frame
	r.set_physics_process(false)   # a still target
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
	r.queue_free()
	# Hunter: hops out of a held aim, once (cooldown), never mid-lunge.
	var h = load("res://scripts/enemies/foes/hunter.gd").new()
	h.position = Vector3(-8, 0.05, -6)
	lvl.add_child(h)
	await physics_frame
	h.read_chance = 1.0
	h.read_time = 0.1
	h.aggro = true
	h.state = h.S.CIRCLE
	h._t = 99.0   # no turn to go in
	var hopped := false
	var was: Vector3 = h.global_position
	for i in 60:
		_aim_at(player, _combat().center(h))
		await physics_frame
		if h.sense.reacts > 0:
			hopped = h.state == h.S.DODGE
			break
	await _frames(15)
	var moved: float = h.global_position.distance_to(was)
	h._t = 99.0
	for i in 90:
		if h.state == h.S.CIRCLE:
			h._t = 99.0
		_aim_at(player, _combat().center(h))
		await physics_frame
	_check("reading: a hunter hops out of a held aim, then cools down", hopped and moved > 1.0 and h.sense.reacts == 1 \
		and h.sense.last_kind == player.threat.AIM, [hopped, moved, h.sense.reacts])
	h.sense._cd = 0.0
	h.state = h.S.LUNGE
	h._on_attack_seen(player.threat.AIM, Vector3.FORWARD)
	_check("reading: a hunter mid-lunge doesn't hop (that stays your window)", h.state == h.S.LUNGE and h.sense.reacts == 1, h.state)
	h.state = h.S.CIRCLE
	lab.set_value("Reading you", "enabled", false)
	for i in 30:
		_aim_at(player, _combat().center(h))
		await physics_frame
	_check("reading: off = no enemy reads you", reader.read(h) == 0 and h.sense.reacts == 1, [reader.read(h), h.sense.reacts])
	lab.set_value("Reading you", "enabled", null)
	h.queue_free()
	# Floater: swerves from a rail charge.
	var w = load("res://scripts/enemies/foes/wisp.gd").new()
	w.position = Vector3(-8, 6, -6)
	w.orbit_radius = 0.0
	w.flee_distance = 0.0
	lvl.add_child(w)
	await physics_frame
	w.health.health = 100000.0
	w.read_chance = 1.0
	w.read_time = 0.05
	w.aggro = true
	gun.set_physics_process(false)
	gun.charging = true
	var swerved := false
	for i in 30:
		_aim_at(player, _combat().center(w))
		await physics_frame
		if w.sense.reacts > 0:
			swerved = Vector2(w.velocity.x, w.velocity.z).length() > 5.0
			break
	gun.charging = false
	gun.set_physics_process(true)
	_check("reading: a floater swerves from a rail charge", swerved and w.sense.last_kind == player.threat.CHARGE, [swerved, w.sense.reacts])
	w.queue_free()
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	lvl.queue_free()
	await _frames(3)


## A bare enemy for the explosive checks: a capsule that adds up what hits it.
class BlastDummy extends Node3D:
	var taken := 0.0
	var hits := 0
	func _ready() -> void:
		add_to_group("enemies")
	func get_hit_capsule() -> Array:
		return [global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.5, 0.5]
	func take_hit(amount: float, _at: Vector3):
		taken += amount
		hits += 1
		var r = load("res://scripts/combat/hit_result.gd").new()
		r.damage = amount
		return r


func _blast_dummy(pos: Vector3) -> Node3D:
	var d := BlastDummy.new()
	root.add_child(d)
	d.global_position = pos
	return d


func _new_grenade(belt, pos: Vector3, vel: Vector3, grav := 0.0) -> Node3D:
	var g = load("res://scripts/combat/grenade.gd").new()
	g.owner_thrower = belt
	g.velocity = vel
	g.gravity = grav
	g.fuse = belt.fuse
	root.add_child(g)
	g.global_position = pos
	return g


func _explosive_checks(player) -> void:
	var belt = player.items.get_item(&"explosive")
	var blasts := []
	var on_blast := func(at: Vector3, hits: int) -> void: blasts.append([at, hits])
	belt.blasted.connect(on_blast)
	_check("explosives: on the throwables belt, selected (HUD and D-pad see it)", player.items.belt(&"throw").size() == 1 and player.items.belt(&"throw")[0] == belt and player.items.current(&"throw") == belt and belt.charges == float(belt.charges_max), [player.items.belt(&"throw").size(), belt.charges])
	# A thrown one goes off on the first body it touches, full damage at the centre.
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var dummy := _blast_dummy(Vector3(-30, 0.05, 22))
	await _frames(3)
	var g = belt.throw()
	var flew := 0
	while is_instance_valid(g) and flew < 60:
		await physics_frame
		flew += 1
	await _hitstop_over()
	_check("explosives: thrown, it goes off on touching an enemy (full damage, no dud)", blasts.size() == 1 and dummy.hits == 1 and dummy.taken > belt.damage * 0.85 and flew < 30, [blasts.size(), dummy.taken, flew])
	_check("explosives: a throw spends a charge", belt.charges < float(belt.charges_max) and belt.charges >= float(belt.charges_max) - 1.0, belt.charges)
	# Falloff: 2.5 m from the body's surface = halfway down to the edge share; past the radius = nothing.
	dummy.taken = 0.0
	dummy.hits = 0
	_put(player, Vector3(-30, 0.05, 40))   # out of push range
	belt.blast(Vector3(-30, 1.0, 22) + Vector3(0, 0, 0.5 + 2.5), 1.0, false)
	var want: float = belt.damage * lerpf(1.0, belt.edge_damage, 0.5)
	_check("explosives: damage falls off with distance", absf(dummy.taken - want) < 1.0, [dummy.taken, want])
	dummy.taken = 0.0
	belt.blast(Vector3(-30, 1.0, 22) + Vector3(0, 0, 0.5 + belt.blast_radius + 0.3), 1.0, false)
	_check("explosives: nothing past the blast radius", dummy.taken == 0.0, dummy.taken)
	# The 3-2-1 countdown: the blast can't hurt anything yet.
	var run = get_first_node_in_group("run")
	var was = run.state
	run.state = run.State.WARMUP
	belt.blast(Vector3(-30, 1.0, 22), 1.0, false)
	run.state = was
	await _hitstop_over()
	_check("explosives: no damage during the countdown", dummy.taken == 0.0, dummy.taken)
	# No duds: touching nothing, it still goes off when the fuse runs out (not before).
	blasts.clear()
	var hang = _new_grenade(belt, Vector3(-30, 60, 30), Vector3.ZERO)
	await _frames(int(belt.fuse * 60.0) - 8)
	var early := blasts.size()
	await _frames(14)
	_check("explosives: touching nothing, it goes off at the fuse (not before)", early == 0 and blasts.size() == 1 and not is_instance_valid(hang), [early, blasts.size()])
	# Shoot it: it goes off where it hangs, bigger.
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.arsenal.switch_to(0)
	await _frames(40)
	blasts.clear()
	var eye: Vector3 = player.camera.global_position
	var target = _new_grenade(belt, eye + Vector3(0, 0, -6), Vector3.ZERO)
	var power := [-1.0]   # (a lambda gets a copy of a plain float)
	target.exploded.connect(func(_at: Vector3, _h: int) -> void: power[0] = target.power)
	await _frames(2)
	player.gun.shoot()
	await _frames(1)
	_check("explosives: shot in the air, it goes off there, bigger", blasts.size() == 1 and power[0] == belt.shot_power and (blasts[0][0] as Vector3).distance_to(eye + Vector3(0, 0, -6)) < 0.3, [blasts.size(), power[0]])
	await _hitstop_over()
	# Punch it: it flies where you look, faster, stronger.
	var ball = _new_grenade(belt, eye + Vector3(0.3, 0, -1.6), Vector3(0, 0, 3))
	await _frames(int(player.melee.cooldown * 60.0) + 2)   # the punch cools down from nothing here
	ball.global_position = eye + Vector3(0.3, 0, -1.6)
	player.melee.punch()
	await _frames(2)
	_check("explosives: a punch bats it where you look, faster and stronger", is_instance_valid(ball) and ball.batted and ball.velocity.normalized().dot(Vector3.FORWARD) > 0.95 and absf(ball.velocity.length() - belt.bat_speed) < 1.0 and ball.power == belt.bat_power, [ball.batted if is_instance_valid(ball) else "gone", ball.velocity if is_instance_valid(ball) else null])
	if is_instance_valid(ball):
		ball.queue_free()
	# Blast-jump: one at your feet throws you up, and doesn't hurt you.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(10)
	await _hitstop_over()   # (the punch above froze time for a moment: the rise would be measured slowed)
	var jump_h: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	var hp: float = player.health
	var y0: float = player.global_position.y
	belt.blast(player.global_position + Vector3(0, 0.1, 0), 1.0, false)
	var top := y0
	for i in 60:
		await physics_frame
		top = maxf(top, player.global_position.y)
	_check("explosives: blast-jump off your own feet (free: no damage)", top - y0 > 2.0 * jump_h and player.health == hp, [top - y0, jump_h, player.health])
	# Wall hug: thrown point blank into a wall, it goes off right there (a wall blast-jump).
	var wall := _test_box(Vector3(-30, 2, 29.0), Vector3(6, 4, 0.4))
	_put(player, Vector3(-30, 0.05, 29.6))
	player.rotation.y = 0.0
	await _frames(3)
	blasts.clear()
	belt.charges = float(belt.charges_max)
	var pb = belt.throw()
	_check("explosives: point blank into a wall, it goes off there and pushes you back (never into the floor)", pb == null and blasts.size() == 1 and player.velocity.z > 5.0 and player.velocity.y >= 0.0, [pb, blasts.size(), player.velocity])
	wall.queue_free()
	# The button itself (G / Circle) throws one.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(25)   # past the throw cooldown
	belt.charges = float(belt.charges_max)
	Input.action_press("throw")
	await _frames(2)
	Input.action_release("throw")
	_check("explosives: the throw button throws one", belt.charges < float(belt.charges_max), belt.charges)
	await _frames(40)
	await _hitstop_over()
	# Charges run out and come back on their own.
	belt.charges = 0.0
	var spent: bool = not belt.can_use()
	var refill: float = belt.refill_time
	belt.refill_time = 0.25
	await _frames(20)
	_check("explosives: out of charges, then they come back", spent and belt.charges >= 1.0, [spent, belt.charges])
	belt.refill_time = refill
	# The blast wipes enemy shots inside it.
	var shot = load("res://scripts/enemies/projectile.gd").new()
	root.add_child(shot)
	shot.global_position = Vector3(-30, 40, 30)
	belt.blast(Vector3(-30, 41, 30), 1.0, false)
	await _frames(1)
	_check("explosives: the blast wipes enemy shots inside it", not is_instance_valid(shot))
	dummy.queue_free()
	belt.blasted.disconnect(on_blast)
	belt.refill()
	player.respawn()
	await _frames(5)


## The sniper (key 4): from the hip it sprays wide; fully scoped it's dead on, standing,
## running or in the air. A scoped head hit takes out a 100-health target in one shot (x3), a body
## hit does its plain damage, and nothing goes through. After the shot the bolt works: you
## drop out of the scope, the casing flies as the bolt comes back, the gun can't fire again
## until the bolt is home, and holding aim puts you back in the scope.
func _sniper_checks(gun, hud_x) -> void:
	var player = gun.player
	var W = load("res://scripts/weapons/weapons.gd")
	var SNIPER: int = W.slot_of(&"sniper")
	var pad := _test_box(Vector3(260, -0.5, 0), Vector3(20, 1, 80))
	var near = load("res://scenes/enemies/target.tscn").instantiate()
	var behind = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(near)
	root.add_child(behind)
	near.health.max_health = 100.0
	near.health.health = 100.0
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
		and gun.stats.pierce == 0 and gun.stats.damage * gun.stats.head_mult >= 100.0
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
	var scope_ok: bool = gun.aim_amount >= 0.95 and not gun.view.visible and hip_ok and still < 0.002 and hud_x.crosshair_style() == 2
	# Scoped, on the run and in the air: still dead on (the hip spread there is wide).
	Input.action_press("move_left")
	await _frames(30)
	var running: float = gun.current_spread()
	var run_raw: float = gun._move_add
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(12)
	var airborne: bool = not player.is_on_floor() and gun._air_add > 0.03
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
	gun.hit_confirmed.connect(grab)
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
	gun.hit_confirmed.disconnect(grab)
	gun.bolt_pulled.disconnect(on_pull)
	await _frames(int(cycle * 60.0) + 5)
	_check("sniper: hip fire 0.03 still, 0.012 crouched still, wild moving, settling after a stop; fully scoped dead on (still, running, in the air); scoped head shot one-shots 100 health (x3), body = plain damage, nothing goes through; the bolt unscopes, throws the casing at the pull, blocks a 2nd shot till home, rescopes; own sounds",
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
	var far = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(far)
	far.health.max_health = 100000.0
	far.health.health = 100000.0
	far.global_position = Vector3(600, 0, -200)
	await _frames(5)
	var results := []
	var grab_hit := func(r: HitResult) -> void: results.append(r)
	gun.hit_confirmed.connect(grab_hit)
	ends.clear()
	gun.try_fire()
	var level_crit: bool = results.size() == 1 and results[0].crit
	var level_end: Vector3 = ends[0] if not ends.is_empty() else Vector3.ZERO
	await _until_bolt_home(gun)
	await _frames(int(gun.stats.ads_time * 60.0) + 30)   # (back in the scope, the kick settled)
	var half_fov: float = deg_to_rad(player.camera.fov) * 0.5
	var tick_px: float = hud_x.holdover_px(200.0)
	player.head.rotation.x = atan(tick_px / (hud_x.size.y * 0.5) * tan(half_fov))   # the 200 m tick put where the dot was
	await _frames(3)
	results.clear()
	ends.clear()
	gun.try_fire()
	var tick_crit: bool = results.size() == 1 and results[0].crit
	var tick_end: Vector3 = ends[0] if not ends.is_empty() else Vector3.ZERO
	Input.action_release("aim")
	gun.shot.disconnect(grab)
	gun.hit_confirmed.disconnect(grab_hit)
	_check("sniper drop: none to 150 m, 0.6 m at 200, more past it; a level shot lands that low on walls; the 200 m scope tick on a head 200 m off hits it, level aim doesn't",
		curve_ok and walls_ok and not level_crit and tick_crit and tick_px > 0.0,
		[curve_ok, lows, s.drop_at(150.0), level_crit, level_end, tick_crit, tick_end, tick_px, eye_y, far.global_position, player.camera.global_position, player.head.rotation.x])
	await _until_bolt_home(gun)
	far.queue_free()
	lane.queue_free()
	player.head.rotation.x = 0.0
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	player.respawn()
	await _frames(5)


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
	var breathes: bool = not floor_ok or (hi - lo > 0.001 and hi - lo < 0.012)
	player.velocity = vel_was
	player.rotation.y = yaw_was
	var rifle = load("res://resources/weapons/rifle.tres")
	var shotgun = load("res://resources/weapons/shotgun.tres")
	var sniper = load("res://resources/weapons/sniper.tres")
	var weights: bool = sniper.handling_weight > shotgun.handling_weight and shotgun.handling_weight > rifle.handling_weight
	var carries: bool = rifle.carry_turn != shotgun.carry_turn and shotgun.carry_turn != sniper.carry_turn and rifle.carry_turn != sniper.carry_turn
	_check("held motion: a heavier weapon trails a turn wider and settles later; a big fall dips it more than a hop; a hit from the left knocks it right; still, it breathes; each gun its own weight and sprint carry",
		wider and later and landing and knocked and breathes and weights and carries,
		[wider, light.offset.x, heavy.offset.x, settled, dips, knocked, hit.offset.x, floor_ok, hi - lo, weights, carries])


## Every .tres / .tscn under `dir` (the tag check reads them as text).
func _data_files(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tres") or f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_data_files(dir.path_join(sub)))
	return out
