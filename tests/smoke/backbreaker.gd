extends "res://tests/helpers/comic_suite.gd"
## Backbreaker: a body bent into a bow. It rolls far off, shoots its own ribs at where you run, and its own bone, sent back, nails it to the wall.

const IT := "res://scenes/enemies/backbreaker.tscn"
const Does := BackbreakerMover.Is


func sections() -> Array:
	return [
		section("backbreaker", "Backbreaker's bone hits you running straight on, misses you when you turn, and it never shoots twice from one place", func() -> void: await _shoots(_p())).on_main(),
		section("backbreakernail", "Backbreaker's bone sent back nails it to the wall or the floor, open; blocked too early it doesn't", func() -> void: await _nailed(_p())).on_main(),
		section("backbreakerroll", "Backbreaker rolls away from you, grows its ribs back, and stays where there's floor", func() -> void: await _rolls(_p())).on_main(),
		section("backbreakerlow", "Backbreaker in the endless hall: it's big, and it never rolls or stands under what it doesn't fit under", func() -> void: await _under_ledges()).on_main(),
		section("backbreakerfriend", "Backbreaker as a friend's game runs it: its ribs, and nailed in the air as it becomes yours", func() -> void: await _of_a_friend(_p())).on_main(),
		section("backbreakerdead", "Backbreaker dies of anything, springs straight, and its body stays", func() -> void: await _dies(_p())).on_main(),
	]


func _bones_of(f) -> Array:
	return tree.get_nodes_in_group("shots").filter(func(n: Node) -> bool: return n.shooter == f and not n.is_parried and not n.is_queued_for_deletion())


func _stuck() -> Array:
	return tree.get_nodes_in_group("projectiles_left").filter(func(n: Node) -> bool: return n.has_meta(&"from") and not n.is_queued_for_deletion())


func _ribs_of(f) -> int:
	return f.get_node("Body/Rig").find_children("Rib??", "MeshInstance3D", true, false).filter(func(n) -> bool: return n.visible).size()


# It stands `gap` metres off, `from` radians round you, and shoots once while you run that way at your own speed. `turns`: you turn off that many radians as the bone
# leaves. [what you lost, did it shoot, how far off it was then]
func _one_shot(player, f, from: float, gap: float, turns := 0.0) -> Array:
	_put(player, HERE)
	player.health = player.max_health
	f.place_at(HERE + Vector3(sin(from), 0, cos(from)) * gap)
	await _frames(30)
	var shot := [0, 0.0]
	var count := func(_v) -> void:
		shot[0] += 1
		shot[1] = snappedf(f.global_position.distance_to(player.global_position), 0.1)
	f.shot_fired.connect(count)
	_does(f, &"shoot")
	var lost := 0.0
	for i in 110:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turns if shot[0] > 0 else 0.0)
		await _run(player, way, 1.0 / 60.0)
		lost += player.max_health - player.health
		player.health = player.max_health
	f.shot_fired.disconnect(count)
	return [snappedf(lost, 0.1), shot[0], shot[1]]


