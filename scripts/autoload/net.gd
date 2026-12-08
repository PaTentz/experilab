extends Node
## Online play with friends. One person hosts (always the same one: their game is the
## host); friends press Join and type nothing, the host's address is built into the game.
## Built the way SPLICE is: our own messages over plain ENet (NetLink), the host's game runs
## the shared world, each game moves its own player and tells the host where it is about
## 30 times a second; the host passes that on to everyone. Friends are drawn as a
## RemotePlayer a little behind real time, smoothed by the sender's clock (NetTracks).
## Now: walking around together. You only see someone who is in the same place as you (a
## friend who goes through a boss door vanishes until they come back).
## Offline play never touches any of this.

signal status_changed(text: String)   ## for the menu's line: "Connecting...", why it failed
signal joined                          ## connected and let in: load the level

const PORT := 24680            ## the UDP port the host listens on (playit.gg forwards to it)
const MAX_FRIENDS := 7         ## besides the host
const JOIN_TIMEOUT := 8.0      ## seconds Join waits for the host before giving up

## Where Join connects: the host's playit.gg address, e.g. "something.ply.gg:12345"
## ("" = Join is greyed out). Not a Lab knob on purpose: a saved Lab value would beat the
## address in a new build.
var host_address := ""

@export var send_rate := 30.0    ## how many times a second your position goes out. More = smoother for the others, more traffic
@export var smoothing := 0.1     ## seconds the others are drawn behind real time, to smooth a bumpy connection. More = smoother but later
@export_group("Fake bad connection (testing)")
@export_range(0, 1000, 10) var fake_lag_ms := 0      ## pretend every message from the others takes this many extra milliseconds to arrive (0 = off)
@export_range(0, 300, 5) var fake_jitter_ms := 0     ## and arrives up to this much earlier or later at random (a bumpy line)
@export_range(0.0, 0.5, 0.01) var fake_loss := 0.0   ## pretend this share of position updates gets lost on the way (0.15 = 15%)

## Every message is [Msg, ...]. Joiner -> host unless marked.
enum Msg {
	HELLO,    # [version, name]
	WELCOME,  # host -> joiner: [names]: you're in
	REFUSE,   # host -> joiner: [why]: not let in
	NAMES,    # host -> everyone: [names]: who's here now
	STATE,    # [bytes] (unreliable); host -> everyone else: [bytes, whose]
}

enum State { OFFLINE, HOSTING, JOINING, JOINED }
var state := State.OFFLINE
var last_message := ""     ## why the last session ended or failed (the menu shows it)
var names := {}            ## peer id -> name, everyone in the session (you too)
var remotes := {}          ## peer id -> RemotePlayer in the current scene
var version_override := "" ## tests: pretend to be another version
var link: NetLink
var tracks := NetTracks.new()
var _next_send := 0
var _refused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps talking while you're paused
	link = NetLink.new()
	link.name = "Link"
	add_child(link)
	link.connect_timeout = JOIN_TIMEOUT
	link.peer_joined.connect(func(_id: int) -> void: pass)   # (the joiner says hello first: version and name)
	link.peer_left.connect(_on_peer_left)
	link.connected.connect(_on_connected)
	link.disconnected.connect(_on_disconnected)
	link.received.connect(_on_received)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--net-version="):
			version_override = a.get_slice("=", 1)
		elif a.begins_with("--net-lag="):
			fake_lag_ms = int(a.get_slice("=", 1))
		elif a.begins_with("--net-jitter="):
			fake_jitter_ms = int(a.get_slice("=", 1))
		elif a.begins_with("--net-loss="):
			fake_loss = float(a.get_slice("=", 1))


## In a session (hosting, or joined and let in).
func online() -> bool:
	return state == State.HOSTING or state == State.JOINED


func is_host() -> bool:
	return state == State.HOSTING


## Only the same build plays together (the commit it was made from).
func version() -> String:
	return version_override if version_override != "" else Telemetry.commit()


## Your name for the others: your Windows user name (nothing to type).
static func my_name() -> String:
	var n := OS.get_environment("USERNAME").strip_edges()
	if n == "":
		n = OS.get_environment("USER").strip_edges()
	return clean_name(n)


static func clean_name(n: String) -> String:
	n = n.strip_edges().replace("\n", " ").left(16)
	return n if n != "" else "Player"


