extends "res://tests/helpers/comic_suite.gd"
## Crybaby: cries the floor wet ahead of you, flaps off to a dry place, comes down like a stone when you hit it in the air.

const IT := "res://scenes/enemies/crybaby.tscn"


func sections() -> Array:
	return [
		section("crybaby", "Crybaby's tears land ahead of you and burn on the floor; one sent back stops it", func() -> void: await _cries(_p())).on_main(),
		section("crybabyfly", "Crybaby flaps off to a dry place, and what brings it down", func() -> void: await _flies(_p())).on_main(),
		section("crybabyfriend", "A friend's Crybaby flies, drops and changes hands in the air as it does there", func() -> void: await _with_a_friend(_p())).on_main(),
		section("crybabydead", "Crybaby comes at you by itself, breaks, and its pieces stay", func() -> void: await _dies(_p())).on_main(),
	]


func _pools() -> Array:
	return tree.get_nodes_in_group("enemy_things").filter(func(n: Node) -> bool: return n is Spread and not n.is_queued_for_deletion())


func _tears_of(f) -> Array:
	return tree.get_nodes_in_group("shots").filter(func(n: Node) -> bool: return n.shooter == f and not n.is_parried and not n.is_queued_for_deletion())


# It bawls once while you go past at your own speed, turning off every `turn` seconds (0: straight on). [what you lost, the pools it made, how many of those came down ahead of you]
func _past_it(player, turn: float) -> Array:
	await _start(player, HERE + Vector3(-24, 0, 0))
	var f = await _meet(player, IT, 16.0)
	f.place_at(HERE + Vector3(0, 0, -16))
	await _frames(5)
	player.health = player.max_health
	var did := _does(f, &"bawl")
	var ahead := [0, 0]
	var seen := {}
	var lost := 0.0
	for i in 200:
		var way := Vector3.RIGHT
		if turn > 0.0:
			var leg := int(i / 60.0 / turn)
			way = Vector3.RIGHT.rotated(Vector3.UP, [0.0, 1.9, 0.2, -1.8][leg % 4])
		await _run(player, way, 1.0 / 60.0)
		for p in _pools():
			if not seen.has(p) and p.def.reach < 4.0:
				seen[p] = true
				ahead[0] += 1
				ahead[1] += 1 if (p.global_position - player.global_position).dot(way) > -1.5 and p.global_position.distance_to(player.global_position) < 9.0 else 0
		lost += player.max_health - player.health
		player.health = player.max_health
	var out := [did, snappedf(lost, 0.1), ahead[0], ahead[1]]
	f.queue_free()
	await _over(player)
	return out


func _cries(player) -> void:
	var on := await _past_it(player, 0.0)
	_check("crybaby: running straight on, its tears come down where you get to: they hit you and burn you", on[0] and on[1] > 20.0 and on[2] >= 5 and on[3] >= on[2] * 0.7, on)
	var off := await _past_it(player, 0.55)
	_check("crybaby: turning off, most of it misses you", off[0] and off[2] >= 8 and off[1] < on[1] * 0.5, [off, on])

	# What is on the floor: burns you standing in it, not while you're over it; and dries.
	await _start(player)
	var f = await _meet(player, IT, 14.0, false, {"max_health": 5000.0})
	player.invulnerable = true
	var was: Vector3 = f.global_position
	_does(f, &"bawl")
	await _until(func() -> bool: return f.move == null, 400)
	await _frames(50)
	var own: Array = _pools().filter(func(p: Spread) -> bool: return p.def.reach > 4.0)
	var wide := 0.0
	if not own.is_empty():
		for one: Array in own[0].wet.values():
			wide = maxf(wide, one[0].distance_to(own[0].global_position))
	_check("crybaby: it ends up in a pool of its own", own.size() == 1 and wide > 3.0 and own[0].global_position.distance_to(was) < 2.5, [own.size(), wide, own[0].global_position - was if own.size() > 0 else null])
	player.invulnerable = false
	var pool: Spread = _pools().filter(func(p: Spread) -> bool: return p.def.reach < 4.0).back()
	player.health = player.max_health
	for i in 60:
		_put(player, pool.global_position + Vector3.UP * 0.02)
		await physics_frame
	var stood: float = player.max_health - player.health
	player.health = player.max_health
	for i in 60:
		_put(player, pool.global_position + Vector3.UP * 1.2)
		await physics_frame
	var over: float = player.max_health - player.health
	_check("crybaby: a pool burns you while you stand in it, not while you're over it", stood >= 5.0 and stood < 20.0 and over == 0.0, [stood, over])
	_check("crybaby: a pool has its own drawn look", pool.find_children("*", "MultiMeshInstance3D", true, false)[0].material_override == pool.def.material and pool.def.material != null)
	player.invulnerable = true
	_put(player, HERE)
	var dry: bool = await _until(func() -> bool: return _pools().is_empty(), 900)
	_check("crybaby: they dry up", dry, _pools().size())

	# A tear sent back: into its face, and it stops crying.
	player.invulnerable = false
	player.health = player.max_health
	var hp: float = f.health.health
	_does(f, &"bawl")
	var back := [false, -1]
	for i in 260:
		player.sword.force_guard = _tears_of(f).any(func(s) -> bool: return s.global_position.distance_to(player.global_position + Vector3.UP) < 4.5)
		await physics_frame
		if f.health.health < hp:
			back[0] = true
			back[1] = i
			break
	player.sword.force_guard = false
	await _frames(3)
	var over_it: bool = f.is_down()
	_check("crybaby: parried, a tear goes back into its face and its crying is over", back[0] and f.move == null and hp - f.health.health >= 4.0, [back, f.move.id if f.move != null else &"", hp - f.health.health])
	_check("crybaby: sent back just in time it throws it on its back", over_it)
	f.queue_free()
	await _over(player)


