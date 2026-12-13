func _boss_look_checks() -> void:
	var lab = root.get_node("Lab")
	var look_s = load("res://scripts/net/net_look.gd")
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("online look: boss of mode %d is here" % mode, false)
			continue
		player.invulnerable = true
		b.look = look_s.new(b, false)
		b.look.start()
		var c = load(b.scene_file_path).instantiate()
		c.position = b.position
		b.get_parent().add_child(c)
		c.net_copy = true
		c.collision_layer = 0
		c.collision_mask = 0
		c.look = look_s.new(c, true)
		c.look.start()
		_look_sync(b, c)   # (its things, like GLOOP's first blob, are sent: the copy may not have made them)
		var same_start: bool = b.look.nodes.size() == c.look.nodes.size() and b.look.nodes.size() > 3
		b.active = true
		var made := 0
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 45:
				made += _look_sync(b, c)
				await physics_frame
		if mode == 0 and is_instance_valid(b):   # parts made mid-fight are built on the copy too, and go with the runner's
			var own_part := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 0.3, 1.9)
			own_part.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.2, 0.9, 0.4)
			own_part.material_override = mat
			b.add_child(own_part)
			own_part.position = Vector3(0, 3, 0)
			b.look.begin()   # (as if in its update)
			var loose := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.9
			loose.mesh = ball
			current_scene.add_child(loose)
			loose.global_position = b.global_position + Vector3(4, 1, 0)
			b.look.end()
			var stray := MeshInstance3D.new()   # not in its update: not its
			current_scene.add_child(stray)
			var sent: int = _look_sync(b, c)
			var id_a: int = b.look._ids.get(own_part.get_instance_id(), 0)
			var id_b: int = b.look._ids.get(loose.get_instance_id(), 0)
			var ca = c.look.nodes[id_a] if id_a > 0 and id_a < c.look.nodes.size() else null
			var cb = c.look.nodes[id_b] if id_b > 0 and id_b < c.look.nodes.size() else null
			var built: bool = sent == 2 and ca != null and cb != null and ca.get_parent() == c and (ca.mesh as BoxMesh).size == box.size \
				and (ca.material_override as StandardMaterial3D).albedo_color.is_equal_approx(mat.albedo_color) and is_equal_approx((cb.mesh as SphereMesh).radius, 0.9) \
				and cb.global_position.distance_to(loose.global_position) < 0.01 and not b.look._ids.has(stray.get_instance_id())
			var had_b: bool = cb != null
			loose.queue_free()
			stray.queue_free()
			await physics_frame
			_look_sync(b, c)
			await physics_frame
			var dropped: bool = had_b and not is_instance_valid(cb)
			own_part.queue_free()
			_check("online look: a part a boss makes mid-fight (its own, or put in the scene in its update) is built on the copy and goes with the runner's; others' aren't taken",
				built and dropped, [sent, ca != null, had_b, dropped])
		if mode == 4 and is_instance_valid(b):   # a hit on a copied blob: not taken there; the runner's blob takes it
			var pid := -1
			for id: int in c.look.props:
				if is_instance_valid(c.look.nodes[id]) and id < b.look.nodes.size() and is_instance_valid(b.look.nodes[id]):
					pid = id
					break
			var routed := false
			var info: Array = [pid]
			if pid > 0:
				var cblob = c.look.nodes[pid]
				var rblob = b.look.nodes[pid]
				var chp: float = cblob.hp
				var rhp: float = rblob.hp
				load("res://scripts/combat/combat.gd").strike(cblob, &"hit", 5.0, cblob.global_position)
				var copy_kept: bool = cblob.hp == chp and rblob.hp == rhp
				var net = root.get_node("Net")
				var was: Array = [net.state, net.names.duplicate()]
				net.state = net.State.HOSTING
				net.names = {net._my_id(): "Me", 5: "Pal"}
				net._on_received(5, [net.Msg.PROP_HIT, net.place(), "boss", pid, "hit", 5.0, rblob.global_position, 0, "rifle"])
				var taken: bool = rblob.hp < rhp - 4.0 and cblob.hp == chp
				net.state = was[0]
				net.names = was[1]
				routed = copy_kept and taken
				info = [pid, copy_kept, taken, rhp, rblob.hp]
			_check("online: a friend's hit on a copy of a boss's thing (GLOOP's blob) isn't taken there; the runner's takes it", routed, info)
		if mode == 3 and is_instance_valid(b):   # MOLTO's lava: heated tiles show the same on the copy
			var lava_id := -1
			for id: int in b.look.props:
				if is_instance_valid(b.look.nodes[id]) and b.look.nodes[id].has_method("net_show"):
					lava_id = id
			var same := false
			var lit := 0
			if lava_id > 0 and is_instance_valid(c.look.nodes[lava_id]):
				var lava = b.look.nodes[lava_id]
				lava.heat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], 0.3, 5.0)
				lava.heat([Vector2i(5, 5), Vector2i(6, 5)], 5.0, 5.0)   # (still warning)
				lava.mark_safe([Vector2i(9, 9)], 5.0)
				for i in 30:
					_look_sync(b, c)
					await physics_frame
				var va: Array = _shown(lava)
				var vb: Array = _shown(c.look.nodes[lava_id])
				same = va == vb
				for k in range(0, va.size(), 2):
					if va[k]:
						lit += 1
				lava.cool_all()
				for i in 5:   # (it redraws in its own update)
					_look_sync(b, c)
					await physics_frame
			_check("online: MOLTO's lava heats, warns and marks safe tiles the same on a friend's copy", same and lit >= 9, [lava_id, same, lit])
		# Settle: the runner stops, everything goes once more, the copy catches up.
		if is_instance_valid(b):
			b.set_physics_process(false)
			b.active = false
			for id: int in b.look.props:   # its things run by themselves: they stop too
				var pn = b.look.nodes[id]
				if pn != null and is_instance_valid(pn):
					pn.process_mode = Node.PROCESS_MODE_DISABLED
			var full_props: Array = b.look.pack_props(true)
			var full: PackedFloat32Array = b.look.pack(true)
			_look_sync(b, c)
			c.look.take(full)
			c.look.take_props(full_props)
		await _frames(40)
		var compared := 0
		var props_seen := 0
		var shown_things := 0
		var bad: Array = []
		if is_instance_valid(b):
			for id in range(1, b.look.nodes.size()):
				var rn = b.look.nodes[id]
				if rn == null or not is_instance_valid(rn):
					continue
				var cn = c.look.nodes[id] if id < c.look.nodes.size() else null
				if cn == null or not is_instance_valid(cn):
					if id >= c.look.nodes.size() or b.look.specs.has(id):
						bad.append("missing %s" % rn.name)
					continue
				compared += 1
				var e := _look_diff(look_s._read(rn), look_s._read(cn))
				if e != "":
					bad.append("%s %s" % [rn.name, e])
				if b.look.props.has(id):   # one of its things (a blob, a drone): its own parts too
					props_seen += 1
					if not c.look.props.has(id):
						bad.append("not a thing on the copy: %s" % rn.name)
						continue
					if rn.has_method("net_show"):   # it shows itself (MOLTO's lava): what's shown must match
						var va: Array = _shown(rn)
						var vb: Array = _shown(cn)
						if va != vb:
							bad.append("%s shows %d, its copy %d" % [rn.name, va.count(true), vb.count(true)])
						shown_things += 1
					var rl = b.look.props[id]
					var cl = c.look.props[id]
					if rl.nodes.size() != cl.nodes.size():
						bad.append("%s has %d parts, its copy %d" % [rn.name, rl.nodes.size(), cl.nodes.size()])
					for j in range(1, mini(rl.nodes.size(), cl.nodes.size())):
						if rl.nodes[j] != null and cl.nodes[j] != null and is_instance_valid(rl.nodes[j]) and is_instance_valid(cl.nodes[j]):
							var ej := _look_diff(look_s._read(rl.nodes[j]), look_s._read(cl.nodes[j]))
							if ej != "":
								bad.append("%s/%s %s" % [rn.name, rl.nodes[j].name, ej])
		var hurt_none: bool = player.health >= player.max_health
		_check("online look: %s's copy matches it part for part after all its attacks (%d attacks, %d parts, %d of them its own things (%d drawn by themselves), %d made mid-fight)" % [b.boss_name if is_instance_valid(b) else "?", attacks.size(), compared, props_seen, shown_things, made],
			same_start and compared > 2 and bad.is_empty() and hurt_none, [same_start, b.look.nodes.size() if is_instance_valid(b) else -1, c.look.nodes.size(), bad.slice(0, 6), hurt_none])
		player.invulnerable = false
		c.queue_free()
		if is_instance_valid(b):
			b.set_physics_process(true)
		await _frames(2)


