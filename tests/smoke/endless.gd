extends "res://tests/helpers/fight_suite.gd"
## The endless mode (docs/endless_mode.md): its waves and who comes in them, the sign before each enemy, the place that changes after each
## wave (its blocks, where enemies can walk and fly in it), your best wave, trying again.

const ENDLESS := 33
const WP := preload("res://scripts/enemies/endless/wave_plan.gd")
const LB := preload("res://scripts/levels/layouts/layout_block.gd")
const PLAN := "res://resources/endless/waves.tres"


func sections() -> Array:
	return [
		section("endlessmode", "The endless mode: waves, the sign first, the place changes, your best wave, trying again", func() -> void: await _endless_checks()).on_main(),
		section("endlessplace", "The endless mode's place: its blocks, each layout's walkable floor and places, doors in it", func() -> void: await _endless_place_checks()).on_main(),
		section("endlessfriends", "The endless mode with friends: an enemy a friend's game runs does as it does there, hurts nobody here, takes your hits, and can become yours", func() -> void: await _endless_friends_checks()).on_main(),
		section("endlesswaves", "The endless mode's waves on paper: points, prices, who comes when; its settings in the Lab", func() -> void: await _endless_waves_checks()),
	]


func _up_in(a) -> Array:
	return a.all_fighters().filter(func(f) -> bool: return not f.health.is_dead)


func _kill_all(a) -> void:
	for f in _up_in(a):
		f.health.take_damage(99999.0, f.global_position, false)


## Quick: the times between things as short as they go (what a test isn't about).
func _hurry(a) -> void:
	for k: String in ["breath", "goes_in", "comes_in", "come_every", "sign_time"]:
		a.rules.set(k, 0.1)


## Kills whoever comes till wave `n` is on and somebody of it is there.
func _to_wave(a, n: int) -> bool:
	return await _until(func() -> bool:
		if a.number < n:
			_kill_all(a)
		return a.number >= n and not _up_in(a).is_empty(), 3000)


# ---------------------------------------------------------------- a try