# It flies off now: true once it's up. `into`: seconds into its flight it waits.
func _up_in_the_air(f, into := 1.0) -> bool:
	await _until(func() -> bool: return f.mover.settled(f) and f.move == null and not f.is_down(), 400)
	_does(f, &"flutter")
	var up: bool = await _until(func() -> bool: return f.mover.now == CrybabyMover.Way.FLIES, 120)
	await _frames(int(into * 60.0))
	return up and f.mover.now == CrybabyMover.Way.FLIES


func _flies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var f = await _meet(player, IT, 14.0, false, {"max_health": 5000.0})
	# Its place cried wet, it goes to a dry one by itself.
	f.blocked.erase(&"flutter")
	_does(f, &"bawl")
	var from: Vector3 = f.global_position
	var up: bool = await _until(func() -> bool: return f.mover.now == CrybabyMover.Way.FLIES, 420)
	f.blocked[&"flutter"] = true
	var t := 0
	var high := 0.0
	var at: Vector3 = f.mover.place
	while f.mover.now == CrybabyMover.Way.FLIES and t < 400:
		await physics_frame
		t += 1
		high = maxf(high, f.global_position.y - from.y)
	await _frames(20)
	var went: float = Vector2(f.global_position.x - from.x, f.global_position.z - from.z).length()
	var wet: bool = _pools().any(func(p: Spread) -> bool: return p.has(f.global_position))
	_check_all("crybaby: its place wet, it flaps off to a dry one", {"it flew": up, "2 to 3.2 seconds": t > 120 and t < 192, "20 to 30 m": went > 19.0 and went < 31.0, "5 to 7 m up": high > 5.0 and high < 7.0, "dry": not wet, "where it wanted": f.global_position.distance_to(at) < 1.0, "it sits": f.is_on_floor() and not f.is_down()},
		{"seconds": t / 60.0, "metres": went, "high": high, "off": f.global_position - at})

	# On the floor it's stone. In the air a cut brings it down.
	var hp: float = f.health.health
	_combat().strike(f, &"sword", 10.0, _combat().center(f))
	var on_floor: float = hp - f.health.health
	_check("crybaby: a cut on the floor only scratches it", on_floor > 0.5 and on_floor < 5.0 and not f.is_down(), on_floor)
	await _hitstop_over()
	up = await _up_in_the_air(f)
	var h: float = f.global_position.y - HERE.y
	player.global_position = f.global_position + Vector3(0, 0.6, 2.6)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	player.sword.slash()
	await _until(func() -> bool: return f.is_down(), 40)
	await _hitstop_over()
	var fell := 0
	h = minf(h, f.global_position.y - HERE.y)
	while not f.is_on_floor() and fell < 120:
		await physics_frame
		fell += 1
	await _frames(30)
	var rig = f.get_node("Body/Rig")
	var flat: float = rig.belly.global_basis.z.normalized().y   # (sitting its back is level; lying on it, straight down)
	hp = f.health.health
	_combat().strike(f, &"sword", 10.0, _combat().center(f))
	var lying: float = hp - f.health.health
	await _hitstop_over()
	_check_all("crybaby: cut in the air it drops like a stone and lies on its back", {"it was up": up and h > 3.0, "like a stone": fell < 45, "down": f.is_down(), "on its back": absf(flat) > 0.8, "open": lying > on_floor * 4.0}, {"from": h, "ticks": fell, "back": flat, "lost there": lying, "lost sitting": on_floor})
	var lies := 30
	while f.is_down() and lies < 500:
		await physics_frame
		lies += 1
	_check("crybaby: it lies there about 3.5 seconds, then sits again", lies > 190 and lies < 230 and f.mover.now == CrybabyMover.Way.SITS, lies / 60.0)

	# One pistol shot doesn't, two do; a fist does; left alone it lands.
	var by := {}
	for how: String in ["one shot", "two shots", "a punch", "an explosion", "nothing"]:
		up = await _up_in_the_air(f, 0.8)
		if how == "nothing":
			await _until(func() -> bool: return f.mover.now != CrybabyMover.Way.FLIES, 200)
			by[how] = [up, f.is_down()]
			continue
		for i in 2 if how == "two shots" else 1:
			_combat().now.source = &"explosive" if how == "an explosion" else &""
			_combat().strike(f, &"punch" if how == "a punch" else &"shot", 10.0, _combat().center(f))
			_combat().now.source = &""
			await _frames(3)
		await _hitstop_over()
		by[how] = [up, f.is_down()]
		if f.is_down():
			await _until(func() -> bool: return not f.is_down(), 400)
	_check("crybaby: two pistol shots, a punch and an explosion bring it down too; one shot doesn't, and by itself it never falls", by == {"one shot": [true, false], "two shots": [true, true], "a punch": [true, true], "an explosion": [true, true], "nothing": [true, false]}, by)

	# You're far off while it cries: it stops, and flies all the way to you without wiping its nose first.
	f.place_at(HERE + Vector3(-22, 0, 0))
	_put(player, HERE + Vector3(-8, 0, 0))
	await _frames(60)
	f.blocked.erase(&"flutter")
	_does(f, &"bawl")
	await _frames(70)
	var cried: bool = f.move != null and f.move.id == &"bawl"
	_put(player, HERE + Vector3(24, 0, 0))
	await _frames(3)
	var stopped: bool = f.move == null
	var ticks := 0
	while f.mover.now != CrybabyMover.Way.FLIES and ticks < 200:
		await physics_frame
		ticks += 1
	f.blocked[&"flutter"] = true
	await _until(func() -> bool: return f.mover.now == CrybabyMover.Way.SITS, 300)
	var gap: float = f.global_position.distance_to(player.global_position)
	_check_all("crybaby: you far off, it stops crying and comes after you at once", {"it cried": cried, "it stopped": stopped, "off within 0.7 s": ticks < 42, "it got to you": gap > 6.0 and gap < 24.0}, {"seconds": ticks / 60.0, "metres from you": gap})

	# Its crying cut short, by you far off or by something that knocks it over: not another tear.
	var tears := {}
	for how: String in ["you far off", "knocked over"]:
		f.place_at(HERE + Vector3(-22, 0, 0))
		_put(player, HERE + Vector3(-8, 0, 0))
		await _frames(5)
		_does(f, &"bawl")
		var before := await _sheds(f, 70)
		if how == "you far off":
			_put(player, HERE + Vector3(24, 0, 0))
		else:
			f.knock_down(1.0)
		await _frames(2)
		tears[how] = [before >= 2, f.move == null, await _sheds(f, 90)]
		await _until(func() -> bool: return not f.is_down(), 100)
	_check("crybaby: its crying cut short, not another tear runs out of its eyes", tears.values().all(func(t: Array) -> bool: return t == [true, true, 0]), tears)

	# In a small room it stays in it, and a room with nowhere to go keeps it where it is.
	for wide: float in [22.0, 7.0]:
		var walls: Array = []
		for w: Array in [[Vector3(wide, 0, 0), Vector3(1, 14, wide * 2.0)], [Vector3(-wide, 0, 0), Vector3(1, 14, wide * 2.0)], [Vector3(0, 0, wide), Vector3(wide * 2.0, 14, 1)], [Vector3(0, 0, -wide), Vector3(wide * 2.0, 14, 1)], [Vector3(0, 11.0, 0), Vector3(wide * 2.0, 1, wide * 2.0)]]:
			walls.append(_test_box(HERE + w[0] + Vector3(0, 7.0 if w[0].y == 0.0 else 0.0, 0), w[1]))
		f.place_at(HERE + Vector3(2, 0, 2))
		_put(player, HERE + Vector3(-4, 0, -4))
		var flights := [0, 0.0]
		f.took_off.connect(func() -> void: flights[0] += 1)
		f.blocked.clear()
		for i in 900:
			await physics_frame
			flights[1] = maxf(flights[1], maxf(absf(f.global_position.x - HERE.x), absf(f.global_position.z - HERE.z)))
		for m in f.moves:
			f.blocked[m.id] = true
		_check("crybaby: in a room %d m wide it stays inside, on the floor" % int(wide * 2.0), flights[1] < wide - 0.4 and f.global_position.y - HERE.y > -0.2 and f.global_position.y - HERE.y < 8.0 and (flights[0] >= 1 or wide < 10.0), flights)
		if wide < 10.0:
			await _until(func() -> bool: return f.mover.settled(f) and f.move == null, 300)
			var wipes := _does(f, &"flutter")
			await _until(func() -> bool: return f.move == null, 120)
			await _frames(25)
			_check("crybaby: with nowhere to fly to, it wipes its nose and sits there as before", wipes and f.mover._tried and f.mover.now == CrybabyMover.Way.SITS and rig.fly == 0.0 and rig._is["fly"] < 0.1, [wipes, f.mover._tried, rig.fly, rig._is["fly"]])
		for w in walls:
			w.queue_free()
		await _until(func() -> bool: return f.mover.settled(f) and f.move == null, 300)
	f.queue_free()
	player.invulnerable = false
	await _over(player)


