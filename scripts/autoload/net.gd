extends Node
## Online play with friends, the session itself: who hosts, who is in, every message in and out, whose game runs what.
## scripts/net/README.md says how it is put together, what is missing and how to test it.
## One person hosts (always the same one); friends press Join and type nothing. Each game moves its own player and tells the
## host about 30 times a second where it is (NetFrame); the host passes that on, and everyone is drawn as a RemotePlayer a
## little behind real time (NetTracks). You only see who is in the same place as you.
## Playing alone, all it does is answer "not online" to who asks (online(), runs_here()).

signal status_changed(text: String)   ## for the menu's line: "Connecting...", why it failed
signal joined                          ## connected and let in: load the level

const PORT := 24561            ## the UDP port the host listens on: playit.gg's tunnel (host_address) forwards friends to 127.0.0.1 on this port, so the two must match
const MAX_FRIENDS := 7         ## besides the host
const JOIN_TIMEOUT := 8.0      ## seconds Join waits for the host before giving up

## Where Join connects: the host's playit.gg address, e.g. "something.ply.gg:12345"
## ("" = Join is greyed out). Not a Lab knob on purpose: a saved Lab value would beat the
## address in a new build.
var host_address := "dismissed-lightweight.tun.ply.gg:44954"

@export var send_rate := 30.0    ## how many times a second your position goes out. More = smoother for the others, more traffic
@export var smoothing := 0.1     ## seconds the others are drawn behind real time, to smooth a bumpy connection. More = smoother but later
@export_group("Friendly fire")
@export var friendly_fire := true          ## players can hurt each other (PvP: everyone outside your party). The host's switch counts for everyone
@export var friendly_fire_bosses := false  ## ...also during boss fights (off: in a boss fight your shots pass through the others; the host's switch counts)
@export var friendly_fire_party := false   ## ...also inside a party (off: partners can't hurt each other; the host's switch counts)
@export_group("Dying (PvP, in the hub)")
@export_range(0.5, 10.0, 0.5) var respawn_delay := 3.5    ## seconds you stay down after dying online (looking at who took you out) before you come back. More = deaths cost more. The host's number counts for everyone
@export_range(0.0, 6.0, 0.5) var spawn_protection := 2.5  ## seconds nothing can hurt you after you come back; shooting or swinging ends it early. 0 = none. The host's number counts for everyone
@export_group("Fake bad connection (testing)")
@export_range(0, 1000, 10) var fake_lag_ms := 0      ## pretend every message from the others takes this many extra milliseconds to arrive (0 = off)
@export_range(0, 300, 5) var fake_jitter_ms := 0     ## and arrives up to this much earlier or later at random (a bumpy line)
@export_range(0.0, 0.5, 0.01) var fake_loss := 0.0   ## pretend this share of position updates gets lost on the way (0.15 = 15%)

