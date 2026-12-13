extends Node
## Online play with friends. One person hosts (always the same one: their game is the
## host); friends press Join and type nothing, the host's address is built into the game.
## Built the way SPLICE is: our own messages over plain ENet (NetLink), the host's game runs
## the shared world, each game moves its own player and tells the host where it is about
## 30 times a second; the host passes that on to everyone. Friends are drawn as a
## RemotePlayer a little behind real time, smoothed by the sender's clock (NetTracks).
## Now: walking around together, seeing each other's bodies, weapons and moves (shots,
## cuts, punches, throws, blasts, jumps, dashes, slams, the grapple rope), and hurting each
## other when friendly fire is on. You only see someone who is in the same place as you (a
## friend who goes through a boss door vanishes until they come back).
## Offline play never touches any of this.

signal status_changed(text: String)   ## for the menu's line: "Connecting...", why it failed
signal joined                          ## connected and let in: load the level

const PORT := 24561            ## the UDP port the host listens on: playit.gg's tunnel (host_address) forwards friends to 127.0.0.1 on this port, so the two must match
const MAX_FRIENDS := 7         ## besides the host
const JOIN_TIMEOUT := 8.0      ## seconds Join waits for the host before giving up

## Where Join connects: the host's playit.gg address, e.g. "something.ply.gg:12345"
## ("" = Join is greyed out). Not a Lab knob on purpose: a saved Lab value would beat the
## address in a new build.
var host_address := "dismissed-lightweight.tun.ply.gg:44954"
var friend_hitting := false   ## (host) a friend's hit is being applied right now (their kill, their coins)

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

## Every message is [Msg, ...]. Joiner -> host unless marked.
enum Msg {
	HELLO,    # [version, name]
	WELCOME,  # host -> joiner: [names]: you're in
	REFUSE,   # host -> joiner: [why]: not let in
	NAMES,    # host -> everyone: [names]: who's here now
	STATE,    # [bytes] (unreliable); host -> everyone else: [bytes, whose]
	EVENT,    # [kind, args]: a move to show (shot, swing...); host -> everyone else: [kind, args, whose]
	RULES,    # host -> everyone: [friendly fire (PvP), ...in boss fights, ...inside a party, respawn delay, spawn protection]
	HIT,      # [victim, amount, push direction, what, -, -, head hit]: you hurt a friend; host -> victim: [..., shooter (-1 = an enemy), shove, head hit]
	FOES,     # host -> everyone: [bytes] (unreliable): every enemy here (pack_foes)
	FOE_HIT,  # [enemy id, damage, where]: your hit on an enemy, for the host to apply
	SHOT,     # host -> everyone: [id, mode, kind (0 shot, 1 shell), at, velocity, radius, gold, gravity, flight time, blast radius, lands at]
	SHOT_GONE,  # host -> everyone: [id]
	PARRY,    # friend -> host: [id, direction, speed x, damage x]; host -> everyone: [id, velocity]
	FX,       # host -> everyone: [mode, kind, args]: an enemy's effect or sound (Fx.mirror)
	NPCS,     # host -> everyone (unreliable): [mode, clock, consultant, park]: the NPCs now (NetNpcs)
	NPC,      # [mode, kind, args]: something to do with an NPC, either way (NetNpcs.take)
	FWD,      # to the host: [to (a peer, or ALL), message]: pass it on (a fight leader isn't the host)
	FWD_IN,   # host -> peer: [from, message]: passed on from them
	FIGHT,    # [what, ...]: boss doors, invites, who's in (NetFights)
	BOSS,     # the fight's runner -> everyone (unreliable): [place, clock, run state, countdown left, numbers] (BossBase.net_state)
	BOSS_HIT, # -> the fight's runner: [place, kind, damage, where, extra, weapon]: your hit on their boss
	FOE_HURT, # the place's runner -> one player: [damage, push direction, what, shove]: an enemy or boss hit you
	LOOK_NEW,  # the runner -> the fight: a part of the boss's look made just now (NetLook)
	LOOK_GONE, # the runner -> the fight: that part is gone
	LOOK_ASK,  # a copy -> the runner: send me every part made so far
	PROP_HIT,  # -> the runner: [place, key, part id, kind, damage, where, extra, weapon]: your hit on one of its props
	SKY,       # host -> everyone: [seed, event, event count]: the host's sky (Skies.sync_state), so everyone sees the same
	HIT_TAKEN, # [shooter, victim, damage, weapon, head hit]: what your hit on a friend really did (their dodge or guard can take some); the host passes it on and keeps score (NetScore.landed)
	PARTY,     # [what, ...]: party invites, answers, leaving; host -> everyone: who is in which party, pings (NetParty)
	SCORE,     # [what, ...]: "died" (a player -> host); host -> everyone: "kill" (the feed), "table" (K / D / A) (NetScore)
	TUNING,    # host -> everyone: { "Section/knob": value }: the host's fight numbers count for everyone (NetTuning)
	FOE_STAGGER,  # [enemy id, seconds, from]: your hook punch staggered an enemy, for the host to apply (Critter.stagger)
}

