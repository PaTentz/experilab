extends "res://tests/helpers/suite.gd"
## Style meter (docs/style_meter.md).

const STYLE_RESULT := "res://scripts/combat/hit_result.gd"


func sections() -> Array:
	return [
		section("style", "The style meter: points for each move, ranks, the style book", func() -> void: await _style_checks(_p(), current_scene)),
		section("stylenumber", "The style meter: different things pay more, XXX, the points at the end of a fight", func() -> void: await _number_checks(_p(), current_scene)),
	]


func _style_checks(player, main) -> void:
	var m = player.style
	var keep := [m.on, m.multi_kill_window, player.invulnerable, player.health]
	var different: bool = m.different_on
	m.different_on = false   # (the meter's older rule, Freshness: the newer one has a section of its own)
	m.on = true
	player.invulnerable = false
	player.health = player.max_health
	m.reset()
	_style_found_all(m)   # (a throwaway style book with every move found: the other checks count exact points, no NEW! bonus)
	_style_book_checks(m)
	await _style_fight_checks(player, m)
	await _hit_name_checks(player, m)
	_style_unit_checks(player, m)
	_style_heal_checks(player, m)
	_style_fresh_checks(player, m)
	_style_record_checks(player, m)
	await _style_ui_checks(player, m, main)
	_style_new_checks(player, m)
	load(STYLE_FOUND).use_file(load(STYLE_FOUND).PATH)   # (back to the real one)
	m.on = keep[0]
	m.different_on = different
	m.multi_kill_window = keep[1]
	player.invulnerable = keep[2]
	player.health = keep[3]
	m.reset()


# ---------------------------------------------------------------- different things pay more, XXX, the end of a fight

class BossPause extends FightArena:
	func has_boss() -> bool:
		return true


func _number_checks(player, main) -> void:
	var m = player.style
	var keep := [m.on, m.different_on, m.multi_kill_window, player.invulnerable, player.health, player.buttons.always_read]
	m.on = true
	m.different_on = true
	player.invulnerable = false
	player.health = player.max_health
	m.reset()
	_style_found_all(m)
	_number_row_checks(player, m)
	_cut_bullet_checks(player, m)
	_number_kill_checks(player, m)
	_number_score_checks(player, m, main)
	await _malfunction_checks(player, m, main)
	load(STYLE_FOUND).use_file(load(STYLE_FOUND).PATH)
	m.on = keep[0]
	m.different_on = keep[1]
	m.multi_kill_window = keep[2]
	player.invulnerable = keep[3]
	player.health = keep[4]
	player.buttons.always_read = keep[5]
	m.reset()


## A hit of yours that lands: `what` = "sword/slash" (a weapon's action) or a kind of hit ("slam"). `f`: on whom. The points it gave.
func _lands(m, player, what: String, damage := 0.0, killed := false, f = null, moves := 0, crit := false) -> float:
	var h = load(STYLE_HIT).make(damage, Vector3.FORWARD, "test")
	h.by = player
	h.at = player.global_position + Vector3(0, 0, -10)
	h.moves = moves if moves != 0 else 1   # (on the ground, unless it says so)
	if what.contains("/"):
		h.weapon = load("res://resources/weapons/%s/%s_weapon.tres" % [what.get_slice("/", 0), what.get_slice("/", 0)])
		h.action = StringName(what.get_slice("/", 1))
		h.kind = &"hit"
	else:
		h.kind = StringName(what)
	var r = load(STYLE_RESULT).new()
	r.damage = damage
	r.killed = killed
	r.crit = crit
	var before: float = m.points
	m._on_fighter_hit(h, r, f)
	return m.points - before


func _number_row_checks(player, m) -> void:
	var land := func(what: String) -> float:
		m._clock += 1.0
		_lands(m, player, what)
		return m.number()
	m.reset()
	var same := [land.call("sword/slash"), land.call("sword/slash"), land.call("sword/slash")]
	var up := [land.call("shotgun/fire"), land.call("shotgun/hold"), land.call("slam"), land.call("hook")]
	var most: float = land.call("punch")
	var sinks := []
	for i in 6:
		sinks.append(land.call("sword/slash"))
	_check("style number: the same thing over and over stays x1; each different one adds a half (x1.5, x2, x2.5, x3) and x3 is the most; going back to only one lets it sink to x1 by itself",
		same == [1.0, 1.0, 1.0] and up == [1.5, 2.0, 2.5, 3.0] and most == 3.0 and sinks[-1] == 1.0 and sinks[0] > sinks[-2], [same, up, most, sinks])
	# A guard (and what it sends back: the same thing) counts, and pushes nothing out however often; a dodge counts.
	m.reset()
	m._since_fight = 0.0
	for what: String in ["shotgun/fire", "sword/slash", "slam"]:
		land.call(what)
	var before_guards: float = m.number()
	for i in 12:
		m._clock += 1.0
		m.event("perfect_guard")
		_lands(m, player, "parry", 5.0)
	var guards: float = m.number()
	m._clock += 1.0
	m.event("perfect_dodge")
	var dodge: float = m.number()
	_check("style number: guards and the blows they send back are one thing, and never push the others out (12 of them: x2 -> x2.5 and it stays); a perfect dodge is a thing of its own",
		before_guards == 2.0 and guards == 2.5 and dodge == 3.0, [before_guards, guards, dodge, m.row])
	# One blow through many is one thing; nothing landing for a while takes the number away.
	m.reset()
	for i in 5:
		_lands(m, player, "slam", 1.0)
	var one_blow: bool = m.row.size() == 1
	_lands(m, player, "sword/slash", 1.0)
	var two: float = m.number()
	m._quiet = 0.0
	m._since_fight = 0.0
	_style_tick(m, m.quiet_time - 0.1)
	var holds: float = m.number()
	_style_tick(m, 0.2)
	_check("style number: one swing through five is one thing; it holds while things land and is gone after Time Until Fast Drain with nothing",
		one_blow and two == 1.5 and holds == 1.5 and m.number() == 1.0 and m.row.is_empty(), [one_blow, two, holds, m.number()])
	# What it does: damage and moves pay that many times as much; freshness is out; plain hits pay for how you move.
	m.reset()
	var first := _lands(m, player, "sword/slash", 10.0)
	var second := _lands(m, player, "shotgun/fire", 10.0)
	m._since_fight = 0.0
	var p0: float = m.points
	m.event("riposte")
	var move: float = m.points - p0
	m.reset()
	var on_wall := _lands(m, player, "sword/slash", 10.0, false, null, 2048)
	m.reset()
	m.wear["sword/slash"] = 6.5
	var worn := _lands(m, player, "sword/slash", 10.0)
	_check("style number: 10 damage pays 20, as the second different thing 30, a riposte then 60; a plain hit off a wall pays x1.75; nothing wears out any more",
		is_equal_approx(first, 20.0) and is_equal_approx(second, 30.0) and is_equal_approx(move, 60.0) and is_equal_approx(on_wall, 35.0) and is_equal_approx(worn, 20.0),
		[first, second, move, on_wall, worn])


