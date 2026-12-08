extends Node
## Online play with friends. One person hosts (always the same one: their game is the
## host); friends press Join and type nothing, the host's address is built into the game.
## Step 1: walking around together. Each game moves its own player and tells the others
## where it is about 30 times a second; they show it as a RemotePlayer (a figure with a
## name tag), smoothed a little behind real time so it doesn't jitter.
## You only see someone who is in the same place as you (a friend who goes through a boss
## door vanishes until they come back). Offline play never touches any of this.

signal status_changed(text: String)   ## for the menu's line: "Connecting...", why it failed
signal joined                          ## connected and let in: load the level

const PORT := 24680            ## the UDP port the host listens on (playit.gg forwards to it)
const MAX_FRIENDS := 7         ## besides the host
const JOIN_TIMEOUT := 8.0      ## seconds Join waits for the host before giving up

@export var host_address := ""   ## where Join connects: the host's playit.gg address, e.g. "something.ply.gg:12345" ("" = Join is greyed out)
@export var send_rate := 30.0    ## how many times a second your position goes out. More = smoother for the others, more traffic
@export var smoothing := 0.1     ## seconds the others are shown behind real time, to smooth bumpy connections. More = smoother but later

enum State { OFFLINE, HOSTING, JOINING, JOINED }
var state := State.OFFLINE
var last_message := ""     ## why the last session ended or failed (the menu shows it)
var names := {}            ## peer id -> name, everyone in the session (you too)
var remotes := {}          ## peer id -> RemotePlayer in the current scene
var version_override := "" ## tests: pretend to be another version
var _send_t := 0.0
var _join_t := -1.0
var _refused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps talking while you're paused
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--net-version="):
			version_override = a.get_slice("=", 1)


## In a session (hosting, or joined and let in).
func online() -> bool:
	return state == State.HOSTING or state == State.JOINED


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
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_FRIENDS) != OK:
		_say("Can't host: port %d is already in use (is the game open twice?)." % PORT)
		return false
	multiplayer.multiplayer_peer = peer
	state = State.HOSTING
	names = {1: my_name()}
	_say("Hosting.")
	last_message = ""   # (only endings and failures are kept for the menu)
	return true


## Join the host (the built-in address unless one is given). joined fires once you're in.
func join(address := "") -> bool:
	leave()
	var at := parse_address(address if address != "" else host_address)
	if at.is_empty():
		_say("No host address in this build yet.")
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(String(at[0]), int(at[1])) != OK:
		_say("Can't reach the host's address.")
		return false
	multiplayer.multiplayer_peer = peer
	state = State.JOINING
	_join_t = JOIN_TIMEOUT
	_refused = false
	_say("Connecting to the host...")
	return true


## End the session (hosting ends it for everyone). `why` is kept for the menu.
func leave(why := "") -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	state = State.OFFLINE
	_join_t = -1.0
	names.clear()
	for id: int in remotes.keys():
		_drop_remote(id)
	if why != "":
		last_message = why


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
	_hello.rpc_id(1, version(), my_name())


func _on_failed() -> void:
	leave()
	_say("The host isn't there right now. Is the game being hosted?")


func _on_server_gone() -> void:
	if _refused:
		return   # (the host said why already)
	_back_to_menu("The host closed the game.")


func _on_peer_connected(_id: int) -> void:
	pass   # (the joiner says hello first: version and name)


func _on_peer_disconnected(id: int) -> void:
	_drop_remote(id)
	if names.erase(id) and state == State.HOSTING:
		_names.rpc(names)


## Joiner -> host: who I am. Same version = in (everyone gets the new list); else refused.
@rpc("any_peer", "call_remote", "reliable")
func _hello(their_version: String, their_name: String) -> void:
	if state != State.HOSTING:
		return
	var id := multiplayer.get_remote_sender_id()
	if their_version != version():
		_refuse.rpc_id(id, "The host has version %s, you have %s. Get the newest version from the host." % [version(), their_version])
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
			if p != null and state == State.HOSTING:
				p.disconnect_peer(id))
		return
	names[id] = clean_name(their_name)
	_welcome.rpc_id(id, names)
	_names.rpc(names)


## Host -> joiner: you're in.
@rpc("authority", "call_remote", "reliable")
func _welcome(all: Dictionary) -> void:
	names = all.duplicate()
	state = State.JOINED
	_join_t = -1.0
	_say("Joined.")
	last_message = ""
	joined.emit()


## Host -> joiner: not with this version (or full...): back out, with the reason.
@rpc("authority", "call_remote", "reliable")
func _refuse(why: String) -> void:
	_refused = true
	leave()
	_say(why)


## Host -> everyone: who's here now.
@rpc("authority", "call_remote", "reliable")
func _names(all: Dictionary) -> void:
	names = all.duplicate()
	for id: int in remotes.keys():
		if not names.has(id):
			_drop_remote(id)


# ---------------------------------------------------------------- where everyone is

func _process(delta: float) -> void:
	if _join_t > 0.0:
		_join_t -= delta
		if _join_t <= 0.0 and state == State.JOINING:
			leave()
			_say("The host isn't there right now. Is the game being hosted?")
	if not online() or names.size() < 2:
		return
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / maxf(send_rate, 1.0)
	var p := Players.local()
	if p == null or not p.is_inside_tree():
		return
	_state.rpc(Lab.scene_mode, p.global_position, p.rotation.y, p.head.rotation.x, p.is_low())


## Someone's player, a few dozen times a second. Shown only if they're where you are.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(mode: int, pos: Vector3, yaw: float, pitch: float, low: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not names.has(id):
		return
	var me := Players.local()
	if me == null or mode != Lab.scene_mode:
		_drop_remote(id)
		return
	var r: RemotePlayer = remotes.get(id)
	if r == null or not is_instance_valid(r) or not r.is_inside_tree():
		r = RemotePlayer.new()
		r.name = "Remote%d" % id
		r.setup(String(names[id]), id)
		me.get_parent().add_child(r)
		remotes[id] = r
	r.push(pos, yaw, pitch, low, smoothing)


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
	return "state=%s names=%s seen=%s scene=%s message=%s" % [State.keys()[state], names.values(), seen, scene.name if scene != null else "", _shown(scene)]


func _exit_tree() -> void:
	leave()   # the game is closing: tell the others now, not after their timeout


## The message the player sees now: the menu's online line (it takes last_message over), else ours.
func _shown(scene: Node) -> String:
	if scene != null and scene.is_in_group("main_menu") and scene.get("net_line") != null:
		return (scene.get("net_line") as Label).text
	return last_message
