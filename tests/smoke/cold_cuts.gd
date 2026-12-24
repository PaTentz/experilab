extends "res://tests/helpers/comic_suite.gd"
## Cold Cuts: slices that hang ahead of you, hurt only while they are big; one white blow, a row of them with a mouth at the end; parried, all of it is stuck here.

const IT := "res://scenes/enemies/cold_cuts.tscn"


func sections() -> Array:
	return [
		section("cold_cuts", "Cold Cuts hangs in the way you go, opens somewhere else ahead of you, never in a wall", func() -> void: await _ahead_of_you(_p())).on_main(),
		section("cold_cutsslices", "Cold Cuts: only its big slices can be hurt, by a blade and by a shot", func() -> void: await _only_big_ones(_p())).on_main(),
		section("cold_cutsarm", "Cold Cuts' arm, your dash, your parry, all of it stuck", func() -> void: await _reaches(_p())).on_main(),
		section("cold_cutswall", "Cold Cuts and walls: it doesn't bite through one, and stays beside you when you face one; how it comes in, and a friend's", func() -> void: await _at_walls(_p())).on_main(),
		section("cold_cutsdead", "Cold Cuts dead: all its slices fall down in a heap, whatever killed it", func() -> void: await _dead(_p())).on_main(),
	]


# How many of its slices are big enough to be hurt now.
func _big(rig) -> int:
	return rig._all.filter(func(s) -> bool: return s.hit_on).size()


# You run `way` for `seconds` by holding the key, RUN metres a second (a speed that is only set is slowed down by the floor each tick).
# `each` is called every tick. Back: how fast you went at the end.
func _go(player, way: Vector3, seconds: float, each := Callable()) -> float:
	var yours: float = player.run_speed
	player.run_speed = RUN
	player.rotation.y = atan2(-way.x, -way.z)
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		if each.is_valid():
			each.call(i)
		await physics_frame
	Input.action_release("move_forward")
	player.run_speed = yours
	return Vector2(player.velocity.x, player.velocity.z).length()


# Your real dash, to your right, as you run.
func _dash_right() -> void:
	Input.action_press("move_right")
	Input.action_press("dash")
	await _frames(4)
	Input.action_release("dash")
	Input.action_release("move_right")


func _ahead_of_you(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 90))
	player.invulnerable = true
	var way := Vector3.FORWARD
	var f = await _meet(player, IT, 10.0)
	var rig = f.get_node("Body/Rig")
	var at: Array[Vector3] = []
	var big: Array[int] = []
	var fast := await _go(player, way, 5.0, func(i: int) -> void:
		if i > 60:
			at.append(_seen(player, f, way))
			big.append(_big(rig)))
	var good := at.filter(func(p: Vector3) -> bool: return p.z > 3.5 and p.z < 11.0 and absf(p.x) < 5.0).size() / float(at.size())
	var many := big.filter(func(n: int) -> bool: return n >= 4).size() / float(big.size())
	_check("cold cuts: running, it's in the way ahead of you", fast > 14.0 and good > 0.93, [snappedf(fast, 0.1), snappedf(good, 0.01), at.back()])
	_check("cold cuts: most of the time four or more of its seven slices are big", many > 0.75, snappedf(many, 0.01))

	# It shuts, all of it, and opens again ahead of you, though you turned round: never behind you.
	_put(player, HERE)
	await _go(player, way, 1.5)
	way = Vector3.BACK
	var least := [99, 0.0]
	var back := [-1.0]
	await _go(player, way, 3.0, func(i: int) -> void:
		least[0] = mini(least[0], rig._middle.filter(func(s) -> bool: return s.node.visible).size())
		if back[0] < 0.0 and _seen(player, f, way).z > 3.0:
			back[0] = i / 60.0)
	_check("cold cuts: you turn round: all of it vanishes, and it's ahead of you again", least[0] == 0 and back[0] > 0.2 and back[0] < 2.0, [least[0], back[0]])

	# A wall across your way, another beside you: it's never in one, wherever it opens.
	_put(player, HERE)
	var walls := [_test_box(HERE + Vector3(0, 4, -40), Vector3(60, 8, 2)), _test_box(HERE + Vector3(7, 4, -10), Vector3(2, 8, 58))]
	f.place_at(player.global_position + Vector3(0, 0, -7))
	way = Vector3.FORWARD
	var nearest := [99.0]
	var look := func(_i: int) -> void:
		var p: Vector3 = f.global_position - HERE
		if absf(p.x) < 30.0:
			nearest[0] = minf(nearest[0], absf(p.z + 40.0) - 1.0)
		if absf(p.z + 10.0) < 29.0:
			nearest[0] = minf(nearest[0], absf(p.x - 7.0) - 1.0)
	await _go(player, way, 3.0, look)
	var there: bool = player.global_position.z < HERE.z - 36.0 and nearest[0] > 0.55   # (you push it before you into the wall for a moment: beside it, never in it)
	nearest[0] = 99.0
	_put(player, HERE + Vector3(0, 0, -31))
	var opened: Array[bool] = []
	for from: Vector3 in [Vector3(-7, 0, 2), Vector3(-5, 0, 6), Vector3(3, 0, 9)]:
		f.place_at(player.global_position + from)
		f.mover.leave(f)
		await _until(func() -> bool: return not f.mover.is_away(), 60)
		for k in 40:
			look.call(k)
			await physics_frame
		opened.append(_seen(player, f, way).z > 2.0)
	_check("cold cuts: walls before you and beside you: each time it opens ahead of you, and never within a metre of one", there and nearest[0] > 1.0 and not opened.has(false), [there, snappedf(nearest[0], 0.01), opened])
	await _frames(30)
	_check("cold cuts: at the wall it's still where you can see it, on the floor's height", f.sees(player) and absf(f.global_position.y - HERE.y) < 1.5, f.global_position)
	for w in walls:
		w.queue_free()

	# Up in the air: it comes up with you.
	_put(player, HERE)
	await _go(player, way, 2.0, func(_i: int) -> void:
		player.global_position.y = HERE.y + 9.0
		player.velocity.y = 0.0)
	_check("cold cuts: you're up in the air: it comes up with you", f.global_position.y > HERE.y + 5.0, f.global_position.y - HERE.y)
	f.queue_free()
	player.invulnerable = false
	await _over(player)