## Every message is [Msg, ...]. Joiner -> host unless marked. A joiner isn't in until its HELLO was answered with WELCOME.
enum Msg {
	HELLO,    # [version, name]
	WELCOME,  # host -> joiner: [names]: you're in
	REFUSE,   # host -> joiner: [why]: not let in
	NAMES,    # host -> everyone: [names]: who's here now
	STATE,    # [bytes] (unreliable); host -> everyone else: [bytes, whose]
	EVENT,    # [kind, args]: a move to show (NetMoves); host -> everyone else: [kind, args, whose]
	RULES,    # host -> everyone: [friendly fire (PvP), ...in boss fights, ...inside a party, respawn delay, spawn protection]
	HIT,      # [victim, amount, push direction, what, -, -, head hit]: you hurt a friend; host -> victim: [..., shooter (-1 = an enemy), shove, head hit]
	SHOT,     # host -> everyone: [id, mode, at, velocity, radius]: an enemy's shot, a copy flies there (NetFoes)
	SHOT_GONE,  # host -> everyone: [id]
	PARRY,    # friend -> host: [id, direction, speed x, damage x]; host -> everyone: [id, velocity]
	FX,       # host -> everyone: [mode, kind, args]: an enemy's effect or sound (Fx.mirror)
	NPCS,     # host -> everyone (unreliable): [mode, clock, consultant, park]: the NPCs now (NetNpcs)
	NPC,      # [mode, kind, args]: something to do with an NPC, either way (NetNpcs.take)
	FWD,      # to the host: [to (a peer, or ALL), message]: pass it on (a fight leader isn't the host)
	FWD_IN,   # host -> peer: [from, message]: passed on from them
	FIGHT,    # [what, ...]: boss doors, invites, who's in (NetFights)
	FOE_HURT, # the place's runner -> one player: [damage, push direction, what, shove]: an enemy or boss hit you
	SKY,       # host -> everyone: [seed, event, event count]: the host's sky (Skies.sync_state), so everyone sees the same
	HIT_TAKEN, # [shooter, victim, damage, weapon, head hit]: what your hit on a friend really did (their dodge or guard can take some); the host passes it on and keeps score (NetScore.landed)
	PARTY,     # [what, ...]: party invites, answers, leaving; host -> everyone: who is in which party, pings (NetParty)
	SCORE,     # [what, ...]: "died" (a player -> host); host -> everyone: "kill" (the feed), "table" (K / D / A) (NetScore)
	TUNING,    # host -> everyone: { "Section/knob": value }: the host's fight numbers count for everyone (NetTuning)
	BOSS,      # whoever fights him -> those who watch (unreliable): [place, frame]: a boss as he is now (NetWatch)
	BOSS_DID,  # ...: [place, [clock, try, what, ...]]: what he did or what happened to him; a watcher -> them: "look" (what's in the wall?)
	WAVES,     # whoever runs some of a fight's enemies -> the others in it (unreliable): [place, try, bytes]: how those are now (NetWaves)
	WAVE,      # ...: [place, try, what, [...]]: what happens in it: who comes, a hit on one of theirs, one died... (NetWaves)
}

const _STREAMS := [Msg.STATE, Msg.NPCS, Msg.BOSS, Msg.WAVES]   ## sent again all the time: one may get lost

enum State { OFFLINE, HOSTING, JOINING, JOINED }
var state := State.OFFLINE
var last_message := ""     ## why the last session ended or failed (the menu shows it)
var names := {}            ## peer id -> name, everyone in the session (you too)
var remotes := {}          ## peer id -> RemotePlayer in the current scene
var version_override := "" ## tests: pretend to be another version
var port := PORT              ## the port hosting and joining use (tests: --net-port=N, so they never meet a real game on PORT)
var link: NetLink
var tracks := NetTracks.new()
var npcs := NetNpcs.new()   ## the NPC part of the wire (the consultant, the park)
var ask := NetAsk.new()         ## yes / no questions on screen (boss and party invites)
var fights := NetFights.new()   ## boss doors, invites and fights together
var party := NetParty.new()     ## parties, partners on screen, names under your crosshair
var score := NetScore.new()     ## kills, deaths, assists (the host referees), the kill feed
var death := NetDeath.new()     ## dying in the hub online: a few seconds down, then back somewhere safe
var tuning := NetTuning.new()   ## the host's fight numbers (damage, health...) count for everyone
var down := NetDown.new()   ## going down and being brought back in a fight together
var rope := NetRope.new()   ## your rope on friends, and theirs on you
var foes := NetFoes.new()   ## what a place's enemies do to friends: their shots, effects and hits
var moves := NetMoves.new() ## what players do: yours told to the others, theirs played here
var watch := NetWatch.new() ## a boss one of you fights while the others watch
var waves := NetWaves.new() ## the endless mode's waves, fought together
var peer_place := {}             ## host: where each player is now (their place)
var _next_send := 0
var _refused := false
var _held := false         ## a menu of yours is up (hold_player)
var _rules := [true, false, false, 3.5, 2.5]   ## joiner: the host's switches (friendly fire: PvP, boss fights, parties; dying: respawn delay, spawn protection)
var _sent_rules := []          ## host: what everyone was last told
var _sent_sky := []            ## host: the sky everyone was last told
var hits_taken := 0            ## hits from friends taken here (tests)
var hit_numbers := 0          ## numbers shown for your hits on friends (tests)
var foe_hits_taken := 0        ## hits from enemies on the host taken here (tests)
var blocks_seen := 0           ## (tests) friends' guard blocks and breaks played here
var staggered_by_players := 0  ## another player's hook punch staggered you (tests)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps talking while you're paused
	add_child(npcs)
	add_child(ask)
	add_child(fights)
	add_child(party)
	add_child(score)
	add_child(death)
	add_child(tuning)
	add_child(down)
	add_child(rope)
	add_child(foes)
	add_child(moves)
	add_child(watch)
	add_child(waves)
	link = NetLink.new()
	link.name = "Link"
	add_child(link)
	link.connect_timeout = JOIN_TIMEOUT
	link.peer_left.connect(_on_peer_left)
	link.connected.connect(_on_connected)
	link.disconnected.connect(_on_disconnected)
	link.received.connect(_on_received)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--net-version="):
			version_override = a.get_slice("=", 1)
		elif a.begins_with("--net-port="):
			port = int(a.get_slice("=", 1))
		elif a.begins_with("--net-lag="):
			fake_lag_ms = int(a.get_slice("=", 1))
		elif a.begins_with("--net-jitter="):
			fake_jitter_ms = int(a.get_slice("=", 1))
		elif a.begins_with("--net-seed="):   # (tests: the fake connection's jitter and loss drawn the same way every run)
			link.fake_seed(int(a.get_slice("=", 1)))
		elif a.begins_with("--net-loss="):
			fake_loss = float(a.get_slice("=", 1))