func _shoots(player) -> void:
	await _start(player, HERE)
	var f = await _meet(player, IT, 26.0, false, {"max_health": 5000.0})
	var on := []
	var off := []
	for a: float in [0.4, 1.6, 2.8, 4.5]:
		on.append(await _one_shot(player, f, a, 26.0))
		off.append(await _one_shot(player, f, a, 26.0, 1.4 if a < 2.0 else -1.4))
	_check("backbreaker: running straight on at your full speed, every bone hits you, from any side", on.all(func(r: Array) -> bool: return r[1] == 1 and r[0] > 10.0), on)
	_check("backbreaker: turn off as it shoots and it misses", off.all(func(r: Array) -> bool: return r[1] == 1 and r[0] == 0.0), off)
	f.queue_free()

	# By itself, you running round at your full speed.
	await _start(player, HERE + Vector3(0, 0, 60))
	player.invulnerable = true
	f = await _meet(player, IT, 26.0, true, {"max_health": 5000.0})
	var spots: Array[Vector3] = []
	var gaps: Array[float] = []
	var counted: Array[bool] = []
	f.shot_fired.connect(func(_v) -> void:
		spots.append(f.global_position)
		gaps.append(snappedf(_seen(player, f, Vector3.FORWARD).length(), 0.1)))
	var fastest := [0.0]
	var a := [0.0]
	var took := [0.0]
	for i in 30 * 60:
		took[0] = i / 60.0
		a[0] += RUN / 45.0 / 60.0
		await _run(player, Vector3(cos(a[0]), 0, -sin(a[0])), 1.0 / 60.0)
		fastest[0] = maxf(fastest[0], Vector2(f.velocity.x, f.velocity.z).length())
		if f.move == null and f.mover.state != Does.GROWS:
			counted.append(_ribs_of(f) == f.mover.ribs)
		if spots.size() >= 5:
			break
	var apart: Array[float] = []
	for i in range(1, spots.size()):
		apart.append(snappedf(spots[i].distance_to(spots[i - 1]), 0.1))
	_check_all("backbreaker: by itself it keeps shooting, from another place each time", {"five bones": spots.size() == 5, "from somewhere else": apart.size() > 0 and apart.min() > 7.0, "from far off": gaps.min() > 12.0 and gaps.max() < 50.0,
		"it rolls at 20": fastest[0] > 17.0 and fastest[0] < 21.0}, {"apart": apart, "gaps": gaps, "fastest": fastest[0], "seconds": snappedf(took[0], 0.1)})
	_check("backbreaker: you can count the bones it has left", f.mover.ribs == f.mover.most_ribs - spots.size() and counted.size() > 10 and counted.all(func(ok: bool) -> bool: return ok), [f.mover.ribs, spots.size(), counted.size()])
	f.queue_free()
	player.invulnerable = false

	# A cover as high as those in the endless hall: its head sees you over it, its bone wouldn't get to you.
	await _start(player, HERE)
	f = await _meet(player, IT, 25.0, false, {"max_health": 5000.0})
	await _frames(20)
	var shoot = f.move_by_id(&"shoot")
	var open: bool = f.mover.allows(f, shoot)
	var cover = _test_box(f.global_position.lerp(player.global_position, 8.0 / 25.0) + Vector3.UP * 1.25, Vector3(10, 2.5, 2))
	await _frames(3)
	_check("backbreaker: it doesn't shoot into a cover it can only see over", open and f.sees(player) and not f.mover.allows(f, shoot), [open, f.sees(player), f.mover.allows(f, shoot)])
	cover.queue_free()
	f.queue_free()
	await _over(player)


# It shoots at you standing still, and you guard as the bone is that near (metres; 0 = you punch it). True: it was sent back.
func _send_back(player, f, near: float) -> bool:
	player.health = player.max_health
	f.mover.ribs = f.mover.most_ribs
	_does(f, &"shoot")
	var back := [false]
	var punched := false
	var watch := func(hit, _r) -> void: back[0] = back[0] or hit.has("sent well")
	f.hit_taken.connect(watch)
	for i in 130:
		var bones := _bones_of(f)
		var gap: float = bones[0].global_position.distance_to(player.global_position + Vector3.UP) if bones.size() > 0 else INF
		player.sword.force_guard = near > 0.0 and gap < near
		if near <= 0.0 and gap < 8.0 and not punched:
			punched = true
			player.fist.punch()
		if back[0]:
			break
		await physics_frame
	player.sword.force_guard = false
	f.hit_taken.disconnect(watch)
	return back[0]