# Its slices held as they are: all gone but the one at your eyes, `big` of it there.
func _one_slice(player, f, big: float):
	var rig = f.get_node("Body/Rig")
	rig.set_physics_process(false)
	for s in rig._all:
		s.big = 0.0
		rig._put(s)
	var one = rig._middle[2]
	one.big = big
	one.size = one.full
	one.at = player.global_position + Vector3.UP * 1.4 - player.global_basis.z * 1.8
	one.hangs = Basis.IDENTITY
	rig._put(one)
	return one


func _only_big_ones(player) -> void:
	await _start(player)
	player.invulnerable = true
	var f = await _meet(player, IT, 1.8, false, {"max_health": 5000.0})
	f.mover.leaves_min = 60.0
	f.mover.leaves_max = 60.0
	f.mover._leaves_in = 60.0
	f.brain_on = false
	var lost := {}
	for big: float in [0.45, 1.0]:
		await _frames(3)
		f.global_position = player.global_position - player.global_basis.z * 1.8
		var one = _one_slice(player, f, big)
		await _frames(3)
		var hp: float = f.health.health
		player.sword.slash()
		await _until(func() -> bool: return not player.sword.swinging(), 90)
		await _hitstop_over()
		await _frames(20)
		lost["cut %s" % big] = hp - f.health.health
		f.global_position = player.global_position - player.global_basis.z * 1.8
		_one_slice(player, f, big)
		await _frames(3)
		hp = f.health.health
		_fire_bullet(player, one.at + Vector3(0.25, 0.1, 8.0), Vector3.FORWARD, 10.0)
		await _frames(12)
		lost["shot %s" % big] = hp - f.health.health
	_check("cold cuts: a slice that is still small can't be hurt, not cut and not shot", is_zero_approx(lost["cut 0.45"]) and is_zero_approx(lost["shot 0.45"]), lost)
	_check("cold cuts: a big one can, by both", lost["cut 1.0"] > 3.0 and lost["shot 1.0"] > 3.0, lost)
	f.queue_free()

	# As it really hangs there, you at it with your sword: nearly every cut lands.
	f = await _meet(player, IT, 3.0, false, {"max_health": 5000.0})
	f.mover.leaves_min = 60.0
	f.mover.leaves_max = 60.0
	f.mover._leaves_in = 60.0
	await _frames(40)
	var landed := 0
	for i in 12:
		player.global_position = f.global_position + Vector3(0, HERE.y - f.global_position.y, 1.9)
		player.velocity = Vector3.ZERO
		_aim_at(player, f.global_position + Vector3.UP * 1.7)
		var hp: float = f.health.health
		player.sword.slash()
		await _until(func() -> bool: return not player.sword.swinging(), 90)
		await _hitstop_over()
		await _frames(6)
		landed += int(f.health.health < hp)
	_check("cold cuts: right at it, you hardly ever cut through nothing", landed >= 10, landed)
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _reaches(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 90))
	var way := Vector3.FORWARD
	var f = await _meet(player, IT, 8.0, false, {"max_health": 5000.0})
	f.mover.leaves_min = 60.0
	f.mover.leaves_max = 60.0
	f.mover._leaves_in = 60.0
	var rig = f.get_node("Body/Rig")
	# Running on, the mouth shuts on you.
	await _go(player, way, 1.2)
	player.health = player.max_health
	var did := _does(f, &"arm")
	var opened: Array[float] = [9.0, 9.0, 9.0, 9.0, 9.0]
	var hit_at := [-1.0]
	var far := [0.0]
	var fast := await _go(player, way, 1.0, func(i: int) -> void:
		for k in 5:
			if (rig._arms[k] if k < 4 else rig._jaws[0]).big > 0.6:
				opened[k] = minf(opened[k], i / 60.0)
		if rig._out > 0.0 and i > 3:
			far[0] = maxf(far[0], Vector2(rig._tip.x - f.global_position.x, rig._tip.z - f.global_position.z).length())
		if hit_at[0] < 0.0 and player.health < player.max_health:
			hit_at[0] = i / 60.0)
	_check("cold cuts: running at full speed, its mouth shuts on you half a second after the row starts", did and fast > 14.0 and hit_at[0] > 0.42 and hit_at[0] < 0.68 and player.health < player.max_health - 10.0, [did, snappedf(fast, 0.1), hit_at[0], player.max_health - player.health])
	_check("cold cuts: its slices open one after another, the mouth last, from metres away", opened[0] < opened[1] and opened[1] < opened[2] and opened[2] < opened[3] and opened[3] < opened[4] and opened[4] < 0.45 and far[0] > 5.0, [opened, far[0]])

	# A dash aside as it shuts: it bites the air.
	await _go(player, way, 1.2)
	await _hitstop_over()
	player.health = player.max_health
	_does(f, &"arm")
	var blow := [0, 0.0]
	await _go(player, way, 1.0, func(i: int) -> void:
		if blow[0] == 0 and f.move != null and f.time_to_blow() < 0.16:   # (you see it shut, and dash)
			blow[0] = i
			_dash_right()
		blow[1] = maxf(blow[1], absf(player.velocity.x)))
	var bit: bool = blow[0] > 10 and blow[1] > 30.0
	_check("cold cuts: a dash aside as it shuts, and it bites the air", bit and player.health >= player.max_health, [bit, blow, player.max_health - player.health])

	# Guarded in time: nothing lost, and the arm can't get out: every slice of it is here, big.
	await _go(player, way, 1.2)
	await _hitstop_over()
	player.health = player.max_health
	_does(f, &"arm")
	await _go(player, way, 0.75, func(i: int) -> void: player.sword.force_guard = i >= 24)
	player.sword.force_guard = false
	var down: bool = f.is_down()
	await _hitstop_over()
	await _frames(30)
	var stuck: int = _big(rig)
	var stood: Vector3 = rig._jaws[0].at
	var hp: float = f.health.health
	_combat().strike(f, &"sword", 10.0, rig._jaws[0].node.global_position)
	var more: float = hp - f.health.health
	await _frames(70)
	_check_all("cold cuts: you parry it", {"nothing lost": player.health >= player.max_health, "it's stuck": down and f.is_down(), "all fifteen are here": stuck == 15 and _big(rig) == 15, "they stay where they are": stood.distance_to(rig._jaws[0].at) < 0.6, "it takes more there": more > 15.0},
		{"lost": player.max_health - player.health, "big": [stuck, _big(rig)], "took": more})
	await _until(func() -> bool: return not f.is_down(), 200)
	await _frames(80)
	_check("cold cuts: free again, its arm is gone, and it went", not rig._jaws[0].node.visible and not rig._arms[3].node.visible and _big(rig) >= 3 and f.move == null, [_big(rig), f.move])
	f.queue_free()

	# By itself, from as far as it reaches.
	_put(player, HERE)
	player.velocity = Vector3.ZERO
	f = await _meet(player, IT, 13.0, true)
	var got := await _comes_and_hits(player, f)
	_check("cold cuts: it comes and reaches for you by itself", got[0] > 10.0, got)
	f.queue_free()
	await _over(player)