## What the frame flags say (RemotePlayer reads them the same way).
const F_LOW := RemotePlayer.F_LOW
const F_SLIDE := RemotePlayer.F_SLIDE
const F_FLOOR := RemotePlayer.F_FLOOR
const F_WALLRUN := RemotePlayer.F_WALLRUN
const F_DASH := RemotePlayer.F_DASH
const F_AIM := RemotePlayer.F_AIM
const F_ROPE := RemotePlayer.F_ROPE
const F_WALL_LEFT := RemotePlayer.F_WALL_LEFT
const STATE_SIZE := 33   ## bytes in a player update (45 with the rope)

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
var peer_place := {}             ## host: where each player is now (their place)
var _next_send := 0
var _refused := false
var _rules := [true, false, false, 3.5, 2.5]   ## joiner: the host's switches (friendly fire: PvP, boss fights, parties; dying: respawn delay, spawn protection)
var _sent_rules := []          ## host: what everyone was last told
var _sent_sky := []            ## host: the sky everyone was last told
var _bound: Player             ## the player whose moves we pass on
var _shot_ends := PackedVector3Array()   ## this frame's shot rays (a shotgun blast is one message)
var _shot_weapon := 0
var _shot_charge := 0.0
var _shot_kinds := PackedByteArray()   ## each ray's end: 0 nothing, 1 the world, 2 something hit
var _shot_boosted := false
var events_shown := 0          ## friends' moves drawn here (tests)
var items_shown := 0   ## (tests) friends' item effects played here (their throws, blasts...)
var blocks_seen := 0   ## (tests) friends' guard blocks and breaks played here
var abilities_shown := 0   ## (tests) friends' moves played here (Ability.show_remote)
var hits_taken := 0            ## hits from friends taken here (tests)
var hit_numbers := 0          ## numbers shown for your hits on friends (tests)
var foe_hits_taken := 0        ## hits from enemies on the host taken here (tests)
var foe_hits_applied := 0      ## host: friends' hits on enemies applied (tests)
var fx_shown := 0               ## (tests) the host's enemy effects and sounds shown here
var shots_copied := 0           ## (tests) the host's enemy shots and shells flown here
var _thrown := {}                ## a friend (id) -> the copy of their boomerang in flight (their recall turns it)
var foes := {}                 ## enemy id -> enemy: host: every enemy here; friend: the copies
var foe_staggers := 0          ## (host) friends' hook-punch staggers applied to enemies here (tests)
var staggers_seen := 0         ## (friend) the host's enemies seen reeling (tests)
var staggered_by_players := 0  ## another player's hook punch staggered you (tests)
var shots := {}                ## shot id -> host's shot, or a friend's copy of it
var _next_foe_id := 1
var _next_shot_id := 1
var _new_shots: Array[Node3D] = []   ## host: shots fired this frame (sent once they're placed)
var _next_foes := 0
var _foe_mode := -1            ## friend: the place the host's enemies are in


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps talking while you're paused
	get_tree().node_added.connect(_on_node_added)
	add_child(npcs)
	add_child(ask)
	add_child(fights)
	add_child(party)
	add_child(score)
	add_child(death)
	add_child(tuning)
	add_child(down)
	add_child(rope)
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
		elif a.begins_with("--net-port="):
			port = int(a.get_slice("=", 1))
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
	tracks = NetTracks.new()
	_rules = [true, false, false, 3.5, 2.5]
	party.reset()
	ask.clear()
	score.reset()
	death.reset()
	tuning.reset()
	_sent_rules = []
	_sent_sky = []
	_shot_ends = PackedVector3Array()
	_shot_kinds = PackedByteArray()
	_clear_foes()
	npcs.reset()
	fights.reset()
	peer_place.clear()
	for id: int in shots.keys():
		if is_instance_valid(shots[id]) and bool((shots[id] as Node).get("cosmetic")):
			(shots[id] as Node).queue_free()
	shots.clear()
	_new_shots.clear()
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
	if state == State.HOSTING:
		npcs.friend_left(id)
		fights.peer_left(id)
		party.peer_left(id)
		score.peer_left(id)
		peer_place.erase(id)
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
				var whose := _relay(from, m, false)
				if whose > 0:
					var frame := unpack_state(m[1])
					if not frame.is_empty():
						tracks.file(whose, whose, frame)
						if state == State.HOSTING:
							peer_place[whose] = int(frame[4])
		Msg.EVENT:
			if m.size() >= 3 and m[1] is String and m[2] is Array:
				var whose := _relay(from, m, true)
				if whose > 0 and state == State.HOSTING:
					npcs.friend_moved(whose, m[1])
				if whose > 0:
					_show_event(whose, m[1], m[2])
		Msg.RULES:
			if state == State.JOINED and from == NetLink.HOST and m.size() >= 6 and m[1] is bool and m[2] is bool and m[3] is bool \
					and (m[4] is float or m[4] is int) and (m[5] is float or m[5] is int):
				_rules = [m[1], m[2], m[3], clampf(float(m[4]), 0.5, 10.0), clampf(float(m[5]), 0.0, 6.0)]
		Msg.SKY:
			if state == State.JOINED and from == NetLink.HOST and m.size() >= 2 and m[1] is Array:
				Skies.apply_sync(m[1])
		Msg.HIT:
			if m.size() >= 5 and m[1] is int and (m[2] is float or m[2] is int) and m[3] is Vector3 and m[4] is String:
				if state == State.HOSTING and names.has(from):
					var head: bool = m.size() >= 8 and m[7] is bool and m[7]   # (a head hit: the number they see is critical)
					if int(m[1]) == NetLink.HOST:
						_take_friend_hit(from, float(m[2]), m[3], m[4], Vector3.ZERO, head)
					elif names.has(int(m[1])):
						link.send(int(m[1]), [Msg.HIT, m[1], m[2], m[3], m[4], from, Vector3.ZERO, head])
				elif state == State.JOINED and from == NetLink.HOST and m.size() >= 6 and m[5] is int:
					_take_friend_hit(int(m[5]), float(m[2]), m[3], m[4], m[6] if m.size() >= 7 and m[6] is Vector3 else Vector3.ZERO,
						m.size() >= 8 and m[7] is bool and m[7])
		Msg.HIT_TAKEN:
			if m.size() >= 4 and m[1] is int and m[2] is int and (m[3] is float or m[3] is int) and is_finite(float(m[3])):
				if state == State.HOSTING and names.has(from):
					score.landed(int(m[1]), from, float(m[3]), String(m[4]) if m.size() >= 5 and m[4] is String else "a hit")
					var head: bool = m.size() >= 6 and m[5] is bool and m[5]
					if int(m[1]) == NetLink.HOST:
						_show_hit_taken(from, float(m[3]), head)
					elif names.has(int(m[1])):
						link.send(int(m[1]), [Msg.HIT_TAKEN, m[1], from, m[3], "", head])
				elif state == State.JOINED and from == NetLink.HOST:
					_show_hit_taken(int(m[2]), float(m[3]), m.size() >= 6 and m[5] is bool and m[5])
		Msg.FOES:
			if from == authority() and not runs_here() and m.size() >= 2 and m[1] is PackedByteArray:
				_take_foes(m[1])
		Msg.FOE_HIT:
			if runs_here() and names.has(from) and m.size() >= 4 and m[1] is int and (m[2] is float or m[2] is int) and m[3] is Vector3:
				var e: Variant = foes.get(int(m[1]))
				if e is Node3D and is_instance_valid(e) and (e as Node).is_inside_tree() and (e as Node).has_method("take_hit") and is_finite(float(m[2])):
					foe_hits_applied += 1
					friend_hitting = true   # (its kill pays them, not the host)
					Combat.head_mult = clampf(float(m[4]), 1.0, 4.0) if m.size() >= 5 and (m[4] is float or m[4] is int) else 1.0   # (their weapon's head bonus)
					(e as Node).call("take_hit", clampf(float(m[2]), 0.0, 500.0), m[3])
					Combat.head_mult = 1.0
					friend_hitting = false
		Msg.FOE_STAGGER:
			if runs_here() and names.has(from) and m.size() >= 4 and m[1] is int and (m[2] is float or m[2] is int) and m[3] is Vector3:
				var e: Variant = foes.get(int(m[1]))
				if e is Node3D and is_instance_valid(e) and (e as Node).has_method("stagger") and is_finite(float(m[2])):
					var mult: float = maxf(float((e as Node).get("stagger_mult")), 0.01)
					(e as Node).call("stagger", clampf(float(m[2]), 0.0, 5.0) / mult, m[3])   # (their time already counts its kind)
					foe_staggers += 1
		Msg.FOE_HURT:
			if from == authority() and not runs_here() and m.size() >= 5 and (m[1] is float or m[1] is int) and m[2] is Vector3 and m[3] is String:
				_take_friend_hit(-1, float(m[1]), m[2], m[3], m[4] if m[4] is Vector3 else Vector3.ZERO)
		Msg.SHOT:
			if from == authority() and not runs_here() and m.size() >= 12:
				_copy_shot(m)
		Msg.SHOT_GONE:
			if from == authority() and not runs_here() and m.size() >= 2 and m[1] is int:
				var s: Variant = shots.get(int(m[1]))
				if s != null and is_instance_valid(s):
					(s as Node).queue_free()
				shots.erase(int(m[1]))
		Msg.PARRY:
			if runs_here() and names.has(from) and m.size() >= 5 and m[1] is int and m[2] is Vector3:
				var p: Variant = shots.get(int(m[1]))
				if p is Projectile and is_instance_valid(p) and not (p as Projectile).is_parried:
					(p as Projectile).parry(m[2], clampf(float(m[3]), 0.5, 4.0), clampf(float(m[4]), 0.5, 10.0), null)
			elif from == authority() and not runs_here() and m.size() >= 3 and m[1] is int and m[2] is Vector3:
				var c: Variant = shots.get(int(m[1]))
				if c is Projectile and is_instance_valid(c):
					(c as Projectile).show_parried(m[2])
		Msg.NPCS:
			if from == NetLink.HOST:
				npcs.take_state(m)
		Msg.NPC:
			npcs.take(from, m)
		Msg.FX:
			if from == authority() and not runs_here() and m.size() >= 4 and m[1] is int and m[2] is String and m[3] is Array:
				if int(m[1]) == place() and Players.local() != null:
					_show_fx(m[2], m[3])
		Msg.FWD:
			if state == State.HOSTING and names.has(from) and m.size() >= 3 and m[1] is int and m[2] is Array:
				_forward(from, int(m[1]), m[2])
		Msg.FWD_IN:
			if state == State.JOINED and from == NetLink.HOST and m.size() >= 3 and m[1] is int and m[2] is Array \
					and not (m[2] as Array).is_empty() and m[2][0] is int and not int(m[2][0]) in [Msg.FWD, Msg.FWD_IN]:
				_on_received(int(m[1]), m[2])
		Msg.FIGHT:
			if m.size() >= 2 and m[1] is Array:
				fights.take(from, m[1])
		Msg.PARTY:
			if m.size() >= 2 and m[1] is Array:
				party.take(from, m[1])
		Msg.SCORE:
			if m.size() >= 2 and m[1] is Array:
				score.take(from, m[1])
		Msg.TUNING:
			tuning.take(from, m)
		Msg.BOSS:
			if from == authority() and not runs_here() and m.size() >= 7 and m[1] is int and int(m[1]) == place():
				_take_boss(m)
		Msg.BOSS_HIT:   # [place, kind (hit/punch/hook/parry), damage, where, extra, their weapon]
			if runs_here() and names.has(from) and m.size() >= 7 and m[1] is int and int(m[1]) == place() and m[2] is String \
					and (m[3] is float or m[3] is int) and m[4] is Vector3 and m[5] is int and m[6] is String and is_finite(float(m[3])):
				var b := get_tree().get_first_node_in_group("boss") as BossBase
				if b != null and not b.net_copy:
					boss_hits_applied += 1
					b.hit_by = _stand_in_of(from)
					b.hit_tool = String(m[6]).left(20)
					var amount := clampf(float(m[3]), 0.0, 2000.0)
					match String(m[2]):
						"punch":
							b.take_punch(amount, m[4])
						"hook":
							b.take_hook_punch(amount, m[4])
						"parry":
							b.take_parry_hit(amount, m[4], clampi(int(m[5]), 0, 9))
						"slam":
							Combat.strike(b, &"slam", amount, m[4])
						_:
							b.take_hit(amount, m[4])
					if is_instance_valid(b):
						b.hit_by = null
						b.hit_tool = ""
		Msg.PROP_HIT:   # [place, key, part id, kind, damage, where, extra, weapon]
			if runs_here() and names.has(from) and m.size() >= 9 and m[1] is int and int(m[1]) == place() and m[3] is int and m[4] is String \
					and (m[5] is float or m[5] is int) and m[6] is Vector3 and m[7] is int and m[8] is String and is_finite(float(m[5])):
				var lk := _look_of(m[2])
				if lk != null and not lk.copy and lk.props.has(int(m[3])):
					var t: Variant = lk.nodes[int(m[3])]
					var b := get_tree().get_first_node_in_group("boss") as BossBase
					if t != null and is_instance_valid(t) and b != null:
						b.hit_by = _stand_in_of(from)
						b.hit_tool = String(m[8]).left(20)
						boss_hits_applied += 1
						Combat.strike(t, StringName(String(m[4]).left(8)), clampf(float(m[5]), 0.0, 2000.0), m[6], clampi(int(m[7]), 0, 9))
						if is_instance_valid(b):
							b.hit_by = null
							b.hit_tool = ""
		Msg.LOOK_NEW:   # the runner -> the fight: [place, key, part id, how to build it]
			if from == authority() and not runs_here() and m.size() >= 5 and m[1] is int and int(m[1]) == place() and m[3] is int and m[4] is Dictionary:
				var lk := _look_of(m[2])
				if lk != null:
					lk.make(int(m[3]), m[4])
		Msg.LOOK_GONE:  # [place, key, part id]
			if from == authority() and not runs_here() and m.size() >= 4 and m[1] is int and int(m[1]) == place() and m[3] is int:
				var lk := _look_of(m[2])
				if lk != null:
					lk.drop(int(m[3]))
		Msg.LOOK_ASK:   # a copy just came: [place, key]: every part made so far, to them
			if runs_here() and names.has(from) and m.size() >= 3 and m[1] is int and int(m[1]) == place():
				var lk := _look_of(m[2])
				if lk != null and not lk.copy:
					for id: int in lk.specs:
						send_to(from, [Msg.LOOK_NEW, place(), m[2], id, lk.specs[id]])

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
	link.send(id, [Msg.RULES] + _rules_now())
	tuning.send_to(id)
	link.send(id, [Msg.SKY, Skies.sync_state()])
	link.send(NetLink.ALL, [Msg.NAMES, names])