## In a session (hosting, or joined and let in).
func online() -> bool:
	return state == State.HOSTING or state == State.JOINED


func is_host() -> bool:
	return state == State.HOSTING


## Only the same build plays together (the commit it was made from).
func version() -> String:
	return version_override if version_override != "" else BuildInfo.commit()


## Your name for the others: your Windows user name (nothing to type).
static func my_name() -> String:
	var n := OS.get_environment("USERNAME").strip_edges()
	if n == "":
		n = OS.get_environment("USER").strip_edges()
	return clean_name(n)


static func clean_name(n: String) -> String:
	n = n.strip_edges().replace("\n", " ").left(16)
	return n if n != "" else "Player"


## "host:port" -> [host, port] (no port = default_port). [] if there's no host.
static func parse_address(text: String, default_port := PORT) -> Array:
	var t := text.strip_edges()
	if t == "":
		return []
	if t.begins_with("["):   # IPv6 with a port: [::1]:24561
		var close := t.find("]")
		if close > 0:
			var rest := t.substr(close + 1)
			return [t.substr(1, close - 1), int(rest.substr(1)) if rest.begins_with(":") and rest.substr(1).is_valid_int() else default_port]
	if t.count(":") > 1:   # bare IPv6 (::1): no port in it
		return [t, default_port]
	var i := t.rfind(":")
	if i > 0 and t.substr(i + 1).is_valid_int():
		return [t.left(i), int(t.substr(i + 1))]
	return [t, default_port]


# ---------------------------------------------------------------- start / stop

## Open your game for friends. False (and says why) if it can't.
func host() -> bool:
	leave()
	_apply_fake()
	if link.host(port, MAX_FRIENDS) != OK:
		_say("Can't host: port %d is already in use (is the game open twice?)." % port)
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
	var at := parse_address(address if address != "" else host_address, port)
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
	if _held:   # (a menu still up stays up: offline it pauses the game again)
		_held = false
		_hold_player()
		get_tree().paused = true
	names.clear()
	for id: int in remotes.keys():
		_drop_remote(id)
	watch.reset()
	waves.reset()
	tracks = NetTracks.new()
	_rules = [true, false, false, 3.5, 2.5]
	party.reset()
	ask.clear()
	score.reset()
	death.reset()
	tuning.reset()
	_sent_rules = []
	_sent_sky = []
	npcs.reset()
	fights.reset()
	peer_place.clear()
	foes.reset()
	moves.reset()
	down.reset()
	rope.reset()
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
		GameFlow.to_menu()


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
	if state == State.HOSTING:
		npcs.friend_left(id)
		fights.peer_left(id)
		party.peer_left(id)
		score.peer_left(id)
		peer_place.erase(id)
	tracks.forget(id)
	if names.erase(id) and state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.NAMES, names])


