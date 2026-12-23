extends "res://tests/helpers/suite.gd"
## What an enemy's shot can do besides flying: grow, run along the floor, circle, stay (ShotDef); lasers (BeamDef, Beam); what spreads over the
## floor (SpreadDef, Spread) and what comes out of it to stand on (SolidDef, Solid). That hundreds at once do the same: shots.gd.

const FILES := "res://resources/enemies/"
const HERE := Vector3(0, 1700, 0)

var _place: Node3D


func sections() -> Array:
	return [
		section("shotmoves", "An enemy's shot that grows, opens, runs along the floor and up walls, circles, sticks or hangs", func() -> void: await _move_checks(_p())),
		section("beams", "Lasers any enemy can fire: warning, burning, turning, following, on and off, between two, what stops them, when they go", func() -> void: await _beam_checks(_p())),
		section("leftbehind", "What a shot leaves: something that spreads over the floor, something solid you stand on", func() -> void: await _left_checks(_p())),
	]


func _start(player, feet: Vector3) -> void:
	Volley.clear_all(tree)
	_place = Node3D.new()
	root.add_child(_place)
	_test_box(HERE + Vector3(0, -1, 0), Vector3(80, 1, 80))   # (its top: 0.5 under HERE)
	player.respawn()
	_put(player, feet)
	await _frames(5)


func _over() -> void:
	Volley.clear_all(tree)
	_place.queue_free()
	await _frames(2)


func _changed(path: String, with: Dictionary) -> Resource:
	var d: Resource = load(FILES + path + ".tres").duplicate()
	for setting: String in with:
		d.set(setting, with[setting])
	return d


func _fly(def: ShotDef, from: Vector3, velocity: Vector3, target: Node3D = null, shooter: Node3D = null) -> Shot:
	var k := Shot.new()
	k.def = def
	k.spawn_at = from
	k.velocity = velocity
	k.target = target
	k.shooter = shooter
	k.source = shooter
	_place.add_child(k)
	return k


func _one(def: ShotDef, more := {}) -> VolleyDef:
	var v := VolleyDef.new()
	v.shot = def
	for setting: String in more:
		v.set(setting, more[setting])
	return v


# ---------------------------------------------------------------- the ways it moves