## "host:port" -> [host, port] (no port = PORT). [] if there's no host.
static func parse_address(text: String) -> Array:
	var t := text.strip_edges()
	if t == "":
		return []
	if t.begins_with("["):   # IPv6 with a port: [::1]:24680
		var close := t.find("]")
		if close > 0:
			var rest := t.substr(close + 1)
			return [t.substr(1, close - 1), int(rest.substr(1)) if rest.begins_with(":") and rest.substr(1).is_valid_int() else PORT]
	if t.count(":") > 1:   # bare IPv6 (::1): no port in it
		return [t, PORT]
	var i := t.rfind(":")
	if i > 0 and t.substr(i + 1).is_valid_int():
		return [t.left(i), int(t.substr(i + 1))]
	return [t, PORT]


# ---------------------------------------------------------------- start / stop

## Open your game for friends. False (and says why) if it can't.
func host() -> bool:
	leave()
	_apply_fake()
	if link.host(PORT, MAX_FRIENDS) != OK:
		_say("Can't host: port %d is already in use (is the game open twice?)." % PORT)
		return false
	state = State.HOSTING
	names = {NetLink.HOST: my_name()}
	_say("Hosting.")
	last_message = ""   # (only endings and failures are kept for the menu)
	return true


## Join the host (the built-in address unless one is given). joined fires once you're in.
func join(address := "") -> bool:
	leave()
	_apply_fake()
	var at := parse_address(address if address != "" else host_address)
	if at.is_empty():
		_say("No host address in this build yet.")
		return false
	if link.join(String(at[0]), int(at[1])) != OK:
		_say("Can't reach the host's address.")
		return false
	state = State.JOINING
	_refused = false
	_say("Connecting to the host...")
	return true


## End the session (hosting ends it for everyone). `why` is kept for the menu.
func leave(why := "") -> void:
	link.close()
	state = State.OFFLINE
	names.clear()
	for id: int in remotes.keys():
		_drop_remote(id)
	tracks = NetTracks.new()
	if why != "":
		last_message = why


func _apply_fake() -> void:
	link.lag_ms = fake_lag_ms
	link.jitter_ms = fake_jitter_ms
	link.loss = fake_loss


func _say(text: String) -> void:
	last_message = text
	status_changed.emit(text)


## Lost the session mid-game: back to the menu, which says why.
func _back_to_menu(why: String) -> void:
	leave(why)
	_say(why)
	var s := get_tree().current_scene
	if s != null and not s.is_in_group("main_menu"):
		Transition.go(Pause.MENU)


# ---------------------------------------------------------------- joining

func _on_connected() -> void:
	link.send(NetLink.HOST, [Msg.HELLO, version(), my_name()])


func _on_disconnected(reason: String) -> void:
	if _refused:
		return   # (the host said why already)
	if reason == "host_left":
		_back_to_menu("The host closed the game.")
	else:
		leave()
		_say("The host isn't there right now. Is the game being hosted?")


func _on_peer_left(id: int) -> void:
	_drop_remote(id)
	tracks.forget(id)
	if names.erase(id) and state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.NAMES, names])


func _on_received(from: int, m: Array) -> void:
	if not m[0] is int:
		return
	match int(m[0]):
		Msg.HELLO:
			if state == State.HOSTING and m.size() >= 3 and m[1] is String and m[2] is String:
				_hello(from, m[1], m[2])
		Msg.WELCOME:
			if state == State.JOINING and from == NetLink.HOST and m.size() >= 2 and m[1] is Dictionary:
				names = (m[1] as Dictionary).duplicate()
				state = State.JOINED
				_say("Joined.")
				last_message = ""
				joined.emit()
		Msg.REFUSE:
			if from == NetLink.HOST and m.size() >= 2 and m[1] is String:
				_refused = true
				leave()
				_say(m[1])
		Msg.NAMES:
			if state == State.JOINED and from == NetLink.HOST and m.size() >= 2 and m[1] is Dictionary:
				names = (m[1] as Dictionary).duplicate()
				for id: int in remotes.keys():
					if not names.has(id):
						_drop_remote(id)
						tracks.forget(id)
		Msg.STATE:
			if m.size() >= 2 and m[1] is PackedByteArray:
				var whose := from
				if state == State.HOSTING:
					if not names.has(from):
						return
					link.send(-from, [Msg.STATE, m[1], from], false)   # to everyone else
				elif state == State.JOINED and from == NetLink.HOST and m.size() >= 3 and m[2] is int:
					whose = int(m[2])
				elif not (state == State.JOINED and from == NetLink.HOST):
					return
				var frame := unpack_state(m[1])
				if not frame.is_empty():
					tracks.file(whose, whose, frame)