## Your own bullet, cut in two (what two weapons do together): named once a cut, only when a half hits, and a thing of its own.
func _cut_bullet_checks(player, m) -> void:
	m.reset()
	m._since_fight = 0.0
	player.did.emit(&"bullet_cut")   # (cut, and nobody hit)
	var at_nothing: Array = [m.points, m.feed.size()]
	m._clock += 1.0
	_lands(m, player, "pistol/fire")
	_lands(m, player, "pistol/half")
	var paid: float = m.points   # (the second different thing: x1.5)
	m._clock += 0.05
	_lands(m, player, "sword/slash")   # (the blade lands between the halves)
	m._clock += 0.02
	_lands(m, player, "pistol/half")
	var said: Array = m.feed.map(func(e) -> String: return "%s x%d" % [e["text"], e["count"]])
	var number: float = m.number()
	m._clock += 1.0
	_lands(m, player, "pistol/half")
	_check("style: your own bullet cut in two: CUT BULLET, 60 points, once a cut however many halves hit, nothing for cutting at the air; shot, half and blade are three different things (x2)",
		at_nothing == [0.0, 0] and is_equal_approx(paid, 90.0) and said == ["CUT BULLET x1"] and number == 2.0 and m.feed.any(func(e) -> bool: return e["text"] == "CUT BULLET" and e["count"] == 2), [at_nothing, paid, said, number, m.feed])


func _number_kill_checks(player, m) -> void:
	var small = _spawn_fighter(player.global_position + Vector3(0, 0, -6), {"max_health": 4.0})
	var normal = _spawn_fighter(player.global_position + Vector3(3, 0, -6), {"max_health": 19.0})
	small.health.max_health = 4.0
	normal.health.max_health = 19.0
	m.multi_kill_window = 0.0
	m.reset()
	var a := _lands(m, player, "sword/slash", 20.0, true, small)   # (4 of the 20 was all it had: 8, and 50)
	m.reset()
	var b := _lands(m, player, "sword/slash", 19.0, true, normal)
	m.reset()
	var head := _lands(m, player, "sword/slash", 19.0, true, normal, 0, true)
	_check("style kills: a small one pays 50 and the 4 health it had (not the 20 of the cut), a normal one 150, on the head half as much again",
		is_equal_approx(a, 58.0) and is_equal_approx(b, 188.0) and is_equal_approx(head, 263.0), [a, b, head])
	m.multi_kill_window = 1.5
	m.reset()
	for i in 10:
		_lands(m, player, "slam", 0.0, true, small)
	var ten: float = m.points
	var said := 0
	for line: Dictionary in m.feed:
		if String(line["text"]).contains("MULTI KILL"):
			said += int(line["count"])
	_check("style kills: one slam through ten small ones is one SLAM and one MULTI KILL, not nine: 620 points, a B", said == 1 and is_equal_approx(ten, 620.0) and m.letter() == "B", [said, ten, m.feed])
	small.queue_free()
	normal.queue_free()
	m.reset()


# The end of a fight: its points by where they came from, the health you lost taken off, one letter by what that fight asks.
func _number_score_checks(player, m, main) -> void:
	var FS = load("res://scripts/style/fight_score.gd")
	m.reset()
	m.multi_kill_window = 0.0
	_lands(m, player, "sword/slash", 100.0)                 # 200 damage
	_lands(m, player, "shotgun/fire", 100.0, true)          # 200 + 150 kill, x1.5: 175 for being different
	m._since_fight = 0.0
	m.event("riposte")                                      # 40, x1.5: 20
	m._on_hurt(50.0)
	var s = FS.make(m, "blade_arena")
	var lines := {}
	var total := 0
	for l: Array in s.lines:
		lines[l[0]] = l[1]
		total += l[1]
	var kept: bool = is_equal_approx(float(m.fight["score"]), 200.0 + 350.0 * 1.5 + 60.0)
	_check("fight score: kills 150, damage 400, moves 40, different things 195, hits you took -100: the sum is what they add up to (685), and without the hits exactly the style points you earned",
		lines == {"KILLS": 150, "DAMAGE": 400, "MOVES": 40, "DIFFERENT THINGS": 195, "HITS YOU TOOK": -100} and s.sum == total and s.sum == 685 and kept, [lines, s.sum, m.fight])
	var quick = FS.make(m, "blade_arena", 100.0)
	var slow = FS.make(m, "blade_arena", 480.0)
	m._on_hurt(100000.0)
	var none = FS.make(m, "blade_arena")
	_check("fight score: a win adds points for how fast it was (all of them in time, half at twice the time); hits never take it below 0; 685 is a C with the Blade; numbers are written 12,400",
		quick.sum == 1685 and slow.sum == 1185 and none.sum == 0 and none.letter == "D" and s.letter == "C" and quick.letter == "B" and FS.written(12400) == "12,400" and FS.written(-450) == "-450",
		[quick.sum, slow.sum, none.sum, s.letter, quick.letter])
	m.fight["hurt"] = 0.0
	m._health_was = 30.0
	var health: float = player.health
	player.health = 0.0
	m._on_hurt(500.0)   # (your last blow, far more than you had)
	player.health = health
	_check("fight score: the blow that kills you counts only the health you still had (30, not 500)", is_equal_approx(m.fight["hurt"], 30.0), m.fight["hurt"])
	var rec := {}
	var FR = load("res://scripts/enemies/arena/fight_records.gd")
	FR.add_sum(rec, quick)
	FR.add_sum(rec, slow)
	var ui = get_first_node_in_group("fight_ui")
	var end = ui.end_screen
	end._score(slow, rec, 1.5)
	var row = end.get_node("%ScoreLines")
	var half: bool = row.get_child(0).modulate.a == 1.0 and is_equal_approx(row.get_child(1).modulate.a, 0.5) and row.get_child(2).modulate.a == 0.0 \
		and end.get_node("%Grade").modulate.a == 0.0
	end._score(slow, rec, INF)
	var whole: bool = end.get_node("%Sum").text == "1,185" and end.get_node("%Grade").modulate.a == 1.0 and end.get_node("%Grade").text == slow.letter
	var best: String = end.get_node("%SumBest").text
	_check("fight score on the end screen: after a win its lines come one by one and the letter last; the sum and your best are there",
		half and whole and best == "best 1,685  B", [half, whole, best, end.get_node("%Sum").text])
	# A boss down between two phases for longer than Fight Linger: still the same fight. Beaten: the next thing starts a new one.
	var was = player.fight
	var pause := BossPause.new()
	player.fight = pause
	m.reset()
	_lands(m, player, "sword/slash", 100.0)
	_style_tick(m, m.fight_linger + 2.0)
	var out_of_it: bool = not m.in_fight()
	_lands(m, player, "sword/slash", 100.0)
	var both: float = m.fight["from"]["damage"]
	pause.won = true
	_style_tick(m, m.fight_linger + 2.0)
	_lands(m, player, "sword/slash", 100.0)
	_check("fight score: a pause between a boss's phases doesn't start the count again (200 + 200); after he's beaten the next fight does",
		out_of_it and is_equal_approx(both, 400.0) and is_equal_approx(m.fight["from"]["damage"], 200.0), [out_of_it, both, m.fight["from"]])
	player.fight = was
	pause.free()
	m.on = false
	var off = FS.of(main.get_node_or_null("nothing"), player)
	m.on = true
	_check("fight score: none without a fight", off == null)
	m.reset()