# From here on _heard_at() knows only what comes now.
func _forget_sounds() -> void:
	for p in root.get_node("Sfx")._pool3d:
		p.stream = null


# It stays where it is: only what this test does makes it leave.
func _stays(f) -> void:
	f.mover.leaves_min = 60.0
	f.mover.leaves_max = 60.0
	f.mover._leaves_in = 60.0


func _at_walls(player) -> void:
	# It comes in: nothing of it to be seen anywhere until its first slice opens there.
	await _start(player)
	var f = _spawn_fighter(HERE + Vector3(0, 0, -7), {}, IT)
	var rig = f.get_node("Body/Rig")
	var strays := 0
	for i in 60:
		strays += rig._all.filter(func(s) -> bool: return s.node.is_visible_in_tree() and s.node.global_position.distance_to(f.global_position) > 8.0).size()
		await physics_frame
	_check("cold cuts: it comes in, and nothing of it shows up anywhere else", strays == 0 and _big(rig) >= 3, [strays, _big(rig)])
	f.queue_free()

	# Its arm on its way to you, and by the time it shuts there's a wall between: the mouth shuts at the wall.
	f = await _meet(player, IT, 7.0, false, {"max_health": 5000.0})
	_stays(f)
	rig = f.get_node("Body/Rig")
	var lost := {}
	var tip := {}
	for wall: bool in [false, true]:
		_put(player, HERE)
		player.rotation.y = 0.0
		await _hitstop_over()
		await _frames(60)
		player.health = player.max_health
		_does(f, &"arm")
		await _frames(8)
		var box: Node = _test_box(HERE + Vector3(0, 4, -1.8), Vector3(30, 8, 0.6)) if wall else null
		await _until(func() -> bool: return f.stage == Fighter.Stage.STRIKE, 60)
		tip[wall] = [f.stage == Fighter.Stage.STRIKE, snappedf(rig._tip.z - HERE.z, 0.01)]
		await _until(func() -> bool: return f.move == null, 120)
		lost[wall] = player.max_health - player.health
		if box != null:
			box.queue_free()
	_check("cold cuts: its arm doesn't grow through a wall, and nothing bites you behind it", lost[false] > 10.0 and tip[false][0] and tip[false][1] > -1.5 and lost[true] == 0.0 and tip[true][0] and tip[true][1] < -2.0, [lost, tip])
	f.queue_free()

	# You stand with your nose at a wall, it behind that: the only room is beside you, so there it opens, and stays.
	_put(player, HERE)
	var long := _test_box(HERE + Vector3(0, 4, -2), Vector3(60, 8, 1))
	f = await _meet(player, IT, 7.0)
	_stays(f)
	var blind: bool = not f.sees(player)
	var shuts := 0
	var was := false
	for i in 480:
		var away: bool = f.mover.is_away()
		shuts += int(away and not was)
		was = away
		await physics_frame
	var at := _seen(player, f, Vector3.FORWARD)
	_check("cold cuts: before a wall it opens beside you once, and stays there", blind and shuts == 1 and f.sees(player) and absf(at.x) > 3.0 and at.z > -3.0, [blind, shuts, at])
	long.queue_free()

	# A friend's: you hear it shut, and open where it opens, as you see it get there.
	var says: Array = f.mover.tells()
	var knows: bool = NetLink.fits(says, [TYPE_INT, TYPE_TRANSFORM3D]) and absf((says[1] as Transform3D).origin.x - HERE.x) > 5.0 and (says[1] as Transform3D).origin.z > HERE.z - 1.0   # (it opened beside you)
	load("res://scripts/enemies/fighter/fighter_strings.gd").put_on(f, func() -> Array: return [], func() -> Node3D: return player, func(_h, _r) -> void: pass)
	var from: Vector3 = f.global_position
	var to := Transform3D(Basis.IDENTITY, from + Vector3(0, 0, -14))
	_forget_sounds()   # (what it did before isn't what this is about)
	f.mover.shows([ColdCutsMover.Is.SHUTTING, to])
	var heard := [_heard_at(f.mover.shuts_sound, from), _heard_at(f.mover.opens_sound, to.origin)]
	await _frames(5)
	f.mover.shows([ColdCutsMover.Is.OPENING, to])
	var says_so: bool = f.mover.tells() == [ColdCutsMover.Is.OPENING, to]
	await _frames(4)
	var early := [f.mover.is_away(), _heard_at(f.mover.opens_sound, to.origin)]
	f.global_position = to.origin
	await _frames(3)
	heard.append(_heard_at(f.mover.opens_sound, to.origin))
	_check("cold cuts with a friend: you hear theirs shut, and open where it gets to", knows and says_so and heard == [true, false, true] and early == [true, false] and not f.mover.is_away(), [knows, says_so, heard, early])
	# It opens ahead of you and a little to the left, and turns to you before you see it get there: it's there at once, and doesn't open a second time.
	_put(player, HERE)
	player.rotation.y = 0.0
	to.origin = HERE + Vector3(-4, 0.25, -7)
	_forget_sounds()
	f.mover.shows([ColdCutsMover.Is.SHUTTING, to])
	await _frames(5)
	f.mover.shows([ColdCutsMover.Is.OPENING, to])
	var far: bool = f.global_position.distance_to(to.origin) > 5.0 and not _heard_at(f.mover.opens_sound, to.origin)
	f.strings.take_off()
	_stays(f)
	await _frames(2)
	var there: bool = f.global_position.distance_to(to.origin) < 0.5 and not f.mover.is_away() and _heard_at(f.mover.opens_sound, to.origin)
	shuts = 0
	for i in 60:
		await physics_frame
		shuts += int(f.mover.is_away())
	_check("cold cuts with a friend: theirs opens and turns to you before you see it there: it opens there, and only once", far and there and shuts == 0 and f.mover.tells()[1] == to and _big(f.get_node("Body/Rig")) >= 3, [far, there, shuts, f.mover.tells(), f.global_position - HERE])
	f.queue_free()
	await _over(player)