# ---------------------------------------------------------------- messages in

## Each message goes to its own function here, or to the part it is for. They all check what they read: it may be anything.
func _on_received(from: int, m: Array) -> void:
	if not m[0] is int:
		return
	match int(m[0]):
		Msg.HELLO: _got_hello(from, m)
		Msg.WELCOME: _got_welcome(from, m)
		Msg.REFUSE: _got_refusal(from, m)
		Msg.NAMES: _got_names(from, m)
		Msg.STATE: _got_state(from, m)
		Msg.EVENT: _got_event(from, m)
		Msg.RULES: _got_rules(from, m)
		Msg.SKY: _got_sky(from, m)
		Msg.HIT: _got_hit(from, m)
		Msg.HIT_TAKEN: _got_hit_taken(from, m)
		Msg.FOE_HURT: _got_foe_hit(from, m)
		Msg.FWD: _got_to_pass_on(from, m)
		Msg.FWD_IN: _got_passed_on(from, m)
		Msg.SHOT, Msg.SHOT_GONE, Msg.PARRY, Msg.FX: foes.take(from, m)
		Msg.NPCS: npcs.take_state(from, m)
		Msg.NPC: npcs.take(from, m)
		Msg.FIGHT: fights.take(from, _list_in(m))
		Msg.PARTY: party.take(from, _list_in(m))
		Msg.SCORE: score.take(from, _list_in(m))
		Msg.TUNING: tuning.take(from, m)
		Msg.BOSS, Msg.BOSS_DID: watch.take(from, m)
		Msg.WAVES, Msg.WAVE: waves.take(from, m)


## You joined and this is the host talking.
func _from_host(from: int) -> bool:
	return state == State.JOINED and from == NetLink.HOST


static func _list_in(m: Array) -> Array:
	return m[1] if m.size() >= 2 and m[1] is Array else []


static func _is_number(v: Variant) -> bool:
	return v is float or v is int


## Is there a yes at this place of the message? (It may be too short.)
static func _yes_at(m: Array, i: int) -> bool:
	return m.size() > i and m[i] is bool and m[i]


## Somebody wants in. The same version: they are, and everyone gets the new list. Another one: refused, and why.
func _got_hello(id: int, m: Array) -> void:
	if state != State.HOSTING or m.size() < 3 or not m[1] is String or not m[2] is String:
		return
	if m[1] != version():
		link.send(id, [Msg.REFUSE, "The host has version %s, you have %s. Get the newest version from the host." % [version(), m[1]]])
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void:
			if state == State.HOSTING:
				link.kick(id))
		return
	names[id] = clean_name(m[2])
	link.send(id, [Msg.WELCOME, names])
	link.send(id, [Msg.RULES] + _rules_now())
	tuning.send_to(id)
	link.send(id, [Msg.SKY, Skies.sync_state()])
	link.send(NetLink.ALL, [Msg.NAMES, names])


func _got_welcome(from: int, m: Array) -> void:
	if state != State.JOINING or from != NetLink.HOST or m.size() < 2 or not m[1] is Dictionary:
		return
	names = (m[1] as Dictionary).duplicate()
	state = State.JOINED
	_say("Joined.")
	last_message = ""
	joined.emit()


func _got_refusal(from: int, m: Array) -> void:
	if from != NetLink.HOST or m.size() < 2 or not m[1] is String:
		return
	_refused = true
	leave()
	_say(m[1])


func _got_names(from: int, m: Array) -> void:
	if not _from_host(from) or m.size() < 2 or not m[1] is Dictionary:
		return
	names = (m[1] as Dictionary).duplicate()
	for id: int in remotes.keys():
		if not names.has(id):
			_drop_remote(id)
			tracks.forget(id)


