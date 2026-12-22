extends "res://tests/smoke/crowd_cost.gd"
## The skinless ones (docs/design/enemies_and_bosses_talk.md): Rawhide and the five after it.

const RAWHIDE := "res://scenes/enemies/beast.tscn"


## One on its own (its dice fixed) on the floor at `at`, you `gap` metres in front of it, looking at it.
func _beast_at(player, scene: String, at: Vector3, gap: float, def_values := {}):
	_put(player, at + Vector3(0, 0.1, gap))
	player.velocity = Vector3.ZERO
	var f = _spawn_fighter(at, def_values, scene)
	f.rng.seed = 7
	f.target = player
	f.rotation.y = PI
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(3)
	return f


func _rawhide_checks(player) -> void:
	var Combat2 = _combat()
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	await _frames(2)

	# Its leap: stand still and it bites for 35; it rises to near its full height first; move when it
	# jumps and it misses, skids on and is open: then a hit does 2.5 times as much.
	player.invulnerable = false
	player.health = player.max_health
	var f = await _beast_at(player, RAWHIDE, at, 9.0)
	var eye_at: float = f.get_node("Body/Rig/Hips/Waist/Chest/Neck/Head").global_position.y - at.y
	var highest := 0.0
	f.force_move(&"leap")
	while f.stage == 1:
		highest = maxf(highest, f.get_node("Body/Rig/Hips/Waist/Chest/Neck/Head").global_position.y - at.y)
		await physics_frame
	await _hasp_stage(f, 3)
	var lost: float = player.max_health - player.health
	await _crowd_free([f])
	player.health = player.max_health
	f = await _beast_at(player, RAWHIDE, at, 9.0, {"max_health": 5000.0})
	var before_open = f.receive_hit(Combat2.hit_info(&"hit", 10.0, f.global_position + Vector3.UP))
	f.force_move(&"leap")
	await _until(func() -> bool: return f.leaping(), 90)
	_put(player, at + Vector3(6, 0.1, 9))
	await _hasp_stage(f, 3)
	await _frames(6)
	var missed: bool = is_equal_approx(player.health, player.max_health)
	var open_now: bool = f.is_open()
	var open_hit = f.receive_hit(Combat2.hit_info(&"hit", 10.0, f.global_position + Vector3.UP))
	await _frames(20)
	var past: float = f.global_position.z - at.z
	_check("rawhide: it rears up before it leaps (head over 3 m), the bite costs 35; move as it jumps and it misses, skids past and is open: a hit then does 2.5 times as much",
		absf(lost - 35.0) < 0.6 and highest > 3.0 and highest > eye_at + 0.8 and missed and open_now and past > 9.5 and is_equal_approx(open_hit.damage, before_open.damage * 2.5),
		[lost, eye_at, highest, missed, open_now, past, before_open.damage, open_hit.damage])
	await _crowd_free([f])

	# Aim at it near and it jumps well aside, not again at once; aimed at from far off it just comes.
	var jumps := {}
	for gap: float in [11.0, 30.0]:
		f = await _beast_at(player, RAWHIDE, at, gap)
		f.notice()
		f.brain_on = true
		for m in f.def.moves:
			if m.is_attack():
				f.blocked[m.id] = true
		f.def = f.def.duplicate()
		f.def.walk_speed = 0.0
		f.def.circle_speed = 0.0
		f.reflexes.reflexes[0] = f.reflexes.reflexes[0].duplicate()
		f.reflexes.reflexes[0].chance = 1.0
		var went := [0]
		f.reflexed.connect(func(_id: StringName) -> void: went[0] += 1)
		var start: Vector3 = f.global_position
		var most := 0.0
		for i in 80:
			_aim_at(player, f.global_position + Vector3.UP)
			await physics_frame
			most = maxf(most, absf(f.global_position.x - start.x))
		jumps[gap] = [went[0], snappedf(most, 0.1)]
		await _crowd_free([f])
	_check("rawhide: aim at it from near and it jumps over 4 m aside, once in a second and a half; from 30 m it doesn't", jumps[11.0][0] == 1 and jumps[11.0][1] > 4.0 and jumps[30.0][0] == 0, jumps)

	# It heads for where you're going: run across and its goal is ahead of you, never through a wall.
	f = await _beast_at(player, RAWHIDE, at, 12.0)
	player.velocity = Vector3(15, 0, 0)
	var ahead: Vector3 = f._ahead()
	var wall = _test_box(at + Vector3(5, 3, 12), Vector3(1, 6, 8))
	await _frames(2)
	_put(player, at + Vector3(0, 0.1, 12))
	player.velocity = Vector3(15, 0, 0)
	var stopped: Vector3 = f._ahead()
	wall.queue_free()
	_check("rawhide: it runs ahead of you, to where you'll be in 0.7 s (10.5 m at your 15), not past a wall", absf(ahead.x - 10.5) < 0.3 and stopped.x < 4.6 and stopped.x > 1.0, [ahead, stopped])
	player.velocity = Vector3.ZERO
	await _crowd_free([f])

	# Parried: on its back at your feet. Shot hard out of the air: it drops.
	var slot_was: int = player.arsenal.weapon
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	player.health = player.max_health
	f = await _beast_at(player, RAWHIDE, at, 9.0)
	f.force_move(&"leap")
	await _until(func() -> bool: return f.leaping() and f.global_position.distance_to(player.global_position) < 4.5, 120)
	player.sword.force_guard = true
	await _until(func() -> bool: return f.is_down(), 40)
	await _frames(15)
	var parried := [f.is_down(), player.health, snappedf(f.get_node("Body/Rig").on_back, 0.01), f.global_position.distance_to(player.global_position)]
	player.sword.force_guard = false
	await _crowd_free([f])
	await _hold_weapon(player, slot_was)
	f = await _beast_at(player, RAWHIDE, at, 12.0, {"max_health": 5000.0})
	f.force_move(&"leap")
	await _until(func() -> bool: return f.leaping(), 90)
	await _frames(5)
	f.receive_hit(Combat2.hit_info(&"hit", 70.0, f.get_node("Body/Rig/Hips/Waist/Chest").global_position))
	var dropped: bool = f.is_down() and not f.leaping()
	var later: bool = await _until(func() -> bool: return not f.is_down(), 150)
	_check("rawhide: parry its leap and it's on its back by you, you lose nothing; 70 damage to its chest knocks it out of the air; it gets up again",
		parried[0] and parried[1] == player.max_health and parried[2] > 0.7 and parried[3] < 6.0 and dropped and later, [parried, dropped, later])
	await _crowd_free([f])

	# Killed by the sword it falls in two, fast enough; by a blast it burns. Nothing is left either way.
	f = await _beast_at(player, RAWHIDE, at, 9.0)
	var cutter = load("res://scripts/fx/body_cutter.gd")
	var chest = f.get_node("Body/Rig/Hips/Waist/Chest") as MeshInstance3D
	var made: Dictionary = cutter.slice(chest.mesh, Plane(Vector3.UP, 0.05))
	var kinds := []
	for side: ArrayMesh in made["sides"]:
		kinds.append(side.get_surface_count() == 1 and side.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0 and side.get_aabb().size.y > 0.1)
	var burnt = load("res://scripts/fx/burnt_body.gd")._burning(chest.get_active_material(0))
	_check("rawhide: cut or burning it still looks like meat (the cut keeps its colours, the fire knows it)", kinds == [true, true] and made["rim"].size() > 20 and burnt.get_shader_parameter("flesh") == true, [kinds, made["rim"].size()])
	await _crowd_free([f])
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _rawhide_mode_checks() -> void:
	await _pack_mode_checks(17, "rawhide", 2, 2)