func _endless_checks() -> void:
	var FR = load("res://scripts/enemies/arena/fight_records.gd")
	var kept: Dictionary = FR.all.duplicate(true)
	FR.path = "user://test_endless.json"
	FR.all = {}
	FR.loaded = true
	await _switch_mode(ENDLESS, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = run.fight
	var empty: bool = a.number == 0 and _up_in(a).is_empty() and a.layouts.now < 0
	_check("endless: it starts at once, without a 3-2-1, in an empty hall", empty and run.state == run.State.FIGHT and not a.has_boss() and not player.controls_locked, [a.number, a.layouts.now, run.state])
	# First the place, then a sign, then the enemy: watched every tick of the first wave.
	var order: Array = []
	var near := INF
	var sign_ticks := 0
	var acted := INF   # (seconds from an enemy's coming in till its first move)
	var since := {}
	for i in 1500:
		await physics_frame
		var now := "sign" if not a._arrivals.is_empty() else "moving" if a.layouts.moving() else ""
		for arr in a._arrivals:
			near = minf(near, arr.global_position.distance_to(player.global_position))
		sign_ticks += 1 if not a._arrivals.is_empty() and _up_in(a).is_empty() else 0
		for f in _up_in(a):
			since[f] = float(since.get(f, 0.0)) + 1.0 / 60.0
			if f.move != null:
				acted = minf(acted, float(since[f]))
			now = "enemy" if not order.has("enemy") else now
		if now != "" and not order.has(now):
			order.append(now)
		if order.has("enemy") and since.values().any(func(t: float) -> bool: return t > 3.0):
			break
	var first := _up_in(a)
	_check("endless: first the place changes, then a sign, about a second later the enemy; none nearer than Distance From You",
		order == ["moving", "sign", "enemy"] and absf(sign_ticks / 60.0 - a.rules.sign_time) < 0.1 and near >= a.rules.away_from_you - 0.5, [order, sign_ticks, near])
	_check("endless: they know where you are, and wait a moment before they attack",
		not first.is_empty() and first.all(func(f) -> bool: return f.fighting()) and acted >= a.rules.first_rest - 0.05, [first.map(func(f) -> String: return "%s %s" % [f.def.title, f.situation]), acted])
	var hud_wave = get_first_node_in_group("hud").get_node("WaveNumber")
	_check("endless: the wave you're on is on the screen", hud_wave.number.is_visible_in_tree() and hud_wave.number.text == "WAVE 1", [hud_wave.number.visible, hud_wave.number.text])
	# The next wave: another place, all your health back, never the same place twice in a row.
	_hurry(a)
	player.health = 20.0
	player.dash.charges = 0.0
	var places: Array = [a.layouts.now]
	var whole: Array = []
	for n in range(2, 9):
		await _until(func() -> bool:
			if a.number < n:
				_kill_all(a)
			return a.number >= n, 1500)
		whole.append([player.health, player.dash.charges])
		var came: bool = await _until(func() -> bool: return not _up_in(a).is_empty(), 1500)
		places.append(a.layouts.now if came else -9)
	var twice := range(1, places.size()).any(func(i: int) -> bool: return places[i] == places[i - 1])
	var stands: int = a.layouts.now
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	var follows := {}   # each place -> all that came after it in 60 throws
	for p in a.layouts.layouts.size():
		a.layouts.now = p
		follows[p] = {}
		for k in 60:
			follows[p][a.layouts.another(dice)] = true
	a.layouts.now = stands
	_check("endless: after each wave the place is another one, never the same twice in a row; every other one can come next",
		a.number == 8 and not twice and not places.has(-9) and follows.keys().all(func(p: int) -> bool: return follows[p].size() == follows.size() - 1 and not follows[p].has(p)), [places, follows])
	_check("endless: all your health and dashes are back as a wave starts", whole[0] == [player.max_health, float(player.dash.max_charges())], whole[0])
	_check("endless: its style goes on between two waves", player.style.in_fight(), [])
	# Dying: the wave you got to is kept; the screen says it; trying again starts at the first.
	var key: String = FR.key_of(a.scene_file_path)
	_check("endless: the furthest wave is kept as you get there", int(FR.of(key).get("best_wave", 0)) == 8, FR.of(key))
	player.invulnerable = false
	player.take_hit(100000.0, player.global_position + Vector3.FORWARD)
	await _frames(5)
	var end = get_first_node_in_group("fight_ui").end_screen
	var said: Array = ["Title", "Sub", "BestTime"].map(func(n: String) -> String: return end.get_node("%" + n).text)
	_check("endless: dying shows the wave you got to, and that it's your best", a.lost and run.state == run.State.LOST and said == ["WAVE 8", "try 1", "new best"], [a.lost, run.state, said])
	await _frames(60)
	_check("endless: once you're dead nobody else comes", a._arrivals.is_empty() and a.number == 8, [a._arrivals.size(), a.number])
	var b = a.retry()
	await _frames(5)
	player.invulnerable = true
	_check("endless: trying again starts at the first wave, in an empty hall, with your best one known", b.number == 0 and b.layouts.now < 0 and b.best_before == 8 and _up_in(b).is_empty(), [b.number, b.best_before])
	# Worse than before: it says your best one, and keeps it.
	_hurry(b)
	await _to_wave(b, 2)
	_check("endless: your best one is under the wave", hud_wave.best.visible and hud_wave.best.text == "best 8", hud_wave.best.text)
	# Killed by what somebody fired (it never "struck" you), with one about to come in that very tick.
	await _until(func() -> bool: return b._arrivals.is_empty() and b._to_come.is_empty(), 1500)
	b.set_physics_process(false)
	var choir: PackedScene = load("res://scenes/enemies/choir.tscn")
	var late = EnemyArrival.start(b.SIGN, b, choir, Vector3(0, 12, 0), 5.0)
	late.came.connect(b._on_came.bind(late))
	b._arrivals.append(late)
	await _frames(3)
	var up_then: int = _up_in(b).size()
	var by = _up_in(b)[0]
	var shot: HitInfo = HitInfo.make(100000.0, Vector3.FORWARD, "somebody's shot", HitInfo.UNDODGEABLE | HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE)
	shot.by = by
	player.invulnerable = false
	late._left = 0.0
	player.receive_hit(shot)
	await _frames(5)
	_check("endless: killed by a shot: its death title and its name are there", b.lost and by.def.death_title != "" and end.get_node("%DeathLine").text == by.def.death_title
		and end.get_node("%KilledBy").text == "Killed by: somebody's shot", [b.lost, by.def.death_title, end.get_node("%DeathLine").text, end.get_node("%KilledBy").text])
	_check("endless: nobody comes in the tick you die", _up_in(b).size() == up_then and b._arrivals.is_empty(), [up_then, _up_in(b).size()])
	said = ["Title", "Sub"].map(func(n: String) -> String: return end.get_node("%" + n).text)
	_check("endless: a shorter try keeps your best one", said == ["WAVE 2", "try 2  ·  best wave 8"] and int(FR.of(key)["best_wave"]) == 8 and not end.get_node("%BestTime").visible, said)
	# A late wave: never more than Most Enemies Alive, nor more of one kind than its file says; it's all there in the end.
	var c = b.retry()
	c.rules.start_at = 20
	c.rules.most_alive = 12
	_hurry(c)
	player.invulnerable = true
	var most := 0
	var of_kind := {}
	var seen := {}
	var fell := 0
	var killed := 0
	var quiet := 0   # (ticks nobody has been on the way: those left have to wait till one of their kind is dead)
	for i in 5000:
		await physics_frame
		var up := _up_in(c)
		most = maxi(most, up.size() + c._arrivals.size())
		var kinds := {}
		for f in up:
			seen[f.get_instance_id()] = f.scene_file_path
			kinds[f.scene_file_path] = int(kinds.get(f.scene_file_path, 0)) + 1
			fell += 1 if f.global_position.y < -2.0 and not f.mover is BurrowMover and not f.mover is DoorMover else 0
		for k: String in kinds:
			of_kind[k] = maxi(int(of_kind.get(k, 0)), kinds[k])
		quiet = quiet + 1 if c._arrivals.is_empty() else 0
		if i % 12 == 0 and not up.is_empty() and (up.size() >= mini(10, c._to_come.size() + up.size()) or quiet > 30):
			up[0].health.take_damage(99999.0, up[0].global_position, false)
			killed += 1
		if c.number == 20:
			c.rules.start_at = 1   # (for the next try: this one stays practice)
		if c.number > 20:
			break
	var plan = c.rules.plan
	var over: Array = plan.enemies.filter(func(e) -> bool: return e.most > 0 and int(of_kind.get(e.scene.resource_path, 0)) > e.most)
	_check("endless: a late wave: at most so many at once, of a kind too; all of them come, and it ends",
		c.number == 21 and most <= 12 and most >= 10 and over.is_empty() and seen.size() >= 18 and fell == 0, [c.number, most, over.size(), seen.size(), killed, fell])
	_check("endless: started at a later wave it's practice: nothing is kept", int(FR.of(key)["best_wave"]) == 8 and c.practicing(), FR.of(key))
	FR.path = FR.PATH
	FR.all = kept
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_endless.json"))
	await _mode_back(10)
	_check("endless: elsewhere there's no wave number", not get_first_node_in_group("hud").get_node("WaveNumber").number.visible, [])


# ---------------------------------------------------------------- with friends

const APART := Vector3(30, 0, 0)

## Every kind twice: a real one after a friend's figure, and 30 m further one on strings that does as the first does (its state goes through
## the bytes that go over the line), with you standing where the friend stands there. (Two and three whole games: tests/run_net.sh.)
func _endless_friends_checks() -> void:
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	var NW: GDScript = load("res://scripts/net/net_waves.gd")
	await _switch_mode(ENDLESS, 20)
	var player = get_first_node_in_group("player")
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)
	var pals := []
	for at: Vector3 in [Vector3(-15, 0, 0), Vector3(15, 0, 0)]:
		var r = load("res://scripts/net/remote_player.gd").new()
		r.setup("Pal", 5 + pals.size())
		a.add_child(r)
		r.global_position = at
		pals.append(r)
	var t = load("res://scripts/net/friend_target.gd").new()
	t.friend = pals[0]
	pals[0].add_child(t)
	player.global_position = pals[1].global_position
	var by_theirs := [0]
	player.hurt.connect(func(_x) -> void:
		var by = player.last_hurt_by
		by_theirs[0] += 1 if is_instance_valid(by) and by is Fighter and by.strings != null else 0)
	var parts := {}   # kind -> what of the real one has something of its own to say (NetWaves.parts_of)
	var pairs := {}   # kind -> [the real one, the one on strings, the moves of each, your hits on it, the furthest they were off]
	var scenes: Array = a.rules.plan.enemies.map(func(e) -> PackedScene: return e.scene)
	scenes.append(a.HATCHES)
	for i in scenes.size():
		var two := []
		for k in 2:
			var f = scenes[i].instantiate()
			a.add_child(f)
			if f.has_node("Bears"):   # (it would take every hit of this test for the others: scapegoatfriend)
				f.get_node("Bears").reach = 0.0
			f.place_at(Vector3(-15, 6.0 if f.mover is FlyMover else 0.1, 0) + Vector3(0, 0, 14).rotated(Vector3.UP, TAU * i / scenes.size()) + APART * k)
			two.append(f)
		var kind: String = scenes[i].resource_path.get_file().get_basename()
		var p := [two[0], two[1], [], [], 0.0]
		pairs[kind] = p
		parts[kind] = NW.parts_of(two[0])
		var e = NW.Foe.new()
		e.f = two[0]
		e.names = NetWatch.names_of(two[0])
		if two[0]._anim != null:
			two[0]._anim.animation_finished.connect(func(id: StringName) -> void: e.ended = id)
		strings.put_on(two[1], func() -> Array: return _over_the_line(NW, e), func() -> Node3D: return pals[1], func(h, r) -> void: p[3].append([h, r]))
		for k in 2:
			two[k].move_started.connect(func(id: StringName) -> void: p[2].append([k, id]))
		two[0].notice()
	var wait_for_each_other := [Fighters.fight_tickets, Fighters.shooters]
	Fighters.fight_tickets = 99   # (all of them attack at once)
	Fighters.shooters = 99
	var sack := [false, false, false]   # (one thrown at the friend: you can hit it, it bursts here, and the real one there)
	for i in 720:
		await physics_frame
		player.global_position = pals[1].global_position
		player.health = player.max_health
		for kind: String in pairs:
			var p: Array = pairs[kind]
			for path: String in parts[kind]:
				if parts[kind][path].has_method("tells"):
					p[1].get_node(NodePath(path)).shows(parts[kind][path].tells().map(_shifted.bind(pairs)))
			if p[0].move != null and p[1].move != null and i > 5:
				p[4] = maxf(p[4], (p[1].global_position - APART).distance_to(p[0].global_position))
		if not sack[0]:
			for s in get_nodes_in_group("shots"):
				if s is Shot and s.told and s.shooter == pairs.deepmouth[1] and Shot.shootable_on(root.get_tree(), s.global_position + Vector3.UP, s.global_position + Vector3.DOWN) == s:
					s.set_off()
					var real: Shot = NW.shoots_down(pairs.deepmouth[0], s.global_position - APART)
					sack = [true, s.ended, real != null and real.shot_down and real.ended and not real.cosmetic]
					break
	_check("endless with friends: you can shoot down an egg sack thrown at a friend, and it's gone in their game too", sack == [true, true, true], sack)
	var same := {}
	for kind: String in pairs:
		var moves: Array = pairs[kind][2]
		var there: Array = moves.filter(func(m: Array) -> bool: return m[0] == 0).map(func(m: Array) -> StringName: return m[1])
		var here: Array = moves.filter(func(m: Array) -> bool: return m[0] == 1).map(func(m: Array) -> StringName: return m[1])
		same[kind] = (there.size() > 0 or pairs[kind][0].move_names().is_empty()) and here.size() >= there.size() - 1 and here == there.slice(0, here.size()) and pairs[kind][4] < 3.0
		if not same[kind]:
			print("  ", kind, " there ", there, " here ", here, " off ", pairs[kind][4], " ", pairs[kind][0].situation, " ", pairs[kind][1].situation)
	_check_all("endless with friends: each kind, run by a friend's game, does here what it does there, move by move", same)
	await _parts_are_told(NW, pairs.beast[0])
	_check("endless with friends: what goes for a friend never hurts you, though you stand where they do", by_theirs[0] == 0, by_theirs)
	# Your hits: you see them at once, and the game that runs it does the same with what it's told.
	var hits := {}
	var how := {}
	var dead := {}
	for kind: String in pairs:
		var p: Array = pairs[kind]
		if not p[1].mover.lets_hit(p[1], HitInfo.make(1.0, Vector3.FORWARD, "test")):   # (in the ground, in the wall)
			hits[kind] = p[1].receive_hit(HitInfo.make(50.0, Vector3.FORWARD, "test")).damage == 0.0 and p[3].is_empty()
			continue
		p[0].health.health = p[0].health.max_health
		p[1].health.health = p[1].health.max_health
		for share: float in [0.2, 5.0]:
			var h := HitInfo.make(p[1].health.max_health * share, Vector3.FORWARD, "test", 0, PackedStringArray(["bullet"]))
			h.at = p[1].body.chest() if kind != "tapeworm" else p[1].rig.head_at()   # (only its head kills it)
			h.by = player
			if kind == "choir" and share > 1.0:   # (killed as it lights up)
				h.tags = h.tags + PackedStringArray([strings.CAUGHT])
			var r = p[1].receive_hit(h)
			var told: Array = p[3].back() if not p[3].is_empty() else [null, null]
			var over: Array = bytes_to_var(var_to_bytes(strings.pack(p[1], h)))   # (as it goes over the line)
			var got: HitInfo = strings.unpack(p[0], over, pals[0])
			strings.lands(p[0], got, r.damage, r.killed)
			if share < 1.0:
				how[kind] = [r.damage, r.killed, got.at.distance_to(p[0].to_global(p[1].to_local(h.at))), p[0].health.health, p[1].health.health, p[0].mover.lets_hit(p[0], got)]
				hits[kind] = told[0] == h and r.damage > 0.0 and not r.killed and got.at.distance_to(p[0].to_global(p[1].to_local(h.at))) < maxf(2.5, h.at.y - p[1].global_position.y) \
					and absf(p[0].health.health - p[1].health.health) < 0.1 * p[0].health.max_health
			else:
				dead[kind] = r.killed and p[0].health.is_dead and p[1].health.is_dead
			if share < 1.0 and kind in ["beast", "headsman", "hatchling", "winch", "knock", "undertaker"]:   # (these live on, for the next check)
				break
	_check_all("endless with friends: your hit on a friend's enemy counts at once, and the same in their game", hits, how)
	_check_all("endless with friends: killed here, it's dead there", dead)
	var bursts: Array = [0, 1].map(func(k: int) -> bool: return pairs.choir[k].find_children("*", "InnerBurst", true, false).all(func(b) -> bool: return b._gone))
	_check("endless with friends: a Choir you kill as it lights up bursts on your screen too", bursts == [true, true], bursts)
	await _parts_come_late(NW, strings, a, pairs, pals)
	# It turns to you: from now on this game runs it. It lay open there (they went down): it's up again.
	var winch = pairs.winch[1]
	var held = pairs.headsman[1]
	winch.tether.shows([held, 1, false])
	var snaps := [0]
	winch.tether.snapped.connect(func(who) -> void: snaps[0] += 1 if who == held else 0)
	held.knocked_down.emit(1.0)   # (while a friend's game runs the Winch, that one says what becomes of the cord)
	snaps.append(winch.tether.on == held)
	var mine := {}
	var on: Array = pairs.keys().filter(func(k: String) -> bool: return not pairs[k][1].health.is_dead)
	for kind: String in on:
		pairs[kind][0].queue_free()
		var f = pairs[kind][1]
		f.strings._lies_open(0.8)
		f.strings.take_off()
		mine[kind] = f.move_names().is_empty() and f.strings == null and f.target == player and not f.is_down()   # (the Winch attacks through others)
		f.move_started.connect(func(_id: StringName) -> void: mine[kind] = f.strings == null and f.target == player)
	held.knock_down(0.5)
	_check("endless with friends: the Winch that turned to you holds who it held, and knocking that one down snaps its cord", snaps == [1, true] and winch.tether.on == null, snaps)
	await _until(func() -> bool:
		player.health = player.max_health
		return mine.values().all(func(ok: bool) -> bool: return ok), 900)
	_check_all("endless with friends: one that turns to you is yours: it comes for you by itself", mine)
	Fighters.fight_tickets = wait_for_each_other[0]
	Fighters.shooters = wait_for_each_other[1]
	for r in pals:
		r.queue_free()
	player.health = player.max_health
	await _mode_back(10)


