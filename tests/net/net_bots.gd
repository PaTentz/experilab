extends RefCounted
## The players of the online test (tests/run_net.sh starts two real games on one PC): what each does, by the options after
## "--" on its command line. LaunchOptions starts them as the menu opens.
##   --net-report=12       says what it saw after 12 s ("NET ...", report() below) and quits 3 s later
##   --net-report-together=9   the same, counted from when both games are in: how long a game takes to start depends on what else the PC does
##   --net-walk            walks forward once in
##   --net-party-up        the host invites everyone to its party, they say yes
##   --net-party-leave=6   leaves the party 6 s after it formed
##   --net-duel            they shoot at each other, by turns (in a party: both, all the time)
##   --net-items           a bomb with a dash and a slam, then a heal, by turns
##   --net-rope            the host hooks the friend again and again, who breaks free once; each reports when its side is done
##   --net-npcs            the joiner talks to the consultant, hits him and pops a leprechaun
##   --net-boss=29         (with --net-party-up) the host goes in to that boss, dies once, tries again and beats him; the joiner goes in with them,
##                         only watches, and shoots at him all the time
## (--net-lag, --net-jitter, --net-loss, --net-seed, --net-port and --net-version are Net's: a bad connection, the same every run.)


static func run(tree: SceneTree) -> void:
	for a: String in OS.get_cmdline_user_args():
		var value := float(a.get_slice("=", 1))
		match a.get_slice("=", 0):
			"--net-report": _report(tree, value)
			"--net-report-together": _report_together(tree, value)
			"--net-walk": _walk(tree)
			"--net-party-up": _party_up(tree)
			"--net-party-leave": _party_leave(tree, value)
			"--net-duel": _duel(tree)
			"--net-items": _items(tree)
			"--net-rope": _rope(tree)
			"--net-npcs": _npcs(tree)
			"--net-boss": _boss(tree, int(value))


static var boss_seen := {"hits": 0, "hurt": 0.0, "phase": 0, "copy": false}   ## what the boss test's one who watches saw


static func _hosts() -> bool:
	return OS.get_cmdline_user_args().has("--host")


## How the session looks from this game, one line of key=value: run_net.sh reads the numbers off it, some by the one before.
static func report() -> String:
	var here := Net.remotes.values().filter(func(r: Variant) -> bool: return r != null and is_instance_valid(r))
	var seen := {}
	var drinks := 0
	for r: RemotePlayer in here:
		seen[r.shown_name] = snappedf(r.travelled, 0.1)
		drinks += r.drinks_seen
	var scene: Node = Net.get_tree().current_scene
	var me := Net.my_id()
	var says := {
		"state": Net.State.keys()[Net.state], "names": Net.names.values(), "seen": seen, "scene": scene.name if scene != null else "",
		"lag": Net.link.lag_ms, "loss": Net.link.loss, "sky": Skies.visit_seed if Skies.look != null else -1,
		"shown": Net.moves.shown, "taken": Net.hits_taken, "hit_numbers": Net.hit_numbers, "foe_taken": Net.foe_hits_taken,
		"fx": Net.foes.fx_shown, "copied": Net.foes.copied, "reeled": Net.staggered_by_players,
		"npc_said": Net.npcs.said, "npc_talks": Net.npcs.friend_talks, "npc_hits": Net.npcs.friend_hits,
		"invites": Net.fights.invites_seen, "pulled": Net.fights.pulled,
		"partners": Net.party.partners().size(), "party_invites": Net.party.invites_seen, "party_joins": Net.party.joins, "party_taken": Net.party.taken_in_party,
		"kills": Net.score.kills(me), "deaths": Net.score.deaths(me), "assists": Net.score.assists(me),
		"feed": Net.score.feed_lines, "kill_weapon": Net.score.last_weapon.replace(" ", "_"),
		"respawns": Net.death.respawns, "looked": Net.death.looked, "took_out": Net.death.took_out, "spot_gap": int(Net.death.spot_gap),
		"downs": Net.down.downs, "revives": Net.down.revives, "lost_all": Net.down.lost_together,
		"items_shown": Net.moves.items_shown, "drinks_seen": drinks, "abilities_shown": Net.moves.abilities_shown,
		"rope_hauls": Net.rope.hauls, "rope_cuts": Net.rope.cuts_seen, "rope_pulled": Net.rope.pulled, "rope_free": Net.rope.broke_free, "rope_flung": Net.rope.flung,
		"boss_told": Net.watch.frames_sent, "boss_tries": Net.watch._try, "boss_copy": boss_seen.copy, "boss_phase": boss_seen.phase, "boss_cuts": Net.watch.cuts_shown,
		"boss_deaths": Net.watch.deaths_shown, "boss_hits": boss_seen.hits, "boss_hurt": boss_seen.hurt,
		"message": _message(scene),   # (the last one: it has spaces in it)
	}
	return " ".join(says.keys().map(func(k: String) -> String: return "%s=%s" % [k, says[k]]))