func _got_state(from: int, m: Array) -> void:
	if m.size() < 2 or not m[1] is PackedByteArray:
		return
	var whose := _relay(from, m, false)
	var frame: Array = NetFrame.unpack(m[1]) if whose > 0 else []
	if frame.is_empty():
		return
	tracks.file(whose, whose, frame)
	if state == State.HOSTING:
		peer_place[whose] = int(frame[4])


func _got_event(from: int, m: Array) -> void:
	if m.size() < 3 or not m[1] is String or not m[2] is Array:
		return
	var whose := _relay(from, m, true)
	if whose <= 0:
		return
	if state == State.HOSTING:
		npcs.friend_moved(whose, m[1])
	moves.show(whose, m[1], m[2])


func _got_rules(from: int, m: Array) -> void:
	if _from_host(from) and m.size() >= 6 and m[1] is bool and m[2] is bool and m[3] is bool and _is_number(m[4]) and _is_number(m[5]):
		_rules = [m[1], m[2], m[3], clampf(float(m[4]), 0.5, 10.0), clampf(float(m[5]), 0.0, 6.0)]


func _got_sky(from: int, m: Array) -> void:
	if _from_host(from) and m.size() >= 2 and m[1] is Array:
		Skies.apply_sync(m[1])


## A friend's weapon hit somebody: you, or (you host) another friend, whose game gets it.
func _got_hit(from: int, m: Array) -> void:
	if m.size() < 5 or not m[1] is int or not _is_number(m[2]) or not m[3] is Vector3 or not m[4] is String:
		return
	var victim := int(m[1])
	var head := _yes_at(m, 7)
	if state == State.HOSTING and names.has(from):
		if victim == NetLink.HOST:
			_take_friend_hit(from, float(m[2]), m[3], m[4], Vector3.ZERO, head)
		elif names.has(victim):
			link.send(victim, [Msg.HIT, victim, m[2], m[3], m[4], from, Vector3.ZERO, head])
	elif _from_host(from) and m.size() >= 6 and m[5] is int:
		var launch: Vector3 = m[6] if m.size() >= 7 and m[6] is Vector3 else Vector3.ZERO
		_take_friend_hit(int(m[5]), float(m[2]), m[3], m[4], launch, head)


## What a hit on a friend really did: shown to the shooter, counted by the host.
func _got_hit_taken(from: int, m: Array) -> void:
	if m.size() < 4 or not m[1] is int or not m[2] is int or not _is_number(m[3]) or not is_finite(float(m[3])):
		return
	var shooter := int(m[1])
	var amount := float(m[3])
	var head := _yes_at(m, 5)
	if state == State.HOSTING and names.has(from):
		score.landed(shooter, from, amount, String(m[4]) if m.size() >= 5 and m[4] is String else "a hit")
		if shooter == NetLink.HOST:
			_show_hit_taken(from, amount, head)
		elif names.has(shooter):
			link.send(shooter, [Msg.HIT_TAKEN, shooter, from, m[3], "", head])
	elif _from_host(from):
		_show_hit_taken(int(m[2]), amount, head)


## An enemy hit you in the game that runs this place.
func _got_foe_hit(from: int, m: Array) -> void:
	if from == authority() and not runs_here() and m.size() >= 5 and _is_number(m[1]) and m[2] is Vector3 and m[3] is String:
		_take_friend_hit(-1, float(m[1]), m[2], m[3], m[4] if m[4] is Vector3 else Vector3.ZERO)


## Host: a message a friend sends to another one, or to everyone. What only the host may say isn't passed on.
func _got_to_pass_on(from: int, m: Array) -> void:
	if state != State.HOSTING or not names.has(from) or m.size() < 3 or not m[1] is int or not m[2] is Array:
		return
	var to := int(m[1])
	var inner: Array = m[2]
	if inner.is_empty() or not inner[0] is int \
			or int(inner[0]) in [Msg.FWD, Msg.FWD_IN, Msg.HELLO, Msg.WELCOME, Msg.REFUSE, Msg.NAMES, Msg.RULES, Msg.SKY, Msg.TUNING]:
		return
	var reliable := not int(inner[0]) in _STREAMS
	if to == NetLink.ALL:
		_on_received(from, inner)
		link.send(-from, [Msg.FWD_IN, from, inner], reliable)
	elif to == NetLink.HOST:
		_on_received(from, inner)
	elif names.has(to):
		link.send(to, [Msg.FWD_IN, from, inner], reliable)