class Talks extends Node:
	var says: Array = [0, []]

	func tells() -> Array:
		return says


# A part deep in its body that changes every tick: it's found, told at once after a while of nothing, then a few times a second, and the last of it too.
func _parts_are_told(NW: GDScript, f) -> void:
	var part := Talks.new()
	part.name = "Talks"
	f.get_node("Body").add_child(part)
	var w = NW.new()
	var e = NW.Foe.new()
	e.id = 1
	e.f = f
	e.there = true
	e.health = f.health.health
	e.runs = root.get_node("Net").my_id()
	e.parts = NW.parts_of(f)
	w._foes[1] = e
	var path := String(f.get_path_to(part))
	w._tell_mine()
	var at_first: Array = e.told.get(path, [])
	for i in 20:
		await physics_frame
	part.says[0] = 1
	w._tell_mine()
	var at_once: bool = e.told.get(path) == [1, []]
	var before: int = w.parts_told
	for i in 60:
		part.says[1].append(i)   # (inside what it tells)
		await physics_frame
		w._tell_mine()
	var in_a_second: int = w.parts_told - before
	before = w.parts_told
	while w.parts_told == before:
		part.says[0] += 1
		await physics_frame
		w._tell_mine()
	part.says = []   # (right after it was told: it has to wait, and nothing left is news too)
	w._tell_mine()
	var waits: bool = e.told[path] != []
	for i in 10:
		await physics_frame
		w._tell_mine()
	_check("endless with friends: a part deep in an enemy is told too: a change at once, one that never stops ten times a second at most, and how it ends",
		e.parts.has(path) and at_first == [0, []] and at_once and in_a_second >= 5 and in_a_second <= 12 and waits and e.told[path] == [], [e.parts.keys(), at_first, at_once, in_a_second, waits, e.told.get(path)])
	part.queue_free()
	w.free()