# The message the player sees now: the menu's online line (it takes Net.last_message over), else Net's.
static func _message(scene: Node) -> String:
	if scene != null and scene.is_in_group("main_menu"):
		return (scene.get("net_line") as Label).text
	return Net.last_message


## Do this every so many seconds, whatever scene is on.
static func _every(tree: SceneTree, seconds: float, what: Callable) -> void:
	var t := Timer.new()
	t.wait_time = seconds
	t.autostart = true
	t.timeout.connect(what)
	tree.root.add_child.call_deferred(t)


static func _report(tree: SceneTree, after: float) -> void:
	tree.create_timer(after).timeout.connect(func() -> void:
		print("NET " + report())
		tree.create_timer(3.0).timeout.connect(tree.quit))   # (still here while the other game reports)


static func _report_together(tree: SceneTree, after: float) -> void:
	while Net.names.size() < 2:
		await tree.process_frame
	_report(tree, after)


static func _walk(tree: SceneTree) -> void:
	Net.joined.connect(func() -> void: tree.create_timer(2.0).timeout.connect(func() -> void: Input.action_press("move_forward")))
	if _hosts():
		tree.create_timer(3.0).timeout.connect(func() -> void: Input.action_press("move_forward"))


static func _party_up(tree: SceneTree) -> void:
	var invited := {}
	_every(tree, 0.3, func() -> void:
		if not Net.online():
			return
		if Net.ask.shown_key().begins_with("party"):
			Net.ask.answer(true)
		if Net.is_host():
			for id: int in Net.names:
				if id != Net.my_id() and not invited.has(id) and not Net.party.partner(id):
					invited[id] = true
					Net.party.invite(id))


static func _party_leave(tree: SceneTree, after: float) -> void:
	var since := [-1.0]
	_every(tree, 0.25, func() -> void:
		if since[0] < 0.0 and Net.party.in_party():
			since[0] = 0.0
		elif since[0] >= 0.0:
			since[0] += 0.25
			if since[0] >= after and Net.party.in_party():
				Net.party.leave())


# The joiner backs off, then they shoot the rifle at each other by turns: the joiner until 3 hits landed, then the host until the joiner goes
# down (health for 14 hits, whatever the rifle does). At the same time wouldn't do: a hit kicks your view up, so whoever is shot at misses.
# In the party test both shoot all the time and nobody should go down: it only looks at whose hits land.
static func _duel(tree: SceneTree) -> void:
	var in_party := OS.get_cmdline_user_args().has("--net-party-up")
	if not _hosts():
		Net.joined.connect(func() -> void: tree.create_timer(1.5).timeout.connect(func() -> void:
			Input.action_press("move_back")
			tree.create_timer(1.0).timeout.connect(func() -> void: Input.action_release("move_back"))))
	_every(tree, 0.2, func() -> void:
		var me := Players.local()
		if me != null and not me.has_meta(&"duel_tough"):
			me.set_meta(&"duel_tough", true)
			var rifle := Weapons.slot_of(&"rifle")
			me.arsenal.set_weapon(rifle)   # (you start with the sword)
			me.max_health = (200.0 if in_party else 14.0) * me.arsenal.stats_of(rifle).damage
			me.health = me.max_health
		var them: Array = tree.get_nodes_in_group("remote_players").filter(func(r: Node) -> bool: return (r as Node3D).visible)
		if me == null or them.is_empty() or Input.is_action_pressed("move_back"):
			return
		if in_party and Net.party.joins == 0:   # (a party test: no shots until the party is formed)
			return
		if not in_party and (Net.hits_taken < 3 if Net.is_host() else Net.hit_numbers >= 3):   # (the other's turn)
			return
		if Net.death.dead:   # (dead: wait to come back)
			return
		var d: Vector3 = (them[0] as Node3D).global_position + Vector3.UP * 1.0 - me.head.global_position
		me.rotation.y = atan2(-d.x, -d.z)
		me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		me.gun.try_fire())


# Once a friend is seen: a bomb (up and away), then a heal, and again.
static func _items(tree: SceneTree) -> void:
	var turn := [0]
	_every(tree, 1.5, func() -> void:
		var me := Players.local()
		if me == null or me.items == null or tree.get_nodes_in_group("remote_players").is_empty():
			return
		turn[0] += 1
		if turn[0] % 2 == 1:
			me.head.rotation.x = 0.9
			var bd := Weapons.def(Weapons.slot_of(&"bomb_launcher"))   # (a bomb of yours: the host sees it fly and blow)
			Shot.fire_yours(bd.action(&"fire").shot, me, bd, me.camera.global_position, -me.camera.global_basis.z)
			me.dash.start(Vector3.ZERO, Vector3.ZERO)   # (and a dash: the host hears it)
			me.global_position += Vector3.UP * 4.0   # (and from up there, a slam: the host sees it land)
			me.velocity = Vector3.ZERO
			me.slam.start()
		else:
			me.souls_rules = true   # (the heal flask is a Souls-rules item)
			me.health = me.max_health * 0.5
			me.items.get_item(&"heal").use(true))