## A message from another friend, passed on by the host.
func _got_passed_on(from: int, m: Array) -> void:
	if not _from_host(from) or m.size() < 3 or not m[1] is int or not m[2] is Array:
		return
	var inner: Array = m[2]
	if not inner.is_empty() and inner[0] is int and not int(inner[0]) in [Msg.FWD, Msg.FWD_IN]:
		_on_received(int(m[1]), inner)


## A player's update or move: the host passes it on to everyone else. Returns whose it is
## (0 = not to be used here).
func _relay(from: int, m: Array, reliable: bool) -> int:
	var n := 3 if int(m[0]) == Msg.EVENT else 2   # the message's own entries; whose comes after
	if state == State.HOSTING:
		if not names.has(from):
			return 0
		var out := m.slice(0, n)
		out.append(from)
		link.send(-from, out, reliable)   # to everyone else
		return from
	if state == State.JOINED and from == NetLink.HOST and m.size() > n and m[n] is int:
		return int(m[n])
	return 0


# ---------------------------------------------------------------- where everyone is

func _process(delta: float) -> void:
	if not online():
		return
	tracks.delay = smoothing
	for id: int in remotes.keys():   # (the scene started again: its figures went with it)
		if not is_instance_valid(remotes[id]):
			remotes.erase(id)
	moves.tick()
	_hold_player()
	_send_rules()
	_send_sky()
	tuning.tick(delta)
	_draw_remotes()
	fights.tick()
	party.tick(delta)
	score.tick(delta)
	death.tick(delta)
	down.tick()
	rope.tick()
	foes.tick()
	watch.tick()
	waves.tick()
	npcs.tick()
	if names.size() < 2:
		return
	var now := Time.get_ticks_msec()   # real clock: a hit freeze or slow-mo doesn't hold your position back
	if now < _next_send:
		return
	_next_send = now + int(1000.0 / maxf(send_rate, 1.0))
	var p := Players.local()
	if p == null or not p.is_inside_tree():
		return
	var bytes := NetFrame.of(p, place())
	if state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.STATE, bytes, NetLink.HOST], false)
	else:
		link.send(NetLink.HOST, [Msg.STATE, bytes], false)


## Everyone you can see, where they were `smoothing` seconds ago. Only if they're where you are.
func _draw_remotes() -> void:
	var me := Players.local()
	var ff := friendly_fire_here()
	for id: int in names:
		if id == _my_id():
			continue
		var f := tracks.sample(id, id)
		if f.is_empty() or me == null or int(f[4]) != place():
			_drop_remote(id)
			continue
		var r: RemotePlayer = remotes.get(id)
		if r == null or not is_instance_valid(r) or not r.is_inside_tree():
			r = RemotePlayer.new()
			r.name = "Remote%d" % id
			r.setup(String(names[id]), id)
			me.get_parent().add_child(r)
			remotes[id] = r
		r.place(waves.on_what_moves(f, id, id))
		foes.stand_in(r, runs_here() and not fights.watched_place() and not fights.shared_out())   # (one who only watches: its boss doesn't know they're there. Waves: what goes for them, their game runs)
		r.set_hittable(ff and party.can_hit(id) and not r.out_of_it())
		r.set_partner(party.partner(id))


# ---------------------------------------------------------------- friendly fire

## Can your weapons hurt other players here? The host's switches decide (boss fights have their own;
## partners: NetParty.can_hit, the party switch).
func friendly_fire_here() -> bool:
	var rules: Array = [friendly_fire, friendly_fire_bosses] if state == State.HOSTING else _rules
	if not bool(rules[0]) or fights.watched_place():   # (nobody can hurt the ones who only watch, so they hurt nobody either)
		return false
	return bool(rules[1]) or not fights.in_fight()


