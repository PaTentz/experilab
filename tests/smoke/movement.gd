extends "res://tests/helpers/move_suite.gd"
## Moving: jumps, abilities and the move traces, the grapple, walking, crouching, the controller, leaps.


func sections() -> Array:
	return [
		section("ramp_walk", "Just walking takes you up the launch ramp: no lip at its foot", func() -> void: await _ramp_walk_checks(_p())).on_main(),
		section("crawl", "Stuck low under something you can still move", func() -> void: await _crawl_checks(_p())).on_main(),
		section("crouch", "The slide key: crouch when slow, slide when running, slam in the air, never stuck short", func() -> void: await _crouch_checks(_p())),
		section("jump", "Holding jump goes higher than a tap (behind its switch)", func() -> void: await _jump_checks(_p())),
		section("abilities", "Every move is on the player with its own id and its own Lab section", func() -> void: await _ability_checks(_p())),
		section("movefix", "Moves that meet each other, with the real keys: what one leaves behind for the next", func() -> void: await _move_fix_checks(_p())).on_main(),
		section("movetrace", "Every move, step by step, exactly as recorded (tests/golden/move_traces.json)", func() -> void: await _move_trace_checks(_p())),
		section("grapple", "The hook: catching, reeling in, the speed you keep, the ride, its looks", func() -> void: await _grapple_checks(_p())).on_main(),
		section("hookaim", "The hook's aim help: what it picks near the crosshair", func() -> void: await _hook_aim_checks(_p())),
		section("hookenemy", "The hook takes an enemy near the crosshair first", func() -> void: await _hook_enemy_checks(_p())).on_main(),
		section("solidrun", "What enemies bring out of the floor: you run along it and over it as on any wall and floor, and lose no speed as it lifts you", func() -> void: await _solid_run_checks(_p())).on_main(),
		section("wallrunset", "The wall-run's settings each change what they say", func() -> void: await _wallrun_settings_checks(_p())),
		section("instant", "Instant ground and air control, and the slide after a slam", func() -> void: await _instant_checks(_p())),
		section("airturn", "Air turning: your flight bends to where you look", func() -> void: await _air_turn_checks(_p())),
		section("mantleset", "The climb's settings each change what they say", func() -> void: await _mantle_settings_checks(_p())),
		section("dashset", "The dash's settings: it never slows you down", func() -> void: await _dash_settings_checks(_p())),
		section("pad", "The controller: its layouts, the stick, aim help", func() -> void: await _pad_checks(_p())),
		section("leap", "The map enemies find their way with", func() -> void: await _leap_checks()).on_main(),
	]


# Variable jump: holding jump goes higher than a quick tap.
func _jump_checks(player) -> void:
	_check("variable jump off by default", not player.variable_jump)
	player.variable_jump = true
	var peaks := []
	for hold in [30, 3]:
		_put(player, Vector3(0, 1, 34))
		await _frames(35)
		var y0: float = player.global_position.y
		Input.action_press("jump")
		var peak := y0
		for i in 60:
			await physics_frame
			if i == hold:
				Input.action_release("jump")
			peak = maxf(peak, player.global_position.y)
		Input.action_release("jump")
		peaks.append(peak - y0)
	_check("held jump is full height", peaks[0] > 1.2, peaks[0])
	var ruler: Dictionary = load("res://scripts/levels/pieces/movement_ruler.gd").reach(load("res://scripts/levels/pieces/movement_ruler.gd").numbers({}))
	_check("movement ruler: its jump height matches a real jump", absf(peaks[0] - ruler["jump_height"]) < 0.03, [peaks[0], ruler["jump_height"]])
	_check("tapped jump is short", peaks[1] < peaks[0] * 0.6 and peaks[1] > 0.3, peaks[1])
	player.variable_jump = false
	# Double jump and the saved jump (on by default): how they move is in the move traces
	# (jump_double, falling off with each on and off: _move_trace_checks).
	_check("double jump and saved jump on by default", player.double_jump.double_jump and player.air_jump.saved_air_jump)
	await _jump_feel_checks(player)


## The jump's feel settings, each on a real jump over a floor in the sky (all start at "changes nothing"):
## Fall Gravity, Hang Time, Max Fall Speed, Jump Forward Boost, Landing Speed Loss; and the movement
## ruler's jump height and distance follow them.
func _jump_feel_checks(player) -> void:
	var R = load("res://scripts/levels/pieces/movement_ruler.gd")
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 400, 1600)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	var knobs := ["fall_gravity", "max_fall_speed", "hang_gravity", "hang_speed", "jump_boost", "landing_speed_loss"]
	var defaults := knobs.map(func(k: String) -> Variant: return player.get(k))
	_check("jump feel: Fall Gravity 1, no Max Fall Speed, Hang Time 1, no Jump Forward Boost, no Landing Speed Loss by default (nothing changes)",
		defaults == [1.0, 0.0, 1.0, 2.0, 0.0, 0.0], defaults)
	var lands := []
	var on_land := func(_f: float) -> void: lands.append(Vector2(player.velocity.x, player.velocity.z).length())
	player.landed.connect(on_land)
	# [settings, run forward?] -> [peak height, seconds in the air, horizontal speed just after the jump, speed on landing]
	var got := {}
	for c: Array in [["plain", {}], ["fall x2", {"fall_gravity": 2.0}], ["hang", {"hang_gravity": 0.3, "hang_speed": 3.0}],
			["boost", {"jump_boost": 5.0}], ["landing loss", {"landing_speed_loss": 0.5}]]:
		for k: String in c[1]:
			player.set(k, c[1][k])
		_put(player, at + Vector3(0, 0.1, 60))
		player.rotation.y = 0.0
		Input.action_press("move_forward")
		await _frames(40)
		var y0: float = player.global_position.y
		lands.clear()
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
		var after_jump := Vector2(player.velocity.x, player.velocity.z).length()
		var peak := y0
		var air := 2
		while lands.is_empty() and air < 240:
			await physics_frame
			air += 1
			peak = maxf(peak, player.global_position.y)
		Input.action_release("move_forward")
		got[c[0]] = [snappedf(peak - y0, 0.01), snappedf(air / 60.0, 0.02), snappedf(after_jump, 0.1), snappedf(lands[0] if not lands.is_empty() else -1.0, 0.1),
			R.reach(R.numbers({"Player": c[1]}))]
		for k: String in c[1]:
			player.set(k, defaults[knobs.find(k)])
		await _frames(30)
	# A long drop: never faster than Max Fall Speed (and without it, much faster).
	var drops := {}
	for cap: float in [0.0, 10.0]:
		player.max_fall_speed = cap
		_put(player, at + Vector3(0, 40, 0))
		player.velocity = Vector3.ZERO
		var fastest := 0.0
		for i in 150:
			await physics_frame
			fastest = maxf(fastest, -player.velocity.y)
			if player.is_on_floor():
				break
		drops[cap] = snappedf(fastest, 0.1)
	# Jump Height and Time To Top: a real jump reaches that height at that time; old saved files
	# (Jump Strength and Gravity) come over as the same jump.
	var keep_jump := [player.jump_height, player.jump_rise_time]
	player.jump_height = 3.0
	player.jump_rise_time = 0.5
	_put(player, at + Vector3(0, 0.1, -60))
	await _frames(30)
	var y_start: float = player.global_position.y
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	var top := [y_start, 0]
	for i in 90:
		await physics_frame
		if player.global_position.y > top[0]:
			top = [player.global_position.y, i + 2]
	player.jump_height = keep_jump[0]
	player.jump_rise_time = keep_jump[1]
	var old: Dictionary = TuningMigrations.carry_over({"Player": {"jump_velocity": 16.0, "gravity": 24.0, "run_speed": 15.0}})
	var only_speed: Dictionary = TuningMigrations.carry_over({"Player": {"jump_velocity": 12.0}})
	var ruled: Dictionary = R.numbers(TuningMigrations.carry_over({"Player": {"jump_velocity": 16.0, "gravity": 24.0}}))
	var starts: Dictionary = TuningFiles.starting_tuning().get("Player", {})   # (what the game starts with: the saved tuning, else MAIN; what neither has is the script's)
	var starts_with := func(knob: String) -> float: return starts.get(knob, player.get_script().get_property_default_value(knob))
	var ruler_now: Dictionary = R.saved_numbers()
	_check("Jump Height 3 m, Time To Top 0.5 s: the jump peaks 3 m up about 0.5 s after you press; the default is the old 8.8 m/s jump at gravity 24",
		absf(top[0] - y_start - 3.0) < 0.03 and absf(top[1] / 60.0 - 0.5) < 0.05 and absf(player.jump_velocity - 8.8) < 0.01 and absf(player.gravity - 24.0) < 0.01,
		[snappedf(top[0] - y_start, 0.01), top[1], player.jump_velocity, player.gravity])
	_check("Jump Height and Time To Top: a saved Jump Strength 16 and Gravity 24 become 5.47 m (what it really reached) and 0.67 s (the same jump; nothing else touched); a saved Jump Strength alone keeps the default gravity; the ruler reads old files the same, and shows the jump the game starts with",
		absf(old["Player"]["jump_height"] - (16.0 * 16.0 / 48.0 + 8.0 / 60.0)) < 0.001 and absf(old["Player"]["jump_rise_time"] - 16.0 / 24.0) < 0.001
		and not old["Player"].has("jump_velocity") and not old["Player"].has("gravity") and old["Player"]["run_speed"] == 15.0
		and absf(only_speed["Player"]["jump_height"] - 3.1) < 0.001 and absf(only_speed["Player"]["jump_rise_time"] - 0.5) < 0.001
		and absf(ruled["jump_velocity"] - 16.0) < 0.001 and absf(ruled["gravity"] - 24.0) < 0.001
		and ruler_now["jump_height"] == starts_with.call("jump_height") and ruler_now["run_speed"] == starts_with.call("run_speed"), [old, only_speed, ruled, ruler_now])
	player.max_fall_speed = 0.0
	# Air control: faster than Air Move Speed your keys turn your flight (any key) and keep its
	# speed, even while you turn the mouse; keys behind you brake at Air Braking only; slower, they
	# move you up to Air Move Speed and no further. Old saved Air Steering comes over as before.
	var keep_air := [player.air_steer, player.air_brake, player.air_turn]
	var air := {}
	for c: Array in [["brake0", "move_back", 0.0, 0.0], ["brake63", "move_back", 63.0, 0.0], ["A", "move_left", 63.0, 0.0], ["A turn0", "move_left", 63.0, 0.0],
			["A mouse", "move_left", 63.0, 200.0], ["W mouse", "move_forward", 63.0, 200.0], ["from still", "move_forward", 63.0, 0.0]]:
		player.air_brake = c[2]
		player.air_turn = 0.0 if c[0] == "A turn0" else 360.0
		_put(player, at + Vector3(0, 60, 0))
		player.rotation.y = 0.0
		await physics_frame
		player.velocity = Vector3.ZERO if c[0] == "from still" else Vector3(0, 0, -15)
		Input.action_press(c[1])
		var most := 0.0
		for i in 30:
			player.rotation.y += deg_to_rad(c[3]) / 60.0
			await physics_frame
			most = maxf(most, Vector2(player.velocity.x, player.velocity.z).length())
		Input.action_release(c[1])
		air[c[0]] = [snappedf(Vector2(player.velocity.x, player.velocity.z).length(), 0.1), snappedf(-player.velocity.x, 0.1), snappedf(most, 0.01)]
	player.air_steer = keep_air[0]
	player.air_brake = keep_air[1]
	player.air_turn = keep_air[2]
	var was: Dictionary = TuningMigrations.carry_over({"Player": {"air_accel": 28.0}})["Player"]
	_check("air control: flying at 15, S slows you only by Air Braking (0: not at all), A alone turns you left keeping 15 (Air Turning 0: not at all), turning the mouse with A or W held never adds speed, and from a standstill W takes you to Air Move Speed (9) and no further",
		air["brake0"][0] == 15.0 and air["brake63"][0] < 10.0 and air["A"][0] == 15.0 and air["A"][1] > 10.0 and air["A turn0"][1] == 0.0 and air["A turn0"][0] == 15.0
		and air["A mouse"][2] <= 15.01 and air["W mouse"][2] <= 15.01 and air["from still"][0] == 9.0 and air["from still"][2] <= 9.01
		and absf(was["air_steer"] - 252.0) < 0.01 and absf(was["air_brake"] - 252.0) < 0.01 and not was.has("air_accel"), [air, was])
	player.landed.disconnect(on_land)
	floor_box.queue_free()
	_put(player, was_at)
	await _frames(2)
	var p: Array = got["plain"]
	_check("Fall Gravity 2: the same height, back down sooner", absf(got["fall x2"][0] - p[0]) < 0.05 and got["fall x2"][1] < p[1] - 0.1, got)
	_check("Hang Time: higher and longer in the air; the ruler's jump height matches the real jump",
		got["hang"][0] > p[0] + 0.1 and got["hang"][1] > p[1] + 0.1 and absf(got["hang"][0] - got["hang"][4]["jump_height"]) < 0.12, [got["hang"], p])
	_check("Jump Forward Boost 5: 5 m/s more the moment you jump; the ruler's jump goes further, its wall-run doesn't",
		absf(got["boost"][2] - p[2] - 5.0) < 0.6 and got["boost"][4]["jump_distance"] > p[4]["jump_distance"] and got["boost"][4]["wallrun_length"] == p[4]["wallrun_length"], [got["boost"], p])
	_check("Landing Speed Loss 0.5: you land with half your speed (none lost without it)",
		absf(got["landing loss"][3] - p[3] * 0.5) < 0.6 and absf(p[3] - p[2]) < 0.6, [got["landing loss"], p])
	_check("Max Fall Speed 10: a long drop never goes faster than 10 m/s (without it, far faster)", drops[10.0] <= 10.01 and drops[0.0] > 20.0, drops)


# Every node of player.tscn says in the editor what it is, and the Lab places it names are really there.
func _scene_text_checks(player) -> void:
	var places := {}
	for tab: Array in load("res://scripts/lab/lab_layout.gd").TABS:
		for category: Array in tab[1]:
			places["%s > %s" % [tab[0], category[0]]] = true
	var bad := []
	var named := 0
	for n: Node in [player] + player.find_children("*").filter(func(c: Node) -> bool: return c.owner == player):
		if n.editor_description == "":
			bad.append([n.name, "says nothing"])
		for line: String in n.editor_description.split("\n"):
			if not line.begins_with("In the Lab (F1): "):
				continue
			for place: String in line.trim_prefix("In the Lab (F1): ").split("; "):
				named += 1
				if not places.has(place):
					bad.append([n.name, place])
	var parts: Array = player.find_children("*", "PlayerPart", true, false)
	_check("player.tscn: every part hangs right under the Player (it starts only those) and knows its player",
		parts.size() >= 14 and parts.all(func(n: Node) -> bool: return n.get_parent() == player and n.player == player), parts.map(func(n: Node) -> String: return String(n.name)))
	_check("player.tscn: every part and move is a node that says what it is, and every Lab place it names is in the Lab", bad.is_empty() and named >= 30, [named, bad])


# The shared item system (Item / Items): what every item gets without its own code.
# The shared ability system (Ability / Abilities): what every move gets without its own code.
func _ability_checks(player) -> void:
	var lab = root.get_node("Lab")
	var AB = load("res://scripts/abilities/abilities.gd")
	var ids := {}
	var bad := []
	for a in player.abilities.all():
		ids[a.id] = true
		if a.player != player or a.lab_section == "" or player.abilities.get_ability(a.id) != a:
			bad.append([a.id, "player / Lab section / lookup"])
		var knob := ""
		for info: Dictionary in a.get_property_list():
			if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_EDITOR and info["type"] in [TYPE_FLOAT, TYPE_BOOL]:
				knob = info["name"]
				break
		if knob == "" or lab.current_value(a.lab_section, knob) != a.get(knob):
			bad.append([a.id, "its knobs in its Lab section", knob])
	_check("abilities: every move is on the player with its own id and its knobs in its own Lab section",
		ids.size() == AB.KINDS.size() and bad.is_empty() \
		and player.abilities.all().all(func(a) -> bool: return player.get(String(a.id)) == a), bad)   # (player.<id> is each move)
	# The moves are nodes in player.tscn, and their order is a rule of the game (abilities.gd, at the top).
	var names: Array = player.abilities.all().map(func(a) -> String: return String(a.name))
	var before := [["Slam", "Mantle"], ["Dash", "Swim"], ["Swim", "Grapple"], ["Slide", "Wallrun"], ["Wallrun", "AirJump"], ["AirJump", "DoubleJump"], ["Fist", "Grapple"]]
	var wrong := before.filter(func(two: Array) -> bool: return names.find(two[0]) < 0 or names.find(two[0]) > names.find(two[1]))
	var listed: bool = names.size() == AB.KINDS.size() and range(names.size()).all(func(i: int) -> bool: return player.abilities.all()[i].get_script() == AB.KINDS[i])
	_check("abilities: the moves stand in player.tscn in the order the rules need (the wall kick before the air jumps, the dash before the hook), and KINDS has the same ones in the same order",
		wrong.is_empty() and listed and player.abilities.get_child_count() == names.size(), [wrong, names])
	_scene_text_checks(player)
	# A move's knobs change the fight: a run with them changed sets no best time (items too).
	lab.set_value("Dash", "dash_speed", 30.0)
	lab.set_value("Heal flask", "amount", 60.0)
	var tw: Array = lab.tweaked()
	var live: bool = is_equal_approx(player.dash.dash_speed, 30.0)
	lab.set_value("Dash", "dash_speed", null)
	lab.set_value("Heal flask", "amount", null)
	# Saved tuning from before the moves had their own scripts lands on the new knobs.
	var old: Dictionary = TuningMigrations.carry_over({"Player": {"dash_speed": 30.0, "slam_radius": 7.0, "perfect_dodge": false, "mantle_time": 0.3, "wall_kick": 9.0, "double_jump_steer": 0.2, "slide_boost": 6.0, "run_speed": 10.0}})
	var migrated: bool = old.get("Dash", {}) == {"dash_speed": 30.0, "perfect_dodge": false} and old.get("Slam", {}) == {"slam_radius": 7.0} \
		and old.get("Mantle", {}) == {"mantle_time": 0.3} and old.get("Wall-run", {}) == {"wall_kick": 9.0} \
		and old.get("Double jump", {}) == {"double_jump_steer": 0.2} and old.get("Slide", {}) == {"slide_boost": 6.0} \
		and old.get("Player", {}) == {"run_speed": 10.0}
	_check("abilities: a move's Lab knobs work live and count as fight changes (items too); old Player keys migrate",
		live and tw.has("Dash") and tw.has("Heal flask") and not lab.tweaked().has("Dash") and migrated, [live, tw, old])
	# Weapons (systems plan #3): each weapon's section sits in the tab its WeaponDef names and
	# counts as a fight change (items too, by their own lab_tab: the heal flask); none named in the Lab.
	var wbad: Array = []
	for d in Weapons.LIST:
		if not lab.has_section(d.lab_section) or lab.find_section(d.lab_section).tab != d.lab_tab:
			wbad.append([d.id, "tab"])
		var wknob := "aim_assist" if d.kind == 0 else "combo_window"
		if lab.setting_info(d.lab_section, wknob).is_empty():
			wbad.append([d.id, "knob", wknob])
			continue
		var was = lab.current_value(d.lab_section, wknob)
		lab.set_value(d.lab_section, wknob, (0.5 if d.kind == 0 else was * 1.5))
		if not lab.tweaked().has(d.lab_section):
			wbad.append([d.id, "not a fight change"])
		lab.set_value(d.lab_section, wknob, null)
	var wnames: bool = Weapons.LIST.all(func(d) -> bool: return d.lab_section == "" or not lab.has_section(d.lab_section) or (lab.find_section(d.lab_section).objects as Array).size() == 1)   # (its own section: no other thing shares the name)
	var ex_tab: bool = lab.has_section("Heal flask") and not lab.has_section("Explosives")   # (the explosive is gone: the fire bow replaced it)
	var wold: Dictionary = TuningMigrations.carry_over({"Controller": {"assist_shotgun": 0.5, "assist_rifle": 0.8, "assist_cone": 7.0}})
	var wmoved: bool = wold.get("Shotgun", {}) == {"aim_assist": 0.5} and wold.get("Assault rifle", {}) == {"aim_assist": 0.8} \
		and wold.get("Controller", {}) == {"assist_cone": 7.0}
	_check("weapons: each one's Lab section sits where its WeaponDef says and counts as a fight change (its own section, no other thing in it; items by their own tab); old per-gun assist knobs move to each gun's aim_assist",
		wbad.is_empty() and wnames and ex_tab and wmoved, [wbad, wnames, ex_tab, wold])
	# Online: what a move sends is played by that move on a friend's screen.
	var stand_in = load("res://scripts/net/remote_player.gd").new()
	root.add_child(stand_in)
	var sent := []
	var grab := func(kind: String, args: Array) -> void: sent.append([kind, args])
	player.slam.net_event.connect(grab)
	player.dash.net_event.connect(grab)
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	player.global_position += Vector3.UP * 4.0
	player.velocity = Vector3.ZERO
	player.slam.start()
	for i in 60:
		await physics_frame
		if not player.slam.active():
			break
	player.slam.net_event.disconnect(grab)
	player.dash.net_event.disconnect(grab)
	var for_bosses = load("res://scripts/net/friend_target.gd").new()   # (a friend's stand-in: enemies read their moves off it)
	for_bosses.friend = stand_in
	stand_in.add_child(for_bosses)
	var they_slam := [0]
	for_bosses.slammed.connect(func(_fall: float) -> void: they_slam[0] += 1)
	AB.show_remote(&"slam", sent.back()[0], sent.back()[1], stand_in, player.global_position)
	var played: bool = they_slam[0] == 1
	AB.show_remote(&"nope", "land", [], stand_in, player.global_position)   # (an unknown move: nothing, no error)
	stand_in.queue_free()
	_check("abilities: a dash and a slam each send their own event (the slam its landing spot and size), and on a friend's screen the move plays it: enemies there see them slam",
		sent.size() == 2 and sent[0][0] == "dash" and sent[1][0] == "land" and (sent[1][1] as Array).size() == 2 and played, [sent, played])
	await _slam_floor_checks(player)
	await _dash_cooldown_checks(player)
	await _slide_lean_checks(player)
	await _slide_build_up_checks(player)
	await _double_jump_checks(player)


## A double jump for real: a jump, at its top another (or `early` ticks after the first). How far up it took you from where you pressed, the seconds
## to its top, the seconds back down to there, and what it did to your speed over the ground.
func _double_jump_run(player, set_to: Dictionary, early := -1, hold := true, run := false) -> Dictionary:
	var lab = root.get_node("Lab")
	for k: String in set_to:
		lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), set_to[k])
	player.respawn()
	player.velocity = Vector3.ZERO
	await _frames(20)
	if run:
		Input.action_press("move_forward")
		await _frames(20)
	await _tap_jump()
	for i in 200:
		if early >= 0 and i >= early or early < 0 and player.velocity.y <= 0.0:
			break
		await physics_frame
	var y0: float = player.global_position.y
	var was: float = player.get_horizontal_speed()
	var doubles := [0]
	var count := func() -> void: doubles[0] += 1
	player.double_jumped.connect(count)
	Input.action_press("jump")
	await physics_frame
	if not hold:
		await physics_frame   # (let go before the jump began is a full jump)
		Input.action_release("jump")
	var r := {"up": 0.0, "top": 0.0, "down": -1.0, "doubles": 0, "faster": 0.0}
	for i in 400:
		if i == 1:
			r["faster"] = player.get_horizontal_speed() - was
		var h: float = player.global_position.y - y0
		if h > r["up"]:
			r["up"] = h
			r["top"] = (i + 1) / 60.0
		if r["down"] < 0.0 and h <= 0.0 and i > 2:
			r["down"] = (i + 1) / 60.0 - r["top"]
		if player.is_on_floor():
			break
		await physics_frame
	Input.action_release("jump")
	Input.action_release("move_forward")
	player.double_jumped.disconnect(count)
	r["doubles"] = doubles[0]
	for k: String in set_to:
		lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), null)
	return r


