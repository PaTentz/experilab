class_name NetFights
extends Node
## Online boss fights (Net.fights). Whoever opens a boss door goes in at once and their game
## runs that fight (the leader). Their party in the same hub gets asked (only the party: NetParty), with a timer:
## "NAME is going in to fight BOSS. Join?" Y yes / N no (no answer = no). The ones who say
## yes are pulled in through the same door; the others stay. The leader's 3-2-1 waits until
## everyone has answered or the time is up; nobody joins after that.
## The host keeps the list of fights (who leads, who's in) and passes the messages on.
## Each fight is a place of its own (Net.place): two fights of the same boss don't mix.
## In some of them only the leader fights and the others watch (ModeInfo.friends_watch: NetWatch shows them the fight); the endless mode's
## waves (ModeInfo.waves) you fight together (NetWaves); in the rest everyone has
## the boss for themselves (README.md, what is missing).

const PLACE_BASE := 1000           ## a fight's place number is this + its own number
const INVITE_TIME := 10.0          ## seconds to answer a door invite

var fight := {}                    ## the fight you're in or going to: {id, mode, leader, roster, closed, hub, door, entered}
var invite := {}                   ## the invite on your screen: {id, until, mode, door, hub, leader}
var _reg := {}                     ## host: fight id -> {mode, leader, door, hub, roster, invited, answered, until, closed}
var _next_id := 1
var invites_seen := 0              ## (tests) invites shown here
var pulled := 0                    ## (tests) times you were pulled into a friend's fight


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# ---------------------------------------------------------------- where you are

## In a fight right now (its arena is loaded).
func in_fight() -> bool:
	return not fight.is_empty() and int(fight.get("id", 0)) > 0 and GameFlow.mode == int(fight.mode)


## Your place for the others: a fight's own number, else your mode.
func place() -> int:
	return PLACE_BASE + int(fight.id) if in_fight() else GameFlow.mode


func leader() -> int:
	return int(fight.get("leader", NetLink.HOST))


## A fight like this one: only whoever opens the door fights, the others watch?
static func is_to_watch(mode: int) -> bool:
	var m := Modes.get_mode(mode)
	return m != null and m.friends_watch


## You're in such a fight, as the one who fights or as one who watches.
func watched_place() -> bool:
	return in_fight() and is_to_watch(int(fight.mode))


## You're in it only to watch.
func watching() -> bool:
	return watched_place() and leader() != Net.my_id()


## The how-manieth to come in after the leader you are (they are 0).
func my_place_in_it() -> int:
	return maxi((fight.get("roster", []) as Array).find(Net.my_id()), 0)


## The leader's countdown waits while the invite is open.
func waiting() -> bool:
	return Net.online() and not fight.is_empty() and leader() == Net.my_id() and not bool(fight.get("closed", true))


## Can this mode be fought together? Every boss can, and the waves.
static func shared(mode: int) -> bool:
	return Modes.boss_of(mode) != "" or is_waves(mode)


## Waves of enemies (the endless mode)?
static func is_waves(mode: int) -> bool:
	var m := Modes.get_mode(mode)
	return m != null and m.waves


## You're in waves, where each of you runs a part of the enemies (NetWaves).
func shared_out() -> bool:
	return in_fight() and is_waves(int(fight.mode))


# ---------------------------------------------------------------- opening a door (Run._on_door)

## You walked through a hub's boss door: your game runs that fight. Your party in this hub gets asked. (Did one of them just go in there
## and you're being asked? Then going through that door is your yes: the host sees to it, whoever of you two was first.)
func open(mode: int, door: String, hub: int) -> void:
	if not invite.is_empty():
		if int(invite.mode) == mode and int(invite.hub) == hub:
			_hide_invite()
		else:
			answer(false)
	fight = {id = 0, mode = mode, leader = Net.my_id(), roster = [Net.my_id()], closed = not shared(mode), hub = hub, door = door, entered = false}
	_to_host(["open", mode, door, hub, shared(mode)])


# ---------------------------------------------------------------- messages (Net.Msg.FIGHT)

func _to_host(m: Array) -> void:
	if Net.is_host():
		take(Net.my_id(), m)
	elif Net.online():
		Net.link.send(NetLink.HOST, [Net.Msg.FIGHT, m])


## Host -> someone (the host itself included).
func _tell(peer: int, m: Array) -> void:
	if peer == Net.my_id():
		take(NetLink.HOST, m)
	elif Net.names.has(peer):
		Net.link.send(peer, [Net.Msg.FIGHT, m])


func take(from: int, m: Array) -> void:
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
			if not NetLink.fits(a, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_BOOL]):
				return
			_close_fights_of(from)
			var theirs := _asked_into(from, int(a[0]), int(a[2]))
			if theirs > 0:
				_host_take(from, "answer", [theirs, true])
				return
			var id := _next_id
			_next_id = _next_id % 60000 + 1
			var invited: Array = []
			if bool(a[3]):
				for peer: int in Net.names:
					if peer != from and Net.place_of(peer) == int(a[2]) and Net.party.same(peer, from):   # (only their party is asked)
						invited.append(peer)
			var f := {mode = int(a[0]), leader = from, door = a[1], hub = int(a[2]), roster = [from],
				invited = invited, answered = {}, until = Time.get_ticks_msec() + int(INVITE_TIME * 1000.0), closed = invited.is_empty()}
			_reg[id] = f
			_tell(from, ["opened", id, f.roster, f.closed])
			for peer: int in invited:
				_tell(peer, ["invite", id, String(Net.names.get(from, "Someone")), f.mode, f.door, f.hub, INVITE_TIME, from])
		"answer":
			if not NetLink.fits(a, [TYPE_INT, TYPE_BOOL]):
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


