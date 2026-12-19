class_name LaunchOptions
extends RefCounted
## What the command line asks of a game as its main menu opens (after `--`): skip into a mode,
## or host / join and run an online test bot (tests/run_net.sh). The menu calls run() only when
## the game was started with arguments; none of this is the menu itself.

## Launch option for checking a build: `EXPERILAB.exe -- --autoplay=6` skips the menu into
## that mode (once per launch) and prints a status line a few seconds in. Add --goto=NAME
## (a fight's door) in a hub to start in front of that door.
## Online, for testing two games on one PC: `-- --host` hosts, `-- --join=127.0.0.1` joins
## that address; `--net-report=12` prints who each game saw after 12 s (quits 3 s later);
## `--net-walk` walks forward once in; `--net-npcs` (joiner) talks to the consultant, hits him, pops a leprechaun. `--net-items` fires a bomb (with a dash and a slam) and drinks a heal, by turns. `--net-rope`: the host hooks the joiner again and again (pulls, a break-free, then flings); each game reports as soon as its side is done (the joiner first, the host once it's gone), --net-report is then only the cap. `--net-seed=N`: the fake connection (--net-lag/jitter/loss) draws its luck the same way every run.
static var _autoplayed := false

static func run(menu: Node) -> void:
	if not _autoplayed:
		_net_launch(menu)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay=") and not _autoplayed:
			_autoplayed = true
			var m := int(a.get_slice("=", 1))
			menu.play.call_deferred(m)
			var tree := menu.get_tree()   # the menu is gone by then: hold the tree, not self
			for g: String in OS.get_cmdline_user_args():
				if g.begins_with("--goto="):   # with a hub: start in front of that boss's door
					tree.create_timer(1.0).timeout.connect(func() -> void:
						Lab.get_node("ConsoleCommands").cmd_goto(g.get_slice("=", 1)))
			tree.create_timer(4.0).timeout.connect(func() -> void:
				var run := tree.get_first_node_in_group("run") as Run
				print("autoplay: mode %s arena %s enemies %d doors %d boss %s" % [run.mode if run else "?", run.arena if run else "?",
					tree.get_nodes_in_group("enemies").size(), tree.get_nodes_in_group("portals").size(),
					run.boss_label() if run else "?"])
				var p := Players.local()   # (an exe starts from the MAIN preset: these two say whether it did)
				if p != null:
					print("autoplay: run speed %.1f, jump height %.1f" % [p.run_speed, p.jump_height]))


static func _net_launch(menu: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var tree := menu.get_tree()
	for a: String in args:
		if a == "--host":
			_autoplayed = true
			(func() -> void:
				menu._host()
				if Net.is_host():
					print("NET LISTENING")).call_deferred()   # (tests/run_net.sh starts the joiner on this line)
		elif a.begins_with("--join="):
			_autoplayed = true
			menu._join.call_deferred(a.get_slice("=", 1))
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
			var punched_on := [-1]   # (the pull a hook punch was thrown on: one a pull, and none once one has landed: two would take them out)
			var done := [false]   # (each game reports as soon as its side is all done, and quits; --net-report is only the cap)
			var ropebot := Timer.new()
			ropebot.wait_time = 0.2
			ropebot.autostart = true
			tree.root.add_child.call_deferred(ropebot)
			if args.has("--host"):   # (the hook punch, checked every frame: the friend comes in from 10 m between two of the bot's 0.2 s looks)
				tree.physics_frame.connect(func() -> void:
					var me := Players.local()
					if me == null or not Net.is_host() or Net.hit_numbers > 0 or punched_on[0] == Net.rope.hauls:   # (its number coming back = it landed)
						return
					var them: Array = tree.get_nodes_in_group("remote_players").filter(func(n: Node) -> bool: return (n as Node3D).visible)
					if them.is_empty():
						return
					var pal := them[0] as RemotePlayer
					if me.grapple.hook_punch_ready(pal) and pal.global_position.distance_to(me.global_position) < 2.4:   # (punch them as they come in, a hook punch; a miss: again on a later pull)
						var f: Vector3 = pal.global_position + Vector3.UP * 1.0 - me.head.global_position
						me.rotation.y = atan2(-f.x, -f.z)
						me.head.rotation.x = atan2(f.y, Vector2(f.x, f.z).length())
						punched_on[0] = Net.rope.hauls
						tree.create_timer(0.03).timeout.connect(func() -> void: me.melee.punch()))
			ropebot.timeout.connect(func() -> void:
				var me := Players.local()
				var them: Array = tree.get_nodes_in_group("remote_players").filter(func(r: Node) -> bool: return (r as Node3D).visible)
				var rope := Net.rope
				if not done[0] and (rope.pulled >= 3 and rope.broke_free >= 1 and rope.flung >= 1 and Net.staggered_by_players >= 1   # (joiner: pulled, punched, broke free, flung)
						or Net.is_host() and rope.hauls >= 3 and rope.cuts_seen >= 1 and them.is_empty()):   # (host: once the joiner is done and gone)
					done[0] = true
					print("NET " + Net.report())
					tree.create_timer(3.0).timeout.connect(tree.quit)
				if me == null or them.is_empty():
					return
				var pal := them[0] as RemotePlayer
				var g := me.grapple
				if Net.is_host():
					if g.hauling() and Net.rope.hauls >= 3:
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