# XXX: full past X = ready, only while at X; the key lets it out; holding the blade's attack takes her from one to the next far apart; a blow
# costs no rank; it runs out by itself, still at X.
func _malfunction_checks(player, m, main) -> void:
	var x = player.malfunction
	var home: Vector3 = player.global_position
	var at := Vector3(-900, 0, 1700)
	var floor_box := _test_box(at + Vector3(0, -0.5, 0), Vector3(90, 1, 90))
	var hud = main.get_node("UI/StyleMeter")
	var top: int = m.book.ranks.size() - 1
	player.invulnerable = true
	_put(player, at)
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	m.reset()
	m.points = m.book.ranks[top].points + 10.0
	m._since_fight = 0.0
	m._update_rank(false)
	await _frames(2)
	var not_yet: bool = not x.ready_now and m.progress() == 1.0
	m.add_points(m._cap())
	await _frames(2)
	var ready: bool = x.ready_now and hud.showing()["key"] == Keys_name()
	m.points = m.book.ranks[top].points - 5.0
	m._update_rank(false)
	await _frames(2)
	var gone: bool = not x.ready_now
	_check("XXX: at X nothing shows till it's full past X; then she's ready and the key is shown (never done before); drop out of X and it's gone",
		not_yet and ready and gone, [not_yet, ready, gone, x.over_points])
	# Out.
	var crowd := []
	for i in 4:   # (12 m from each other, all in view)
		var f = _spawn_fighter(at + Vector3(-18.0 + 12.0 * i, 0.05, -13.0 - 2.0 * (i % 2)), {"max_health": 100000.0})
		crowd.append(f)
	await _frames(3)
	m._hook_fighters()
	var hit := {}
	for f in crowd:
		f.hit_taken.connect(func(_h, _r) -> void: hit[f] = int(hit.get(f, 0)) + 1)
	m.add_points(m._cap())
	m._update_rank(false)
	await _frames(2)
	player.buttons.always_read = true
	Input.action_press("throw")
	await _frames(2)
	Input.action_release("throw")
	var on: bool = x.active and hud.showing()["shown_letter"] == "XXX" and hud.showing()["key"] == "" and not x.ready_now
	var from: Vector3 = player.global_position
	await _frames(20)
	var was_left: float = x.left
	x.left = x.lasts * 0.4
	await _frames(20)
	on = on and x.share_left() < 0.45 and absf(hud.showing()["blood"] - x.share_left()) < 0.1   # (the blood in the letters is how much of it is left)
	x.left = was_left
	var stays: bool = player.global_position.distance_to(from) < 0.5   # (nothing held: she's yours)
	Input.action_press("fire")
	for f in [crowd[0], crowd[1], crowd[2], crowd[3]]:   # (you look from one to the next)
		var seen := int(hit.get(f, 0))
		await _until(func() -> bool:
			_aim_at(player, Combat_center(f))
			return int(hit.get(f, 0)) > seen, 200)
	Input.action_release("fire")
	var all_hit: bool = crowd.all(func(f) -> bool: return hit.has(f))
	await _until(func() -> bool: return not player.sword.swinging(), 60)
	var stopped: Vector3 = player.global_position
	await _frames(20)
	var lets_go: bool = Vector2(player.global_position.x - stopped.x, player.global_position.z - stopped.z).length() < 3.0
	var rank_before: float = m.points
	m._on_hurt(80.0)
	var no_cost: bool = m.points == rank_before
	_check("XXX: the letter says XXX; with nothing held she stands; holding the attack she throws herself at each one you look at, 12 m apart, and hits it; let go and she stops; a blow costs no rank",
		on and stays and all_hit and lets_go and no_cost, [on, stays, hit.size(), lets_go, no_cost])
	x.left = 0.05
	await _frames(10)
	var over: bool = not x.active and not x.ready_now and m.at_top() and m.number() == 1.0
	m.add_points(m._cap())
	await _frames(2)
	var no_key: bool = x.ready_now and hud.showing()["key"] == ""   # (you know it now)
	x.on = false
	await _frames(2)
	var off: bool = not x.ready_now and is_equal_approx(m._cap(), m.book.ranks[top].points * 1.25)
	x.on = true
	x.start()
	player.respawned.emit()
	_check("XXX: it runs out by itself: still at X, the number from x1 again; the key isn't shown again; switched off it never comes; a respawn ends it",
		over and no_key and off and not x.active, [over, no_key, off, x.active])
	for f in crowd:
		f.queue_free()
	floor_box.queue_free()
	_put(player, home)
	m.reset()