# ---------------------------------------------------------------- where everyone is

## Your player as bytes: your clock, where you are and look, how you move (F_* flags, and
## RemotePlayer.G_* in flags2), what you hold, where your grapple rope ends (or null), and the
## item you're using (Items.number_of: 0 = none), your health (0..1: partners see it), and how
## far through a reload you are (0..1; -1: not reloading), so everyone sees your gun's reload.
static func pack_state(mode: int, pos: Vector3, yaw: float, pitch: float, flags: int, flags2 := 0, weapon := 0, rope: Variant = null, item := 0, health := 1.0, reload := -1.0) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_double(NetTracks.now())
	out.put_u16(mode)
	out.put_float(pos.x)
	out.put_float(pos.y)
	out.put_float(pos.z)
	out.put_u16(int(wrapf(yaw, 0.0, TAU) / TAU * 65535.0))
	out.put_half(pitch)
	var has_rope := rope is Vector3
	out.put_u8((flags | F_ROPE) if has_rope else (flags & ~F_ROPE))
	out.put_u16(flags2)
	out.put_u8(weapon)
	out.put_u8(item)
	out.put_u8(clampi(int(round(health * 255.0)), 0, 255))
	out.put_u8(0 if reload < 0.0 else 1 + clampi(int(round(reload * 254.0)), 0, 254))   # (0: not reloading)
	if has_rope:
		out.put_float((rope as Vector3).x)
		out.put_float((rope as Vector3).y)
		out.put_float((rope as Vector3).z)
	return out.data_array


