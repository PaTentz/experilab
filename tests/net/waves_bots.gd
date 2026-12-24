extends RefCounted
## The players of the endless mode's online test (tests/run_net.sh, "waves" and "waves_late"): two real games, fighting the same waves.
## LaunchOptions starts them with net_bots.gd (whose --net-party-up makes them a party first).
##   --net-waves=1       the host goes through VERTIGO's door at this wave, the friend comes along; each keeps hitting the enemies the OTHER
##                       game runs. At wave 1: the friend goes down in wave 2 and gets up with wave 3, both go down, the friend asks for another
##                       try, and leaves in the middle of it: the host goes on alone. Later: they fight for half a minute, whoever comes, and
##                       leave the enemies be at the end: what's alive then has to be the same too
##   --net-waves-opens   this one goes through the door, not the host
##   --net-waves-with=2  whoever opens it waits for this many friends in their party
##   --net-waves-back=9  this one starts the mode again by itself (Backspace) after so many seconds, and comes back into the same fight
##   --net-waves-turns   once a second one of the enemies this game runs turns to a friend, whatever it's doing
##   --net-waves-pics=C:/some/folder   (in a window) looks at an enemy the other game runs, hits none, and keeps a picture of it every 2 s
## Each prints a "NET ..." line at the end: what came, what died and what's alive, by its number in the fight (without what hatched: the last
## egg may be on its way), has to be the same in both. So do the numbers under "parts": each enemy gets a part that knows one (Knows), made up by
## the game that runs it first and said once. A game that comes in later only has it if it was told how the parts are ("kept": how many of them
## were there already as this one came back; "unknown": those it never heard; "changed": those that were told another one later).

const SAYS := "alive=%s names=%d came=%s died=%s moves=%d shots=%d hurt_by_theirs=%d hurt_by_mine=%d back=%d hits_told=%d hits_taken=%d given=%d taken=%d died_there=%d frames=%d waves=%d downs=%d up_again=%s lost=%d tries=%d young=%d alone_waves=%d kinds=%d gap=%.2f apart=%.2f rides=%d feet=%.2f put=%.2f behind=%.2f parts=%s kept=%d unknown=%d changed=%d share=%s best=%s message=%s"   ## what each game prints at the end
const MODE := "endless"
const HITS_EVERY := 0.2       ## seconds between a bot's hits
const HIT := 0.34             ## the share of its health each takes
const LIVES := 2.5            ## an enemy is left alone this long, so it does something, seconds
const LATE_TIME := 30.0       ## the late waves are fought this long, seconds...
const STILL_YOURS := 6.0      ## what an enemy threw at you before it turned to a friend (or the burn it gave you) may hurt you this much later, seconds
const HEARD_BY_NOW := 2.5     ## the number of an enemy should be known this long after it came in here, seconds
const LEAVES_THEM := 4.0      ## ...and the enemies are left alone for the last of them

static var saw := {"came": {}, "died": {}, "moves": 0, "shots": 0, "hurt_by_theirs": 0, "hurt_by_mine": 0, "waves": 0, "up_again": false,
	"lost": 0, "tries": 0, "gap": 0.0, "young": 0, "alone_waves": 0, "kinds": {}, "apart": 0.0, "numbers": {}, "found": [], "unknown": {}, "changed": {}, "back": 0,
	"feet": [], "put": [], "behind": 0.0, "stood": 0.0, "shares": {}}   # (back: your health as you came back into the same try, by yourself)


## A part of an enemy, inside its body, that knows a number.
class Knows extends Node:
	var number := randi_range(1, 999999)
	var known := false   # (this game said it, or heard it)
	var changed := false
	var since := Fx.now()

	func tells() -> Array:
		known = true
		return [number]

	func shows(what: Array) -> void:
		if known and number != what[0]:
			changed = true
		known = true
		number = what[0]


static func run(tree: SceneTree) -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--net-waves="):
			tree.node_added.connect(func(n: Node) -> void:
				if n is Fighter and n.has_node(^"Body"):
					n.ready.connect(func() -> void:
						var it := Knows.new()
						it.name = "Knows"
						n.get_node(^"Body").add_child(it), CONNECT_ONE_SHOT))
			_fight(tree, int(a.get_slice("=", 1)))


static func _hosts() -> bool:
	return OS.get_cmdline_user_args().has("--host")