## The double jump has the normal jump's settings, its own ones: changing one jump never changes the other.
func _double_jump_checks(player) -> void:
	var lab = root.get_node("Lab")
	var D := "Double jump/double_jump_"
	var out := {}
	out["plain"] = await _double_jump_run(player, {})
	out["3 m in 0.5 s"] = await _double_jump_run(player, {D + "height": 3.0, D + "rise_time": 0.5})
	out["a 5 m jump first"] = await _double_jump_run(player, {D + "height": 3.0, D + "rise_time": 0.5, "Player/jump_height": 5.0, "Player/jump_rise_time": 0.4, "Player/fall_gravity": 2.0, "Player/hang_gravity": 0.3})
	_check("double jump: as high as its Height and as long to the top as its Time To Top (the old one's 1.4 m and 0.33 s as it comes), whatever the normal jump is set to",
		out.values().all(func(r: Dictionary) -> bool: return r["doubles"] == 1) and absf(out["plain"]["up"] - 1.4) < 0.08 and absf(out["plain"]["top"] - 0.333) < 0.05
		and absf(out["3 m in 0.5 s"]["up"] - 3.0) < 0.1 and absf(out["3 m in 0.5 s"]["top"] - 0.5) < 0.05
		and absf(out["a 5 m jump first"]["up"] - 3.0) < 0.1 and absf(out["a 5 m jump first"]["top"] - 0.5) < 0.05 and absf(out["a 5 m jump first"]["down"] - out["3 m in 0.5 s"]["down"]) < 0.05, out)
	var big := {D + "height": 3.0, D + "rise_time": 0.5}
	var knob := {}
	knob["plain"] = await _double_jump_run(player, big, -1, true, true)
	knob["fall x2"] = await _double_jump_run(player, big.merged({D + "fall": 2.0}))
	knob["hang"] = await _double_jump_run(player, big.merged({D + "hang": 0.3, D + "hang_speed": 3.0}))
	knob["boost 5"] = await _double_jump_run(player, big.merged({D + "boost": 5.0}), -1, true, true)
	knob["short"] = await _double_jump_run(player, big.merged({D + "short": true}), -1, false)
	knob["let go, not short"] = await _double_jump_run(player, big, -1, false)
	_check("double jump: its Fall Gravity, Hang Time, Forward Boost and Variable Jump each do their own thing",
		knob["fall x2"]["down"] < knob["plain"]["down"] * 0.8 and knob["hang"]["top"] > knob["plain"]["top"] + 0.08 and knob["boost 5"]["faster"] > knob["plain"]["faster"] + 4.5
		and knob["short"]["up"] < 1.6 and absf(knob["let go, not short"]["up"] - 3.0) < 0.1, knob)
	# In the middle of a stronger rise it doesn't make you light; what comes after it is as ever: a pad's throw, the next jump.
	var light := {D + "height": 1.0, D + "rise_time": 0.8, "Player/jump_height": 5.0, "Player/jump_rise_time": 0.4}
	var soon: Dictionary = await _double_jump_run(player, light, 3)
	for k: String in light:
		lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), light[k])
	var thrown := []
	for after: bool in [false, true]:
		player.respawn()
		player.velocity = Vector3.ZERO
		await _frames(20)
		if after:
			await _tap_jump()
			await _frames(12)
			Input.action_press("jump")
			await _frames(2)
			Input.action_release("jump")
			await _frames(3)
		var carried: bool = player.double_jump.carrying()
		player.launch(Vector3.UP * 20.0)
		var y0: float = player.global_position.y
		var top := 0.0
		for i in 200:
			await physics_frame
			top = maxf(top, player.global_position.y - y0)
			if player.velocity.y < 0.0:
				break
		thrown.append([carried, top])
	for i in 300:
		await physics_frame
		if player.is_on_floor():
			break
	await _frames(5)
	var ground: float = player.global_position.y
	await _tap_jump()
	var next := 0.0
	for i in 60:
		await physics_frame
		next = maxf(next, player.global_position.y - ground)
	for k: String in light:
		lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), null)
	_check("double jump: pressed early in a strong rise it adds no more than its height; a pad throws you as high after one, and the next jump is the normal one",
		soon["doubles"] == 1 and soon["up"] < 5.6 and not thrown[0][0] and thrown[1][0] and absf(thrown[0][1] - thrown[1][1]) < 0.1 and absf(next - 5.0) < 0.15, [soon, thrown, next])
	# Saved from before: its Strength becomes the same double jump, at the gravity you had; with it off, only its switch shows.
	var old: Dictionary = TuningMigrations.carry_over({"Player": {"jump_height": 5.0, "jump_rise_time": 0.4, "fall_gravity": 0.6}, "Double jump": {"double_jump_velocity": 16.0}})["Double jump"]
	var same: float = load("res://scripts/player/jump_arc.gd").jump_speed(old["double_jump_height"], old["double_jump_rise_time"])
	var off_shows: bool = lab.needs_met("Double jump", "double_jump_height")
	lab.set_value("Double jump", "double_jump", false)
	var off_hides: bool = not lab.needs_met("Double jump", "double_jump_height") and not lab.needs_met("Double jump", "double_jump_cut")
	lab.set_value("Double jump", "double_jump", null)
	_check("double jump: a saved Strength 16 is the same double jump as a height and a time (at your gravity and Fall Gravity); off, its settings are hidden",
		absf(same - 16.0) < 0.01 and absf(same / float(old["double_jump_rise_time"]) - 60.0) < 0.1 and old["double_jump_fall"] == 0.6 and not old.has("double_jump_velocity") and off_shows and off_hides, [old, same, off_shows, off_hides])
	player.respawn()


## The view leans to the side you slide to, or drift to as you look away; straight ahead it stays level.
func _slide_lean_checks(player) -> void:
	var lab = root.get_node("Lab")
	var out := {}
	for way: String in ["ahead", "left", "right", "look left", "off"]:
		if way == "off":
			lab.set_value("Camera", "slide_tilt_deg", 0.0)
		player.respawn()
		player.velocity = Vector3.ZERO
		await _frames(20)
		var keys: Array = {"left": ["move_left"], "right": ["move_right"], "off": ["move_left"]}.get(way, ["move_forward"])
		for k: String in keys:
			Input.action_press(k)
		await _frames(20)
		Input.action_press("slide")
		await _frames(4)
		for k: String in keys:
			Input.action_release(k)   # (or holding it leans the view too)
		if way == "look left":
			player.rotation.y += PI / 2.0
		var slid := 0
		for i in 12:
			await physics_frame
			slid += 1 if player.sliding else 0
		await process_frame
		out[way] = [slid, snappedf(rad_to_deg(player.camera._roll), 0.1)]   # (+ = leaning left)
		Input.action_release("slide")
		await _frames(20)
	lab.set_value("Camera", "slide_tilt_deg", null)
	player.respawn()
	_check("sliding: the view leans to the side you slide to, level straight ahead; look left and it leans right, where you drift; 0 = no lean",
		out.values().all(func(r: Array) -> bool: return r[0] == 12) and absf(out["ahead"][1]) < 0.4 and out["left"][1] > 2.5 and out["right"][1] < -2.5
		and out["look left"][1] < -2.0 and absf(out["off"][1]) < 0.4, out)


## Slide Build-Up Time: 0 = the whole boost on the first step; more = the same boost, evenly over that time, and no more after;
## let go halfway and it stops there.
func _slide_build_up_checks(player) -> void:
	var lab = root.get_node("Lab")
	var fresh: float = load("res://scripts/abilities/slide.gd").get_property_default_value(&"slide_build_up")
	lab.set_value("Slide", "slide_boost", 10.0)
	lab.set_value("Slide", "slide_friction", 0.0)
	var out := {}
	for way: String in ["at once", "builds", "let go"]:
		lab.set_value("Slide", "slide_build_up", 0.0 if way == "at once" else 0.2)
		player.respawn()
		player.velocity = Vector3.ZERO
		await _frames(20)
		Input.action_press("move_forward")
		await _frames(20)
		player.slide._boost_cd = 0.0
		var before: float = Vector2(player.velocity.x, player.velocity.z).length()
		Input.action_press("slide")
		var gains := []   # the speed won, each step of the slide
		for i in 24:
			await physics_frame
			if player.sliding:
				gains.append(snappedf(Vector2(player.velocity.x, player.velocity.z).length() - before, 0.01))
			if way == "let go" and gains.size() == 6:
				Input.action_release("slide")
		if way == "let go":
			gains.append(snappedf(Vector2(player.velocity.x, player.velocity.z).length() - before, 0.01))   # (some steps after it ended)
		out[way] = gains
		Input.action_release("slide")
		Input.action_release("move_forward")
		await _frames(20)
	for p: String in ["slide_boost", "slide_friction", "slide_build_up"]:
		lab.set_value("Slide", p, null)
	player.respawn()
	var once: Array = out["at once"]
	var slow: Array = out["builds"]
	var cut: Array = out["let go"]
	var even := slow.size() >= 20
	for i in slow.size():
		even = even and absf(float(slow[i]) - minf(10.0 * (i + 1) / 12.0, 10.0)) < 0.1
	_check("slide: Slide Build-Up Time 0 (as it comes) = the whole boost on the first step; 0.2 s = the same boost, evenly over 12 steps, then no more; let go halfway and you win no more",
		fresh == 0.0 and once.size() >= 20 and absf(float(once[0]) - 10.0) < 0.1 and absf(float(once[-1]) - 10.0) < 0.1 and even
		and cut.size() >= 6 and cut.size() <= 8 and float(cut.max()) < 6.0 and float(cut[-1]) <= float(cut.max()), [fresh, out])


## Moves' settings that wait for one of two switches, or for one in another section.
func _move_needs_checks() -> void:
	var lab = root.get_node("Lab")
	var met := func(places: Array) -> Array: return places.map(func(at: String) -> bool: return lab.needs_met(at.get_slice("/", 0), at.get_slice("/", 1)))
	var dash := ["Dash/dash_iframes", "Dash/souls_dash_charges", "Dash/souls_dash_recharge", "Dash/dash_charges_max", "Dash/dash_recharge"]
	var none: Array = met.call(dash)
	lab.set_value("Dash", "untouchable_start", true)
	var start: Array = met.call(dash)
	lab.set_value("Dash", "untouchable_start", null)
	lab.set_value("Player", "souls_rules", true)
	var souls: Array = met.call(dash)
	lab.set_value("Player", "souls_rules", null)
	var ring := []
	for on: Array in [[false, false], [true, false], [false, true]]:
		lab.set_value("Grapple", "show_ring", on[0])
		lab.set_value("Grapple", "catch_cue", on[1])
		ring.append(lab.needs_met("Grapple", "hook_ring_color"))
	lab.set_value("Grapple", "show_ring", null)
	lab.set_value("Grapple", "catch_cue", null)
	var climb: Array = met.call(["Mantle/mantle_nod_deg", "Mantle/mantle_roll_deg"])
	lab.set_value("Mantle", "mantle_feel", false)
	var climb_off: Array = met.call(["Mantle/mantle_nod_deg", "Mantle/mantle_roll_deg", "Mantle/mantle_bump"])
	lab.set_value("Mantle", "mantle_feel", null)
	_check("Lab: Untouchable Time shows with Untouchable Start or Souls rules, the Souls dash only with Souls rules (then the usual one's hides), Hook Ring Color with the ring or the dot, the climb's nod and roll with Climb Animation",
		none == [false, false, false, true, true] and start == [true, false, false, true, true] and souls == [true, true, true, false, false]
		and ring == [false, true, true] and climb == [true, true] and climb_off == [false, false, true], [none, start, souls, ring, climb, climb_off])


## Mashing the key: with three dashes ready, the next one only comes Dash Cooldown after the last ended. 0 = right away.
func _dash_cooldown_checks(player) -> void:
	var lab = root.get_node("Lab")
	var dash = player.dash
	lab.set_value("Dash", "dash_charges_max", 3)
	var out := {}
	for wait: float in [0.0, 0.4, 0.8]:
		lab.set_value("Dash", "dash_cooldown", wait)
		player.respawn()
		await _frames(3)
		dash.charges = 3.0
		var tick := [0]
		var at := []
		var note := func() -> void: at.append(tick[0])
		player.dashed.connect(note)
		var dim := 0
		for i in 130:
			tick[0] = i
			if i % 2 == 0:
				Input.action_press("dash")
			else:
				Input.action_release("dash")
			await physics_frame
			dim += 1 if dash.waiting() and not player.is_dashing() else 0
			if at.size() == 3:
				break
		Input.action_release("dash")
		player.dashed.disconnect(note)
		out[wait] = [at.size(), (at[1] - at[0]) / 60.0 if at.size() > 1 else -1.0, (at[2] - at[1]) / 60.0 if at.size() > 2 else -1.0, dim]
	var right := func(wait: float) -> bool:
		var want: float = dash.dash_time + wait
		return out[wait][0] == 3 and out[wait][1] >= want - 0.001 and out[wait][1] < want + 0.07 and out[wait][2] >= want - 0.001 and out[wait][2] < want + 0.07
	_check("dash cooldown: mash the key with three dashes ready and each waits for it after the last one ended (0, 0.4, 0.8 s); its marks are dim meanwhile",
		right.call(0.0) and right.call(0.4) and right.call(0.8) and out[0.0][3] == 0 and out[0.4][3] > 20, out)
	# A dash given back (a perfect dodge) is yours at once; a respawn forgets the wait.
	dash.charges = 3.0
	dash.start(Vector3.ZERO, Vector3.FORWARD)
	var waits: bool = dash.waiting() and dash.charges_readout()[2]
	dash.give_back()
	var back: bool = not dash.waiting()
	dash.start(Vector3.ZERO, Vector3.FORWARD)
	player.respawn()
	_check("dash cooldown: a dash given back by a perfect dodge can be used at once, and dying ends the wait", waits and back and not dash.waiting(), [waits, back, dash.waiting()])
	lab.set_value("Dash", "dash_cooldown", null)
	lab.set_value("Dash", "dash_charges_max", null)


## Landed on someone's head: the floor they stand on breaks, not their head. Someone in the air has none to break.
func _slam_on_a_head_checks(player, home: Vector3, slam_from: Callable) -> void:
	for tall: float in [2.0, 6.0]:
		var them := CharacterBody3D.new()   # (its place is at its feet, as every enemy's)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, tall, 2.0)
		shape.shape = box
		shape.position.y = tall * 0.5
		them.add_child(shape)
		root.add_child(them)
		them.global_position = home
		var stood: Array = await slam_from.call(tall + 4.0)
		var on_head: float = player.global_position.y - home.y
		var cracks_up: float = stood[0][0].global_position.y - home.y if not stood[0].is_empty() else INF
		them.global_position = home + Vector3.UP * 8.0
		var flying: Array = await slam_from.call(tall + 12.0)
		var up_there: float = player.global_position.y - home.y
		them.free()
		_check("slam: onto the head of something %d m tall, the ground under it breaks, not its head; in the air there is none to break" % int(tall),
			absf(on_head - tall) < 0.3 and stood[0].size() == 1 and absf(cracks_up) < 0.15 and stood[1].size() == 1 and up_there > tall + 7.5 and flying[0].is_empty(),
			[on_head, cracks_up, stood[1].size(), up_there, flying[0].size()])


## The floor breaks under a slam: bigger from higher up, in the floor's own colour, gone after a while; its switches.
func _slam_floor_checks(player) -> void:
	var fx = root.get_node("Fx")
	var lab = root.get_node("Lab")
	for i in 120:   # (down from the slam before)
		if player.is_on_floor():
			break
		await physics_frame
	await _frames(2)   # (and that landing over)
	var home: Vector3 = player.global_position
	var lump: Mesh = load("res://scripts/fx/floor_break.gd").lump()   # (what the pieces are)
	var slam_from := func(height: float) -> Array:   # [its cracks, its pieces]
		for c in fx.blasts.broken_floors:
			if is_instance_valid(c):
				c.free()
		fx.blasts.broken_floors.clear()
		for p in fx.world().get_children():
			if p is GPUParticles3D:
				p.free()
		player.global_position = home + Vector3.UP * height
		player.velocity = Vector3.ZERO
		player.slam._top = -INF
		await _frames(2)
		player.slam.start()
		for i in 120:
			await physics_frame
			if not player.slam.active():
				break
		return [fx.blasts.broken_floors.filter(func(c) -> bool: return is_instance_valid(c)),
			fx.world().get_children().filter(func(p: Node) -> bool: return p is GPUParticles3D and p.draw_pass_1 == lump)]
	player.land_dust.emitting = false
	var low: Array = await slam_from.call(3.0)
	var cubes: bool = player.land_dust.emitting
	var low_reach: float = low[0][0].reach if not low[0].is_empty() else -1.0
	var low_count: int = low[1][0].amount if not low[1].is_empty() else -1
	var high: Array = await slam_from.call(40.0)
	var one: bool = high[0].size() == 1 and high[1].size() == 1
	var reach: float = high[0][0].reach if one else -1.0
	_check("slam: the floor cracks and pieces of it jump up, bigger from higher up (all of it from Fall For Full Size), where you land; no ring by itself, nor on the sword's dive",
		one and is_equal_approx(reach, player.slam.slam_radius * fx.slam_floor.size) and low_reach > reach * 0.4 and low_reach < reach * 0.8 and low_count > 5 and low_count < high[1][0].amount
		and high[0][0].global_position.distance_to(player.global_position) < 0.5 and fx.slam_ring.opacity == 0.0 and fx.sword_plunge_ring.opacity == 0.0, [low_reach, reach, low_count, high[1].size()])
	var cracks: Array = high[0]
	player.global_position = home + Vector3.UP * 12.0   # (the same without a slam)
	player.velocity = Vector3.ZERO
	player.land_dust.emitting = false
	await _frames(3)
	for i in 200:
		if player.land_dust.emitting or player.is_on_floor():
			break
		await physics_frame
	await _frames(1)
	_check("landing: a hard one throws up its dust, a slam only breaks the floor", player.land_dust.emitting and not cubes, [player.land_dust.emitting, cubes])
	fx.slam_floor.stay = 0.2
	fx.slam_floor.fade_out = 0.1
	var short: Array = await slam_from.call(3.0)
	await _frames(30)
	_check("slam: the cracks go away by themselves after the time they're given", short[0].size() == 1 and not is_instance_valid(short[0][0]), short[0].size())
	fx.slam_floor.stay = 4.0
	fx.slam_floor.fade_out = 1.5
	lab.set_value("Slam floor", "enabled", false)
	var off: Array = await slam_from.call(3.0)
	lab.set_value("Slam floor", "enabled", null)
	_check("slam: Floor Cracks off = the floor stays whole", off[0].is_empty() and off[1].is_empty() and fx.slam_floor.enabled)
	await _slam_on_a_head_checks(player, home, slam_from)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.1, 0.8, 0.2)
	var body := StaticBody3D.new()
	var look := MeshInstance3D.new()
	look.mesh = BoxMesh.new()
	look.material_override = green
	body.add_child(look)
	root.add_child(body)
	var tone: Color = load("res://scripts/fx/floor_break.gd").tone_at(body, Vector3(0.0, 0.5, 0.0))
	body.free()
	_check("slam: the pieces have the colour of the floor they come out of", tone.is_equal_approx(Color(0.1, 0.8, 0.2)), tone)
	await _cold_floor_checks()
	for c in cracks + low[0]:
		if is_instance_valid(c):
			c.free()
	player.global_position = home
	player.velocity = Vector3.ZERO


## Grass, stone and hedge read from their files just now have no picture yet (Godot makes their noise on a thread): their
## pieces have the right colour all the same, as soon as it's there.
func _cold_floor_checks() -> void:
	var floors = load("res://scripts/fx/floor_break.gd")
	var level = load("res://scripts/levels/level.gd").new()
	var mats: Array = ["grass", "stone", "hedge", "path"].map(func(n: String) -> Material:
		return ResourceLoader.load("res://assets/materials/%s.tres" % n, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP))
	for m: Material in mats:
		level.parts.append({"xf": Transform3D(), "size": Vector3.ONE, "mat": m})
	var cold: bool = mats.all(func(m) -> bool: return m.albedo_texture.get_image() == null)
	floors.learn(level)
	var none_kept: bool = not mats.any(func(m) -> bool: return floors._tones.has(m))
	for i in 600:
		if mats.all(func(m) -> bool: return m.albedo_texture.get_image() != null):
			break
		OS.delay_msec(5)   # (the noise is made in real time)
		await process_frame
	await process_frame
	# (mini_color: the picture's average, written in the file for the small city)
	var off: Array = mats.map(func(m) -> float:
		var tone: Color = floors._tones.get(m, Color.WHITE)
		var want: Color = m.get_meta("mini_color")
		return maxf(maxf(absf(tone.r - want.r), absf(tone.g - want.g)), absf(tone.b - want.b)))
	_check("slam: grass, stone and hedge read cold aren't taken for white: their colour is learned when their picture is made", cold and none_kept and off.max() < 0.05, [cold, none_kept, off])
	for m: Material in mats:
		floors._tones.erase(m)
	level.free()


# ---------------------------------------------------------------- before/after move traces
# Scripted dash and slam runs, recorded frame by frame (where you are, how fast, what you're
# doing), kept in tests/golden/move_traces.json: every run must match them, so moving a move
# into its own script can't change how it feels. After a deliberate change to a move, save them
# anew: bash tests/run_smoke.sh --only=movetrace --record-traces. A missing file fails, and so
# does a scenario with nothing recorded. (Written against both the old and new player code.)

const MT_FILE := "res://tests/golden/move_traces.json"


## Each scenario must show what it's for, or the comparison proves nothing.
func _mt_sanity(t: Dictionary) -> Array:
	var bad := []
	var count := func(k: String, col: int) -> int:
		var n := 0
		for r: Array in t[k]:
			if r[col]:
				n += 1
		return n
	var min_col := func(k: String, col: int) -> float:
		var m := 999.0
		for r: Array in t[k]:
			m = minf(m, float(r[col]))
		return m
	if min_col.call("dash_ground_twice", Col.CHARGES) > 0.5 or count.call("dash_ground_twice", Col.DASHING) < 12:
		bad.append("dash_ground_twice: two dashes")
	if count.call("dash_air", Col.DASHING) == 0 or count.call("dash_air", Col.SLAMMING) > 0:
		bad.append("dash_air: dashes, no slam")
	for k in ["slam_plain", "slam_slide", "slam_slide_strafe", "slam_jump"]:
		var n: int = count.call(k, Col.SLAMMING)
		if n == 0 or n > 20:
			bad.append(k + ": slams and lands")
	if count.call("slam_slide", Col.SLIDING) == 0 or count.call("slam_slide_strafe", Col.SLIDING) == 0 or count.call("slam_plain", Col.SLIDING) > 0:
		bad.append("slam -> slide only when held")
	var sd: Array = t["slam_dash_cancel"]
	var cancelled := false
	for i in range(1, sd.size()):
		if sd[i - 1][Col.SLAMMING] and not sd[i][Col.SLAMMING] and sd[i][Col.DASHING]:
			cancelled = true
	if not cancelled:
		bad.append("slam_dash_cancel: the dash ends the slam")
	if count.call("dash_launched", Col.DASHING) > 3:
		bad.append("dash_launched: the launch ends the dash")
	# Mantle.
	var top_y := func(k: String) -> float:
		var top := -99.0
		for r: Array in t[k]:
			top = maxf(top, float(r[Col.Y]))
		return top
	for k in ["mantle_jump", "mantle_run_in", "mantle_dash", "mantle_hit", "mantle_launched"]:
		var n: int = count.call(k, Col.CLIMBING)
		if n < 4 or n > 25 or top_y.call(k) < 2.1:
			bad.append([k + ": climbs onto the ledge", n, top_y.call(k)])
	if min_col.call("mantle_jump", Col.NOD) > -0.03 or not (t["mantle_jump"] as Array).any(func(r: Array) -> bool: return float(r[Col.GUN_TUCK]) > 0.5):
		bad.append("mantle_jump: the view nods and the gun tucks")
	var overlap := false
	var dashed_first := false
	for r: Array in t["mantle_dash"]:
		overlap = overlap or (r[Col.DASHING] and r[Col.CLIMBING])
		dashed_first = dashed_first or (r[Col.DASHING] and count.call("mantle_dash", Col.CLIMBING) > 0)
	if overlap or not dashed_first:
		bad.append("mantle_dash: dash first, then the climb, never both")
	if min_col.call("mantle_hit", Col.HEALTH) < 100.0:
		bad.append("mantle_hit: untouchable while climbing")
	if count.call("mantle_off", Col.CLIMBING) > 0 or top_y.call("mantle_off") > 2.0:
		bad.append("mantle_off: switched off, no climb")
	# Air jumps. A jump = upward speed
	# jumping by more than 4 m/s from one frame to the next.
	var jumps := func(k: String, from := 0) -> int:
		var rows: Array = t[k]
		var n := 0
		for i in range(maxi(from, 1), rows.size()):
			if float(rows[i][Col.VY]) > 4.0 and float(rows[i][Col.VY]) - float(rows[i - 1][Col.VY]) > 4.0:
				n += 1
		return n
	var jd: Array = t["jump_double"]
	if jumps.call("jump_double") != 2 or jd[30][Col.SAVED_JUMP] or jd[30][Col.DOUBLE_JUMP] or float(jd[30][Col.VX]) < 1.0:
		bad.append(["jump_double: a jump, a steered double jump, then nothing", jumps.call("jump_double"), jd[30]])
	if jumps.call("jump_saved") != 2 or jumps.call("jump_saved_off") != 1 or jumps.call("jump_both_off") != 0:
		bad.append(["falling off: saved + double, saved off = one, both off = none",
			jumps.call("jump_saved"), jumps.call("jump_saved_off"), jumps.call("jump_both_off")])
	var kd: Array = t["wallrun_kick_double"]
	if jumps.call("wallrun_kick_double", 60) != 1 or not kd[64][Col.DOUBLE_JUMP] or kd[70][Col.DOUBLE_JUMP]:
		bad.append(["wallrun_kick_double: the wall gave the double jump back, used after the kick", kd[64], kd[70]])
	# Slide and crouch.
	var hs := func(r: Array) -> float:
		return Vector2(float(r[Col.VX]), float(r[Col.VZ])).length()
	var top_hs := func(k: String, from := 0, to := 9999) -> float:
		var m := 0.0
		var rows: Array = t[k]
		for i in range(from, mini(to, rows.size())):
			m = maxf(m, hs.call(rows[i]))
		return m
	var low_end := func(k: String) -> bool:
		var r: Array = (t[k] as Array).back()
		return r[Col.CROUCHING] and not r[Col.SLIDING] and float(r[Col.HEIGHT]) < 1.0
	var stand_end := func(k: String) -> bool:
		var r: Array = (t[k] as Array).back()
		return not r[Col.CROUCHING] and not r[Col.SLIDING] and float(r[Col.HEIGHT]) > 1.7
	if count.call("slide_hold", Col.SLIDING) < 10 or top_hs.call("slide_hold") < 13.0 or not low_end.call("slide_hold"):
		bad.append(["slide_hold: a boosted slide that ends crouched (key held)", count.call("slide_hold", Col.SLIDING), top_hs.call("slide_hold")])
	var sj: Array = t["slide_jump"]
	if not sj[44][Col.SLIDING] or not stand_end.call("slide_jump") or hs.call(sj[47]) < hs.call(sj[44]) + 1.0:
		bad.append(["slide_jump: jumping out of a slide stands you up with a speed bonus", hs.call(sj[44]), hs.call(sj[47])])
	if count.call("slide_release", Col.SLIDING) < 5 or not stand_end.call("slide_release"):
		bad.append("slide_release: let go, you stand up")
	var boosts := 0
	var st: Array = t["slide_twice"]
	for i in range(1, st.size()):
		if hs.call(st[i]) > hs.call(st[i - 1]) + 3.0:
			boosts += 1
	if boosts != 1 or count.call("slide_twice", Col.SLIDING) < 10:
		bad.append(["slide_twice: the second slide (too soon) gets no boost", boosts])
	var ss: Array = t["slide_steer"]
	if not ss[60][Col.SLIDING] or float(ss[60][Col.VX]) < 0.5:
		bad.append(["slide_steer: a slide steers toward the keys", ss[60]])
	if count.call("crouch_walk", Col.CROUCHING) < 20 or count.call("crouch_walk", Col.SLIDING) > 0 or top_hs.call("crouch_walk", 15, 44) > 3.6 or not stand_end.call("crouch_walk"):
		bad.append(["crouch_walk: crouched (no slide), slow, stands up when let go", top_hs.call("crouch_walk", 15, 44)])
	var cj: Array = t["crouch_jump"]
	if not cj[14][Col.CROUCHING] or not stand_end.call("crouch_jump") or jumps.call("crouch_jump") != 1:
		bad.append("crouch_jump: jumping from a crouch stands you up")
	var dh: Array = t["slide_downhill"]
	if count.call("slide_downhill", Col.SLIDING) < 20 or top_hs.call("slide_downhill", 40) < hs.call(dh[30]) + 2.0:
		bad.append(["slide_downhill: a slide speeds up downhill", hs.call(dh[30]), top_hs.call("slide_downhill", 40)])
	# Wall-run (the wall is on your right).
	var wr: int = count.call("wallrun_run", Col.WALLRUNNING)
	if wr < 40 or wr > 90 or not (t["wallrun_run"] as Array).any(func(r: Array) -> bool: return r[Col.WALLRUNNING] and float(r[Col.WALL_X]) < -0.9):
		bad.append(["wallrun_run: runs along the wall", wr])
	var kicked := func(k: String, from: int) -> bool:
		var rows: Array = t[k]
		for i in range(from, rows.size()):
			if float(rows[i][Col.VX]) < -3.0 and float(rows[i][Col.VY]) > 4.0:
				return true
		return false
	if count.call("wallrun_kick", Col.WALLRUNNING) == 0 or not kicked.call("wallrun_kick", 50):
		bad.append("wallrun_kick: runs, then jumps off away from the wall")
	if count.call("wallrun_still_kick", Col.WALLRUNNING) > 0 or not kicked.call("wallrun_still_kick", 20):
		bad.append("wallrun_still_kick: no run when not moving along it, still kicks off")
	var wm: Array = t["wallrun_mantle"]
	var ran_then_climbed := false
	for i in range(1, wm.size()):
		ran_then_climbed = ran_then_climbed or (wm[i - 1][Col.WALLRUNNING] and wm[i][Col.CLIMBING])
	if not ran_then_climbed or top_y.call("wallrun_mantle") < 4.5:
		bad.append(["wallrun_mantle: from the wall-run straight into a ledge climb", ran_then_climbed, top_y.call("wallrun_mantle")])
	for pair in [["wallrun_slam", Col.SLAMMING], ["wallrun_dash", Col.DASHING]]:
		var k: String = pair[0]
		var col: int = pair[1]
		var both := (t[k] as Array).any(func(r: Array) -> bool: return r[Col.WALLRUNNING] and r[col])
		if count.call(k, Col.WALLRUNNING) == 0 or count.call(k, col) == 0 or both:
			bad.append(k + ": wall-runs, then the move takes over (never both)")
	# The rope (its state: 2 = hooked) and the fist.
	var hooked_n := func(k: String, from := 0, to := 9999) -> int:
		var n := 0
		var rows: Array = t[k]
		for i in range(from, mini(to, rows.size())):
			if int(rows[i][Col.ROPE]) == 2:
				n += 1
		return n
	for k in ["rope_swing", "rope_reel", "rope_jump", "rope_dash", "rope_slam", "rope_launched", "rope_hit", "punch_rope"]:
		if hooked_n.call(k, 0, 30) < 10:
			bad.append(k + ": the hook catches the tower")
	if hooked_n.call("rope_swing", 30, 80) < 50 or hooked_n.call("rope_swing", 82) > 0:
		bad.append("rope_swing: hangs on until let go")
	if top_y.call("rope_reel") < 8.0:
		bad.append(["rope_reel: it pulls you up the tower", top_y.call("rope_reel")])
	var rj: Array = t["rope_jump"]
	if hooked_n.call("rope_jump", 32) > 0 or float(rj[31][Col.VY]) < 6.5:
		bad.append(["rope_jump: jumping lets go with an upward kick", rj[31]])
	var rd: Array = t["rope_dash"]
	if float(rd[29][Col.CHARGES]) - float(rd[32][Col.CHARGES]) < 0.9 or count.call("rope_dash", Col.DASHING) > 0 or hooked_n.call("rope_dash", 33, 45) < 12:
		bad.append("rope_dash: a dash on the rope spends a charge as a burst along the swing (no plain dash), the rope stays on")
	if count.call("rope_slam", Col.SLAMMING) == 0 or hooked_n.call("rope_slam", 32) > 0:
		bad.append("rope_slam: a slam lets go and dives")
	if hooked_n.call("rope_launched", 31, 40) == 0:
		bad.append("rope_launched: a launch keeps the rope")
	if hooked_n.call("rope_miss") > 0 or not (t["rope_miss"] as Array).any(func(r: Array) -> bool: return int(r[Col.ROPE]) == 1):
		bad.append("rope_miss: thrown at the sky, it never catches")
	if count.call("punch_ground", Col.PUNCHING) < 12 or count.call("punch_ground", Col.PUNCHING) > 30 or count.call("punch_rope", Col.PUNCHING) == 0:
		bad.append(["punches: two on the ground (one too soon), one on the rope", count.call("punch_ground", Col.PUNCHING)])
	var o: Dictionary = t["outcomes"][0]
	if float(o["perfect"][0]) != 100.0 or float(o["perfect"][1]) != 1.0 or float(o["late"][0]) >= 100.0 or float(o["souls_iframes"][0]) != 100.0 or float(o["souls_charges"]) != 1.0:
		bad.append(["dodges", o])
	return bad