func _nailed(player) -> void:
	await _start(player, HERE)
	var wall = _test_box(HERE + Vector3(0, 5, -44.5), Vector3(60, 10, 1))   # (its face at 44)
	var f = await _meet(player, IT, 26.0, false, {"max_health": 5000.0})
	await _frames(20)
	var hp: float = f.health.health
	var back := await _send_back(player, f, 9.0)
	var kept: bool = player.health >= player.max_health
	await _until(func() -> bool: return f.mover.state == Does.NAILED, 60)
	var took: float = hp - f.health.health
	await _hitstop_over()
	await _frames(50)
	var rig = f.get_node("Body/Rig")
	var chest: Vector3 = rig.chest.global_position
	var feet: Array = rig.limbs.filter(func(l) -> bool: return l.root == rig.hips).map(func(l) -> float: return snappedf(l.foot.global_position.y - HERE.y, 0.01))
	_check_all("backbreaker: guard right as its bone comes and it hangs nailed to the wall behind it", {"sent back": back, "nothing lost": kept, "on the wall": f.mover.on_wall and f.mover.state == Does.NAILED, "at the wall": chest.z < HERE.z - 42.8 and chest.z > HERE.z - 44.0,
		"off the floor": feet.min() > 0.0 and chest.y > HERE.y + 6.0, "open": f.is_down()}, {"took": took, "chest": chest - HERE, "feet": feet, "state": f.mover.state})
	hp = f.health.health
	_combat().strike(f, &"sword", 10.0, chest)
	var open: float = hp - f.health.health
	_check("backbreaker: hanging there it takes more from a cut", open > 14.0, open)
	await _hitstop_over()
	var still: Vector3 = f.global_position
	var held := 50
	while f.is_down() and held < 400:
		await physics_frame
		held += 1
	await _frames(40)
	_check("backbreaker: about four seconds, then it tears itself off and stands on the floor", held > 200 and held < 290 and f.mover.state != Does.NAILED and f.is_on_floor() and f.global_position.z > HERE.z - 43.9 and absf(f.global_position.y - HERE.y) < 0.2, [held / 60.0, f.global_position - HERE, still - HERE])

	# A fist does it too, and over a low block before the wall; blocked too early the bone only flies off.
	var low = _test_box(HERE + Vector3(0, 1.3, -37), Vector3(8, 2.6, 2))
	_put(player, HERE)
	f.place_at(HERE + Vector3(0, 0, -26))
	await _frames(40)
	back = await _send_back(player, f, 0.0)
	await _until(func() -> bool: return f.mover.state == Does.NAILED, 60)
	_check("backbreaker: punched back it nails it too, as high up the wall, over a low block before it", back and f.mover.on_wall and f.mover.state == Does.NAILED and f.mover.pin.y - HERE.y > 8.0 and f.mover.pin.z < HERE.z - 43.5 and player.health >= player.max_health, [back, f.mover.state, f.mover.pin - HERE, player.max_health - player.health])
	low.queue_free()
	await _hitstop_over()
	await _until(func() -> bool: return not f.is_down() and f.mover.state != Does.NAILED, 400)
	_put(player, HERE)
	f.place_at(HERE + Vector3(0, 0, -26))
	await _frames(40)
	player.sword.force_guard = true
	await _frames(40)
	back = await _held_guard(player, f)
	_check("backbreaker: a guard you were holding all along doesn't nail it", not back and not f.is_down(), [back, f.is_down()])
	player.sword.force_guard = false
	wall.queue_free()

	# No wall it can hang on: to the floor.
	var cover = _test_box(HERE + Vector3(0, 1.25, -44), Vector3(30, 2.5, 2))
	_put(player, HERE)
	f.place_at(HERE + Vector3(0, 0, -26))
	await _frames(40)
	back = await _send_back(player, f, 9.0)
	await _until(func() -> bool: return f.mover.state == Does.NAILED, 60)
	await _hitstop_over()
	await _frames(40)
	var hips: float = rig.hips.global_position.y - HERE.y
	_check("backbreaker: only a low cover far behind it: nailed to the floor, on its back, none of it in the floor", hips > 0.0 and back and not f.mover.on_wall and f.is_down() and rig.chest.global_position.y - HERE.y < 0.8, [back, f.mover.on_wall, rig.chest.global_position - f.global_position, hips])
	cover.queue_free()
	f.queue_free()

	# With the health it has: nailed, one cut ends it.
	await _hitstop_over()
	_put(player, HERE)
	f = await _meet(player, IT, 26.0)
	await _frames(20)
	back = await _send_back(player, f, 9.0)
	await _hitstop_over()
	await _frames(20)
	var left: float = f.health.health
	if not f.health.is_dead:
		_combat().strike(f, &"sword", 10.0, _combat().center(f))
	_check("backbreaker: sent back, and one cut more: dead", back and f.health.is_dead, [back, left])
	await _hitstop_over()
	await _over(player)


# It shoots, your guard was up long before.
func _held_guard(player, f) -> bool:
	f.mover.ribs = f.mover.most_ribs
	_does(f, &"shoot")
	var back := [false]
	var watch := func(hit, _r) -> void: back[0] = back[0] or hit.has("sent well")
	f.hit_taken.connect(watch)
	var came := [false]
	for i in 130:
		came[0] = came[0] or _bones_of(f).size() > 0
		await physics_frame
	f.hit_taken.disconnect(watch)
	return back[0] or not came[0]


