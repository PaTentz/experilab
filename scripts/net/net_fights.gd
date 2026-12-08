class_name NetFights
extends Node
## Online boss fights (Net.fights). Whoever opens a boss door goes in at once and their game
## runs that fight (the leader). Everyone else in the same hub gets asked, with a timer:
## "NAME is going in to fight BONK. Join?" Y yes / N no (no answer = no). The ones who say
## yes are pulled in through the same door; the others stay. The leader's 3-2-1 waits until
## everyone has answered or the time is up; nobody joins after that.
## The host keeps the list of fights (who leads, who's in) and passes the messages on.
## Each fight is a place of its own (Net.place): two fights of the same boss don't mix.
## Only bosses that are built to be shared get the invite (SHARED); the rest are fought alone.

const PLACE_BASE := 1000           ## a fight's place number is this + its own number
const INVITE_TIME := 10.0          ## seconds to answer a door invite
const SHARED := ["BONK"]           ## bosses that can be fought together (the others: alone, for now)

var fight := {}                    ## the fight you're in or going to: {id, mode, leader, roster, closed, hub, door, entered}
var invite := {}                   ## the invite on your screen: {id, until, mode, door, hub, leader}
var _reg := {}                     ## host: fight id -> {mode, leader, door, hub, roster, invited, answered, until, closed}
var _next_id := 1
var _ui: CanvasLayer
var _panel: PanelContainer
var _text: Label
var _time: Label
var invites_seen := 0              ## (tests) invites shown here
var pulled := 0                    ## (tests) times you were pulled into a friend's fight


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


# ---------------------------------------------------------------- where you are

## In a fight right now (its arena is loaded).
func in_fight() -> bool:
	return not fight.is_empty() and int(fight.get("id", 0)) > 0 and Lab.scene_mode == int(fight.mode)


## Your place for the others: a fight's own number, else your mode.
func place() -> int:
	return PLACE_BASE + int(fight.id) if in_fight() else Lab.scene_mode


func leader() -> int:
	return int(fight.get("leader", NetLink.HOST))


## You're in a fight someone else runs: your boss is a copy of theirs.
func follower() -> bool:
	return in_fight() and leader() != Net.my_id()


## The leader's countdown waits while the invite is open.
func waiting() -> bool:
	return Net.online() and not fight.is_empty() and leader() == Net.my_id() and not bool(fight.get("closed", true))


static func shared(mode: int) -> bool:
	return Modes.boss_of(mode) in SHARED


# ---------------------------------------------------------------- opening a door (Run._on_door)

## You walked through a hub's boss door: your game runs that fight. Friends in this hub get asked.
func open(mode: int, door: String, hub: int) -> void:
	fight = {id = 0, mode = mode, leader = Net.my_id(), roster = [Net.my_id()], closed = not shared(mode), hub = hub, door = door, entered = false}
	_to_host(["open", mode, door, hub, shared(mode)])


# ---------------------------------------------------------------- messages (Net.Msg.FIGHT)

func _to_host(m: Array) -> void:
	if Net.is_host():
		_take(Net.my_id(), m)
	elif Net.online():
		Net.link.send(NetLink.HOST, [Net.Msg.FIGHT, m])


## Host -> someone (the host itself included).
func _tell(peer: int, m: Array) -> void:
	if peer == Net.my_id():
		_take(NetLink.HOST, m)
	elif Net.names.has(peer):
		Net.link.send(peer, [Net.Msg.FIGHT, m])


func take(from: int, m: Array) -> void:
	_take(from, m)