## The host's party switch: can partners hurt each other?
func rules_party_fire() -> bool:
	return friendly_fire_party if state == State.HOSTING else bool(_rules[2])


## Can your hits hurt this player here (the rules, and are they your partner)?
func can_hurt(peer: int) -> bool:
	return friendly_fire_here() and party.can_hit(peer)


## (host) The sky changed (a new visit, an event): everyone gets it.
func _send_sky() -> void:
	if state != State.HOSTING:
		return
	var now := Skies.sync_state()
	if now != _sent_sky:
		_sent_sky = now
		link.send(NetLink.ALL, [Msg.SKY, now])


func _send_rules() -> void:
	if state != State.HOSTING:
		return
	var now := _rules_now()
	if now != _sent_rules:
		_sent_rules = now
		link.send(NetLink.ALL, [Msg.RULES] + now)


## The host's switches as they go out (Msg.RULES).
func _rules_now() -> Array:
	return [friendly_fire, friendly_fire_bosses, friendly_fire_party, respawn_delay, spawn_protection]


## Seconds down after dying online, and of spawn protection after: the host's numbers count for everyone.
func respawn_delay_here() -> float:
	return respawn_delay if state != State.JOINED else float(_rules[3])


func spawn_protection_here() -> float:
	return spawn_protection if state != State.JOINED else float(_rules[4])


## One of your weapons landed on a friend (RemotePlayer.take_hit): their game takes it.
func hit_friend(victim: int, amount: float, push_dir: Vector3, what: String, crit := false) -> void:
	if not online() or not can_hurt(victim):
		return
	if state == State.HOSTING:
		link.send(victim, [Msg.HIT, victim, amount, push_dir, what, NetLink.HOST, Vector3.ZERO, crit])
	else:
		link.send(NetLink.HOST, [Msg.HIT, victim, amount, push_dir, what, -1, Vector3.ZERO, crit])   # (5, 6: the host fills in who and no shove)


## A friend (or, from the host, an enemy: shooter -1) hurt you: your player takes it like any
## hit (dodges, the guard and i-frames count). A blast's shove only if it landed.
func _take_friend_hit(shooter: int, amount: float, push_dir: Vector3, what: String, launch := Vector3.ZERO, head := false) -> void:
	var p := Players.local()
	if p == null or not is_finite(amount):
		return
	if amount <= 0.0:   # a shove alone (a boss threw you): it sets your speed, like it does for the runner's player
		if launch != Vector3.ZERO and launch.is_finite():
			p.launch(launch.limit_length(40.0))
		return
	var hp := p.health
	if shooter < 0:
		foe_hits_taken += 1
		p.take_hit(minf(amount, 500.0), push_dir, what)
	else:
		if not can_hurt(shooter):   # (your game checks too: a partner's hit, or a rule the shooter hadn't heard yet)
			return
		hits_taken += 1
		var got := [0.0]   # (what really landed: a dodge, the guard or i-frames can take some or all)
		var count := func(a: float) -> void: got[0] += a
		p.hurt.connect(count)
		p.take_hit(minf(amount, 500.0), push_dir, "%s (%s)" % [String(names.get(shooter, "a friend")), what])
		p.hurt.disconnect(count)
		if got[0] > 0.0:
			_tell_shooter(shooter, got[0], what, head)
			if what == "hook punch" and p.grapple != null:   # (their hook punch landed: you reel; the host's number)
				p.stagger(p.grapple.hook_stagger_player, push_dir)
				staggered_by_players += 1
	if launch != Vector3.ZERO and launch.is_finite() and p.health < hp:
		p.launch(p.velocity * 0.3 + launch.limit_length(40.0))