func Keys_name() -> String:
	return load("res://scripts/ui/keys.gd").name_of("throw")


# The book: 8 ranks D..X in order, every word starts with its letter, more points and faster drain
# going up; every move has an event and words; every modifier a word.
func _style_book_checks(m) -> void:
	var b = m.book
	var letters := []
	var words_ok := true
	var rising := true
	for i in b.ranks.size():
		var r = b.ranks[i]
		letters.append(r.letter)
		for w in r.words:
			words_ok = words_ok and String(w).begins_with(r.letter.substr(0, 1))
		words_ok = words_ok and not r.words.is_empty()
		if i > 0:
			rising = rising and r.points > b.ranks[i - 1].points and r.drain > b.ranks[i - 1].drain
	var moves_ok: bool = not b.moves.is_empty()
	for mv in b.moves:
		moves_ok = moves_ok and mv.event != "" and not mv.words.is_empty() and mv.points > 0.0
	var mods_ok: bool = not b.mods.is_empty()
	for d in b.mods:
		mods_ok = mods_ok and d.word != "" and d.mult >= 1.0
	_check("style: the book: ranks D C B A S SS SSS X, each word starts with its letter (the pure violence words), each needs more points and drains faster; every move has an event, words and points; every modifier a word",
		letters == ["D", "C", "B", "A", "S", "SS", "SSS", "X"] and words_ok and rising and moves_ok and mods_ok and b.ranks[0].words[0] == "DRIP",
		[letters, words_ok, rising, moves_ok, mods_ok])
	_style_event_check(b)


# In a real fight: hitting a test dummy gives points by damage (no feed line), killing it names
# KILL; outside a fight a perfect dodge counts for nothing; a reaction on it (shatter) is named.
func _style_fight_checks(player, m) -> void:
	await _frames(20)   # (no fight from earlier sections: past the linger)
	m._since_fight = 1.0e6
	m.reset()
	m.event("perfect_dodge")
	var outside: bool = m.points == 0.0 and m.feed.is_empty()
	var f = _spawn_fighter(player.global_position + Vector3(0, 0, -6))
	await _frames(3)
	f.target = player
	m._hook_fighters()
	var CB = _combat()
	CB.arm(null)
	var r = CB.strike(f, &"punch", 1.0, f.global_position + Vector3.UP * 0.9)
	var after_hit: float = m.points
	var hit_ok: bool = r != null and r.damage > 0.0 and is_equal_approx(after_hit, r.damage * m.points_per_damage * m.book.fresh_level(0.0).mult) and m.feed.is_empty()   # (a first punch: FRESH)
	var rd = load("res://resources/conditions/reactions/shatter.tres")
	f.conditions.reacted.emit(rd)
	var shattered: bool = not m.feed.is_empty() and String(m.feed[-1]["text"]).ends_with("SHATTERED")
	f.health.health = 0.05
	var before_kill: float = m.points
	var rk = CB.strike(f, &"punch", 1.0, f.global_position + Vector3.UP * 0.9)
	var killed: bool = rk != null and rk.killed and String(m.feed[-1]["text"]).ends_with("KILL") and m.points > before_kill + 50.0
	f.queue_free()
	await _hitstop_over()
	_check("style: outside a fight nothing counts; hitting a dummy gives points by damage (a first punch: FRESH x1.5) and no feed line; a shatter on it is named; the kill says KILL",
		outside and hit_ok and shattered and killed, [outside, hit_ok, after_hit, shattered, killed, m.feed])
	m.reset()