func _take(from: int, m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	var a := m.slice(1)
	if Net.is_host():
		_host_take(from, m[0], a)
	if from == NetLink.HOST:
		_from_host(m[0], a)


func _host_take(from: int, kind: String, a: Array) -> void:
	match kind:
		"open":
			if a.size() < 4 or not a[0] is int or not a[1] is String or not a[2] is int:
				return
			_close_fights_of(from)
			var id := _next_id
			_next_id = _next_id % 60000 + 1
			var invited: Array = []
			if bool(a[3]):
				for peer: int in Net.names:
					if peer != from and Net.place_of(peer) == int(a[2]):
						invited.append(peer)
			var f := {mode = int(a[0]), leader = from, door = String(a[1]), hub = int(a[2]), roster = [from],
				invited = invited, answered = {}, until = Time.get_ticks_msec() + int(INVITE_TIME * 1000.0), closed = invited.is_empty()}
			_reg[id] = f
			_tell(from, ["opened", id, f.roster, f.closed])
			for peer: int in invited:
				_tell(peer, ["invite", id, String(Net.names.get(from, "Someone")), f.mode, f.door, f.hub, INVITE_TIME, from])
		"answer":
			if a.size() < 2 or not a[0] is int:
				return
			var f: Dictionary = _reg.get(int(a[0]), {})
			if f.is_empty() or f.closed or not (f.invited as Array).has(from) or (f.answered as Dictionary).has(from):
				return
			f.answered[from] = bool(a[1])
			if bool(a[1]):
				(f.roster as Array).append(from)
				_tell(from, ["pull", int(a[0]), f.mode, f.door, f.hub, f.leader, f.roster])
			if (f.answered as Dictionary).size() >= (f.invited as Array).size():
				_close(int(a[0]))
		"leave":
			if a.size() >= 1 and a[0] is int:
				_left(int(a[0]), from)


## Host: someone is out of a fight (went back, or left the game). The leader gone = it's over.
func _left(id: int, peer: int) -> void:
	var f: Dictionary = _reg.get(id, {})
	if f.is_empty():
		return
	(f.roster as Array).erase(peer)
	if peer == int(f.leader) or (f.roster as Array).is_empty():
		for p: int in f.roster:
			_tell(p, ["end", id])
		for p: int in f.invited:
			if not (f.answered as Dictionary).has(p):
				_tell(p, ["gone", id])
		_reg.erase(id)


func _close_fights_of(peer: int) -> void:
	for id: int in _reg.keys():
		if (_reg[id].roster as Array).has(peer):
			_left(id, peer)


func _close(id: int) -> void:
	var f: Dictionary = _reg.get(id, {})
	if f.is_empty() or f.closed:
		return
	f.closed = true
	for p: int in f.roster:
		_tell(p, ["closed", id, f.roster])
	for p: int in f.invited:
		if not (f.answered as Dictionary).has(p):
			_tell(p, ["gone", id])


func _from_host(kind: String, a: Array) -> void:
	match kind:
		"opened":
			if a.size() >= 3 and not fight.is_empty() and int(fight.id) == 0:
				fight.id = int(a[0])
				fight.roster = a[1]
				fight.closed = bool(a[2])
		"invite":
			if a.size() >= 7 and a[1] is String and int(a[2]) >= 0 and fight.is_empty():
				invite = {id = int(a[0]), name = a[1], mode = int(a[2]), door = String(a[3]), hub = int(a[4]),
					until = Time.get_ticks_msec() + int(float(a[5]) * 1000.0), leader = int(a[6])}
				invites_seen += 1
				_show_invite()
		"gone":
			if not invite.is_empty() and a.size() >= 1 and int(invite.id) == int(a[0]):
				_hide_invite()
		"pull":
			if a.size() >= 6:
				_pulled(int(a[0]), int(a[1]), String(a[2]), int(a[3]), int(a[4]), a[5])
		"closed":
			if a.size() >= 2 and not fight.is_empty() and int(fight.id) == int(a[0]):
				fight.closed = true
				fight.roster = a[1]
		"end":
			if a.size() >= 1 and not fight.is_empty() and int(fight.id) == int(a[0]):
				_fight_over()


# ---------------------------------------------------------------- the invite

## Your answer (Y / N, or the time ran out: no).
func answer(yes: bool) -> void:
	if invite.is_empty():
		return
	var id := int(invite.id)
	_hide_invite()
	_to_host(["answer", id, yes])


func _pulled(id: int, mode: int, door: String, hub: int, lead: int, roster: Array) -> void:
	_hide_invite()
	if Lab.scene_mode != hub:
		_to_host(["leave", id])   # (moved on meanwhile)
		return
	fight = {id = id, mode = mode, leader = lead, roster = roster, closed = false, hub = hub, door = door, entered = false}
	pulled += 1
	Progress.trip_mode = mode   # in through the same door: out of it again afterwards
	Progress.trip_from = hub
	Progress.return_to = door
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("_go_mode"):
		run.call("_go_mode", mode)


## The leader left (or their game closed): the fight is over for everyone in it.
func _fight_over() -> void:
	var was := fight
	fight = {}
	if was.is_empty() or Lab.scene_mode != int(was.mode):
		return
	Net.last_message = "The fight ended: %s left it." % String(Net.names.get(int(was.leader), "the leader"))
	var run := get_tree().get_first_node_in_group("run")
	if run != null and run.has_method("back_to_hub"):
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if is_instance_valid(run) and run.is_inside_tree():
				run.call("back_to_hub"))