## Which of its pieces are showing, and with what material kind (in tree order).
func _shown(n: Node) -> Array:
	var out: Array = []
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		out.append(c.visible)
		var m = c.material_override
		out.append(m.get_class() if m != null else "")
	return out


## Where two parts' numbers differ ("" = the same): [index] runner/copy.
func _look_diff(x: PackedFloat32Array, y: PackedFloat32Array) -> String:
	for k in mini(x.size(), y.size()):
		var d := absf(x[k] - y[k])
		if k >= 3 and k <= 5:
			d = absf(angle_difference(x[k], y[k]))
		if d > 0.05:
			return "[%d] %.2f/%.2f" % [k, x[k], y[k]]
	return ""


## One update over the "wire": the runner's parts made/gone, what changed, where it is.
func _look_sync(b, c) -> int:
	var parts: Array = b.look.flush_new()
	for p: Array in parts:
		c.look.make(p[0], p[1])
	for id: int in b.look.gone_parts:
		c.look.drop(id)
	b.look.gone_parts.clear()
	c.look.take(b.look.pack())
	c.look.take_props(b.look.pack_props())
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	c.net_apply(frame)
	return parts.size()


## Every boss, online on the runner's game: a friend (their stand-in) is all it has to fight.
## It aims at them and lands hits through all its attacks, and nothing it asks a player is
## missing from the stand-in. No code per boss: a new boss is checked once it's on this list.
func _boss_friend_checks() -> void:
	var lab = root.get_node("Lab")
	var gd := GDScript.new()
	gd.source_code = "extends \"res://scripts/net/friend_target.gd\"\nvar hits := 0\nvar shoves := 0\nfunc take_hit(_a: float, _d: Vector3, _s := \"\") -> void:\n\thits += 1\nfunc take_hit_and_launch(_a: float, _d: Vector3, _s: String, _l: Vector3) -> void:\n\thits += 1\nfunc launch(_v: Vector3) -> void:\n\tshoves += 1\n"
	gd.reload()
	var rules_bad: Array = []
	var rules_on := 0
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("friend fights: boss of mode %d is here" % mode, false)
			continue
		var ground: float = player.global_position.y
		player.global_position = Vector3(400, ground + 40.0, 400)   # far off, out of it
		player.invulnerable = true
		var hp_was: float = player.health
		var t = gd.new()
		current_scene.add_child(t)
		var near: Vector3 = b.global_position
		t.global_position = Vector3(near.x + 7.0, ground, near.z + 5.0)
		await _frames(2)
		var picks_friend: bool = b._player() == t
		player.souls_rules = false
		player.items.get_item(&"heal").charges = 0.0
		b.net_copy = true   # (a friend's copy: the rules still come on for its own player)
		b.active = true
		var rules_want: bool = b.get("souls_rules_fight") == true
		if player.souls_rules != rules_want or (rules_want and int(player.items.get_item(&"heal").charges) != player.items.get_item(&"heal").charges_max):
			rules_bad.append(b.boss_name)
		elif rules_want:
			rules_on += 1
		b.net_copy = false
		player.souls_rules = false
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 90:
				await physics_frame
				if is_instance_valid(t) and is_instance_valid(b) and t.global_position.distance_to(b.global_position) > 40.0:
					t.global_position = Vector3(b.global_position.x + 7.0, ground, b.global_position.z + 5.0)   # (it moves: keep the friend in reach)
		var got: int = t.hits + t.shoves
		var name_: String = b.boss_name if is_instance_valid(b) else "?"
		_check("friend fights: %s goes after a friend's stand-in and lands hits on them through its %d attacks (you're far off and untouched)" % [name_, attacks.size()],
			picks_friend and got > 0 and player.health >= hp_was, [picks_friend, t.hits, t.shoves, player.health, hp_was])
		player.invulnerable = false
		t.queue_free()
		await _frames(2)
	_check("fight rules: a boss with its own rules (Souls: heals, no regen) turns them on for this game's player when the fight starts, a friend's copy too; the others don't (%d with rules)" % rules_on,
		rules_bad.is_empty() and rules_on >= 4, [rules_on, rules_bad])


