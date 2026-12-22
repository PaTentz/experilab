extends "res://tests/smoke/style.gd"
## Rip it out (docs/rip_it_out.md), step 1: the book, each enemy's supply, shards that fly to you.


func _rip_checks(player) -> void:
	var rp = player.rip
	_rip_clear()   # (shards other sections left behind: a killed enemy spills what it held)
	var hs = player.healing
	var keep := [rp.on, player.health, player.invulnerable, hs.rally]
	rp.on = true
	hs.hits_heal = false   # (nor this)
	hs.rally = false   # (rally would heal from the same hits: only the rip is measured)
	player.style.boosts_heals = false   # (the style rank these hits build would multiply the heals measured here; the rules below turn it on)
	player.invulnerable = false
	player.style.reset()
	var C = _combat()
	var b = rp.book
	# The book: which hits rip, which don't.
	var hammer = load("res://resources/weapons/hammer/hammer_weapon.tres")
	var chainsaw = load("res://resources/weapons/chainsaw/chainsaw_weapon.tres")
	var whip = load("res://resources/weapons/plasma_whip/plasma_whip_weapon.tres")
	var shotgun = load("res://resources/weapons/shotgun/shotgun_weapon.tres")
	var id_of := func(kind: StringName, w: StringName, a: StringName) -> String:
		var r = b.find(kind, w, a)
		return String(r.id) if r != null else ""
	var finds := [id_of.call(&"punch", &"plasma_whip", &"pull"), id_of.call(&"hook", &"", &""), id_of.call(&"punch", &"chainsaw", &"rip"),
		id_of.call(&"punch", &"", &""), id_of.call(&"punch", &"hammer", &"uppercut"),
		id_of.call(&"punch", &"chainsaw", &"cut"), id_of.call(&"hit", &"shotgun", &"fire"), id_of.call(&"punch", &"hammer", &"swing")]
	_check("rip book: whip pull, hook punch, chainsaw rip, a bare punch and the hammer uppercut rip; a chainsaw cut, a shotgun shot and a hammer swing don't",
		finds == ["whip_pull", "hook_punch", "chainsaw_rip", "punch", "uppercut", "", "", ""], finds)
	var RD = load("res://scripts/rip/rip_def.gd")
	var kinds: Array = load("res://scripts/combat/hit_kinds.gd").all().map(func(k) -> StringName: return k.id)
	var odd_rows := []
	for r in b.rows:
		var d = load("res://resources/weapons/%s_def.tres" % r.weapon) if RD.weapon_ids().has(String(r.weapon)) else null
		var acts: Array = d.actions.map(func(a) -> StringName: return a.id) if d != null else []
		if (r.hit_kind != &"" and not kinds.has(r.hit_kind)) or (r.weapon != &"" and (d == null or d.id != r.weapon)) or (r.action != &"" and not acts.has(r.action)):
			odd_rows.append([r.id, r.hit_kind, r.weapon, r.action, acts])
	_check("rip book: every row names a kind of hit, a weapon and an action that exist", odd_rows.is_empty() and b.rows.size() > 5, odd_rows)
	# A real dummy (400 health: holds a quarter, at most 40).
	var f = _spawn_fighter(player.global_position + Vector3(0, 0, -3))
	await _frames(3)
	f.target = player
	rp.refill()
	rp._hook_fighters()
	var full: float = rp.supply_of(f)
	var keep_own: float = f.def.rip_supply
	f.def.rip_supply = 12.0
	rp.refill()
	var own: float = rp.supply_of(f)
	f.def.rip_supply = keep_own
	rp.refill()
	# A hook punch through a real hit: 8 out of its supply, 3 shards, you heal when they land.
	player.health = 50.0
	C.arm(null)
	C.strike_bare(f, &"hook", 0.5, f.global_position + Vector3.UP * 0.9)
	var shards := _rip_shards()
	var mid: float = player.health   # (in flight: not healed yet)
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	var hooked: float = player.health - 50.0
	var left_after: float = rp.supply_of(f)
	# A chainsaw cut (its weapon armed, a "punch" kind) rips nothing; its rip does.
	C.arm(chainsaw, &"cut")
	C.strike(f, &"punch", 0.5, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var cut_shards := _rip_shards()
	C.arm(chainsaw, &"rip")
	C.strike(f, &"punch", 0.5, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var rip_shards := _rip_shards()
	# A gun rips nothing.
	C.arm(shotgun, &"fire")
	C.strike(f, &"hit", 0.5, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var gun_shards := _rip_shards() - rip_shards
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	# Dry: it only gives what's left.
	var row = b.find(&"hook", &"", &"")
	rp._supply[f.get_instance_id()] = 3.0
	player.health = 50.0
	var took: float = rp.tear(f, row)
	var dry: float = rp.tear(f, row)
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	var dry_heal: float = player.health - 50.0
	_check("rip: a dummy with 20 health holds 40 (the cap; its file can say 12); a real hook punch tears 8 out as 3 shards that heal you when they land (not before), its supply down to 32; a chainsaw cut rips nothing, its rip does; a gun nothing; a nearly dry one gives only its last 3, then nothing",
		is_equal_approx(full, 40.0) and is_equal_approx(own, 12.0) and shards == 3 and is_equal_approx(mid, 50.0) and is_equal_approx(hooked, 8.0)
		and is_equal_approx(left_after, 32.0) and cut_shards == 0 and rip_shards == 3 and gun_shards == 0
		and is_equal_approx(took, 3.0) and is_equal_approx(dry, 0.0) and is_equal_approx(dry_heal, 3.0),
		[full, own, shards, mid, hooked, left_after, cut_shards, rip_shards, gun_shards, took, dry, dry_heal])
	# Its rules: full health wastes it; the style rank multiplies it; poisoned heals nothing (grey); off = nothing.
	var whys: Array = []
	var note_why := func(_a: float, why: String) -> void: whys.append(why)
	hs.healed.connect(note_why)
	rp.refill()
	player.health = player.max_health
	rp.tear(f, row)
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	var wasted: bool = is_equal_approx(player.health, player.max_health) and is_equal_approx(rp.supply_of(f), 32.0)
	var m = player.style
	m.boosts_heals = true
	_style_found_all(m)
	m.points = m._points_at(2.5)   # (B: heals x1.4)
	m._update_rank(false)
	player.health = 50.0
	rp.tear(f, row)
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	var ranked: float = player.health - 50.0
	hs.healed.disconnect(note_why)
	var as_rip: bool = not whys.is_empty() and whys.all(func(w: String) -> bool: return w == "rip")
	m.reset()
	player.conditions._no_heal = true
	player.health = 50.0
	rp.tear(f, row)
	var grey: bool = _rip_last_color().is_equal_approx(Color(0.5, 0.5, 0.5))
	await _until(func() -> bool: return _rip_shards() == 0, int((rp.flight_time + 0.4) * 60.0))   # (every shard landed)
	var poisoned: float = player.health - 50.0
	player.conditions._no_heal = false
	rp.on = false
	player.health = 50.0
	C.arm(null)
	C.strike_bare(f, &"hook", 0.5, f.global_position + Vector3.UP * 0.9)
	var off_shards := _rip_shards()
	rp.on = true
	# Style freshness, fixed along the way: a swung weapon (struck as "punch" with itself armed)
	# wears its own action, not the bare punch.
	var HI = load(STYLE_HIT)
	var h = HI.make(1.0, Vector3.FORWARD, "test")
	h.kind = &"punch"
	h.weapon = hammer
	h.action = &"swing"
	var swung: String = m._thing_of(h)
	h.weapon = null
	var bare: String = m._thing_of(h)
	f.queue_free()
	await _hitstop_over()
	player.health = keep[1]
	rp.on = keep[0]
	player.invulnerable = keep[2]
	hs.rally = keep[3]
	hs.hits_heal = true
	rp.refill()
	load("res://scripts/style/style_found.gd").use_file(load("res://scripts/style/style_found.gd").PATH)
	await _rip_spill_checks(player)
	await _rip_more_checks(player)
	await _floor_under_a_body_check(player)
	await _one_hit_one_rip_check(player)
	_check("rip rules: at full health a shard is wasted (the supply still spent); it heals as 'rip'; at style rank B (x1.4) a hook punch heals 11.2; poisoned, its shards are grey and heal nothing; switched off nothing rips; (style freshness) a hammer swing wears 'hammer/swing', a bare punch 'punch'",
		wasted and as_rip and is_equal_approx(ranked, 11.2) and grey and is_equal_approx(poisoned, 0.0) and off_shards == 0 and swung == "hammer/swing" and bare == "punch",
		[wasted, as_rip, whys, ranked, grey, poisoned, off_shards, swung, bare])


## Rip shards flying now (in the scene).
func _rip_shards() -> int:
	var n := 0
	for c in _rip_world().get_children():
		if c.get_script() == load("res://scripts/rip/rip_shard.gd") and not c.is_queued_for_deletion():
			n += 1
	return n


func _rip_last_color() -> Color:
	var col := Color.BLACK
	for c in _rip_world().get_children():
		if c.get_script() == load("res://scripts/rip/rip_shard.gd"):
			col = c.color
	return col


func _rip_world() -> Node:
	return current_scene if current_scene != null else root


# Step 2: a slam (or the hammer's overhead) spills its shards on the floor around the enemy;
# far away they lie there, within the magnet range they drift to you and heal; at full health
# they wait; they fade when their time is up; a dying enemy spills what it still held.
func _rip_spill_checks(player) -> void:
	var rp = player.rip
	_rip_clear()   # (shards other sections left behind: a killed enemy spills what it held)
	var hs = player.healing
	var keep := [player.global_position, player.health, player.invulnerable, hs.rally, rp.floor_time, player.gravity]
	hs.hits_heal = false   # (nor this)
	hs.rally = false
	player.invulnerable = true   # (the dummy stands still anyway)
	player.gravity = 0.0         # (it's moved around: it stays where it's put)
	player.style.reset()
	var C = _combat()
	var b = rp.book
	var id_of := func(kind: StringName, w: StringName, a: StringName, tags: PackedStringArray) -> String:
		var r = b.find(kind, w, a, tags)
		return String(r.id) if r != null else ""
	var finds := [id_of.call(&"slam", &"", &"", PackedStringArray(["slam"])), id_of.call(&"punch", &"hammer", &"uppercut", PackedStringArray(["heavy", "slam"])),
		id_of.call(&"punch", &"hammer", &"swing", PackedStringArray(["heavy"]))]
	var home: Vector3 = player.global_position
	var f = _spawn_fighter(home + Vector3(0, 0, -12))
	await _frames(3)
	f.target = player
	rp.refill()
	rp._hook_fighters()
	player.style._hook_fighters()
	player.style.boosts_heals = false   # (the rank these slams build would multiply the heals measured here: that's checked in 'rip rules')
	# A slam 12 m away: 3 shards spill and lie there.
	_style_found_all(player.style)
	player.health = 50.0
	C.arm(null)
	C.strike_bare(f, &"slam", 0.5, f.global_position + Vector3.UP * 0.5)
	var style_slam: bool = player.style.feed.any(func(e) -> bool: return String(e["text"]).ends_with("SLAM"))   # (style meter, fixed along the way)
	await create_timer(0.6).timeout
	var lying := _rip_lying()
	var near_body := true
	for s in _rip_list():
		near_body = near_body and s.global_position.distance_to(f.global_position) < rp.spill_radius + 0.6
	var far_heal: float = player.health - 50.0
	# Walk up to them: they drift in and heal 9.
	player.global_position = f.global_position + Vector3(0, 0, 2.5)
	await create_timer(rp.flight_time + 0.4).timeout
	var close_heal: float = player.health - 50.0
	var all_taken: bool = _rip_list().is_empty()
	# At full health they wait; hurt, they come.
	player.global_position = home
	player.health = player.max_health
	C.strike_bare(f, &"slam", 0.5, f.global_position + Vector3.UP * 0.5)
	await create_timer(0.6).timeout
	player.global_position = f.global_position + Vector3(0, 0, 2.5)
	await create_timer(0.5).timeout
	var waited: bool = _rip_lying() == 3
	player.health = 80.0
	await create_timer(rp.flight_time + 0.4).timeout
	var then_came: float = player.health - 80.0
	# They fade.
	player.global_position = home
	rp.floor_time = 0.4
	player.health = 50.0
	C.strike_bare(f, &"slam", 0.5, f.global_position + Vector3.UP * 0.5)
	await create_timer(1.3).timeout
	var faded: bool = _rip_list().is_empty() and is_equal_approx(player.health, 50.0)
	rp.floor_time = keep[4]
	# Death: what it still holds (40 - 3 slams of 9 = 13) spills at the body: 4 shards (one per 4).
	var held: float = rp.supply_of(f)
	f.health.health = 0.05
	C.arm(load("res://resources/weapons/shotgun/shotgun_weapon.tres"), &"fire")
	var rk = C.strike(f, &"hit", 20.0, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var burst := _rip_list().size()
	var dry: float = rp.supply_of(f)
	await create_timer(0.6).timeout
	var burst_lying := _rip_lying()
	player.global_position = f.global_position + Vector3(0, 0, 2.0)
	await create_timer(rp.flight_time + 0.4).timeout
	var burst_heal: float = player.health - 50.0
	for s in _rip_list():
		s.queue_free()
	if is_instance_valid(f):
		f.queue_free()
	await _hitstop_over()
	player.global_position = keep[0]
	player.health = keep[1]
	player.invulnerable = keep[2]
	hs.rally = keep[3]
	hs.hits_heal = true
	player.style.boosts_heals = true
	player.style.reset()
	player.gravity = keep[5]
	player.velocity = Vector3.ZERO
	rp.refill()
	_check("rip spills: a body slam and the hammer overhead spill (a hammer swing doesn't); a real body slam shows SLAM in the style feed; a slam 12 m away leaves 3 shards lying by the body, no heal; walk within range and they drift in: +9; at full health they wait, hurt they come (+9); they fade in time; a death spills the rest (13: 4 shards) and the supply is dry",
		finds == ["slam", "hammer_overhead", ""] and style_slam and lying == 3 and near_body and is_equal_approx(far_heal, 0.0) and is_equal_approx(close_heal, 9.0) and all_taken
		and waited and is_equal_approx(then_came, 9.0) and faded and is_equal_approx(held, 13.0) and rk != null and rk.killed and burst == 4 and is_equal_approx(dry, 0.0)
		and burst_lying == 4 and is_equal_approx(burst_heal, 13.0),
		[finds, style_slam, lying, near_body, far_heal, close_heal, all_taken, waited, then_came, faded, held, rk != null and rk.killed, burst, dry, burst_lying, burst_heal])


func _rip_list() -> Array:
	var out: Array = []
	for c in _rip_world().get_children():
		if c.get_script() == load("res://scripts/rip/rip_shard.gd") and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _rip_lying() -> int:
	return _rip_list().filter(func(s) -> bool: return s.lying()).size()


# Step 3: in the air it's doubled; a boss's new phase and a respawn fill an enemy's supply again;
# health that heals nothing is reported (wasted at full health, faded on the floor); the Codex's
# Heals page lists the rip book; the recordings count heals by source.
func _rip_more_checks(player) -> void:
	var rp = player.rip
	_rip_clear()   # (shards other sections left behind: a killed enemy spills what it held)
	var hs = player.healing
	var keep := [player.health, player.invulnerable, hs.rally, rp.floor_time]
	hs.hits_heal = false   # (nor this)
	hs.rally = false
	player.invulnerable = true
	player.style.reset()
	player.style.boosts_heals = false
	var f = _spawn_fighter(player.global_position + Vector3(0, 0, -4))
	await _frames(3)
	f.target = player
	rp.refill()
	rp._hook_fighters()
	var row = rp.book.find(&"hook", &"", &"")
	var ground_ok: bool = not f.in_air()
	f.push.lift(9.0)
	await physics_frame
	await physics_frame
	var up: bool = f.in_air()
	var air: float = rp.tear(f, row)   # 8 x2
	await create_timer(rp.flight_time + 0.3).timeout   # (its shards land before the counting below)
	f.queue_free()   # (with its brain off it never moves again to land: a fresh one, far away, for the rest)
	f = _spawn_fighter(player.global_position + Vector3(0, 0, -12))
	await _frames(3)
	f.target = player
	rp._hook_fighters()
	rp._supply[f.get_instance_id()] = 5.0
	f.phase_changed.emit(2)
	var phase_full: float = rp.supply_of(f)
	rp._supply[f.get_instance_id()] = 5.0
	player.respawned.emit()
	var respawn_full: float = rp.supply_of(f)
	# Lost health is reported.
	var losses := {}
	var note := func(a: float, why: String) -> void: losses[why] = float(losses.get(why, 0.0)) + a
	rp.lost.connect(note)
	player.health = player.max_health
	rp.tear(f, row)
	await create_timer(rp.flight_time + 0.3).timeout
	rp.floor_time = 0.3
	player.health = 50.0
	rp.tear(f, rp.book.find(&"hit", &"", &"", PackedStringArray(["slam"])))   # (far from you: lies there, fades)
	await create_timer(1.2).timeout
	rp.lost.disconnect(note)
	rp.floor_time = keep[3]
	# The Codex and the recordings.
	var pages := {}
	for e in load("res://scripts/ui/codex_data.gd").entries():
		pages[e["title"]] = e["body"]
	var heals := String(pages.get("Heals", ""))
	var codex_ok: bool = heals.contains("Rip it out") and heals.contains("hook punch 8") and heals.contains("body slam 9") and heals.contains("doubled")
	var tel = _tel()
	var bound: bool = tel._player == player
	var before: float = _stat("heal_rip")
	player.health = 50.0
	rp.tear(f, row)
	await create_timer(rp.flight_time + 0.3).timeout
	var counted: float = _stat("heal_rip") - before
	var out_counted: bool = _stat("rip_out") > 0.0
	# Bosses hold none: a real slam, punch and hook punch into what each of them holds.
	_rip_clear()
	var own: float = f.def.rip_supply
	var fell := {}
	player.health = 50.0
	for who: String in ["", "blade", "bride", "groom"]:   # ("": a normal enemy, so it's known the hits do tear)
		f.def.rip_supply = load("res://resources/enemies/%s/%s.tres" % [who, who]).rip_supply if who != "" else own
		for kind: StringName in [&"slam", &"punch", &"hook"]:
			rp.refill()
			_combat().arm(null)
			_combat().strike_bare(f, kind, 0.1, f.global_position + Vector3.UP * 0.5)
			fell["%s %s" % [who, kind]] = _rip_shards()
			_rip_clear()
	f.def.rip_supply = own
	_check("rip: a slam, a punch and a hook punch tear shards out of a normal enemy, none out of a boss (the Blade, the Bride, the Groom)",
		fell.keys().all(func(k: String) -> bool: return fell[k] > 0 if k.begins_with(" ") else fell[k] == 0), fell)
	f.queue_free()
	await _hitstop_over()
	player.health = keep[0]
	player.invulnerable = keep[1]
	hs.rally = keep[2]
	hs.hits_heal = true
	player.style.boosts_heals = true
	rp.refill()
	_check("rip more: on the floor no bonus, launched it's in the air and a hook punch tears 16 (x2); a new phase and a respawn fill it back to 40; health that heals nothing is reported (8 wasted at full health, 9 faded on the floor); the Codex's Heals page lists the rip book; the recordings count heal_rip (+8) and rip_out",
		ground_ok and up and is_equal_approx(air, 16.0) and is_equal_approx(phase_full, 40.0) and is_equal_approx(respawn_full, 40.0)
		and is_equal_approx(float(losses.get("wasted", 0.0)), 8.0) and is_equal_approx(float(losses.get("faded", 0.0)), 9.0)
		and codex_ok and (not bound or (is_equal_approx(counted, 8.0) and out_counted)) and bound,
		[ground_ok, up, air, phase_full, respawn_full, losses, codex_ok, bound, counted, out_counted])


## No shards around (other sections kill enemies: they spill what they held).
func _rip_clear() -> void:
	for s in _rip_list():
		s.free()


## What lands on the floor lands on the floor, not on the head of an enemy standing there: a spilled shard, the mark of a
## shot raining down, what a reaction leaves behind, a blade out of the floor, the fire an arrow leaves.
func _floor_under_a_body_check(player) -> void:
	var at := Vector3(900, 700, 900)
	var box := _test_box(at + Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	var small := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.0
	col.shape = cap
	col.position.y = 0.5
	small.add_child(col)
	root.add_child(small)
	small.global_position = at
	var f = _spawn_fighter(at + Vector3(6, 0, 0), {})
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var plain := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0, 1))
	var in_way: bool = plain.get("collider") == small   # (it does stand in the way)
	var volley = load("res://scripts/projectiles/volley.gd").new()
	var heights := [player.rip._floor_below(at).y, volley._floor_under(space, at).y, f.conditions._reactions._floor_under(at + Vector3.UP * 1.4).y]
	volley.free()
	# Blades sent up at you while you're in the air right over an enemy.
	var stab = load("res://scripts/projectiles/stab_def.gd").new()
	stab.count = 1
	var was_at: Vector3 = player.global_position
	player.global_position = f.global_position + Vector3.UP * 4.0
	for blade in load("res://scripts/projectiles/floor_stab.gd").line(stab, f, player, "test"):
		heights.append(blade.global_position.y)
		blade.free()
	player.global_position = was_at
	# A real fire arrow, down onto an enemy's head: its fire burns at the enemy's feet.
	var bow = load("res://resources/weapons/fire_bow/fire_bow_weapon.tres")
	var took := []
	f.hit_taken.connect(func(h, _r) -> void: took.append(snappedf(h.at.y - at.y, 0.1)))
	var were := get_nodes_in_group("projectiles_left")
	load("res://scripts/projectiles/shot.gd").fire_yours(bow.action(&"fire").shot, player, bow, f.global_position + Vector3.UP * 5.0, Vector3.DOWN)
	var fires := func() -> Array: return get_nodes_in_group("projectiles_left").filter(func(n) -> bool: return not were.has(n))
	await _until(func() -> bool: return not fires.call().is_empty(), 120)
	var fire_at: Array = fires.call().map(func(n) -> float: return n.global_position.y)
	for n in fires.call():
		n.queue_free()
	small.queue_free()
	f.queue_free()
	box.queue_free()
	await _frames(2)
	_check("what lands on the floor doesn't land on an enemy's head: a spilled shard, a raining shot's mark, what a reaction leaves behind, a blade out of the floor, the fire an arrow leaves",
		in_way and heights.size() == 4 and heights.all(func(y: float) -> bool: return absf(y - at.y) < 0.01) and not took.is_empty() and took[0] > 1.0 and fire_at.size() == 1 and absf(fire_at[0] - at.y) < 0.01,
		[in_way, heights, took, fire_at])


## One hit rips once: what it sets off in the enemy (a shock through wet: damage of its own, while the whip still pulls)
## isn't another pull.
func _one_hit_one_rip_check(player) -> void:
	var C = _combat()
	var rp = player.rip
	var book = load("res://resources/conditions/book.tres")
	var f = _spawn_fighter(player.global_position + Vector3(0, 0, -3), {"max_health": 400.0})
	await _frames(3)
	rp.refill()
	rp._hook_fighters()
	var ids := []
	var reactions := []
	var on_rip := func(id: StringName, _amount: float) -> void: ids.append(String(id))
	var on_reaction := func(r) -> void: reactions.append(String(r.id))
	rp.ripped.connect(on_rip)
	f.conditions.reacted.connect(on_reaction)
	f.conditions.apply(book.find(&"wet"))
	C.arm(load("res://resources/weapons/plasma_whip/plasma_whip_weapon.tres"), &"pull")
	C.now.builds = {book.find(&"shocked"): 1000.0}
	C.strike(f, &"punch", 1.0, C.center(f))
	C.disarm()
	rp.ripped.disconnect(on_rip)
	f.queue_free()
	await _frames(2)
	_rip_clear()
	rp.refill()
	_check("rip: a whip pull that sets off a shock in a wet enemy rips once, not once more for the shock", ids == ["whip_pull"] and reactions == ["chain_shock"], [ids, reactions])