# ---------------------------------------------------------------- each frame

func tick() -> void:
	if Net.is_host():
		var now := Time.get_ticks_msec()
		for id: int in _reg.keys():
			if not _reg[id].closed and now >= int(_reg[id].until):
				_close(id)
	if not fight.is_empty():
		if Lab.scene_mode == int(fight.mode):
			fight.entered = true
		elif bool(fight.entered) or Lab.scene_mode != int(fight.hub):   # out of it (back door, died, menu)
			if int(fight.id) > 0:
				_to_host(["leave", int(fight.id)])
			fight = {}
	if not invite.is_empty():
		var left := (int(invite.until) - Time.get_ticks_msec()) / 1000.0
		if left <= 0.0 or Lab.scene_mode != int(invite.hub):
			answer(false)
		else:
			_time.text = "%d" % ceili(left)


## Host: a player's game closed: out of any fight (if they led one, it's over).
func peer_left(peer: int) -> void:
	_close_fights_of(peer)


func reset() -> void:
	fight = {}
	_reg.clear()
	_hide_invite()


# ---------------------------------------------------------------- the invite on screen

func _input(event: InputEvent) -> void:
	if invite.is_empty() or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var k := (event as InputEventKey).physical_keycode
	if k == KEY_Y:
		answer(true)
		get_viewport().set_input_as_handled()
	elif k == KEY_N:
		answer(false)
		get_viewport().set_input_as_handled()


func _show_invite() -> void:
	var boss := Modes.boss_of(int(invite.mode))
	_text.text = "%s is going in to fight %s.  Join?" % [invite.name, boss if boss != "" else Modes.key_of(int(invite.mode)).to_upper()]
	_panel.visible = true


func _hide_invite() -> void:
	invite = {}
	if _panel != null:
		_panel.visible = false


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 80
	add_child(_ui)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.position = Vector2(-260, 70)
	_panel.custom_minimum_size = Vector2(520, 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.09, 0.88)
	box.border_color = Color(0.4, 0.95, 1.0, 0.8)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", box)
	_ui.add_child(_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	_panel.add_child(rows)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 22)
	rows.add_child(_text)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 28)
	rows.add_child(keys)
	for t: Array in [["Y  yes", Color(0.55, 1.0, 0.6)], ["N  no", Color(1.0, 0.6, 0.6)]]:
		var l := Label.new()
		l.text = t[0]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", t[1])
		keys.add_child(l)
	_time = Label.new()
	_time.add_theme_font_size_override("font_size", 20)
	_time.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	keys.add_child(_time)
	_panel.visible = false