## Moves meeting each other, in real steps with the real keys: what one leaves behind for the next.
func _move_fix_checks(player) -> void:
	var p = player
	var spot := Vector3(700, 0.05, 700)
	var high := Vector3(700, 12.0, 700)
	var flat := func() -> float: return Vector2(p.velocity.x, p.velocity.z).length()
	# A slam keeps as much of your sideways speed as slam_keep_horizontal says (it used to keep all of it, whatever it said).
	var keep: float = p.slam.slam_keep_horizontal
	var kept := {}
	for k: float in [1.0, 0.25, 0.0]:
		p.slam.slam_keep_horizontal = k
		var at := {}
		await _mt_run(p, high, 14, [[5, "press", "slide"]], func(f: int) -> void:
			if f == 2:
				p.velocity = Vector3(0, 0, -16)
			if f == 5:
				at["before"] = flat.call()
			if f == 9:
				at["during"] = flat.call() if p.slam.active() else -1.0)
		kept[k] = snappedf(at["during"] / at["before"], 0.01)
	p.slam.slam_keep_horizontal = keep
	_check("slam: it keeps the share of your sideways speed its setting says (1, 0.25, 0)", kept == {1.0: 1.0, 0.25: 0.25, 0.0: 0.0}, kept)

	# Jump pressed just after a jump pad threw you: the pad's throw stays, letting go doesn't cut it.
	var pad := {"top": 0.0, "plain": 0.0}
	for how: String in ["plain", "top"]:
		await _mt_run(p, spot, 30, [[6, "press", "jump"], [9, "release", "jump"]] if how == "top" else [], func(f: int) -> void:
			if f == 4:
				p.launch(Vector3(0, maxf(18.0, p.jump_velocity * 1.2), 0))   # (harder than your jump, however heavy that is)
			if f > 4:
				pad[how] = maxf(pad[how], p.global_position.y))
	_check("jump pad: jumping right after it never takes its height away", pad["plain"] > 4.0 and pad["top"] >= pad["plain"] - 0.1, pad)

	# Hooked off a wall-run: the wall-run is over (no leaning view, no refilled blast jumps).
	var wall := _test_box(spot + Vector3(0.8, 19.95, -14), Vector3(0.4, 40, 30))   # (taller than any jump they tune: over its top there is no wall to run on)
	var beam := _test_box(spot + Vector3(-6, 14, -30), Vector3(6, 2, 2))
	await physics_frame
	var on := {"wall": false, "rope": 0, "both": 0}
	await _mt_run(p, spot, 80, [[0, "press", "move_forward"], [20, "press", "jump"], [22, "release", "jump"], [45, "press", "grapple"]], func(f: int) -> void:
		if f == 44:
			on["wall"] = p.wallrun.active()
			var to: Vector3 = beam.global_position - p.camera.global_position
			p.rotation.y = atan2(-to.x, -to.z)
			p.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		if f > 46 and p.grapple.is_pulling():
			on["rope"] += 1
			if on["rope"] > 2 and p.wallrun.active():
				on["both"] += 1)
	wall.queue_free()
	beam.queue_free()
	_check("wall-run: hooking off the wall ends it", on["wall"] and on["rope"] > 5 and on["both"] == 0, on)

	# Staggered in the middle of a climb: you fall off it, and it doesn't pick up again afterwards.
	# (the ledge is as high as you can just grab it when you get there, however fast they tuned you to run and jump: first the same way without it)
	var there := [-1.0]
	await _mt_run(p, spot, 40, [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"]], func(_f: int) -> void:
		if there[0] < 0.0 and p.global_position.z <= spot.z - 1.6:
			there[0] = p.global_position.y)
	var top: float = there[0] + 0.45
	var ledge := _test_box(spot + Vector3(0, top * 0.5, -4), Vector3(4, top, 4))
	await physics_frame
	var climb := {"at": -1, "after": 0, "y": 99.0}
	var climbs: bool = p.mantle.mantle_enabled
	p.mantle.mantle_enabled = true   # (the user has climbing off in MAIN: this is about a climb)
	var inv: bool = p.invulnerable
	p.invulnerable = false
	await _mt_run(p, spot, 110, [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"]], func(f: int) -> void:
		if climb["at"] < 0 and p.mantle.active() and p.mantle.phase_t() > 0.1:
			climb["at"] = f
			Input.action_release("move_forward")
			p.stagger(0.5)
		elif climb["at"] >= 0 and f > climb["at"] + 1:
			climb["after"] += 1 if p.mantle.active() else 0
			climb["y"] = p.global_position.y)
	p.invulnerable = inv
	_check("mantle: staggered mid-climb, you fall and the climb doesn't go on by itself later", climb["at"] >= 0 and climb["after"] == 0 and climb["y"] < 0.5, [climb, "ledge", snappedf(top, 0.01)])

	# Something draws you its way all through a climb (a doorway): it can't move you then, and none of it is saved up for when you're over the edge.
	var pull := {"climbing": 0, "over": -1, "jumped": 0.0}
	await _mt_run(p, spot, 110, [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"]], func(f: int) -> void:
		if p.mantle.active():
			p.draw_in(Vector3(6.0, 0.0, 0.0))
			pull["climbing"] += 1
		elif pull["climbing"] > 0 and pull["over"] < 0:
			pull["over"] = f
			Input.action_release("move_forward")
		pull["jumped"] = maxf(pull["jumped"], absf(p.global_position.x - spot.x)))
	p.mantle.mantle_enabled = climbs
	ledge.queue_free()
	_check("drawn somewhere during a climb: no sudden jump to the side as you come over the edge", pull["climbing"] > 3 and pull["over"] > 0 and pull["jumped"] < 0.15, pull)

	# Climb From The Ground, and a climb that starts in the very step you land: one landing, not one for every step of the climb.
	var from_ground: bool = p.mantle.mantle_from_ground
	p.mantle.mantle_enabled = true
	p.mantle.mantle_from_ground = true
	var step := _test_box(spot + Vector3(0, p.mantle.mantle_reach * 0.4, -4), Vector3(4, p.mantle.mantle_reach * 0.8, 4))
	await physics_frame
	var lands := {"landed": 0, "climbing": 0, "landed in the climb": -1}
	var count := func(_f: float) -> void: lands["landed"] += 1
	await _mt_run(p, spot + Vector3(0, 1.5, -1.3), 60, [], func(f: int) -> void:
		if f == 0:
			p.landed.connect(count)
		elif p.is_on_floor() and lands["landed"] == 0:   # (it touched the floor: the next step lands, and climbs)
			Input.action_press("move_forward")
			Input.action_press("jump")
		if p.mantle.active():
			lands["climbing"] += 1
			lands["landed in the climb"] = lands["landed"])
	p.landed.disconnect(count)
	p.mantle.mantle_from_ground = from_ground
	p.mantle.mantle_enabled = climbs
	step.queue_free()
	_check("mantle: a climb that starts as you land is one landing, not one for every step of it", lands["climbing"] >= 3 and lands["landed in the climb"] == 1, lands)

	# A dash still going as the 3-2-1 takes your controls is over: it doesn't go on by itself at GO.
	var dashed := {"dashing": false, "after": 0.0}
	await _mt_run(p, spot, 50, [[2, "press", "dash"], [4, "release", "dash"]], func(f: int) -> void:
		if f == 5:
			dashed["dashing"] = p.is_dashing()
			p.controls_locked = true
		elif f == 35:
			p.controls_locked = false
		elif f > 35:
			dashed["after"] = maxf(dashed["after"], p.get_horizontal_speed()))
	p.controls_locked = false
	_check("hands off (the 3-2-1): a dash it cuts short doesn't go on at GO", dashed["dashing"] and dashed["after"] < 0.1, dashed)

	# A punch on its way, and the sparks of a slide, as your hands go off: neither stays hanging there till GO.
	var left := {"arm": false, "arm after": true, "sparks": false, "sparks after": true, "parries": true}
	await _mt_run(p, spot, 60, [[2, "press", "move_forward"], [20, "press", "slide"]], func(f: int) -> void:
		if f == 34:
			p.fist.punch()
		elif f == 37:
			left["arm"] = p.fist.arm_out()
			left["sparks"] = p.slide_sparks.emitting
			p.controls_locked = true
		elif f == 42:
			left["arm after"] = p.fist.arm_out()
			left["sparks after"] = p.slide_sparks.emitting
			left["parries"] = p.fist.since_punch <= p.fist.parry_window
		elif f == 50:
			p.controls_locked = false)
	p.controls_locked = false
	_check("hands off (the 3-2-1): a punch and a slide's sparks are over at once, not frozen till GO", left["arm"] and left["sparks"] and not left["arm after"] and not left["sparks after"] and not left["parries"], left)

	# A jump pressed in the air just before the 3-2-1 takes your controls (too early, waiting for the ground): it doesn't come out by itself at GO, seconds later.
	var jumps := [p.air_jump.saved_air_jump, p.double_jump.double_jump]
	_mt_set_jumps(p, false, false)   # (else the press is a jump in the air)
	var go := {"in the air": false, "waiting": false, "landed": false, "up": 0.0}
	await _mt_run(p, spot, 75, [[12, "press", "jump"], [15, "release", "jump"]], func(f: int) -> void:
		if f == 0:
			p.global_position.y += 2.5   # (falling long enough that it isn't a jump just off a ledge any more)
		elif f == 14:   # (a press reaches the step a tick after it's made)
			go["in the air"] = not p.is_on_floor() and p.velocity.y < 0.0
			go["waiting"] = p._jump_buffer > 0.0
			p.controls_locked = true
		elif f == 50:
			go["landed"] = p.is_on_floor()
			p.controls_locked = false
		elif f > 50:
			go["up"] = maxf(go["up"], p.global_position.y - spot.y))
	p.controls_locked = false

	# The same press as you fall out of the world: back at the start, you don't jump.
	var back := {"waiting": false, "there": false, "up": 0.0}
	await _mt_run(p, spot, 50, [[12, "press", "jump"], [15, "release", "jump"]], func(f: int) -> void:
		if f == 0:
			p.global_position.y += 2.5
		elif f == 14:
			back["waiting"] = p._jump_buffer > 0.0 and not p.is_on_floor()
			p.respawn(Transform3D(p.global_basis, spot))
			back["there"] = p.global_position.is_equal_approx(spot)
		elif f > 14:
			back["up"] = maxf(back["up"], p.global_position.y - spot.y))
	_check("a jump pressed as you fall out of the world doesn't come out where you come back", back["waiting"] and back["there"] and back["up"] < 0.1, back)
	_mt_set_jumps(p, jumps[0], jumps[1])
	_check("hands off (the 3-2-1): a jump pressed just before it doesn't happen at GO", go["in the air"] and go["waiting"] and go["landed"] and go["up"] < 0.1, go)
	await _mt_reset(p, spot)
	root.get_node("MoveTraceFloor").queue_free()


func _move_trace_checks(player) -> void:
	var p = player
	var spot := Vector3(700, 0.05, 700)
	var high := Vector3(700, 7.0, 700)
	var traces := {}
	p.slam.slam_hold = false   # (recorded with one press slamming all the way; holding it: _slam_hold_checks)
	p.slam.slam_slide_normal = false   # (recorded with the fall becoming slide speed; the normal slide: _instant_checks)
	p.slide.slide_instant_stop = false   # (recorded with the slide's speed fading; the instant stop: _instant_checks)
	# Dash: on the ground forward, twice in a row (both charges), then recharging.
	traces["dash_ground_twice"] = await _mt_run(p, spot, 110, [[0, "press", "move_forward"], [5, "press", "dash"], [7, "release", "dash"], [20, "press", "dash"], [22, "release", "dash"], [40, "press", "dash"], [42, "release", "dash"]])   # (the one at 20 is in the cooldown: nothing)
	# Dash with no keys held: straight ahead. And sideways.
	traces["dash_still"] = await _mt_run(p, spot, 40, [[3, "press", "dash"], [5, "release", "dash"]])
	traces["dash_strafe"] = await _mt_run(p, spot, 40, [[0, "press", "move_left"], [3, "press", "dash"], [5, "release", "dash"]])
	# In the air: jump, dash, fall; and a slam pressed during that air dash (refused).
	traces["dash_air"] = await _mt_run(p, spot, 70, [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [14, "press", "dash"], [16, "release", "dash"], [16, "press", "slide"], [18, "release", "slide"]])
	# Slam from high up: plain, then holding slide (turns the fall into a slide), then with
	# keys held at landing, then a dash cancelling it half-way, then a jump pressed mid-slam.
	traces["slam_plain"] = await _mt_run(p, high, 50, [[2, "press", "slide"], [4, "release", "slide"]])
	traces["slam_slide"] = await _mt_run(p, high, 60, [[0, "press", "move_forward"], [3, "press", "slide"]])
	traces["slam_slide_strafe"] = await _mt_run(p, high, 60, [[3, "press", "slide"], [8, "press", "move_right"]])
	traces["slam_dash_cancel"] = await _mt_run(p, high + Vector3.UP * 6.0, 60, [[0, "press", "move_forward"], [2, "press", "slide"], [4, "release", "slide"], [8, "press", "dash"], [10, "release", "dash"]])
	traces["slam_jump"] = await _mt_run(p, high, 50, [[2, "press", "slide"], [4, "release", "slide"], [8, "press", "jump"], [10, "release", "jump"]])
	# A launch (jump pad) mid-dash ends the dash.
	traces["dash_launched"] = await _mt_run(p, spot, 40, [[0, "press", "move_forward"], [3, "press", "dash"], [5, "release", "dash"]],
		func(f: int) -> void:
			if f == 6:
				p.launch(Vector3(0, 9, 0)))
	# Air jumps: the double jump (steered), a third press does nothing; falling off: the saved
	# jump then the double; each switched off.
	var twice := [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [20, "press", "move_right"], [22, "press", "jump"], [24, "release", "jump"], [40, "press", "jump"], [42, "release", "jump"]]
	traces["jump_double"] = await _mt_run(p, spot, 70, twice)
	var fall_presses := [[15, "press", "jump"], [17, "release", "jump"], [30, "press", "jump"], [32, "release", "jump"]]
	traces["jump_saved"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, false, true)
	traces["jump_saved_off"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, false, false)
	traces["jump_both_off"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, true, true)
	# Slide and crouch (one key: fast = slide, slow = crouch).
	var run := [[0, "press", "move_forward"]]
	traces["slide_hold"] = await _mt_run(p, spot, 280, run + [[30, "press", "slide"]])
	traces["slide_jump"] = await _mt_run(p, spot, 80, run + [[30, "press", "slide"], [45, "press", "jump"], [47, "release", "jump"]])
	traces["slide_release"] = await _mt_run(p, spot, 70, run + [[30, "press", "slide"], [45, "release", "slide"]])
	traces["slide_twice"] = await _mt_run(p, spot, 90, run + [[30, "press", "slide"], [38, "release", "slide"], [44, "press", "slide"], [60, "release", "slide"]])
	traces["slide_steer"] = await _mt_run(p, spot, 70, run + [[30, "press", "slide"], [34, "press", "move_right"]])
	traces["crouch_walk"] = await _mt_run(p, spot, 70, [[3, "press", "slide"], [10, "press", "move_forward"], [45, "release", "slide"]])
	traces["crouch_jump"] = await _mt_run(p, spot, 50, [[3, "press", "slide"], [15, "press", "jump"], [17, "release", "jump"]])
	# Downhill: a 10° ramp (high end behind you), a slide speeds up on it.
	var ramp := _test_box(spot + Vector3(20, 2.6, -12), Vector3(6, 0.5, 34))
	ramp.rotation.x = deg_to_rad(-10.0)
	await physics_frame
	traces["slide_downhill"] = await _mt_run(p, spot + Vector3(20, 5.9, 2), 110, run + [[25, "press", "slide"]])
	ramp.queue_free()
	await physics_frame
	# Mantle: a 2.2 m ledge (too high to jump onto) 2 m ahead, there only for these runs.
	var ledge := _test_box(spot + Vector3(0, 1.05, -4), Vector3(4, 2.2, 4))
	await physics_frame
	var climb := [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"], [34, "release", "move_forward"]]
	var mantle_sounds := [0]   # (its sound: the mantled signal, once per climb; the traces hold the rest)
	var count_mantle := func() -> void: mantle_sounds[0] += 1
	p.mantled.connect(count_mantle)
	traces["mantle_jump"] = await _mt_run(p, spot, 70, climb)
	p.mantled.disconnect(count_mantle)
	_check("mantle: one climb, one mantle sound", mantle_sounds[0] == 1, mantle_sounds[0])
	traces["mantle_run_in"] = await _mt_run(p, spot + Vector3(0, 0, 8), 90, [[0, "press", "move_forward"], [42, "press", "jump"], [60, "release", "jump"], [66, "release", "move_forward"]])
	traces["mantle_dash"] = await _mt_run(p, spot + Vector3(0, 0, 4), 70, [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [14, "press", "dash"], [16, "release", "dash"], [50, "release", "move_forward"]])
	var hit_once := [false]
	traces["mantle_hit"] = await _mt_run(p, spot, 70, climb,
		func(_f: int) -> void:
			if _mt_mantling(p) and not hit_once[0]:
				hit_once[0] = true
				p.take_hit(20.0, Vector3.FORWARD, "test"))
	# A jump pad mid-climb doesn't break the climb.
	var launched := [false]
	traces["mantle_launched"] = await _mt_run(p, spot, 70, climb,
		func(_f: int) -> void:
			if _mt_mantling(p) and not launched[0]:
				launched[0] = true
				p.launch(Vector3(0, 9, 0)))
	_mt_set_mantle_on(p, false)
	traces["mantle_off"] = await _mt_run(p, spot, 70, climb)
	_mt_set_mantle_on(p, true)
	ledge.queue_free()
	await physics_frame
	# Wall-run: a long wall on your right (its face 0.6 m away), there only for these runs.
	var wall := _test_box(spot + Vector3(0.8, 4.95, -14), Vector3(0.4, 10, 30))
	await physics_frame
	var along := [[0, "press", "move_forward"], [20, "press", "jump"], [22, "release", "jump"]]
	traces["wallrun_run"] = await _mt_run(p, spot, 110, along)
	traces["wallrun_kick"] = await _mt_run(p, spot, 80, along + [[50, "press", "jump"], [52, "release", "jump"]])
	traces["wallrun_kick_double"] = await _mt_run(p, spot, 90, along + [[50, "press", "jump"], [52, "release", "jump"], [66, "press", "jump"], [68, "release", "jump"]])
	traces["wallrun_still_kick"] = await _mt_run(p, spot, 50, [[0, "press", "move_right"], [2, "press", "jump"], [4, "release", "jump"], [20, "press", "jump"], [22, "release", "jump"]])
	traces["wallrun_slam"] = await _mt_run(p, spot, 80, along + [[50, "press", "slide"], [52, "release", "slide"]])
	traces["wallrun_dash"] = await _mt_run(p, spot, 80, along + [[50, "press", "dash"], [52, "release", "dash"]])
	# A ledge across the wall-run: climb it straight from the wall.
	var cap := _test_box(spot + Vector3(-0.45, 2.25, -9), Vector3(2.1, 4.5, 4))
	await physics_frame
	traces["wallrun_mantle"] = await _mt_run(p, spot, 80, along + [[60, "release", "move_forward"]])
	cap.queue_free()
	await physics_frame
	wall.queue_free()
	await physics_frame
	# The rope and the punch: a tower 16 m ahead, aimed at high on its face. Swing (no keys),
	# reel in (W), jump off, a rope dash, a slam off the rope, a launch and a hit while on it,
	# a miss (aimed at the sky), a punch on the ground and one on the rope.
	var tower := _test_box(spot + Vector3(0, 6, -16), Vector3(4, 12, 4))
	await physics_frame
	var aim_tower := func(f: int) -> void:
		if f == 0:
			p.head.rotation.x = atan2(9.0 - 1.6, 14.0)
	var hook := [[2, "press", "grapple"]]
	traces["rope_swing"] = await _mt_run(p, spot, 90, hook + [[12, "press", "move_back"], [80, "release", "grapple"]], aim_tower)   # (S held: a swing)
	traces["rope_reel"] = await _mt_run(p, spot, 110, hook + [[0, "press", "move_forward"]], aim_tower)
	traces["rope_jump"] = await _mt_run(p, spot, 70, hook + [[30, "press", "jump"], [32, "release", "jump"]], aim_tower)
	traces["rope_dash"] = await _mt_run(p, spot, 70, hook + [[12, "press", "move_back"], [30, "press", "dash"], [32, "release", "dash"]], aim_tower)
	traces["rope_slam"] = await _mt_run(p, spot, 70, hook + [[30, "press", "slide"], [32, "release", "slide"]], aim_tower)
	traces["rope_launched"] = await _mt_run(p, spot, 70, hook, func(f: int) -> void:
		aim_tower.call(f)
		if f == 30:
			p.launch(Vector3(3, 8, 0)))
	traces["rope_hit"] = await _mt_run(p, spot, 70, hook, func(f: int) -> void:
		aim_tower.call(f)
		if f == 30:
			p.take_hit(20.0, Vector3.FORWARD, "test"))
	traces["rope_miss"] = await _mt_run(p, spot, 60, hook + [[40, "release", "grapple"]], func(f: int) -> void:
		if f == 0:
			p.head.rotation.x = deg_to_rad(80.0))
	traces["punch_ground"] = await _mt_run(p, spot, 50, [], func(f: int) -> void:
		if f == 5 or f == 12 or f == 40:   # (the second is too soon: cooldown)
			p.fist.punch() if p.fist.get("_cd") <= 0.0 else null)
	traces["punch_rope"] = await _mt_run(p, spot, 60, hook, func(f: int) -> void:
		aim_tower.call(f)
		if f == 25:
			p.fist.punch())
	tower.queue_free()
	await physics_frame
	# Hits: one in the first moments of a dash (a perfect dodge: no damage, the dash back), one
	# later in the dash (hurts), and with Souls rules one inside the dash's untouchable time.
	var outcome := {}
	await _mt_reset(p, spot)
	var dodges := [0, 0]
	var c1: Callable = func() -> void: dodges[0] += 1
	var c2: Callable = func() -> void: dodges[1] += 1
	p.dodged.connect(c1)
	p.perfect_dodged.connect(c2)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	var before_hit: float = _mt_charges(p)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["perfect"] = [p.health, snappedf(_mt_charges(p) - before_hit, 0.01), dodges.duplicate()]
	await _mt_reset(p, spot)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(int(p.dash.perfect_dodge_window * 60.0) + 3)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["late"] = [p.health, dodges.duplicate()]
	p.souls_rules = true
	await _mt_reset(p, spot)
	outcome["souls_charges"] = _mt_charges(p)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(int(p.dash.perfect_dodge_window * 60.0) + 2)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["souls_iframes"] = [p.health, dodges.duplicate()]
	p.souls_rules = false
	p.dodged.disconnect(c1)
	p.perfect_dodged.disconnect(c2)
	await _mt_reset(p, spot)
	root.get_node("MoveTraceFloor").queue_free()
	traces["outcomes"] = [outcome]
	var sane := _mt_sanity(JSON.parse_string(JSON.stringify(traces)))
	_check("move traces: every scenario does what it's for (two dashes, slams land, slide only when held, a dash ends a slam, a launch ends a dash, dodges, mantles climb and are untouchable, wall-runs and kicks, air jumps, slides and crouches, the rope catches, swings, reels, lets go on a jump or a slam and holds through a dash or a launch, punches)", sane.is_empty(), sane)
	_compare_traces(MT_FILE, traces, "movetrace", "move traces: every move (dash, slam, mantle, wall-run, air jumps, slide, crouch, the rope, the punch) moves exactly as recorded and dodges the same")


## The hook under the 3-2-1 (your hands are off, so nothing of it is drawn or moved on till GO), with both of its looks, on the tower of _grapple_checks.
func _hook_hands_off_checks(player) -> void:
	var g = player.grapple
	var keep := [g.chain_hook, g.hold_to_hang]
	g.hold_to_hang = false
	var shown := func() -> bool: return g.old_rope.line.visible or g.old_rope.ball.visible or g.gear.claw.visible or g.gear.chain.visible
	var rows := []
	for chain: bool in [true, false]:
		g.chain_hook = chain
		for how: String in ["hooked", "respawned"]:
			_put(player, Vector3(-30, 0.05, 30.3))
			player.rotation.y = 0.0
			player.head.rotation.x = 0.0
			await _until(func() -> bool: return g.state == g.IDLE and g.cooldown_left() <= 0.0, 120)
			g.fire()
			await _until(func() -> bool: return g.state == g.HOOKED, 60)
			await _frames(3)
			var row := [chain, how, g.state == g.HOOKED and shown.call()]
			if how == "respawned":
				player.respawn()
			player.controls_locked = true
			await _frames(5)
			row.append(shown.call())
			await _frames(20)
			player.controls_locked = false
			await _frames(3)
			rows.append(row + [g.state == g.IDLE, shown.call(), g.last_end])
	_check("grapple: the 3-2-1 takes your hands off the rope (or you respawn into it): no rope, claw or chain stays hanging in the air, and it doesn't pull you on at GO",
		rows.all(func(r: Array) -> bool: return r[2] and not r[3] and r[4] and not r[5] and r[6] == (&"stopped" if r[1] == "hooked" else &"respawn")), rows)
	# A hook press with nothing in reach waits a moment: cut off by the 3-2-1, it isn't thrown at GO.
	_put(player, Vector3(-30, 0.05, 30.3))
	player.rotation.y = 0.0
	player.head.rotation.x = 1.4   # (the sky)
	await _until(func() -> bool: return g.state == g.IDLE and g.cooldown_left() <= 0.0, 120)
	await _frames(5)
	var thrown: int = g.shots
	Input.action_press("grapple")
	await _frames(3)
	var waiting: bool = g._buffer_t > 0.0 and g.shots == thrown
	player.controls_locked = true
	Input.action_release("grapple")
	await _frames(20)
	player.controls_locked = false
	await _frames(30)
	_check("grapple: a hook press still waiting as the 3-2-1 begins isn't thrown at GO", waiting and g.shots == thrown, [waiting, g.shots - thrown])
	player.head.rotation.x = 0.0
	g.chain_hook = keep[0]
	g.hold_to_hang = keep[1]


## What you hooked goes away (an enemy whose body is cleared, a wall that is taken out, cover that breaks): the rope lets go, and a hook still
## flying at it catches nothing. S is held: a swing ends by nothing else.
func _hook_gone_checks(player) -> void:
	var g = player.grapple
	var at := Vector3(0, 300, 1700)
	var ground := _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var rows := []
	for what: String in ["enemy", "wall", "cover"]:
		for when: String in ["held", "flying"]:
			var spot := at + Vector3(0, 0, -16)
			var thing: Node3D
			if what == "enemy":
				thing = _spawn_fighter(spot, {"max_health": 5000.0}, "res://scenes/enemies/hasp.tscn")
			elif what == "wall":
				thing = _test_box(spot + Vector3.UP * 2.0, Vector3(3, 4, 1))
			else:
				thing = load("res://scripts/enemies/arena/arena_piece.gd").new()
				var shape := CollisionShape3D.new()
				shape.shape = BoxShape3D.new()
				shape.shape.size = Vector3(3, 4, 1)
				thing.add_child(shape)
				root.add_child(thing)
				thing.global_position = spot + Vector3.UP * 2.0
			g.release()
			_put(player, at + Vector3(0, 0.1, 0))
			await _until(func() -> bool: return g.state == g.IDLE and g.cooldown_left() <= 0.0, 120)
			await _frames(5)
			_aim_at(player, _combat().center(thing) if what == "enemy" else thing.global_position)
			await _frames(2)
			Input.action_press("move_back")
			g.fire()
			var on_it: bool = g.state == g.FLYING and g.caught == thing
			g.last_end = &""
			if when == "held":
				await _until(func() -> bool: return g.state == g.HOOKED, 60)
				await _frames(5)
				on_it = on_it and g.state == g.HOOKED
			if what == "cover":
				thing.break_now()
			else:
				thing.free()
			var held := 0
			for i in 20:
				await physics_frame
				held += 1 if g.state == g.HOOKED else 0
			Input.action_release("move_back")
			rows.append([what, when, on_it, held, g.last_end])
			if is_instance_valid(thing):
				thing.free()
	ground.queue_free()
	g.release()
	await _until(func() -> bool: return g.state == g.IDLE and g.cooldown_left() <= 0.0, 120)
	_check("grapple: what you hooked is gone (an enemy, a wall, broken cover): the rope lets go of it at once, and a hook still flying at it never catches",
		rows.all(func(r: Array) -> bool: return r[2] and r[3] <= 1 and r[4] == (&"gone" if r[1] == "held" else &"")), rows)


## The ride: it takes you there, whatever is hooked, and only you end it (or being truly stuck).
func _hook_ride_checks(player) -> void:
	var g = player.grapple
	var keep := {}
	for k: String in ["hold_to_hang", "arrive_keep", "ledge_pop", "stuck_time", "max_speed", "pull_accel", "gravity_scale", "aim_assist_deg"]:
		keep[k] = g.get(k)
	g.hold_to_hang = false
	var ready_again := func() -> void:
		g.release()
		for k: String in ["move_forward", "move_back"]:
			Input.action_release(k)
		await _until(func() -> bool: return g.state == g.IDLE and g.cooldown_left() <= 0.0)
	# One hook, from standing at `from` aimed at `at`: [caught how, why it ended, seconds on it, the speed it came in with, the speed after].
	var ride := func(from: Vector3, at: Vector3, speed := Vector3.ZERO) -> Array:
		await ready_again.call()
		_put(player, from)
		_aim_at(player, at)
		await _frames(2)
		player.velocity = speed
		g.last_end = &""
		if not g.fire():
			return ["not thrown"]
		await _until(func() -> bool: return g.state != g.FLYING)
		var came := 0.0
		var on := 0
		while g.is_pulling() and on < 360:
			came = player.velocity.length()
			on += 1
			await physics_frame
		return [g.last_catch, g.last_end, on / 60.0, came, player.velocity.length()]
	var floor_box := _test_box(Vector3(500, -0.5, 40), Vector3(120, 1, 160))
	# Ledge tops from below, near and far, straight on and from the side: you end up on top, every time
	# (their own rim used to cut the rope), with and without W (a climb used to take you off it).
	var tower := _test_box(Vector3(500, 6, -15), Vector3(30, 12, 30))   # its face at z = 0, its top at 12
	await _frames(2)
	g.arrive_keep = 0.2   # (all of 50 m/s would carry you on across the 30 m top and off its far side)
	var bad := []
	var tops := 0
	for c: Array in [[6.0, 0.0], [12.0, 0.0], [20.0, 0.0], [30.0, 0.0], [12.0, 12.0], [25.0, -12.0]]:   # [metres off the wall, metres to the side]
		for w: bool in [false, true]:
			await ready_again.call()
			if w:
				Input.action_press("move_forward")
			var r: Array = await ride.call(Vector3(500 + c[1], 0.05, c[0]), Vector3(500, 12.3, 0))   # (just over the edge: the aim help takes the top)
			tops += 1 if r[0] == "ledge" else 0
			var up := await _until(func() -> bool: return player.is_on_floor(), 240)
			if r[1] != &"arrived" or not up or player.global_position.y < 11.9:
				bad.append([c, w, r, player.global_position])
	_check("hook ride: a ledge top hooked from below always takes you up over its rim and onto it (12 hooks: near, far, from the side, with and without W)", bad.is_empty() and tops == 12, [tops, bad])
	# Aimed at the wall itself, a bit under its edge (Ledge Search Height, 1.2 m): the top too. Lower: the wall.
	var under := []
	for d: float in [0.3, 1.0, 1.6]:
		var r: Array = await ride.call(Vector3(500, 0.05, 12), Vector3(500, 12.0 - d, 0))
		await _until(func() -> bool: return player.is_on_floor(), 240)
		under.append([d, r[0], r[1], snappedf(player.global_position.y, 0.1)])
	g.ledge_pick = false
	await ready_again.call()
	_put(player, Vector3(500, 0.05, 12))
	_aim_at(player, Vector3(500, 11.7, 0))
	await _frames(2)
	var plain: String = g.aiming.find().get("how", "")
	g.ledge_pick = true
	_check("hook ride: aimed at the wall 0.3 and 1 m under its edge you end up on top; 1.6 m under (past Ledge Search Height) or with Prefer Ledges off it's the wall",
		under[0][1] == "ledge" and under[0][3] >= 11.9 and under[1][1] == "ledge" and under[1][3] >= 11.9 and under[2][1] == "aim" and plain == "aim", [under, plain])
	g.arrive_keep = keep["arrive_keep"]
	# A wall 39 m off, without touching a key: all the way (it used to stop pulling after Pull Time).
	var wall := _test_box(Vector3(500, 20, 80), Vector3(30, 40, 2))
	await _frames(2)
	var far: Array = await ride.call(Vector3(500, 0.05, 42), Vector3(500, 14, 79))
	_check("hook ride: a wall 39 m away pulls you all the way with no key held", far[1] == &"arrived", far)
	# Coming in fast from the side: no flying past it and round.
	var side: Array = await ride.call(Vector3(500, 0.05, 62), Vector3(500, 10, 79), Vector3(45, 0, 0))
	_check("hook ride: going 45 m/s sideways, it still turns you to the hook, and no speed is lost", side[1] == &"arrived" and side[3] > 44.0, side)
	# Max Pull Speed holds flat and steep alike, and never slows what you came with.
	g.gravity_scale = 0.0
	g.pull_accel = 150.0
	g.max_speed = 30.0
	var flat: Array = await ride.call(Vector3(500, 0.05, 50), Vector3(500, 1.7, 79))
	var quick: Array = await ride.call(Vector3(500, 0.05, 50), Vector3(500, 1.7, 79), Vector3(0, 0, 45))
	_check("hook ride: Max Pull Speed 30 holds on a flat hook too; hooked at 45 m/s you stay at 45 or more", absf(flat[3] - 30.0) < 0.5 and quick[3] > 44.5, [flat, quick])
	# Speed Kept On Arrival.
	g.ledge_pop = 0.0
	var left := []
	for k: float in [1.0, 0.5, 0.0]:
		g.arrive_keep = k
		var r: Array = await ride.call(Vector3(500, 0.05, 50), Vector3(500, 5.0, 79))
		left.append(snappedf(r[4], 0.1))
	_check("hook ride: Speed Kept On Arrival 1 / 0.5 / 0: all of 30 m/s, half, a stop", absf(left[0] - 30.0) < 1.0 and absf(left[1] - 15.0) < 1.0 and left[2] < 0.6, left)
	# Something in the way: after Let Go When Stuck it lets go; at 0 it holds on.
	var stuck := []
	for s: float in [0.5, 0.0]:
		g.stuck_time = s
		await ready_again.call()
		_put(player, Vector3(500, 0.05, 60))
		_aim_at(player, Vector3(500, 1.7, 79))
		await _frames(2)
		g.last_end = &""
		g.fire()
		await _until(func() -> bool: return g.is_pulling())
		var lid := _test_box(Vector3(500, 10, 70), Vector3(30, 20, 1))
		var n := 0
		while g.is_pulling() and n < 150:
			n += 1
			await physics_frame
		stuck.append([g.last_end, g.is_pulling(), n])
		lid.free()
	_check("hook ride: Let Go When Stuck: a wall shut in front of you ends it after 0.5 s; 0 = it holds on", stuck[0][0] == &"stuck" and stuck[1][1], stuck)
	await ready_again.call()
	for k: String in keep:
		g.set(k, keep[k])
	for b: Node in [floor_box, tower, wall]:
		b.queue_free()
	await _frames(2)


## How the hook looks (Chain Hook): the launcher comes up, the chain runs from its mouth to the claw, the claw bites where it
## caught, and it's all gone again after you let go. (Standing where the crosshair is on a block.)
func _chain_hook_checks(player, g) -> void:
	var gear = g.gear
	var fx = root.get_node("Fx")
	_check("chain hook: nothing of it shows before you throw it", g.chain_hook and gear.is_inside_tree() and not gear.launcher.visible and not gear.claw.visible and not gear.chain.visible)
	var bites: int = gear.bites
	var sprays := func() -> int: return fx.world().get_children().filter(func(n) -> bool: return n is GPUParticles3D).size()
	var before: int = sprays.call()
	var threw: bool = g.fire()
	for i in 2:   # (the first one: the claw is still in the barrel)
		await physics_frame
		await process_frame
	var out := [threw, gear.launcher.visible, gear.claw.visible, gear.chain.visible, gear.up >= 0.35, g.old_rope.line.visible or g.old_rope.ball.visible]
	var due: Array = load("res://scripts/fx/with_the_picture.gd")._due
	var its: Array = [gear._smoke, gear._grind].map(func(p) -> bool: return p.visible or due.has(p))
	_check("chain hook: thrown, the launcher, the chain and the claw are there within two frames, and the old rope isn't", out == [true, true, true, true, true, false], out)
	var got: bool = await _until(func() -> bool: return g.is_pulling(), 60)
	await process_frame
	await process_frame
	var off: float = gear.claw.global_position.distance_to(g.bite_point())
	var from: Vector3 = gear._skin.get_shader_parameter("from")
	var to: Vector3 = gear._skin.get_shader_parameter("to")
	_check("chain hook: the claw bites where the hook caught (sparks and pieces), the chain runs from the launcher's mouth to its ring",
		got and gear.bites == bites + 1 and off < 0.05 and sprays.call() >= before + 2 and from.distance_to(gear._mouth.global_position) < 0.05
		and to.distance_to(gear._ring.global_position) < 0.05 and gear.chain.multimesh.visible_instance_count > 10, [got, gear.bites - bites, off, sprays.call() - before, gear.chain.multimesh.visible_instance_count])
	g.release()
	var gone: bool = await _until(func() -> bool: return not gear.launcher.visible and not gear.claw.visible and not gear.chain.visible, 120)
	_check("chain hook: let go, and it's all off the screen again", gone and g.state == g.IDLE, [gone, g.state, gear.up])
	_check("chain hook: the launcher's smoke and sparks come with it, with the next picture (or every throw waits for the one being drawn), and go with it",
		its == [true, true] and not gear._smoke.visible and not gear._grind.visible and not due.has(gear._smoke), [its, gear._smoke.visible, gear._grind.visible])
	# An enemy bleeds (no sparks, no pieces): one spray, not two.
	before = sprays.call()
	fx.hook_bite(player.global_position + Vector3.UP * 3.0, Vector3.UP, null, true)
	_check("chain hook: an enemy it bites bleeds", sprays.call() == before + 1)
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(7.2 - 1.6, 10.0)
	await _frames(int(g.cooldown * 60.0) + 15)


# Grappling hook: hook a block up high, get reeled in, keep speed on release; a miss comes back.
func _grapple_checks(player) -> void:
	var g = player.grapple
	g.hold_to_hang = false   # the test fires from code, not by holding E
	g.catch_cue = true   # (with nothing on the HUD that shows what's in reach, the hook only looks at a press: their MAIN)
	var box := _test_box(Vector3(-30, 3.75, 18), Vector3(4, 7.5, 4))   # a tower: wall down to the floor
	await _frames(2)
	# Minimum Range: aim at something nearer than it and the hook doesn't shoot (no throw, no miss,
	# no waiting press); farther, it shoots as always; 0 = always.
	var keep_hang: bool = g.hold_to_hang
	g.hold_to_hang = true
	var tries := []
	for c: Array in [[3.0, 2.0], [3.0, 5.0], [0.0, 2.0]]:   # [Minimum Range, metres from the wall]
		g.min_range = c[0]
		g.release()
		_put(player, Vector3(-30, 0.05, 20.0 + c[1] + 0.3))   # (the tower: its face at z = 20)
		player.rotation.y = 0.0
		player.head.rotation.x = 0.0
		await _frames(int(g.cooldown * 60.0) + 10)
		var shots_before: int = g.shots
		Input.action_press("grapple")
		await _frames(30)   # (past the waiting press)
		Input.action_release("grapple")
		tries.append([c[0], c[1], g.shots - shots_before, g.aiming.too_close])
		await _frames(5)
	g.min_range = 0.0
	g.hold_to_hang = keep_hang
	g.release()
	while g.state != g.IDLE:
		await physics_frame
	_check("grapple Minimum Range 3: a wall 2 m away gets no throw at all (not even a miss); 5 m away it throws; at 0 the 2 m wall is hooked as always",
		tries[0][2] == 0 and tries[0][3] and tries[1][2] == 1 and tries[2][2] == 1, tries)
	# A respawn while the rope holds: it's as if you had never thrown it (no claw flying in from where you died, no wait).
	_put(player, Vector3(-30, 0.05, 30.3))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(int(g.cooldown * 60.0) + 10)
	g.fire()
	await _until(func() -> bool: return g.state == g.HOOKED, 60)
	var held_on: bool = g.state == g.HOOKED
	player.respawn()
	var fresh := [g.state == g.IDLE, g.cooldown_left()]
	_check("grapple: you respawn while the rope holds: it's gone at once and the hook is ready", held_on and fresh == [true, 0.0], [held_on, fresh])
	await _hook_hands_off_checks(player)
	await _hook_gone_checks(player)
	# Let Go On Touch: hooked above you with a short Release Distance, your head hits it first;
	# on, the rope lets go there; off (and Let Go When Stuck at 0), you hang while you hold the key.
	var keep_rd: float = g.release_distance
	var keep_stuck: float = g.stuck_time
	g.stuck_time = 0.0
	g.hold_to_hang = true
	var lid := _test_box(Vector3(-42, 8.5, 30), Vector3(6, 1, 6))   # a ceiling 8 m up
	var hung := []
	for on: bool in [true, false]:
		g.release_on_touch = on
		g.release_distance = 0.5
		g.release()
		_put(player, Vector3(-42, 0.05, 30))
		player.rotation.y = 0.0
		player.head.rotation.x = PI / 2 - 0.05
		await _frames(int(g.cooldown * 60.0) + 10)
		Input.action_press("grapple")
		var caught := false
		for i in 180:
			await physics_frame
			caught = caught or g.is_pulling()
		hung.append([on, caught, g.is_pulling()])
		Input.action_release("grapple")
		while g.state != g.IDLE:
			await physics_frame
	g.release_on_touch = true
	g.stuck_time = keep_stuck
	g.release_distance = keep_rd
	g.hold_to_hang = false
	lid.queue_free()
	await _frames(int(g.cooldown * 60.0) + 10)   # (the hook ready again for what follows)
	_check("grapple Let Go On Touch: hooked to a ceiling (Release Distance 0.5, holding the key), on lets go when your head hits it; off keeps you hanging",
		hung[0][1] and not hung[0][2] and hung[1][1] and hung[1][2], hung)
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(7.2 - 1.6, 10.0)   # the block's front face
	await _frames(3)
	_check("grapple: crosshair sees the block", g.aim_hit)
	await _chain_hook_checks(player, g)
	root.get_node("Lab").set_value("Grapple", "chain_hook", false)
	# Swing: with S held the rope holds its length.
	Input.action_press("move_back")
	g.fire()
	var len_at := -1.0
	var len_end := -1.0
	var max_over := 0.0
	var swung := 0.0
	var rope_verts := -1
	for i in 70:
		await physics_frame
		if g.is_pulling() and g.pull.on_for > 0.1:
			if len_at < 0.0:
				len_at = g.pull.length
			len_end = g.pull.length
			max_over = maxf(max_over, (g.anchor - g.body_point()).length() - g.pull.length)
			swung = maxf(swung, player.velocity.length())
			rope_verts = g.old_rope.ribbon.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() if g.old_rope.ribbon.get_surface_count() > 0 else 0
	_check("grapple: the old rope (Chain Hook off) is a bending ribbon while hooked, and nothing of the chain shows", rope_verts == 58 and g.old_rope.line.visible
		and not g.gear.chain.visible and not g.gear.claw.visible and not g.gear.launcher.visible, rope_verts)
	root.get_node("Lab").set_value("Grapple", "chain_hook", null)
	_check("grapple swing: S held, the rope keeps its length (and holds you)", len_at > 0.0 and is_equal_approx(len_at, len_end) and max_over < 0.5 and swung > player.run_speed / 5.0 and g.is_pulling(), [len_at, len_end, max_over, swung])
	Input.action_release("move_back")
	await _until(func() -> bool: return not g.is_pulling(), 180)
	_check("grapple swing: let go of S and it pulls you in the rest of the way", g.last_end == &"arrived", [g.last_end, g.anchor.distance_to(g.body_point())])
	g.release()
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(int(g.cooldown * 60.0) + 15)
	var start: Vector3 = player.global_position
	var fired: bool = g.fire()
	var hooked := false
	var top := 0.0
	var fastest := 0.0
	var pop := -99.0
	for i in 120:
		await physics_frame
		hooked = hooked or g.is_pulling()
		top = maxf(top, player.global_position.y)
		fastest = maxf(fastest, player.velocity.length())
		if hooked and not g.is_pulling():
			pop = player.velocity.y
			break
	var moved: float = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check("grapple: reels you up to the block", fired and hooked and top > 3.0 and moved > 5.0, [hooked, top, moved])
	_check("grapple: releases near the anchor, keeping speed", not g.is_pulling() and fastest > 15.0, fastest)
	_check("grapple: arriving up a wall pops you up (clear the ledge)", pop >= g.ledge_pop - 1.0, pop)
	# Jump off the rope: upward kick.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(int(g.cooldown * 60.0) + 15)
	g.fire()
	for i in 30:
		await physics_frame
		if g.is_pulling():
			break
	await _frames(3)
	g.jump_release()
	_check("grapple: jump releases with a kick", not g.is_pulling() and player.velocity.y >= g.jump_release_up - 0.5, player.velocity.y)
	# Feel set, judged synchronously (no physics frame in between): the catch yanks you toward
	# the hook; letting go at the bottom of a swing or the end of a zip slingshots you.
	await _frames(int(g.cooldown * 60.0) + 15)
	var body: Vector3 = g.body_point()
	g.target = null
	g._punch_target = null
	g.anchor = body + Vector3(0, 8, 0)
	g.state = g.FLYING
	g._missed = false
	player.velocity = Vector3.ZERO
	g._attach()
	_check("grapple feel: the catch yanks you toward the hook", player.velocity.y >= g.yank - 0.01 and g.old_rope.since_taut == 0.0, player.velocity)
	player.velocity = Vector3(3, 0, 0)
	var slow: bool = g.pull.sweet_spot()
	player.velocity = Vector3(12, 0, 0)
	var bottom: bool = g.pull.sweet_spot()
	g.anchor = body + Vector3(0, 0, -4)
	player.velocity = Vector3(0, 0, -14)
	var zip_end: bool = g.pull.sweet_spot()
	g.target = box
	g._punch_target = box
	var on_enemy: bool = g.pull.sweet_spot()
	g.target = null
	g._punch_target = null
	_check("grapple feel: sweet spot at a swing's bottom and a zip's end, not slow or on an enemy", bottom and zip_end and not slow and not on_enemy, [bottom, zip_end, slow, on_enemy])
	g.anchor = body + Vector3(0, 8, 0)
	player.velocity = Vector3(12, 0, 0)
	var q_full: float = g.pull.sweet_quality()
	player.velocity = Vector3(12, 0, 0).normalized() * 12.0 * 0.95 + Vector3(0, 12.0 * 0.31, 0)
	var q_part: float = g.pull.sweet_quality()
	_check("grapple feel: the sweet spot is a scale (dead on = full, a bit off = less, not none)", q_full > 0.99 and q_part > 0.1 and q_part < 0.8, [q_full, q_part])
	player.velocity = Vector3(12, 0, 0)
	var n0: int = g.slingshots
	g.pull.on_for = 1.0
	player.dash.charges = 0.0
	player.air_jump._left = false
	player.double_jump._left = false
	g.release(true)
	_check("grapple feel: a sweet-spot release slingshots you", g.slingshots == n0 + 1 and player.velocity.length() > 12.0 * (1.0 + g.slingshot_boost) - 0.1 and player.velocity.y > 1.0, player.velocity)
	_check("grapple flow: coming off the rope gives back the air jumps and a dash", player.air_jump.is_ready() and player.double_jump.is_ready() and player.dash.charges >= 1.0, player.dash.charges)
	var hr = load("res://scripts/combat/hit_result.gd").new()
	hr.killed = true
	g._cd = 5.0
	player.hit_confirmed.emit(hr)
	_check("grapple flow: a kill makes the hook ready again", g.cooldown_left() == 0.0, g.cooldown_left())
	# Out of a slide, the ground speed carries into the swing.
	g.anchor = body + Vector3(0, 8, 0)
	g.state = g.FLYING
	g._missed = false
	player.sliding = true
	player.velocity = Vector3(10, 0, 0)
	g._attach()
	_check("grapple flow: hooking out of a slide keeps (and adds to) the slide speed", absf(player.velocity.x - 10.0 * g.slide_hook) < 0.01 and not player.sliding, player.velocity)
	# Dash on the rope: a burst along the swing, the rope stays on.
	player.velocity = Vector3.ZERO
	g.do_rope_dash()
	var rd: Vector3 = player.velocity
	var radial: float = absf(rd.dot((g.anchor - g.body_point()).normalized()))
	_check("grapple flow: a rope dash bursts across the rope and stays hooked", rd.length() >= g.rope_dash_speed - 0.1 and radial < 0.1 and g.is_pulling(), [rd, radial])
	# Your keys on the rope: Pull Steering while it pulls you in, Swing Steering while you swing (S), each only its own.
	var steers := [g.pull_steer, g.swing_steer]
	var aside := func(pull_by: float, swing_by: float, swings: bool) -> float:
		g.pull_steer = pull_by
		g.swing_steer = swing_by
		if swings:
			Input.action_press("move_back")
		player.velocity = Vector3.ZERO
		var side: Vector3 = player.global_basis.x
		var why: StringName = g.pull.step(1.0 / 60.0, side)
		var right_one: bool = g.swinging() == swings and why == &""
		Input.action_release("move_back")
		return snappedf(player.velocity.dot(side), 0.01) if right_one else -1.0
	var steered := [aside.call(60.0, 0.0, false), aside.call(60.0, 0.0, true), aside.call(0.0, 60.0, false), aside.call(0.0, 60.0, true)]
	g.pull_steer = steers[0]
	g.swing_steer = steers[1]
	var split: Dictionary = TuningMigrations.carry_over({"Grapple": {"steer_accel": 3.0}})
	_check("grapple: Pull Steering steers only the pull, Swing Steering only the swing; what was tuned for both goes to each",
		steered[0] > 0.8 and steered[1] == 0.0 and steered[2] == 0.0 and steered[3] > 0.8
		and split == {"Grapple": {"pull_steer": 3.0, "swing_steer": 3.0}} and TuningMigrations.carry_over(split.duplicate(true)) == split, [steered, split])
	# Slam off the rope: keeps at least half the swing (slam_keep_horizontal, never under 0.5), dives harder.
	player.velocity = Vector3(20, 0, 0)
	player.slam.start(0.2)
	_check("grapple flow: a slam off the rope keeps at least half the swing and dives harder", not g.is_pulling() and absf(player.velocity.x - 10.0) < 0.01 and player.velocity.y < -player.slam.slam_speed - 1.0, player.velocity)
	player.slam.stop()
	player.slam._extra = 0.0
	player.slide.stop()
	player.slide.force_stand()
	player.velocity = Vector3.ZERO
	# A miss (sky) flies out and comes back without hooking.
	box.queue_free()
	_put(player, Vector3(-30, 0.05, 30))
	player.head.rotation.x = deg_to_rad(80)
	await _frames(int(g.cooldown * 60.0) + 15)
	g.fire()
	var ever := false
	for i in 60:
		await physics_frame
		ever = ever or g.is_pulling()
	_check("grapple: a miss comes back", not ever and g.state == g.IDLE, g.state)
	player.head.rotation.x = 0.0
	g.hold_to_hang = true
	_put(player, Vector3(0, 0.05, 34))
	await _frames(5)


## The wall-run's settings: each one, turned, changes what it says, next to the same run with its
## starting value (which is how the wall-run always felt). The wall is on your right.
## Total control (the user, 2026-12-22: "i want ground accel/deccel to be instant. not almost instant. the same in the air. TOTAL control").
func _instant_checks(p) -> void:
	var spot := Vector3(700, 0.05, 700)
	var high := Vector3(700, 60.0, 700)
	var flat := func(r: Array) -> Vector2: return Vector2(r[Col.VX], r[Col.VZ])
	var keys := [[10, "press", "move_forward"], [20, "release", "move_forward"], [20, "press", "move_right"], [30, "release", "move_right"], [30, "press", "move_back"], [40, "release", "move_back"]]
	# The first tick each key counts in: which way and how fast you go in it.
	var ways := [[10, Vector2(0, -1)], [20, Vector2(1, 0)], [30, Vector2(0, 1)], [40, Vector2.ZERO]]
	var ticks_late := func(rows: Array, top: float) -> Array:
		return ways.map(func(w: Array) -> int:
			for i in 9:
				if (flat.call(rows[w[0] + i]) as Vector2).distance_to(w[1] * top) < 0.05:
					return i
			return 99)
	var out := {}
	for on: bool in [false, true]:
		p.instant_ground = on
		p.instant_air = on
		out["ground %s" % on] = ticks_late.call(await _mt_run(p, spot, 50, keys), p.run_speed)
		out["air %s" % on] = ticks_late.call(await _mt_run(p, high, 50, keys), p.air_wish_cap)
	var base: int = out["ground true"].min()   # (a key pressed between two ticks counts from the next one)
	_check("instant control: on the ground and in the air, start, turn, turn back and stop each take one tick; off they take longer",
		base <= 1 and out["ground true"].all(func(t: int) -> bool: return t == base) and out["air true"].all(func(t: int) -> bool: return t == base)
		and out["ground false"].all(func(t: int) -> bool: return t > base) and out["air false"].max() == 99, out)
	# Faster than running: the speed is kept in the air and goes where the keys point.
	var fast: Array = await _mt_run(p, high, 40, [[6, "press", "move_right"], [16, "release", "move_right"]], func(f: int) -> void:
		if f == 3:
			p.velocity = Vector3(0, 0, -30))
	_check("instant control: something throws you with no key held and you fly on; a key turns all of that speed its way, letting go stops you",
		absf(flat.call(fast[5]).y + 30.0) < 0.1 and flat.call(fast[10]).distance_to(Vector2(30, 0)) < 0.1 and flat.call(fast[19]).length() < 0.01, [flat.call(fast[5]), flat.call(fast[10]), flat.call(fast[19])])
	# A jump pad: its throw carries you, no key held.
	var pad: Array = await _mt_run(p, spot, 40, [], func(f: int) -> void:
		if f == 3:
			p.launch(Vector3(12, 14, 0)))
	_check("instant control: a jump pad's throw still carries you", absf(flat.call(pad[30]).x - 12.0) < 0.1 and pad[30][Col.Y] > 0.5, [pad[30]])
	# Holding back against it: Air Braking (hidden with Instant Air Control on) takes nothing off its first moment; then the key turns you.
	var brake_was: float = p.air_brake
	p.air_brake = 500.0
	var against: Array = await _mt_run(p, spot, 40, [[2, "press", "move_back"], [38, "release", "move_back"]], func(f: int) -> void:
		if f == 3:
			p.launch(Vector3(0, 14, -20)))
	var steer_was: float = p.air_steer   # (a slow one, with a strong Air Steering: that isn't pushed back either)
	p.air_steer = 500.0
	var slow: Array = await _mt_run(p, spot, 40, [[2, "press", "move_back"], [38, "release", "move_back"]], func(f: int) -> void:
		if f == 3:
			p.launch(Vector3(0, 14, -6)))
	p.air_steer = steer_was
	p.air_brake = brake_was
	_check("instant control: a throw's first moment goes where it goes, the hidden Air Braking and Air Turning don't touch it; after it your key turns you",
		absf(flat.call(against[9]).y + 20.0) < 0.1 and absf(flat.call(against[25]).y - 20.0) < 0.1 and absf(flat.call(slow[9]).y + 6.0) < 0.1 and flat.call(slow[25]).y > 5.9, [flat.call(slow[9]), flat.call(slow[25]), flat.call(against[5]), flat.call(against[9]), flat.call(against[25])])
	# A wall jump with the key held along the wall: it still takes you off it.
	var wall := _test_box(spot + Vector3(0.8, 14.95, -24), Vector3(0.4, 30, 60))
	await physics_frame
	var off: Array = await _mt_run(p, spot + Vector3(0, 3, 0), 45, [[0, "press", "move_forward"], [14, "press", "jump"], [16, "release", "jump"]], func(f: int) -> void:
		if f == 0:
			p.velocity = Vector3(0, 0, -9))
	wall.queue_free()
	_check("instant control: a wall jump still takes you off the wall", spot.x - off[-1][Col.X] > 1.0, [spot.x - off[-1][Col.X]])
	p.instant_ground = false
	p.instant_air = false
	# The slide (the user, 2026-12-22: "CHECK about when i press and release the button", "is it instant? or almost instant?", "Make it instant"):
	# in and out in one tick, W still held; off a ledge you keep the speed; the view down and up at once, or in its time.
	var slid := {}
	for on: bool in [true, false]:
		p.slide.slide_instant_stop = on
		var eyes := {}
		var rows: Array = await _mt_run(p, spot, 60, [[0, "press", "move_forward"], [30, "press", "slide"], [42, "release", "slide"]], func(f: int) -> void:
			eyes[f] = p.head.position.y)
		slid[on] = [30, 41, 42, 43].map(func(i: int) -> float: return absf(rows[i][Col.VZ]))
		slid["eyes %s" % on] = [eyes[29], eyes[33], eyes[41], eyes[45]]
	p.slide.slide_instant_stop = true
	var top_speed: float = p.run_speed + p.slide.slide_boost
	_check("instant slide: a press has you at full slide speed that tick, letting go back at running speed the next, W held; off it fades",
		slid[true][0] > top_speed - 0.2 and slid[true][1] > p.run_speed + 2.0 and absf(slid[true][2] - p.run_speed) < 0.05 and absf(slid[true][3] - p.run_speed) < 0.05 and slid[false][2] > p.run_speed + 1.0, slid)
	_check("instant slide: the view is down, and up again, at once (Slide View Time 0)",
		is_equal_approx(slid["eyes true"][0], p.eye_stand) and is_equal_approx(slid["eyes true"][1], p.eye_slide) and is_equal_approx(slid["eyes true"][3], p.eye_stand), slid["eyes true"])
	p.slide.slide_view_time = 0.2
	var soft := {}
	await _mt_run(p, spot, 60, [[0, "press", "move_forward"], [30, "press", "slide"]], func(f: int) -> void: soft[f] = p.head.position.y)
	p.slide.slide_view_time = 0.0
	_check("instant slide: Slide View Time 0.2: halfway down in the middle of it, there at its end", soft[36] < p.eye_stand - 0.2 and soft[36] > p.eye_slide + 0.2 and is_equal_approx(soft[46], p.eye_slide), [soft[36], soft[46]])
	await _slam_hold_checks(p, spot)
	# A slam with the key held (the user, 2026-12-22: "when i reach the ground it instantly continues to a slide. without being affect by my falling speed"):
	# sliding the step after it touches the floor, as fast from 6 m as from 30; let go before you land, no slide; nor with no WASD pressed
	# ("if i fall with slam, without pressing any WASD key, it still goes into slide").
	var slams := {}
	p.slam.slam_hold = false   # (let go, it goes on all the way down)
	for from_up: float in [6.0, 30.0]:
		for how: String in ["run", "still", "let go"]:
			var hands := [[3, "press", "slide"]]
			if how == "run": hands.push_front([0, "press", "move_forward"])
			if how == "let go": hands.append([5, "release", "slide"])
			var fell: Array = await _mt_run(p, spot + Vector3(0, from_up, 0), 75, hands)
			var hit := -1
			for i in range(5, fell.size()):
				if fell[i][Col.Y] < spot.y + 0.1:
					hit = i
					break
			slams["%s %d" % [how, from_up]] = [hit, snappedf(Vector2(fell[hit + 1][Col.VX], fell[hit + 1][Col.VZ]).length(), 0.1), snappedf(Vector2(fell[hit + 4][Col.VX], fell[hit + 4][Col.VZ]).length(), 0.1)]   # (it touches the floor in one step, lands at the start of the next)
	p.slam.slam_hold = true
	_check("a slam with the slide held: a normal slide at once, as fast from 6 m as from 30; let go before you land, or no WASD pressed: none",
		["run 6", "run 30"].all(func(k: String) -> bool: return slams[k][0] > 0 and absf(slams[k][1] - top_speed) < 0.2 and absf(slams[k][2] - top_speed) < 0.3)
		and ["still 6", "still 30", "let go 6", "let go 30"].all(func(k: String) -> bool: return slams[k][1] < 0.1 and slams[k][2] < 0.1) and slams["run 30"][0] > slams["run 6"][0], [top_speed, slams])
	var ledge := _test_box(spot + Vector3(0, 9.95, -0.5), Vector3(4, 0.1, 9))
	await physics_frame
	var over: Array = await _mt_run(p, spot + Vector3(0, 10, 3), 70, [[0, "press", "move_forward"], [30, "press", "slide"], [58, "release", "slide"]])
	ledge.queue_free()
	_check("instant slide: let go off a ledge, you fly on as fast as you slid", over[57][Col.Y] < spot.y + 9.9 and absf(over[62][Col.VZ]) > p.run_speed + 2.0, [over[57][Col.Y], over[62][Col.VZ]])
	await _mt_reset(p, spot)
	if root.has_node("MoveTraceFloor"):
		root.get_node("MoveTraceFloor").queue_free()


## The slam lasts as long as the key is held (the user, 2026-12-27: "make the slam work with hold not toggle").
func _slam_hold_checks(p, spot: Vector3) -> void:
	var from := spot + Vector3(0, 30.0, 0)
	var landed := [0]
	var count := func(_fall: float) -> void: landed[0] += 1
	p.slammed.connect(count)
	var plain: Array = await _mt_run(p, from, 120, [])
	var by_slam: int = landed[0]
	var let_go: Array = await _mt_run(p, from, 120, [[10, "press", "slide"], [25, "release", "slide"]])
	var after_let_go: int = landed[0]
	var again: Array = await _mt_run(p, from, 80, [[10, "press", "slide"], [14, "release", "slide"], [24, "press", "slide"]])
	var after_again: int = landed[0]
	var rising: Array = await _mt_run(p, spot, 60, [[2, "press", "jump"], [14, "press", "slide"], [16, "release", "slide"]])
	p.slam.slam_hold = false
	await _mt_run(p, from, 60, [[10, "press", "slide"], [14, "release", "slide"]])
	p.slam.slam_hold = true
	var one_press: int = landed[0] - after_again
	# The sword's dive is no key held down: it goes all the way.
	await _mt_run(p, from, 60, [], func(f: int) -> void:
		if f == 10: p.slam.start())
	var dive: int = landed[0] - after_again - one_press
	p.slammed.disconnect(count)
	_check_all("a slam lasts as long as you hold the key: let go in the air and you fall as if you hadn't, no hit as you land; hold again and it slams again", {
		"no key, no slam": by_slam == 0, "held it dives": let_go[20][Col.VY] < -37.0, "let go it's a fall again": absf(let_go[30][Col.VY] - plain[30][Col.VY]) < 1.0, "no hit": after_let_go == 0,
		"held again": again[18][Col.VY] > -20.0 and again[30][Col.VY] < -37.0 and after_again == 1, "never back up": rising[13][Col.VY] > 1.0 and rising[18][Col.VY] < 0.0 and rising[18][Col.VY] > -10.0,
		"switched off, one press is enough": one_press == 1, "the sword's dive goes all the way": dive == 1},
		{"let go": [let_go[20], let_go[30], plain[30]], "again": [again[18], again[30]], "rising": [rising[13], rising[18]], "landed": [by_slam, after_let_go, after_again, one_press, dive]})


# SolidDef, at the owner's own speeds: next to an ordinary wall of the same size, and coming up under you as you run.
func _solid_run_checks(p) -> void:
	var spot := Vector3(700, 0.05, 900)
	var place := Node3D.new()
	root.add_child(place)
	_test_box(spot + Vector3(0, -0.55, -30), Vector3(60, 1, 160))
	await physics_frame
	var raise := func(at: Vector3, with: Dictionary) -> Solid:
		var d := SolidDef.new()
		for k: String in with:
			d.set(k, with[k])
		var shot := Shot.new()
		shot.def = load("res://resources/enemies/shots/pillar_seed.tres")
		shot.spawn_at = at + Vector3.UP
		shot.velocity = Vector3(0, 0, -1)
		place.add_child(shot)
		var s := Solid.start(d, shot, at, Vector3.UP)
		shot.free()
		return s
	var along := {}
	for kind: String in ["a wall", "a solid"]:
		var it: Node3D
		if kind == "a wall":
			it = _test_box(spot + Vector3(0.8, 3.95, -24), Vector3(0.4, 8, 60))
		else:
			it = raise.call(spot + Vector3(0.8, 0, -24), {"wide": 0.4, "high": 8.0, "long": 60.0, "warn_time": 0.0, "stays": 60.0})
		await _frames(40)
		along[kind] = await _mt_run(p, spot + Vector3(0, 2, 0), 60, [[0, "press", "move_forward"]], func(f: int) -> void:
			if f == 0:
				p.velocity = Vector3(0, 0, -p.run_speed))
		it.free()
		await _frames(2)
	var ran := func(rows: Array) -> int: return rows.filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).size()
	var apart := 0.0
	for i in along["a wall"].size():
		apart = maxf(apart, maxf(absf(along["a wall"][i][Col.Z] - along["a solid"][i][Col.Z]), absf(along["a wall"][i][Col.Y] - along["a solid"][i][Col.Y])))
	_check("a solid: you run along it exactly as along a wall, as fast as you came", ran.call(along["a wall"]) > 30 and ran.call(along["a solid"]) == ran.call(along["a wall"]) and apart < 0.02
		and along["a solid"].all(func(r: Array) -> bool: return absf(r[Col.VZ]) > p.run_speed - 0.2), [ran.call(along["a wall"]), ran.call(along["a solid"]), apart, along["a solid"][-1][Col.VZ]])

	# It comes up under you while you run over it: up you go, on you run.
	var under := {}
	for high: float in [0.0, 3.0]:
		under[high] = await _mt_run(p, spot, 70, [[0, "press", "move_forward"]], func(f: int) -> void:
			if f == 0:
				p.velocity = Vector3(0, 0, -p.run_speed)
				if high > 0.0:   # (only now: getting ready takes a while, and it would be up already)
					raise.call(spot + Vector3(0, 0, -11), {"wide": 8.0, "high": high, "long": 30.0, "warn_time": 0.2, "stays": 60.0}))
		Volley.clear_all(tree)
		await _frames(2)
	var slowest := func(rows: Array) -> float: return rows.slice(3).map(func(r: Array) -> float: return absf(r[Col.VZ])).min()
	var top: float = under[3.0].map(func(r: Array) -> float: return r[Col.Y]).max() - spot.y
	_check("a solid: coming up under you as you run it lifts you and takes no speed from you", top > 2.8 and slowest.call(under[3.0]) > slowest.call(under[0.0]) - 0.1 and slowest.call(under[0.0]) > p.run_speed - 0.2,
		[top, slowest.call(under[3.0]), slowest.call(under[0.0]), p.run_speed])
	place.queue_free()
	await _frames(2)


func _wallrun_settings_checks(p) -> void:
	var w = p.wallrun
	var spot := Vector3(700, 0.05, 700)
	var wall := _test_box(spot + Vector3(0.8, 14.95, -24), Vector3(0.4, 30, 60))
	await physics_frame
	# One run: these settings, off you go beside the wall (2 m up) at 8 m/s with this upward speed.
	var go := func(set_to: Dictionary, vy: float, n: int, steps: Array = [], at_start := Callable()) -> Array:
		var was := {}
		for k: String in set_to:
			was[k] = w.get(k)
			w.set(k, set_to[k])
		var rows: Array = await _mt_run(p, spot + Vector3(0, 2, 0), n, [[0, "press", "move_forward"]] + steps, func(f: int) -> void:
			if f == 0:
				p.velocity = Vector3(0, vy, -8)
			elif f == 5 and at_start.is_valid():   # (the first step still counts as on the floor)
				at_start.call())
		for k: String in was:
			w.set(k, was[k])
		return rows
	var ran := func(rows: Array) -> int: return rows.filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).size()
	var top := func(rows: Array) -> float: return rows.map(func(r: Array) -> float: return r[Col.Y]).max() - spot.y - 2.0
	var lowest_vy := func(rows: Array) -> float: return rows.filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).map(func(r: Array) -> float: return r[Col.VY]).min()
	var plain: Array = await go.call({"wallrun_steer": 0.0}, 0.0, 70)
	var quick: Array = await go.call({"wallrun_speed": 15.0, "wallrun_steer": 0.0}, 0.0, 70)
	var slow_build: Array = await go.call({"wallrun_speed": 15.0, "wallrun_accel": 5.0, "wallrun_steer": 0.0}, 0.0, 70)
	_check("wall-run settings: wallrun_speed brings you up to speed, as fast as wallrun_accel says (0: you keep what you came with)",
		ran.call(plain) > 50 and absf(plain[40][Col.VZ] - plain[5][Col.VZ]) < 0.01 and absf(plain[40][Col.VZ]) < 9.6 and absf(absf(quick[40][Col.VZ]) - 15.0) < 0.1 and absf(slow_build[40][Col.VZ]) > 10.0 and absf(slow_build[40][Col.VZ]) < 13.0,
		[ran.call(plain), plain[40][Col.VZ], quick[40][Col.VZ], slow_build[40][Col.VZ]])
	# The two switches (the user, 2026-12-22: "yes add them both"): each works without the other.
	var jump_at := [[14, "press", "jump"], [16, "release", "jump"]]
	var no_double: bool = p.double_jump.double_jump
	p.double_jump.double_jump = false   # (so a jump here can only be the wall's)
	var both: Array = await go.call({}, 0.0, 50, jump_at)
	var no_run: Array = await go.call({"wallrun_enabled": false}, 0.0, 50, jump_at)
	var no_jump: Array = await go.call({"wall_jump_enabled": false}, 0.0, 50, jump_at)
	p.double_jump.double_jump = no_double
	var off_wall := func(rows: Array) -> float: return spot.x - rows[-1][Col.X]   # (how far it threw you from the wall)
	_check("wall-run switches: both on you run and jump off; Wall-Run off: no running, you fall, but still jump off the wall; Wall Jump off: you run, a jump doesn't take you off it",
		ran.call(both) > 8 and off_wall.call(both) > 1.0 and ran.call(no_run) == 0 and no_run[12][Col.VY] < both[12][Col.VY] - 1.0 and off_wall.call(no_run) > 1.0
		and ran.call(no_jump) > 45 and off_wall.call(no_jump) < 0.1, [ran.call(both), off_wall.call(both), ran.call(no_run), [both[12][Col.VY], no_run[12][Col.VY]], off_wall.call(no_run), ran.call(no_jump), off_wall.call(no_jump)])
	var fell: Array = await go.call({}, -8.0, 10)
	var fell_flat: Array = await go.call({"wallrun_start_up": 0.0}, -8.0, 10)
	var fell_on: Array = await go.call({"wallrun_start_up": -20.0, "wallrun_max_fall": 5.0}, -8.0, 10)
	_check("wall-run settings: wallrun_start_up is the lift when you touch a wall falling (0: only stops the fall; below: you keep sinking)",
		fell[2][Col.WALLRUNNING] == 1 and fell[2][Col.VY] > 1.0 and fell_flat[2][Col.WALLRUNNING] == 1 and absf(fell_flat[2][Col.VY]) < 0.5 and fell_on[2][Col.WALLRUNNING] == 1 and fell_on[2][Col.VY] < -4.0, [fell[2][Col.VY], fell_flat[2][Col.VY], fell_on[2][Col.VY]])
	var lift: Array = await go.call({}, 12.0, 70)
	var low: Array = await go.call({"wallrun_max_rise": 3.0}, 12.0, 70)
	_check("wall-run settings: wallrun_max_rise stops a jump into the wall from riding up it", ran.call(low) > 50 and top.call(lift) > 8.0 and top.call(low) < 5.5 and top.call(low) > 1.5, [top.call(lift), top.call(low)])
	var sink: Array = await go.call({"wallrun_max_fall": 6.0}, 0.0, 80)
	var hold: Array = await go.call({"wallrun_max_fall": 0.0}, 0.0, 80)
	var norm: Array = await go.call({}, 0.0, 80)
	_check("wall-run settings: wallrun_max_fall is how fast you sink on the wall", lowest_vy.call(sink) < -2.0 and absf(lowest_vy.call(norm) + 1.5) < 0.05 and lowest_vy.call(hold) > -0.01,
		[lowest_vy.call(sink), lowest_vy.call(norm), lowest_vy.call(hold)])
	var off_keys := [[20, "release", "move_forward"], [20, "press", "move_left"]]
	var stays: Array = await go.call({}, 0.0, 40, off_keys)
	var leaves: Array = await go.call({"wallrun_let_go": true}, 0.0, 40, off_keys)
	_check("wall-run settings: wallrun_let_go: pressing away from the wall lets go (off: it doesn't)", stays[35][Col.WALLRUNNING] == 1 and leaves[18][Col.WALLRUNNING] == 1 and leaves[24][Col.WALLRUNNING] == 0 and leaves[35][Col.X] < stays[35][Col.X] - 0.2,
		[stays[35][Col.WALLRUNNING], leaves[18][Col.WALLRUNNING], leaves[24][Col.WALLRUNNING], stays[35][Col.X], leaves[35][Col.X]])
	var tap := [[20, "press", "move_left"], [21, "release", "move_left"], [21, "press", "move_right"]]   # (a moment away, then back at it)
	var rest: Array = await go.call({"wallrun_let_go": true}, 0.0, 45, tap)
	var no_rest: Array = await go.call({"wallrun_let_go": true, "wallrun_rest": 0.0}, 0.0, 45, tap)
	var back := func(rows: Array) -> int:
		var gone := false
		for i in rows.size():
			gone = gone or (i >= 18 and rows[i][Col.WALLRUNNING] == 0)
			if gone and rows[i][Col.WALLRUNNING] == 1:
				return i
		return 999
	_check("wall-run settings: wallrun_rest is the wait before a wall takes you again", back.call(no_rest) < 26 and back.call(rest) >= back.call(no_rest) + 9 and back.call(rest) < 45, [back.call(no_rest), back.call(rest)])
	var far: Array = await go.call({"wallrun_reach": 0.1}, 0.0, 20)
	_check("wall-run settings: wallrun_reach is how near a wall has to be", ran.call(far) == 0 and ran.call(plain) > 0, [ran.call(far), ran.call(plain)])
	# All your wall time used up: on another wall, and on this one.
	var other := func() -> void:
		w._time = 99.0
		w._timed_wall = Vector3.RIGHT
	var same := func() -> void:
		w._time = 99.0
		w._timed_wall = Vector3.LEFT
	var spent: Array = await go.call({"wallrun_fresh_run": false}, 0.0, 20, [], other)
	var fresh: Array = await go.call({"wallrun_fresh_run": false, "wallrun_new_wall": true}, 0.0, 20, [], other)
	var fresh_same: Array = await go.call({"wallrun_fresh_run": false, "wallrun_new_wall": true}, 0.0, 20, [], same)
	_check("wall-run settings: wallrun_new_wall gives a different wall the full time again (not the same one)", ran.call(spent) < 7 and ran.call(fresh) > 15 and ran.call(fresh_same) < 7, [ran.call(spent), ran.call(fresh), ran.call(fresh_same)])
	# Your wall time runs out on the wall; you jump off and come back to the same wall in the air (the user: "IF I FUCKING
	# JUMP OFF AND I M IN THE AIR AND GO BACK TO THE WALL I CAN STILL FUCKING WALL RUN"). Full Time Each Wall-Run (on):
	# it takes you again with the full time; it doesn't while you still hang by it. Off: it adds up till you land.
	var off_and_back := [[10, "press", "move_left"], [10, "press", "jump"], [12, "release", "jump"], [34, "release", "move_left"], [34, "press", "move_right"]]
	var used_up := func() -> void:   # (and 10 m higher, so there is time to come back before the floor)
		w._time = 99.0
		p.global_position.y += 10.0
	var came_back: Array = await go.call({}, 0.0, 120, off_and_back, used_up)
	var came_back_old: Array = await go.call({"wallrun_fresh_run": false}, 0.0, 120, off_and_back, used_up)
	var hung := func(rows: Array) -> int: return rows.slice(7, 10).filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).size()
	var left := func(rows: Array) -> bool: return rows.slice(12, 34).any(func(r: Array) -> bool: return absf(r[Col.X] - rows[9][Col.X]) > 1.0)
	var again := func(rows: Array) -> int: return rows.slice(36).filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).size()
	var touched := func(rows: Array) -> bool: return rows.slice(36).any(func(r: Array) -> bool: return r[Col.X] > rows[9][Col.X] - 0.3)
	_check("wall-run: your time runs out, you jump off and come back to the same wall in the air: it runs you again with the full time (not while you hang by it; off: it adds up till you land)",
		hung.call(came_back) == 0 and left.call(came_back) and again.call(came_back) > 30 and touched.call(came_back_old) and again.call(came_back_old) == 0,
		[hung.call(came_back), left.call(came_back), again.call(came_back), touched.call(came_back_old), again.call(came_back_old)])
	# Steering: your keys along the wall, and forward + a look up or down.
	var look := func(deg: float) -> Callable: return func() -> void: p.head.rotation.x = deg_to_rad(deg)
	var run: float = p.run_speed
	var turn_keys := [[20, "release", "move_forward"], [20, "press", "move_back"]]
	var turn: Array = await go.call({"wallrun_max_time": 3.0}, 0.0, 70, turn_keys)
	var no_turn: Array = await go.call({"wallrun_max_time": 3.0, "wallrun_steer": 0.0}, 0.0, 70, turn_keys)
	var held_on: bool = turn.slice(10, 70).all(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1)
	_check("wall-run steering: the back key brakes you, turns you around and runs you the other way, still on the wall (steer 0: you go on as you were)",
		turn[18][Col.VZ] < -8.0 and turn[60][Col.VZ] > run - 0.2 and held_on and no_turn[60][Col.VZ] < -8.0, [turn[18][Col.VZ], turn[60][Col.VZ], held_on, no_turn[60][Col.VZ]])
	var slow_in: Array = await go.call({"wallrun_min_speed": 2.0}, 0.0, 50, [], func() -> void: p.velocity.z = -4.0)
	_check("wall-run steering: holding forward brings a slow start up to your run speed", slow_in[5][Col.VZ] > -6.5 and slow_in[40][Col.VZ] < -run + 0.1, [slow_in[5][Col.VZ], slow_in[40][Col.VZ]])
	var up: Array = await go.call({}, 0.0, 60, [], look.call(60.0))
	var down: Array = await go.call({}, 0.0, 14, [], look.call(-60.0))
	var level: Array = await go.call({}, 0.0, 60, [], look.call(8.0))
	var up_off: Array = await go.call({"wallrun_climb": 0.0}, 0.0, 60, [], look.call(60.0))
	var up_no_key: Array = await go.call({}, 0.0, 60, [[4, "press", "move_right"], [4, "release", "move_forward"]], look.call(60.0))
	_check("wall-run steering: forward + looking up climbs, looking down dives; a small look, no forward key or climb 0 doesn't",
		ran.call(up) > 50 and absf(up[40][Col.VY] - w.wallrun_climb) < 0.1 and down[13][Col.WALLRUNNING] == 1 and down[13][Col.VY] < -5.0 \
			and level[40][Col.WALLRUNNING] == 1 and level[40][Col.VY] < 1.0 and up_off[40][Col.WALLRUNNING] == 1 and up_off[40][Col.VY] < 1.0 and up_no_key[40][Col.WALLRUNNING] == 1 and up_no_key[40][Col.VY] < 1.0,
		[up[40][Col.VY], down[13][Col.VY], level[40][Col.VY], up_off[40][Col.VY], up_no_key[40][Col.VY]])
	p.head.rotation.x = 0.0
	wall.queue_free()
	root.get_node("MoveTraceFloor").queue_free()
	await physics_frame


