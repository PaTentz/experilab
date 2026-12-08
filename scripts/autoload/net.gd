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

const PORT := 24680            ## the UDP port the host listens on (playit.gg forwards to it)
const MAX_FRIENDS := 7         ## besides the host
const JOIN_TIMEOUT := 8.0      ## seconds Join waits for the host before giving up

## Where Join connects: the host's playit.gg address, e.g. "something.ply.gg:12345"
## ("" = Join is greyed out). Not a Lab knob on purpose: a saved Lab value would beat the
## address in a new build.
var host_address := ""

@export var send_rate := 30.0    ## how many times a second your position goes out. More = smoother for the others, more traffic
@export var smoothing := 0.1     ## seconds the others are drawn behind real time, to smooth a bumpy connection. More = smoother but later
@export_group("Friendly fire")
@export var friendly_fire := true          ## your shots, cuts, punches, slams and blasts hurt your friends (the host's switch counts for everyone)
@export var friendly_fire_bosses := true   ## ...also during boss fights (off: in a boss fight they pass through friends; the host's switch counts)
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
	RULES,    # host -> everyone: [friendly fire, friendly fire in boss fights]
	HIT,      # [victim, amount, push direction, what]: you hurt a friend; host -> victim: [..., shooter]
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
const STATE_SIZE := 29   ## bytes in a player update (41 with the rope)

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
var _rules := [true, true]     ## joiner: the host's friendly fire switches
var _sent_rules := []          ## host: what everyone was last told
var _bound: Player             ## the player whose moves we pass on
var _shot_ends := PackedVector3Array()   ## this frame's shot rays (a shotgun blast is one message)
var _shot_weapon := 0
var _shot_charge := 0.0
var events_shown := 0          ## friends' moves drawn here (tests)
var hits_taken := 0            ## hits from friends taken here (tests)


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
	_rules = [true, true]
	_sent_rules = []
	_shot_ends = PackedVector3Array()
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
				var whose := _relay(from, m, false)
				if whose > 0:
					var frame := unpack_state(m[1])
					if not frame.is_empty():
						tracks.file(whose, whose, frame)
		Msg.EVENT:
			if m.size() >= 3 and m[1] is String and m[2] is Array:
				var whose := _relay(from, m, true)
				if whose > 0:
					_show_event(whose, m[1], m[2])
		Msg.RULES:
			if state == State.JOINED and from == NetLink.HOST and m.size() >= 3 and m[1] is bool and m[2] is bool:
				_rules = [m[1], m[2]]
		Msg.HIT:
			if m.size() >= 5 and m[1] is int and (m[2] is float or m[2] is int) and m[3] is Vector3 and m[4] is String:
				if state == State.HOSTING and names.has(from):
					if int(m[1]) == NetLink.HOST:
						_take_friend_hit(from, float(m[2]), m[3], m[4])
					elif names.has(int(m[1])):
						link.send(int(m[1]), [Msg.HIT, m[1], m[2], m[3], m[4], from])
				elif state == State.JOINED and from == NetLink.HOST and m.size() >= 6 and m[5] is int:
					_take_friend_hit(int(m[5]), float(m[2]), m[3], m[4])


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
	link.send(id, [Msg.RULES, friendly_fire, friendly_fire_bosses])
	link.send(NetLink.ALL, [Msg.NAMES, names])


# ---------------------------------------------------------------- where everyone is

## Your player as bytes: your clock, where you are and look, how you move (F_* flags, and
## RemotePlayer.G_* in flags2), what you hold, and where your grapple rope ends (or null).
static func pack_state(mode: int, pos: Vector3, yaw: float, pitch: float, flags: int, flags2 := 0, weapon := 0, rope: Variant = null) -> PackedByteArray:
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
	out.put_u8(flags2)
	out.put_u8(weapon)
	if has_rope:
		out.put_float((rope as Vector3).x)
		out.put_float((rope as Vector3).y)
		out.put_float((rope as Vector3).z)
	return out.data_array


