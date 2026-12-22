class_name NetNpcs
extends Node
## Online: the NPCs are the host's, like the enemies. The host's game runs the consultant and
## the leprechaun park (what they do, what they say, what they remember: the host's save);
## friends see copies that do and say the same. What a friend does to them goes to the host:
##   the consultant   your hits and scares, and your talks with him (you talk on your PC with
##                    his mind as the host has it; at the end it goes back to the host's)
##   the park         the leprechauns come after friends too, grab their legs and catch them
##                    (the green-out and the bench are on that friend's screen; the count and
##                    the splatters are the park's, the same for everyone); your hits pop them,
##                    your talks and answers (no / maybe) count
## Net owns the wire; this is the NPC part of it (Net.npcs).

const RATE := 10.0   ## NPC updates a second (host)

var _next := 0
var _have_park := -1            ## friend: which park state we have (the host's version)
var park_version := 0           ## host: goes up when the count or the splatters change
var consultant_talker := 0      ## host: the friend talking to the consultant now (0 = none)
var lep_talkers := {}           ## host: leprechaun index -> the friend talking to it
var said := 0                   ## (tests) NPC lines shown here that the host's game said
var friend_talks := 0            ## (tests, host) friends' talks with NPCs that came back
var friend_hits := 0             ## (tests, host) friends' hits on NPCs taken here


static func consultant(tree: SceneTree) -> Consultant:
	for n: Node in tree.get_nodes_in_group("npcs"):
		if n is Consultant and n.is_inside_tree():
			return n
	return null


static func park(tree: SceneTree) -> LeprechaunPark:
	return tree.get_first_node_in_group("leprechaun_park") as LeprechaunPark


## Friend: you're seeing the host's NPCs (not running your own).
static func copies() -> bool:
	return Net.state == Net.State.JOINED


# ---------------------------------------------------------------- sending

func _send(to: int, kind: String, args: Array) -> void:
	if Net.online():
		Net.link.send(to, [Net.Msg.NPC, GameFlow.mode, kind, args])


## Friend -> host.
func to_host(kind: String, args: Array = []) -> void:
	if copies():
		_send(NetLink.HOST, kind, args)


## Host -> friends (but `except`, who did it and showed it already).
func to_friends(kind: String, args: Array = [], except := 0) -> void:
	if Net.is_host() and Net.names.size() >= 2:
		_send(-except if except > 0 else NetLink.ALL, kind, args)


## Host -> one friend.
func to_friend(peer: int, kind: String, args: Array = []) -> void:
	if Net.is_host() and Net.names.has(peer):
		_send(peer, kind, args)


# ---------------------------------------------------------------- each frame (Net._process)

func tick() -> void:
	if Net.is_host():
		if Net.names.size() < 2:
			return
		var now := Time.get_ticks_msec()
		if now < _next:
			return
		_next = now + int(1000.0 / RATE)
		var c := consultant(get_tree())
		var p := park(get_tree())
		if c == null and p == null:
			return
		Net.link.send(NetLink.ALL, [Net.Msg.NPCS, GameFlow.mode, NetTracks.now(),
			c.net_state() if c != null else null, p.net_state() if p != null else null], false)
	elif copies():
		var p := park(get_tree())
		if p == null:
			return
		for i in p.leps.size():
			var f := Net.tracks.sample("l%d" % i, &"host")
			if not f.is_empty():
				p.net_place(i, f)


## Friend: the host's NPCs now.
func take_state(from: int, m: Array) -> void:
	if from != NetLink.HOST or not copies() or m.size() < 5 or not m[1] is int or int(m[1]) != GameFlow.mode or not (m[2] is float):
		return
	var c := consultant(get_tree())
	if c != null and m[3] is Array:
		c.net_apply(m[3])
	var p := park(get_tree())
	if p == null or not m[4] is Array or (m[4] as Array).size() < 3:
		return
	var ps: Array = m[4]
	if int(ps[0]) != _have_park:
		_have_park = int(ps[0])
		to_host("p_sync")
	p.heat = float(ps[1])
	var all: PackedFloat32Array = ps[2] if ps[2] is PackedFloat32Array else PackedFloat32Array()
	@warning_ignore("integer_division")
	var n := mini(all.size() / LeprechaunPark.NET_FLOATS, p.leps.size())
	for i in n:
		var o := i * LeprechaunPark.NET_FLOATS
		var pos := Vector3(all[o], all[o + 1], all[o + 2])
		if not pos.is_finite():
			continue
		var frame: Array = [float(m[2]), pos, all[o + 3], 0.0]
		for k in range(4, LeprechaunPark.NET_FLOATS):
			frame.append(all[o + k])
		Net.tracks.file("l%d" % i, &"host", frame)


## Host: a friend's game says this park's state changed (or a fresh friend asks).
func push_park(to := NetLink.ALL) -> void:
	var p := park(get_tree())
	if p == null or not Net.is_host() or Net.names.size() < 2:
		return
	_send(to, "p_state", [park_version, p.caught_count, p.splatters.splats])


func park_changed() -> void:
	if Net.is_host():
		park_version += 1
		push_park()


# ---------------------------------------------------------------- messages