func _rolls(player) -> void:
	await _start(player, HERE)
	player.invulnerable = true
	var f = await _meet(player, IT, 6.0, false, {"max_health": 5000.0})
	var gone: bool = await _until(func() -> bool: return _seen(player, f, Vector3.FORWARD).length() > 17.0, 240)
	_check("backbreaker: come near and it rolls away from you", gone, _seen(player, f, Vector3.FORWARD).length())
	await _until(func() -> bool: return f.mover.state == Does.STANDS, 200)

	# None left: it stands and grows them back, and doesn't shoot till then.
	f.mover.ribs = 0
	f.mover.leave(f)
	var grew: bool = await _until(func() -> bool: return f.mover.state == Does.GROWS, 400)
	var t := 0
	while f.mover.state == Does.GROWS and t < 400:
		await physics_frame
		t += 1
	_check("backbreaker: out of bones it stands there and grows them back", grew and t > 140 and t < 200 and f.mover.ribs == f.mover.most_ribs and _ribs_of(f) == 6, [grew, t / 60.0, f.mover.ribs, _ribs_of(f)])

	# Knocked over before it grew one back, whatever it was doing: it does it when it's up again.
	var after := {}
	for s: int in [Does.GATHERS, Does.ROLLS, Does.OPENS, Does.GROWS]:
		await _until(func() -> bool: return f.mover.state == Does.STANDS and f.move == null, 400)
		f.mover.ribs = 0
		f.mover.leave(f)
		var got_to: bool = await _until(func() -> bool: return f.mover.state == s, 400)
		f.knock_down(0.4)
		await _frames(5)
		var lay: bool = f.is_down() and f.mover.ribs == 0
		await _until(func() -> bool: return f.mover.ribs == f.mover.most_ribs, 500)
		after[Does.find_key(s)] = [got_to, lay, f.mover.ribs, _ribs_of(f)]
	_check("backbreaker: knocked over with none left, it grows them back once it's up", after.values().all(func(a: Array) -> bool: return a == [true, true, 6, 6]), after)
	_check("backbreaker: how high it hangs its bones is only in the Lab while it carries some", f.mover.lab_needs().has("hangs_at") and "carries" in f.mover, f.mover.lab_needs())
	f.queue_free()

	# A small room with pillars, you after it all the time: it never sticks, never leaves it.
	await _start(player, HERE)
	player.invulnerable = true
	var walls: Array = []
	for s: Array in [[Vector3(0, 4, -15), Vector3(31, 8, 1)], [Vector3(0, 4, 15), Vector3(31, 8, 1)], [Vector3(-15, 4, 0), Vector3(1, 8, 31)], [Vector3(15, 4, 0), Vector3(1, 8, 31)], [Vector3(6, 4, 5), Vector3(2, 8, 2)], [Vector3(-6, 4, -5), Vector3(2, 8, 2)]]:
		walls.append(_test_box(HERE + s[0], s[1]))
	f = await _meet(player, IT, 10.0, true, {"max_health": 5000.0})
	var shot := [0]
	f.shot_fired.connect(func(_v) -> void: shot[0] += 1)
	var out := 0.0
	var rolled := 0
	for i in 20 * 60:
		var to: Vector3 = (f.global_position - player.global_position) * Vector3(1, 0, 1)
		await _run(player, to if to.length() > 1.0 else Vector3.FORWARD, 1.0 / 60.0, 8.0 if to.length() > 2.0 else 0.0)
		out = maxf(out, maxf(absf(f.global_position.x - HERE.x), absf(f.global_position.z - HERE.z)))
		rolled += 1 if f.mover.state == Does.ROLLS else 0
	_check("backbreaker: in a small room with you after it, it stays in it, keeps rolling and still shoots", out < 14.6 and absf(f.global_position.y - HERE.y) < 0.3 and rolled > 60 and shot[0] >= 2, [out, f.global_position.y - HERE.y, rolled / 60.0, shot[0]])
	f.queue_free()
	for w in walls:
		w.queue_free()
	await _frames(3)

	# On a slab with nothing round it: it doesn't roll off.
	var slab = _test_box(HERE + Vector3(0, 29.5, 0), Vector3(40, 1, 40))
	_put(player, HERE + Vector3(0, 30, 0))
	f = await _meet(player, IT, 12.0, true, {"max_health": 5000.0})
	var low := INF
	for i in 14 * 60:
		var to: Vector3 = (f.global_position - player.global_position) * Vector3(1, 0, 1)
		var me: Vector3 = player.global_position - HERE
		if maxf(absf(me.x), absf(me.z)) > 17.0:
			_put(player, HERE + Vector3(0, 30, 0))
		await _run(player, to if to.length() > 1.0 else Vector3.FORWARD, 1.0 / 60.0, 8.0 if to.length() > 2.0 else 0.0)
		low = minf(low, f.global_position.y)
	_check("backbreaker: it never rolls off an edge", low > HERE.y + 29.8, low - HERE.y)
	f.queue_free()
	slab.queue_free()
	player.invulnerable = false
	await _over(player)