## Your game took a friend's hit: tell their game how much really landed, so they see the number.
func _tell_shooter(shooter: int, amount: float, what := "a hit", head := false) -> void:
	if state == State.HOSTING:
		score.landed(shooter, NetLink.HOST, amount, what)
		link.send(shooter, [Msg.HIT_TAKEN, shooter, NetLink.HOST, amount, what, head])
	elif state == State.JOINED:
		link.send(NetLink.HOST, [Msg.HIT_TAKEN, shooter, my_id(), amount, what, head])


## Your hit on a friend landed this hard: the number pops on them, like on an enemy (the whole
## damage that landed; critical if it was a head hit).
func _show_hit_taken(victim: int, amount: float, head := false) -> void:
	var r: Variant = remotes.get(victim)
	if r != null and is_instance_valid(r) and (r as Node3D).visible:
		hit_numbers += 1
		Fx.damage_number((r as Node3D).global_position + Vector3.UP * 1.4, amount, head)


# ---------------------------------------------------------------- places and who runs them

## Your id in the session (the host is 1; 0 offline).
func my_id() -> int:
	return _my_id() if online() else 0


## Where you are, as the others see it: your mode (VERTIGO...), or a fight's own number.
func place() -> int:
	return fights.place()


## Host: where another player is (their last update says).
func place_of(peer: int) -> int:
	return place() if peer == _my_id() else int(peer_place.get(peer, -1))


## Who runs this place (its enemies, its boss, their shots): the host, or in a fight the
## one who opened its door.
func authority() -> int:
	return fights.leader() if fights.in_fight() else NetLink.HOST


## Does your game run this place?
func runs_here() -> bool:
	return online() and _my_id() == authority()


## A message to one player (through the host if neither of you is it).
func send_to(peer: int, m: Array, reliable := true) -> void:
	if not online() or peer == _my_id():
		return
	if state == State.HOSTING or peer == NetLink.HOST:
		link.send(peer, m, reliable)
	else:
		link.send(NetLink.HOST, [Msg.FWD, peer, m], reliable)


## A message to everyone else (through the host if you aren't it).
func send_all(m: Array, reliable := true) -> void:
	if not online():
		return
	if state == State.HOSTING:
		link.send(NetLink.ALL, m, reliable)
	else:
		link.send(NetLink.HOST, [Msg.FWD, NetLink.ALL, m], reliable)


## Tell everyone else about a move of yours.
func send_event(kind: String, args: Array) -> void:
	if not online() or names.size() < 2:
		return
	if state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.EVENT, kind, args, NetLink.HOST])
	else:
		link.send(NetLink.HOST, [Msg.EVENT, kind, args])


## An effect or sound an enemy made where this game runs the place: the others here get it too (Fx, Sfx and Skies call this).
func mirror_fx(kind: String, args: Array) -> void:
	if runs_here() and names.size() >= 2 and not fights.shared_out():   # (waves: every game makes its own)
		send_all([Msg.FX, place(), kind, args])


# ---------------------------------------------------------------- you in a menu

## Online the world can't stop for your menu: your player stands still and takes no input, the rest goes on. (Pausing itself
## is Screens.set_waiting: it asks here only while you're online.)
func hold_player(on: bool) -> void:
	_held = on
	_hold_player()


func holding() -> bool:
	return _held


func _hold_player() -> void:
	var me := Players.local()
	if me != null:
		var hold := _held or (me.health <= 0.0 and not me.crawling)   # (paused online, or out: lying where you fell; down in a fight you crawl: Player.crawling)
		var mode := Node.PROCESS_MODE_DISABLED if hold and online() else Node.PROCESS_MODE_INHERIT
		if me.process_mode != mode:
			me.process_mode = mode
			if hold:
				me.velocity = Vector3.ZERO


func _my_id() -> int:
	if state == State.HOSTING:
		return NetLink.HOST
	return link.my_id()


func _drop_remote(id: int) -> void:
	var r: Variant = remotes.get(id)
	if r != null and is_instance_valid(r):
		(r as Node).queue_free()
	remotes.erase(id)


func _exit_tree() -> void:
	leave()   # the game is closing: tell the others now, not after their timeout


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Online"   ## its section in the Lab (F1)
var lab_tab := "Testing"   ## the Lab tab that section sits in