## Host: the fight behind that same door this player is being asked into right now (0: none).
func _asked_into(peer: int, mode: int, hub: int) -> int:
	for id: int in _reg:
		var f: Dictionary = _reg[id]
		if not f.closed and int(f.mode) == mode and int(f.hub) == hub and (f.invited as Array).has(peer) and not (f.answered as Dictionary).has(peer):
			return id
	return 0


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
	elif f.closed:
		for p: int in f.roster:   # (who's still in it)
			_tell(p, ["closed", id, f.roster])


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
			if NetLink.fits(a, [TYPE_INT, TYPE_ARRAY, TYPE_BOOL]) and not fight.is_empty() and int(fight.id) == 0:
				fight.id = int(a[0])
				fight.roster = a[1]
				fight.closed = bool(a[2])
		"invite":
			if NetLink.fits(a, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_INT, NetLink.NUMBER, TYPE_INT]) and int(a[2]) >= 0 and fight.is_empty():
				invite = {id = int(a[0]), name = a[1], mode = int(a[2]), door = a[3], hub = int(a[4]),
					until = Time.get_ticks_msec() + int(float(a[5]) * 1000.0), leader = int(a[6])}
				invites_seen += 1
				_show_invite()
		"gone":
			if not invite.is_empty() and NetLink.fits(a, [TYPE_INT]) and int(invite.id) == int(a[0]):
				_hide_invite()
		"pull":
			if NetLink.fits(a, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY]):
				_pulled(a[0], a[1], a[2], a[3], a[4], a[5])
		"closed":
			if NetLink.fits(a, [TYPE_INT, TYPE_ARRAY]) and not fight.is_empty() and int(fight.id) == int(a[0]):
				fight.closed = true
				fight.roster = a[1]
		"end":
			if NetLink.fits(a, [TYPE_INT]) and not fight.is_empty() and int(fight.id) == int(a[0]):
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
	var by_yourself := not fight.is_empty() and int(fight.id) == 0 and int(fight.mode) == mode   # (you went through that door too: open())
	if GameFlow.mode != hub and not (by_yourself and GameFlow.mode == mode):
		_to_host(["leave", id])   # (moved on meanwhile)
		return
	fight = {id = id, mode = mode, leader = lead, roster = roster, closed = false, hub = hub, door = door, entered = false}
	pulled += 1
	if by_yourself:
		if GameFlow.mode == mode:   # (in there already, in an arena made for a fight of your own: once more, for theirs)
			GameFlow.play(mode)
		return
	Trip.begin(hub, door, mode)   # (in through the same door: out of it again afterwards)
	GameFlow.play(mode)


## The leader left (or their game closed): the fight is over for everyone in it.
func _fight_over() -> void:
	var was := fight
	fight = {}
	if was.is_empty():
		return
	var on_the_way := not bool(was.entered) and GameFlow.mode == int(was.hub)
	if GameFlow.mode != int(was.mode) and not on_the_way:
		return
	Net.last_message = "The fight ended: %s left it." % String(Net.names.get(int(was.leader), "the leader"))
	if on_the_way:   # (still on your way in: turn round, or you'd stand in there alone with him)
		_back_to_hub()
		return
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if fight.is_empty() and GameFlow.mode == int(was.mode):   # (also if you restarted meanwhile)
			_back_to_hub())


func _back_to_hub() -> void:
	Trip.to = -1
	GameFlow.play(Trip.home())


# ---------------------------------------------------------------- each frame

func tick() -> void:
	if Net.is_host():
		var now := Time.get_ticks_msec()
		for id: int in _reg.keys():
			if not _reg[id].closed and now >= int(_reg[id].until):
				_close(id)
	if not fight.is_empty():
		if GameFlow.mode == int(fight.mode):
			fight.entered = true
		elif bool(fight.entered) or GameFlow.mode != int(fight.hub):   # out of it (back door, died, menu)
			if int(fight.id) > 0:
				_to_host(["leave", int(fight.id)])
			fight = {}
	if not invite.is_empty():
		var left := (int(invite.until) - Time.get_ticks_msec()) / 1000.0
		if left <= 0.0 or GameFlow.mode != int(invite.hub):
			answer(false)


## Host: a player's game closed: out of any fight (if they led one, it's over).
func peer_left(peer: int) -> void:
	_close_fights_of(peer)


func reset() -> void:
	fight = {}
	_reg.clear()
	_hide_invite()


# ---------------------------------------------------------------- the invite on screen (Net.ask)

func _show_invite() -> void:
	var boss := Modes.boss_of(int(invite.mode))
	var left := maxf((int(invite.until) - Time.get_ticks_msec()) / 1000.0, 0.1)
	Net.ask.ask("fight", ("%s is going into %s.  Join?" if is_waves(int(invite.mode)) else "%s is going in to fight %s.  Go in and watch?" if is_to_watch(int(invite.mode)) else "%s is going in to fight %s.  Join?")
		% [invite.name, boss if boss != "" else Modes.key_of(int(invite.mode)).to_upper()],
		left, answer)


func _hide_invite() -> void:
	invite = {}
	Net.ask.drop("fight")