# Whoever comes in halfway, or an enemy that does: its parts are as they are there all the same.
func _parts_come_late(NW: GDScript, strings: GDScript, a, pairs: Dictionary, pals: Array) -> void:
	# The Winch's cord holds one that isn't in yet, here.
	var winch = pairs.winch[1]
	var w = NW.new()
	var holds = NW.Foe.new()
	holds.id = 1
	holds.f = winch
	holds.there = true
	holds.runs = 5
	holds.parts = NW.parts_of(winch)
	var path := String(winch.get_path_to(winch.tether))
	holds.said = {path: [{"foe": 2}, 1, false]}
	var held = NW.Foe.new()
	held.id = 2
	held.runs = root.get_node("Net").my_id()
	w._foes = {1: holds, 2: held}
	w._part_shows(holds, path, holds.said[path])
	var on: Array = [winch.tether.on]
	w._put_in(held, pairs.headsman[1])
	on.append(winch.tether.on)
	_check("endless with friends: the Winch's cord holds an enemy that comes in here a moment later than there", on == [null, pairs.headsman[1]], on)
	var pulls: Array = []
	for pull: bool in [true, true, false, true]:   # (told again as it changes hands: it's still the same pull)
		winch.tether._pull_show = 0.0
		winch.tether.shows([pairs.headsman[1], 1, pull])
		pulls.append(winch.tether.pulling())
	_check("endless with friends: the same pull of the cord told twice is one pull", pulls == [true, false, false, true], pulls)
	winch.tether.shows([null, 0, false])
	# A Knock that lies open there as you come in.
	var real = pairs.knock[0]
	real.mover.here = true
	real.mover.at_home = false
	real.mover.out = 1.0
	real.knock_down(5.0)
	var e = NW.Foe.new()
	e.f = real
	e.names = NetWatch.names_of(real)
	var knock = load(real.scene_file_path).instantiate()
	a.add_child(knock)
	knock.place_at(real.global_position + APART)
	knock.mover.here = false
	strings.put_on(knock, func() -> Array: return _over_the_line(NW, e), func() -> Node3D: return pals[1], func(_h, _r) -> void: pass)
	knock.mover.shows(real.mover.tells().map(_shifted.bind(pairs)))
	for i in 40:
		await physics_frame
	_check("endless with friends: a Knock that lies open there as you come in is there for you, and can be hit",
		real.is_down() and knock.is_down() and knock.mover.here and knock.mover.lets_hit(knock, HitInfo.make(1.0, Vector3.FORWARD, "test")), [real.is_down(), knock.is_down(), knock.mover.here, knock.mover.out])
	knock.queue_free()
	# What the others said while the leader's answer was on its way.
	w._foes = {}
	w._before = [[5, 1, "yours", [7, 6, 3.0, {}, 2]], [6, 1, "part", [7, "Mover", [1]]], [6, 2, "died", [7, []]]]
	w._as_it_is(a, 1, [a.number, a.stands_in(), true, [[7, pairs.beast[0].scene_file_path, Vector3.ZERO, 0.0, 5, 8.0, 0, 20.0, 1, {"Mover": [0]}]], 4.5, 1.0])
	var late = w._foes.get(7)
	_check("endless with friends: an enemy that changes hands as you come in is with its new one for you too (what was said of an older try doesn't count)",
		late != null and late.runs == 6 and late.health == 3.0 and late.said == {"Mover": [1]} and w._before.is_empty(), [late.runs, late.health, late.said] if late != null else [])
	w.free()


# How a fighter is, after it went through a packet, 30 m further.
func _over_the_line(NW: GDScript, e) -> Array:
	var out := StreamPeerBuffer.new()
	NW._write(out, e)
	out.seek(2)   # (after its number)
	var frame: Array = NW._row_in(out, 0.0)
	frame[NetWatch.AT] += APART
	return frame


# What a part tells of the first one, as it's true of the second.
func _shifted(v: Variant, pairs: Dictionary) -> Variant:
	if v is Transform3D:
		return (v as Transform3D).translated(APART)
	if v is Fighter:
		for p: Array in pairs.values():
			if p[0] == v:
				return p[1]
		return null
	return v


# ---------------------------------------------------------------- the place

func _endless_place_checks() -> void:
	var hall := AABB(Vector3(-36, 0, -36), Vector3(72, 48, 72))
	var ways := {
		"on the floor, near a wall": LB.way_out(AABB(Vector3(30, 0, 0), Vector3(6, 5, 6)), hall).normalized(),
		"from floor to ceiling": LB.way_out(AABB(Vector3(0, 0, 0), Vector3(3, 48, 3)), hall).normalized(),
		"hanging": LB.way_out(AABB(Vector3(0, 18, 0), Vector3(4, 32, 4)), hall).normalized(),
		"in the east wall": LB.way_out(AABB(Vector3(29, 11, 0), Vector3(8, 1, 24)), hall).normalized(),
		"in the north wall": LB.way_out(AABB(Vector3(0, 9, -37), Vector3(20, 1, 7)), hall).normalized()}
	_check("endless place: a block comes out of what it stands on or touches; out of the floor whenever it stands there",
		ways.values() == [Vector3.DOWN, Vector3.DOWN, Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], ways)
	await _switch_mode(ENDLESS, 20)
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)   # (no waves: only the place)
	var l = a.layouts
	var level = get_first_node_in_group("level")
	var map: RID = level.nav.get_navigation_map()
	var start: Vector3 = a.spots(0)[0].global_position
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for which in l.layouts.size():
		var name_: String = l.title(which)
		l.change_to(which, 0.1, 0.2)
		var stands: bool = await _until(func() -> bool: return l.is_ready(), 3000)
		var plan = level.nav.navigation_mesh
		await _until(func() -> bool: return NavigationServer3D.map_get_closest_point(map, start).distance_to(start) < 1.0, 3000)
		await _frames(40)
		var lost: Array = []
		for at: Vector3 in l.spots("ground"):
			var near: Vector3 = NavigationServer3D.map_get_closest_point(map, at)
			var way: PackedVector3Array = NavigationServer3D.map_get_path(map, at, start, true)
			if near.distance_to(at) > 1.0 or way.is_empty() or way[-1].distance_to(start) > 1.5:
				lost.append([at, near, way[-1] if not way.is_empty() else null])
		var tight: Array = []
		for slot: String in ["ground", "air"]:   # (room for the widest of them)
			for at: Vector3 in l.spots(slot):
				var q := PhysicsShapeQueryParameters3D.new()
				var s := CapsuleShape3D.new() if slot == "ground" else SphereShape3D.new()
				s.radius = 1.3 if slot == "ground" else 2.5
				if slot == "ground":
					s.height = 3.2
				q.shape = s
				q.transform.origin = at + Vector3.UP * (1.75 if slot == "ground" else 0.0)
				q.collision_mask = 1
				if not space.intersect_shape(q, 1).is_empty():
					tight.append([slot, at])
		_check("endless place: %s stands; every place on its floor leads to where you start, and there's room at each" % name_,
			stands and plan != null and lost.is_empty() and tight.is_empty() and l.spots("ground").size() >= 10 and l.spots("air").size() >= 4, [stands, lost, tight])
		var air: bool = await _until(func() -> bool: return AirPath.of(l) != null, 200)
		_check("endless place: %s: those that fly know its air" % name_, air and l._air_known, [air])
		_moving_parts_fit(l, name_)
		_drawn_in_stone(l, level, name_)
	await _stones_stay_checks(l, level)
	# Doors (Knock) in a block that stands still, none while it moves.
	var west = l._blocks[l.now][0]
	var from := Vector3(-22.0, 2.0, 0.0)
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.RIGHT * 10.0, 1)
	var hit: Dictionary = space.intersect_ray(ray)
	var knock = load("res://scenes/enemies/knock.tscn").instantiate()
	knock.brain_on = false
	root.add_child(knock)
	knock.global_position = Vector3(0, 0, 500)
	var DM = load("res://scripts/enemies/movers/door_mover.gd")
	var on_it: bool = not hit.is_empty() and hit["collider"] == west
	var door: Dictionary = DM.frame_on(knock, space, hit, Vector3.FORWARD, 1.0) if on_it else {}
	west.out = 0.99
	var moving_door: Dictionary = DM.frame_on(knock, space, hit, Vector3.FORWARD, 1.0) if on_it else {}
	west.out = 1.0
	var lift = l._movers[0]
	from = lift.position + Vector3(12.0, 0.0, 0.0) + Vector3.UP
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.LEFT * 12.0, 1))
	for i in 400:   # (on its way up: there's a wall of it to hit)
		if not hit.is_empty() and hit["collider"] == lift:
			break
		await physics_frame
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.LEFT * 12.0, 1))
	var on_lift: bool = not hit.is_empty() and hit["collider"] == lift
	var lift_door: Dictionary = DM.frame_on(knock, space, hit, Vector3.FORWARD, 1.0) if on_lift else {}
	knock.queue_free()
	_check("endless place: a door opens in a block that stands still, not in one on its way, nor in one that moves by itself", on_it and not door.is_empty() and moving_door.is_empty() and on_lift and lift_door.is_empty(),
		[on_it, door.is_empty(), moving_door.is_empty(), on_lift, lift_door.is_empty()])
	await _endless_ride_checks(player, l)
	await _endless_lift_checks(player, l)
	await _mode_back(10)


