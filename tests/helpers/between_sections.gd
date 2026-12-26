extends "res://tests/helpers/suite.gd"
## Before every section: what the ones before it may have left is put back, so a section passes the same alone, after any
## other, or in any process.

var _invulnerable := false   # how the player, the weapon in hand and the mode were as the tests started
var _weapon := 0
var _mode := 0
var _ticks := 60


## The game as it is now is what every section starts from. (You start with the sword; the tests with the hand cannon.)
func remember(player) -> void:
	_invulnerable = player.invulnerable
	_test_gun(player)
	_weapon = player.arsenal.weapon
	_mode = root.get_node("Lab").effective_play_mode()
	_ticks = Engine.physics_ticks_per_second


## The game running at its own speed, no menu over it, the start mode on; the player there is now back at its spawn, whole,
## its start weapon in hand, the style meter empty; nothing of a section left in the root; shots, what they left and rip
## shards gone.
func reset() -> void:
	_running_again()
	if root.get_node("Lab").effective_play_mode() != _mode:   # (a section left another mode on)
		await _mode_back()
	_knobs_to_defaults()
	_magazines()
	for a: StringName in InputMap.get_actions():   # (a key a section pressed and never let go)
		if Input.is_action_pressed(a):
			Input.action_release(a)
	_combat().disarm()   # (the hit globals a section left armed)
	for b in get_nodes_in_group("test_boxes"):
		b.free()
	for f in get_nodes_in_group("fighters"):
		if f.get_parent() == root and not f.is_queued_for_deletion():
			f.queue_free()
	Volley.clear_all(tree)
	_rip_clear()
	var p = _p()
	if p != null and p.is_inside_tree():
		p.respawn()
		p.head.rotation.x = 0.0   # (looking level: a section aimed up or down)
		p.buttons.always_read = false
		p.arsenal.main_side = -1   # (two weapons: the sword in the left hand, as the game starts, and none held before)
		p.arsenal._last_of = {}
		p.wallrun.wall_normal = Vector3.ZERO   # (the last wall and the last rope: nothing uses them any more, but the move recordings hold them)
		p.grapple.pull.length = 0.0
		p.invulnerable = _invulnerable
		p._spared_by.clear()   # (who still kept hits off you: getting up online, a door)
		if p.style != null:
			p.style.reset()
		if p.arsenal.weapon != _weapon and p.arsenal.loadout().has(_weapon):
			await _hold_weapon(p, _weapon)
	await _frames(2)
	for i in 90:   # (the spawn point is a little above the floor: landed, as a section expects to start)
		if p == null or not p.is_inside_tree() or p.is_on_floor():
			break
		await physics_frame
	await _all_read()


## What the game reads in the background (VERTIGO's arcade games, one after the other) is read to its end: a check's own load() next to it can
## freeze Godot for good (BackgroundReader says why). The game's scripts wait for it themselves.
func _all_read() -> void:
	var calm := 0
	for i in 600:
		calm = 0 if BackgroundReader.busy() else calm + 1
		if calm > 8:   # (the next one is only asked for some frames after the last came)
			return
		BackgroundReader._finish()
		await process_frame


## A section that an error stopped half way may leave the game paused, slowed down or under a menu.
func _running_again() -> void:
	for menu: String in ["Codex", "Pause"]:
		root.get_node(menu).set_open(false)
	if root.get_node("Lab").is_open:
		root.get_node("Lab").close()
	paused = false
	Engine.physics_ticks_per_second = _ticks
	var speed = root.get_node("Fx").speed
	speed.key_slow = false
	speed.clear()


## Every Lab knob back to what its script has (a section that changed one, through the Lab or
## straight on the object, and didn't put it back, or returned early on a failed check).
func _knobs_to_defaults() -> void:
	var lab = root.get_node("Lab")
	for title: String in lab.section_titles():
		for info: Dictionary in lab.find_section(title).props:
			var prop: String = info["name"]
			if info["usage"] & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP | PROPERTY_USAGE_CATEGORY) or (title == "Lab" and prop == "play_mode"):
				continue
			if not TuningFiles.same(lab.current_value(title, prop), lab.default_value(title, prop)) or (lab._overrides.get(title, {}) as Dictionary).has(prop):
				lab.set_value(title, prop, null)