static func _said(option: String, otherwise := "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.get_slice("=", 0) == option:
			return a.get_slice("=", 1)
	return otherwise


# This one goes through the door.
static func _opens() -> bool:
	return OS.get_cmdline_user_args().has("--net-waves-opens") or (_hosts() and _said("--net-waves-back") == "")


static func _report() -> void:
	var w := Net.waves
	var ids := func(d: Dictionary) -> String:
		var k := d.keys()
		k.sort()
		return ",".join(k.map(func(id: int) -> String: return str(id)))
	var alive := {}
	for e: NetWaves.Foe in w._foes.values():
		if e.there and is_instance_valid(e.f) and e.mother == 0:
			alive[e.id] = true
	var numbers: Array = saw.numbers.keys().map(func(id: int) -> String: return "%d:%d" % [id, saw.numbers[id]])
	var a := Run.current.fight if Run.current != null and is_instance_valid(Run.current.fight) else null
	var r := a.record() if a != null else {}
	for k: String in ["feet", "put"]:
		saw[k].sort()
	var most := func(all: Array) -> float: return all[int(all.size() * 0.75)] if not all.is_empty() else -1.0   # (three in four are nearer: not when an enemy knocks them off it, or they get back on)
	print("NET " + SAYS % [ids.call(alive),
		Net.names.size(), ids.call(saw.came), ids.call(saw.died), saw.moves, saw.shots, saw.hurt_by_theirs, saw.hurt_by_mine, saw.back, w.hits_told, w.hits_taken, w.given, w.taken,
		w.died_there, w.frames_read, saw.waves, Net.down.downs, saw.up_again, saw.lost, saw.tries, saw.young, saw.alone_waves, saw.kinds.size(), saw.gap, saw.apart, saw.feet.size(), most.call(saw.feet), most.call(saw.put), saw.behind, ",".join(numbers), saw.found.filter(func(id: int) -> bool: return saw.numbers.has(id)).size(), saw.unknown.size(), saw.changed.size(), ",".join(saw.shares.values()),
		str(r.get("best_wave", 0)) + "/" + str(r.get("best_wave_together", 0)), Net.last_message])


static func _fight(tree: SceneTree, from_wave: int) -> void:
	var step := [0, 0.0, 0.0, 0.0]   # (the step, for how long, till the next hit, since one last turned to a friend)
	var arena := [0]
	var done := [false]
	tree.node_added.connect(func(n: Node) -> void:
		if n is Shot:
			(func() -> void:
				if is_instance_valid(n) and (n as Shot).only_shown:
					saw.shots += 1).call_deferred())
	var t := Timer.new()
	t.wait_time = 0.1
	t.autostart = true
	tree.root.add_child.call_deferred(t)
	t.timeout.connect(func() -> void:
		var me := Players.local()
		if me == null or done[0] or not Net.party.in_party() and step[0] == 0:
			return
		step[1] += 0.1
		if Net.ask.shown_key() == "fight":
			Net.ask.answer(true)
		var a := Run.current.fight as EndlessArena if Run.current != null and is_instance_valid(Run.current.fight) else null
		if a == null:
			if mini(Net.party.partners().size(), Net.remotes.size()) < int(_said("--net-waves-with", "1")):   # (all in VERTIGO, and in the party)
				step[1] = 0.0
			if _opens() and step[0] == 0 and step[1] > 2.0:
				step[0] = 1
				(tree.get_first_node_in_group("portals") as Node).emit_signal(&"entered_door", Modes.id_for_key(MODE))
			return
		if a.get_instance_id() != arena[0]:
			arena[0] = a.get_instance_id()
			saw.tries += 1
			a.rules.start_at = from_wave
			a.rules.parts_move = from_wave > 1   # (each of you rides a lift there: _ride)
			_watch(me)
		_share(a)
		if saw.back < 0 and saw.tries == 2 and a.number > 0:
			saw.back = roundi(me.health)
			saw.numbers.clear()
			saw.found = Net.waves._foes.keys()
		_look(me, a)
		var next := false
		if from_wave > 1:   # ---- the late waves: only fight
			_ride(me, a)
			if _said("--net-waves-pics") != "":
				_picture(tree, me, a)
			elif a.number > 0 and step[1] < LATE_TIME - LEAVES_THEM:
				var back := float(_said("--net-waves-back", "0"))
				if back > 0.0 and step[1] > back and saw.tries == 1:
					if saw.back == 0:   # (hurt first: the game has to have seen it)
						me.health = 41.0
						saw.back = -1
					else:
						GameFlow.restart()
					return
				step[2] -= 0.1
				if step[2] <= 0.0:
					step[2] = HITS_EVERY
					_hit_one(me, a)
				step[3] += 0.1
				if step[3] >= 1.0 and OS.get_cmdline_user_args().has("--net-waves-turns"):
					step[3] = 0.0
					var mine: Array = Net.waves._mine()
					var up: Array = Net.waves._friends_up()
					if not mine.is_empty() and not up.is_empty():
						Net.waves._give(mine.pick_random(), up.pick_random().peer_id)
			elif a.number == 0 and saw.tries == 1:
				step[1] = 0.0
			if step[1] > LATE_TIME - LEAVES_THEM:
				a.rules.most_alive = 0   # (nobody comes any more)
			if step[1] > LATE_TIME:
				done[0] = true
				_report()
				tree.create_timer(4.0).timeout.connect(tree.quit)
			return
		if not a.lost and not Net.down.down:
			step[2] -= 0.1
			if step[2] <= 0.0:
				step[2] = HITS_EVERY
				_hit_one(me, a)
		if step[0] < 1:   # (the friend, just in)
			step[0] = 1
		match step[0]:
			1:   # (the friend goes down in the second wave, as enemies of theirs are there)
				next = a.number >= 2 and (_hosts() or _mine(a) > 0)
				if next and not _hosts():
					me.take_hit(99999.0, Vector3.FORWARD, "test")
			2:   # (up again with the third)
				next = a.number >= 3 and step[1] > 1.0
				if next:
					saw.up_again = not Net.down.down and me.health >= me.max_health - 0.1 and not me.crawling
			3:   # (both down: the friend first)
				next = step[1] > (4.0 if _hosts() else 2.5)
				if next:
					me.take_hit(99999.0, Vector3.FORWARD, "test")
			4:
				next = a.lost and a.can_retry()
				if next:
					saw.lost += 1
					saw.waves = a.number
			5:   # (the friend asks for another try)
				if not _hosts() and a.lost and step[1] > 0.5:
					a.retry()
					step[1] = 0.0
				next = not a.lost and a.number >= 1
			6:   # (they leave in the middle of it)
				next = not _hosts() and _mine(a) > 0 or _hosts() and Net.names.size() < 2
				if next and not _hosts():
					done[0] = true
					_report()
					tree.create_timer(0.3).timeout.connect(tree.quit)
			7:   # (the host goes on)
				next = a.number >= 2
				if next:
					saw.alone_waves = a.number
					done[0] = true
					_report()
					tree.create_timer(0.5).timeout.connect(tree.quit)
		if next:
			step[0] += 1
			step[1] = 0.0)


static func _watch(me: Player) -> void:
	if me.has_meta(&"waves_bot"):
		return
	me.set_meta(&"waves_bot", true)
	me.hurt.connect(func(_a: Variant) -> void:
		var by := me.last_hurt_by as Fighter if is_instance_valid(me.last_hurt_by) else null
		if by != null:
			saw["hurt_by_theirs" if by.strings != null and Fx.now() - float(by.get_meta(&"ran_here", -100.0)) > STILL_YOURS else "hurt_by_mine"] += 1)


# What there is in the fight, and whether the copies are where their game says.
# (Whoever keeps the waves) How many of you each wave is for, and what all its enemies cost, next to the points of one for you alone: "2:1.9".
static func _share(a: EndlessArena) -> void:
	var wave := "%d.%d" % [saw.tries, a.number]
	if a._to_come.is_empty() or a.step != EndlessArena.Step.CHANGES or saw.shares.has(wave):
		return
	var cost := 0.0
	for e in a._to_come:
		cost += e.price / maxi(e.how_many, 1)
	saw.shares[wave] = "%d:%.1f" % [Net.waves.players(), cost / a.rules.points(a.number)]


static func _look(me: Player, a: EndlessArena) -> void:
	if saw.back >= 0 and me.health > 0.0 and me.health < me.max_health and not Net.down.down:
		me.health = me.max_health
	saw.waves = maxi(saw.waves, a.number)
	for e: NetWaves.Foe in Net.waves._foes.values():
		if not e.there or not is_instance_valid(e.f):
			continue
		var f := e.f
		if not f.has_meta(&"seen"):
			f.set_meta(&"seen", Fx.now())
			f.set_meta(&"id", e.id)
			saw.kinds[f.scene_file_path] = true
			if e.mother != 0:
				saw.young += 1
			elif saw.tries == 1 or OS.get_cmdline_user_args().has("--net-waves-opens") or _said("--net-waves-back") != "":   # (the first try: the friend leaves in the second)
				saw.came[e.id] = true
				f.died.connect(func() -> void: saw.died[f.get_meta(&"id")] = true)
			f.move_started.connect(func(_id: StringName) -> void:
				if f.strings != null:
					saw.moves += 1)
		var it := f.get_node_or_null(^"Body/Knows") as Knows
		if it != null and it.changed:
			saw.changed[e.id] = true
		if it != null and e.mother == 0 and not saw.numbers.has(e.id):
			if it.known:
				saw.numbers[e.id] = it.number
			elif Fx.now() - it.since > HEARD_BY_NOW:
				saw.unknown[e.id] = true
		if f.strings == null:
			f.set_meta(&"ran_here", Fx.now())
		else:
			var frame := Net.waves.how_is(e.id)
			if not frame.is_empty():
				var off: float = f.global_position.distance_to(frame[NetWatch.AT])
				saw.gap = maxf(saw.gap, minf(off, f.get_meta(&"off", 0.0)))   # (still so at the next look: the Knock jumps from wall to wall)
				f.set_meta(&"off", off)


# Each of you on a lift of their own: the others have to see them on it, not in it or over it, and the lifts have to be in the same place for all.
static func _ride(me: Player, a: EndlessArena) -> void:
	var l := a.layouts
	saw.stood = saw.stood + 0.1 if l.is_ready() else 0.0
	if saw.stood < 0.3:
		return
	var lifts := l._movers.filter(func(b: LayoutBlock) -> bool: return b.moves.offset.y > 20.0)
	var roster: Array = Net.fights.fight.get("roster", [])
	var mine: LayoutBlock = lifts[maxi(roster.find(Net.my_id()), 0) % lifts.size()]
	var top := mine.global_position
	if not Net.down.down and (absf(me.global_position.x - top.x) > 2.5 or absf(me.global_position.z - top.z) > 2.5 or absf(me.global_position.y - top.y) > 1.5):
		me.global_position = top + Vector3.UP * 0.1
		me.velocity = Vector3.ZERO
		me.reset_physics_interpolation()
	if saw.stood < 4.0:
		return
	if l._run_there >= 0.0:
		saw.behind = maxf(saw.behind, absf(l._run_there - l.run))
	for id: int in Net.remotes:
		var r := Net.remotes[id] as RemotePlayer
		if not is_instance_valid(r) or roster.find(id) < 0:
			continue
		var its: Vector3 = (lifts[roster.find(id) % lifts.size()] as LayoutBlock).get_global_transform_interpolated().origin
		if absf(r.global_position.x - its.x) < 3.0 and absf(r.global_position.z - its.z) < 3.0 and absf(r.global_position.y - its.y) < 2.5:
			saw.feet.append(absf(r.global_position.y - its.y))
			var put: Array = Net.waves._on_it.get(id, [Vector3.ZERO, 0.0])
			saw.put.append((put[0] as Vector3).length() * float(put[1]))


static func _mine(a: EndlessArena) -> int:
	return a.all_fighters().filter(func(f: Fighter) -> bool: return f.strings == null and not f.health.is_dead).size()


static var _pic := [0.0, 0]

# Your eye on the nearest of the other game's enemies that does something; a picture of it now and then.
static func _picture(tree: SceneTree, me: Player, a: EndlessArena) -> void:
	_pic[0] += 0.1
	var theirs := a.all_fighters().filter(func(f: Fighter) -> bool: return f.strings != null and not f.health.is_dead)
	if theirs.is_empty():
		return
	theirs.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.global_position.distance_to(me.global_position) < y.global_position.distance_to(me.global_position))
	var f: Fighter = theirs[0]
	var d := f.body.chest() - me.head.global_position
	me.rotation.y = atan2(-d.x, -d.z)
	me.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	if _pic[0] > 2.0:
		_pic = [0.0, _pic[1] + 1]
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png("%s/%s_%02d.png" % [_said("--net-waves-pics"), "host" if _hosts() else "friend", _pic[1]])


# One of the other game's enemies, if there are any; else one of this game's.
static func _hit_one(me: Player, a: EndlessArena) -> void:
	var there := a.all_fighters().filter(func(f: Fighter) -> bool: return not f.health.is_dead and Fx.now() - float(f.get_meta(&"seen", Fx.now())) > LIVES)
	var theirs := there.filter(func(f: Fighter) -> bool: return f.strings != null)
	var from: Array = theirs if not theirs.is_empty() else there
	if from.is_empty():
		return
	var f: Fighter = from[0]
	var h := HitInfo.make(f.health.max_health * HIT, (f.global_position - me.global_position).normalized(), "test", 0, PackedStringArray(["bullet"]))
	h.at = f.body.chest()
	h.by = me
	f.receive_hit(h)