# Does the renderer draw it with the stone that knows its place? (Asked of the renderer: the node itself keeps the game's material.)
func _knows_its_place(m: MeshInstance3D) -> bool:
	var told := RenderingServer.instance_geometry_get_shader_parameter_list(m.get_instance()).map(func(u: Dictionary) -> String: return u["name"])
	return ["belongs_x", "belongs_y", "belongs_z"].all(func(k: String) -> bool: return told.has(k))


# What the comic has put in place of its material, by the file's name ("": nothing).
func _stands_in(m: GeometryInstance3D) -> String:
	for e: Array in root.get_node("Look").comic.world._stood:
		if (e[0] as WeakRef).get_ref() == m:
			return (e[2] as ShaderMaterial).resource_path.trim_prefix("res://assets/materials/comic/places/")
	return ""


func _seen_of(of: Node) -> Array:
	return of.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_override != null and m.material_override.resource_path.contains("/endless_"))


# Where the drawing is told this belongs in the hall.
func _belongs(m: MeshInstance3D) -> Transform3D:
	var r: Array = [&"belongs_x", &"belongs_y", &"belongs_z"].map(func(k: StringName) -> Variant: return m.get_instance_shader_parameter(k))
	if r.any(func(v: Variant) -> bool: return not v is Vector4):
		return Transform3D(Basis(), Vector3.INF)
	return Transform3D(Vector3(r[0].x, r[1].x, r[2].x), Vector3(r[0].y, r[1].y, r[2].y), Vector3(r[0].z, r[1].z, r[2].z), Vector3(r[0].w, r[1].w, r[2].w))


# In the comic it's all drawn stone, as the hall of the new ones (asked 2026-12-25): the hall dark, what changes paler, each in its place.
func _drawn_in_stone(l, level, name_: String) -> void:
	var hall := {}
	for m: MeshInstance3D in _seen_of(level):
		hall[_stands_in(m)] = hall.get(_stands_in(m), 0) + 1
	var its := {}
	var off: Array = []
	for b in l._blocks[l.now]:
		for m: MeshInstance3D in _seen_of(b):
			var kind := _stands_in(m)
			its[kind] = its.get(kind, 0) + 1
			if not _knows_its_place(m) or b.moves == null and not _belongs(m).is_equal_approx(l.global_transform.affine_inverse() * m.global_transform):
				off.append([b.position, _belongs(m), m.global_transform])
	_check("endless place: %s: in the comic the hall is drawn stone, its blocks paler, each block's stones by its place in the hall" % name_,
		hall.keys() == ["endless_hall.tres"] and its.get("endless_block.tres", 0) >= 20 and its.get("endless_moving.tres", 0) >= 5 and its.size() == 2 and off.is_empty(), [hall, its, off.slice(0, 3)])


# A block that slides keeps its stones, and with the comic off the hall is what it was before.
func _stones_stay_checks(l, level) -> void:
	var b = l._blocks[l.now].filter(func(o) -> bool: return o.moves == null)[0]
	var m: MeshInstance3D = _seen_of(b)[0]
	var was := _belongs(m)
	b.go(false, 1.0)
	await _until(func() -> bool: return b.out < 0.6, 200)
	var gone: float = m.global_position.distance_to(l.global_transform * was.origin)
	_check("endless place: a block that slides keeps its stones where they are on it", gone > 0.5 and _knows_its_place(m) and _belongs(m).is_equal_approx(was), [gone, was.origin])
	var stone: String = (load("res://assets/shaders/comic/drawn_stone.gdshader") as Shader).code
	_check("endless place: the drawn stone goes by that place, and has no glow of its own (blood on it stays red)", stone.contains("at = vec3(dot(belongs_x, v), dot(belongs_y, v), dot(belongs_z, v))") and not stone.contains("EMISSION"))
	b.go(true, 0.1)
	await _until(func() -> bool: return b.stands(), 200)
	var lab := root.get_node("Lab")
	lab.set_value("Comic look", "comic_look", false)
	var all := _seen_of(level) + _seen_of(b)
	var plain := all.all(func(o: MeshInstance3D) -> bool: return _stands_in(o) == "" and not _knows_its_place(o) and o.material_override is StandardMaterial3D)
	lab.set_value("Comic look", "comic_look", true)
	_check("endless place: with the comic off it's the plain hall it was, on again it's drawn", plain and all.size() >= 7 and all.all(func(o: MeshInstance3D) -> bool: return _stands_in(o) != "" and _knows_its_place(o)), [plain, all.size()])


# The parts of this layout that move while you fight: wherever they are just then, nothing is in their way, nobody comes in there, and neither
# those that walk nor those that fly have a way through.
func _moving_parts_fit(l, name_: String) -> void:
	var map: RID = get_first_node_in_group("level").nav.get_navigation_map()
	var lifts := 0
	var bad: Array = []
	for b in l._movers:
		lifts += 1 if b.moves.offset.y > 20.0 and b.reach.position.y < 0.1 and b.reach.end.y > 24.0 else 0
		for room: AABB in b.rooms:
			var over := AABB(room.position, room.size + Vector3.UP * 3.0) if room.end.y < 44.0 else room   # (you on it)
			for other in l._standing():
				if other == b:
					continue
				var theirs: Array = other.rooms if other.moves != null else other.solid.map(func(s: Array) -> AABB: return s[1] * s[0].get_debug_mesh().get_aabb())
				if theirs.any(func(t: AABB) -> bool: return t.grow(-0.05).intersects(over)):
					bad.append(["in its way", b.reach, other.position])
			for slot: String in ["ground", "air"]:
				for at: Vector3 in l.spots(slot):
					var near := (at + Vector3.UP * (1.75 if slot == "ground" else 0.0)).clamp(room.position, room.end)
					if near.distance_to(at + Vector3.UP * (1.75 if slot == "ground" else 0.0)) < (1.3 if slot == "ground" else 2.5):
						bad.append(["comes in there", slot, at])
			if room.position.y < 4.0:
				var middle := Vector3(room.get_center().x, 0.0, room.get_center().z)
				var walks: Vector3 = NavigationServer3D.map_get_closest_point(map, middle)
				var high: Vector3 = NavigationServer3D.map_get_closest_point(map, middle + Vector3.UP * 30.0)
				if room.grow(0.5).has_point(walks) or room.grow(0.5).has_point(high):
					bad.append(["walked through", middle, walks, high])
	var air = AirPath.of(l)
	for i in air._star.get_point_ids():
		var at: Vector3 = air._star.get_point_position(i)
		if l._movers.any(func(b) -> bool: return b.rooms.any(func(r: AABB) -> bool: return r.has_point(at))):
			bad.append(["flown through", at])
			break
	_check("endless place: %s: four lifts and something else move while you fight, with room for all of it: no block in the way, no enemy comes in there, none plans a way through" % name_,
		lifts == 4 and l._movers.size() > 4 and bad.is_empty(), [lifts, l._movers.size(), bad.slice(0, 4)])