func _move_checks(player) -> void:
	var far := HERE + Vector3(0, -0.5, 30)
	await _start(player, far)

	# Growing: as fast as it says, no bigger than it says, and its hit with it.
	var big := _fly(_changed("shots/growing_orb", {"grows": 1.0, "grows_to": 1.0}), HERE + Vector3(0, 5, 0), Vector3(0, 0, 0.6))
	await _frames(31)
	var half: float = big.radius
	await _frames(60)
	_check("shot grows: its radius by Grows a second, up to Grows To, what you see with it", absf(half - 0.7) < 0.04 and is_equal_approx(big.radius, 1.0) and absf(big._ball.scale.x - 2.0) < 0.01, [half, big.radius, big._ball.scale])
	big.queue_free()
	var before: float = player.health
	_fly(_changed("shots/growing_orb", {"radius": 0.1, "grows": 8.0, "grows_to": 2.5}), far + Vector3(2.4, 0.9, -6), Vector3(0, 0, 12), player)
	await _frames(40)
	var wide_hits: bool = player.health < before
	before = player.health
	_fly(_changed("shots/growing_orb", {"radius": 0.1, "grows": 0.0}), far + Vector3(2.4, 0.9, -6), Vector3(0, 0, 12), player)
	await _frames(40)
	_check("shot grows: grown it hits you where it would have gone past", wide_hits and player.health == before, [wide_hits, before, player.health])

	# A ring that opens on the floor: it gets you where you stand, and goes under you when you jump.
	Volley.clear_all(tree)
	await _frames(2)
	var ring: VolleyDef = load(FILES + "volleys/opening_rings.tres").duplicate()
	ring.repeats = 1
	var got := []
	for up: float in [0.0, 1.5]:
		player.respawn()
		_put(player, HERE + Vector3(0, -0.5 + up, 8))
		before = player.health
		Volley.start(ring, null, null, player, null, HERE + Vector3(0, 0.8, 0), Vector3.FORWARD, _place)
		var on_floor: Shot = _shots()[0]
		var low: float = on_floor.global_position.y
		for i in 100:
			await _frames(1)
			if up > 0.0:   # (held up there, as in a jump)
				_put(player, HERE + Vector3(0, -0.5 + up, 8))
		got.append([player.health < before, snappedf(low, 0.01), on_floor.long if is_instance_valid(on_floor) else -1.0])
		Volley.clear_all(tree)
		await _frames(2)
	_check("shot opens: a ring on the floor widens, hits you where you stand, and passes under you in the air", got[0][0] and not got[1][0] and absf(got[0][1] - (HERE.y - 0.2)) < 0.06 and got[1][2] > 25.0, got)

	# Along the floor: it falls to it, goes over a step, up a wall, over its top and down the other side. Without Climbs a wall ends it.
	_put(player, far)
	_test_box(HERE + Vector3(0, -0.3, -4), Vector3(4, 0.4, 2))
	_test_box(HERE + Vector3(0, 1.0, -12), Vector3(4, 3, 2))
	var runs: ShotDef = _changed("shots/crawler", {"homing": 0.0, "life": 9.0})
	var k := _fly(runs, HERE + Vector3(0, 1.5, 4), Vector3(0, -5, -12))
	var way := []
	var speeds := []
	for i in 150:
		await _frames(1)
		way.append(k.global_position - HERE)
		if k.surface != Vector3.ZERO:
			speeds.append(k.velocity.length())
	var on := func(z: float, y: float, by := 0.2) -> bool: return way.any(func(p: Vector3) -> bool: return absf(p.z - z) < 0.25 and absf(p.y - y) < by)
	_check_all("shot crawls: down to the floor, over a step, up a wall, over its top, down behind it and on, as fast all the way", {
		"the floor": on.call(0.0, -0.15), "the step": on.call(-4.0, 0.25), "the floor again": on.call(-8.0, -0.15), "up the wall": on.call(-10.65, 1.5), "its top": on.call(-12.0, 2.85),
		"down behind": on.call(-13.35, 1.5), "and on": on.call(-16.0, -0.15), "as fast": speeds.all(func(s: float) -> bool: return absf(s - 13.0) < 0.05)}, {"from": way[0], "to": way[-1], "speeds": [speeds.min(), speeds.max()]})
	k.queue_free()
	var stops := _fly(_changed("shots/crawler", {"homing": 0.0, "climbs": false}), HERE + Vector3(0, 0.0, -8), Vector3(0, 0, -13))
	await _frames(40)
	_check("shot crawls: with Climbs off a wall ends it", not is_instance_valid(stops) or stops.ended)
	stops = _fly(_changed("shots/crawler", {"homing": 0.0, "climbs": false}), HERE + Vector3(0, 1.8, -8.5), Vector3(0, 0, -13))
	await _frames(20)
	_check("shot crawls: ...also one that meets the wall before it's down", not is_instance_valid(stops) or stops.ended)
	var rains := _fly(_changed("shots/crawler", {"homing": 0.0}), HERE + Vector3(12, 14, 0), Vector3(0, -13, 0))
	await _frames(75)
	_check("shot crawls: come down from high up it runs along the floor as fast as its file says", rains.surface.is_equal_approx(Vector3.UP) and absf(rains.velocity.length() - 13.0) < 0.05, [rains.surface, rains.velocity])
	rains.queue_free()
	before = player.health
	_put(player, HERE + Vector3(3, -0.5, 14))
	_fly(load(FILES + "shots/crawler.tres"), HERE + Vector3(0, 0.0, 4), Vector3(0, 0, 13), player)
	await _frames(90)
	_check("shot crawls: it turns after you along the floor and hits you", player.health < before, [before, player.health])

	# Round who fired it, then at you.
	_put(player, far)
	var f = _spawn_fighter(HERE + Vector3(20, -0.5, 0), {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
	await _frames(3)
	var round_it: ShotDef = _changed("shots/circler", {"circle_time": 1.0, "circles": 3.0, "circle_turn": 360.0})
	var c := _fly(round_it, f.global_position + Vector3.UP, Vector3(0, 0, -18), player, f)
	var reach := []
	for i in 55:
		await _frames(1)
		if i > 26:
			reach.append((c.global_position - f.global_position - Vector3.UP).length())
	await _frames(8)
	var off_at_you: float = c.velocity.normalized().dot((player.global_position + Vector3.UP * 0.9 - c.global_position).normalized())
	_check("shot circles: round who fired it, as far out as it says, for its time; then it's off at you, at its own speed",
		reach.all(func(r: float) -> bool: return absf(r - 3.0) < 0.05) and off_at_you > 0.99 and absf(c.velocity.length() - 18.0) < 0.1, [reach.min(), reach.max(), off_at_you, c.velocity])
	c.queue_free()

	c = Shot.new()   # (out of another shot, 12 m from who fired it: it doesn't jump back to them)
	c.def = round_it
	c.depth = 1
	c.spawn_at = f.global_position + Vector3(-12, 1, 0)
	c.velocity = Vector3(0, 0, 18)
	c.shooter = f
	_place.add_child(c)
	await _frames(3)
	_check("shot circles: one that comes out of another shot just flies off", c.circling < 0.0 and c.global_position.distance_to(f.global_position) > 11.0, [c.circling, c.global_position - HERE])
	c.queue_free()

	# Sticks: in the wall it hit, its time or until you're near; then it goes off. Punched, it's yours.
	var sticky: ShotDef = _changed("shots/sticking_orb", {"stays_for": 1.0, "wakes_near": 0.0})
	var s := _fly(sticky, HERE + Vector3(0, 1, -5), Vector3(0, 0, -22), player)
	await _frames(40)
	var held := [s.stayed and s.waking < 0.0, snappedf(s.global_position.z - HERE.z, 0.01)]
	await _frames(20)
	var still: bool = is_instance_valid(s) and not s.ended and s.waking > 0.0   # (it swells before its time is up, too)
	await _frames(30)
	_check("shot sticks: in the wall it hit, for its time, and then it ends as its file says", held[0] and absf(held[1] + 10.85) < 0.06 and still and not is_instance_valid(s), [held, still])
	var waits := _fly(_changed("shots/mine", {"hangs_after": 0.2, "stays_for": 60.0, "wakes_near": 4.0, "wakes_in": 0.5}), HERE + Vector3(-15, 0.4, 0), Vector3(0, 0, 5), player)
	await _frames(60)
	var asleep: bool = waits.stayed and waits.waking < 0.0
	player.respawn()
	_put(player, waits.global_position + Vector3(3.2, -0.9, 0))
	before = player.health
	await _frames(12)
	var wakes: bool = waits.waking > 0.0 and player.health == before
	player.rotation.y = -PI * 0.5   # (it's behind you)
	await _frames(4)
	var hud_ring = get_first_node_in_group("hud").threat_ring
	var told: bool = hud_ring.marks.has(-waits.number)
	await _frames(25)
	_check("shot hangs: it sleeps till you're near, swells (the ring tells you, if you don't see it), and goes off", asleep and wakes and told and not is_instance_valid(waits) and player.health < before,
		[asleep, wakes, told, before, player.health])
	player.rotation.y = 0.0
	var mine := _fly(_changed("shots/mine", {"hangs_after": 0.1, "wakes_near": 0.0, "stays_for": 60.0}), HERE + Vector3(-15, 1, 10), Vector3(0, 0, 5), player)
	await _frames(20)
	mine.parry(Vector3.RIGHT, 1.5, 1.0, player)
	await _frames(10)
	_check("shot hangs: sent back it flies again, as fast as such a shot does", not mine.stayed and mine.velocity.x > 10.0 and mine.global_position.x > HERE.x - 14.0, [mine.velocity, mine.global_position - HERE])
	# Along the floor and then it stops: on what it lay on. When that goes, it goes off.
	var block := _test_box(HERE + Vector3(-15, 0.5, -20), Vector3(6, 2, 6))
	await _frames(2)
	var early := _fly(_changed("shots/mine", {"hangs_after": 5.0, "wakes_near": 0.0, "stays_for": 1.0}), HERE + Vector3(-15, 1.5, 5), Vector3(0, -12, 0))
	await _frames(20)
	var lies_there: bool = is_instance_valid(early) and early.stayed and early.global_position.y < HERE.y + 0.6
	await _frames(70)
	_check("shot hangs: one that meets the floor before it stops lies there and waits just the same, then goes off", lies_there and not is_instance_valid(early), [lies_there, is_instance_valid(early)])

	var on_it := _fly(_changed("shots/mine", {"crawls": true, "hangs_after": 0.3, "wakes_near": 0.0, "stays_for": 60.0}), HERE + Vector3(-15, 1.9, -20), Vector3(0, 0, 5))
	await _frames(40)
	var lay: bool = on_it.stayed and on_it.held_by == block
	block.free()
	await _frames(3)
	_check("shot crawls, then stays: it lies on what it stopped on, and goes off when that's gone", lay and not is_instance_valid(on_it), [lay, is_instance_valid(on_it)])

	# A ring opening behind you: its edge comes at you, and the ring round the crosshair says so. One that opens without moving lies as it was fired.
	player.respawn()
	_put(player, HERE + Vector3(0, -0.5, 30))
	player.rotation = Vector3.ZERO
	Volley.clear_all(tree)
	hud_ring.marks.clear()
	await _frames(2)
	Volley.start(_one(_changed("shots/opening_ring", {"speed": 0.0}), {"aim": VolleyDef.Aim.UP}), null, null, player, null, HERE + Vector3(0, -0.2, 40), Vector3.FORWARD, _place)
	await _frames(30)
	var opens: Shot = _shots()[0]
	var edge_mark = hud_ring.marks.get(-opens.number)
	_check("shot opens: behind you, its edge has its red mark; with no speed at all it lies as it was fired", edge_mark != null and edge_mark.danger and edge_mark.dir.z > 0.9 and opens.way().is_equal_approx(Vector3.UP), [edge_mark != null, opens.way(), opens.long])
	await _over()


# ---------------------------------------------------------------- lasers

func _beam(def: BeamDef, from: Vector3, way: Vector3, target: Node3D = null, by: Node3D = null) -> Beam:
	return Beam.fire(_one(def), _place, by, null, target, from, way)


func _beam_checks(player) -> void:
	var feet := HERE + Vector3(0, -0.5, 8)
	await _start(player, feet)
	var plain: BeamDef = _changed("beams/sweeping_beam", {"moves": 0, "warn_time": 0.5, "burn_time": 1.0, "hit_every": 0.3, "reach": 40.0, "damage": 5.0})
	var chest := HERE + Vector3(0, 0.4, 0)
	var count: int = Shot.alive

	# Nothing while it warns; then it burns you every so often; then it's gone, and its place under the cap with it.
	var b := _beam(plain, chest, Vector3.BACK, player)
	var counted: bool = Shot.alive == count + 1
	await _frames(28)
	var warned := [player.health, b.burning(), b._tube.global_basis.x.length()]
	var full: float = player.max_health
	await _frames(30)
	var burns := [b.burning(), b._tube.global_basis.x.length()]
	await _frames(20)
	var hits: int = b.burnt
	await _frames(20)
	_check("beam: a thin line first that doesn't hurt, then it burns you again and again, then it's gone; it counts as one shot",
		counted and warned[0] == full and not warned[1] and burns[0] and burns[1] > warned[2] * 3.0 and hits == 3 and player.health < full and not is_instance_valid(b) and Shot.alive == count, [warned, burns, hits, player.health, Shot.alive])

	# A wall stops it, it can't be blocked or parried, and it's red.
	player.respawn()
	_put(player, feet)
	var wall := _test_box(HERE + Vector3(0, 1, 4), Vector3(4, 4, 0.5))
	await _frames(2)
	b = _beam(plain, chest, Vector3.BACK, player)
	await _frames(70)
	_check("beam: a wall stops it, and it's the red of what you can only dodge", player.health == full and b.burnt == 0 and absf(b.ends.z - HERE.z - 3.75) < 0.02 and not Shot.sendable(plain)
		and (b._tube.material_override as StandardMaterial3D).albedo_color.is_equal_approx(AttackColors.LOOK.only_dodge), [b.ends - HERE, player.health])
	b.free()
	wall.free()

	# Turns: from where it starts beside you, over you, as fast as it says.
	b = _beam(_changed("beams/sweeping_beam", {"warn_time": 0.0, "turns_from": -60.0, "turn_speed": 90.0, "burn_time": 3.0}), chest, Vector3.BACK, player)
	var began: float = rad_to_deg(b.way.angle_to(Vector3.BACK))
	await _frames(20)
	var not_yet: int = b.burnt
	await _frames(41)
	var turned: float = rad_to_deg(b.way.signed_angle_to(Vector3.BACK, Vector3.UP))
	_check("beam: it swings from beside you across you", absf(began - 60.0) < 0.1 and not_yet == 0 and b.burnt >= 1 and absf(turned + 31.5) < 3.0, [began, not_yet, b.burnt, turned])
	b.free()

	# A quick one, far out, doesn't jump over you.
	var missed := 0
	for i in 8:
		player.respawn()
		_put(player, HERE + Vector3(0, -0.5, 30))
		b = _beam(_changed("beams/sweeping_beam", {"warn_time": 0.0, "turns_from": -30.0 - i * 0.7, "turn_speed": 500.0, "burn_time": 3.0}), chest, Vector3.BACK, player)
		await _frames(9)
		missed += 1 if b.burnt == 0 else 0
		b.free()
	_check("beam: turning quickly, 30 m off, it never jumps over you", missed == 0, missed)
	player.respawn()
	_put(player, feet)

	# While it's a thin line it stands: it begins to burn where it showed, however long it warned.
	b = _beam(_changed("beams/sweeping_beam", {"warn_time": 0.5, "turns_from": -60.0, "turn_speed": 200.0}), chest, Vector3.BACK, player)
	await _frames(28)
	var shows: float = rad_to_deg(b.way.angle_to(Vector3.BACK))
	await _frames(12)
	_check("beam: the thin line shows where it begins, and it turns only once it burns", absf(shows - 60.0) < 0.1 and rad_to_deg(b.way.angle_to(Vector3.BACK)) < 40.0, [shows, b.way])
	b.free()

	# Follows: never faster than it says.
	b = _beam(_changed("beams/following_beam", {"warn_time": 0.0, "follow_speed": 5.0, "burn_time": 9.0}), chest, Vector3.BACK, player)
	_put(player, feet + Vector3(6, 0, 0))
	await _frames(1)
	var last: Vector3 = b.way
	var fastest := 0.0
	var far: float = (player.global_position - chest).length()
	for i in 90:
		await _frames(1)
		fastest = maxf(fastest, last.angle_to(b.way) * far * 60.0)
		last = b.way
	_check("beam: it follows you, and no faster than Follow Speed where you are", b.burnt >= 1 and fastest < 5.4 and fastest > 4.4, [b.burnt, fastest])
	b.free()

	# On and off.
	b = _beam(_changed("beams/blinking_beam", {"warn_time": 0.2, "blink_on": 0.2, "blink_off": 0.3, "burn_time": 1.5, "moves": 0}), chest + Vector3(0, 6, 0), Vector3.BACK)
	var on := ""
	for i in 90:
		await _frames(1)
		on += "1" if is_instance_valid(b) and b.burning() else "0"
	_check("beam: on and off, as long as it says each time", on.split("0", false).size() == 3 and on.split("0", false)[1].length() in [11, 12, 13] and on.split("1", false)[1].length() in [17, 18, 19], on)

	# It goes with its enemy, and dies with it; hit out of its move, it's gone too.
	player.respawn()
	_put(player, HERE + Vector3(30, -0.5, 30))
	var gone := {}
	for how: String in ["died", "flinched", "stays through a flinch"]:
		var f = _spawn_fighter(HERE + Vector3(-10, -0.5, 0), {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
		await _frames(2)
		b = Beam.fire(_one(_changed("beams/following_beam", {"burn_time": 9.0}), {"stops_with_move": how != "stays through a flinch"}), _place, f, null, null, f.global_position + Vector3.UP, Vector3.BACK)
		f.global_position += Vector3(2, 0, 0)
		await _frames(2)
		var with_it: bool = b.start.distance_to(f.global_position + Vector3.UP) < 0.1
		(f.died if how == "died" else f.flinched).emit()
		await _frames(2)
		gone[how] = [with_it, not is_instance_valid(b)]
		f.queue_free()
		Volley.clear_all(tree)
		await _frames(2)
	_check("beam: it goes where its enemy goes, and is gone when that dies or is hit out of its move (unless its volley says it goes on)",
		gone == {"died": [true, true], "flinched": [true, true], "stays through a flinch": [true, false]}, gone)

	var gunner = _spawn_fighter(HERE + Vector3(-10, -0.5, 0), {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
	await _frames(2)
	var came := []
	for dies: bool in [false, true]:
		Volley.start(_one(_changed("beams/sweeping_beam", {}), {"aim": VolleyDef.Aim.RAIN_ON_YOU, "warn_time": 0.4}), gunner, null, player, null, gunner.global_position, Vector3.FORWARD, _place)
		await _frames(10)
		gunner.health.is_dead = dies
		await _frames(25)
		came.append(get_nodes_in_group(EnemyThing.GROUP).size())
		Volley.clear_all(tree)
		await _frames(2)
	gunner.queue_free()
	await _frames(2)
	_check("beam: one that comes from above doesn't come when its enemy died meanwhile", came == [1, 0], came)

	# Between two: both ends go with them; alone, it isn't fired; one of them dead or too far, it's gone.
	var two: BeamDef = _changed("beams/beam_between_two", {"warn_time": 0.0, "burn_time": 30.0, "between_reach": 15.0})
	var a = _spawn_fighter(HERE + Vector3(-5, -0.5, 0), {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
	await _frames(2)
	var alone := _beam(two, chest, Vector3.BACK, player, a)
	var strings := MoveDef.new()
	strings.volleys.append(_one(two))
	var picks := [a._needs_another(strings)]   # (it doesn't pick such a move)
	var o = _spawn_fighter(HERE + Vector3(5, -0.5, 0), {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
	_put(player, HERE + Vector3(0, -0.5, 0))
	await _frames(2)
	picks.append(a._needs_another(strings))
	b = _beam(two, chest, Vector3.BACK, player, a)
	await _frames(5)
	o.global_position.z += 1.0
	await _frames(2)
	var strung := [b.burnt >= 1, b.start.distance_to(a.global_position + Vector3.UP * 0.9) < 0.05, b.ends.distance_to(o.global_position + Vector3.UP * 0.9) < 0.05]
	o.global_position.x += 20.0
	await _frames(3)
	_check("beam between two: it hangs from one to the other and burns you in it; with nobody else there it isn't fired; too far apart, it breaks", alone == null and picks == [true, false] and strung == [true, true, true] and not is_instance_valid(b), [alone, strung, is_instance_valid(b)])

	# In a pattern: a ring of them, and the ring round the crosshair tells you of one behind you. The end of the fight takes them.
	player.respawn()
	_put(player, feet)
	Volley.start(load(FILES + "volleys/blinking_beams.tres"), a, null, player, null, chest, Vector3.BACK, _place)
	var many: int = get_nodes_in_group(EnemyThing.GROUP).size()
	Volley.clear_all(tree, [o])
	await _frames(2)
	var others: int = get_nodes_in_group(EnemyThing.GROUP).size()
	Volley.clear_all(tree, [a])
	await _frames(2)
	var none: int = get_nodes_in_group(EnemyThing.GROUP).size()
	player.rotation = Vector3.ZERO
	b = _beam(_changed("beams/following_beam", {"moves": 0, "warn_time": 5.0}), feet + Vector3(-10, 1, 1.5), Vector3.RIGHT, player)
	await _frames(4)
	var marks: Dictionary = get_first_node_in_group("hud").threat_ring.marks
	var mark = marks.get(b.get_instance_id())
	_check("beams: a pattern fires a ring of them, the end of a fight takes its own; one right behind you has its red mark on the ring", many == 6 and others == 6 and none == 0 and mark != null and mark.danger and mark.dir.z > 0.9,
		[many, others, none, mark != null])
	await _over()


# ---------------------------------------------------------------- what it leaves

func _land(def: ShotDef, over: Vector3, by: Node3D = null) -> void:
	_fly(def, over, Vector3(0, -20, 0), null, by)
	await _until(func() -> bool: return _shots().is_empty(), 60)


func _left_checks(player) -> void:
	var far := HERE + Vector3(30, -0.5, 30)
	await _start(player, far)
	# It spreads: over a step, round a wall, not through it, no further than it says; every spot stays its time.
	_test_box(HERE + Vector3(3, 0.5, 0), Vector3(0.4, 4, 3))
	_test_box(HERE + Vector3(-3, -0.3, 0), Vector3(2, 0.4, 6))
	var rot: SpreadDef = _changed("spreads/rot", {"reach": 6.0, "spreads_at": 6.0, "stays": 3.0, "ragged": 0.0, "hit_every": 0.5, "damage": 4.0})
	var flask: ShotDef = _changed("shots/rot_flask", {"spreads": rot})
	await _land(flask, HERE + Vector3(0, 1, 0))
	var s: Spread = get_nodes_in_group(EnemyThing.GROUP)[0]
	var at := func(x: float, z: float, up := -0.5) -> bool: return s.has(HERE + Vector3(x, up, z))
	await _frames(28)
	var first := [at.call(0, 0), at.call(0, 1.6), at.call(0, 5.4)]
	var behind_early: bool = at.call(4.0, 0)
	await _frames(70)
	_check_all("spread: it creeps out over the floor at its speed, over a step and round a wall, no further than it says", {
		"where it starts": first[0], "a little later": first[1], "not at once": not first[2], "to its edge": at.call(0, 5.4), "no further": not at.call(0, 7.2), "over the step": at.call(-3.2, 0, -0.1),
		"not through the wall": not behind_early, "round it": at.call(4.0, 0)}, {"squares": s.wet.size(), "first": first})
	var before: float = player.health
	_put(player, HERE + Vector3(0, -0.5, 2.4))
	await _frames(45)
	var stood: float = before - player.health
	var burnt: int = s.burnt
	_put(player, HERE + Vector3(0, 0.3, 2.4))
	player.velocity = Vector3.ZERO
	var over: bool = s.has(player.global_position)
	_put(player, far)
	await _frames(45)
	var dries := [at.call(0, 0), at.call(0, 5.4)]
	await _frames(90)
	_check("spread: standing in it hurts every so often, over it you're out of it; it dries from the middle out and is gone", burnt == 2 and stood > 0.0 and not over and not dries[0] and dries[1] and not is_instance_valid(s),
		[burnt, stood, over, dries, is_instance_valid(s)])
	# Two over each other: hurt once.
	player.respawn()
	await _land(flask, HERE + Vector3(0, 1, 14))
	await _land(flask, HERE + Vector3(0.5, 1, 14))
	await _frames(40)
	_put(player, HERE + Vector3(0, -0.5, 14.8))
	await _frames(20)
	var both: Array = get_nodes_in_group(EnemyThing.GROUP)
	_check("spread: two of a kind over each other hurt you once, not twice", both.size() == 2 and both[0].burnt + both[1].burnt == 1 and both.all(func(x) -> bool: return x.has(player.global_position)), both.map(func(x) -> int: return x.burnt))
	Volley.clear_all(tree)
	await _frames(2)
	# In slow motion it hurts as often in the game's own time; what it lies on goes, and it goes with it.
	player.respawn()
	var plate := _test_box(HERE + Vector3(20, -0.3, 0), Vector3(3, 0.4, 3))
	await _frames(2)
	await _land(_changed("shots/rot_flask", {"spreads": _changed("spreads/rot", {"hit_every": 0.2, "stays": 9.0, "damage": 1.0})}), HERE + Vector3(20, 1, 0))
	_put(player, HERE + Vector3(20, -0.1, 0))
	await _frames(12)
	s = get_nodes_in_group(EnemyThing.GROUP)[0]
	burnt = s.burnt
	Engine.time_scale = 0.25
	await _frames(48)
	Engine.time_scale = 1.0
	var slow_hits: int = s.burnt - burnt
	var on_plate: int = s.wet.size()
	plate.free()
	await _frames(3)
	_check("spread: in slow motion it hurts no oftener in the game's own time (48 slow ticks are 0.2 s: once); what lay on something that's gone is gone",
		slow_hits == 1 and on_plate > 8 and is_instance_valid(s) and s.wet.size() < on_plate and s.wet.values().all(func(one: Array) -> bool: return one[0].y < HERE.y - 0.4), [slow_hits, on_plate, s.wet.size() if is_instance_valid(s) else -1])
	Volley.clear_all(tree)
	await _frames(2)

	# Something solid: a mark, then it's out, with you on top; it stays, stops shots, and sinks back under you.
	player.respawn()
	var pillar: SolidDef = _changed("solids/pillar", {"warn_time": 0.4, "rises_in": 0.3, "stays": 1.5, "sinks_in": 0.4, "wide": 2.4, "high": 3.0, "long": 2.4})
	var spot := HERE + Vector3(-12, -0.5, 10)
	_put(player, spot)
	await _frames(3)
	var k := _fly(_changed("shots/pillar_seed", {"raises": pillar}), spot + Vector3(0.7, 0.6, 0), Vector3(0, -20, 0))
	await _until(func() -> bool: return _shots().is_empty(), 60)
	var col: Solid = get_nodes_in_group(EnemyThing.GROUP).filter(func(n) -> bool: return n is Solid)[0]
	await _frames(12)
	var marked := [col._mark.visible, col.out, player.global_position.y - spot.y < 0.1]
	var highest := 0.0
	for i in 45:
		await _frames(1)
		highest = maxf(highest, player.global_position.y - spot.y)
	var on_top := [col.out, snappedf(player.global_position.y - spot.y, 0.01), player.is_on_floor(), player.health]
	var hidden: bool = not Shot.level_on(player.get_world_3d().direct_space_state, spot + Vector3(-5, 1.5, 0), spot + Vector3(5, 1.5, 0)).is_empty()
	await _frames(110)
	_check("solid: a mark where it comes, then it's out with you on top of it, unhurt; it stops shots; it sinks back with you and is gone",
		marked[0] and marked[1] == 0.0 and marked[2] and is_equal_approx(on_top[0], 3.0) and absf(on_top[1] - 3.0) < 0.15 and on_top[2] and highest < 5.0 and hidden and not is_instance_valid(col)
		and absf(player.global_position.y - spot.y) < 0.15, [marked, on_top, highest, hidden, player.global_position - spot])
	# Out of a wall: a ledge, its top level. Out of the floor beside you: you aren't caught in it.
	_test_box(HERE + Vector3(-20, 3, -10), Vector3(1, 8, 12))
	await _frames(1)
	k = _fly(load(FILES + "shots/ledge_seed.tres"), HERE + Vector3(-15, 2, -10), Vector3(-34, 0, 0))
	await _until(func() -> bool: return _shots().is_empty(), 60)
	await _frames(60)
	var ledge: Solid = get_nodes_in_group(EnemyThing.GROUP)[0]
	_put(player, HERE + Vector3(-18.3, 2.6, -10))
	await _frames(20)
	_check("solid: out of a wall it's a ledge you stand on", ledge.global_basis.y.is_equal_approx(Vector3.RIGHT) and player.is_on_floor() and absf(player.global_position.y - HERE.y - 2.25) < 0.1, [ledge.global_basis, player.global_position - HERE])
	Volley.clear_all(tree)
	await _frames(2)
	# Under a roof it comes only as far as leaves you room; where there's none it doesn't come. Not on top of another one. It goes with what it came out of.
	var low := {}
	for roof: float in [4.0, 2.3]:
		var above := _test_box(spot + Vector3(0, roof + 0.5, 0), Vector3(8, 1, 8))
		player.respawn()
		_put(player, spot)
		await _frames(2)
		_fly(_changed("shots/pillar_seed", {"raises": pillar, "damage": 0.0}), spot + Vector3(0, 0.6, -0.9), Vector3(0, -20, 0))
		await _frames(60)
		var there: Array = get_nodes_in_group(EnemyThing.GROUP)
		low[roof] = [there.size(), snappedf(there[0].out, 0.01) if not there.is_empty() else 0.0, snappedf(player.global_position.y - spot.y, 0.1)]
		above.free()
		Volley.clear_all(tree)
		await _frames(2)
	_check("solid: under a low roof it leaves you room to stand, and with no room it doesn't come", low[4.0][0] == 1 and absf(low[4.0][1] - 2.0) < 0.05 and absf(low[4.0][2] - 2.0) < 0.15 and low[2.3][0] == 0 and absf(low[2.3][2]) < 0.15, low)
	_put(player, far)
	var bed := _test_box(spot + Vector3(0, 0.25, 0), Vector3(4, 0.5, 4))
	await _frames(2)
	for i in 2:
		_fly(_changed("shots/pillar_seed", {"raises": pillar}), spot + Vector3(0, 5, 0), Vector3(0, -30, 0))
		await _frames(60)
	var only: Array = get_nodes_in_group(EnemyThing.GROUP)
	bed.position.x += 1.0
	await _frames(2)
	var went: float = only[0].global_position.x - spot.x if not only.is_empty() else 0.0
	var stands: float = only[0].out if not only.is_empty() else 0.0
	bed.free()
	await _frames(4)
	var sinking: bool = not only.is_empty() and only[0].out < stands and only[0].out > stands * 0.5
	await _frames(26)
	bed = _test_box(spot + Vector3(0, 0.25, 0), Vector3(4, 0.5, 4))
	await _frames(2)
	_fly(_changed("shots/pillar_seed", {"raises": pillar}), spot + Vector3(0, 3, 0), Vector3(0, -30, 0))
	await _frames(20)
	bed.free()   # (it's only a mark yet: then it never comes)
	var never := true
	for i in 40:
		await _frames(1)
		never = never and get_nodes_in_group(EnemyThing.GROUP).all(func(n) -> bool: return n.out <= 0.0)
	_check("solid: what it came out of goes while it's still a mark: it never comes; while it's out: it sinks from where it is", sinking and never, [stands, sinking, never])
	# On a slope: it stands upright, down to the floor at its low end, and a roof over the slope is seen.
	var ramp := _test_box(HERE + Vector3(-12, 0, -20), Vector3(12, 1, 24))
	ramp.rotation.x = deg_to_rad(25.0)
	await _frames(2)
	var run: SolidDef = _changed("solids/run_wall", {"warn_time": 0.2, "stays": 3.0})
	var up_there := HERE + Vector3(-12, 4, -20)
	_fly(_changed("shots/wall_seed", {"raises": run, "gravity": 0.0}), up_there, Vector3(0, -30, -3))
	await _frames(50)
	var on_ramp: Solid = get_nodes_in_group(EnemyThing.GROUP)[0]
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var gaps := []
	for z: float in [-6.8, 6.8]:   # (just over the ramp at both ends, across it: the wall is in the way)
		var ground := Shot.level_on(space, on_ramp._base.origin + Vector3(2, 8, z), on_ramp._base.origin + Vector3(2, -8, z))
		var there_: Vector3 = ground["position"] + Vector3.UP * 0.1
		gaps.append(Shot.level_on(space, there_, there_ + Vector3.LEFT * 4.0).get("collider") == on_ramp)
	var upright: bool = on_ramp.global_basis.y.is_equal_approx(Vector3.UP) and is_equal_approx(on_ramp.out, 5.0)
	Volley.clear_all(tree)
	var lid := _test_box(HERE + Vector3(-12, 5, -20), Vector3(12, 0.5, 24))
	lid.rotation.x = deg_to_rad(25.0)
	await _frames(2)
	_fly(_changed("shots/wall_seed", {"raises": run, "gravity": 0.0}), up_there, Vector3(0, -30, -3))
	await _frames(50)
	var lower: Array = get_nodes_in_group(EnemyThing.GROUP)
	_check("solid: on a slope it stands upright and reaches the floor at both ends; a roof over the slope is seen", upright and gaps == [true, true] and (lower.is_empty() or lower[0].out < 2.6), [upright, gaps, lower.map(func(n) -> float: return n.out)])
	ramp.free()
	lid.free()
	Volley.clear_all(tree)
	await _frames(2)
	# A low one comes too; and a crawler that stops on the floor brings its own right out of the floor.
	_fly(_changed("shots/crawler", {"homing": 0.0, "stays": 2, "hangs_after": 0.3, "stays_for": 0.3, "raises": _changed("solids/pillar", {"warn_time": 0.1, "high": 0.4})}), spot + Vector3(0, 0.6, 0), Vector3(0, 0, -5))
	await _frames(75)
	var small: Array = get_nodes_in_group(EnemyThing.GROUP)
	_check("solid: one lower than half a metre comes too, right out of the floor its shot lay on", small.size() == 1 and absf(small[0].out - 0.4) < 0.01 and absf(small[0].global_position.y - spot.y - 0.4) < 0.02 and small[0]._held, small.map(func(n) -> Array: return [n.out, n.global_position - spot, n._held]))
	Volley.clear_all(tree)
	await _frames(2)
	_check("solid: none comes out of another one; it goes where what it came out of goes, and sinks when that's gone", only.size() == 1 and absf(went - 1.0) < 0.01 and get_nodes_in_group(EnemyThing.GROUP).is_empty(), [only.size(), went, get_nodes_in_group(EnemyThing.GROUP).size()])

	var ends := {}
	for beside: float in [0.0, 0.5, 1.0, 1.3]:
		_put(player, spot + Vector3(beside, 0, 0))
		await _frames(2)
		k = _fly(_changed("shots/pillar_seed", {"raises": pillar, "damage": 0.0}), spot + Vector3(0, 0.6, -0.9), Vector3(0, -20, 0))
		await _frames(70)
		var p: Vector3 = player.global_position - spot
		var inside := absf(p.x) < 1.2 and p.z > -2.1 and p.z < 0.3 and p.y < 2.8 and p.y > -0.2
		var under := p.y < -0.2
		ends[beside] = [inside, under, p]
		Volley.clear_all(tree)
		await _frames(2)
	_check("solid: wherever you stand as it comes up, you're on it or beside it, never in it or under the floor", ends.values().all(func(e: Array) -> bool: return not e[0] and not e[1]), ends)
	await _over()
