class_name NetParty
extends Node
## Parties online (Net.party). Everyone outside your party is someone you can fight (PvP is
## always on: Net.friendly_fire); a party is a team: no friendly fire inside it (the host's Lab
## switch Net.friendly_fire_party can turn it on), boss doors ask only your party (NetFights),
## your partners wear a marker over their heads (seen through walls) and their name and health
## sit in a box on the left of your screen.
## Inviting: Esc > PLAYERS, right-click someone > Invite to party. They get "NAME invites you to
## their party. Join?" (Net.ask: Y / N). Yes = they're in your party (leaving the one they were
## in). Leaving: right-click yourself or a partner > Leave party. A party of one is no party.
## The host keeps the parties and sends everyone the list (with each player's ping) whenever it
## changes, and once a second; nobody else decides who's in what.
## Also here: a player's name shows small under your crosshair while you aim at them (names
## never float over heads).

const INVITE_TIME := 15.0                ## seconds to answer a party invite
const MARK_COLOUR := Color(0.45, 1.0, 0.7)   ## your partners' marker, name and boxes
const ROSTER_EVERY := 1.0                ## seconds between the host's lists (pings change)

var party_of := {}          ## peer -> party number (none: not in it). Everyone's copy of the host's list
var ping_of := {}           ## peer -> round trip to the host in ms (the host's list)
var _next_party := 1        ## host
var _pending := {}          ## host: "inviter>invited" -> until (ms): invites waiting for an answer
var _roster_at := 0.0       ## host: when the list last went out
var _sent_roster := []      ## host: the last list sent
var invites_seen := 0       ## (tests) invites asked here
var joins := 0              ## (tests) times you joined a party
var told := ""              ## the last party news shown here (tests)
var taken_in_party := -1    ## (tests) hits from players taken here by the time your party ended
var _was_in := false        ## in a party last time we looked (joins and leaves are counted once)

var _ui: CanvasLayer
var _boxes: VBoxContainer   ## your partners: name and health
var _aim_name: Label        ## who's under your crosshair
var _news: Label            ## "Pal joined your party" and such
var _news_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


# ---------------------------------------------------------------- who's with whom

## Are these two in the same party (or the same player)?
func same(a: int, b: int) -> bool:
	if a == b:
		return true
	var pa := int(party_of.get(a, 0))
	return pa != 0 and pa == int(party_of.get(b, 0))


## Is this player your partner?
func partner(peer: int) -> bool:
	return peer != Net.my_id() and same(Net.my_id(), peer)


func in_party() -> bool:
	return int(party_of.get(Net.my_id(), 0)) != 0


## Your partners (their ids), in the order they joined the session.
func partners() -> Array[int]:
	var out: Array[int] = []
	for id: int in Net.names:
		if partner(id):
			out.append(id)
	return out


## May your hits hurt this player? (Net.friendly_fire_here() decides first: PvP and boss fights.)
## Partners only when the host's party switch is on.
func can_hit(peer: int) -> bool:
	return not partner(peer) or Net.rules_party_fire()


# ---------------------------------------------------------------- asking

## Invite a player into your party (they're asked; the host checks it).
func invite(peer: int) -> void:
	if peer != Net.my_id() and Net.names.has(peer) and not partner(peer):
		_to_host(["invite", peer])


func leave() -> void:
	if in_party():
		_to_host(["leave"])


# ---------------------------------------------------------------- messages (Net.Msg.PARTY)

func _to_host(m: Array) -> void:
	if Net.is_host():
		_take(Net.my_id(), m)
	elif Net.online():
		Net.link.send(NetLink.HOST, [Net.Msg.PARTY, m])


## Host -> someone (the host itself included).
func _tell(peer: int, m: Array) -> void:
	if peer == Net.my_id():
		_take(NetLink.HOST, m)
	elif Net.names.has(peer):
		Net.link.send(peer, [Net.Msg.PARTY, m])


func take(from: int, m: Array) -> void:
	_take(from, m)


