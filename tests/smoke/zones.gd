extends "res://tests/helpers/suite.gd"
## Level zones (docs/zones.md), on their test level (tests/levels/zone_test.tscn).

const ZN_AT := Vector3(0, 700, 0)   # (out of the way of the scene's own level)


func sections() -> Array:
	return [
		section("zones", "Jump pads, checkpoints, music and sky zones, rooms indoors (tests/levels/zone_test.tscn)", func() -> void:
			await _zone_checks()
			await _indoor_zone_checks()),
	]


func _zone_checks() -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var music = root.get_node("Music")
	var skies = root.get_node("Skies")
	var home: Vector3 = player.global_position
	var home_spawn: Transform3D = player.respawn_point()
	var own_line: float = player.fall_height()
	var lvl = load("res://tests/levels/zone_test.tscn").instantiate()
	lvl.position = ZN_AT
	root.add_child(lvl)
	await _frames(3)
	var at := ZN_AT
	var away := at + Vector3(0, 0.1, 16)
	lab._bind_scene()

	# A straight-up pad: it throws you at its power and you fly where the editor's drawn path says.
	var pad = lvl.get_node("JumpPad")
	_put(player, pad.global_position + Vector3.UP * 0.05)
	var top: float = pad.global_position.y
	var vy := 0.0
	for i in 400:   # (until it comes back down: game time, a slow-mo left over from before stretches it)
		await physics_frame
		vy = maxf(vy, player.velocity.y)
		top = maxf(top, player.global_position.y)
		if vy > 1.0 and player.velocity.y < -1.0:
			break
	var drawn := -INF
	for p: Vector3 in pad.flight():
		drawn = maxf(drawn, p.y)
	_check("zones: a jump pad throws you up at its power, as high as the path it draws in the editor",
		pad.throws == 1 and absf(vy - pad.power) < 0.6 and absf(top - drawn) < 0.4, [pad.throws, vy, top - at.y, drawn - at.y])

	# The iron one: something beats on its plates while you're near, they fly open as it throws you, and fall shut.
	var iron = load("res://scenes/level_kit/zones/jump_pad.tscn").instantiate()
	iron.look_scene = load("res://scenes/level_kit/looks/iron_pad.tscn")
	iron.power = 12.0
	lvl.add_child(iron)
	iron.global_position = at + Vector3(0, 60, 0)   # (nothing under you: the pad alone throws you)
	var lid = iron._look
	await _frames(2)
	var plates: Array = lid.find_children("Plate*", "MeshInstance3D", false, false)
	var flat: bool = plates.size() == 6 and lid._up[0] <= lid.beats * 2.0 and iron._look.get_node_or_null("Arrow") == null
	_put(player, iron.global_position + Vector3.UP * 0.05)
	await _until(func() -> bool: return iron.throws > 0, 10)
	var most := 0.0
	for i in 20:
		await process_frame
		most = maxf(most, lid._up[0])
	var tilted: float = rad_to_deg(plates[0].basis.get_rotation_quaternion().angle_to(lid._rest[0].get_rotation_quaternion()))
	lid.beats = 0.0
	await _until(func() -> bool: return lid._up[0] <= 0.0 and lid._speed[0] <= 0.0, 200)
	_check("zones: the iron pad's six plates fly open as it throws you and fall shut again",
		flat and iron.throws == 1 and most > lid.opens_to * 0.9 and absf(lid._up[0]) < 0.01 and plates[0].basis.is_equal_approx(lid._rest[0]), [flat, iron.throws, most, tilted, lid._up[0]])
	iron.queue_free()
	_put(player, away)
	await _frames(5)

	# A pad aimed along its arrow carries you onto the ledge in front of it.
	var fwd = lvl.get_node("JumpPadForward")
	_put(player, fwd.global_position + Vector3.UP * 0.05)
	var flew := false
	for i in 400:   # (until it lands again)
		await physics_frame
		flew = flew or not player.is_on_floor()
		if flew and player.is_on_floor():
			break
	var on_ledge: bool = player.is_on_floor() and absf(player.global_position.y - (at.y + 6.0)) < 0.2 \
		and player.global_position.z < at.z - 13.0 and player.global_position.z > at.z - 19.0
	_check("zones: a pad aimed forward lands you on the ledge in front of it", fwd.throws == 1 and on_ledge, [fwd.throws, player.global_position - at])

	# Checkpoints: walk in and that's where you come back (facing its way); falling below the
	# fall line puts you there; a newer checkpoint takes over from the old one.
	var cp = lvl.get_node("Checkpoint")
	var cp2 = lvl.get_node("Checkpoint2")
	_put(player, cp.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var took: bool = cp.taken_by.has(player) and player.respawn_point().origin.is_equal_approx(cp.spot().origin)
	var line_set: bool = is_equal_approx(player.fall_height(), at.y - 12.0)
	_put(player, at + Vector3(17, 0.5, 17))   # (over the hole)
	var back := false
	for i in 120:
		await physics_frame
		if player.global_position.distance_to(cp.spot().origin) < 0.5:
			back = true
			break
	_put(player, cp2.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var facing: Vector3 = -player.respawn_point().basis.z
	_check("zones: a checkpoint is where you come back; falling past the fall line puts you there; a newer one takes over (facing its way)",
		took and line_set and back and cp2.taken_by.has(player) and not cp.taken_by.has(player) and facing.distance_to(Vector3.BACK) < 0.01,
		[took, line_set, back, facing])
	# Lab > Checkpoints off while one is yours: you come back at the level's start again.
	var lab_z = root.get_node("Lab")
	lab_z.set_value("Checkpoints", "enabled", false)
	var to_start: bool = player.respawn_point().origin.is_equal_approx(lvl.global_transform * lvl.spawn) and not cp2.taken_by.has(player)
	lab_z.set_value("Checkpoints", "enabled", null)
	_check("zones: switching checkpoints off (Lab) while one is yours puts your comeback back at the level's start",
		to_start, [player.respawn_point().origin, lvl.global_transform * lvl.spawn])
	# On again while you stand in one: it's yours again, no need to walk out and in.
	_put(player, away)
	await _frames(3)
	_put(player, cp2.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var yours: bool = cp2.taken_by.has(player)
	lab_z.set_value("Checkpoints", "enabled", false)
	var lost: bool = not cp2.taken_by.has(player)
	lab_z.set_value("Checkpoints", "enabled", null)
	_check("zones: checkpoints switched on again (Lab) while you stand in one: it's yours again", yours and lost and cp2.taken_by.has(player) \
		and player.respawn_point().origin.is_equal_approx(cp2.spot().origin), [yours, lost, cp2.taken_by, player.respawn_point().origin])

	# An enemy below the fall line is gone.
	var dummy = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	lvl.add_child(dummy)
	dummy.global_position = at + Vector3(0, -20, 0)
	for i in 8:   # (the line looks 10 times a second)
		await physics_frame
	var fell_dead: bool = dummy.health.is_dead
	dummy.queue_free()
	_check("zones: an enemy that falls below the fall line dies", fell_dead)

	# A music zone plays its own track and gives the place's back when you leave; a quiet zone
	# takes the music down to nothing and back.
	var mz = lvl.get_node("MusicZone")
	var own_track := AudioStreamWAV.new()
	mz.track = own_track
	var place_track = music.track
	_put(player, mz.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var playing_own: bool = music.track == own_track
	_put(player, away)
	await _frames(3)
	var given_back: bool = music.track == place_track and music._zone_base == null
	var qz = lvl.get_node("QuietZone")
	_put(player, qz.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var quiet: bool = music._zone_want == 0.0 and music.track == place_track
	_put(player, away)
	await _frames(3)
	_check("zones: a music zone plays its track, the place's comes back when you leave; a quiet zone silences it and lets it back",
		playing_own and given_back and quiet and music._zone_want == 1.0, [playing_own, given_back, quiet, music._zone_want])

	# A sky zone lays its sky over the place's while you're in it.
	var sz = lvl.get_node("SkyZone")
	sz.fade = 0.2
	_put(player, sz.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var sky_on: bool = skies.has_mood(sz.mood_name())
	_put(player, away)
	await _frames(3)
	var fading: bool = skies._moods.filter(func(m: Dictionary) -> bool: return m["name"] == sz.mood_name()).all(func(m: Dictionary) -> bool: return float(m["time"]) < INF)   # (ending: a level with a world sky fades it out; this test level has none, so nothing ticks)
	_check("zones: a sky zone shows its sky while you're in it, and lets it go when you leave", sky_on and fading and sz.sky != null,
		[sky_on, fading])

	# Lab > Sky zones / Music zones off and on again while you stand in them: gone at once, then back. In zones inside
	# zones the one you walked into last is the one that comes back, not the last one in the level.
	var wide = load("res://scenes/level_kit/zones/sky_zone.tscn").instantiate()
	wide.sky = load("res://resources/skies/pit.tres")
	wide.size = sz.size + Vector3(6, 0, 6)
	lvl.add_child(wide)
	wide.global_position = sz.global_position
	lab._bind_scene()
	_put(player, sz.global_position + Vector3(sz.size.x * 0.5 + 1.5, 0.1, 0))   # (in the wide one only)
	await _frames(3)
	var wide_first: bool = wide.inside.has(player) and not sz.inside.has(player) and skies.has_mood(wide.mood_name())
	_put(player, sz.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var lasting := func(z: Node) -> bool: return skies._moods.any(func(m: Dictionary) -> bool: return m["name"] == z.mood_name() and m["time"] == INF)
	var inner_on: bool = lasting.call(sz) and not lasting.call(wide)
	lab.set_value("Sky zones", "enabled", false)
	var sky_off: bool = not lasting.call(sz) and not lasting.call(wide)
	lab.set_value("Sky zones", "enabled", null)
	var sky_back: bool = lasting.call(sz) and not lasting.call(wide)
	_put(player, mz.global_position + Vector3.UP * 0.1)
	await _frames(3)
	var tune_in: bool = music.track == own_track
	lab.set_value("Music zones", "enabled", false)
	var tune_off: bool = music.track == place_track
	lab.set_value("Music zones", "enabled", null)
	var tune_back: bool = music.track == own_track
	_put(player, away)
	await _frames(3)
	wide.queue_free()
	_check("zones: switched off in the Lab while you stand in one, its sky or music goes; switched on again, it's back (the one you walked into last)",
		wide_first and inner_on and sky_off and sky_back and tune_in and tune_off and tune_back and music.track == place_track and not lasting.call(sz),
		[wide_first, inner_on, sky_off, sky_back, tune_in, tune_off, tune_back])

	# Lab > Jump pads can switch them off.
	lab.set_value("Jump pads", "enabled", false)
	_put(player, pad.global_position + Vector3.UP * 0.05)
	await _frames(10)
	var no_throw: bool = pad.throws == 1 and player.velocity.y < 1.0
	lab.set_value("Jump pads", "enabled", null)
	_check("zones: Lab > Jump pads switches them off (and its knobs say what they do)", no_throw and pad.enabled \
		and lab.knob_doc("Jump pads", "power_scale") != "", [no_throw, pad.throws])
	await _any_jump_checks(player, lvl, at)
	_put(player, away)
	await _frames(5)

	lvl.queue_free()
	await _frames(2)
	var line_back: bool = is_equal_approx(player.fall_height(), own_line)
	player.set_respawn(home_spawn)
	player.health = player.max_health
	_put(player, home)
	await _frames(2)
	lab._bind_scene()
	_check("zones: when the level is gone, your own fall line is back", line_back, player.fall_height())


# Indoors (tests/levels/indoor_test.tscn): an indoor zone changes only the light (the sky
# through the skylight stays the place's); walking into the side room switches to its zone.
func _indoor_zone_checks() -> void:
	var player = get_first_node_in_group("player")
	var skies = root.get_node("Skies")
	var home: Vector3 = player.global_position
	var lvl = load("res://tests/levels/indoor_test.tscn").instantiate()
	lvl.position = ZN_AT + Vector3(200, 0, 0)
	root.add_child(lvl)
	await _frames(3)
	var hall = lvl.get_node("Hall/Inside")
	var side = lvl.get_node("SideRoom/Inside")
	_put(player, hall.global_position + Vector3(0, 0.1, 4))
	await _frames(3)
	var mood: Array = skies._moods.filter(func(m: Dictionary) -> bool: return m["name"] == hall.mood_name())
	var light_only: bool = mood.size() == 1 and (mood[0]["set"] as Dictionary).has("ambient_energy") \
		and not (mood[0]["set"] as Dictionary).has("top_color") and not (mood[0]["set"] as Dictionary).has("speed")
	_put(player, side.global_position + Vector3(0, 0.1, 0))
	await _frames(3)
	var switched: bool = skies.has_mood(side.mood_name()) and lvl.get_node("SideRoom/Lamp").shadow_enabled
	# Hits don't go through walls: a blast in the hall right by the wall doesn't hurt a target
	# behind it in the side room; the same blast in its room does.
	var o: Vector3 = lvl.global_position
	var tg = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	lvl.add_child(tg)
	tg.global_position = o + Vector3(12.5, 0, -3)
	_put(player, o + Vector3(-8, 0.1, 6))
	await _frames(3)
	var bdef = load("res://resources/weapons/bomb_launcher/bomb_launcher_weapon.tres")
	var KS = load("res://scripts/projectiles/shot.gd")
	var blow := func(where: Vector3) -> void:   # (a bomb of yours going off right there)
		var k = KS.fire_yours(bdef.action(&"fire").shot, player, bdef, where, Vector3.UP)
		k.life = 0.0
		await _frames(2)
	var hp0: float = tg.health.health
	var through_wall: bool = not _combat().reaches(o + Vector3(9, 1, -3), tg)
	await blow.call(o + Vector3(9, 1, -3))   # (3.5 m away, the wall between)
	var blocked: bool = is_equal_approx(tg.health.health, hp0)
	await blow.call(o + Vector3(14, 1, -3))   # (in its room, as far)
	var hurt: bool = tg.health.health < hp0 or tg.health.is_dead
	tg.queue_free()
	_put(player, home)
	lvl.queue_free()
	await _frames(3)
	_check("zones: an indoor zone changes only the light (the sky outside stays); the next room's zone takes over; room lamps cast shadows; a blast doesn't hurt through a wall, the same blast in the room does",
		light_only and switched and through_wall and blocked and hurt, [light_only, switched, through_wall, blocked, hurt])


## However the jump is tuned (as it comes, quick and heavy, very heavy with a hang and a fast fall), what the level throws or lifts you with takes
## you as high and as far as it was built to: both pads, an air column you fall into, the hop out of lava.
func _any_jump_checks(player, lvl, at: Vector3) -> void:
	var lab = root.get_node("Lab")
	var jumps := {"as it comes": {}, "5 m in 0.4 s": {"jump_height": 5.0, "jump_rise_time": 0.4, "fall_gravity": 0.6},
		"10 m in 0.4 s": {"jump_height": 10.0, "jump_rise_time": 0.4, "fall_gravity": 2.0, "hang_gravity": 0.5, "hang_speed": 3.0}}
	var pad = lvl.get_node("JumpPad")
	var fwd = lvl.get_node("JumpPadForward")
	var air = load("res://scripts/levels/zones/updraft.gd").new()
	air.height = 14.0
	root.add_child(air)
	air.global_position = at + Vector3(0, 100, 0)
	var lava = load("res://resources/liquids/lava.tres")
	var out := {}
	for name: String in jumps:
		for k: String in jumps[name]:
			lab.set_value("Player", k, jumps[name][k])
		var r := {"pull": snappedf(player.gravity, 0.1), "lava bounce": lava.bounce}
		_put(player, pad.global_position + Vector3.UP * 0.05)
		var top := -INF
		for i in 400:
			await physics_frame
			top = maxf(top, player.global_position.y - pad.global_position.y)
			if i > 5 and player.velocity.y < -1.0:
				break
		r["pad up"] = snappedf(top, 0.01)
		_put(player, fwd.global_position + Vector3.UP * 0.05)
		var flew := false
		for i in 400:
			await physics_frame
			flew = flew or not player.is_on_floor()
			if flew and player.is_on_floor():
				break
		r["pad along"] = (player.global_position - at).snapped(Vector3.ONE * 0.01)
		_put(player, air.global_position + Vector3.UP * 7.0)
		player.velocity = Vector3.DOWN * 12.0
		var up := -1.0
		for i in 300:
			await physics_frame
			if up < 0.0 and player.velocity.y > 5.0:
				up = (i + 1) / 60.0
			if player.global_position.y - air.global_position.y > 12.0:
				break
		r["caught by the air after"] = snappedf(up, 0.01)
		r["lifted to"] = snappedf(player.global_position.y - air.global_position.y, 0.1)
		_put(player, at + Vector3(0, 160, 0))
		await _frames(5)   # (out of the column: it brakes you until it notices)
		_put(player, at + Vector3(0, 160, 0))
		player.launch(player.fit_throw(Vector3.UP * lava.bounce))
		var hop := 0.0
		for i in 200:
			await physics_frame
			hop = maxf(hop, player.global_position.y - at.y - 160.0)
			if player.velocity.y < 0.0:
				break
		r["lava hop"] = snappedf(hop, 0.01)
		out[name] = r
		for k: String in jumps[name]:
			lab.set_value("Player", k, null)
	air.queue_free()
	var plain: Dictionary = out["as it comes"]
	var bad := []
	for name: String in out:
		var r: Dictionary = out[name]
		if absf(r["pad up"] - plain["pad up"]) > 0.4 or absf(r["pad along"].y - 6.0) > 0.2 or absf(r["pad along"].z - plain["pad along"].z) > 1.6:
			bad.append(name + ": the pads")
		if r["caught by the air after"] < 0.0 or r["caught by the air after"] > plain["caught by the air after"] * 1.5 + 0.05 or r["lifted to"] < 11.9:
			bad.append(name + ": the air column")
		if absf(r["lava hop"] - plain["lava hop"]) > 0.2:
			bad.append(name + ": the lava")
	_check("zones: pads, air columns and lava take you as high and as far however heavy your jump is",
		out["10 m in 0.4 s"]["pull"] > 100.0 and plain["pad up"] > 4.0 and plain["lava hop"] > 1.0 and bad.is_empty(), [bad, out])