# The rules, on the meter directly: modifiers stack (ON THE WALL x1.75 from what you were doing
# when it left you; POINT BLANK only close), a headshot kill, MULTI KILL, the same line merging
# with a count, LAST SECOND never on the perfect dodge itself, rank up, a hit dropping as many
# ranks as its share of your health says, a perfect dodge (nothing taken) dropping nothing, drain
# faster when quiet or out of a fight, a respawn and the off switch.
func _style_unit_checks(player, m) -> void:
	var HI = load(STYLE_HIT)
	var HR = load(STYLE_RESULT)
	var hit := func(at: Vector3, moves := 0, kind := &"hit", killed := true, crit := false) -> void:
		var h = HI.make(10.0, Vector3.FORWARD, "test")
		h.by = player
		h.at = at
		h.kind = kind
		h.moves = moves
		var r = HR.new()
		r.killed = killed
		r.crit = crit
		m._on_fighter_hit(h, r)
	var far: Vector3 = player.global_position + Vector3(0, 0, -10)
	var near: Vector3 = player.global_position + Vector3(0, 0, -1)
	m.multi_kill_window = 0.0
	m.reset()
	hit.call(far, 2048)   # (wall-running when it left you)
	var wall_text := String(m.feed[-1]["text"])
	var wall_pts: float = m.feed[-1]["points"]
	m.reset()
	hit.call(near)
	var near_text := String(m.feed[-1]["text"])
	m.reset()
	hit.call(far, 0, &"hit", true, true)
	var head_text := String(m.feed[-1]["text"])
	m.reset()
	hit.call(far)
	hit.call(far)
	var merged: bool = m.feed.size() == 1 and int(m.feed[0]["count"]) == 2 and m.feed[0]["text"] == "KILL"
	m.multi_kill_window = 1.5
	m.reset()
	hit.call(far)
	hit.call(far)
	var multi_text := String(m.feed[-1]["text"])
	m.reset()
	hit.call(far, 0, &"hook", false)
	var hook_text := String(m.feed[-1]["text"]) if not m.feed.is_empty() else ""
	_check("style: modifiers stack and multiply (ON THE WALL from what you were doing when it left you: x1.75; POINT BLANK only close); HEADSHOT kill; repeats merge into one line x2; a second kill in time adds MULTI KILL; a hook punch is named even without a kill",
		wall_text == "ON THE WALL + KILL" and is_equal_approx(wall_pts, 60.0 * 1.75) and near_text == "POINT BLANK + KILL" and head_text == "HEADSHOT"
		and merged and multi_text == "KILL + MULTI KILL" and hook_text == "HOOK PUNCH",
		[wall_text, wall_pts, near_text, head_text, merged, multi_text, hook_text])
	# LAST SECOND: right after a perfect dodge a kill gets it, the dodge itself doesn't.
	m.reset()
	player.state.mark(&"perfect_dodge")
	hit.call(far)
	var last_kill := String(m.feed[-1]["text"])
	m._since_fight = 0.0
	m.event("perfect_dodge")
	var dodge_text := String(m.feed[-1]["text"])
	_check("style: LAST SECOND (just after a perfect dodge) goes on a kill, never on the perfect dodge itself",
		last_kill == "LAST SECOND + KILL" and dodge_text == "PERFECT DODGE", [last_kill, dodge_text])
	# Ranks: up, and a hit drops by its share of your health.
	m.reset()
	var ups := []
	var on_rank := func(r: int, up: bool, by_hit: bool) -> void: ups.append([r, up, by_hit])
	m.rank_changed.connect(on_rank)
	m.add_points(m.book.ranks[0].points + 1.0)
	var to_d: bool = m.letter() == "D" and m.rank_word == "DRIP" and ups.size() == 1 and ups[0] == [0, true, false]
	m.points = m._points_at(2.5)   # (halfway through B)
	m._update_rank(false)
	var hp: float = player.health
	player.take_hit(player.max_health * 0.25, Vector3.FORWARD, "test")   # a quarter of your health: one rank
	var pos_after: float = m._pos(m.points)
	var one_down: bool = absf(pos_after - 1.5) < 0.01 and m.letter() == "C" and ups[-1][2] == true
	var hp_lost: float = hp - player.health
	player.health = player.max_health
	var p_before: float = m.points
	m._on_hurt(0.0)   # (a perfect dodge: nothing taken)
	var dodge_keeps: bool = m.points == p_before
	m.rank_changed.disconnect(on_rank)
	_check("style: enough points make D (DRIP); a hit that takes a quarter of your health drops exactly one rank (B halfway -> C halfway); nothing taken drops nothing",
		to_d and one_down and dodge_keeps, [to_d, pos_after, hp_lost, one_down, dodge_keeps])
	# Drain: each rank its own speed, faster when quiet, faster out of a fight.
	m.points = m._points_at(4.5)   # (S)
	m._update_rank(false)
	m._since_fight = 0.0
	m._quiet = 0.0
	var s_drain: float = m.book.ranks[4].drain
	var p0: float = m.points
	m._since_fight = 0.0
	m._quiet = 0.0
	_style_tick(m, 0.5)
	var lost_fight: float = p0 - m.points
	p0 = m.points
	m._since_fight = 0.0
	m._quiet = 10.0
	_style_tick(m, 0.5)
	var lost_quiet: float = p0 - m.points
	p0 = m.points
	m._since_fight = 100.0
	m._quiet = 0.0
	_style_tick(m, 0.5)
	var lost_out: float = p0 - m.points
	_check("style: it drains at its rank's speed in a fight, three times as fast once you've gone quiet, and out of a fight",
		absf(lost_fight - s_drain * 0.5) < 0.01 and absf(lost_quiet - s_drain * 1.5) < 0.01 and absf(lost_out - s_drain * 1.5) < 0.01,
		[s_drain, lost_fight, lost_quiet, lost_out])
	# A respawn empties it; off counts nothing.
	m.add_points(500.0)
	hit.call(far)
	player.respawned.emit()
	var emptied: bool = m.points == 0.0 and m.rank == -1 and m.feed.is_empty()
	m.on = false
	m.add_points(500.0)
	hit.call(far)
	var off_nothing: bool = m.points == 0.0 and m.feed.is_empty()
	m.on = true
	_check("style: a respawn (after dying, a retry) empties it (points, rank, feed); switched off it counts nothing", emptied and off_nothing, [emptied, off_nothing])


## One drain step of `dt` seconds (the meter's own _process; with no fighter around it adds dt to
## the time since the fight, so the times set before it decide "in a fight" and "quiet").
func _style_tick(m, dt: float) -> void:
	m._process(dt)


# On screen: the letter, its word and the feed show, and only while the meter has something; the
# setting's knob hides it.
func _style_ui_checks(player, m, main) -> void:
	var ui = main.get_node("UI/StyleMeter")
	m.reset()
	await create_timer(0.5).timeout   # (a rank that just went fades out for 0.4 s)
	var empty_hidden: bool = not ui.showing()["visible"]
	m.add_points(m._points_at(3.2))
	m._since_fight = 0.0
	m.event("punch_parry")
	await _frames(2)
	var s: Dictionary = ui.showing()
	var shows: bool = s["visible"] and s["letter"] == "A" and s["word"] == "ANIMAL" and Array(s["feed"]).has("PARRY") and is_equal_approx(float(s["heals"]), 1.6)
	m.event("riposte")   # (the sword tells it when a riposte lands: weapons, the riposte check)
	await _frames(1)
	var riposte_line: bool = Array(ui.showing()["feed"]).has("RIPOSTE")
	ui.shown = false
	await _frames(1)
	var off_hidden: bool = not ui.showing()["visible"]
	ui.shown = true
	_check("style UI: nothing to show = hidden; with a rank it shows the letter (A), its word (ANIMAL), what it does to heals (x1.6) and the feed (PARRY, RIPOSTE); its 'shown' knob (the setting's twin) hides it",
		empty_hidden and shows and riposte_line and off_hidden, [empty_hidden, s, riposte_line, off_hidden])
	# The letter fills with blood, as far as you are to the next rank.
	var fill := func(pos: float) -> float:
		for i in 60:
			m.points = m._points_at(pos)
			m._update_rank(false)
			await _frames(1)
		return ui.showing()["blood"]
	var low: float = await fill.call(3.2)
	var high: float = await fill.call(3.8)
	m.points = m._points_at(4.02)
	m._update_rank(false)
	await _frames(1)
	var next_one: float = ui.showing()["blood"]   # (up: the next one starts empty)
	m.points = m._points_at(3.8)
	m._update_rank(false)
	await _frames(1)
	var dropped: float = ui.showing()["blood"]   # (down: the one before starts full, and sinks)
	var back: float = await fill.call(3.8)
	ui.blood_fills = false
	await _frames(1)
	var plain: float = ui.showing()["blood"]
	ui.blood_fills = true
	m.reset()
	await create_timer(0.5).timeout
	_check("style UI: the word fills with blood as far as you are to the next rank (a fifth, then four fifths), the next one starts empty, and it sinks again as you drop; switched off, or with no rank, there's none",
		absf(low - 0.2) < 0.03 and absf(high - 0.8) < 0.03 and next_one < 0.1 and dropped > 0.9 and absf(back - 0.8) < 0.03 and plain < 0.0 and ui.showing()["blood"] < 0.0,
		[low, high, next_one, dropped, back, plain, ui.showing()["blood"]])
	# The letter and its word are one: its first letter big. Two and three letters: a word for each, on each other.
	var written := {}
	for r in m.book.ranks.size():
		m.points = m._points_at(r + 0.5)
		m._update_rank(false)
		await _frames(1)
		var now: Dictionary = ui.showing()
		written[now["letter"]] = now["lines"] if now["shown_letter"] == now["letter"] else []
	var word: String = m.rank_word
	m.rank_word = "BONES"   # (a word that starts with another letter: the letter stands before it)
	var other: Array = ui.showing()["lines"]
	m.rank_word = word
	_check("style UI: the letter is the first of its own word (SLAUGHTER); SS and SSS are a line for each of their words; the big letters are always the rank",
		written.get("S") == ["SLAUGHTER"] and written.get("D") == ["DRIP"] and written.get("SS") == ["SKULL", "SPLITTER"] and written.get("SSS") == ["SUPERSONIC", "SKULL", "SMASHER"] and written.get("X") == ["X-TERMINATE"] and other == ["X BONES"],
		[written, other])
	m.reset()