## Air turning (Player.air_turn): forward held, your flight bends to where you look and keeps its
## speed; not without forward, not further round than air_turn_angle, not against a throw you asked for.
func _air_turn_checks(p) -> void:
	var spot := Vector3(700, 0.05, 700)
	var keep := [p.air_turn, p.air_turn_angle]
	# One flight: 20 m/s straight ahead (-z), 30 m up, looking `yaw` degrees to the left from the start.
	var fly := func(yaw: float, n: int, key := "move_forward", thrown := 0.0) -> Array:
		var rows: Array = await _mt_run(p, spot + Vector3(0, 30, 0), n, [[1, "press", key]] if key != "" else [], func(f: int) -> void:
			if f == 1:
				p.rotation.y = deg_to_rad(yaw)
				p.velocity = Vector3(0, 0, -20)
				if thrown > 0.0:
					p.keep_thrown(thrown))
		return rows
	var speed := func(r: Array) -> float: return Vector2(r[Col.VX], r[Col.VZ]).length()
	var slowest := func(rows: Array) -> float: return rows.slice(2).map(speed).min()
	p.air_turn = 180.0
	p.air_turn_angle = 120.0
	var left: Array = await fly.call(90.0, 45)
	var mid: float = rad_to_deg(atan2(-left[16][Col.VX], -left[16][Col.VZ]))   # (about 0.25 s in: half of the way)
	p.air_turn = 0.0
	var off: Array = await fly.call(90.0, 45)
	p.air_turn = 180.0
	_check("air turning: looking 90 degrees aside with forward held bends your flight there at full speed, at air_turn's pace (0: you keep flying on)",
		left[44][Col.VX] < -19.9 and absf(left[44][Col.VZ]) < 0.5 and slowest.call(left) > 19.9 and mid > 35.0 and mid < 70.0 and off[44][Col.VZ] < -19.0, [left[44][Col.VX], left[44][Col.VZ], slowest.call(left), mid, off[44][Col.VZ]])
	# One rule at every speed: just under and just over Air Move Speed, A turns you a quarter round
	# in the same time (no line where it changes); slower, it turns faster, in step; it keeps the speed.
	var quarter := func(spd: float) -> Array:
		_put(p, spot + Vector3(0, 300, 0))
		p.rotation.y = 0.0
		await physics_frame
		p.velocity = Vector3(0, 0, -spd)
		Input.action_press("move_left")
		var ticks := -1
		var low := 999.0
		for i in 60:
			await physics_frame
			var h := Vector2(p.velocity.x, p.velocity.z)
			low = minf(low, h.length())
			if ticks < 0 and h.length() > 0.1 and rad_to_deg(atan2(-h.x, -h.y)) >= 89.0:
				ticks = i + 1
		Input.action_release("move_left")
		return [ticks, snappedf(low, 0.01)]
	var keep_cap: float = p.air_wish_cap
	p.air_turn = 180.0
	p.air_wish_cap = 10.0
	var under: Array = await quarter.call(9.9)
	var over: Array = await quarter.call(10.1)
	var half: Array = await quarter.call(5.0)
	p.air_wish_cap = keep_cap
	_check("air steering: no line where it changes: at 9.9 and 10.1 m/s (Air Move Speed 10) A turns you a quarter round in the same time, keeping the speed; at 5 m/s about twice as fast",
		under[0] > 0 and absf(under[0] - over[0]) <= 1 and under[1] >= 9.89 and over[1] >= 10.09 and half[0] > 0 and half[0] <= over[0] * 0.6, [under, over, half])
	var wide: Array = await fly.call(110.0, 50)
	var behind: Array = await fly.call(170.0, 12)
	p.air_turn_angle = 180.0
	var behind_on: Array = await fly.call(170.0, 12)
	p.air_turn_angle = 120.0
	_check("air turning: more than 90 degrees round still costs no speed; past air_turn_angle forward brakes you instead",
		slowest.call(wide) > 19.9 and speed.call(behind[11]) < 15.0 and slowest.call(behind_on) > 19.9, [slowest.call(wide), speed.call(behind[11]), slowest.call(behind_on)])
	var no_key: Array = await fly.call(90.0, 40, "")
	var strafe: Array = await fly.call(0.0, 40, "move_left")
	p.air_turn_angle = 180.0
	var thrown: Array = await fly.call(170.0, 30, "move_forward", 1.0)
	p.air_turn = 0.0
	var thrown_off: Array = await fly.call(170.0, 30, "move_forward", 1.0)
	_check("air turning: not without keys (look around freely), A alone turns you left at full speed, and a throw you asked for flies as it did without turning",
		no_key[39][Col.VZ] < -19.9 and absf(no_key[39][Col.VX]) < 0.1 and strafe[39][Col.VX] < -15.0 and slowest.call(strafe) > 19.9 and thrown[29].slice(0, 6) == thrown_off[29].slice(0, 6) and slowest.call(thrown) > 19.0, [no_key[39][Col.VZ], strafe[39][Col.VX], thrown[29].slice(0, 6), thrown_off[29].slice(0, 6)])
	# A wall kick with forward held still takes you off the wall (wall_kick_free), and turning comes after.
	p.air_turn_angle = 120.0
	var wall := _test_box(spot + Vector3(0.8, 14.95, -24), Vector3(0.4, 30, 60))
	await physics_frame
	var kick := func() -> Array:
		return await _mt_run(p, spot, 75, [[0, "press", "move_forward"], [20, "press", "jump"], [22, "release", "jump"], [50, "press", "jump"], [52, "release", "jump"]])
	p.air_turn = 0.0
	var kick_plain: Array = await kick.call()
	p.air_turn = 180.0
	var kick_turn: Array = await kick.call()
	var free0: float = p.wallrun.wall_kick_free
	p.wallrun.wall_kick_free = 0.0
	var kick_bent: Array = await kick.call()
	p.wallrun.wall_kick_free = free0
	wall.queue_free()
	var away := func(rows: Array, f: int) -> float: return spot.x - float(rows[f][Col.X])
	_check("air turning: a wall kick with forward held takes you as far off the wall as without turning (wall_kick_free 0: hardly), then it turns",
		kick_plain[48][Col.WALLRUNNING] == 1 and away.call(kick_plain, 68) > 1.5 and absf(away.call(kick_turn, 68) - away.call(kick_plain, 68)) < 0.05 and away.call(kick_bent, 68) < away.call(kick_plain, 68) * 0.6 and kick_turn[74][Col.VX] > kick_plain[74][Col.VX] + 0.5,
		[away.call(kick_plain, 68), away.call(kick_turn, 68), away.call(kick_bent, 68), kick_plain[74][Col.VX], kick_turn[74][Col.VX]])
	# Kick steering: jump into a wall you face, then jump off it holding S+A: you fly off back-left
	# (Wall Jump Steer Angle), no faster than straight back; at 0 straight back whatever you hold.
	p.rotation.y = 0.0
	var front := _test_box(spot + Vector3(0, 14.95, -2.5), Vector3(60, 30, 0.4))
	await physics_frame
	var head_on := func(keys: Array) -> Array:
		var steps := [[0, "press", "move_forward"], [3, "press", "jump"], [5, "release", "jump"], [30, "release", "move_forward"], [30, "press", "jump"], [32, "release", "jump"]]
		for k: String in keys:
			steps.append([30, "press", k])
		return await _mt_run(p, spot, 36, steps)
	var steered: Array = await head_on.call(["move_back", "move_left"])
	var straight: Array = await head_on.call(["move_back"])
	var steer0: float = p.wallrun.wall_kick_steer
	p.wallrun.wall_kick_steer = 0.0
	var unsteered: Array = await head_on.call(["move_back", "move_left"])
	p.wallrun.wall_kick_steer = steer0
	front.queue_free()
	var flat := func(r: Array) -> Vector2: return Vector2(r[Col.VX], r[Col.VZ])
	var ang := func(r: Array) -> float: return rad_to_deg(atan2(-float(r[Col.VX]), float(r[Col.VZ])))   # (degrees to the left of straight back)
	_check("wall kick steering: off a wall you face, S+A sends you back-left (S alone straight back; Wall Jump Steer Angle 0: only the usual air steering bends it a little), at the same speed",
		float(straight[31][Col.VZ]) > 5.0 and absf(ang.call(straight[31])) < 3.0 and ang.call(steered[31]) > 35.0 and ang.call(steered[31]) < 55.0 and absf(ang.call(unsteered[31])) < 15.0 \
		and absf(flat.call(steered[31]).length() - flat.call(straight[31]).length()) < 0.3,
		[ang.call(straight[31]), ang.call(steered[31]), ang.call(unsteered[31]), flat.call(straight[31]), flat.call(steered[31])])
	p.air_turn = keep[0]
	p.air_turn_angle = keep[1]
	p.rotation.y = 0.0
	root.get_node("MoveTraceFloor").queue_free()
	await physics_frame