## Bytes -> [sender time, pos, yaw, pitch, mode, flags, flags2, weapon, rope or null, item, health 0..1,
## reload 0..1 or -1], or []
## if they don't read right.
static func unpack_state(bytes: PackedByteArray) -> Array:
	if bytes.size() != STATE_SIZE and bytes.size() != STATE_SIZE + 12:
		return []
	var input := StreamPeerBuffer.new()
	input.data_array = bytes
	var sent := input.get_double()
	var mode := input.get_u16()
	var pos := Vector3(input.get_float(), input.get_float(), input.get_float())
	var yaw := input.get_u16() / 65535.0 * TAU
	var pitch := input.get_half()
	var flags := input.get_u8()
	var flags2 := input.get_u16()
	var weapon := input.get_u8()
	var item := input.get_u8()
	var health := input.get_u8() / 255.0
	var rb := input.get_u8()
	var reload := -1.0 if rb == 0 else (rb - 1) / 254.0
	var rope: Variant = null
	if flags & F_ROPE:
		if bytes.size() != STATE_SIZE + 12:
			return []
		rope = Vector3(input.get_float(), input.get_float(), input.get_float())
		if not (rope as Vector3).is_finite():
			return []
	if not pos.is_finite() or not is_finite(pitch) or (weapon >= Weapons.count() and weapon != NO_WEAPON) or item > Items.KINDS.size():
		return []
	return [sent, pos, yaw, pitch, mode, flags, flags2, weapon, rope, item, health, reload]


## The weapon number sent while your hands are empty (a loadout with nothing in it).
const NO_WEAPON := 255


## Your player's update, as sent (where you are, how you move, what you hold and use).
static func state_of(p: Player, mode: int) -> PackedByteArray:
	var fl := player_flags(p)
	var rope: Variant = p.grapple.rope_end() if p.grapple != null and p.grapple.is_busy() else null
	return pack_state(mode, p.global_position, p.rotation.y, p.head.rotation.x, fl[0], fl[1],
		(NO_WEAPON if p.arsenal.bare() else p.arsenal.weapon) if p.gun != null else 0, rope, Items.number_of(p.items.busy()) if p.items != null else 0, p.health / maxf(p.max_health, 1.0),
		p.gun.reload_progress if p.gun != null and p.gun.reloading else -1.0)


## How your player moves now, as the frame's flags: [flags, flags2].
static func player_flags(p: Player) -> Array:
	var f := 0
	if p.is_low():
		f |= F_LOW
	if p.sliding:
		f |= F_SLIDE
	if p.is_on_floor():
		f |= F_FLOOR
	if p.wallrun.active():
		f |= F_WALLRUN
		if p.wallrun.wall_normal.dot(p.global_basis.x) > 0.0:   # the wall pushes you right: it's on your left
			f |= F_WALL_LEFT
	if p.is_dashing():
		f |= F_DASH
	if p.gun != null and p.gun.aim_amount > 0.5:
		f |= F_AIM
	var g := 0
	if p.gun != null and p.gun.charging:
		g |= RemotePlayer.G_CHARGE
	if p.sword != null and p.sword.guarding:
		g |= RemotePlayer.G_GUARD
	if p.sprinting:
		g |= RemotePlayer.G_SPRINT
	if p.mantle.active():
		g |= RemotePlayer.G_MANTLE
	if Net.death.dead:   # (online in the hub: dead, coming back soon; nobody can hit you)
		g |= RemotePlayer.G_DEAD
	elif p.health <= 0.0:
		g |= RemotePlayer.G_DOWN
	if Net.death.protected():
		g |= RemotePlayer.G_SAFE
	if p.stagger_left > 0.0:
		g |= RemotePlayer.G_STAGGER
	if p.conditions != null:   # (what friends see on you: burning, wet...)
		g |= p.conditions.net_bits() << RemotePlayer.G_COND_SHIFT
	for i in p.get_slide_collision_count():   # standing on the boss (ARGOSY's deck)
		var c := p.get_slide_collision(i)
		if c.get_normal().y > 0.5 and BossBase.part_of_boss(c.get_collider()):
			g |= RemotePlayer.G_ON_BOSS
			break
	if p.grapple != null and p.grapple.state == Grapple.HOOKED and BossBase.part_of_boss(p.grapple._target):
		g |= RemotePlayer.G_ROPE_BOSS
	return [f, g]


func _process(delta: float) -> void:
	if not online():
		return
	tracks.delay = smoothing
	_bind_player()
	_hold_player()
	_flush_shots()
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
	if runs_here():
		_send_new_shots()
		_send_foes()
		_send_boss()
	else:
		_draw_foes()
		_draw_boss()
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
	var bytes := state_of(p, place())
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
		r.place(f)
		_stand_in(r, runs_here())
		r.set_hittable(ff and party.can_hit(id) and not r.out_of_it())
		r.set_partner(party.partner(id))


## Where this place runs on your game, its enemies and boss chase and hit your friends
## through a stand-in at each one's figure (FriendTarget); elsewhere they have none.
func _stand_in(r: RemotePlayer, on: bool) -> void:
	var t: FriendTarget = null
	for c: Node in r.get_children():
		if c is FriendTarget and not c.is_queued_for_deletion():
			t = c
	if on and t == null:
		t = FriendTarget.new()
		t.friend = r
		r.add_child(t)
	elif not on and t != null:
		t.queue_free()


# ---------------------------------------------------------------- friendly fire

## Can your weapons hurt other players here? The host's switches decide (boss fights have their own;
## partners: NetParty.can_hit, the party switch).
func friendly_fire_here() -> bool:
	var rules: Array = [friendly_fire, friendly_fire_bosses] if state == State.HOSTING else _rules
	if not bool(rules[0]):
		return false
	return bool(rules[1]) or get_tree().get_first_node_in_group("boss") == null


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


const _STREAMS := [Msg.STATE, Msg.FOES, Msg.BOSS, Msg.NPCS]


## Host: pass a message on (Msg.FWD).
func _forward(from: int, to: int, inner: Array) -> void:
	if inner.is_empty() or not inner[0] is int or int(inner[0]) in [Msg.FWD, Msg.FWD_IN, Msg.HELLO, Msg.WELCOME, Msg.REFUSE, Msg.NAMES, Msg.RULES, Msg.SKY, Msg.TUNING]:
		return
	var reliable := not int(inner[0]) in _STREAMS
	if to == NetLink.ALL:
		_on_received(from, inner)
		link.send(-from, [Msg.FWD_IN, from, inner], reliable)
	elif to == NetLink.HOST:
		_on_received(from, inner)
	elif names.has(to):
		link.send(to, [Msg.FWD_IN, from, inner], reliable)


# ---------------------------------------------------------------- the boss (a fight together)

const BOSS_RATE := 20.0   ## boss updates a second (the fight's runner)
var boss_hits_applied := 0   ## (tests) friends' hits on the boss or its things taken here (runner)
var boss_seen := 0           ## (tests) boss updates drawn here (a copy)
var fight_run: Array = []    ## (copy) the runner's fight: [state, countdown left, clock] (Run follows it)
var fights_won := 0           ## (tests) bosses beaten here in a fight together
var fights_lost := 0          ## (tests) fights together lost here
var _next_boss := 0


## Your hit on a copy of the boss: to the fight's runner, who takes it the same way
## (kind: hit, punch, hook, parry; extra: a parried shot's strength; tool: your weapon).
func hit_boss(kind: String, amount: float, at: Vector3, extra := 0, tool := "other") -> void:
	if online() and not runs_here():
		send_to(authority(), [Msg.BOSS_HIT, place(), kind, amount, at, extra, tool])


## Your hit on a copy of one of a boss's props (a blob, a drone): to the runner, who takes it.
func hit_prop(key: String, id: int, kind: String, amount: float, at: Vector3, extra := 0, tool := "") -> void:
	if online() and not runs_here():
		if tool == "":
			tool = BossBase.tool_of(Players.local())
		send_to(authority(), [Msg.PROP_HIT, place(), key, id, kind, amount, at, extra, tool])