## A fight on the enemies' test ground: no countdown, one first, then its pack; only one of them
## attacks at a time; won when the last one is down.
func _pack_mode_checks(mode: int, who: String, pack_size: int, at_once := 1) -> void:
	await _switch_mode(mode, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = run.fight
	var first: int = a.all_fighters().size()
	var on: bool = run.state == run.State.FIGHT and not player.controls_locked and not a.has_boss() and a.main_fighter().def == Modes.get_mode(mode).fighter
	a.main_fighter().health.take_damage(99999.0, player.global_position, false)
	var living := func() -> Array: return a.all_fighters().filter(func(x) -> bool: return not x.health.is_dead)
	var came: bool = await _until(func() -> bool: return living.call().size() == pack_size, 500)
	var most := 0
	var attacks := 0
	var busy := {}
	for i in 900:
		await physics_frame
		var hitting: Array = []
		for x in living.call():
			var hits: bool = x.situation == &"move" and x.move != null and x.move.is_attack()
			if hits:
				hitting.append(x)
			attacks += 1 if hits and not busy.get(x, false) else 0
			busy[x] = hits
		for x in hitting:   # (ones that take turns do it with those near them, FighterDef.turns_within: two far apart may each go)
			var near: int = hitting.filter(func(o) -> bool: return x.def.take_turns <= 0 or o.global_position.distance_to(x.global_position) <= x.def.turns_within).size()
			most = maxi(most, near)
	for x in living.call():
		x.health.take_damage(99999.0, x.global_position, false)
	await _frames(5)
	_check("%s mode: on at once, one first, then %d; at most %d attack at a time (several attacks in 15 s); won when the last is down" % [who, pack_size, at_once],
		first == 1 and on and came and most >= 1 and most <= at_once and attacks >= mini(3, pack_size + 1) and a.won, [first, on, came, most, attacks, a.won])
	await _until(func() -> bool: return a.all_fighters().is_empty(), 300)
	Progress.beaten.erase(Modes.get_mode(mode).boss)
	await _mode_back(10)