## The mantle's settings: each one, turned, next to the same climb with its starting value (how
## climbing always felt).
func _mantle_settings_checks(p) -> void:
	var m = p.mantle
	var spot := Vector3(700, 0.05, 700)
	var ledge := _test_box(spot + Vector3(0, 1.05, -4), Vector3(4, 2.2, 4))   # top at 2.2 m, its face 2 m ahead
	await physics_frame
	var jump_in := [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"]]
	var go := func(set_to: Dictionary, n: int, steps: Array, each := Callable()) -> Array:
		var was := {}
		for k: String in set_to:
			was[k] = m.get(k)
			m.set(k, set_to[k])
		var rows: Array = await _mt_run(p, spot, n, steps, each)
		for k: String in was:
			m.set(k, was[k])
		return rows
	var starts := func(rows: Array) -> int:   # the frame the climb starts (-1: none)
		for i in rows.size():
			if rows[i][Col.CLIMBING] == 1:
				return i
		return -1
	var lasts := func(rows: Array) -> int: return rows.filter(func(r: Array) -> bool: return r[Col.CLIMBING] == 1).size()
	var after := func(rows: Array) -> Array: return rows[starts.call(rows) + lasts.call(rows)]   # the frame it's over
	var flat := func(r: Array) -> float: return Vector2(r[Col.VX], r[Col.VZ]).length()
	var plain: Array = await go.call({}, 60, jump_in)
	var early: Array = await go.call({"mantle_grab_from": 1.2}, 60, jump_in)
	_check("mantle settings: mantle_grab_from grabs the ledge from further off, and gets up there",
		starts.call(plain) > 0 and starts.call(early) > 0 and early[starts.call(early)][Col.Z] > plain[starts.call(plain)][Col.Z] + 0.4 and after.call(early)[Col.Y] > 2.1, [plain[starts.call(plain)], early[starts.call(early)], after.call(early)[Col.Y]])
	# The same from far off, onto a wall only 0.4 m thick.
	ledge.position.x += 50.0
	var thin := _test_box(spot + Vector3(0, 1.05, -2.2), Vector3(4, 2.2, 0.4))
	await physics_frame
	var on_thin: Array = await go.call({"mantle_grab_from": 1.2}, 60, jump_in)
	_check("mantle settings: from further off it still finds the top of a thin wall", starts.call(on_thin) > 0 and after.call(on_thin)[Col.Y] > 2.1, [starts.call(on_thin)])
	thin.queue_free()
	# A low step (0.9 m), walked into.
	var low := _test_box(spot + Vector3(0, 0.45, -4), Vector3(4, 0.9, 4))
	await physics_frame
	var walk := [[0, "press", "move_forward"]]
	var walked: Array = await go.call({}, 60, walk)
	var walked_up: Array = await go.call({"mantle_from_ground": true, "mantle_speed_time": 0.0}, 60, walk)
	_check("mantle settings: mantle_from_ground climbs a ledge you walk into (off: you stand before it)", starts.call(walked) == -1 and walked[59][Col.Y] < 0.2 and starts.call(walked_up) > 0 and after.call(walked_up)[Col.Y] > 0.85, [walked[59][Col.Y], starts.call(walked_up)])
	var low_timed: Array = await go.call({"mantle_from_ground": true, "mantle_time_by_height": true, "mantle_speed_time": 0.0}, 60, walk)
	_check("mantle settings: mantle_time_by_height: a low ledge takes less time", lasts.call(low_timed) > 2 and lasts.call(low_timed) < lasts.call(walked_up) * 0.7, [lasts.call(walked_up), lasts.call(low_timed)])
	low.queue_free()
	ledge.position.x -= 50.0
	await physics_frame
	# Jump tapped, then held, with the switch on.
	var tap := [[0, "press", "move_forward"], [0, "press", "jump"], [3, "release", "jump"]]
	var hold := [[0, "press", "move_forward"], [0, "press", "jump"]]
	var tapped: Array = await go.call({"mantle_hold_jump": true}, 45, tap)
	var held: Array = await go.call({"mantle_hold_jump": true}, 45, hold)
	var tapped_off: Array = await go.call({}, 45, tap)
	_check("mantle settings: mantle_hold_jump: no climb without jump held", starts.call(tapped) == -1 and starts.call(held) > 0 and starts.call(tapped_off) > 0, [starts.call(tapped), starts.call(held), starts.call(tapped_off)])
	# The speed you come out with: in at 14 m/s.
	var fast_in := func(f: int) -> void:
		if not m.active() and p.global_position.y > 0.5 and p.global_position.y < 2.0:
			p.velocity.z = -14.0
	var kept: Array = await go.call({}, 60, jump_in, fast_in)
	var more: Array = await go.call({"mantle_keep_speed": 1.5}, 60, jump_in, fast_in)
	var none: Array = await go.call({"mantle_keep_speed": 0.0}, 60, jump_in, fast_in)
	_check("mantle settings: mantle_keep_speed is how much of your speed you get back at the top (0: mantle_exit_speed)",
		absf(flat.call(after.call(kept)) - 14.0) < 1.0 and absf(flat.call(after.call(more)) - 21.0) < 1.0 and absf(flat.call(after.call(none)) - m.mantle_exit_speed) < 1.0, [flat.call(after.call(kept)), flat.call(after.call(more)), flat.call(after.call(none))])
	var hop: Array = await go.call({"mantle_hop": 8.0}, 70, jump_in)
	var peak := func(rows: Array) -> float: return rows.map(func(r: Array) -> float: return r[Col.Y]).max()
	_check("mantle settings: mantle_hop throws you up over the top (8 m/s: over a metre)", peak.call(hop) > 3.2 and peak.call(plain) < 2.4, [peak.call(plain), peak.call(hop)])
	# Turned left while climbing.
	var turn := func(_f: int) -> void:
		if m.active():
			p.rotation.y = deg_to_rad(90.0)
	var straight: Array = await go.call({}, 60, jump_in, turn)
	p.rotation.y = 0.0
	var turned: Array = await go.call({"mantle_exit_look": true}, 60, jump_in, turn)
	p.rotation.y = 0.0
	_check("mantle settings: mantle_exit_look: you come out where you look now (off: the way you went in)",
		after.call(straight)[Col.VZ] < -5.0 and after.call(turned)[Col.VX] < -5.0 and absf(after.call(turned)[Col.VZ]) < 2.0, [after.call(straight).slice(3, 6), after.call(turned).slice(3, 6)])
	# How fast you come in: a fast climb is a short one, also when the wall stopped you first.
	var rush := func(speed: float, stop_first: bool) -> Callable:
		return func(_f: int) -> void:
			if m.active() or p.global_position.y < 0.3 or (stop_first and p.global_position.z < spot.z - 1.2):
				return
			p.velocity.z = -speed
	var run: float = p.run_speed
	var at_run: Array = await go.call({}, 60, jump_in, rush.call(run, false))
	var at_double: Array = await go.call({}, 60, jump_in, rush.call(run * 2.0, false))
	var fixed: Array = await go.call({"mantle_speed_time": 0.0}, 60, jump_in, rush.call(run * 2.0, false))
	_check("mantle by speed: twice your run speed climbs in about half the time (mantle_speed_time 0: always the same)",
		lasts.call(at_run) <= 15 and lasts.call(at_run) >= 9 and lasts.call(at_double) <= lasts.call(at_run) * 0.7 and absi(lasts.call(fixed) - roundi(m.mantle_time * 60.0)) <= 1, [lasts.call(at_run), lasts.call(at_double), lasts.call(fixed)])
	# One push at the wall, from close by and low (the ledge still out of reach): it stops you, then you climb.
	var hit_at := [-1]
	var stopped := [false]
	var once := func(f: int) -> void:
		if f == 0:
			hit_at[0] = -1
			stopped[0] = false
			p.global_position.z = spot.z - 1.3
		if f == 2:
			p.velocity.z = -run * 2.0
		if f > 3 and not m.active() and absf(p.velocity.z) < 2.0:
			stopped[0] = true
	var known: Array = await go.call({}, 60, jump_in, once)
	var was_stopped: bool = stopped[0]
	var forgot: Array = await go.call({"mantle_remember": 0.0}, 60, jump_in, once)
	_check("mantle by speed: a wall that stops you first doesn't cost you: short climb, and your speed back at the top (mantle_remember 0: it does)",
		was_stopped and stopped[0] and lasts.call(known) < lasts.call(forgot) * 0.7 and flat.call(after.call(known)) > run * 2.0 - 1.5 and flat.call(after.call(forgot)) < run + 0.5,
		[was_stopped, lasts.call(known), lasts.call(forgot), flat.call(after.call(known)), flat.call(after.call(forgot))])
	var nod := func(rows: Array) -> float: return absf(rows.map(func(r: Array) -> float: return r[Col.NOD]).min())
	_check("mantle by speed: the view nods less in a short climb", nod.call(at_double) < nod.call(at_run) * 0.7 and nod.call(at_run) > 0.02, [nod.call(at_run), nod.call(at_double)])
	m.hit_wall(30.0, 15.0)
	m.hit_wall(4.0, 4.0)
	var first_counts: bool = m._wall_speed == 30.0 and m._wall_keep == 15.0
	m.reset()
	_check("mantle by speed: pressing on against the wall doesn't overwrite the hit; a respawn forgets it", first_counts and m._wall_t == 0.0, [first_counts, m._wall_t])
	# The rule: never slower than you came in. Low and high ledges, run speed and far above it, your
	# fast climb (0.12 s) and the slow default: the way up and over, per second, and the last moment
	# over the lip, against the speed you came with.
	ledge.position.x += 50.0
	var slowest_climb := []
	var slowest_lip := []
	var tried := 0
	for h: float in [0.9, 1.6, 2.2]:
		var box := _test_box(spot + Vector3(0, h * 0.5, -4), Vector3(4, h, 4))
		await physics_frame
		for sp: float in [run, run * 1.6, run * 2.5]:
			for secs: float in [0.12, 0.24]:
				var lip := [0.0, 0.0, Vector3.ZERO, 0.0]   # last step's forward speed, _takes, where it was, the way
				var rows: Array = await go.call({"mantle_time": secs}, 50, jump_in, func(_f: int) -> void:
					if m.active():
						lip[0] = absf(p.global_position.z - lip[2].z) * 60.0
						lip[1] = m._takes
						lip[3] = m._to.y - m._from.y + absf(m._to.z - m._from.z)
					elif p.global_position.z > spot.z - 1.9:
						p.velocity.z = -sp
					lip[2] = p.global_position)
				if starts.call(rows) < 0:
					continue
				tried += 1
				slowest_climb.append(snappedf(lip[3] / lip[1] / sp, 0.01))
				slowest_lip.append(snappedf(flat.call(after.call(rows)) / sp, 0.01))
		box.queue_free()
		await physics_frame
	_check("mantle by speed: no climb is slower than you came in, and you come out at least as fast (low to high ledges, run speed to 2.5 times it, fast and slow mantle_time)",
		tried >= 16 and slowest_climb.min() >= 0.99 and slowest_lip.min() >= 0.98, [tried, slowest_climb, slowest_lip])
	ledge.position.x -= 50.0
	await physics_frame
	# The way over the lip speeds up into the speed you come out with: its last steps aren't a brake.
	var zs := []
	await go.call({}, 60, jump_in, func(_f: int) -> void:
		if m.active():
			zs.append(p.global_position.z))
	var last_step: float = absf(zs[-1] - zs[-2]) * 60.0
	var before: float = absf(zs[-3] - zs[-4]) * 60.0
	_check("mantle by speed: over the lip you speed up into your run, no dip at the end", last_step > before and last_step > run * 0.7, [before, last_step, run])
	# A tall wall: hit it early, slide up it for longer than mantle_remember, then the ledge.
	ledge.position.y += 1.6
	await physics_frame
	var wait := [0, 0]
	var up_wall := func(f: int) -> void:
		if f == 0:
			wait[0] = 0
			p.global_position.z = spot.z - 1.3
		if f == 2:
			p.velocity.z = -run * 2.0
			p.velocity.y = 14.0
		if f > 3 and not m.active() and p.is_on_wall():
			wait[0] += 1
		wait[1] = maxi(wait[1], wait[0])
	var tall: Array = await go.call({"mantle_remember": 0.05}, 70, jump_in, up_wall)
	_check("mantle by speed: sliding up a tall wall longer than mantle_remember still gives your speed back at the top",
		wait[1] > 6 and starts.call(tall) > 0 and flat.call(after.call(tall)) > run * 2.0 - 1.5, [wait[1], starts.call(tall), flat.call(after.call(tall)) if starts.call(tall) > 0 else -1.0])
	ledge.position.y -= 1.6
	await physics_frame
	# Coming in fast you grab before the wall: never stopped by it, and going forward from the first
	# step. With mantle_grab_ahead 0 the wall stops you.
	var touched := [0]
	var forward := []
	var rush_free := func(_f: int) -> void:
		if m.active():
			forward.append(p.global_position.z)
		elif p.global_position.y > 0.3 and p.global_position.z > spot.z - 1.2:
			p.velocity.z = -run * 3.0
		if not m.active() and p.is_on_wall():
			touched[0] += 1
	var ahead: Array = await go.call({}, 40, [[0, "press", "move_forward"], [0, "press", "jump"]], rush_free)
	var touched_ahead: int = touched[0]
	var went: float = forward[0] - forward[1] if forward.size() > 1 else 0.0
	touched[0] = 0
	var late: Array = await go.call({"mantle_grab_ahead": 0.0}, 40, [[0, "press", "move_forward"], [0, "press", "jump"]], rush_free)
	_check("mantle: the faster you come the earlier you grab: the wall never stops you, and you keep going forward while you rise (mantle_grab_ahead 0: it does)",
		starts.call(ahead) > 0 and touched_ahead == 0 and went > 0.05 and touched[0] > 0, [starts.call(ahead), touched_ahead, went, starts.call(late), touched[0]])
	# A dash into a ledge goes straight into the climb, and you keep what the dash leaves you with.
	var dash_in: Array = await go.call({}, 60, [[0, "press", "move_forward"], [0, "press", "jump"], [8, "press", "dash"], [10, "release", "dash"]], func(f: int) -> void:
		if f == 0:
			p.global_position.z = spot.z + 1.0)
	var first: int = starts.call(dash_in)
	_check("mantle: a dash runs straight into the climb, no wait against the wall", first > 8 and dash_in[first - 1][Col.DASHING] == 1 and dash_in[first][Col.DASHING] == 0 and first < 8 + 8 and absf(flat.call(after.call(dash_in)) - p.dash.exit_speed()) < 1.0,
		[first, dash_in.map(func(r: Array) -> int: return r[Col.DASHING]).count(1), flat.call(after.call(dash_in))])
	p.dash.dash_only = true   # (Nothing Else While Dashing: the dash is done first, then the climb)
	var dash_first: Array = await go.call({}, 60, [[0, "press", "move_forward"], [0, "press", "jump"], [8, "press", "dash"], [10, "release", "dash"]], func(f: int) -> void:
		if f == 0:
			p.global_position.z = spot.z + 1.0)
	p.dash.dash_only = false
	var climbs: int = starts.call(dash_first)
	var dashed: Array = range(dash_first.size()).filter(func(i: int) -> bool: return dash_first[i][Col.DASHING] == 1)
	_check("mantle: with Nothing Else While Dashing the climb waits till the dash is done", dashed.size() >= int(p.dash.dash_time * 60.0) - 1 and climbs > dashed[-1], [climbs, dashed])
	# A jump that clears the ledge by itself isn't grabbed.
	var clears: Array = await go.call({"mantle_grab_ahead": 0.2}, 40, [[0, "press", "move_forward"]], func(f: int) -> void:
		if f == 1:
			p.global_position.y = spot.y + 1.2
			p.velocity = Vector3(0, 14.0, -run))
	_check("mantle: a ledge your jump clears by itself is never grabbed", starts.call(clears) == -1 and clears[25][Col.Y] > 2.2 and clears[25][Col.Z] < spot.z - 2.0, [starts.call(clears), clears[25].slice(0, 3)])
	# An enemy is no ledge: jumping or dashing at one never climbs it.
	ledge.position.x += 50.0
	var foe = _spawn_fighter(spot + Vector3(0, 0, -4), {"max_health": 5000.0}, "res://scenes/enemies/hasp.tscn")
	await _frames(20)
	var at_foe := []
	for start_y: float in [0.3, 0.6, 1.0]:
		for dash: bool in [false, true]:
			var steps := [[0, "press", "move_forward"]] + ([[3, "press", "dash"], [5, "release", "dash"]] if dash else [])
			var met := [false]
			var rows: Array = await go.call({}, 45, steps, func(f: int) -> void:
				if f == 1:
					foe.global_position = spot + Vector3(0, 0, -4)
					p.global_position = spot + Vector3(0, start_y, 0)
					p.velocity = Vector3(0, 4.0, -run)
				met[0] = met[0] or p.global_position.distance_to(foe.global_position) < 1.6)
			at_foe.append([met[0], starts.call(rows)])
	foe.queue_free()
	await _frames(2)
	ledge.position.x -= 50.0
	await physics_frame
	_check("mantle: an enemy is no ledge: jumping or dashing at one never climbs it", at_foe.all(func(a: Array) -> bool: return a[0] and a[1] == -1), at_foe)
	# The wait before the next climb.
	var cds := []
	for r: float in [0.3, 0.0]:
		var seen := [0.0]
		await go.call({"mantle_rest": r}, 50, jump_in, func(_f: int) -> void: seen[0] = maxf(seen[0], m._cd))
		cds.append(seen[0])
	_check("mantle settings: mantle_rest is the wait before the next climb", absf(cds[0] - 0.3) < 0.02 and cds[1] == 0.0, cds)
	ledge.queue_free()
	root.get_node("MoveTraceFloor").queue_free()
	await physics_frame


## An enemy near the crosshair wins over what's under it (Grapple.enemy_first): over a wall, the floor
## and a ledge; the one nearest the crosshair; not a dead one, one behind a wall, out of the cone or
## out of reach. Then a real press of the key takes you to it.
func _hook_enemy_checks(player) -> void:
	var g = player.grapple
	var pad = root.get_node("Pad")
	var was_pad: bool = pad.using_pad
	var inv: bool = player.invulnerable
	pad.using_pad = false
	player.invulnerable = true
	var at := Vector3(0, 300, 1500)
	var boxes := [_test_box(at + Vector3(0, -0.5, 0), Vector3(80, 1, 80)), _test_box(at + Vector3(0, 10, -18), Vector3(60, 20, 2)),
		_test_box(at + Vector3(-1.4, 1.0, -8), Vector3(2, 2, 2))]   # floor, a wall behind it all, a block with a ledge beside it
	var f = _spawn_fighter(at + Vector3(0, 0, -10), {"max_health": 5000.0}, "res://scenes/enemies/hasp.tscn")
	var f2 = _spawn_fighter(at + Vector3(6, 0, -10), {"max_health": 5000.0}, "res://scenes/enemies/hasp.tscn")
	_put(player, at + Vector3(0, 0.1, 0))
	player.rotation = Vector3.ZERO
	await _frames(30)
	var mid: Vector3 = _combat().center(f)
	var look := func(p: Vector3) -> Array:
		_aim_at(player, p)
		await _frames(3)
		var h: Dictionary = g.aiming.find()
		return [h.get("how", ""), h.get("collider")]
	var got := {}
	for on in [false, true]:
		g.enemy_first = on
		got[["wall", on]] = await look.call(mid + Vector3(1.4, 1.2, 0))      # the wall right under the crosshair, the enemy just beside it
		got[["floor", on]] = await look.call(at + Vector3(1.0, 0, -8.6))
		got[["ledge", on]] = await look.call(at + Vector3(-0.6, 2.15, -7))    # just over the block: its top (a ledge)
	var wins: bool = got[["wall", true]] == ["enemy", f] and got[["floor", true]] == ["enemy", f] and got[["ledge", true]] == ["enemy", f] \
		and got[["wall", false]][1] != f and got[["floor", false]][1] != f and got[["ledge", false]] == ["ledge", boxes[2]]
	var dead_on: Array = await look.call(mid)
	var nearest: Array = await look.call(mid + Vector3(5.0, 0.6, 0))
	var wide: Array = await look.call(mid + Vector3(0, 6, 0))      # ~30 degrees over it
	var screen := _test_box(at + Vector3(0, 2, -6), Vector3(5, 4, 0.5))
	await _frames(2)
	var hidden: Array = await look.call(mid + Vector3(0.8, 0.5, 0))
	screen.queue_free()
	g.grapple_range = 8.0
	var far: Array = await look.call(mid + Vector3(1.4, 1.2, 0))
	g.grapple_range = 42.0
	_check("hook: an enemy near the crosshair wins over the wall, the floor or the ledge under it (switch off: it doesn't); the nearest of two; not behind a wall, far off the crosshair or out of reach",
		wins and dead_on == ["aim", f] and nearest == ["enemy", f2] and wide[1] != f and hidden[0] != "enemy" and far[1] != f, [got, dead_on, nearest, wide, hidden, far])
	# For real: the key pressed with the wall under the crosshair: on the rope to the enemy, and there.
	await look.call(mid + Vector3(1.4, 1.2, 0))
	var d0: float = player.global_position.distance_to(f.global_position)
	Input.action_press("grapple")
	var on_it := false
	var closest := d0
	for i in 90:
		await physics_frame
		on_it = on_it or (g.is_pulling() and g.hooked_enemy() == f)
		closest = minf(closest, player.global_position.distance_to(f.global_position))
	Input.action_release("grapple")
	_check("hook: pressed with a wall under the crosshair and an enemy beside it, it takes you to the enemy", on_it and g.last_catch == "enemy" and d0 > 8.0 and closest < 2.5, [on_it, g.last_catch, d0, closest])
	g.release()
	f.health.take_damage(99999.0, mid)
	await _frames(3)
	_put(player, at + Vector3(0, 0.1, 0))
	await _frames(40)
	var corpse: Array = await look.call(mid + Vector3(1.4, 1.2, 0))
	# One dead right under the crosshair (its body still in the way), a living one just beside it.
	f2.global_position = at + Vector3(1.6, 0, -10)
	await _frames(3)
	var body: bool = is_instance_valid(f) and not _combat().is_alive(f)
	var over: Array = await look.call(_combat().center(f) if body else mid)
	_check("hook: a dead enemy doesn't win, and one under the crosshair doesn't hide the living one beside it", body and corpse[0] != "enemy" and over == ["enemy", f2], [body, corpse, over])
	for x in [f, f2]:
		if is_instance_valid(x):
			x.queue_free()
	for b in boxes:
		b.queue_free()
	await _hitstop_over()
	player.invulnerable = inv
	pad.using_pad = was_pad


## Hook aim help, on a private pad: what's dead under the crosshair wins (a wall just
## under its own edge: that edge's top); a ledge just past the
## crosshair still catches on its top (the old 9-ray aim missed it), and a near ledge beats the
## far wall behind it; never a "ledge" that's a floor behind a wall going on up, or the floor at
## your feet; a press a hair early (nothing in reach, or still cooling down) waits and then
## throws; a miss that brushes an edge snags it; nothing catches on a wall running alongside.
func _hook_aim_checks(player) -> void:
	await _hook_ride_checks(player)
	var g = player.grapple
	var pad = root.get_node("Pad")
	var was_pad: bool = pad.using_pad
	pad.using_pad = false
	g.hold_to_hang = false
	var deg0: float = g.aim_assist_deg
	var snag0: float = g.snag_distance
	var ground := _test_box(Vector3(500, -0.5, -20), Vector3(60, 1, 90))
	var block := _test_box(Vector3(500, 3, -12), Vector3(8, 6, 4))   # front face at z -10, top at 6 m
	_put(player, Vector3(500, 0.05, 0))
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var eye: Vector3 = player.camera.global_position
	# Just over the rim, sky behind it.
	_aim_at(player, Vector3(500, 6.6, -10))
	await _frames(2)
	var t: Dictionary = g.aiming.find()
	var on_top: bool = t.get("how") == "ledge" and absf(t["position"].y - 6.0) < 0.05 and t["position"].z < -10.1 and t["position"].z > -10.6
	g.aim_assist_deg = 2.5
	g.ledge_pick = false
	var old_missed: bool = g.aiming.find().is_empty()
	g.aim_assist_deg = deg0
	g.ledge_pick = true
	_check("hook aim: 0.6 m over a ledge's rim catches its top (the old 2.5° ring found nothing)", on_top and old_missed, [t.get("how"), t.get("position"), old_missed])
	# Dead on the wall face, 1 m under its edge: the top (Ledge Search Height, 1.2 m). 2 m under: the face.
	_aim_at(player, Vector3(500, 5.0, -10))
	await _frames(2)
	var high: Dictionary = g.aiming.find()
	_aim_at(player, Vector3(500, 4.0, -10))
	await _frames(2)
	t = g.aiming.find()
	_check("hook aim: dead on a wall 1 m under its edge catches the top; 2 m under, what's under the crosshair wins (the face)", high.get("how") == "ledge" and absf(high["position"].y - 6.0) < 0.05 \
		and t.get("how") == "aim" and absf(t["position"].z + 10.0) < 0.05 and absf(t["position"].y - 4.0) < 0.3, [high.get("how"), high.get("position"), t.get("how"), t.get("position")])
	# Something plain far behind: aimed just past the near ledge = the near ledge; aimed well up = the far wall.
	# (a tall pillar 1.2° to the side: not under the crosshair, only in the cone, nearer it than the
	# ledge; then a wide wall dead under the crosshair. Both 34 m off, inside the hook's reach.)
	var near_won := []
	for h_far: float in [17.0, 40.0]:
		var far := _test_box(Vector3(501.8, 20, -36), Vector3(2.4, 40, 4)) if h_far < 30.0 \
			else _test_box(Vector3(500, 20, -36), Vector3(30, 40, 4))   # face at z -34
		await physics_frame
		_aim_at(player, Vector3(500, 6.6, -10))
		await _frames(2)
		var cam_now: Transform3D = player.camera.global_transform
		var dead_on: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(cam_now.origin, cam_now.origin - cam_now.basis.z * 42.0)).is_empty()
		t = g.aiming.find()
		near_won.append([dead_on, t.get("how") == "ledge" and absf(t["position"].y - 6.0) < 0.05 and absf(t["position"].z + 10.3) < 0.05])
		if h_far < 30.0:
			far.queue_free()
			await physics_frame
		else:
			_aim_at(player, Vector3(500, 24, -34))   # well up (8° over the ledge): the far wall itself
			await _frames(2)
			var t2: Dictionary = g.aiming.find()
			far.queue_free()
			_check("hook aim: just past a near ledge it beats a far wall in the cone or dead behind; aimed well up at the far wall, the far wall",
				near_won == [[false, true], [true, true]] and t2.get("how") == "aim" and absf(t2["position"].z + 34.0) < 0.05, [near_won, t2.get("how"), t2.get("position")])
	# Never a ledge: a floor behind a wall that goes on up (unit check on the ledge finder), or the floor at your feet.
	var tall := _test_box(Vector3(520, 5, -10), Vector3(6, 10, 0.2))      # face at z -9.9
	var shelf := _test_box(Vector3(520, 2.5, -11.5), Vector3(6, 0.4, 2.8))  # behind it, top at 2.7
	await physics_frame
	var feet: float = player.global_position.y
	var behind: Dictionary = g.aiming.ledge(eye, {"position": Vector3(520, 2.3, -9.9), "normal": Vector3(0, 0, 1), "collider": tall}, feet)
	var real: Dictionary = g.aiming.ledge(eye, {"position": Vector3(500, 5.5, -10), "normal": Vector3(0, 0, 1), "collider": block}, feet)
	var flat_floor: Dictionary = g.aiming.ledge(eye, {"position": Vector3(500, 0.0, -6), "normal": Vector3.UP, "collider": ground}, feet)
	_check("hook aim: a floor behind a wall that goes on up is no ledge, nor the floor at your feet; a real ledge is", behind.is_empty() and flat_floor.is_empty() and real.get("how") == "ledge", [behind, flat_floor, real.get("position")])
	tall.queue_free()
	shelf.queue_free()
	# A press with nothing in reach waits, and throws the moment the ledge comes into the cone.
	_aim_at(player, Vector3(500, 40, -2))
	await _frames(2)
	var sky: bool = g.aiming.find().is_empty()
	var shots0: int = g.shots
	g.press({})
	var waited: bool = g.state == g.IDLE and g._buffer_t > 0.0
	await physics_frame
	_aim_at(player, Vector3(500, 6.6, -10))
	for i in 10:
		await physics_frame
		if g.state != g.IDLE:
			break
	_check("hook press buffer: nothing in reach = it waits; the ledge comes into reach = it throws there", sky and waited and g.state != g.IDLE and g.last_catch == "buffer" and g.shots == shots0 + 1 and absf(g.anchor.y - 6.0) < 0.05, [sky, waited, g.state, g.last_catch, g.anchor])
	g.release()
	# Pressed while the hook is still cooling down (0.1 s left): it throws when it's ready.
	g.state = g.IDLE
	g._cd = 0.1
	_aim_at(player, Vector3(500, 4.0, -10))
	await _frames(2)
	g._cd = 0.1
	var thrown_at_once: bool = g.press(g.aiming.find())
	var frames := 0
	for i in 20:
		await physics_frame
		frames += 1
		if g.state != g.IDLE:
			break
	_check("hook press buffer: pressed 0.1 s before it's ready = thrown when ready, not lost", not thrown_at_once and g.state != g.IDLE and frames >= 5 and frames <= 8, [thrown_at_once, g.state, frames])
	g.release()
	g.state = g.IDLE
	g._cd = 0.0
	# Pressed while the last one still flies back, with its whole cooldown to go: thrown once it is back and ready, with nobody
	# pressing again. Nothing in reach then: a miss, once Early Press Time is up.
	var again := []
	for early: float in [g.press_buffer, 0.0]:
		for at_sky: bool in [false, true]:
			var early_was: float = g.press_buffer
			g.press_buffer = early
			_aim_at(player, Vector3(500, 4.0, -10))
			await _frames(2)
			g._throw(g.aiming.find())
			await _until(func() -> bool: return g.state == g.HOOKED, 60)
			g.release(true)
			g._head = Vector3(500, 4.0, -40)   # (a long way back)
			await physics_frame
			var back_coming: bool = g.state == g.RETRACTING and g._cd > early
			if at_sky:
				_aim_at(player, Vector3(500, 40, -2))
			shots0 = g.shots
			g._use_key(true)
			var early_throw := false
			var wait := 0
			while g.shots == shots0 and wait < 120:
				early_throw = early_throw or g.state == g.FLYING
				await physics_frame
				wait += 1
			again.append([back_coming, not early_throw and g.shots == shots0 + 1, g._missed == at_sky, absf(wait / 60.0 - g.cooldown - (early if at_sky else 0.0)) < 0.06, wait])
			g.press_buffer = early_was
			g.stop()
			g._cd = 0.0
			_put(player, Vector3(500, 0.05, 0))
			await _frames(3)
	_check("hook press buffer: pressed while the last hook still flies back = thrown as soon as it's back and ready, whatever Early Press Time is", again.all(func(r: Array) -> bool: return not r.has(false)), again)
	# Nothing ever comes into reach: once the wait is up it's a miss (thrown, counted).
	_aim_at(player, Vector3(500, 40, -2))
	await _frames(2)
	shots0 = g.shots
	var misses0: int = g.misses
	g.press({})
	for i in 60:
		await physics_frame
		if g.misses > misses0:
			break
	_check("hook press buffer: nothing in reach before the wait is up = a plain miss (thrown and counted)", g.shots == shots0 + 1 and g.misses == misses0 + 1, [g.shots - shots0, g.misses - misses0])
	await _frames(int(g.cooldown * 60.0) + 5)
	# Snag: aim help off, the crosshair clears the rim by 0.35 m (sky behind) - the miss brushes
	# the edge and catches on the top. Snag off: the same throw comes back empty.
	g.aim_assist_deg = 0.0
	g.snag_distance = 0.0
	_put(player, Vector3(500, 0.05, 0))
	_aim_at(player, Vector3(500, 6.35, -10))
	await _frames(2)
	var none_seen: bool = g.aiming.find().is_empty()
	misses0 = g.misses
	g.fire()
	var ever := false
	for i in 40:
		await physics_frame
		ever = ever or g.is_pulling()
	var no_snag_missed: bool = not ever and g.misses == misses0 + 1
	await _frames(int(g.cooldown * 60.0) + 5)
	g.snag_distance = snag0
	_put(player, Vector3(500, 0.05, 0))
	_aim_at(player, Vector3(500, 6.35, -10))
	await _frames(2)
	g.fire()
	var snagged := false
	var snag_at := Vector3.ZERO
	for i in 40:
		await physics_frame
		if g.is_pulling():
			snagged = g.last_catch == "snag"
			snag_at = g.anchor
			break
	_check("hook snag: a miss that brushes a ledge catches on its top (snag off: the same throw misses)", none_seen and no_snag_missed and snagged and absf(snag_at.y - 6.0) < 0.05,
		[none_seen, no_snag_missed, snagged, g.last_catch, snag_at])
	g.release()
	g.aim_assist_deg = deg0
	block.queue_free()
	# A wall running alongside you: aiming ahead into the open finds nothing, and a miss doesn't snag it.
	var side := _test_box(Vector3(499.2, 3, -20), Vector3(0.2, 6, 40))   # face at x 499.3, left of you
	await _frames(int(g.cooldown * 60.0) + 5)
	_put(player, Vector3(500, 0.05, 0))
	_aim_at(player, Vector3(500, 1.6, -60))
	await _frames(2)
	var nothing_ahead: bool = g.aiming.find().is_empty()
	misses0 = g.misses
	g.fire()
	ever = false
	for i in 40:
		await physics_frame
		ever = ever or g.is_pulling()
	_check("hook aim: a wall running alongside isn't caught (no help onto it, no snag on it)", nothing_ahead and not ever and g.misses == misses0 + 1, [nothing_ahead, ever, g.misses - misses0])
	side.queue_free()
	ground.queue_free()
	g.hold_to_hang = true
	pad.using_pad = was_pad
	await _frames(int(g.cooldown * 60.0) + 5)
	_put(player, Vector3(0, 0.05, 34))
	await _frames(5)