# You on what moves while you fight: it carries you up and down, a jump off a rising one is higher, the hook holds on, and as the place changes a
# lift that's up there is gone like the rest.
func _endless_lift_checks(player, l) -> void:
	var cross: int = range(l.layouts.size()).filter(func(i: int) -> bool: return l.title(i) == "crossing")[0]
	var two: int = range(l.layouts.size()).filter(func(i: int) -> bool: return l.title(i) == "two_walls")[0]
	l.change_to(cross, 0.1, 0.1)
	await _until(func() -> bool: return l.is_ready(), 600)
	var lift = l._movers.filter(func(b) -> bool: return b.moves.offset.y > 30.0 and b.moves.delay < 0.1)[0]
	var on := Vector3(lift.position.x, lift.position.y + 0.1, lift.position.z)
	_put(player, on)
	await _until(func() -> bool: return player.is_on_floor(), 60)
	var low: float = player.global_position.y
	var high := low
	var off := 0      # ticks in the air on the way
	var apart := 0.0  # your feet from its top
	for i in 13 * 60:   # (up, a rest, down again)
		await physics_frame
		high = maxf(high, player.global_position.y)
		off += 0 if player.is_on_floor() else 1
		apart = maxf(apart, absf(player.global_position.y - lift.global_position.y))
	_check("endless place: a lift takes you up to 36 metres and down again, your feet on it all the way", low < 3.0 and high > 35.8 and off < 4 and apart < 0.35, [low, high, off, apart])
	await _until(func() -> bool: return lift.step.y * 60.0 > 7.0, 900)
	var goes: float = lift.step.y * 60.0
	var stood: bool = player.is_on_floor()
	Input.action_press("jump")
	var up := -99.0
	for i in 4:
		await physics_frame
		up = maxf(up, player.velocity.y)
	Input.action_release("jump")
	_check("endless place: a jump off a lift that rises takes its speed with it", stood and goes > 7.0 and up > player.jump_velocity + goes * 0.6, [stood, goes, up, player.jump_velocity])
	# Up there as the place changes: it's gone, you fall, in one piece.
	_put(player, Vector3(lift.position.x, lift.position.y + 0.1, lift.position.z))
	await _until(func() -> bool: return lift.position.y > 34.0 and player.is_on_floor(), 900)
	var was_up: float = player.global_position.y
	l.change_to(two, 1.0, 0.5)
	await _until(func() -> bool: return l.now == two and not l.moving(), 400)
	var gone: bool = not lift.visible and lift.collision_layer == 0 and l._blocks[cross].all(func(b) -> bool: return not b.visible)
	var hidden: bool = lift.position.y < -0.1
	await _until(func() -> bool: return player.is_on_floor(), 400)
	var at: Vector3 = player.global_position
	_check("endless place: a lift that's up as the place changes goes all the way back into the floor, and you fall in one piece", was_up > 33.0 and gone and hidden and at.y > -0.1 and at.y < 30.0, [was_up, gone, hidden, lift.position, at])
	# The hook rides along on it, and the beam that turns takes you round.
	var rise = l._movers.filter(func(b) -> bool: return b.moves.offset.y > 30.0)[0]
	await _until(func() -> bool: return rise.position.y < 3.0 and rise.step.y > 0.0, 900)
	_put(player, Vector3(rise.position.x + 9.0, 0.1, rise.position.z + 4.0))
	await _until(func() -> bool: return rise.position.y > 12.0, 400)
	_aim_at(player, rise.position + Vector3(2.5, -3.0, 2.5))
	await _frames(2)
	player.grapple.press()
	var held: bool = await _until(func() -> bool: return player.grapple.state == player.grapple.HOOKED, 60)
	var holds = player.grapple.caught
	await _frames(4)
	var from: float = player.grapple.anchor.y
	var rose_from: float = rise.position.y
	await _frames(12)
	var with_it: float = player.grapple.anchor.y - from
	var rose: float = rise.position.y - rose_from
	player.grapple.release(false, &"test")
	_check("endless place: your hook holds on to a lift and goes with it", held and holds == rise and rose > 0.4 and absf(with_it - rose) < 0.25, [held, holds == rise, with_it, rose])
	var beam = l._movers.filter(func(b) -> bool: return b.moves.kind == LevelMover.Kind.SPIN)[0]
	_put(player, beam.global_transform * Vector3(12, 1.6, 0))
	await _until(func() -> bool: return player.is_on_floor(), 60)
	var began: Vector3 = beam.global_transform.affine_inverse() * player.global_position
	var turned: float = beam.rotation.y
	await _frames(240)
	var now_at: Vector3 = beam.global_transform.affine_inverse() * player.global_position
	_check("endless place: the beam under the ceiling turns, and takes you round with it", absf(wrapf(beam.rotation.y - turned, -PI, PI)) > 0.8 and now_at.distance_to(began) < 0.6 and player.is_on_floor(), [beam.rotation.y - turned, began, now_at])
	# How fast, and off. With friends they keep to the leader's, without a jump.
	var runs: Array = []
	for fast: float in [0.0, 2.0]:
		l.change_to(cross, 0.1, 0.1, fast, 3.0)
		await _until(func() -> bool: return l.is_ready(), 600)
		var then: float = l.run
		await _frames(60)
		runs.append([then, l.run - then])
		runs[-1].append(l._blocks[cross].filter(func(b) -> bool: return b.moves != null and b.visible).size())
	_check("endless place: Parts Move off: none of them are there; twice as fast: twice as fast; somebody who comes in halfway finds them where they are",
		runs[0][2] == 0 and l._blocks[cross].size() - l._movers.size() > 12 and runs[1][2] == 8 and absf(runs[1][1] - 2.0) < 0.05 and absf(runs[1][0] - 3.0) < 0.2, runs)
	l.change_to(two, 0.1, 0.1)
	await _until(func() -> bool: return l.is_ready(), 600)
	var ahead: float = l.run + 1.0
	var most := 0.0
	for i in 180:
		ahead += 1.0 / 60.0
		l.goes_by(ahead)
		var before: float = l.run
		await physics_frame
		most = maxf(most, l.run - before)
	var left: float = ahead - l.run
	for i in 120:   # (and one that's ahead waits)
		l.goes_by(l.run - 1.0)
		await physics_frame
		most = maxf(most, 0.0)
	var waits: float = l.run
	l.goes_by(l.run - 1.0)
	await _frames(10)
	_check("endless place: with friends the parts that move catch up with the leader's, quickly and without a jump, and never go back", absf(left) < 0.05 and most < 3.05 / 60.0 and l.run >= waits and l.run - waits < 0.02, [left, most, l.run - waits])
	# A friend on a lift, seen where they were a moment ago, is put on it where it is now; one in the air over it isn't.
	l._run_there = -1.0
	var ride = l._movers.filter(func(b) -> bool: return b.moves.offset.y > 30.0)[0]
	await _until(func() -> bool: return ride.step.y * 60.0 > 6.0 and ride.position.y > 8.0, 900)
	var then_at: float = ride.position.y
	var run_then: float = l.run
	await _frames(9)
	var by: Vector3 = l.gone_since(Vector3(ride.position.x + 2.0, then_at + 0.02, ride.position.z), l.run - run_then)
	var none: Vector3 = l.gone_since(Vector3(ride.position.x + 2.0, then_at + 1.2, ride.position.z), l.run - run_then)
	_check("endless place: a friend who rides a lift is drawn on it, not in it or over it; one who jumps off is where they are", absf(by.y - (ride.position.y - then_at)) < 0.03 and by.y > 0.8 and none == Vector3.ZERO, [by, ride.position.y - then_at, none])
	await _rides_with_a_friend(l, ride)