# Host: hooks the friend again and again (the 3rd time and on, dashes = flings them). Joiner: stands 10 m off the host;
# breaks free (jumps) the 2nd time it's pulled.
static func _rope(tree: SceneTree) -> void:
	var punched_on := [-1]   # (the pull a hook punch was thrown on: one a pull, and none once one has landed: two would take them out)
	var done := [false]   # (each game reports as soon as its side is all done, and quits; --net-report is only the cap)
	if _hosts():   # (the hook punch, checked every frame: the friend comes in from 10 m between two of the bot's 0.2 s looks)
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
				tree.create_timer(0.03).timeout.connect(func() -> void: me.fist.punch()))
	_every(tree, 0.2, func() -> void:
		var me := Players.local()
		var them: Array = tree.get_nodes_in_group("remote_players").filter(func(r: Node) -> bool: return (r as Node3D).visible)
		var rope := Net.rope
		if not done[0] and (rope.pulled >= 3 and rope.broke_free >= 1 and rope.flung >= 1 and Net.staggered_by_players >= 1   # (joiner: pulled, punched, broke free, flung)
				or Net.is_host() and rope.hauls >= 3 and rope.cuts_seen >= 1 and them.is_empty()):   # (host: once the joiner is done and gone)
			done[0] = true
			print("NET " + report())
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


static func _npcs(tree: SceneTree) -> void:
	if _hosts():
		return
	var step := [0]
	_every(tree, 0.5, func() -> void:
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


# Host: through a door of the city to that boss with the party, 6 s of a fight, half his health gone (his next phase), dead, once more, and he's
# beaten. Joiner: says yes, aims at him and shoots, and keeps what it saw (boss_seen). Each reports and quits when its side is done
# (--net-report is only the cap: how fast two games load depends on what else the PC does).
static func _boss(tree: SceneTree, mode: int) -> void:
	var step := [0, 0.0]   # (the step, and for how long)
	var done := [false]
	_every(tree, 0.1, func() -> void:
		if not done[0] and (Net.watch.deaths_shown > 0 if not _hosts() else step[0] >= 6 and Net.names.size() < 2):   # (the host: once the joiner is done and gone)
			done[0] = true
			print("NET " + report())
			tree.create_timer(1.0).timeout.connect(tree.quit)
		var me := Players.local()
		if me == null or not Net.party.in_party():
			return
		if not _hosts():
			_watch_boss(me)
			return
		var a := Run.current.fight if Run.current != null and is_instance_valid(Run.current.fight) else null
		var he := a.main_fighter() if a != null else null
		step[1] += 0.1
		var next := false
		match step[0]:
			0:   # (the door)
				next = step[1] > 2.0
				if next:
					(tree.get_first_node_in_group("portals") as Node).emit_signal(&"entered_door", mode)
			1:   # (in there, the fight is on)
				me.invulnerable = true
				next = he != null and Run.current.state == Run.State.FIGHT and Net.remotes.size() > 0
			2:
				next = step[1] > 6.0
				if next:
					he.health.take_damage(he.health.max_health * 0.4, he.global_position)
			3:
				next = step[1] > 3.0
				if next:
					me.invulnerable = false
					me.take_hit(99999.0, Vector3.FORWARD, "test")
			4:
				next = step[1] > 2.0
				if next:
					a.retry()
			5:
				me.invulnerable = true
				next = step[1] > 5.0
				if next:
					for i in 4:   # (each of his phases stops it once)
						if not he.health.is_dead:
							he.health.stops_at = Callable()
							he.health.take_damage(99999.0, he.global_position)
		if next:
			step[0] += 1
			step[1] = 0.0)


static func _watch_boss(me: Player) -> void:
	if Net.ask.shown_key() == "fight":
		Net.ask.answer(true)
	if Run.current == null or not is_instance_valid(Run.current.fight) or Run.current.fight.main_fighter() == null:
		return
	var he := Run.current.fight.main_fighter()
	boss_seen.copy = he is WatchedFighter
	boss_seen.phase = maxi(boss_seen.phase, he.phase)
	boss_seen.hurt = maxf(boss_seen.hurt, me.max_health - me.health)
	if not me.has_meta(&"boss_bot"):
		me.set_meta(&"boss_bot", true)
		me.arsenal.set_weapon(Weapons.slot_of(&"rifle"))
		me.hit_confirmed.connect(func(_r: HitResult) -> void: boss_seen.hits += 1)
	var d := he.global_position + Vector3.UP * 1.2 - me.head.global_position
	me.rotation.y = atan2(-d.x, -d.z)
	me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	me.gun.try_fire()