## Runner: the boss, its look and the fight's clock for everyone in the fight.
func _send_boss() -> void:
	if not fights.in_fight():
		return
	var b := get_tree().get_first_node_in_group("boss") as BossBase
	var run := get_tree().get_first_node_in_group("run") as Run
	if b == null or b.net_copy or run == null:
		return
	var lk := b.look
	if lk != null and names.size() >= 2:   # parts made or gone: at once, reliably
		for p: Array in lk.flush_new():
			send_all([Msg.LOOK_NEW, place(), "boss", p[0], p[1]])
		for id: int in lk.gone_parts:
			send_all([Msg.LOOK_GONE, place(), "boss", id])
	if lk != null:
		lk.gone_parts.clear()
	if names.size() < 2:
		return
	var now := Time.get_ticks_msec()
	if now < _next_boss:
		return
	_next_boss = now + int(1000.0 / BOSS_RATE)
	send_all([Msg.BOSS, place(), NetTracks.now(), int(run.state), run.warmup_left, run.time, b.net_state(),
		lk.pack() if lk != null else PackedFloat32Array(), lk.pack_props() if lk != null else []], false)


var _asked_look := 0   ## (copy) the fight we asked the runner's look parts for


func _take_boss(m: Array) -> void:
	if not m[2] is float or not m[6] is PackedFloat32Array or (m[6] as PackedFloat32Array).size() < BossBase.NET_BASE:
		return
	fight_run = [int(m[3]), float(m[4]), float(m[5])]
	var a: PackedFloat32Array = m[6]
	var at := Vector3(a[0], a[1], a[2])
	if not at.is_finite():
		return
	var frame: Array = [float(m[2]), at, a[3], 0.0]
	for i in range(4, a.size()):
		frame.append(a[i])
	tracks.file("boss", &"boss", frame)
	var lk := _look_of("boss")
	if lk != null and lk.copy:
		if m.size() >= 8 and m[7] is PackedFloat32Array:
			lk.take(m[7])
		if m.size() >= 9 and m[8] is Array:
			lk.take_props(m[8])
		if _asked_look != place():   # just came in: what was made before we were here
			_asked_look = place()
			send_to(authority(), [Msg.LOOK_ASK, place(), "boss"])


## The look of something here by its key ("boss"; enemies later).
func _look_of(key: Variant) -> NetLook:
	if key is String and key == "boss":
		var b := get_tree().get_first_node_in_group("boss") as BossBase
		return b.look if b != null else null
	return null


## Host and runner: the stand-in of a friend (what enemies and bosses chase and hit).
func _stand_in_of(peer: int) -> Node3D:
	var r: Variant = remotes.get(peer)
	if r == null or not is_instance_valid(r):
		return null
	for c: Node in (r as Node).get_children():
		if c is FriendTarget and not c.is_queued_for_deletion():
			return c
	return null


## Copy: the boss where the runner had it a moment ago.
func _draw_boss() -> void:
	if not fights.follower():
		if not fight_run.is_empty():
			fight_run = []
			tracks.forget("boss")
		return
	var b := get_tree().get_first_node_in_group("boss") as BossBase
	if b == null or not b.net_copy:
		return
	var f := tracks.sample("boss", &"boss")
	if not f.is_empty():
		boss_seen += 1
		b.net_apply(f)


# ---------------------------------------------------------------- pausing

var _held := false   ## online: a menu or a talk is up. The world goes on; only your player waits.


## Menus and talks pause through here. Offline the game stops. Online it can't (the world is
## shared): your player stands still and takes no input, the rest goes on.
func set_paused(on: bool) -> void:
	if not online():
		_held = false
		get_tree().paused = on
		return
	get_tree().paused = false
	_held = on
	_hold_player()


## Is a menu or a talk holding the game (offline: paused; online: your player waits)?
func is_paused() -> bool:
	return _held if online() else get_tree().paused


func _hold_player() -> void:
	var me := Players.local()
	if me != null:
		var hold := _held or (me.health <= 0.0 and not me.crawling)   # (paused online, or out: lying where you fell; down in a fight you crawl: Player.crawling)
		var mode := Node.PROCESS_MODE_DISABLED if hold and online() else Node.PROCESS_MODE_INHERIT
		if me.process_mode != mode:
			me.process_mode = mode
			if hold:
				me.velocity = Vector3.ZERO


# ---------------------------------------------------------------- the enemies (shared)
# The host's game runs every enemy (Encounters, their thinking, their shots). Friends see
# copies: puppets placed from the host's snapshots (FOES, 20 a second), and copies of their
# shots and shells that fly the same way but hurt nobody. Your hits on a copy show at once
# and go to the host, which applies them. Enemies chase and hit friends through stand-ins
# (FriendTarget); those hits go to the friend's game. An enemy's effects and sounds made on
# the host show on friends' screens too (Fx.mirror).

const FOE_RATE := 20.0   ## enemy snapshots a second
const FOE_DEAD := 1


## Which kind an enemy is (its number in Foes.all()), or -1.
static func foe_kind(e: Node) -> int:
	return Foes.number_of(e)


## Every enemy as bytes: [clock, place] then each one's id, kind, where, facing, dead?,
## health left, glow and its kind's extra numbers (net_status, net_extra: the Foes contract).
static func pack_foes(mode: int, list: Array) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_double(NetTracks.now())
	out.put_u16(mode)
	out.put_u8(mini(list.size(), 255))
	for i in mini(list.size(), 255):
		var e: Node3D = list[i]
		out.put_u16(int(e.get("net_id")))
		out.put_u8(foe_kind(e))
		var at := e.global_position
		out.put_float(at.x)
		out.put_float(at.y)
		out.put_float(at.z)
		out.put_u16(int(wrapf(e.rotation.y, 0.0, TAU) / TAU * 65535.0))
		var st: Vector3 = e.call("net_status")
		out.put_u8(FOE_DEAD if st.x > 0.5 else 0)
		out.put_u8(clampi(int(round(st.y * 255.0)), 0, 255))
		out.put_u8(clampi(int(round(st.z * 255.0)), 0, 255))
		var extra: PackedFloat32Array = e.call("net_extra")
		out.put_u8(mini(extra.size(), 32))
		for k in mini(extra.size(), 32):
			out.put_float(extra[k])
	return out.data_array