# A friend rides a lift, and their game stands still for a moment again and again (a kill, a parry): you see them on it all the way.
func _rides_with_a_friend(l, ride) -> void:
	var net = root.get_node("Net")
	var w = load("res://scripts/net/net_waves.gd").new()
	root.add_child(w)
	w._in_it = true
	await _until(func() -> bool: return ride.step.y > 0.0 and ride.position.y < 4.0, 1200)
	var theirs: float = l.run     # (how long the lifts have moved in their game)
	var sent: Array = []          # (on its way: [when it's here, how they are, the packet])
	var off := 0.0
	var fastest := 0.0
	var frozen := 0
	for i in 260:
		await physics_frame
		var still: bool = i > 60 and i % 40 < 9
		frozen += 1 if still else 0
		theirs += 0.0 if still else minf(3.0 / 60.0, 1.0 / 60.0 + maxf(l.run - theirs - 1.0 / 60.0, 0.0))   # (and then they catch up)
		if i % 2 == 0:
			var out := StreamPeerBuffer.new()
			out.put_double(NetTracks.now())
			out.put_float(theirs)
			var there: Vector3 = (ride._place * ride.moves.pose(ride.moves.delay + theirs)).origin
			sent.append([i + 3, [NetTracks.now(), l.to_global(there + Vector3(1.0, 0.02, 0.0)), 0.0, 0.0], out.data_array])
		while not sent.is_empty() and sent[0][0] <= i:
			var p: Array = sent.pop_front()
			net.tracks.file("pal", 5, p[1])
			w._read(5, p[2])
		if i > 40:
			var seen: Array = w.on_what_moves(net.tracks.sample("pal", 5), 5, 5)
			if i > 60:   # (by now they're on it)
				off = maxf(off, absf(l.to_local(seen[1]).y - 0.02 - ride.position.y))
			fastest = maxf(fastest, absf(ride.step.y) * 60.0)
	_check("endless place: a friend on a lift whose game stands still for a moment (a kill, a parry) stays on it as you see them", frozen > 30 and fastest > 8.0 and off < 0.15, [frozen, fastest, off])
	# An enemy that gets on one is put on it as quickly at any frame rate: it's asked about every tick, not every frame.
	await _until(func() -> bool: return ride.step.y * 60.0 > 6.0, 1200)
	var ticks: int = Engine.physics_ticks_per_second
	for i in 32:
		if i == 20:
			Engine.physics_ticks_per_second = 240
		await physics_frame
		var out := StreamPeerBuffer.new()
		out.put_double(NetTracks.now())
		out.put_float(l.run)
		w._read(5, out.data_array)
		if i >= 20:
			w.on_what_moves([NetTracks.now(), l.to_global((ride._place * ride.moves.pose(ride.moves.delay + l.run - net.tracks.delay)).origin + Vector3(1.0, 0.02, 0.0)), 0.0, 0.0], 5, "foe")
	var on_it: float = w._on_it.get("foe", [Vector3.ZERO, 0.0])[1]
	Engine.physics_ticks_per_second = ticks
	_check("endless place: an enemy that gets on a lift is put on it as quickly at any frame rate", absf(on_it - (1.0 - exp(-w.FEET_EASE * 12.0 / 240.0))) < 0.05, on_it)
	w._forget()
	net.tracks.forget("pal")
	net.tracks._offsets.erase(5)
	w.queue_free()


# You on the blocks as they come and go: up with them, never stuck in one or under the floor, the hook lets go of one that's gone.
func _endless_ride_checks(player, l) -> void:
	var two: int = range(l.layouts.size()).filter(func(i: int) -> bool: return l.title(i) == "two_walls")[0]
	var stairs: int = range(l.layouts.size()).filter(func(i: int) -> bool: return l.title(i) == "staircase")[0]
	var ends: Array = []
	for at: Vector3 in [Vector3(14, 0.1, 14), Vector3(14, 0.1, 10), Vector3(-14, 0.1, -14), Vector3(0, 0.1, -14), Vector3(14, 0.1, -14)]:
		if l.now != two:
			l.change_to(two, 0.1, 0.1)
			await _until(func() -> bool: return l.is_ready(), 600)
		l.change_to(stairs, 0.05, 1.5)
		_put(player, at)
		await _until(func() -> bool: return l.now == stairs and not l.moving(), 600)
		await _until(func() -> bool: return player.is_on_floor(), 300)
		await _frames(10)
		ends.append(player.global_position.y)
	_check("endless place: a block that comes up under you takes you up with it", ends[0] > 15.9 and ends[2] > 7.9 and ends[4] > 3.9 and ends.all(func(y: float) -> bool: return y > -0.1), ends)
	# On what goes into the ceiling or a wall with you on it, or in the way of what comes: slow or fast, you stay in the hall, and end up standing.
	var bad: Array = []
	var rode := 0.0
	for speed: float in [1.0, 0.3]:
		for at: Vector3 in [Vector3(3.5, 12.6, -22), Vector3(22, 20.1, 19), Vector3(31, 12.1, 5), Vector3(-34, 12.1, -8), Vector3(35.3, 0.1, 18), Vector3(35.3, 0.1, 5), Vector3(0, 0.1, -35.4), Vector3(0, 0.1, 0)]:
			l.change_to(two, 0.1, 0.1)
			await _until(func() -> bool: return l.is_ready(), 600)
			_put(player, at)
			await _until(func() -> bool: return player.is_on_floor(), 60)
			var stood: bool = absf(player.global_position.y - at.y) < 0.3
			l.change_to(stairs, speed, speed)
			var out := false
			for i in 60 + int(speed * 130.0):
				await physics_frame
				var pos: Vector3 = player.global_position
				rode = maxf(rode, pos.y)
				out = out or pos.y > 46.6 or pos.y < -0.4 or absf(pos.x) > 36.0 or absf(pos.z) > 36.0
			var down: bool = await _until(func() -> bool: return player.is_on_floor(), 300)
			if not stood or out or not down or not l._air_to_you.is_empty() or l.moving():
				bad.append([speed, at, stood, out, down, player.global_position, l._air_to_you.size()])
	_check("endless place: no block can push you out of the hall, through its floor, or hold you", bad.is_empty() and rode > 20.0, [bad, rode])
	# On one that sinks: a jump off it is a whole jump. What was left on it goes with it; a hook that last held somebody who's gone is no trouble.
	l.change_to(stairs, 0.1, 0.1)
	await _until(func() -> bool: return l.is_ready(), 600)
	var tower: Vector3 = Vector3(14, 16.1, 14)
	_put(player, tower)
	await _until(func() -> bool: return player.is_on_floor(), 60)
	var under: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(tower + Vector3.UP, tower + Vector3.DOWN * 2.0, 1))
	var mouth = load("res://scenes/enemies/deepmouth.tscn").instantiate()
	mouth.brain_on = false
	root.add_child(mouth)
	mouth.place_at(tower + Vector3(1.5, 0, 0))
	await _frames(3)
	mouth.health.take_damage(99999.0, tower, false)
	root.get_node("Fx").bullet_hole(under["position"], under["normal"], under["collider"])
	await _until(func() -> bool: return not root.find_children("*", "DeepmouthRemains", true, false).is_empty(), 200)
	var remains: Array = root.find_children("*", "DeepmouthRemains", true, false)
	var hole = root.get_node("Fx").shots.holes.back()
	var on_block: bool = not remains.is_empty() and remains[0].get_parent() == under["collider"] and hole.get_parent() == under["collider"]
	var somebody := Node3D.new()
	root.add_child(somebody)
	player.grapple.caught = somebody
	somebody.free()
	l.change_to(two, 1.0, 0.1)
	await _until(func() -> bool: return under["collider"].out < 0.55, 120)
	var sinks: float = under["collider"].step.y * 60.0
	var rode_it: bool = player.is_on_floor()
	Input.action_press("jump")
	var up := -99.0
	for i in 4:
		await physics_frame
		up = maxf(up, player.velocity.y)
	Input.action_release("jump")
	_check("endless place: a jump off a block that sinks is a whole jump", rode_it and sinks < -10.0 and up > player.jump_velocity * 0.9, [rode_it, sinks, up, player.jump_velocity])
	await _until(func() -> bool: return l.now == two and not l.moving(), 200)
	await _frames(3)
	_check("endless place: holes and what's left of the dead go with the block they're on", on_block and not is_instance_valid(hole) and not is_instance_valid(remains[0]), [on_block, remains.size()])
	l.change_to(stairs, 0.1, 0.1)
	await _until(func() -> bool: return l.is_ready(), 600)
	# The hook in a block that goes: it lets go once the block is gone.
	_put(player, Vector3(12, 0.1, 0))
	await _frames(20)
	_aim_at(player, Vector3(2.0, 14, 0))
	await _frames(2)
	player.grapple.press()
	var held: bool = await _until(func() -> bool: return player.grapple.state == player.grapple.HOOKED and player.grapple.caught != null, 60)
	var on = player.grapple.caught
	l.change_to(two, 0.1, 0.1)
	await _until(func() -> bool: return l.now == two and not l.moving(), 200)
	await _frames(2)
	_check("endless place: your hook lets go of a block that's gone", held and on in l._blocks[stairs] and player.grapple.state != player.grapple.HOOKED, [held, on, player.grapple.state])