# How many new tears it sheds in this many ticks.
func _sheds(f, ticks: int) -> int:
	var seen := {}
	for t in _tears_of(f):
		seen[t.get_instance_id()] = true
	var before := seen.size()
	for i in ticks:
		await physics_frame
		for t in _tears_of(f):
			seen[t.get_instance_id()] = true
	return seen.size() - before


const APART := Vector3(40, 0, 0)   # a friend's copy is this far beside the real one
const LATE := 6                    # ...and drawn this many ticks after it

# From now on `to` is what a friend's game shows of `from`, `by` beside it. What comes back, called every tick, is the line between the two: what its mover tells is
# there at once, how it is comes later. `hits`: what you do to `to`.
func _line(from, to, by: Vector3, player, hits: Array) -> Callable:
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	var NW: GDScript = load("res://scripts/net/net_waves.gd")
	var e = NW.Foe.new()
	e.f = from
	e.names = NetWatch.names_of(from)
	from._anim.animation_finished.connect(func(id: StringName) -> void: e.ended = id)
	var frames: Array = []
	strings.put_on(to, func() -> Array: return frames[0] if not frames.is_empty() else [], func() -> Node3D: return player, func(h, r) -> void: hits.append([h, r]))
	return func() -> void:
		var out := StreamPeerBuffer.new()
		NW._write(out, e)
		out.seek(2)
		var one: Array = NW._row_in(out, 0.0)
		one[NetWatch.AT] = from.global_position + by   # (this floor is too high up for the line's own numbers)
		frames.append(one)
		if frames.size() > LATE:
			frames.pop_front()
		to.mover.shows((bytes_to_var(var_to_bytes(from.mover.tells())) as Array).map(func(v: Variant) -> Variant: return (v as Transform3D).translated(by) if v is Transform3D else v))