## Joiner -> host: who I am. Same version = in (everyone gets the new list); else refused.
func _hello(id: int, their_version: String, their_name: String) -> void:
	if their_version != version():
		link.send(id, [Msg.REFUSE, "The host has version %s, you have %s. Get the newest version from the host." % [version(), their_version]])
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void:
			if state == State.HOSTING:
				link.kick(id))
		return
	names[id] = clean_name(their_name)
	link.send(id, [Msg.WELCOME, names])
	link.send(NetLink.ALL, [Msg.NAMES, names])


# ---------------------------------------------------------------- where everyone is

## Your player as bytes: [your clock, place, where you look, crouched].
static func pack_state(mode: int, pos: Vector3, yaw: float, pitch: float, low: bool) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_double(NetTracks.now())
	out.put_u16(mode)
	out.put_float(pos.x)
	out.put_float(pos.y)
	out.put_float(pos.z)
	out.put_u16(int(wrapf(yaw, 0.0, TAU) / TAU * 65535.0))
	out.put_half(pitch)
	out.put_u8(1 if low else 0)
	return out.data_array


## Bytes -> [sender time, pos, yaw, pitch, mode, low], or [] if they don't read right.
static func unpack_state(bytes: PackedByteArray) -> Array:
	if bytes.size() != 27:
		return []
	var input := StreamPeerBuffer.new()
	input.data_array = bytes
	var sent := input.get_double()
	var mode := input.get_u16()
	var pos := Vector3(input.get_float(), input.get_float(), input.get_float())
	var yaw := input.get_u16() / 65535.0 * TAU
	var pitch := input.get_half()
	var low := input.get_u8() == 1
	if not pos.is_finite() or not is_finite(pitch):
		return []
	return [sent, pos, yaw, pitch, mode, low]


func _process(_delta: float) -> void:
	if not online():
		return
	tracks.delay = smoothing
	_draw_remotes()
	if names.size() < 2:
		return
	var now := Time.get_ticks_msec()   # real clock: a hit freeze or slow-mo doesn't hold your position back
	if now < _next_send:
		return
	_next_send = now + int(1000.0 / maxf(send_rate, 1.0))
	var p := Players.local()
	if p == null or not p.is_inside_tree():
		return
	var bytes := pack_state(Lab.scene_mode, p.global_position, p.rotation.y, p.head.rotation.x, p.is_low())
	if state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.STATE, bytes, NetLink.HOST], false)
	else:
		link.send(NetLink.HOST, [Msg.STATE, bytes], false)


## Everyone you can see, where they were `smoothing` seconds ago. Only if they're where you are.
func _draw_remotes() -> void:
	var me := Players.local()
	for id: int in names:
		if id == _my_id():
			continue
		var f := tracks.sample(id, id)
		if f.is_empty() or me == null or int(f[4]) != Lab.scene_mode:
			_drop_remote(id)
			continue
		var r: RemotePlayer = remotes.get(id)
		if r == null or not is_instance_valid(r) or not r.is_inside_tree():
			r = RemotePlayer.new()
			r.name = "Remote%d" % id
			r.setup(String(names[id]), id)
			me.get_parent().add_child(r)
			remotes[id] = r
		r.place(f[1], f[2], f[3], f[5])


func _my_id() -> int:
	if state == State.HOSTING:
		return NetLink.HOST
	return link.my_id()


func _drop_remote(id: int) -> void:
	var r: Variant = remotes.get(id)
	if r != null and is_instance_valid(r):
		(r as Node).queue_free()
	remotes.erase(id)


## One line on how the session looks from here (the two-game test prints it).
func report() -> String:
	var seen := {}
	for id: int in remotes:
		var r: Variant = remotes[id]
		if r != null and is_instance_valid(r):
			seen[(r as RemotePlayer).shown_name] = snappedf((r as RemotePlayer).travelled, 0.1)
	var scene := get_tree().current_scene
	return "state=%s names=%s seen=%s scene=%s lag=%d loss=%s message=%s" % [State.keys()[state], names.values(), seen, scene.name if scene != null else "", link.lag_ms, link.loss, _shown(scene)]


func _exit_tree() -> void:
	leave()   # the game is closing: tell the others now, not after their timeout


## The message the player sees now: the menu's online line (it takes last_message over), else ours.
func _shown(scene: Node) -> String:
	if scene != null and scene.is_in_group("main_menu") and scene.get("net_line") != null:
		return (scene.get("net_line") as Label).text
	return last_message
