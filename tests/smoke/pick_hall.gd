extends "res://tests/helpers/fight_suite.gd"
## The hall where you choose who you fight (docs/comic_enemies.md): everybody in its list comes in, the keys, dying and trying again.

const HALL := 34


func sections() -> Array:
	return [
		section("pickhall", "The hall where you choose who you fight: everybody comes in and finds you, the keys, dying brings the same ones", func() -> void: await _hall()).on_main(),
	]


func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		Input.parse_input_event(e)
	await _frames(4)


func _them(arena: Node) -> Array:
	return arena.find_children("*", "Fighter", true, false).filter(func(f: Node) -> bool: return not f.is_queued_for_deletion() and not f.health.is_dead)


func _hall() -> void:
	var player = await _switch_mode(HALL, 20)
	var arena: Node = root.find_children("*", "PickArena", true, false)[0]
	var run := get_first_node_in_group("run")
	var bodies: GDScript = load("res://scripts/fx/dead/dead_bodies.gd")
	player.invulnerable = true
	arena.bring(0)
	await _frames(3)
	var wrong := {}
	var names := []
	for i in arena.lineups.size():
		if i > 0:
			await _press(KEY_PAGEDOWN)
		var line: Resource = arena.lineups[i]
		var many := 0
		for e in line.who:
			many += e.count
		var them := _them(arena)
		names.append(line.title)
		if arena.chosen != i or them.size() != many or not arena._label.text.contains(line.title) or not arena._label.text.contains(line.about):
			wrong[line.title] = ["didn't come in", arena.chosen, them.size(), many]
			continue
		var found: bool = await _until(func() -> bool: return them.all(func(f: Node) -> bool: return is_instance_valid(f) and f.fighting()), 240)
		if not found:
			wrong[line.title] = "didn't find you"
		for f: Node in _them(arena):
			f.health.take_damage(99999.0, f.global_position)
		await _frames(30)
		if not _them(arena).is_empty() or bodies.all.is_empty() or arena.lost or run.state == run.State.WON:
			wrong[line.title] = ["killed, it should leave its body and nothing should end", _them(arena).size(), bodies.all.size(), arena.lost, run.state]
	_check("the hall: everybody in its list comes in, is named, finds you, and leaves its body; it never ends", wrong.is_empty(), wrong if not wrong.is_empty() else names)
	var corner: Node = root.find_children("*", "CornerCounters", true, false)[0]
	var wallet: Node = root.get_node("Wallet")
	var had: int = wallet.coins
	wallet.coins = 34   # (only shown: not earned, not saved)
	corner.show_coins()
	corner.kills = 12
	corner.show_kills()
	await _frames(3)
	var rect := func(l: Label) -> Rect2: return l.get_global_rect()
	var over: Array = [corner.kills_label, corner.coins_label].filter(func(l: Label) -> bool: return rect.call(l).intersects(rect.call(arena._label)))
	_check("the hall: who they are isn't written over your kills and your coins", corner.kills_label.visible and corner.coins_label.position.y > corner.kills_label.position.y and over.is_empty(), [rect.call(arena._label), rect.call(corner.kills_label), rect.call(corner.coins_label)])
	wallet.coins = had
	corner.show_coins()
	await _press(KEY_PAGEDOWN)
	var round_to: int = arena.chosen
	var swept: int = bodies.all.size()
	await _press(KEY_PAGEUP)
	_check("the hall: after the last comes the first again, before the first the last, and the bodies are cleared away", round_to == 0 and arena.chosen == arena.lineups.size() - 1 and swept == 0, [round_to, arena.chosen, swept])
	await _press(KEY_PAGEDOWN)
	await _press(KEY_PAGEDOWN)
	var was: Array = _them(arena)
	await _press(KEY_HOME)
	_check("the hall: Home brings the same ones in fresh", arena.chosen == 1 and _them(arena).size() == was.size() and not _them(arena).any(func(f: Node) -> bool: return was.has(f)), [arena.chosen, _them(arena).size()])
	# You die: trying again brings the same ones.
	player.invulnerable = false
	player.take_hit(100000.0, player.global_position + Vector3.FORWARD)
	await _frames(5)
	var died: bool = arena.lost
	var ready: bool = await _until(func() -> bool: return arena.can_retry(), 400)
	await _press(KEY_PAGEDOWN)
	var stayed: int = arena.chosen
	var again = arena.retry()
	await _frames(10)
	_check_all("the hall: you die there, try again, and the same ones are there", {"you died": died, "you can try again": ready, "dead, the keys do nothing": stayed == 1, "it starts over": again != null and not again.lost, "the same ones": again.chosen == 1 and _them(again).size() == was.size()},
		{"up": again.chosen, "how many": _them(again).size(), "before": was.size()})
	again.bring(0)
	player = get_first_node_in_group("player")
	player.invulnerable = false
	await _frames(3)