## Online, a fight together (NetDown): die with a friend up = down, not out; the friend
## standing by you brings you back; everyone down = lost for all; win while down = up.
## The friend is fed through the real wire path (their updates, their figure, their stand-in).
# (from _net_fight_checks)
	# The boss: a friend's copy stands, faces, bleeds and changes colour like the runner's; a hit on the copy doesn't count there.
	var b = get_first_node_in_group("boss")
	if b == null:
		_check("fight together: BONK is here", false)
		return
	b.active = false
	var spot: Vector3 = b.global_position + Vector3(3, 0, 2)
	var hp_was: float = b.health.health
	b.global_position = spot
	b.rotation.y = 1.2
	b.health.health = b.health.max_health * 0.4
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	b.global_position = spot + Vector3(9, 0, 9)
	b.rotation.y = 0.0
	b.health.health = b.health.max_health
	b.net_copy = true
	b.net_apply(frame)
	var copied: bool = b.global_position.distance_to(spot) < 0.01 and absf(b.rotation.y - 1.2) < 0.01 \
		and absf(b.health.health - b.health.max_health * 0.4) < 1.0 and s.size() >= b.NET_BASE
	b.take_hit(50.0, b.global_position + Vector3.UP)
	var not_counted: bool = absf(b.health.health - b.health.max_health * 0.4) < 1.0
	b.net_copy = false
	b.health.health = hp_was
	_check("fight together: a friend's BONK is where the runner's is (facing, health, look); their hit on it isn't counted on the copy",
		copied and not_counted, [copied, not_counted])
	# The shockwave hits friends too (their stand-ins); a copied ring hurts nobody.
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar velocity := Vector3.ZERO\nvar hits := 0\nfunc take_hit(_a: float, _d: Vector3, _w := \"\") -> void:\n\thits += 1\n"
	gd.reload()
	var dummy: Node3D = gd.new()
	current_scene.add_child(dummy)
	dummy.global_position = Vector3(40, 0.2, 40)
	var players_s = load("res://scripts/player/players.gd")
	players_s.add_stand_in(dummy)
	var player = get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(-40, 1, -40)
	for cosmetic: bool in [true, false]:
		var ring = load("res://scripts/enemies/shock_ring.gd").new()
		ring.cosmetic = cosmetic
		ring.speed = 30.0
		ring.max_radius = 8.0
		current_scene.add_child(ring)
		ring.global_position = Vector3(36, 0, 40)
		await _frames(30)
	var ring_hits: int = dummy.hits
	players_s.remove_stand_in(dummy)
	dummy.queue_free()
	_check("fight together: the boss's shockwave hits a friend standing in it once; a copied ring hits nobody", ring_hits == 1, ring_hits)



# (from _net_checks: enemy snapshots and friend copies)
	# Step C: the host's game runs the enemies; friends see copies. A snapshot reads back the same.
	var lab_mode: int = root.get_node("Lab").scene_mode
	var real = load("res://scripts/enemies/foes/rusher.gd").new()
	real.respawns = false
	real.position = Vector3(500, 300, 500)
	root.add_child(real)
	real.set_physics_process(false)
	real.net_id = 77
	real.health.health = real.health.max_health * 0.5
	var snap_bytes: PackedByteArray = N.pack_foes(lab_mode, [real])
	var snap: Dictionary = N.unpack_foes(snap_bytes)
	var f0: Array = snap.foes[0] if snap.has("foes") and not (snap.foes as Array).is_empty() else []
	_check("net: the host's enemies read back the same on a friend's side (who, what, where, how hurt); junk is refused",
		not f0.is_empty() and int(snap.mode) == lab_mode and int(f0[0]) == 77 and Foes.def(int(f0[1])).id == &"rusher" \
		and (f0[2] as Vector3).distance_to(real.position) < 0.01 and absf(float(f0[5]) - 0.5) < 0.01 \
		and N.unpack_foes(snap_bytes.slice(0, snap_bytes.size() - 3)).is_empty(), f0)
	# A friend gets a copy that doesn't think or move by itself; your hit shows on it at once; it goes with the host's.
	net.state = net.State.JOINED
	net._clear_foes()   # (an earlier hosting check numbered real enemies: one may be 77 already)
	net._take_foes(snap_bytes)
	var copy = net.foes.get(77)
	var copy_ok: bool = copy != null and is_instance_valid(copy) and copy.puppet and not copy.respawns and copy.kind == "rusher"
	var stood := Vector3.ZERO
	var hit_shown := false
	if copy_ok:
		stood = copy.global_position
		copy._physics_process(0.5)
		var before: float = copy.health.health
		net.state = net.State.OFFLINE   # (the hit would go to the host: no host here)
		copy.take_hit(5.0, copy.global_position + Vector3.UP)
		hit_shown = copy.health.health < before
		copy.net_apply(true, 0.0, 0.0)
		net.state = net.State.JOINED
	var died_shown: bool = copy_ok and copy.health.is_dead
	net._take_foes(N.pack_foes(lab_mode, []))
	var gone: bool = net.foes.is_empty() and (not is_instance_valid(copy) or copy.is_queued_for_deletion())
	net.state = net.State.OFFLINE
	_check("net: a friend sees a copy of the host's enemy: it stands still on its own, shows your hit, dies when the host's does, goes with it",
		copy_ok and copy.global_position == stood and hit_shown and died_shown and gone, [copy_ok, hit_shown, died_shown, gone])
	real.free()

# (from _friend_gap_checks: DUELIST punishing a friend's heal, SHRIKE hearing a friend, ARGOSY ridden by a friend)
	# DUELIST: a friend drinking in front of it gets punished (fast), one who isn't doesn't (yet).
	var punished := []
	for heal: bool in [false, true]:
		lab.set_value("Lab", "play_mode", 5)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		player = get_first_node_in_group("player")
		player.global_position = Vector3(400, ground + 40.0, 400)
		player.invulnerable = true
		var f := _fake_friend(Vector3(b.global_position.x + 6.0, ground, b.global_position.z))
		if heal:   # (their update said: using item 1, the heal flask)
			f[0].using_item = load("res://scripts/items/items.gd").id_of_number(1)
		await _frames(2)
		b.active = true
		b.force_attack(&"recover")
		b._recover_len = 5.0   # (a long rest: only a punished heal ends it inside the window)
		var hit_it := false
		for i in 40:
			await physics_frame
			if b.state_name() in [&"daggers", &"lunge"]:
				hit_it = true
				break
		punished.append(hit_it)
		player.invulnerable = false
		f[0].queue_free()
		await _frames(2)
	_check("online: a friend drinking a heal shows in your updates, and DUELIST punishes them for it (one not drinking isn't)",
		drinking and punished == [false, true], [drinking, punished])
	# SHRIKE: hears a friend's slam (their stand-in joined after it started listening).
	lab.set_value("Lab", "play_mode", 11)
	await _frames(15)
	var s = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = Vector3(400, ground + 40.0, 400)
	player.invulnerable = true
	var sf := _fake_friend(s.global_position + Vector3(8.0, 0.0, 0.0))
	s.active = true
	await _frames(3)
	var heard0: int = s.heard
	sf[1].act("slam")
	var heard_slam: bool = s.heard > heard0
	_check("online: SHRIKE hears a friend's slam", heard_slam, [heard0, s.heard])
	player.invulnerable = false
	sf[0].queue_free()
	# ARGOSY: a friend standing on its back rides it; while they do, it deals with them; their
	# slam on an open vent seals it (a shot doesn't).
	lab.set_value("Lab", "play_mode", 10)
	await _frames(15)
	var a = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = a.global_position + Vector3(30.0, -a.global_position.y + ground, 0.0)   # on the ground, nearer than the rider? no matter
	player.invulnerable = true
	var on_back: Vector3 = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
	var af := _fake_friend(on_back, 64)
	a.active = true
	var rides := false
	for i in 20:
		af[0].global_position = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
		await physics_frame
		if a.riding:
			rides = true
	var deals: bool = a._player() == af[1]
	a.faltered = false
	a.stunned = false
	a.vents_open.assign([true, true, false])
	a.vents_sealed.assign([false, false, false])
	var vent_at := func(k: int) -> Vector3: return a.global_transform * (Vector3(0.0, a.DECK_Y, a.VENT_Z[k]) * a.size)
	var combat_s = load("res://scripts/combat/combat.gd")
	a.hit_by = af[1]   # (as the runner takes a friend's hit)
	combat_s.strike(a, &"hit", 20.0, vent_at.call(1))
	combat_s.strike(a, &"slam", 20.0, vent_at.call(0))
	a.hit_by = null
	var sealed: bool = a.vents_sealed[0] and not a.vents_sealed[1]
	_check("online: a friend on ARGOSY's back rides it, it deals with them while they do, and their slam (not a shot) seals an open vent",
		rides and deals and sealed, [rides, deals, a.vents_sealed])
	player.invulnerable = false
	af[0].queue_free()
	a.active = false
	await _frames(2)

# (the old _kill_moment_checks, in BONK, with a friend's last hit online)
## A boss kill's moment: your view turns to the boss through the slow motion, the HUD and the
## end screen fade away and come back after, you can't skip past it; online, everyone sees
## who landed the last hit (a friend's hit names them, yours says "you").
func _kill_moment_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var km = root.get_node("Fx").kill_moment
	var hold0: float = km.hold_time
	km.hold_time = 0.6   # (real time: shorter here, same moment)
	var looks := []
	var hidden := []
	var back := []
	var names := []
	for online: bool in [false, true]:
		if online:   # (a fresh BONK: same place, reloaded)
			var old = get_first_node_in_group("run")
			old.restart()
			for i in 400:
				if get_first_node_in_group("run") != old and get_first_node_in_group("run") != null:
					break
				await physics_frame
			await _frames(15)
		else:
			lab.set_value("Lab", "play_mode", 0)
			await _frames(15)
		var run = get_first_node_in_group("run")
		var player = get_first_node_in_group("player")
		var b = get_first_node_in_group("boss")
		var hud = get_first_node_in_group("hud")
		var ui = _run_ui()
		if run == null or player == null or b == null or hud == null or ui == null:
			_check("kill moment: BONK's fight, the HUD and the end screen are here", false, [run, player, b, hud, ui])
			km.hold_time = hold0
			return
		var was: Array = [net.state, net.names.duplicate()]
		var f := []
		if online:
			net.state = net.State.HOSTING
			var me: int = net._my_id()
			net.names = {me: "Me", 5: "Pal"}
			net.fights.fight = {id = 1, mode = 0, leader = me, roster = [me, 5], closed = true, hub = 7, door = "DoorBonk", entered = true}
			f = _fake_friend(b.global_position + Vector3(6, 0, 0))
		run.start_warmup()
		run.start_fight()
		b.active = false
		player.invulnerable = true
		var mid: Vector3 = b.global_position + Vector3.UP * 2.0
		_aim_at(player, player.head.global_position * 2.0 - mid)   # (looking away from it)
		await _frames(3)
		var away: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
		if online:
			b.hit_by = f[1]   # (the last hit is the friend's, as Net applies it)
		b.take_hit(999999.0, mid)
		b.hit_by = null
		var started: bool = km.active() and run.state == run.State.WON
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 450:
			await physics_frame
		hidden.append([snappedf(hud.modulate.a, 0.01), snappedf(ui.modulate.a, 0.01), km.active()])
		while (km.active() or km.shown() < 1.0 or hud.modulate.a < 1.0 or ui.modulate.a < 1.0) and Time.get_ticks_msec() - t0 < 3000:   # (the HUD and the end screen fade back on their own frames)
			await physics_frame
		var toward: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
		looks.append([started, roundi(away), roundi(toward)])
		back.append([snappedf(hud.modulate.a, 0.01), snappedf(ui.modulate.a, 0.01)])
		names.append(km.finished_by)
		if online:
			net.show_finisher(net._my_id())   # (your own last hit)
			names.append(km.finished_by)
			f[0].queue_free()
			net.fights.reset()
			net.state = was[0]
			net.names = was[1]
		player.invulnerable = false
	km.hold_time = hold0
	_check("kill moment: the boss dies, your view swings round to it (from behind you), the HUD and the end screen fade away and come back after",
		looks.all(func(l: Array) -> bool: return l[0] and l[1] > 120 and l[2] < 15) \
			and hidden.all(func(h: Array) -> bool: return h[0] < 0.1 and h[1] < 0.1 and h[2]) and back == [[1.0, 1.0], [1.0, 1.0]],
		[looks, hidden, back])
	_check("kill moment: online, everyone's told who finished it (a friend's last hit names them, yours says you); alone it says nothing",
		names == ["", "Pal", "you"], names)
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)