## The navigation map: once a level is baked, its floor is in it (paths work). (The old
## chargers' and floaters' leap and rope checks are in legacy/tests/smoke/.)
func _leap_checks() -> void:
	var o := Vector3(600, 0, 0)
	var lvl = await _leap_level(o)
	var probe := o + Vector3(-10, 0, 0)
	_check("nav: once baked, the floor is in the navigation map (paths work)", \
		NavigationServer3D.map_get_closest_point(lvl.get_world_3d().navigation_map, probe).distance_to(probe) < 1.0)
	lvl.queue_free()
	await _frames(3)


# Walking (just W) onto the pink launch ramp from the floor goes up it: no lip at the bottom.
func _ramp_walk_checks(player) -> void:
	_put(player, Vector3(0, 0.05, 17))
	player.rotation.y = 0.0   # facing -Z, toward the ramp's low end (z ~ 13)
	await _frames(3)
	Input.action_press("move_forward")
	var top := 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	_check("ramp: holding W walks up the launch ramp (no lip)", top > 1.0, top)
	await _frames(2)


# Slid under something low and stopped (can't stand up there): WASD still moves you (crawl).
func _crawl_checks(player) -> void:
	var ceiling := _test_box(Vector3(30, 1.2, 30), Vector3(6, 0.4, 6))   # underside at 1.0 m
	_put(player, Vector3(38, 0.05, 30))
	player.rotation.y = 0.0
	await _frames(3)   # the box has to reach the physics world first
	player.slide.start_slide(Vector3.ZERO)   # low (0.9 m) ...
	_put(player, Vector3(30, 0.05, 30))   # ... and under it, at a standstill
	await _frames(3)
	var from: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	var moved: float = player.global_position.distance_to(from)
	_check("crawl: stuck low under something, W still moves you (crouched)", player.crouching and moved > 0.5, [player.crouching, moved])
	ceiling.free()
	await _frames(3)
	_check("crawl: out from under it you stand up again", not player.is_low() and is_equal_approx(player._shape.height, player.stand_height))
	player.velocity = Vector3.ZERO