# Step 2, the payoff: your rank multiplies the life good play gives back. No rank = normal; at B
# (x1.4) a parry's 10 gives 14; the flask isn't boosted; switched off = normal; rally at S (x1.8):
# 20 dealt wins back 18 instead of 10, still never more than you lost.
func _style_heal_checks(player, m) -> void:
	var heal = player.healing
	var keep := [heal.rally, heal.parry_heals, heal.hard_damage]
	heal.parry_heals = true
	heal.hard_damage = false
	heal.rally = true
	heal.clear()
	m.reset()
	player.health = 50.0
	var plain: float = heal.give(10.0, "parry")
	m.points = m._points_at(2.5)   # (B)
	m._update_rank(false)
	player.health = 50.0
	var at_b: float = heal.give(10.0, "parry")
	player.health = 50.0
	var flask: float = heal.give(10.0, "flask")
	m.boosts_heals = false
	player.health = 50.0
	var off: float = heal.give(10.0, "parry")
	m.boosts_heals = true
	# Rally at S.
	m.points = m._points_at(4.5)
	m._update_rank(false)
	player.health = player.max_health
	heal.clear()
	player.take_hit(30.0, Vector3.FORWARD, "test")
	m.points = m._points_at(4.5)   # (the hit dropped it: back to S for the check)
	m._update_rank(false)
	var r = load(STYLE_RESULT).new()
	r.damage = 10.0
	var hp0: float = player.health
	player.hit_confirmed.emit(r)
	var rally_s: float = player.health - hp0
	r.damage = 50.0
	player.hit_confirmed.emit(r)
	var capped: bool = is_equal_approx(player.health, player.max_health)
	player.health = player.max_health
	heal.clear()
	heal.rally = keep[0]
	heal.parry_heals = keep[1]
	heal.hard_damage = keep[2]
	m.reset()
	_check("style heals: no rank = normal (10); at B x1.4 a parry gives 14; the flask isn't boosted; switched off = normal; rally at S x1.8: a pistol shot (10) wins back 18 (not 10), never more than you lost",
		is_equal_approx(plain, 10.0) and is_equal_approx(at_b, 14.0) and is_equal_approx(flask, 10.0) and is_equal_approx(off, 10.0)
		and is_equal_approx(rally_s, 18.0) and capped, [plain, at_b, flask, off, rally_s, capped])