func _take(from: int, m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	var a := m.slice(1)
	if Net.is_host() and Net.names.has(from):
		_host_take(from, m[0], a)
	if from == NetLink.HOST:
		_from_host(m[0], a)


func _host_take(from: int, kind: String, a: Array) -> void:
	match kind:
		"invite":
			if a.size() < 1 or not a[0] is int:
				return
			var to := int(a[0])
			if to == from or not Net.names.has(to) or same(from, to):
				return
			_pending["%d>%d" % [from, to]] = Time.get_ticks_msec() + int(INVITE_TIME * 1000.0)
			_tell(to, ["asked", from, String(Net.names.get(from, "Someone"))])
			_tell(from, ["news", "Invited %s. Waiting for an answer." % String(Net.names[to])])
		"answer":
			if a.size() < 2 or not a[0] is int or not a[1] is bool:
				return
			var by := int(a[0])
			var key := "%d>%d" % [by, from]
			if not _pending.has(key) or Time.get_ticks_msec() > int(_pending[key]) or not Net.names.has(by):
				_pending.erase(key)
				return
			_pending.erase(key)
			if not bool(a[1]):
				_tell(by, ["news", "%s said no." % String(Net.names[from])])
				return
			var p := int(party_of.get(by, 0))
			if p == 0:
				p = _next_party
				_next_party += 1
				party_of[by] = p
			_out_of_party(from)
			party_of[from] = p
			for id: int in Net.names:
				if int(party_of.get(id, 0)) == p:
					_tell(id, ["news", "You joined %s's party." % String(Net.names[by]) if id == from \
						else "%s joined your party." % String(Net.names[from])])
			_send_roster(true)
		"leave":
			if int(party_of.get(from, 0)) != 0:
				var p := int(party_of[from])
				_out_of_party(from)
				_tell(from, ["news", "You left the party."])
				for id: int in Net.names:
					if int(party_of.get(id, 0)) == p:
						_tell(id, ["news", "%s left your party." % String(Net.names[from])])
				_send_roster(true)


## Host: take someone out of their party; a party left with one player is gone.
func _out_of_party(peer: int) -> void:
	var p := int(party_of.get(peer, 0))
	party_of.erase(peer)
	if p == 0:
		return
	var left: Array = party_of.keys().filter(func(id: int) -> bool: return int(party_of[id]) == p)
	if left.size() <= 1:
		for id: int in left:
			party_of.erase(id)


func _from_host(kind: String, a: Array) -> void:
	match kind:
		"asked":
			if a.size() >= 2 and a[0] is int and a[1] is String:
				var by := int(a[0])
				invites_seen += 1
				Net.ask.ask("party%d" % by, "%s invites you to their party.  Join?" % a[1], INVITE_TIME,
					func(yes: bool) -> void: _to_host(["answer", by, yes]))
		"roster":
			if a.size() >= 2 and a[0] is Dictionary and a[1] is Dictionary:
				party_of = {}
				for k: Variant in a[0]:
					if k is int and a[0][k] is int:
						party_of[k] = a[0][k]
				ping_of = a[1]
				_note_change()
		"news":
			if a.size() >= 1 and a[0] is String:
				say(a[0])


## You joined or left a party (counted once, wherever the list changed).
func _note_change() -> void:
	var now := in_party()
	if now and not _was_in:
		joins += 1
	elif _was_in and not now:
		taken_in_party = Net.hits_taken
	_was_in = now


## Host: everyone gets the parties and pings (when they changed, or `now`).
func _send_roster(now := false) -> void:
	if not Net.is_host():
		return
	for id: int in party_of.keys():
		if not Net.names.has(id):
			_out_of_party(id)
	var pings := {}
	for id: int in Net.names:
		pings[id] = 0 if id == Net.my_id() else Net.link.round_trip_ms(id)
	var roster := [party_of.duplicate(), pings]
	var t := Time.get_ticks_msec() / 1000.0
	var changed: bool = _sent_roster.is_empty() or roster[0] != _sent_roster[0]
	if not now and not changed and t - _roster_at < ROSTER_EVERY:
		return
	_roster_at = t
	_sent_roster = roster
	_from_host("roster", roster)   # (the host reads its own list the same way)
	for id: int in Net.names:
		if id != Net.my_id():
			Net.link.send(id, [Net.Msg.PARTY, ["roster", roster[0], pings]])


## Host: a player's game closed: out of their party, their invites gone.
func peer_left(peer: int) -> void:
	if int(party_of.get(peer, 0)) != 0:
		var p := int(party_of[peer])
		var who := String(Net.names.get(peer, "Someone"))
		_out_of_party(peer)
		for id: int in Net.names:
			if id != peer and int(party_of.get(id, 0)) == p:
				_tell(id, ["news", "%s left your party." % who])
	for key: String in _pending.keys():
		if key.begins_with("%d>" % peer) or key.ends_with(">%d" % peer):
			_pending.erase(key)
	_send_roster(true)


func reset() -> void:
	party_of = {}
	ping_of = {}
	_was_in = false
	_pending.clear()
	_sent_roster = []
	told = ""
	if _boxes != null:
		for c: Node in _boxes.get_children():
			c.queue_free()
		_aim_name.visible = false
		_news.visible = false


## Each frame (Net).
func tick(delta: float) -> void:
	if Net.is_host():
		var now := Time.get_ticks_msec()
		for key: String in _pending.keys():
			if now > int(_pending[key]):
				_pending.erase(key)
		if now / 1000.0 - _roster_at >= ROSTER_EVERY:
			_send_roster(true)
	_news_left -= delta
	if _news.visible and _news_left <= 0.0:
		_news.visible = false
	_show_partners()
	_show_aim_name()


## A line of party news on your screen for a few seconds.
func say(text: String) -> void:
	told = text
	_news.text = text
	_news.visible = true
	_news_left = 4.0


# ---------------------------------------------------------------- on screen

## Your partners' boxes: name and health (their updates carry it).
func _show_partners() -> void:
	var ids := partners() if Net.online() else ([] as Array[int])
	while _boxes.get_child_count() < ids.size():
		_boxes.add_child(_make_box())
	for i in _boxes.get_child_count():
		var box := _boxes.get_child(i) as Control
		box.visible = i < ids.size()
		if not box.visible:
			continue
		var id := ids[i]
		var r: RemotePlayer = Net.remotes.get(id)
		var here := r != null and is_instance_valid(r) and r.visible
		var hp := r.health_share if here else -1.0
		(box.get_node("Name") as Label).text = String(Net.names.get(id, "?")) + ("" if here else "   (elsewhere)")
		var bar := box.get_node("Bar") as ProgressBar
		bar.value = maxf(hp, 0.0) * 100.0
		bar.modulate.a = 1.0 if here else 0.35


func _make_box() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var n := Label.new()
	n.name = "Name"
	n.add_theme_font_size_override("font_size", 15)
	n.add_theme_color_override("font_color", MARK_COLOUR)
	n.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.9))
	n.add_theme_constant_override("outline_size", 6)
	box.add_child(n)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(170, 8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = MARK_COLOUR
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	return box


## The name of whoever is under your crosshair (in sight, not behind a wall).
func _show_aim_name() -> void:
	_aim_name.visible = false
	if not Net.online() or Net.remotes.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var me := Players.local()
	if cam == null or me == null or not me.is_inside_tree():
		return
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var best := -1
	var best_d := INF
	for id: int in Net.remotes:
		var r: RemotePlayer = Net.remotes[id]
		if r == null or not is_instance_valid(r) or not r.visible or r.is_down():
			continue
		var to := r.global_position + Vector3.UP * 1.1 - from
		var d := to.length()
		if d < 0.5 or d > 150.0 or d >= best_d:
			continue
		# (inside their body's width as seen from here: ~0.55 m either side, at least 1 degree)
		if fwd.angle_to(to) > maxf(atan(0.55 / d), deg_to_rad(1.0)):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + to, 1)   # the world only
		q.exclude = [me.get_rid()]
		if not me.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		best = id
		best_d = d
	if best < 0:
		return
	_aim_name.text = String(Net.names.get(best, ""))
	_aim_name.add_theme_color_override("font_color", MARK_COLOUR if partner(best) else Color(1, 1, 1, 0.9))
	_aim_name.visible = true


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 4   # (under menus and the HUD's popups)
	add_child(_ui)
	_boxes = VBoxContainer.new()
	_boxes.position = Vector2(18, 150)
	_boxes.add_theme_constant_override("separation", 10)
	_boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_boxes)
	_aim_name = Label.new()
	_aim_name.set_anchors_preset(Control.PRESET_CENTER)
	_aim_name.size = Vector2(400, 24)
	_aim_name.position = Vector2(-200, 30)   # (anchored at the centre: just under the crosshair)
	_aim_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim_name.add_theme_font_size_override("font_size", 15)
	_aim_name.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.9))
	_aim_name.add_theme_constant_override("outline_size", 6)
	_aim_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_name.visible = false
	_ui.add_child(_aim_name)
	_news = Label.new()
	_news.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_news.size = Vector2(700, 30)
	_news.position = Vector2(-350, 190)
	_news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_news.add_theme_font_size_override("font_size", 20)
	_news.add_theme_color_override("font_color", MARK_COLOUR)
	_news.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.9))
	_news.add_theme_constant_override("outline_size", 8)
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.visible = false
	_ui.add_child(_news)