## Bytes -> [sender time, pos, yaw, pitch, mode, flags, flags2, weapon, rope or null], or []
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
	var flags2 := input.get_u8()
	var weapon := input.get_u8()
	var rope: Variant = null
	if flags & F_ROPE:
		if bytes.size() != STATE_SIZE + 12:
			return []
		rope = Vector3(input.get_float(), input.get_float(), input.get_float())
		if not (rope as Vector3).is_finite():
			return []
	if not pos.is_finite() or not is_finite(pitch) or weapon > 3:
		return []
	return [sent, pos, yaw, pitch, mode, flags, flags2, weapon, rope]


## How your player moves now, as the frame's flags: [flags, flags2].
static func player_flags(p: Player) -> Array:
	var f := 0
	if p.is_low():
		f |= F_LOW
	if p.sliding:
		f |= F_SLIDE
	if p.is_on_floor():
		f |= F_FLOOR
	if p.wallrunning:
		f |= F_WALLRUN
		if p.wall_normal.dot(p.global_basis.x) > 0.0:   # the wall pushes you right: it's on your left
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
	if p.mantling:
		g |= RemotePlayer.G_MANTLE
	return [f, g]


func _process(_delta: float) -> void:
	if not online():
		return
	tracks.delay = smoothing
	_bind_player()
	_flush_shots()
	_send_rules()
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
	var fl := player_flags(p)
	var rope: Variant = p.grapple.rope_end() if p.grapple != null and p.grapple.is_busy() else null
	var bytes := pack_state(Lab.scene_mode, p.global_position, p.rotation.y, p.head.rotation.x, fl[0], fl[1],
		p.gun.weapon if p.gun != null else 0, rope)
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
		r.place(f)
		r.set_hittable(ff)


# ---------------------------------------------------------------- friendly fire

## Can your weapons hurt friends here? The host's two switches decide (boss fights have their own).
func friendly_fire_here() -> bool:
	var rules: Array = [friendly_fire, friendly_fire_bosses] if state == State.HOSTING else _rules
	if not bool(rules[0]):
		return false
	return bool(rules[1]) or get_tree().get_first_node_in_group("boss") == null


func _send_rules() -> void:
	if state != State.HOSTING:
		return
	var now := [friendly_fire, friendly_fire_bosses]
	if now != _sent_rules:
		_sent_rules = now
		link.send(NetLink.ALL, [Msg.RULES, friendly_fire, friendly_fire_bosses])


## One of your weapons landed on a friend (RemotePlayer.take_hit): their game takes it.
func hit_friend(victim: int, amount: float, push_dir: Vector3, what: String) -> void:
	if not online() or not friendly_fire_here():
		return
	if state == State.HOSTING:
		link.send(victim, [Msg.HIT, victim, amount, push_dir, what, NetLink.HOST])
	else:
		link.send(NetLink.HOST, [Msg.HIT, victim, amount, push_dir, what])


## A friend hurt you: your player takes it like any hit (dodges, the guard and i-frames count).
func _take_friend_hit(shooter: int, amount: float, push_dir: Vector3, what: String) -> void:
	var p := Players.local()
	if p == null or amount <= 0.0 or not is_finite(amount):
		return
	hits_taken += 1
	p.take_hit(minf(amount, 500.0), push_dir, "%s (%s)" % [String(names.get(shooter, "a friend")), what])


# ---------------------------------------------------------------- your moves, for the others

## Hook into your player's moves once per scene (a new scene = a new player).
func _bind_player() -> void:
	var p := Players.local()
	if p == null or p == _bound:
		return
	_bound = p
	p.jumped.connect(func() -> void: send_event("jump", []))
	p.double_jumped.connect(func() -> void: send_event("double_jump", [p.global_position]))
	p.dashed.connect(func() -> void: send_event("dash", []))
	p.slammed.connect(func(_fall: float) -> void: send_event("slam", [p.global_position, p.slam_radius]))
	if p.gun != null:
		p.gun.shot.connect(func(_from: Vector3, to: Vector3, _t: bool, _w: bool) -> void:
			_shot_weapon = p.gun.weapon
			_shot_charge = p.gun.charge
			_shot_ends.append(to))
	if p.sword != null:
		p.sword.swung.connect(func(step: int, power: float) -> void: send_event("swing", [step, power]))
	if p.melee != null:
		p.melee.punched.connect(func() -> void: send_event("punch", []))
	if p.throwables != null:
		p.throwables.thrown.connect(func() -> void: send_event("throw", []))
		p.throwables.blasted.connect(func(at: Vector3, _hits: int) -> void: send_event("blast", [at, p.throwables.blast_radius]))
	if p.grapple != null:
		p.grapple.fired.connect(func() -> void: send_event("hook_fire", []))
		p.grapple.attached.connect(func(_d: float) -> void: send_event("hook_hit", []))


