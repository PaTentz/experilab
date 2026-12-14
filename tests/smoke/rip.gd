extends "res://tests/smoke/style.gd"
## Rip it out (docs/rip_it_out.md), step 1: the book, each enemy's supply, shards that fly to you.


func _rip_checks(player) -> void:
	var rp = player.rip
	var hs = player.healing
	var keep := [rp.on, player.health, player.invulnerable, hs.rally]
	rp.on = true
	hs.rally = false   # (rally would heal from the same hits: only the rip is measured)
	player.invulnerable = false
	player.style.reset()
	var C = load("res://scripts/combat/combat.gd")
	var b = rp.book
	# The book: which hits rip, which don't.
	var hammer = load("res://resources/weapons/hammer_def.tres")
	var chainsaw = load("res://resources/weapons/chainsaw_def.tres")
	var whip = load("res://resources/weapons/plasma_whip_def.tres")
	var shotgun = load("res://resources/weapons/shotgun_def.tres")
	var id_of := func(kind: StringName, w: StringName, a: StringName) -> String:
		var r = b.find(kind, w, a)
		return String(r.id) if r != null else ""
	var finds := [id_of.call(&"punch", &"plasma_whip", &"pull"), id_of.call(&"hook", &"", &""), id_of.call(&"punch", &"chainsaw", &"rip"),
		id_of.call(&"punch", &"", &""), id_of.call(&"punch", &"hammer", &"uppercut"),
		id_of.call(&"punch", &"chainsaw", &"cut"), id_of.call(&"hit", &"shotgun", &"fire"), id_of.call(&"punch", &"hammer", &"swing")]
	_check("rip book: whip pull, hook punch, chainsaw rip, a bare punch and the hammer uppercut rip; a chainsaw cut, a shotgun shot and a hammer swing don't",
		finds == ["whip_pull", "hook_punch", "chainsaw_rip", "punch", "uppercut", "", "", ""], finds)
	# A real dummy (400 health: holds a quarter, at most 40).
	var f = load("res://scenes/kit/test_dummy.tscn").instantiate()
	root.add_child(f)
	f.global_position = player.global_position + Vector3(0, 0, -3)
	await _frames(3)
	f.brain_on = false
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
	C.strike_bare(f, &"hook", 10.0, f.global_position + Vector3.UP * 0.9)
	var shards := _rip_shards()
	var mid: float = player.health   # (in flight: not healed yet)
	await create_timer(rp.flight_time + 0.2).timeout
	var hooked: float = player.health - 50.0
	var left_after: float = rp.supply_of(f)
	# A chainsaw cut (its weapon armed, a "punch" kind) rips nothing; its rip does.
	player.arsenal.used.emit(chainsaw, &"cut")
	C.arm(chainsaw)
	C.strike(f, &"punch", 10.0, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var cut_shards := _rip_shards()
	player.arsenal.used.emit(chainsaw, &"rip")
	C.arm(chainsaw)
	C.strike(f, &"punch", 10.0, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var rip_shards := _rip_shards()
	# A gun rips nothing.
	player.arsenal.used.emit(shotgun, &"fire")
	C.arm(shotgun)
	C.strike(f, &"hit", 10.0, f.global_position + Vector3.UP * 0.9)
	C.disarm()
	var gun_shards := _rip_shards() - rip_shards
	await create_timer(rp.flight_time + 0.2).timeout
	# Dry: it only gives what's left.
	var row = b.find(&"hook", &"", &"")
	rp._supply[f.get_instance_id()] = 3.0
	player.health = 50.0
	var took: float = rp.tear(f, row)
	var dry: float = rp.tear(f, row)
	await create_timer(rp.flight_time + 0.2).timeout
	var dry_heal: float = player.health - 50.0
	_check("rip: a dummy with 400 health holds 40 (the cap; its file can say 12); a real hook punch tears 8 out as 3 shards that heal you when they land (not before), its supply down to 32; a chainsaw cut rips nothing, its rip does; a gun nothing; a nearly dry one gives only its last 3, then nothing",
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
	await create_timer(rp.flight_time + 0.2).timeout
	var wasted: bool = is_equal_approx(player.health, player.max_health) and is_equal_approx(rp.supply_of(f), 32.0)
	var m = player.style
	_style_found_all(m)
	m.points = m._points_at(2.5)   # (B: heals x1.4)
	m._update_rank(false)
	player.health = 50.0
	rp.tear(f, row)
	await create_timer(rp.flight_time + 0.2).timeout
	var ranked: float = player.health - 50.0
	hs.healed.disconnect(note_why)
	var as_rip: bool = not whys.is_empty() and whys.all(func(w: String) -> bool: return w == "rip")
	m.reset()
	player.conditions._no_heal = true
	player.health = 50.0
	rp.tear(f, row)
	var grey: bool = _rip_last_color().is_equal_approx(Color(0.5, 0.5, 0.5))
	await create_timer(rp.flight_time + 0.2).timeout
	var poisoned: float = player.health - 50.0
	player.conditions._no_heal = false
	rp.on = false
	player.health = 50.0
	C.arm(null)
	C.strike_bare(f, &"hook", 10.0, f.global_position + Vector3.UP * 0.9)
	var off_shards := _rip_shards()
	rp.on = true
	# Style freshness, fixed along the way: a swung weapon (struck as "punch" with itself armed)
	# wears its own action, not the bare punch.
	player.arsenal.used.emit(hammer, &"swing")
	C.arm(hammer)
	var HI = load(STYLE_HIT)
	var h = HI.make(1.0, Vector3.FORWARD, "test")
	h.kind = &"punch"
	var swung: String = m._thing_of(h)
	C.disarm()
	var bare: String = m._thing_of(h)
	f.queue_free()
	await _hitstop_over()
	player.health = keep[1]
	rp.on = keep[0]
	player.invulnerable = keep[2]
	hs.rally = keep[3]
	rp.refill()
	load(STYLE_METER).use_found_file(load(STYLE_METER).FOUND_PATH)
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