# Step 3, freshness: what you use wears out and pays less; using other things and time rest it.
# A shotgun's first hit is FRESH (x1.5); worn to STALE it pays half and its kill says STALE; DEAD
# pays nothing; the hook is its own thing (fresh); a sword hit rests the shotgun; time rests it;
# a weapon's two actions count apart; a parry spammed goes stale; off = x1; a respawn clears it.
func _style_fresh_checks(player, m) -> void:
	var HI = load(STYLE_HIT)
	var HR = load(STYLE_RESULT)
	var C = _combat()   # (by path: naming it would need the autoloads before they exist)
	var shotgun = load("res://resources/weapons/shotgun/shotgun_weapon.tres")
	var sword = load("res://resources/weapons/sword/sword_weapon.tres")
	var hit := func(dmg: float, kind := &"hit", killed := false) -> float:
		var h = HI.make(dmg, Vector3.FORWARD, "test")
		h.by = player
		h.at = player.global_position + Vector3(0, 0, -10)
		h.kind = kind
		h.weapon = C.now.weapon
		h.action = C.now.action
		var r = HR.new()
		r.damage = dmg / m.points_per_damage   # (the numbers below are points: 40 = two pistol shots' worth)
		r.killed = killed
		var p0: float = m.points
		m._on_fighter_hit(h, r)
		return m.points - p0
	m.multi_kill_window = 0.0
	m.reset()
	m._since_fight = 0.0
	C.arm(shotgun, &"fire")
	var first: float = hit.call(40.0)   # FRESH: 40 x1.5
	var worn_one: bool = is_equal_approx(float(m.wear.get("shotgun/fire", 0.0)), 40.0 / m.points_per_damage / m.damage_per_wear)
	m.wear["shotgun/fire"] = 4.0   # (STALE)
	var stale: float = hit.call(40.0, &"hit", true)   # 40 x0.5 + KILL 60 x0.5
	var stale_line: bool = not m.feed.is_empty() and m.feed[-1].get("tag", "") == "STALE"
	m.wear["shotgun/fire"] = 6.5   # (DEAD)
	var dead: float = hit.call(40.0)
	C.disarm()
	var hook: float = hit.call(20.0, &"hook")   # the hook is its own thing: fresh (20 x1.5 + HOOK PUNCH 50 x1.5)
	m.wear["shotgun/fire"] = 4.0
	C.arm(sword, &"slash")
	hit.call(80.0)   # one step of wear on the sword rests the shotgun by one
	C.disarm()
	var rested: bool = is_equal_approx(float(m.wear.get("shotgun/fire", 0.0)), 3.0)
	_style_tick(m, 2.0)
	var timed: bool = is_equal_approx(float(m.wear.get("shotgun/fire", 0.0)), 3.0 - 2.0 * m.rest_per_second)
	C.arm(shotgun, &"hold")
	var other_action: float = hit.call(40.0)   # its other action: its own wear, fresh
	C.disarm()
	# A parry over and over: FRESH, FRESH, USED, USED, then STALE (each adds a step of wear).
	m.reset()
	m._since_fight = 0.0
	var parries: Array = []
	for i in 5:
		var p0: float = m.points
		m.event("punch_parry")
		parries.append(m.points - p0)
	var parry_stale: bool = m.feed[-1].get("tag", "") == "STALE" and _style_ui_line_has(m, "STALE PARRY")
	m.fresh_on = false
	m.reset()
	m._since_fight = 0.0
	m.wear["shotgun/fire"] = 6.5
	C.arm(shotgun, &"fire")
	var off: float = hit.call(40.0)
	C.disarm()
	m.fresh_on = true
	m.wear["x/y"] = 3.0
	player.respawned.emit()
	var cleared: bool = m.wear.is_empty()
	m.reset()
	m.multi_kill_window = 1.5
	var pp := parries.map(func(v: float) -> int: return int(round(v)))
	_check("style freshness: a weapon's first hit FRESH x1.5 (40 -> 60), worn to STALE half with a STALE tag on the kill, DEAD nothing; the hook is its own (fresh); using the sword rests the shotgun; time rests it; a weapon's other action counts apart; a parry 5x: 60 60 40 40 20 (STALE); off = x1; a respawn clears it",
		is_equal_approx(first, 60.0) and worn_one and is_equal_approx(stale, 50.0) and stale_line and is_equal_approx(dead, 0.0)
		and is_equal_approx(hook, 105.0) and rested and timed and is_equal_approx(other_action, 60.0)
		and pp == [60, 60, 40, 40, 20] and parry_stale and is_equal_approx(off, 40.0) and cleared,
		[first, worn_one, stale, stale_line, dead, hook, rested, timed, other_action, pp, parry_stale, off, cleared])


func _style_ui_line_has(_m, text: String) -> bool:
	var ui = get_first_node_in_group("style_ui")
	return ui != null and Array(ui.showing()["feed"]).has(text)


# Step 4, records: the meter keeps this fight's numbers (score, best rank, time at it, time per
# rank, damage per thing, how often things went stale) through your death, and starts them again
# with the next fight; the arena's record keeps your best style here; the death screen's style
# line says it (and your best if it's higher); the run recording's run_end gets the summary.
func _style_record_checks(player, m) -> void:
	var C = _combat()
	var shotgun = load("res://resources/weapons/shotgun/shotgun_weapon.tres")
	var HI = load(STYLE_HIT)
	var HR = load(STYLE_RESULT)
	m.reset()
	m._since_fight = 0.0
	m.add_points(m._points_at(2.5))   # B, halfway
	var start_score: float = m.fight["score"]
	_style_tick(m, 1.0)
	m.wear["shotgun/fire"] = 3.0   # (USED: one more hit of 40 damage makes it STALE)
	var h = HI.make(40.0, Vector3.FORWARD, "test")
	h.by = player
	h.at = player.global_position + Vector3(0, 0, -10)
	h.weapon = shotgun
	h.action = &"fire"
	var r = HR.new()
	r.damage = 40.0
	m._on_fighter_hit(h, r)
	var s: Dictionary = m.fight_stats()
	var counted: bool = s["best_letter"] == "B" and is_equal_approx(float(s["rank_time"].get("B", 0.0)), 1.0) \
		and is_equal_approx(float(s["top_time"]), 1.0) and s["most_used"] == "shotgun/fire" \
		and is_equal_approx(float(s["used"]["shotgun/fire"]), 40.0) and int(s["went_stale"]) == 1 \
		and float(s["score"]) > start_score
	# Death: the meter empties, the fight's numbers stay (for the death screen).
	player.died.emit()
	var kept: bool = m.fight_stats()["best_letter"] == "B" and m.points == 0.0
	# The record and the screen's line.
	var rec := {}
	load("res://scripts/enemies/arena/fight_records.gd").add_style(rec)
	var recorded: bool = int(rec.get("best_style", -1)) == 2 and rec.get("best_style_letter", "") == "B" and float(rec.get("best_style_score", 0.0)) > 0.0
	rec["best_style"] = 5
	rec["best_style_letter"] = "SS"
	var ui = get_first_node_in_group("fight_ui")
	var line: Array = ui.end_screen.style_line(rec, player)
	var line_ok: bool = line.size() == 2 and String(line[0]).begins_with("B rank") and String(line[0]).ends_with("s at B") and line[1] == "best SS"
	rec["best_style"] = 1
	var no_best: bool = ui.end_screen.style_line(rec, player)[1] == ""
	# The recording's summary.
	var tel = root.get_node("Telemetry")
	var keep_p = tel._player if is_instance_valid(tel._player) else null
	tel._player = player
	var sum: Dictionary = tel.style_summary()
	tel._player = keep_p
	var summary_ok: bool = sum.get("best", "") == "B" and sum.get("most_used", "") == "shotgun/fire" and int(sum.get("went_stale", 0)) == 1 and sum.has("rank_time")
	# The next fight starts its numbers again (a fight that ended without a death too).
	m.reset()
	m._since_fight = 0.0
	m.add_points(50.0)
	_style_tick(m, 10.0)   # (out of the fight)
	m._since_fight = 0.0
	m.add_points(10.0)
	var fresh_fight: bool = is_equal_approx(float(m.fight["score"]), 10.0) and int(m.fight["went_stale"]) == 0
	m.reset()
	_check("style records: this fight's numbers (B, 1 s at it, shotgun used most, 1 went stale) stay through your death; the arena record keeps best style B; the death screen line says 'B rank ... s at B' and 'best SS' only when that's higher; run_end's summary has them; the next fight starts again",
		counted and kept and recorded and line_ok and no_best and summary_ok and fresh_fight,
		[counted, s, kept, recorded, rec, line, no_best, summary_ok, sum, fresh_fight])