## One shot's rays (all a shotgun's pellets) go out as one message.
func _flush_shots() -> void:
	if _shot_ends.is_empty():
		return
	var ends := _shot_ends
	_shot_ends = PackedVector3Array()
	if ends.size() > 32:
		ends = ends.slice(0, 32)
	send_event("shot", [_shot_weapon, ends, _shot_charge])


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
			var w := clampi(int(args[0]), 0, 2)
			var charge := clampf(float(args[2]), 0.0, 1.0)
			r.act("kick")
			for end: Vector3 in args[1]:
				if not end.is_finite() or end.distance_to(r.global_position) > 600.0:
					continue
				if w == Gun.RAIL:
					Fx.tracer(r.muzzle(), end, Color(0.4, 0.95, 1.0), 1.0 + charge * 3.0, 0.25)
				else:
					Fx.tracer(r.muzzle(), end, Color(1.0, 0.92, 0.45))
				Fx.impact(end)
			match w:
				Gun.SHOTGUN:
					Sfx.play("shotgun", at)
					Sfx.play("pump", at)
				Gun.RAIL:
					Sfx.play("rail", at, lerpf(0.55, 1.0, charge), lerpf(1.3, 1.0, charge))
				_:
					Sfx.play("shot", at)
		"swing":
			var power := float(args[1]) if args.size() >= 2 else 1.0
			r.act("swing", power, int(args[0]) if args.size() >= 1 else 0)
			Sfx.play("swing", at, clampf(0.7 + power * 0.25, 0.6, 1.3))
		"punch":
			r.act("punch")
			Sfx.play("punch", at)
		"throw":
			r.act("throw")
			Sfx.play("throw", at)
		"blast":
			if args.size() >= 2 and args[0] is Vector3 and (args[0] as Vector3).is_finite():
				var radius := clampf(float(args[1]), 0.5, 20.0)
				Fx.explosion(args[0], radius, Color(1.0, 0.6, 0.15))
				Fx.shockwave(args[0], radius, Color(1.0, 0.65, 0.25))
				Sfx.play("blast", args[0])
		"jump":
			Sfx.play("jump", at, 0.8)
		"double_jump":
			Fx.shockwave(r.global_position, 1.2, Color(0.75, 0.95, 1.0))
			Sfx.play("jump", at, 0.7, 1.45)
		"dash":
			Sfx.play("dash", at)
		"slam":
			if args.size() >= 2 and args[0] is Vector3 and (args[0] as Vector3).is_finite():
				Fx.shockwave((args[0] as Vector3) + Vector3.UP * 0.05, clampf(float(args[1]), 0.5, 20.0), Color(1.0, 0.85, 0.5))
				Sfx.play("slam", args[0])
		"hook_fire":
			Sfx.play("hook_fire", at)
		"hook_hit":
			Sfx.play("hook_hit", at)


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
	return "state=%s names=%s seen=%s scene=%s lag=%d loss=%s shown=%d taken=%d message=%s" % [State.keys()[state], names.values(), seen, scene.name if scene != null else "", link.lag_ms, link.loss, events_shown, hits_taken, _shown(scene)]


func _exit_tree() -> void:
	leave()   # the game is closing: tell the others now, not after their timeout


## The message the player sees now: the menu's online line (it takes last_message over), else ours.
func _shown(scene: Node) -> String:
	if scene != null and scene.is_in_group("main_menu") and scene.get("net_line") != null:
		return (scene.get("net_line") as Label).text
	return last_message