# ---------------------------------------------------------------- on paper, and in the Lab

func _endless_waves_checks() -> void:
	var plan = load(PLAN)
	var rules = load("res://scripts/enemies/endless/endless_rules.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong: Array = []
	var points: Array = []
	var sizes: Array = []
	for n in range(1, 31):
		var p: float = rules.points(n)
		points.append(p)
		var size := 0
		var cheapest: float = plan.enemies.filter(func(e) -> bool: return e.from_wave <= n).map(func(e) -> float: return e.price).min()
		for k in 20:
			var who: Array = plan.pick(n, p, rng)
			size += who.size()
			var cost: float = who.reduce(func(s: float, e) -> float: return s + e.price, 0.0)
			if cost > p + 0.01 and n > 1 and cost - p > 8.0:
				wrong.append([n, "costs too much", cost, p])
			if p - cost >= cheapest and who.size() > 0:
				wrong.append([n, "points left", cost, p])
			if who.any(func(e) -> bool: return e.from_wave > n):
				wrong.append([n, "too early"])
			if who.all(func(e) -> bool: return e.needs_others):
				wrong.append([n, "only ones that need others"])
			for e in plan.enemies:
				if e.from_wave == n and n > 1 and not who.has(e):
					wrong.append([n, "a new one isn't there", e.scene.resource_path])
		sizes.append(size / 20.0)
	var grows := range(1, points.size()).all(func(i: int) -> bool: return points[i] > points[i - 1])
	_check("endless waves: each has more points than the last, spent to the end every time; a new enemy is there in its first wave; the Winch never alone",
		wrong.is_empty() and grows and sizes[0] < 3.0 and sizes[19] > 20.0, [wrong.slice(0, 5), sizes])
	var shares: Array = []
	for more: float in [1.0, 0.5, 0.0]:
		rules.more_per_friend = more
		shares.append([1, 2, 3, 4].map(func(players: int) -> float: return rules.points(9, players) / points[8]))
	_check("endless waves: each friend brings as many enemies again as you get alone, or half as many, or none (More For Each Friend); alone it changes nothing",
		shares == [[1.0, 2.0, 3.0, 4.0], [1.0, 1.5, 2.0, 2.5], [1.0, 1.0, 1.0, 1.0]] and root.get_node("Net").waves.players() == 1, shares)
	rules.more_per_friend = 1.0
	var none: Array = WP.new().pick(3, 10.0, rng)
	_check("endless waves: a plan with nobody in it brings nobody", none.is_empty(), none.size())
	var kinds: Array = Array(DirAccess.get_files_at("res://resources/modes")) + Array(DirAccess.get_files_at("res://resources/lineups"))   # (a fight of their own, or in the hall you choose in)
	var strays: Array = plan.enemies.filter(func(e) -> bool: return not kinds.has(e.scene.resource_path.get_file().get_basename() + ".tres"))
	_check("endless waves: the eleven older enemies and the ten drawn ones are in it, each once", plan.enemies.size() == 21 and strays.is_empty()
		and plan.enemies.all(func(e) -> bool: return plan.enemies.filter(func(o) -> bool: return o.scene == e.scene).size() == 1), plan.enemies.size())
	# A pack: bought once, all of it comes, one after the other.
	var pack = plan.enemies.filter(func(e) -> bool: return e.how_many > 1)
	var bought: Array[WaveEnemy] = []
	bought.assign([plan.enemies[0], pack[0], plan.enemies[1]] if not pack.is_empty() else [])
	var come: Array = WP.each_of(bought)
	_check("endless waves: a pack is bought once and all of it comes, one after the other", not pack.is_empty() and come.size() == 2 + pack[0].how_many and come[0] == bought[0] and come[-1] == bought[2] and come.slice(1, -1).all(func(e) -> bool: return e == pack[0]), come.size())
	rules.free()
	# Its settings: in the Lab, each with its words, where the layout says.
	await _switch_mode(ENDLESS, 20)
	var lab = root.get_node("Lab")
	var s = lab.find_section("Endless mode")
	var bad: Array = []
	var props: Array = s.props.filter(func(p: Dictionary) -> bool: return not LabSection.is_heading(p)) if s != null else []
	if s != null:
		var font: Font = ThemeDB.fallback_font
		for p in props:
			var said: String = LabNames.of("Endless mode", p["name"])
			if lab.knob_doc("Endless mode", p["name"]).length() < 12 or font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 180.0:
				bad.append([p["name"], said])
	_check("endless: its settings are in the Lab (Enemies > Endless mode), each with a name that fits and a line that says what it does", props.size() == 18 and bad.is_empty(), [props.size(), bad])
	_check("endless: its settings off MAIN don't keep a boss's best time from being saved", s != null and not s.fight, [])
	var arena = lab.find_section("Arena")
	_check("endless: the arena shows no setting that does nothing here", arena != null and not arena.props.any(func(p) -> bool: return p["name"] in ["wave_gap", "hunts_after"]), [])
	await _mode_back(10)