# Step 5, the style book: a move done for the first time ever says NEW! and pays the bonus on top,
# once; it's saved (found again after a reload); the Codex's Style book page counts it and shows
# its name and points (hidden ones: ??? with how to do it); every move and modifier has a hint;
# the Heals page says health doesn't come back on its own.
func _style_new_checks(player, m) -> void:
	var SF = load(STYLE_FOUND)
	var CD = load("res://scripts/ui/codex_data.gd")
	_style_found_all(m, "slingshot")
	var total: int = m.book.moves.size()
	var before: String = CD.style_book_text()
	var counted_before: bool = before.contains("%d / %d found" % [total - 1, total]) and before.contains("???")
	m.reset()
	m._since_fight = 0.0
	var p0: float = m.points
	m.event("slingshot")
	var first: float = m.points - p0
	var tagged: bool = not m.feed.is_empty() and m.feed[-1].get("tag", "") == "NEW!"
	p0 = m.points
	m.event("slingshot")
	var second: float = m.points - p0
	SF.use_file(STYLE_FOUND_TMP)   # (forget it, read the file again: it was saved)
	var saved: bool = SF.is_found(&"slingshot")
	var after: String = CD.style_book_text()
	var counted_after: bool = after.contains("%d / %d found" % [total, total]) and after.contains("SLINGSHOT") and not after.contains("???")
	var hints := true
	for mv in m.book.moves:
		hints = hints and mv.hint != ""
	for d in m.book.mods:
		hints = hints and d.hint != ""
	var pages := {}
	for e in CD.entries():
		pages[e["title"]] = e["body"]
	var codex_ok: bool = pages.has("Style book") and pages.has("Style meter") and String(pages.get("Heals", "")).contains("not[/b] come back on its own")
	m.reset()
	_style_found_all(m)
	_check("style book: a first-ever SLINGSHOT says NEW! and pays 20 + 100, the next time 20; it's saved; the Codex's Style book goes from %d / %d found (???) to all found with its name; every move and modifier has a hint; Style pages are in the Codex and Heals says health doesn't come back on its own" % [total - 1, total],
		counted_before and is_equal_approx(first, 20.0 + m.new_bonus) and tagged and is_equal_approx(second, 20.0) and saved and counted_after and hints and codex_ok,
		[counted_before, first, tagged, second, saved, counted_after, hints, codex_ok])


# Every move in the book answers an event in the list the Inspector offers (StyleMoveDef.EVENTS), and that list is what
# the meter is really told: your named moments (Player.did) and what it says to itself (event(), moves_for()).
func _style_event_check(b) -> void:
	var MD = load("res://scripts/style/style_move_def.gd")
	var odd := []
	for mv in b.moves:
		if not MD.EVENTS.has(mv.event) or (mv.detail != "" and not MD.details_of(mv.event).has(mv.detail)):
			odd.append([mv.id, mv.event, mv.detail])
	var told := {}
	var paths := _files_in("res://scripts", ".gd", 300)
	var did_re := RegEx.create_from_string("\\bdid\\.emit\\(&\"([a-z_]+)\"")
	for path in paths:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not line.strip_edges().begins_with("#"):   # (a comment tells nothing)
				for found in did_re.search_all(line):
					told[found.get_string(1)] = true
	var moments := told.size()
	var own_re := RegEx.create_from_string("\\b(?:event|moves_for)\\(\"([a-z_]+)\"")
	for found in own_re.search_all(FileAccess.get_file_as_string("res://scripts/style/style_meter.gd")):
		told[found.get_string(1)] = true
	var missing: Array = told.keys().filter(func(e) -> bool: return not MD.EVENTS.has(e))
	var never: Array = MD.EVENTS.keys().filter(func(e) -> bool: return not told.has(e))
	_check("style: every move answers an event the meter hears, and the list of events is whole (nothing told that isn't in it, nothing in it that's never told)",
		odd.is_empty() and missing.is_empty() and never.is_empty() and moments > 10 and told.size() > moments, [odd, missing, never, moments, told.size()])


# A real hit of the sword says which of its moves it was: that's what the meter wears out and what rip it out looks for. A
# move that forgot would quietly share one freshness with all the others.
func _hit_name_checks(player, m) -> void:
	var home: Vector3 = player.global_position
	var at := Vector3(-900, 0, 1500)
	var floor_box := _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_put(player, at)
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var named := {}   # (the move -> what its hits said)
	for move: String in ["slash", "dash", "sweep", "plunge"]:
		_put(player, at + Vector3(0, 9.0 if move == "plunge" else 0.05, 0))
		player.rotation.y = 0.0
		player.head.rotation.x = -1.4 if move == "plunge" else 0.0
		var f = _spawn_fighter(at + Vector3(0, 0.05, -1.8), {"max_health": 100000.0})
		await _frames(3)
		m._hook_fighters()
		var said := []
		f.hit_taken.connect(func(h, _r) -> void:
			if h.weapon != null:   # (a plunge is a slam too: that one is nobody's weapon)
				said.append("%s/%s" % [h.weapon.id, h.action]))
		m.reset()
		match move:
			"dash":
				player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
			"sweep":
				player.sliding = true
		player.sword.slash()
		await _until(func() -> bool: return not said.is_empty(), 90)
		player.sliding = false
		named[move] = [said, m.fight_stats()["used"].keys().filter(func(thing: String) -> bool: return thing != "slam")]
		f.queue_free()
		await _hitstop_over()
		await _frames(50)   # (the move over, its combo lapsed)
	floor_box.queue_free()
	_put(player, home)
	m.reset()
	_check("a sword hit says which move it was, and the style meter wears that one: a slash, a dash cut, a slide sweep, a plunge",
		named.keys().all(func(k: String) -> bool: return named[k][0] == ["sword/" + k] and named[k][1] == ["sword/" + k]), named)