## Bytes -> {sent, mode, foes: [[id, kind, pos, yaw, flags, health 0..1, glow 0..1, extra]]}, or {}.
static func unpack_foes(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 11:
		return {}
	var input := StreamPeerBuffer.new()
	input.data_array = bytes
	var out := {sent = input.get_double(), mode = input.get_u16(), foes = []}
	for i in input.get_u8():
		if input.get_available_bytes() < 21:
			return {}
		var id := input.get_u16()
		var kind := input.get_u8()
		var pos := Vector3(input.get_float(), input.get_float(), input.get_float())
		var yaw := input.get_u16() / 65535.0 * TAU
		var flags := input.get_u8()
		var hp := input.get_u8() / 255.0
		var glow := input.get_u8() / 255.0
		var n := input.get_u8()
		if input.get_available_bytes() < n * 4 or kind >= Foes.count() or not pos.is_finite():
			return {}
		var extra := PackedFloat32Array()
		for k in n:
			extra.append(input.get_float())
		(out.foes as Array).append([id, kind, pos, yaw, flags, hp, glow, extra])
	return out


## Host: every enemy in this place, numbered the same for everyone, 20 times a second.
func _send_foes() -> void:
	var list: Array = []
	for e: Node in get_tree().get_nodes_in_group("foes"):
		if not e.is_inside_tree() or e.is_queued_for_deletion() or foe_kind(e) < 0:
			continue
		if int(e.get("net_id")) == 0:
			e.set("net_id", _next_foe_id)
			foes[_next_foe_id] = e
			_next_foe_id = _next_foe_id % 65000 + 1
		list.append(e)
	for id: int in foes.keys():
		if not is_instance_valid(foes[id]):
			foes.erase(id)
	if names.size() < 2:
		return
	var now := Time.get_ticks_msec()
	if now < _next_foes:
		return
	_next_foes = now + int(1000.0 / FOE_RATE)
	send_all([Msg.FOES, pack_foes(place(), list)], false)


## Friend: the host's enemies now. Copies appear, follow and go with them.
func _take_foes(bytes: PackedByteArray) -> void:
	var snap := unpack_foes(bytes)
	if snap.is_empty():
		return
	_foe_mode = int(snap.mode)
	var me := Players.local()
	if me == null or _foe_mode != place():
		_clear_foes()
		return
	var seen := {}
	for f: Array in snap.foes:
		var id := int(f[0])
		seen[id] = true
		var e: Variant = foes.get(id)
		if e == null or not is_instance_valid(e) or foe_kind(e) != int(f[1]):
			if e != null and is_instance_valid(e):
				(e as Node).queue_free()
			e = _make_puppet(int(f[1]), f[2], float(f[3]), me.get_parent())
			(e as Node).set("net_id", id)
			foes[id] = e
		tracks.file("e%d" % id, &"host", [float(snap.sent), f[2], f[3], 0.0, f[4], f[5], f[6], f[7]])
	for id: int in foes.keys():
		if not seen.has(id):
			if is_instance_valid(foes[id]):
				(foes[id] as Node).queue_free()
			foes.erase(id)
			tracks.forget("e%d" % id)


## A copy of one of the host's enemies: the same body, but it doesn't think.
func _make_puppet(kind: int, at: Vector3, yaw: float, parent: Node) -> Node3D:
	var e := Foes.def(kind).make()
	e.set("puppet", true)
	if "respawns" in e:
		e.set("respawns", false)
	e.position = at
	e.rotation.y = yaw
	parent.add_child(e)
	var sense: Variant = e.get("sense")   # (copies don't dodge your attacks: the host's enemy does)
	if sense is Node and is_instance_valid(sense):
		(sense as Node).queue_free()
	return e


## Friend: every copy where the host had it `smoothing` seconds ago, as it stood then.
func _draw_foes() -> void:
	for id: int in foes.keys():
		var e: Variant = foes[id]
		if e == null or not is_instance_valid(e) or not (e as Node).is_inside_tree():
			foes.erase(id)
			continue
		var f := tracks.sample("e%d" % id, &"host")
		if f.is_empty():
			continue
		var n := e as Node3D
		n.global_position = f[1]
		n.rotation.y = float(f[2])
		n.call("net_apply", int(f[4]) & FOE_DEAD != 0, float(f[5]), float(f[6]))
		n.call("net_show", f[7])


func _clear_foes() -> void:
	for id: int in foes.keys():
		if is_instance_valid(foes[id]) and bool((foes[id] as Node).get("puppet")):   # (never the host's real ones)
			(foes[id] as Node).queue_free()
	foes.clear()


## Friend: your hit on a copy goes to the host (Critter.take_hit).
func hit_enemy(id: int, amount: float, at: Vector3, head := 1.0) -> void:
	if online() and not runs_here():
		send_to(authority(), [Msg.FOE_HIT, id, amount, at, head])


## Your hook punch staggered an enemy whose game is the host's: it staggers there too.
func stagger_enemy(id: int, time: float, from: Vector3) -> void:
	if online() and not runs_here():
		send_to(authority(), [Msg.FOE_STAGGER, id, time, from])


## The place's runner: an enemy or the boss hit a friend's stand-in (FriendTarget): their game takes it.
func enemy_hit(peer: int, amount: float, push_dir: Vector3, source: String, launch := Vector3.ZERO) -> void:
	if runs_here() and names.has(peer):
		send_to(peer, [Msg.FOE_HURT, amount, push_dir, source, launch])


## Host: an effect or sound an enemy made, for friends' screens (Fx.mirror).
func mirror_fx(kind: String, args: Array) -> void:
	if runs_here() and names.size() >= 2:
		send_all([Msg.FX, place(), kind, args])


func _show_fx(kind: String, a: Array) -> void:
	if a.is_empty() or not (a[0] is Vector3 or a[0] is String):
		return
	fx_shown += 1
	match kind:
		"foe_stagger":   # [enemy id, seconds]: the host's enemy reels (Critter.stagger)
			var e: Variant = foes.get(int(String(a[0]))) if a.size() >= 2 and String(a[0]).is_valid_int() else null
			if e is Node3D and is_instance_valid(e) and (e as Node).has_method("show_stagger"):
				(e as Node).call("show_stagger", float(a[1]))
				staggers_seen += 1
		"impact":
			if a.size() >= 3 and a[1] is Color:
				Fx.impact(a[0], a[1], float(a[2]))
		"sky":   # [what, ...]: a boss's warning on the sky (Skies.flare / strike)
			if a[0] == "flare" and a.size() >= 4 and a[1] is Color:
				Skies.flare(a[1], clampf(float(a[2]), 0.0, 10.0), clampf(float(a[3]), 0.0, 3.0), a.size() >= 5 and a[4] is bool and a[4])
			elif a[0] == "strike" and a.size() >= 2:
				Skies.strike(clampf(float(a[1]), 0.0, 1.5))
		"tracer":
			if a.size() >= 5 and a[1] is Vector3 and a[2] is Color:
				Fx.tracer(a[0], a[1], a[2], float(a[3]), float(a[4]))
		"explosion":
			if a.size() >= 3 and a[2] is Color:
				Fx.explosion(a[0], float(a[1]), a[2])
		"shockwave":
			if a.size() >= 3 and a[2] is Color:
				Fx.shockwave(a[0], float(a[1]), a[2])
		"sound":
			if a.size() >= 4 and a[0] is String and a[1] is Vector3:
				Sfx.play(a[0], a[1], float(a[2]), float(a[3]))


# The enemies' shots and shells: the host sends each one as it's fired; friends fly a copy.

func _on_node_added(n: Node) -> void:
	if runs_here() and (n is Projectile or n is MortarShell or n is ShockRing) and not bool(n.get("cosmetic")):
		_new_shots.append(n as Node3D)


func _send_new_shots() -> void:
	for n: Node3D in _new_shots:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var id := _next_shot_id
		_next_shot_id = _next_shot_id % 2000000000 + 1
		n.set("net_id", id)
		shots[id] = n
		n.tree_exiting.connect(func() -> void:
			shots.erase(id)
			if runs_here():
				send_all([Msg.SHOT_GONE, id]))
		if names.size() < 2:
			continue
		if n is Projectile:
			var p := n as Projectile
			p.parried_shot.connect(func() -> void:
				if runs_here():
					send_all([Msg.PARRY, id, p.velocity]))
			send_all([Msg.SHOT, id, place(), 0, p.global_position, p.velocity, p.radius, p.gold, 0.0, 0.0, 0.0, Vector3.ZERO])
		elif n is ShockRing:
			var r := n as ShockRing
			send_all([Msg.SHOT, id, place(), 2, r.global_position, Vector3(r.speed, r.height, r.max_radius), r.radius, false, 0.0, 0.0, 0.0, Vector3.ZERO])
		else:
			var s := n as MortarShell
			send_all([Msg.SHOT, id, place(), 1, s.global_position, s.velocity, 0.32, false, s.gravity, s.flight_time, s.blast_radius, s.landing()])
	_new_shots.clear()


## Friend: a copy of the host's shot or shell, flying the same way.
func _copy_shot(m: Array) -> void:
	var me := Players.local()
	if me == null or not m[1] is int or int(m[2]) != place() or not m[4] is Vector3 or not m[5] is Vector3 \
			or not (m[4] as Vector3).is_finite() or not (m[5] as Vector3).is_finite():
		return
	var id := int(m[1])
	var n: Node3D
	if int(m[3]) == 0:
		var p := Projectile.new()
		p.cosmetic = true
		p.velocity = m[5]
		p.radius = clampf(float(m[6]), 0.05, 5.0)
		p.gold = bool(m[7])
		n = p
	elif int(m[3]) == 2:
		var r := ShockRing.new()
		r.cosmetic = true
		var v: Vector3 = m[5]
		r.speed = clampf(v.x, 0.0, 200.0)
		r.height = clampf(v.y, 0.05, 20.0)
		r.max_radius = clampf(v.z, 1.0, 300.0)
		r.radius = clampf(float(m[6]), 0.0, 300.0)
		n = r
	else:
		var s := MortarShell.new()
		s.cosmetic = true
		s.velocity = m[5]
		s.gravity = float(m[8])
		s.flight_time = float(m[9])
		s.blast_radius = clampf(float(m[10]), 0.5, 20.0)
		n = s
	n.set("net_id", id)
	me.get_parent().add_child(n)
	n.global_position = m[4]
	shots_copied += 1
	if n is MortarShell and m[11] is Vector3:
		(n as MortarShell).mark(m[11])
	shots[id] = n
	n.tree_exiting.connect(func() -> void: shots.erase(id))


## Friend: you parried a copy: ask the host to parry the real one.
func parry_shot(id: int, direction: Vector3, speed_mult: float, damage_mult: float) -> void:
	if online() and not runs_here():
		send_to(authority(), [Msg.PARRY, id, direction, speed_mult, damage_mult])


# ---------------------------------------------------------------- your moves, for the others

## Hook into your player's moves once per scene (a new scene = a new player).
func _bind_player() -> void:
	var p := Players.local()
	if p == null or p == _bound:
		return
	_bound = p
	p.jumped.connect(func() -> void: send_event("jump", []))
	p.double_jumped.connect(func() -> void: send_event("double_jump", [p.global_position]))
	if p.abilities != null:   # every move: what it wants friends to see (Ability.net_event -> its show_remote there)
		for a: Ability in p.abilities.all():
			var aid := String(a.id)
			a.net_event.connect(func(kind: String, args: Array) -> void: send_event("ability", [aid, kind] + args))
	if p.gun != null:
		p.gun.shot.connect(func(_from: Vector3, to: Vector3, t: bool, w: bool) -> void:
			_shot_weapon = p.arsenal.weapon
			_shot_charge = p.gun.charge
			_shot_boosted = p.gun.last_boosted
			_shot_kinds.append(2 if t else (1 if w else 0))
			_shot_ends.append(to))
	if p.sword != null:
		p.sword.swung.connect(func(step: int, power: float) -> void: send_event("swing", [step, power]))
		p.sword.block_landed.connect(func(kind: String, _left: float) -> void: send_event("block", [kind]))   # (the shooter hears they hit a guard)
		p.sword.blocked.connect(func(perfect: bool) -> void:
			if perfect:
				send_event("block", ["perfect"]))
		p.sword.guard_broken.connect(func() -> void: send_event("guard_break", []))
	if p.swinger != null:   # (a swung weapon: friends play the same swing on their copy of you)
		p.swinger.swung.connect(func(slot: int, id: StringName) -> void: send_event("move", [slot, String(id)]))
	if p.melee != null:
		p.melee.punched.connect(func() -> void: send_event("punch", []))
	if p.items != null:   # every item: what it wants friends to see (Item.net_event -> its show_remote there)
		for it: Item in p.items.all():
			var id := String(it.id)
			it.net_event.connect(func(kind: String, args: Array) -> void: send_event("item", [id, kind] + args))
	if p.grapple != null:
		p.grapple.fired.connect(func() -> void: send_event("hook_fire", []))
		p.grapple.attached.connect(func(_d: float) -> void: send_event("hook_hit", []))


## One shot's rays (all a shotgun's pellets) go out as one message.
func _flush_shots() -> void:
	if _shot_ends.is_empty():
		return
	var ends := _shot_ends
	var kinds := _shot_kinds
	_shot_ends = PackedVector3Array()
	_shot_kinds = PackedByteArray()
	if ends.size() > 32:
		ends = ends.slice(0, 32)
		kinds = kinds.slice(0, 32)
	send_event("shot", [_shot_weapon, ends, _shot_charge, kinds, _shot_boosted])


## Tell everyone else about a move of yours.
func send_event(kind: String, args: Array) -> void:
	if not online() or names.size() < 2:
		return
	if state == State.HOSTING:
		link.send(NetLink.ALL, [Msg.EVENT, kind, args, NetLink.HOST])
	else:
		link.send(NetLink.HOST, [Msg.EVENT, kind, args])


## A friend's move: their body plays it and the effects happen where they are.
func _show_event(whose: int, kind: String, args: Array) -> void:
	var r: RemotePlayer = remotes.get(whose)
	if r == null or not is_instance_valid(r) or not r.visible:
		return   # not here (another place, or not seen yet)
	var at := r.global_position + Vector3.UP
	events_shown += 1
	match kind:
		"shot":
			if args.size() < 3 or not args[1] is PackedVector3Array:
				return
			var d := Weapons.def(int(args[0]))
			if d == null or d.kind != WeaponDef.Kind.GUN:   # (tracers are the Gun's; other weapons send their own)
				return
			var charge := clampf(float(args[2]), 0.0, 1.0)
			var kinds: PackedByteArray = args[3] if args.size() >= 4 and args[3] is PackedByteArray else PackedByteArray()
			var boosted: bool = args.size() >= 5 and args[4] is bool and args[4]
			r.act("kick")
			r.fired()
			var ends: PackedVector3Array = args[1]
			for i in ends.size():   # (the same effects their game made: Gun._fire_ray)
				var end := ends[i]
				if not end.is_finite() or end.distance_to(r.global_position) > 600.0:
					continue
				if d.beam_by_charge:
					Fx.tracer(r.muzzle(), end, d.shot_color, 1.0 + charge * 3.0, 0.25)
				else:
					Gun.draw_tracer(r.muzzle(), end, d.stats, Color(1.0, 0.55, 0.15) if boosted else d.shot_color, d.tracer_width, d.tracer_time)   # (bent like theirs: the host's drop numbers)
				var k := int(kinds[i]) if i < kinds.size() else 1
				if k == 2:   # (hit something)
					Fx.impact(end, Color(1.0, 0.85, 0.4), 1.5 if d.stats == null or d.stats.pellets <= 1 else 0.8)
				elif k == 1:   # (the world: a spark and a bullet hole)
					Fx.impact(end)
					var n: Variant = _surface_normal(r.eye(), end)
					if n is Vector3:
						Fx.bullet_hole(end, n)
			Sfx.play_shot(d, charge, at)
		"your_shot":   # [shot file, from, velocity, speed]: a projectile of theirs (KitShot.fire_yours): the same one flies here, hurting nobody
			if args.size() < 4 or not args[0] is String or not args[1] is Vector3 or not args[2] is Vector3:
				return
			var path := String(args[0])
			if not path.begins_with("res://resources/") or not path.ends_with(".tres") or not ResourceLoader.exists(path):
				return
			var sd := load(path) as ShotDef
			var from: Vector3 = args[1]
			var vel: Vector3 = args[2]
			if sd == null or not from.is_finite() or not vel.is_finite() or vel.length() > 2000.0 or from.distance_to(r.global_position) > 30.0:
				return
			r.act("kick")
			var copy := KitShot.show_theirs(sd, r.get_parent(), from, vel, clampf(float(args[3]), 0.05, 20.0))
			shots_copied += 1
			if copy != null and sd.returns_after > 0.0:   # (a boomerang: it flies back to their figure, and their recall turns it)
				copy.shooter = r
				_thrown[whose] = copy
				r.thrown = copy
		"recall":   # []: their boomerang turns round now
			var back: Variant = _thrown.get(whose)
			if back != null and is_instance_valid(back):
				(back as KitShot).come_back()
		"swing":
			var power := float(args[1]) if args.size() >= 2 else 1.0
			r.act("swing", power, int(args[0]) if args.size() >= 1 else 0)
			Sfx.play("swing", at, clampf(0.7 + power * 0.25, 0.6, 1.3))
		"move":   # [slot, swing id]: a swung weapon's swing (the hammer, the whip): their copy plays it
			if args.size() >= 2 and args[0] is int and args[1] is String:
				r.play_move(int(args[0]), StringName(args[1]))
		"punch":
			r.act("punch")
			Sfx.play("punch", at)
		"block":   # [shot / cut / heavy / perfect]: their guard took a hit: its sound and a spark on the blade
			var what := String(args[0]) if args.size() >= 1 and args[0] is String else ""
			if what in ["shot", "cut", "heavy", "perfect"]:
				Sfx.play("parry" if what == "perfect" else "block_" + what, at)
				Fx.impact(r.eye() + r.look() * 0.6 + Vector3.DOWN * 0.35, Color(1.0, 0.95, 0.6) if what == "perfect" else Color(0.6, 0.9, 1.0), 1.2 if what == "perfect" else 0.7)
				blocks_seen += 1
		"guard_break":   # their guard broke: the crack, and a burst of sparks
			Sfx.play("guard_break", at)
			Fx.impact(r.eye() + r.look() * 0.6 + Vector3.DOWN * 0.35, Color(1.0, 0.35, 0.2), 1.8)
			blocks_seen += 1
		"item":   # [item id, what, ...]: the item plays it (Item.show_remote)
			if args.size() >= 2 and args[0] is String and args[1] is String:
				Items.show_remote(StringName(args[0]), args[1], args.slice(2), r, at)
				items_shown += 1
		"jump":
			Sfx.play("jump", at, 0.8)
		"double_jump":
			Fx.shockwave(r.global_position, 1.2, Color(0.75, 0.95, 1.0))
			Sfx.play("jump", at, 0.7, 1.45)
		"ability":   # [ability id, what, ...]: the move plays it (Ability.show_remote)
			if args.size() >= 2 and args[0] is String and args[1] is String:
				Abilities.show_remote(StringName(args[0]), args[1], args.slice(2), r, at)
				abilities_shown += 1
		"hook_fire":
			Sfx.play("hook_fire", at)
		"hook_hit":
			Sfx.play("hook_hit", at)
		"rope":   # [what, who, ...]: a rope between friends (NetRope)
			rope.on_event(whose, args)
		"boss_kill":   # [who]: the fight's runner says who landed the boss's last hit
			if args.size() >= 1 and args[0] is int:
				show_finisher(args[0])


## Who finished the boss off (peer id): the kill moment and the end screen say so.
func show_finisher(who: int) -> void:
	Fx.kill_moment.set_finished_by("you" if who == _my_id() else String(names.get(who, "a friend")))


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
	return "state=%s names=%s seen=%s scene=%s lag=%d loss=%s shown=%d taken=%d hit_numbers=%d foes=%d applied=%d foe_taken=%d fx=%d copied=%d npc_said=%d npc_talks=%d npc_hits=%d invites=%d pulled=%d partners=%d party_invites=%d party_joins=%d party_taken=%d kills=%d deaths=%d assists=%d feed=%d kill_weapon=%s respawns=%d looked=%d took_out=%d spot_gap=%d boss_seen=%d boss_hits=%d won=%d lost=%d downs=%d revives=%d lost_all=%d items_shown=%d drinks_seen=%d abilities_shown=%d rope_hauls=%d rope_cuts=%d rope_pulled=%d rope_free=%d rope_flung=%d finished_by=%s sky=%d staggered=%d stagger_seen=%d reeled=%d message=%s" % [State.keys()[state], names.values(), seen, scene.name if scene != null else "", link.lag_ms, link.loss, events_shown, hits_taken, hit_numbers, foes.size(), foe_hits_applied, foe_hits_taken, fx_shown, shots_copied, npcs.said, npcs.friend_talks, npcs.friend_hits, fights.invites_seen, fights.pulled, party.partners().size(), party.invites_seen, party.joins, party.taken_in_party, score.kills(my_id()), score.deaths(my_id()), score.assists(my_id()), score.feed_lines, score.last_weapon.replace(" ", "_"), death.respawns, death.looked, death.took_out, int(death.spot_gap), boss_seen, boss_hits_applied, fights_won, fights_lost, down.downs, down.revives, down.lost_together, items_shown, _drinks_seen(), abilities_shown, rope.hauls, rope.cuts_seen, rope.pulled, rope.broke_free, rope.flung, Fx.kill_moment.finished_by.replace(" ", "_"), Skies.visit_seed if Skies.look != null else -1, foe_staggers, staggers_seen, staggered_by_players, _shown(scene)]


## (tests) How many times a friend was seen starting to drink a heal (their update's item byte).
func _drinks_seen() -> int:
	var n := 0
	for id: int in remotes:
		var r: Variant = remotes[id]
		if r != null and is_instance_valid(r):
			n += (r as RemotePlayer).drinks_seen
	return n


func _exit_tree() -> void:
	leave()   # the game is closing: tell the others now, not after their timeout


## The message the player sees now: the menu's online line (it takes last_message over), else ours.
func _shown(scene: Node) -> String:
	if scene != null and scene.is_in_group("main_menu") and scene.get("net_line") != null:
		return (scene.get("net_line") as Label).text
	return last_message


## (a friend's shot) The surface at `end`, seen from `from`: its normal, or null when nothing's there.
func _surface_normal(from: Vector3, end: Vector3) -> Variant:
	var dir := (end - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(end - dir * 0.5, end + dir * 0.3)
	q.collision_mask = 1
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["normal"] if not hit.is_empty() else null