# You run round the low ledges of the endless hall (four metres up: the others fit under them). It's nearly five metres high, rolled up too.
func _under_ledges() -> void:
	var player = await _switch_mode(33, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)
	player.invulnerable = true
	a.layouts.change_to(0, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	await _frames(30)
	_put(player, Vector3(-24, 0.1, -28))
	var f = _spawn_fighter(Vector3(-24, 0.1, -10), {"max_health": 5000.0}, IT, a)
	f.target = player
	f.brain_on = true
	f.notice()
	await _frames(30)
	var tall := 0.0
	for n in f.get_node("Body").find_children("*", "VisualInstance3D", true, false):
		if n.is_visible_in_tree():
			tall = maxf(tall, (n.global_transform * n.get_aabb()).end.y - f.global_position.y)
	var space = f.get_world_3d().direct_space_state
	var under := 0
	var shot := [0]
	f.shot_fired.connect(func(_v) -> void: shot[0] += 1)
	var stops := [Vector3(-24, 0, -28), Vector3(-34, 0, -10), Vector3(-34, 0, -28), Vector3(-10, 0, -20)]
	var on := 0
	for i in 22 * 60:
		var to: Vector3 = (stops[on] - player.global_position) * Vector3(1, 0, 1)
		if to.length() < 1.0 or i % 240 == 239:
			on = (on + 1) % stops.size()
		await _run(player, to if to.length() > 1.0 else Vector3.FORWARD, 1.0 / 60.0, 12.0)
		var at: Vector3 = f.global_position
		under += int(LevelRay.blocked(f, space, at + Vector3.UP, at + Vector3.UP * 4.6))
	_check_all("backbreaker: nearly five metres high, it never goes under a ledge four metres up, and goes on shooting", {"big": tall > 4.0 and tall < 5.6, "never under": under == 0, "shoots": shot[0] >= 3},
		{"tall": tall, "under one": under, "shots": shot[0]})
	await _to_where_it_cannot_get(a, f)
	await _past_a_ledge(f)
	await _nailed_over_a_ledge(player, f)
	await _mode_back(10)


# From one side of a low ledge to the other: the others' way leads under it (it's too high for that, and gets stuck there), its own round it.
func _past_a_ledge(f) -> void:
	var own: RID = f.mover.nav.own_map
	var got := {}
	for how: String in ["as the others walk", "as it is"]:
		f.mover.nav.own_map = RID() if how == "as the others walk" else own
		f.target = null
		f.place_at(Vector3(-28, 0.1, -10.5))
		f.mover.state = Does.GATHERS
		f.mover._goal = Vector3(-28, 0, -33)
		f.mover._best = 0.0
		f.mover._roll_off(f)
		var under := 0
		var t := 0
		while f.mover.state == Does.ROLLS and t < 320:
			await physics_frame
			f.mover._roll(f, 1.0 / 60.0)
			f.move_and_slide()
			t += 1
			var at: Vector3 = f.global_position
			under += int(LevelRay.blocked(f, f.get_world_3d().direct_space_state, at + Vector3.UP, at + Vector3.UP * 4.6))
		got[how] = [under, t, snappedf(f.global_position.distance_to(Vector3(-28, 0, -33)), 0.1)]
	f.mover.nav.own_map = own
	_check("backbreaker: a low ledge on its way: the others' way leads under it and it would run into that, its own goes round", got["as the others walk"][2] > 12.0 and got["as it is"][0] == 0 and got["as it is"][2] < 4.0, got)


# Its bone sent back with a ledge between it and the wall: it hangs where it comes down to the floor again, never over the top of the ledge.
func _nailed_over_a_ledge(player, f) -> void:
	f.set_physics_process(true)
	f.brain_on = false
	f.place_at(Vector3(-16.9, 0.1, -22.8))
	_put(player, Vector3(9.8, 0.1, -17.4))
	await _frames(5)
	var way: Vector3 = ((f.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	f.mover._from = f.global_position
	f.mover._pin_from = f.mover._from + Vector3.UP * f.mover._bone_up()
	var space = f.get_world_3d().direct_space_state
	var high := LevelRay.hit(f, space, f.global_position + Vector3.UP * f.mover.hangs_at, f.global_position + Vector3.UP * f.mover.hangs_at + way * f.mover.carries)
	var over: bool = not high.is_empty() and LevelRay.hit(f, space, high["position"] - way * 2.0, high["position"] - way * 2.0 + Vector3.DOWN * 12.0).get("position", Vector3.ZERO).y > 4.0
	var hangs: bool = f.mover._find_a_wall(f, space, way)
	_check("backbreaker: sent back at a wall with a ledge before it, it comes down on the floor, not up on the ledge", over and hangs and f.mover._to.y < 1.0, [over, hangs, f.mover._pin_to, f.mover._to])


# Places its paths end before (on top of a cover, on the rim of a ledge): it rolls as near as it gets and stands up there, it doesn't circle round it.
func _to_where_it_cannot_get(a, f) -> void:
	var map: RID = f.mover.nav.own_map
	var got := []
	f.set_physics_process(false)   # (only its rolling, nobody to think of a better place for)
	for x in range(-32, 33, 4):
		for z in range(-32, 33, 4):
			var at := Vector3(x, 0.0, z)
			var gets: Vector3 = NavigationServer3D.map_get_closest_point(map, at)
			var short := Vector2(gets.x - at.x, gets.z - at.z).length()
			if short < 1.8 or short > 3.5 or absf(gets.y) > 0.5 or got.size() >= 8:
				continue
			var from: Vector3 = NavigationServer3D.map_get_closest_point(map, gets + (gets - at).normalized() * 12.0)
			var way := NavigationServer3D.map_get_path(map, from, at, true)
			if absf(from.y) > 0.5 or from.distance_to(gets) < 8.0 or way.is_empty() or way[-1].distance_to(gets) > 1.0:   # (no way there at all)
				continue
			f.target = null
			f.place_at(from + Vector3.UP * 0.1)
			f.mover.state = Does.GATHERS
			f.mover._goal = at
			f.mover._best = 0.0
			f.mover._roll_off(f)
			var t := 0
			while f.mover.state == Does.ROLLS and t < 320:
				await physics_frame
				f.mover._roll(f, 1.0 / 60.0)
				f.move_and_slide()
				t += 1
			var long := 0.0
			for i in range(1, way.size()):
				long += way[i].distance_to(way[i - 1])
			got.append([at, snappedf(short, 0.1), t, snappedf(long, 0.1), snappedf(Vector2(f.global_position.x - gets.x, f.global_position.z - gets.z).length(), 0.1)])
	_check("backbreaker: sent to where it doesn't fit it rolls as near as it gets and stops there, no circles", map.is_valid() and got.size() >= 3 and got.all(func(g: Array) -> bool: return g[2] > 20 and g[2] < 60.0 + g[3] / 12.0 * 60.0 and g[4] < 2.5), got)


# Two of them: one here, and one a friend's game runs that does as the first (what it tells goes through the bytes that go over the line).
func _of_a_friend(player) -> void:
	await _start(player, HERE)
	var wall = _test_box(HERE + Vector3(0, 5, -44.5), Vector3(60, 10, 1))
	var there = await _meet(player, IT, 26.0, false, {"max_health": 5000.0})
	var here = await _meet(player, IT, 26.0, false, {"max_health": 5000.0})
	here.place_at(there.global_position + Vector3(12, 0, 0))
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	strings.put_on(here, func() -> Array: return [], func() -> Node3D: return player, func(_h, _r) -> void: pass)
	var tell := func() -> void: here.mover.shows(bytes_to_var(var_to_bytes(there.mover.tells())))
	await _frames(20)

	# It shoots: the friend's game says how many ribs it has left, also when the bone flies here a moment later.
	there.mover.ribs = 4
	tell.call()
	var told: int = here.mover.ribs
	here.shot_fired.emit(null)
	_check("backbreaker: a friend's one shows as many ribs as they say, its shot takes no second one", told == 4 and here.mover.ribs == 4, [told, here.mover.ribs])

	# Sent back in the friend's game: it flies to the wall, and halfway there it becomes yours.
	var back := await _send_back(player, there, 9.0)
	await _hitstop_over()
	await _until(func() -> bool: return there.mover.state == Does.FLIES, 30)
	tell.call()
	var flew: bool = here.mover.state == Does.FLIES and there.mover.state == Does.FLIES
	here.strings.take_off()
	var furthest := 0.0
	var from: Vector3 = there.global_position
	for i in 50:
		await physics_frame
		furthest = maxf(furthest, here.global_position.distance_to(from))
	_check("backbreaker: as it becomes yours in the middle of its flight it goes on to the same wall", back and flew and here.strings == null and furthest < 40.0 and here.global_position.distance_to(there.global_position) < 6.0, [back, flew, furthest, here.global_position - HERE, there.global_position - HERE])
	for f in [there, here]:
		f.queue_free()
	wall.queue_free()
	await _hitstop_over()
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var stays := {}
	var last = null
	for kind: StringName in [&"sword", &"punch", &"explosion", &"shot"]:
		var f = await _meet(player, IT, 16.0)
		await _frames(20)
		if kind == &"explosion":
			_combat().now.source = &"explosive"
		var b = await _body_of(player, f, &"shot" if kind == &"explosion" else kind)
		_combat().now.source = &""
		await _hitstop_over()
		stays[kind] = b.pieces.size() if b != null else 0
		last = b
		if kind != &"shot":
			root.get_node("Fx").clear()
			f.queue_free()
			await _frames(3)
	_check("backbreaker: a cut, a punch, an explosion and a shot kill it, and its body stays", stays.values().all(func(n: int) -> bool: return n >= 8), stays)

	# Its string snapped: it lies there straight.
	await _frames(90)
	var ends: Array = last.pieces.map(func(p) -> Vector3: return p.middle()) if last != null else [Vector3.ZERO]
	var long := 0.0
	var high := 0.0
	for p: Vector3 in ends:
		high = maxf(high, p.y - HERE.y)
	for shin: int in [7, 11]:   # (from its head to the shins still on it: a shot may have taken one off. In its bow that's under six metres)
		if ends.size() == 12 and ends[shin].distance_to(ends[0]) < 6.0:
			long = maxf(long, ends[3].distance_to(ends[shin]))
	_check("backbreaker: dead it has sprung straight and lies on the floor", long > 7.5 and high < 1.4, [long, high])
	var bits: int = await _shot_to_bits(player, last) if last != null else 0
	_check("backbreaker: its body bursts in the end", bits >= 2 and bits <= 14, bits)

	# Nothing of it is left once it's gone.
	await _start(player)
	player.invulnerable = true
	var wall = _test_box(HERE + Vector3(0, 5, 8.5), Vector3(40, 10, 1))
	var f = await _meet(player, IT, 26.0)
	_does(f, &"shoot")
	_put(player, HERE + Vector3(0, 0, 3))
	await _frames(62)
	_put(player, HERE + Vector3(12, 0, 3))
	await _frames(30)
	var stuck := _stuck().size()
	player.invulnerable = false
	player.health = player.max_health
	_put(player, HERE + Vector3(_stuck()[0].global_position.x if stuck > 0 else 0.0, 0, 7.4))
	await _frames(20)
	var harmless: bool = player.health >= player.max_health
	f.queue_free()
	await _frames(3)
	Volley.clear_all(tree)
	await _frames(3)
	_check("backbreaker: its bone stays in the wall behind you, harms nobody there, and goes with the rest", stuck == 1 and harmless and _stuck().is_empty(), [stuck, harmless, _stuck().size()])
	wall.queue_free()
	await _over(player)