# Was this sound played there?
func _heard_at(sound: SoundDef, at: Vector3) -> bool:
	var sfx = root.get_node("Sfx")
	var stream = sfx._def_streams.get(sound.get_instance_id())
	return stream != null and sfx._pool3d.any(func(p) -> bool: return p.stream == stream and p.global_position.distance_to(at) < 6.0)


func _with_a_friend(player) -> void:
	await _start(player)
	player.invulnerable = true
	var there = await _meet(player, IT, 14.0, false, {"max_health": 5000.0})
	var here = await _meet(player, IT, 14.0, false, {"max_health": 5000.0})
	there.place_at(HERE + Vector3(-20, 0, -14))
	here.place_at(there.global_position + APART)
	var landings: Array = []   # [how high over the floor, whether it lay there open]
	here.landed.connect(func() -> void: landings.append([snappedf(here.global_position.y - HERE.y, 0.01), here.is_down()]))
	var hits: Array = []
	var line := [_line(there, here, APART, player, hits)]
	var ticks := func(n: int) -> void:
		for i in n:
			line[0].call()
			await physics_frame
	await ticks.call(10)

	# In the middle of its flight it turns to you: from here on this game runs it, theirs shows it.
	var did := _does(there, &"flutter")
	await _until(func() -> bool:
		line[0].call()
		return there.mover.now == CrybabyMover.Way.FLIES, 120)
	await ticks.call(70)
	var up: bool = did and there.mover.now == CrybabyMover.Way.FLIES and here.global_position.y > HERE.y + 3.0
	var beats := _heard_at(here.mover.flap_sound, here.global_position)
	var to: Vector3 = there.mover.place + APART
	here.strings.take_off()
	line[0] = _line(here, there, -APART, player, hits)
	var t := 0
	var step := 0.0
	while here.mover.now == CrybabyMover.Way.FLIES and t < 240:
		var was: Vector3 = here.global_position
		await ticks.call(1)
		step = maxf(step, was.distance_to(here.global_position))
		t += 1
	await ticks.call(20)
	_check_all("crybaby with a friend: it turns to you in the middle of its flight, and flies on to where it was going", {"it was up": up, "you heard its wings before": beats, "without a jerk": step < 0.45,
		"in the time it had left": t > 50 and t < 120, "to the same place": here.global_position.distance_to(to) < 1.5 and here.is_on_floor(), "it sat down once": landings.size() == 1 and landings[0][0] < 0.3 and not landings[0][1]},
		{"ticks": t, "furthest in one": step, "off": here.global_position - to, "landings": landings})
	# And back to them: it sits where it is.
	var sat: Vector3 = there.global_position
	there.strings.take_off()
	line[0] = _line(there, here, APART, player, hits)
	await ticks.call(40)
	_check("crybaby with a friend: back to who had it first, it stays where it sits", there.mover.now == CrybabyMover.Way.SITS and there.global_position.distance_to(sat) < 0.5 and there.global_position.distance_to(to - APART) < 1.5, [there.mover.now, there.global_position - sat])

	# You punch a friend's down: it's their game that drops it. Here it comes down as there, onto the floor, and cracks it.
	var fx = root.get_node("Fx")
	fx.clear()
	await ticks.call(60)
	landings.clear()
	hits.clear()
	did = _does(there, &"flutter")
	await _until(func() -> bool:
		line[0].call()
		return there.mover.now == CrybabyMover.Way.FLIES, 120)
	await ticks.call(60)
	up = did and here.global_position.y > HERE.y + 3.0
	_combat().strike(here, &"punch", 10.0, _combat().center(here))
	await _hitstop_over()
	var alone: bool = here.is_down()
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	if hits.size() == 1:
		strings.lands(there, strings.unpack(there, bytes_to_var(var_to_bytes(strings.pack(here, hits[0][0]))), player), hits[0][1].damage, false)
	await ticks.call(60)
	var cracks: Array = fx.blasts.broken_floors.filter(func(b) -> bool: return is_instance_valid(b) and b.global_position.distance_to(here.global_position) < 2.0)
	_check_all("crybaby with a friend: you punch theirs down, and it drops and cracks the floor on your screen too", {"it was up": up, "their game drops it": not alone and there.is_down() and there.is_on_floor(), "it lies here too": here.is_down() and here.global_position.y < HERE.y + 0.3,
		"it hit the floor once, hard": landings.size() == 1 and landings[0][0] < 0.3 and landings[0][1], "you heard it": _heard_at(here.mover.crash_sound, here.global_position), "the floor is cracked": cracks.size() == 1}, {"hits": hits.size(), "landings": landings, "cracks": cracks.size()})
	here.queue_free()
	there.queue_free()

	# You start the mode again by yourself while one you run is halfway through its flight: it comes in where it was, hears what it said last, and flies on from there.
	var from := HERE + Vector3(-12, 0, -16)
	var place := from + Vector3(24, 0, 0)
	var f = _spawn_fighter(from, {}, IT)
	for m in f.moves:
		f.blocked[m.id] = true
	f.brain_on = true
	f.place_at(from.lerp(place, 0.5) + Vector3.UP * f.mover.high)
	var said := [CrybabyMover.Way.FLIES, Transform3D(Basis.IDENTITY, from), Transform3D(Basis.IDENTITY, place), 2.5, 1.0]
	f.mover.shows(said)
	var says_so: bool = f.mover.tells() == said
	f.notice()
	t = 0
	var back := 0.0
	var pose := 0.0
	while f.mover.now == CrybabyMover.Way.FLIES and t < 240:
		var was: Vector3 = f.global_position
		await physics_frame
		t += 1
		back = maxf(back, was.x - f.global_position.x)
		pose = f.get_node("Body/Rig").fly if t == 20 else pose
	_check_all("crybaby: you start again while yours is in the air, and it flies on from where it was", {"it says what it was told": says_so, "never back": back < 0.1, "in the time it had left": t > 60 and t < 90, "to the same place": f.global_position.distance_to(place) < 1.5 and f.is_on_floor() and not f.is_down(), "in its flying pose": pose == 1.0},
		{"ticks": t, "furthest back in one": back, "off": f.global_position - place, "pose": pose})
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	var f = await _meet(player, IT, 18.0, true)
	var got := await _comes_and_hits(player, f)
	_check("crybaby: it cries at you by itself and hits you", got[0] >= 3.0, got)
	# Its health gone, it cracks and loses a finger and a wing, and flies on.
	player.invulnerable = true
	var rig = f.get_node("Body/Rig")
	for left: float in [0.65, 0.35]:
		f.health.health = f.health.max_health * left + 0.5
		_combat().strike(f, &"sword", 1.0, _combat().center(f))
		await _frames(3)
	var open: float = rig.belly.get_instance_shader_parameter(&"cuts")
	_check("crybaby: with its health its cracks open and a finger and a wing come off", rig.finger_off and rig.wing_off and not rig.get_node("HandR/Finger").visible and open > 0.3, [rig.finger_off, rig.wing_off, open])
	for m in f.moves:
		f.blocked[m.id] = true
	_check("crybaby: with one wing it still gets up", await _up_in_the_air(f, 0.5))
	f.queue_free()
	Volley.clear_all(tree)
	var how := {}
	var b = null
	for kind: StringName in [&"shot", &"punch", &"explosion", &"sword"]:
		f = await _meet(player, IT, 9.0)
		await _frames(20)
		b = await _body_of(player, f, kind)
		var many: int = b.pieces.size() if b != null else 0
		await _frames(100)
		var stays: bool = is_instance_valid(b) and not b.is_queued_for_deletion()
		how[kind] = [many >= 12, stays, stays and b.pieces.all(func(p) -> bool: return p.on == null)]
		if kind != &"sword" and stays:
			b.queue_free()
	_check("crybaby: a shot, a punch, an explosion and a cut kill it; it breaks into its pieces, and they stay", how.size() == 4 and how.values().all(func(h: Array) -> bool: return h == [true, true, true]), how)
	var low: float = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y).max() if is_instance_valid(b) else 99.0
	var bits: int = await _shot_to_bits(player, b, 24) if is_instance_valid(b) else 0
	_check("crybaby: they lie on the floor, and burst in the end", low < 2.0 and bits >= 3 and bits <= 16, [low, bits])
	# Killed in the air it comes down too.
	f = await _meet(player, IT, 12.0)
	var up := await _up_in_the_air(f, 1.0)
	b = await _body_of(player, f)
	await _frames(120)
	low = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y).max() if is_instance_valid(b) else 99.0
	_check("crybaby: killed in the air its pieces come down", up and low < 2.0, [up, low])
	if is_instance_valid(b):
		b.queue_free()
	await _until(func() -> bool: return _pools().is_empty(), 900)
	await _frames(10)
	var rest := root.find_children("*Crybaby*", "", true, false).size() + _pools().size() + _tears_of(null).size()
	_check("crybaby: nothing of it is left", rest == 0, rest)
	player.invulnerable = false
	await _over(player)