# Was this sound played there?
func _heard_at(sound: SoundDef, at: Vector3) -> bool:
	var sfx = root.get_node("Sfx")
	var stream = sfx._def_streams.get(sound.get_instance_id())
	return stream != null and sfx._pool3d.any(func(p) -> bool: return p.stream == stream and p.global_position.distance_to(at) < 5.0)


# How far the lowest corner of a dead slab is under the floor.
func _under_floor(p) -> float:
	var low := INF
	for m in p.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree():
			for v in m.mesh.get_faces():
				low = minf(low, (m.global_transform * v).y)
	return HERE.y - low


func _dead(player) -> void:
	await _start(player)
	player.invulnerable = true
	var pieces := {}
	var lie := {}
	var sunk := {}
	var astray := 0
	var bits := {}
	for kind: StringName in [&"sword", &"shot", &"fist", &"explosion"]:
		_put(player, HERE)
		var f = await _meet(player, IT, 6.0)
		await _frames(30)
		var b = await _body_of(player, f, kind)
		if b == null:
			pieces[kind] = 0
			continue
		pieces[kind] = b.pieces.size()
		var loose: bool = b.pieces.all(func(p) -> bool: return p.on == null)
		await _frames(45)   # (they fall: at the very first they're as slow as when they lie)
		await _until(func() -> bool: return b.pieces.all(func(p) -> bool: return p.linear_velocity.length() < 0.4), 400)
		var highest: float = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y).max()
		lie[kind] = [loose, snappedf(highest, 0.01)]
		for p in b.pieces:
			astray += p.extras.filter(func(e) -> bool: return not p.box.grow(0.3).has_point(e.position)).size()
		sunk[kind] = snappedf(b.pieces.map(_under_floor).max(), 0.01)
		bits[kind] = await _shot_to_bits(player, b, 24)
		for i in 120:
			if is_instance_valid(f):
				await physics_frame
		_check("cold cuts: killed by %s, nothing of the living one is left" % kind, not is_instance_valid(f), is_instance_valid(f))
	_check("cold cuts: whatever kills it, all its slices are there, loose, and down in a heap (its head hung 3.4 m up)", pieces.values().all(func(n: int) -> bool: return n >= 15) and lie.size() == 4 and lie.values().all(func(l: Array) -> bool: return l[0] and l[1] < 2.2), [pieces, lie])
	_check("cold cuts: no torn end hangs in the air beside them", astray == 0, astray)
	_check("cold cuts: none of them is sunk into the floor", sunk.size() == 4 and sunk.values().all(func(d: float) -> bool: return d < 0.2), sunk)
	_check("cold cuts: the heap can be shot, and bursts in the end", bits.size() == 4 and bits.values().all(func(n: int) -> bool: return n >= 3), bits)
	player.invulnerable = false
	await _over(player)