func take(from: int, m: Array) -> void:
	if m.size() < 4 or not m[1] is int or int(m[1]) != GameFlow.mode or not m[2] is String or not m[3] is Array:
		return
	var kind: String = m[2]
	var a: Array = m[3]
	var c := consultant(get_tree())
	var p := park(get_tree())
	if Net.is_host():
		if not Net.names.has(from):
			return
		_from_friend(from, kind, a, c, p)
	elif from == NetLink.HOST:
		_from_host(kind, a, c, p)


func _from_friend(from: int, kind: String, a: Array, c: Consultant, p: LeprechaunPark) -> void:
	match kind:
		"c_hit":
			if c != null and a.size() >= 2 and a[0] is String and a[1] is Vector3:
				c.hit(a[0], a[1], from)
				friend_hits += 1
		"c_threat":
			if c != null:
				c.net_threat()
		"c_talk":
			if c == null:
				return
			if c.talking:
				to_friend(from, "c_busy")
				return
			consultant_talker = from
			to_friend(from, "c_go", c.net_talk_starts())
		"c_done":
			if c != null and consultant_talker == from and a.size() >= 1 and a[0] is Dictionary:
				consultant_talker = 0
				c.net_talk_ended(a[0])
				friend_talks += 1
		"p_sync":
			push_park(from)
		"p_pop":
			if p != null and a.size() >= 1 and a[0] is int and int(a[0]) >= 0 and int(a[0]) < p.leps.size():
				p.leps[int(a[0])].pop(from)
				friend_hits += 1
		"p_talk":
			if p == null or a.size() < 1 or not a[0] is int or int(a[0]) < 0 or int(a[0]) >= p.leps.size():
				return
			var i := int(a[0])
			var lep := p.leps[i]
			if lep.talking or lep.state in ["popped", "grab"]:
				to_friend(from, "p_busy", [i])
				return
			lep_talkers[i] = from
			to_friend(from, "p_go", [i] + p.net_talk_starts(lep))
		"p_done":
			if p == null or a.size() < 3 or not a[0] is int or not a[1] is Dictionary or not a[2] is String:
				return
			var i := int(a[0])
			if int(lep_talkers.get(i, 0)) != from or i < 0 or i >= p.leps.size():
				return
			lep_talkers.erase(i)
			p.net_talk_ended(p.leps[i], a[1], a[2])


func _from_host(kind: String, a: Array, c: Consultant, p: LeprechaunPark) -> void:
	match kind:
		"c_say":
			if c != null and a.size() >= 2 and a[0] is String:
				said += 1
				c.show_line(a[0], float(a[1]))
		"c_react":
			if c != null and a.size() >= 2 and a[0] is String and a[1] is Vector3:
				c.react(a[0], a[1])
		"c_go":
			if c != null and a.size() >= 2 and a[0] is Dictionary:
				c.net_talk(a[0], String(a[1]))
		"c_busy":
			pass   # (someone's talking to him: nothing happens, like walking up to a busy booth)
		"p_state":
			if p != null and a.size() >= 3 and a[2] is Array:
				_have_park = int(a[0])
				p.net_take_state(int(a[1]), a[2])
		"p_line":
			if p != null and a.size() >= 3 and a[0] is int and a[1] is String and int(a[0]) >= 0 and int(a[0]) < p.leps.size():
				said += 1
				p.leps[int(a[0])].show_line(a[1], float(a[2]))
		"p_heart":
			if p != null and a.size() >= 1 and a[0] is int and int(a[0]) >= 0 and int(a[0]) < p.leps.size():
				p.leps[int(a[0])].heart()
		"p_popfx":
			if p != null and a.size() >= 1 and a[0] is int and int(a[0]) >= 0 and int(a[0]) < p.leps.size():
				p.leps[int(a[0])].pop_fx()
		"p_go":
			if p != null and a.size() >= 3 and a[0] is int and a[1] is Dictionary and int(a[0]) >= 0 and int(a[0]) < p.leps.size():
				p.net_talk(p.leps[int(a[0])], a[1], int(a[2]))
		"p_held":
			if p != null and a.size() >= 1:
				p.net_held(int(a[0]))
		"p_caught":
			if p != null and a.size() >= 3 and a[1] is Vector3:
				p.net_caught(int(a[0]), a[1], float(a[2]))


## Host: a friend left: whatever they were in the middle of ends.
func friend_left(peer: int) -> void:
	var c := consultant(get_tree())
	if consultant_talker == peer:
		consultant_talker = 0
		if c != null:
			c.talking = false
	for i: int in lep_talkers.keys():
		if int(lep_talkers[i]) == peer:
			lep_talkers.erase(i)
			var p := park(get_tree())
			if p != null and i < p.leps.size():
				p.leps[i].talking = false


## Host: a friend jumped or dashed (their move event): a leprechaun on their legs flies off.
func friend_moved(peer: int, kind: String) -> void:
	var p := park(get_tree())
	if p != null and kind in ["jump", "double_jump", "dash"]:
		p.kick_friend(peer, kind == "dash")


func reset() -> void:
	_have_park = -1
	consultant_talker = 0
	lep_talkers.clear()