# Ctrl/C: slow = crouch, running = slide (ends crouched if held), air = slam. Never stuck short.
func _crouch_checks(player) -> void:
	_put(player, Vector3(30, 0.05, 30))
	player.rotation.y = 0.0
	await _frames(3)
	Input.action_press("slide")
	await _frames(3)
	_check("crouch: Ctrl standing still crouches (not a slide)", player.crouching and not player.sliding \
		and is_equal_approx(player._shape.height, player.slide_height), [player.crouching, player.sliding])
	Input.action_press("move_forward")
	await _frames(30)
	var spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check("crouch: walking crouched is slow", player.crouching and spd <= player.slide.crouch_speed + 0.01, spd)
	Input.action_release("move_forward")
	Input.action_release("slide")
	await _frames(3)
	_check("crouch: let go, you stand up", not player.is_low() and is_equal_approx(player._shape.height, player.stand_height))
	# Running + Ctrl = slide; holding it until it slows = crouched.
	_put(player, Vector3(30, 0.05, 30))
	player.velocity = Vector3(0, 0, -9.0)
	Input.action_press("slide")
	await _frames(2)
	_check("crouch: Ctrl while running slides", player.sliding, player.sliding)
	for i in 240:
		await physics_frame
		if not player.sliding:
			break
	_check("crouch: a held slide ends crouched", player.crouching and not player.sliding, [player.crouching, player.sliding])
	Input.action_release("slide")
	await _frames(3)
	# Launched (vent, PIQUE knockback) or hooked mid-slide used to leave you 0.9 m tall.
	_put(player, Vector3(30, 0.05, 30))
	player.velocity = Vector3(0, 0, -9.0)
	Input.action_press("slide")
	await _frames(2)
	player.launch(Vector3(0, 6, 0))
	Input.action_release("slide")
	for i in 90:
		await physics_frame
		if player.is_on_floor() and i > 10:
			break
	await _frames(3)
	_check("crouch: launched mid-slide, you end up standing (not stuck short)", not player.is_low() \
		and is_equal_approx(player._shape.height, player.stand_height), [player.sliding, player.crouching, player._shape.height])
	player.velocity = Vector3.ZERO
	# Standing Height counts at once while you stand, feet on the floor; with no room above you, you crouch till there is.
	_put(player, Vector3(30, 0.05, 30))
	await _frames(10)
	var feet: float = player.global_position.y
	var tall: float = player.stand_height
	player.stand_height = 1.4
	var short := [player._shape.height, player.collider.position.y]
	await _frames(5)
	var on_feet: bool = player.is_on_floor() and absf(player.global_position.y - feet) < 0.02
	var lid := _test_box(Vector3(30, 1.65 + 0.25, 30), Vector3(3, 0.5, 3))
	await _frames(2)
	player.stand_height = tall
	await _frames(5)
	var under := [player.crouching, player._shape.height, absf(player.global_position.y - feet) < 0.02]
	lid.queue_free()
	await _frames(5)
	_check("body: Standing Height changes you as you stand, feet on the floor; under something too low for it you crouch, and stand up when it's gone",
		is_equal_approx(short[0], 1.4) and is_equal_approx(short[1], 0.7) and on_feet and under[0] and is_equal_approx(under[1], player.slide_height) and under[2]
		and not player.is_low() and is_equal_approx(player._shape.height, tall), [short, on_feet, under, player.is_low(), player._shape.height])


