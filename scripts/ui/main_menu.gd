extends Control
## EXPERILAB main menu: the game opens here. PLAY goes to VERTIGO (its doors lead to every
## boss); JOIN and HOST are online play with friends (Net; Join greys out with no host address);
## Settings (the pause menu's page); Quit. The Lab's PLAY dropdown still reaches every mode.

const GAME := "res://scenes/main.tscn"

var dry_run := false          ## tests: play() picks the mode but doesn't load the game
var play_button: Button
var join_button: Button
var host_button: Button
var _game_res: Resource      ## the game scene, loaded in the background while you're on the menu
var blurb: Label             ## says what the focused button is about
var net_line: Label          ## online: connecting, joined, why it failed or ended (stays put while you hover)
var keys_hint: Label


func _ready() -> void:
	add_to_group("main_menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Lab.scene_mode = -1   # no game running: picking a mode mustn't restart this scene
	_lab_stats(false)           # the fps overlay is for fights
	Net.set_paused(false)
	Net.leave()   # back on the menu = out of any online session (hosting ends it for everyone)
	_build()
	play_button.grab_focus()   # Enter = play
	Net.status_changed.connect(_on_net_status)
	Net.joined.connect(_on_joined)
	if Net.last_message != "":   # why the last online session ended or failed
		net_line.text = Net.last_message
		Net.last_message = ""
	_autoplay()
	# Load the game scene on a thread now, so picking a fight doesn't wait for it.
	if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(GAME)



## Launch option for checking a build: `EXPERILAB.exe -- --autoplay=6` skips the menu into
## that mode (once per launch) and prints a status line a few seconds in. Add --goto=gloop
## (any boss) in a hub to start in front of that boss's door.
## Online, for testing two games on one PC: `-- --host` hosts, `-- --join=127.0.0.1` joins
## that address; `--net-report=12` prints who each game saw after 12 s (quits 3 s later);
## `--net-walk` walks forward once in; `--net-hunt` (joiner) goes after the host's enemies and shoots them (host: makes enemy-style effects). `--net-npcs` (joiner) talks to the consultant, hits him, pops a leprechaun. `--net-boss` (or `--net-boss=MODE`): the host opens BONK's door (or that boss's) (`--net-lead` on the joiner and `--net-follow` on the host: the joiner does), the other says yes, both shoot the boss. `--net-die=S` goes down S seconds into the fight; `--net-medic` goes and stands by a friend who is down. `--net-items` fires a bomb (with a dash and a slam) and drinks a heal, by turns. `--net-rope`: the host hooks the joiner again and again (pulls, a break-free, then flings).
static var _autoplayed := false

func _autoplay() -> void:
	if not _autoplayed:
		_net_launch()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay=") and not _autoplayed:
			_autoplayed = true
			var m := int(a.get_slice("=", 1))
			play.call_deferred(m)
			var tree := get_tree()   # the menu is gone by then: hold the tree, not self
			for g: String in OS.get_cmdline_user_args():
				if g.begins_with("--goto="):   # with a hub: start in front of that boss's door
					tree.create_timer(1.0).timeout.connect(func() -> void:
						Lab.get_node("ConsoleCommands").cmd_goto(g.get_slice("=", 1)))
			tree.create_timer(4.0).timeout.connect(func() -> void:
				var run := tree.get_first_node_in_group("run") as Run
				print("autoplay: mode %s arena %s enemies %d doors %d boss %s" % [run.mode if run else "?", run.arena if run else "?",
					tree.get_nodes_in_group("enemies").size(), tree.get_nodes_in_group("portals").size(),
					run.boss_label() if run else "?"]))


func _net_launch() -> void:
	var args := OS.get_cmdline_user_args()
	var tree := get_tree()
	for a: String in args:
		if a == "--host":
			_autoplayed = true
			_host.call_deferred()
		elif a.begins_with("--join="):
			_autoplayed = true
			_join.call_deferred(a.get_slice("=", 1))
		elif a.begins_with("--net-report="):
			tree.create_timer(float(a.get_slice("=", 1))).timeout.connect(func() -> void:
				print("NET " + Net.report())
				tree.create_timer(3.0).timeout.connect(tree.quit))   # (still here while the other game reports)
		elif a == "--net-walk":
			Net.joined.connect(func() -> void: tree.create_timer(2.0).timeout.connect(func() -> void: Input.action_press("move_forward")))
			if args.has("--host"):
				tree.create_timer(3.0).timeout.connect(func() -> void: Input.action_press("move_forward"))
		elif a == "--net-party-up":   # the host invites every friend once they're in; everyone says yes to party invites
			var invited := {}
			var partybot := Timer.new()
			partybot.wait_time = 0.3
			partybot.autostart = true
			tree.root.add_child.call_deferred(partybot)
			partybot.timeout.connect(func() -> void:
				if not Net.online():
					return
				if Net.ask.shown_key().begins_with("party"):
					Net.ask.answer(true)
				if Net.is_host():
					for id: int in Net.names:
						if id != Net.my_id() and not invited.has(id) and not Net.party.partner(id):
							invited[id] = true
							Net.party.invite(id))
		elif a.begins_with("--net-party-leave="):   # S seconds after first being in a party, leave it
			var after := float(a.get_slice("=", 1))
			var leavebot := Timer.new()
			leavebot.wait_time = 0.25
			leavebot.autostart = true
			tree.root.add_child.call_deferred(leavebot)
			var since := [-1.0]
			leavebot.timeout.connect(func() -> void:
				if since[0] < 0.0 and Net.party.in_party():
					since[0] = 0.0
				elif since[0] >= 0.0:
					since[0] += 0.25
					if since[0] >= after and Net.party.in_party():
						Net.party.leave())
		elif a == "--net-duel":   # the joiner backs off; then both turn to the other and shoot (140 health each, 14 rifle hits: both land hits before one goes down)
			if not args.has("--host"):
				Net.joined.connect(func() -> void: tree.create_timer(1.5).timeout.connect(func() -> void:
					Input.action_press("move_back")
					tree.create_timer(1.0).timeout.connect(func() -> void: Input.action_release("move_back"))))
			var duel := Timer.new()
			duel.wait_time = 0.2
			duel.autostart = true
			tree.root.add_child.call_deferred(duel)
			duel.timeout.connect(func() -> void:
				var me := Players.local()
				if me != null and not me.has_meta(&"duel_tough"):
					me.set_meta(&"duel_tough", true)
					me.max_health = 140.0
					me.health = 140.0
				var them: Array = tree.get_nodes_in_group("remote_players").filter(func(r: Node) -> bool: return (r as Node3D).visible)
				if me == null or them.is_empty() or Input.is_action_pressed("move_back"):
					return
				if args.has("--net-party-up") and Net.party.joins == 0:   # (a party test: no shots until the party is formed)
					return
				if Net.death.dead:   # (dead: wait to come back)
					return
				var d: Vector3 = (them[0] as Node3D).global_position + Vector3.UP * 1.0 - me.head.global_position
				me.rotation.y = atan2(-d.x, -d.z)
				me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
				me.gun.try_fire())
		elif a == "--net-items":   # once a friend is seen: fires a bomb (up and away), then drinks a heal, and again
			var turn := [0]
			var itembot := Timer.new()
			itembot.wait_time = 1.5
			itembot.autostart = true
			tree.root.add_child.call_deferred(itembot)
			itembot.timeout.connect(func() -> void:
				var me := Players.local()
				if me == null or me.items == null or tree.get_nodes_in_group("remote_players").is_empty():
					return
				turn[0] += 1
				if turn[0] % 2 == 1:
					me.head.rotation.x = 0.9
					var bd := Weapons.def(Weapons.slot_of(&"bomb_launcher"))   # (a bomb of yours: the host sees it fly and blow)
					KitShot.fire_yours(bd.action(&"fire").shot, me, bd, me.camera.global_position, -me.camera.global_basis.z)
					me.dash.start(Vector3.ZERO, Vector3.ZERO)   # (and a dash: the host hears it)
					me.global_position += Vector3.UP * 4.0   # (and from up there, a slam: the host sees it land)
					me.velocity = Vector3.ZERO
					me.slam.start()
				else:
					me.souls_rules = true   # (the heal flask is a Souls-rules item)
					me.health = me.max_health * 0.5
					me.items.get_item(&"heal").use(true))
		elif a == "--net-rope":   # host: hooks the friend again and again (the 3rd time and on, dashes = flings them). Joiner: stands 10 m off the host; breaks free (jumps) the 2nd time it's pulled
			var punched := [false]   # (one hook punch: two would take them out)
			var ropebot := Timer.new()
			ropebot.wait_time = 0.2
			ropebot.autostart = true
			tree.root.add_child.call_deferred(ropebot)
			ropebot.timeout.connect(func() -> void:
				var me := Players.local()
				var them: Array = tree.get_nodes_in_group("remote_players").filter(func(r: Node) -> bool: return (r as Node3D).visible)
				if me == null or them.is_empty():
					return
				var pal := them[0] as RemotePlayer
				var g := me.grapple
				if Net.is_host():
					if not punched[0] and g.hook_punch_ready(pal) and pal.global_position.distance_to(me.global_position) < 2.4:   # (the first pull: punch them as they come in, a hook punch)
						var f: Vector3 = pal.global_position + Vector3.UP * 1.0 - me.head.global_position
						me.rotation.y = atan2(-f.x, -f.z)
						me.head.rotation.x = atan2(f.y, Vector2(f.x, f.z).length())
						punched[0] = true
						tree.create_timer(0.03).timeout.connect(func() -> void: me.melee.punch())
					elif g.hauling() and Net.rope.hauls >= 3:
						Input.action_press("dash")
						tree.create_timer(0.1).timeout.connect(func() -> void: Input.action_release("dash"))
					elif g.state == Grapple.IDLE and g.cooldown_left() <= 0.0 and pal.global_position.distance_to(me.global_position) > 5.0:
						var d: Vector3 = pal.global_position + Vector3.UP * 0.9 - me.head.global_position
						me.rotation.y = atan2(-d.x, -d.z)
						me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
						g.hold_to_hang = false   # (the bot doesn't hold the key down)
						tree.create_timer(0.05).timeout.connect(func() -> void: g.fire())   # (the camera follows the turn first)
				else:
					if Net.rope.pulls_you() and Net.rope.pulled == 2:
						Input.action_press("jump")
						tree.create_timer(0.1).timeout.connect(func() -> void: Input.action_release("jump"))
					elif not Net.rope.pulls_you() and pal.global_position.distance_to(me.global_position) < 5.0 and me.is_on_floor():
						me.global_position = pal.global_position + Vector3(10.0, 0.5, 0.0)
						me.velocity = Vector3.ZERO)
		elif a == "--net-hunt":   # (joiner) goes up to the host's nearest enemy (its copy here) and shoots it
			var wait_left := [-1.0]   # (stands by the first one a moment: it notices them and attacks, so its effects are seen)
			var hunt := Timer.new()
			hunt.wait_time = 0.2
			hunt.autostart = true
			tree.root.add_child.call_deferred(hunt)
			hunt.timeout.connect(func() -> void:
				var me := Players.local()
				if me != null and Net.is_host():   # (host) an enemy-made effect now and then: friends must see it
					Fx.mirror += 1
					Fx.impact(me.global_position + Vector3.UP * 2.0, Color.RED, 0.5)
					Fx.mirror -= 1
				if me == null or not Net.online() or Net.is_host():
					return
				var best: Node3D = null
				for e: Variant in Net.foes.values():
					if e is Critter and is_instance_valid(e) and not (e as Critter).health.is_dead \
							and (best == null or (e as Node3D).global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
						best = e
				if best == null:
					return
				var to := best.global_position - me.global_position
				if Vector2(to.x, to.z).length() > 7.0:
					var side := Vector3(to.x, 0.0, to.z).normalized()
					me.global_position = best.global_position - side * 5.0 + Vector3.UP * 0.5
					me.velocity = Vector3.ZERO
					if wait_left[0] < -0.5:
						wait_left[0] = 2.0
				var d: Vector3 = best.global_position + Vector3.UP * 0.8 - me.head.global_position
				me.rotation.y = atan2(-d.x, -d.z)
				me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
				wait_left[0] -= 0.2
				if wait_left[0] <= 0.0 and wait_left[0] > -0.25:   # (once, as if hook-punched: the host's enemy must reel, and we see it)
					(best as Critter).stagger(1.0, me.global_position)
				if wait_left[0] <= 0.0:
					me.gun.try_fire())
		elif a == "--net-boss" or a.begins_with("--net-boss="):   # host (or whoever has --net-lead; --net-follow: not the host): opens the boss's door (BONK, or --net-boss=MODE) once the friend is seen; the other says yes. Then both shoot the boss.
			var boss_mode := int(a.get_slice("=", 1)) if a.contains("=") else Modes.BONK
			var boss_t := [0.0]
			var fightbot := Timer.new()
			fightbot.wait_time = 0.2
			fightbot.autostart = true
			tree.root.add_child.call_deferred(fightbot)
			fightbot.timeout.connect(func() -> void:
				boss_t[0] += 0.2
				var me := Players.local()
				var run := tree.get_first_node_in_group("run") as Run
				if me == null or run == null or not Net.online():
					return
				if not Net.fights.invite.is_empty() and boss_t[0] > 1.0:
					Net.fights.answer(true)
				if Net.down.down:   # down: nothing to do but wait (no healing: you'd be up)
					return
				for r: RemotePlayer in NetDown.friends_here():   # --net-medic: a friend down? go stand by them
					if args.has("--net-medic") and NetDown.is_down(r) and run.state == Run.State.FIGHT:
						me.global_position = r.global_position + Vector3(1.0, 0.3, 0.0)
						me.velocity = Vector3.ZERO
						return
				var die_at := -1.0   # --net-die=S: S seconds into the fight, this bot goes down (once)
				for x: String in args:
					if x.begins_with("--net-die="):
						die_at = float(x.get_slice("=", 1))
				if die_at >= 0.0 and run.state == Run.State.FIGHT and run.time >= die_at and Net.down.downs == 0 and Net.fights_lost == 0:
					me.invulnerable = false
					me.take_hit(9999.0, Vector3.FORWARD, "test")
					return
				# (only your party is asked through a boss door: the bots party up first, --net-party-up)
				if (args.has("--net-lead") or Net.is_host() and not args.has("--net-follow")) and Modes.is_hub(run.mode) and Net.fights.fight.is_empty() \
						and Net.party.in_party() and tree.get_nodes_in_group("remote_players").any(func(r: Node) -> bool: return (r as Node3D).visible):
					for d: Portal in tree.get_nodes_in_group("portals"):
						if d.target_mode == boss_mode:
							d.entered_door.emit(boss_mode)
							break
				me.health = me.max_health   # (bots stand still: they mustn't die before the win; hits still count)
				var b := run.boss
				if b == null or not is_instance_valid(b) or b.health.is_dead:
					return
				var to := b.global_position - me.global_position
				if Vector2(to.x, to.z).length() > 14.0:   # (both stand 10 m off it, on their own sides)
					var side := Vector3(to.x, 0.0, to.z).normalized().rotated(Vector3.UP, 0.6 if Net.is_host() else -0.6)
					var spot := b.global_position - side * 10.0
					me.global_position = Vector3(spot.x, maxf(minf(me.global_position.y, spot.y + 0.5), 1.0), spot.z)   # (on the ground below a flying boss)
					me.velocity = Vector3.ZERO
				var d: Vector3 = b.global_position + Vector3.UP * 1.2 - me.head.global_position
				me.rotation.y = atan2(-d.x, -d.z)
				me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
				me.gun.try_fire())
		elif a == "--net-npcs" and not args.has("--host"):   # (joiner) talks to the consultant, hits him, pops a leprechaun
			var step := [0]
			var npcs := Timer.new()
			npcs.wait_time = 0.5
			npcs.autostart = true
			tree.root.add_child.call_deferred(npcs)
			npcs.timeout.connect(func() -> void:
				var me := Players.local()
				var c := NetNpcs.consultant(tree)
				if me == null or c == null or not NetNpcs.copies():
					return
				step[0] += 1
				var s: int = step[0]
				if s == 2:   # in front of his desk
					me.global_position = c.global_position + c.global_basis.z * 3.0 + Vector3.UP * 0.3
					me.velocity = Vector3.ZERO
				elif s == 4:
					c.interact(me)
				elif s == 9 and Talk.is_open:
					Talk.stop(true)
				elif s >= 11 and s <= 16:
					c.hit("bullet", c.global_position + Vector3.UP * 1.2 + c.global_basis.z)
				elif s == 18:
					var p := NetNpcs.park(tree)
					if p != null:
						for l: Leprechaun in p.leps:
							if l.visible:
								l.take_hit(1.0, l.global_position)
								break)


## Join game: one click (the host's address is built in). The line under the buttons
## says how it goes; once in, VERTIGO loads.
func _join(address := "") -> void:
	_online_busy(true)
	if not Net.join(address):
		_online_busy(false)


## Host game: open yours for friends, straight into VERTIGO.
func _host() -> void:
	if Net.host():
		play(Modes.VERTIGO)


func _on_net_status(text: String) -> void:
	net_line.text = text
	if Net.state == Net.State.OFFLINE:
		_online_busy(false)


func _on_joined() -> void:
	play(Modes.VERTIGO)


## While Join is trying: nothing else to press but Quit (it gives up by itself).
func _online_busy(busy: bool) -> void:
	for b: Button in [play_button, join_button, host_button]:
		b.disabled = busy
	join_button.disabled = busy or Net.host_address == ""
	if not busy:
		play_button.grab_focus()


func _process(_delta: float) -> void:
	if keys_hint != null:   # in the words of whatever you last touched
		keys_hint.text = "in a fight:  Options pause  ·  Triangle / Y swap  ·  touchpad lab" if Pad.using_pad \
			else "in a fight:  Esc pause  ·  Tab codex  ·  F1 lab  ·  H shows every key"
	# The Lab, codex or settings may have grabbed the mouse; the menu always wants it free.
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	_lab_stats(true)
	# Quit, or the game took over: finish the background load cleanly, never cut it off.
	if ResourceLoader.load_threaded_get_status(GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_game_res = ResourceLoader.load_threaded_get(GAME)


func _lab_stats(on: bool) -> void:
	if Lab._stats_label != null:
		Lab._stats_label.visible = on and Lab.stats_wanted()


## Start this fight (a Lab play_mode id).
func play(mode: int) -> void:
	Progress.clear_trip()   # from the menu: a straight fight, not a door trip
	Lab.choose_mode(mode)
	if not dry_run:
		# Keep the preloaded scene alive so the swap reuses it (if it's still loading, the
		# swap's load waits for it behind the black screen).
		if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_LOADED:
			_game_res = ResourceLoader.load_threaded_get(GAME)
		Transition.go(GAME)


func _build() -> void:
	theme = UiStyle.theme()
	var bg := TextureRect.new()   # deep purple into night blue
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.06, 0.26))
	grad.set_color(1, Color(0.05, 0.08, 0.2))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0.0, 1.0)
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	center.add_child(box)

	box.add_child(UiStyle.title("EXPERILAB", 64))
	box.add_child(UiStyle.line("a lab for play: build things, try them, keep what feels good", 16, Color(1, 1, 1, 0.65)))
	box.add_child(_spacer(14))

	blurb = UiStyle.line("", 15, Color(1, 1, 1, 0.8))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(460, 44)

	play_button = _button("PLAY", func() -> void: play(Modes.VERTIGO))
	play_button.custom_minimum_size = Vector2(460, 58)
	play_button.add_theme_font_size_override("font_size", 24)
	_says(play_button, "VERTIGO: a tall city to roam, from the streets up into the sky. Its doors lead to every boss.")
	box.add_child(play_button)
	box.add_child(_spacer(10))

	box.add_child(UiStyle.line("ONLINE WITH FRIENDS", 13, Color(UiStyle.CYAN, 0.85)))
	var online := _row(box)
	join_button = _button("Join game", func() -> void: _join())
	_says(join_button, "join the host's game: one click, nothing to type." if Net.host_address != "" else "no host address in this build yet.")
	online.add_child(join_button)
	host_button = _button("Host game", _host)
	_says(host_button, "open your game for friends to join, and go to VERTIGO.")
	online.add_child(host_button)
	for b: Button in [join_button, host_button]:
		b.custom_minimum_size = Vector2(223, 38)
	join_button.disabled = Net.host_address == ""   # (greyed out until the build knows where the host is)
	net_line = UiStyle.line("", 15, UiStyle.GOLD)
	net_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	net_line.custom_minimum_size = Vector2(460, 0)
	box.add_child(net_line)
	box.add_child(_spacer(4))
	box.add_child(blurb)

	var row := _row(box)
	var settings := _button("Settings", _open_settings)
	settings.custom_minimum_size = Vector2(223, 38)
	_says(settings, "mouse, controller, screen and sound.")
	row.add_child(settings)
	var quit := _button("Quit", func() -> void: get_tree().quit())
	quit.custom_minimum_size = Vector2(223, 38)
	_says(quit, "close the game.")
	row.add_child(quit)
	box.add_child(_spacer(6))
	keys_hint = UiStyle.line("", 13, Color(1, 1, 1, 0.45))
	box.add_child(keys_hint)
	# Which build this is, for bug reports.
	var stamp := UiStyle.line(Telemetry.build_id(), 13, Color(1, 1, 1, 0.3))
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	stamp.offset_left = -420.0
	stamp.offset_top = -32.0
	stamp.offset_right = -16.0
	add_child(stamp)


func _open_settings() -> void:
	Pause.open_settings_from_menu()


## The line under the buttons says what this one does (focused or hovered; hover works on
## greyed-out ones too).
func _says(b: Button, text: String) -> void:
	var show := func() -> void: blurb.text = text
	b.focus_entered.connect(show)
	b.mouse_entered.connect(show)


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	return row


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 38)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