## Controller: bindings for both layouts, stick look (dead zone, curve, turn boost), aim assist,
## Square = reload, Triangle tap = last weapon / hold = wheel, Options pauses and Circle doesn't.
func _pad_checks(player) -> void:
	var pad = root.get_node("Pad")
	var gun = player.gun
	var has := func(action: String, button: int) -> bool:
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and e.button_index == button:
				return true
		return false
	var keys_kept := false
	for e in InputMap.action_get_events("jump"):
		keys_kept = keys_kept or e is InputEventKey
	# The three layouts put every action where the table in pad.gd says.
	var std: bool = has.call("jump", JOY_BUTTON_A) and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("throw", JOY_BUTTON_B) \
		and has.call("slide", JOY_BUTTON_LEFT_STICK) and has.call("melee", JOY_BUTTON_RIGHT_STICK) and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) \
		and has.call("pad_swap", JOY_BUTTON_Y) and has.call("pad_use", JOY_BUTTON_X) and has.call("throwable_next", JOY_BUTTON_DPAD_RIGHT) \
		and has.call("item_next", JOY_BUTTON_DPAD_DOWN) and InputMap.action_get_events("sprint").filter(func(e): return e is InputEventJoypadButton).is_empty()
	pad.layout = 1
	var classic: bool = has.call("throw", JOY_BUTTON_RIGHT_SHOULDER) and has.call("slide", JOY_BUTTON_B) and has.call("dash", JOY_BUTTON_LEFT_STICK) \
		and not has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER)
	pad.layout = 2
	var wheel_l1: bool = has.call("pad_swap", JOY_BUTTON_LEFT_SHOULDER) and has.call("grapple", JOY_BUTTON_Y) and not has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) \
		and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("throw", JOY_BUTTON_B)
	var names_l1: Array = [pad.button_for("pad_swap", -1, 1), pad.button_for("grapple", -1, 0), pad.page_buttons()]
	pad.layout = 0
	var names: Array = [pad.button_for("throw", -1, 1), pad.button_for("throw", -1, 0), pad.button_for("fire", -1, 1), pad.button_for("slide", -1, 1)]
	_check("pad: three layouts bind (standard / shooter classic / wheel on L1), keyboard kept, names follow", keys_kept and std and classic and wheel_l1 \
		and names == ["Circle", "B", "R2", "L3"] and names_l1[0] == "L1" and names_l1[1] == "Y", [keys_kept, std, classic, wheel_l1, names, names_l1])
	# New keyboard keys: G throws, T / Z cycle the belts.
	var key_has := func(action: String, key: int) -> bool:
		for e in InputMap.action_get_events(action):
			if e is InputEventKey and e.physical_keycode == key:
				return true
		return false
	_check("keys: G throw, T cycles throwables, Z cycles consumables", key_has.call("throw", KEY_G) and key_has.call("throwable_next", KEY_T) and key_has.call("item_next", KEY_Z))
	# Stick: nothing inside the dead zone, finer than linear at half tilt, full speed at full tilt.
	var dz: Vector2 = pad.shape(Vector2(0.08, 0.0))
	var half: Vector2 = pad.shape(Vector2(0.5, 0.0))
	var full: Vector2 = pad.shape(Vector2(1.0, 0.0))
	_check("pad stick: dead zone, response curve, full tilt = full speed", dz == Vector2.ZERO and half.x > 0.0 and half.x < 0.4 and is_equal_approx(full.x, 1.0), [dz, half, full])
	pad.aim_assist = false
	pad.using_pad = true
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var first: Vector2 = pad.look(Vector2(1, 0), 0.1)
	var turned: float = -player.rotation.y
	var last := Vector2.ZERO
	for i in 6:
		last = pad.look(Vector2(1, 0), 0.1)
	_check("pad look: full tilt turns at turn_speed, holding it boosts", absf(turned - deg_to_rad(pad.turn_speed * 0.1)) < 0.02 and last.x > first.x * 1.6, [rad_to_deg(turned), first.x, last.x])
	pad._boost_t = 0.0
	# Aim assist: an enemy just right of the crosshair slows a turn away from it and pulls toward it.
	# (On a private pad, nothing in the way: wherever the last section left you, a wall could be.)
	var aim_pad := _test_box(Vector3(300, -0.5, 0), Vector3(20, 1, 60))
	var pad_keep: Vector3 = player.global_position
	_put(player, Vector3(300, 0.05, 20))
	player.rotation.y = 0.0
	await _frames(2)
	var cam_xf: Transform3D = player.camera.global_transform
	var dummy = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(dummy)
	dummy.add_to_group("enemies")
	var aim_at: Vector3 = cam_xf.origin + (-cam_xf.basis.z).rotated(Vector3.UP, deg_to_rad(-3.0)) * 20.0
	dummy.global_position = aim_at - (Combat_center(dummy) - dummy.global_position)
	await _frames(2)
	var off: Vector2 = pad.look(Vector2(-0.6, 0), 0.05)
	player.rotation.y = 0.0
	pad.aim_assist = true
	var on: Vector2 = pad.look(Vector2(-0.6, 0), 0.05)
	var found: bool = pad.assist_target == dummy
	player.rotation.y = 0.0
	gun.player.arsenal.set_weapon(1)
	var no_shotgun: bool = pad._assist_target().is_empty()
	# Each gun's strength is its own stats' knob (its Lab section): turned up, the shotgun gets it too.
	var labp = root.get_node("Lab")
	labp.set_value("Shotgun", "aim_assist", 1.0)
	var shotgun_knob: bool = not pad._assist_target().is_empty()
	labp.set_value("Shotgun", "aim_assist", 0.0)
	var blade := -1
	for i in Weapons.count():
		if Weapons.def(i).kind == 1:
			blade = i
	var no_blade := true
	if blade >= 0:
		gun.player.arsenal.set_weapon(blade)
		no_blade = pad._assist_target().is_empty()
	gun.player.arsenal.set_weapon(0)
	_check("pad aim assist: finds the enemy near the crosshair, slows and pulls toward it; none on the shotgun (its stats' aim_assist 0) until its Lab knob turns it up; none on the sword",
		found and on.x > off.x * 0.85 and no_shotgun and shotgun_knob and no_blade, [found, off.x, on.x, no_shotgun, shotgun_knob, no_blade])
	dummy.queue_free()
	aim_pad.queue_free()
	_put(player, pad_keep)
	player.rotation.y = 0.0
	# Square / X: reload when there's nothing to use.
	gun.ammo = 1
	pad.use()
	var reloads: bool = gun.reloading
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	# Triangle / Y: a tap goes back to the last weapon.
	gun.player.arsenal.set_weapon(1)
	gun.player.arsenal.set_weapon(0)
	Input.action_press("pad_swap")
	await _frames(3)
	Input.action_release("pad_swap")
	await _frames(2)
	var tapped: bool = gun.player.arsenal.swapping and gun.player.arsenal.swap_to == 1
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	# Held: the wheel opens (no slow-down: it isn't free slow motion), L1 / R1 become its page
	# buttons (no grapple, no dash while it's up), the right stick picks, letting go swaps.
	Input.action_press("pad_swap")
	await _frames(int(pad.hold_time * 60.0) + 5)
	var opened: bool = pad.wheel_open and Engine.time_scale > 0.99
	var paged_keys: bool = has.call("wheel_page_next", JOY_BUTTON_RIGHT_SHOULDER) and has.call("wheel_page_prev", JOY_BUTTON_LEFT_SHOULDER) \
		and not has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) and not has.call("dash", JOY_BUTTON_RIGHT_SHOULDER)
	Input.action_press("look_down", 1.0)
	await _frames(3)
	var picked: int = pad.wheel_pick
	Input.action_release("look_down")
	Input.action_release("pad_swap")
	await _frames(2)
	var swapped_to: bool = not pad.wheel_open and gun.player.arsenal.swap_to == 3
	var restored: bool = has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) \
		and InputMap.action_get_events("wheel_page_next").filter(func(e): return e is InputEventJoypadButton).is_empty()
	_check("pad: Square reloads, Triangle tap = last weapon, hold = wheel (full speed, L1/R1 page it, stick picks, buttons come back)",
		reloads and tapped and opened and paged_keys and picked == 3 and swapped_to and restored, [reloads, tapped, opened, paged_keys, picked, swapped_to, restored])
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	# 8 slots (up, then clockwise); a weapon on slot 9 makes a second page that R1 flips to.
	var dirs: Array = [pad.wheel_slot(Vector2(0, -1)), pad.wheel_slot(Vector2(1, 0)), pad.wheel_slot(Vector2(0, 1)), pad.wheel_slot(Vector2(-1, 0)), pad.wheel_slot(Vector2(0.7, -0.7))]
	var settings = root.get_node("Settings")
	settings.set_wheel([0, -1, 1, -1, -1, -1, 2, -1, -1, 3, -1, -1, -1, -1, -1, -1])
	var two_pages: bool = pad.wheel_pages() == 2
	pad._open_wheel()
	pad.wheel_page = 0
	Input.action_press("wheel_page_next")
	await _frames(3)
	var flipped: bool = pad.wheel_page == 1 and pad.wheel_weapon(1) == 3
	Input.action_release("wheel_page_next")
	pad._close_wheel(false)
	settings.set_wheel([])
	_check("pad wheel: 8 slots clockwise from up, a second page appears and flips", dirs == [0, 2, 4, 6, 1] and two_pages and flipped and pad.wheel_pages() == (2 if gun.player.arsenal.loadout().size() > 8 else 1), [dirs, two_pages, flipped, pad.wheel_pages(), gun.player.arsenal.loadout().size()])   # (back to the default: more than 8 weapons carried = two pages)
	# Slow-downs stack instead of replacing each other: the wheel (if the Lab slows it) can't cut a finisher slow-mo short.
	var fx = root.get_node("Fx")
	pad.wheel_time_scale = 0.5
	fx.slowmo(0.2, 3.0)
	pad._open_wheel()
	var both_slow: float = Engine.time_scale
	pad._close_wheel(false)
	var still_slow: float = Engine.time_scale
	pad.wheel_time_scale = 1.0
	fx.clear()
	_check("time: the wheel's slow-down multiplies with a slow-mo, and closing it keeps the slow-mo", absf(both_slow - 0.1) < 0.02 and absf(still_slow - 0.2) < 0.02 and Engine.time_scale == 1.0, [both_slow, still_slow, Engine.time_scale])
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	# Options pauses; Circle / B (a game button) doesn't.
	var pause = root.get_node("Pause")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	Input.parse_input_event(b)
	await _frames(2)
	var b_ignored: bool = not pause.is_open
	b.pressed = false
	Input.parse_input_event(b)
	var st := InputEventJoypadButton.new()
	st.button_index = JOY_BUTTON_START
	st.pressed = true
	Input.parse_input_event(st)
	await _frames(2)
	var opts: bool = pause.is_open
	st.pressed = false
	Input.parse_input_event(st)
	await _frames(1)
	pause.set_open(false)
	await _frames(2)
	_check("pad: Options pauses, Circle / B doesn't", b_ignored and opts, [b_ignored, opts])
	# Circle closes the pause menu (back); that same press must not throw once the game resumes.
	pause.set_open(true)
	await _frames(2)
	b.pressed = true
	Input.parse_input_event(b)   # held down, not let go
	await physics_frame
	await physics_frame
	var closed_by_b: bool = not pause.is_open
	var no_throw: bool = not Input.is_action_pressed("throw")
	b.pressed = false
	Input.parse_input_event(b)
	await _frames(1)
	_check("pad: Circle backing out of the pause menu doesn't throw as the game resumes", closed_by_b and no_throw, [closed_by_b, no_throw])
	# Pause menu tabs: R1 flips game -> loadout -> settings, L1 back (wraps).
	pause.set_open(true)
	await _frames(1)
	var r1 := InputEventJoypadButton.new()
	r1.button_index = JOY_BUTTON_RIGHT_SHOULDER
	r1.pressed = true
	var l1 := InputEventJoypadButton.new()
	l1.button_index = JOY_BUTTON_LEFT_SHOULDER
	l1.pressed = true
	pause._tab_input(r1)
	var on_loadout: bool = pause._page == 1 and pause.loadout.visible and not pause._main.visible
	# Loadout: pressing the up slot puts the next weapon there; the one it replaced takes its place.
	pause.loadout.cycle_wheel(0)
	var arranged: Array = settings.get_wheel()
	var label_ok: bool = pause.loadout.wheel[0].text == "shotgun" and pause.loadout.wheel[2].text == "assault rifle"
	settings.set_wheel([])
	pause._tab_input(r1)
	var on_settings: bool = pause._page == 2 and pause.settings.visible
	pause._tab_input(r1)
	pause._tab_input(l1)
	var wrapped: bool = pause._page == 2
	pause.set_open(false)
	await _frames(1)
	_check("pause: L1 / R1 flip tabs (game, loadout, settings, wrapping); Loadout arranges the wheel (swap)", on_loadout and arranged[0] == 1 and arranged[2] == 0 \
		and label_ok and on_settings and wrapped, [on_loadout, arranged.slice(0, 3), label_ok, on_settings, wrapped])
	# Settings > layout picks the controller layout; Defaults hands it back to the Lab.
	settings.set_value("controller_layout", 2)
	var picked_l1: bool = pad.layout == 2 and has.call("pad_swap", JOY_BUTTON_LEFT_SHOULDER)
	settings.reset()
	_check("settings: controller layout picks Pad.layout, Defaults returns to the Lab's", picked_l1 and pad.layout == 0 and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER), [picked_l1, pad.layout])
	# The drawn controller and the Codex page read the layout (nothing hand-written to drift).
	var map = load("res://scripts/ui/controller_map.gd").new()
	map.which = 2
	var l1_word: String = map._labels().get("L1", "")
	map.which = 0
	var circle_word: String = map._labels().get(JOY_BUTTON_B, "")
	map.free()
	pad.layout = 2
	var codex_l1: String = load("res://scripts/ui/codex_data.gd")._controller_page()
	pad.layout = 0
	_check("controller picture + Codex page follow the layout", l1_word.contains("wheel") and circle_word == "throw" and codex_l1.contains("wheel on L1") \
		and codex_l1.contains("L1 (LB)"), [l1_word, circle_word])
	# Sprint mode on a controller: the stick pushed all the way forward sprints, half way doesn't.
	var sm: bool = player.sprint_mode
	player.sprint_mode = true
	pad.using_pad = true
	_put(player, Vector3(0, 0.05, 30))
	Input.action_press("move_forward", 1.0)
	await _frames(6)
	var full_sprint: bool = player.sprinting
	Input.action_press("move_forward", 0.6)
	await _frames(6)
	var half_sprint: bool = player.sprinting
	Input.action_release("move_forward")
	player.sprint_mode = sm
	await _frames(2)
	_check("pad sprint mode: stick all the way forward sprints, half way walks", full_sprint and not half_sprint, [full_sprint, half_sprint])
	pad.using_pad = false
	pad._boost_t = 0.0
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0


## The dash's settings: it never slows you down (dash_add_speed), what you keep (dash_keep), your
## rise comes back (dash_keep_rise), and flying where you look (dash_where_you_look).
func _dash_settings_checks(p) -> void:
	_move_needs_checks()
	var spot := Vector3(700, 0.05, 700)
	var knobs := ["dash_speed", "dash_exit_speed", "dash_add_speed", "dash_keep", "dash_keep_rise", "dash_where_you_look"]
	var keep := {}
	for k: String in knobs:
		keep[k] = p.dash.get(k)
	var base := {dash_speed = 30.0, dash_exit_speed = 15.0, dash_add_speed = 8.0, dash_keep = 0.3, dash_keep_rise = 1.0, dash_where_you_look = false}
	# One dash in the air, 30 m up, going `vel` (forward is -z), looking `pitch` degrees up, `key` held.
	var go := func(over: Dictionary, vel: Vector3, pitch := 0.0, key := "", height := 30.0, n := 30) -> Array:
		for k: String in base:
			p.dash.set(k, over.get(k, base[k]))
		var steps := [[2, "press", "dash"], [4, "release", "dash"]] + ([[1, "press", key]] if key != "" else [])
		return await _mt_run(p, spot + Vector3(0, height, 0), n, steps, func(f: int) -> void:
			if f == 2:
				p.velocity = vel
				p.head.rotation.x = deg_to_rad(pitch))
	var flat := func(r: Array) -> float: return Vector2(r[Col.VX], r[Col.VZ]).length()
	# The dash's own frames, and the first one after it.
	var during := func(rows: Array) -> Array: return rows.filter(func(r: Array) -> bool: return r[Col.DASHING] == 1)
	var after := func(rows: Array) -> Array:
		var last := -1
		for i in rows.size():
			if rows[i][Col.DASHING] == 1:
				last = i
		return rows[last + 1] if last >= 0 and last + 1 < rows.size() else []
	var bad := []
	var seen := {}
	for v: float in [0.0, 15.0, 22.0, 29.0, 40.0, 72.0]:
		var r: Array = await go.call({}, Vector3(0, 0, -v))
		var d: Array = during.call(r)
		var slow: float = d.map(flat).min() if not d.is_empty() else -1.0
		var out: float = flat.call(after.call(r)) if not d.is_empty() else -1.0
		var want_out := maxf(v, 15.0) + maxf(30.0 - maxf(v, 15.0), 0.0) * 0.3
		seen[v] = [snappedf(slow, 0.1), snappedf(out, 0.1)]
		if d.size() < 5 or absf(slow - maxf(30.0, v + 8.0)) > 0.05 or absf(out - want_out) > 0.05:
			bad.append(v)
	_check("dash: from standing to 72 m/s it's always faster than you were going and never leaves you slower", bad.is_empty(), [seen, bad])
	var add0: Array = await go.call({dash_add_speed = 0.0}, Vector3(0, 0, -40))
	var keep0: Array = await go.call({dash_keep = 0.0}, Vector3(0, 0, -15))
	var keep1: Array = await go.call({dash_keep = 1.0}, Vector3(0, 0, -15))
	_check("dash: dash_add_speed 0 keeps up with you; dash_keep 0 gives your speed back, 1 flies on at dash_speed",
		absf(during.call(add0).map(flat).min() - 40.0) < 0.05 and absf(flat.call(after.call(keep0)) - 15.0) < 0.05 and absf(flat.call(after.call(keep1)) - 30.0) < 0.05,
		[during.call(add0).map(flat).min(), flat.call(after.call(keep0)), flat.call(after.call(keep1))])
	# Dash after dash: it closes in on dash_speed, never past it.
	var v := 15.0
	for i in 8:
		v = flat.call(after.call(await go.call({}, Vector3(0, 0, -v))))
	_check("dash: eight in a row bring you close to dash_speed, never past it", v > 28.0 and v <= 30.01, v)
	# Going up: the rise comes back at the end (the dash itself is flat); falling isn't given back.
	var ups := []
	for r_keep: float in [1.0, 0.5, 0.0]:
		var r: Array = await go.call({dash_keep_rise = r_keep}, Vector3(0, 12, -15))
		ups.append([during.call(r).map(func(x: Array) -> float: return absf(x[Col.VY])).max(), after.call(r)[Col.VY]])
	var fell: Array = after.call(await go.call({}, Vector3(0, -20, -15)))
	_check("dash: dash_keep_rise gives your jump back after the dash (1 all, 0.5 half, 0 none); a fall still ends",
		ups.all(func(u: Array) -> bool: return u[0] < 0.01) and ups[0][1] > 11.5 and absf(ups[1][1] - 6.0) < 0.5 and absf(ups[2][1]) < 0.5 and absf(fell[Col.VY]) < 0.5, [ups, fell[Col.VY]])
	# Where you look: up, down, not sideways, not on the ground, and off by default.
	var on := {dash_where_you_look = true}
	var up: Array = during.call(await go.call(on, Vector3(0, 0, -15), 45.0, "move_forward"))
	var down: Array = during.call(await go.call(on, Vector3(0, 0, -15), -45.0, "move_forward"))
	var side: Array = during.call(await go.call(on, Vector3(0, 0, -15), 45.0, "move_left"))
	var off: Array = during.call(await go.call({}, Vector3(0, 0, -15), 45.0, "move_forward"))
	var ground: Array = during.call(await go.call(on, Vector3.ZERO, 45.0, "move_forward", 0.0))
	var into: Array = during.call(await go.call(on, Vector3(0, 0, -15), -45.0, "move_forward", 1.0))
	var s45 := 30.0 * sqrt(0.5)
	var ys := func(rows: Array) -> Array: return rows.map(func(r: Array) -> float: return snappedf(r[Col.VY], 0.1))
	_check("dash: dash_where_you_look flies up and down at the same speed, only forward and in the air; off, it stays flat",
		absf(up[2][Col.VY] - s45) < 0.1 and absf(flat.call(up[2]) - s45) < 0.1 and absf(down[2][Col.VY] + s45) < 0.1 \
			and ys.call(side).max() < 0.1 and ys.call(off).max() < 0.1 and ys.call(ground).max() < 0.1, [ys.call(up), ys.call(down), ys.call(side), ys.call(off), ys.call(ground)])
	_check("dash: dashed down into the floor, it goes on along it at full speed", flat.call(into[0]) < 25.0 and flat.call(into[-1]) > 29.9, into.map(flat))
	for k: String in knobs:
		p.dash.set(k, keep[k])
	p.head.rotation.x = 0.0
	_put(p, Vector3(0, 0.05, 34))
	await _frames(5)
