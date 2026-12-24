class_name NetWaves
extends Node
## Online, waves of enemies you fight together (Net.waves; a mode with ModeInfo.waves: the endless mode's arena). Everyone sees and hurts the
## same enemies. Each enemy is run by the game of the player it's after: they dodge and parry it as if they played alone, without any delay.
## In the other games it's the same fighter on strings (FighterStrings): it does as it does there, and what you do to it is told.
##
##   the leader (who opened the door)   the waves, the place and its changes, who comes where, and whose game runs it
##   whoever runs an enemy              how it is, ~30 times a second (Msg.WAVES, one packet for all of theirs); its health, its death, what it
##                                      hatches, and who runs it from now on (Msg.WAVE)
##   whoever hurts somebody else's      the hit, to the game that runs it (and once more to the next one, if it changed hands meanwhile). They
##                                      already saw what it did: if it died for them, it's dead, and they tell everyone so themselves
##
## An enemy goes after somebody else, and so to their game, when they're a lot nearer, when the one it's after is down, or left.
## A game that comes in (or starts again by itself) asks the leader how things stand ("look") and joins from there.

const NEARER := 8.0        ## a friend has to be this many metres nearer to an enemy than you are for it to turn to them
const STAYS := 3.0         ## it stays with whom it turned to for at least this long, seconds
const LOOKS_EVERY := 0.25  ## how often that's looked at, seconds
const ASKS_AGAIN := 1.0    ## no answer to "look": it asks again after this many seconds
const PARTS_EVERY := 0.1   ## a part that changes all the time is told this often at most, seconds (a change after a while: at once)
const GONE_AFTER := 2.0    ## a player who isn't here for this long: others get their enemies, seconds
const WAITS_FOR_ALL := 15.0   ## the first wave waits at most this long for friends still on their way in, seconds
const IDS_EACH := 8000     ## each player numbers the enemies they bring in from their own thousands
const ROW := 17            ## bytes an enemy takes in a packet
const HEADER := 12         ## the sender's clock, and how long their place's own parts have moved
const FEET_EASE := 15.0    ## how quickly somebody who gets on a part that moves is put on it, and let go again as they get off (more: quicker)

var hits_told := 0         ## (tests) your hits on enemies another game runs...
var hits_taken := 0        ## ...a friend's hits on those you run...
var given := 0             ## ...enemies that turned to somebody else...
var taken := 0             ## ...and to you
var frames_read := 0
var parts_told := 0        ## what parts of yours had to say
var died_there := 0        ## enemies you saw die because another game said so

## One enemy of the fight, as every game knows it.
class Foe:
	var id := 0
	var f: Fighter             ## (null: still coming in)
	var there := false         ## it has come in
	var heard := 0.0           ## when the game that runs it last spoke of it (Fx.now())
	var names := PackedStringArray()   ## its animations
	var ended := &""           ## the one that ran out by itself: it holds its last pose
	var file := ""             ## its scene
	var runs := 0              ## whose game runs it
	var health := -1.0         ## what's left of it, by that game (-1: not said yet)
	var on_the_way: Array = [] ## your hits they haven't said they took: [number, damage, all of the message]
	var early: Array = []      ## (you run it) hits of friends on it before it came in here: [who, the message]
	var turn := 0              ## how often it changed hands: the latest word on it counts, whichever comes first
	var took := {}             ## (you run it) player -> the number of the last hit of theirs it took
	var parts := {}            ## what of it has something of its own to say (parts_of): its path in the fighter -> the node
	var told := {}             ## (you run it) the path of a part -> what was last said of it...
	var told_at := {}          ## ...and when (Fx.now())
	var said := {}             ## (a friend runs it) the path of a part -> what they last said of it
	var since := -100.0        ## when it last turned to somebody else (Fx.now())
	var mother := 0

var _arena_id := 0
var _try := 0              # counted by the leader's game
var _in_it := false        # you know how things stand (the leader always does)
var _before: Array = []    # what the others said till then: the leader's answer may not have it yet. [who, try, what, the rest]
var _foes := {}            # id -> Foe
var _next := 1
var _hits := 0             # your hits, numbered
var _ask_in := 0.0
var _look_in := 0.0
var _next_send := 0
var _missing := {}         # player -> since when they aren't here
var _you_were := {}        # how you were a moment ago in this try: starting the mode again by yourself doesn't make you whole
var _young: Array[Fighter] = []
var _dead := {}            # id -> Foe: it died in another game, its body still lies here
var _runs := {}            # player -> [their clock, how long the place's own parts had moved in their game then]
var _on_it := {}           # who (a player, or an enemy's track) -> [how far they're put from where they're seen: they ride a part that moves, how much of it (0..1)]
var _opened_at := -1.0     # since when the leader waits for the others


func _ready() -> void:
	Fighters.events.joined.connect(_on_fighter_joined)


func reset() -> void:
	var all := _foes.values()
	_arena_id = 0
	_try = 0
	_forget()
	for e: Foe in all:   # (you go on alone: they're all yours)
		if is_instance_valid(e.f) and e.f.is_inside_tree() and e.f.strings != null and not e.f.health.is_dead:
			e.f.strings.take_off()


func _forget() -> void:
	for id: int in _foes:
		Net.tracks.forget(_track(id))
	_foes.clear()
	_dead.clear()
	_young.clear()
	_missing.clear()
	for id: int in _runs:
		Net.tracks.forget(_run_of(id))
	_runs.clear()
	_on_it.clear()
	_in_it = false
	_before.clear()
	_opened_at = -1.0


static func _track(id: int) -> String:
	return "foe%d" % id


# How long the place's own parts have moved in this player's game, kept like where things are: between two packets it's in between.
static func _run_of(player: int) -> String:
	return "run%d" % player


# ---------------------------------------------------------------- what the arena asks

## You're in waves with friends (or could be: your party was asked).
func together() -> bool:
	return Net.online() and Net.fights.shared_out()


## Somebody is in it with you, or was.
func with_friends() -> bool:
	return together() and (Net.fights.fight.get("roster", []) as Array).size() > 1


## How many of you are in it.
func players() -> int:
	return 1 + _others().size() if together() else 1


## This game keeps the waves: you play alone, or you opened the door.
func leads() -> bool:
	return not together() or Net.fights.leader() == Net.my_id()


## (The leader) Everyone who said yes is in here: the first wave may come.
func all_in() -> bool:
	if Net.fights.waiting():
		_opened_at = -1.0
		return false
	if not together():
		return true
	if _opened_at < 0.0:
		_opened_at = Fx.now()
	return Fx.now() - _opened_at > WAITS_FOR_ALL or _others().all(func(id: int) -> bool: return _friend(id) != null)


## Who the first wave waits for, as a line on screen ("": nobody).
func waits_for() -> String:
	if Net.fights.waiting():
		return "waiting for your friends' answer"
	if not together() or _others().all(func(id: int) -> bool: return _friend(id) != null):
		return ""
	return "waiting for %s" % ", ".join(_others().filter(func(id: int) -> bool: return _friend(id) == null).map(func(id: int) -> String: return String(Net.names[id])))


## Is number `id` still in it? (0: you play alone, always.)
func knows(id: int) -> bool:
	return id <= 0 or _foes.has(id)


## Everyone in here who's still up, you too: where they stand.
func places_of_all() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var me := Players.local()
	if me != null:
		out.append(me.global_position)
	if together():
		for r in _friends_up():
			out.append(r.global_position)
	return out


## (The leader) A new enemy is about to come in at `at`: its number, 0 when you play alone. Its game is the one with the fewest to run.
func brings(file: String, at: Vector3, needs_others: bool, wait: float, seen: bool) -> int:
	if not together():
		return 0
	var e := _add(_number(), file, _whose(at, needs_others))
	_say("comes", [e.id, file, at, e.runs, wait, seen])
	return e.id


## It's in: `f` is number `id`. True: this game runs it.
func is_in(f: Fighter, id: int) -> bool:
	var e := _foes.get(id) as Foe
	if e == null:   # (you play alone)
		return true
	_put_in(e, f)
	for h: Array in e.early:
		_take_hit(e, h[0], h[1])
	e.early.clear()
	return e.runs == Net.my_id()


# ---------------------------------------------------------------- each frame (Net)

func tick() -> void:
	if not together():
		if _arena_id != 0:
			reset()
		return
	var a := _arena()
	if a == null:
		return
	if a.get_instance_id() != _arena_id:
		_new_arena(a)
	if leads():
		_look_who_left()
	elif not _in_it:
		_ask_in -= get_process_delta_time()
		if _ask_in <= 0.0:
			_ask_in = ASKS_AGAIN
			_say("look", [], Net.fights.leader())
		return
	_moves_along(a)
	_cross_off()
	_tell_young()
	_tell_mine()
	_remember_you()
	_turn_to_others(a)
	_send()


static func _arena() -> EndlessArena:
	var run := Run.current
	if run == null or not is_instance_valid(run) or not is_instance_valid(run.fight) or not run.fight.is_inside_tree():
		return null
	return run.fight as EndlessArena


# Another try, or you've only just come in: nothing of the last one counts any more.
func _new_arena(a: EndlessArena) -> void:
	_forget()
	_arena_id = a.get_instance_id()
	_ask_in = 0.0
	if leads():
		_in_it = true
		_try += 1
		_say("again")


# ---------------------------------------------------------------- who is here

func _others() -> Array:
	return (Net.fights.fight.get("roster", []) as Array).filter(func(id: Variant) -> bool: return id is int and id != Net.my_id() and Net.names.has(id))


static func _friend(id: int) -> RemotePlayer:
	var r: Variant = Net.remotes.get(id)
	return r as RemotePlayer if is_instance_valid(r) and (r as RemotePlayer).is_inside_tree() else null


func _friends_up() -> Array[RemotePlayer]:
	var out: Array[RemotePlayer] = []
	for id: int in _others():
		var r := _friend(id)
		if r != null and not r.is_down():
			out.append(r)
	return out


static func _you_up() -> bool:
	var me := Players.local()
	return me != null and me.health > 0.0 and not Net.down.down


# Whose game runs a new one that comes in at `at`: who has the fewest (one that needs others: the most), then who's nearest.
func _whose(at: Vector3, needs_others: bool) -> int:
	var best := Net.my_id()
	var least := INF
	var who := {}
	if _you_up():
		who[Net.my_id()] = Players.local().global_position
	for r in _friends_up():
		who[r.peer_id] = r.global_position
	for id: int in who:
		var many := _foes.values().filter(func(e: Foe) -> bool: return e.runs == id).size()
		var k := (-many if needs_others else many) * 1000.0 + (who[id] as Vector3).distance_to(at)
		if k < least:
			least = k
			best = id
	return best


# (The leader) Somebody isn't here any more: their enemies turn to who is.
func _look_who_left() -> void:
	var now := Fx.now()
	for e: Foe in _foes.values():
		if e.runs == Net.my_id() or _friend(e.runs) != null:
			_missing.erase(e.runs)
			continue
		if not _missing.has(e.runs):
			_missing[e.runs] = now
		if now - float(_missing[e.runs]) < GONE_AFTER and Net.names.has(e.runs):
			continue
		if e.f != null and is_instance_valid(e.f):
			_give(e, _nearest_up(e.f.global_position))
		else:
			_give(e, Net.my_id())


func _nearest_up(at: Vector3) -> int:
	var best := Net.my_id()
	var d := Players.local().global_position.distance_to(at) if _you_up() else INF
	for r in _friends_up():
		if r.global_position.distance_to(at) < d:
			d = r.global_position.distance_to(at)
			best = r.peer_id
	return best


# ---------------------------------------------------------------- the enemies

func _number() -> int:
	var place := maxi((Net.fights.fight.get("roster", []) as Array).find(Net.my_id()), 0)
	while true:   # (somebody left: the places moved up, and one of theirs may still have the number)
		_next = _next % (IDS_EACH - 1) + 1
		if not _foes.has(place * IDS_EACH + _next):
			break
	return place * IDS_EACH + _next


func _add(id: int, file: String, runs: int) -> Foe:
	var e := Foe.new()
	e.id = id
	e.file = file
	e.runs = runs
	_foes[id] = e
	return e


# Its fighter is there.
func _put_in(e: Foe, f: Fighter) -> void:
	e.f = f
	e.there = true
	e.heard = Fx.now()
	e.names = NetWatch.names_of(f)
	if f._anim != null:
		f._anim.animation_finished.connect(func(id: StringName) -> void: e.ended = id)
	f.died.connect(_on_died.bind(e))
	e.parts = parts_of(f)
	for path: String in e.parts:
		if e.parts[path].has_signal(&"shown"):
			e.parts[path].connect(&"shown", _on_shown.bind(e, path))
	if e.health >= 0.0:
		f.health.health = clampf(e.health, FighterStrings.TOUGH, f.health.max_health)
	for path: String in e.said:   # (it was said before it came in here)
		_part_shows(e, path, e.said[path])
	if e.runs != Net.my_id():
		_put_strings(e)
	for o: Foe in _foes.values():   # (a part of another one may hold this one: it was told before this one was here)
		if o != e and is_instance_valid(o.f) and (o.f.strings != null or o.told.is_empty()):
			for path: String in o.said:
				if (o.said[path] as Array).any(func(v: Variant) -> bool: return v is Dictionary and (v as Dictionary).get("foe", 0) == e.id):
					_part_shows(o, path, o.said[path])


## What of a fighter has something of its own to say, however deep it is in there: its path -> the node. (Not what's in another fighter it holds.)
static func parts_of(f: Fighter) -> Dictionary:
	var out := {}
	var look: Array[Node] = f.get_children()
	while not look.is_empty():
		var n: Node = look.pop_back()
		if n is Fighter:
			continue
		if n.has_method(&"tells") or n.has_method(&"show_it"):
			out[String(f.get_path_to(n))] = n
		look.append_array(n.get_children())
	return out


func _put_strings(e: Foe) -> void:
	var id := e.id
	FighterStrings.put_on(e.f, how_is.bind(id), _after.bind(id), _on_your_hit.bind(e))


## How it is there at the moment it's drawn at ([]: nothing has come yet).
func how_is(id: int) -> Array:
	var e := _foes.get(id) as Foe
	return on_what_moves(Net.tracks.sample(_track(id), e.runs), e.runs, _track(id)) if e != null else []


# The place's own parts that move are where they are in the leader's game.
func _moves_along(a: EndlessArena) -> void:
	var r: Array = _runs.get(Net.fights.leader(), [])
	if leads() or r.is_empty():
		return
	var since := clampf(Net.tracks.clock_of(Net.fights.leader()) - float(r[0]), 0.0, 1.0)
	a.layouts.goes_by(float(r[1]) + (since * a.layouts.speed if float(r[1]) > 0.0 else 0.0))


## Somebody (`f`: their frame, from this player's game) who rides a part of the place that moves is seen as they were a moment ago, and by now
## it's somewhere else: they're put on it. `who`: what to know them by.
func on_what_moves(f: Array, from: int, who: Variant) -> Array:
	var a := _arena() if _in_it and not f.is_empty() else null
	var r: Array = Net.tracks.sample(_run_of(from), from) if _runs.has(from) else []
	if a == null or r.is_empty():
		_on_it.erase(who)
		return f
	var then := (r[1] as Vector3).x   # (how long it had moved there, as they stood there: not worked out from the time, their game stands still for a moment on a kill)
	var goes: Vector3 = a.layouts.gone_since(f[1], clampf(a.layouts.run - then, 0.0, 1.5)) if a.layouts.speed > 0.0 else Vector3.ZERO
	var it: Array = _on_it.get(who, [Vector3.ZERO, 0.0])
	var rides := goes != Vector3.ZERO
	var delta := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()   # (enemies are asked about every tick, friends every frame)
	it = [goes if rides else it[0], lerpf(it[1], 1.0 if rides else 0.0, 1.0 - exp(-FEET_EASE * delta))]   # (only getting on and off is eased: on it, all of it)
	_on_it[who] = it
	if (it[0] as Vector3).length() * float(it[1]) < 0.01:
		return f
	f = f.duplicate()   # (it's the kept one, maybe)
	f[1] = (f[1] as Vector3) + (it[0] as Vector3) * float(it[1])
	return f


# Who it's after, as you see them.
func _after(id: int) -> Node3D:
	var e := _foes.get(id) as Foe
	return _friend(e.runs) if e != null else null


func _mine() -> Array:
	return _foes.values().filter(func(e: Foe) -> bool: return e.runs == Net.my_id() and is_instance_valid(e.f) and not e.f.health.is_dead)


# What an enemy of the fight hatched (Brood) is one of it too: told once it's placed.
func _on_fighter_joined(f: Fighter) -> void:
	if f.mother != null and together() and _in_it:
		_young.append(f)


func _tell_young() -> void:
	for f: Variant in _young:
		if not is_instance_valid(f) or (f as Fighter).health.is_dead or _of(f) != null:   # (one a friend told of has its number)
			continue
		var mother := _of(f.mother)
		if mother == null:
			continue
		var e := _add(_number(), f.scene_file_path, Net.my_id())
		e.mother = mother.id if f.mother.died.is_connected(f.dies_with_mother) else 0
		_put_in(e, f)
		_say("born", [e.id, e.file, f.global_position, f.rotation.y, e.mother])
	_young.clear()


# What went without dying (the young, as the place changes) isn't in it any more.
func _cross_off() -> void:
	for id: int in _foes.keys():
		if _foes[id].there and not is_instance_valid(_foes[id].f):
			_foes.erase(id)
			Net.tracks.forget(_track(id))
	for id: int in _dead.keys():
		if not is_instance_valid(_dead[id].f):
			_dead.erase(id)


func _of(f: Variant) -> Foe:
	if is_instance_valid(f):
		for e: Foe in _foes.values():
			if e.f == f:
				return e
	return null


# ---------------------------------------------------------------- the ones you run

func _tell_mine() -> void:
	for e: Foe in _mine():
		if e.mother != 0 and not _foes.has(e.mother):   # (it hatched from her, and she's dead: so is it)
			e.f.dies_with_mother()
			continue
		if not is_equal_approx(e.f.health.health, e.health):
			e.health = e.f.health.health
			_say("left", [e.id, e.health, e.took])
		for path: String in e.parts:
			if Fx.now() - float(e.told_at.get(path, -100.0)) < PARTS_EVERY:
				continue
			var now: Variant = _said_by(e, path)
			if now != null and now != e.told.get(path):
				e.told[path] = now
				e.told_at[path] = Fx.now()
				parts_told += 1
				_say("part", [e.id, path, now])


# All its parts, as they are now. (A friend runs it: as they last said.)
func _parts_now(e: Foe) -> Dictionary:
	if not is_instance_valid(e.f) or e.f.strings != null:
		return e.said
	var out := {}
	for path: String in e.parts:
		var now: Variant = _said_by(e, path)
		if now != null:
			out[path] = now
	return out


# What a part of it has to say now (null: it's none that tells), another enemy in it by its number. A copy: the part goes on changing its own.
func _said_by(e: Foe, path: String) -> Variant:
	var p: Variant = e.parts[path]
	if not is_instance_valid(p) or not (p as Node).has_method(&"tells"):
		return null
	return ((p as Node).call(&"tells") as Array).map(func(v: Variant) -> Variant: return {"foe": _id_of(v)} if v is Fighter else v).duplicate(true)


func _id_of(f: Variant) -> int:
	var e := _of(f)
	return e.id if e != null else 0


func _on_shown(e: Foe, path: String) -> void:
	if e.runs == Net.my_id():
		_say("shown", [e.id, path])


func _on_died(e: Foe) -> void:
	if e.f.strings == null and _foes.has(e.id):
		_say("died", [e.id, FighterStrings.pack(e.f, e.f.death._last) if e.f.death._last != null else []])
	_foes.erase(e.id)
	Net.tracks.forget(_track(e.id))


# A lot nearer to a friend than to you, between two attacks: it turns to them. You're down: they all do, at once.
func _turn_to_others(a: EndlessArena) -> void:
	_look_in -= get_process_delta_time()
	var up := _you_up()
	if (_look_in > 0.0 and up) or a.lost:
		return
	_look_in = LOOKS_EVERY
	var friends := _friends_up()
	if friends.is_empty():
		return
	var now := Fx.now()
	for e: Foe in _mine():
		if up and (now - e.since < STAYS or not _is_free(e.f)):
			continue
		var at: Vector3 = e.f.global_position
		friends.sort_custom(func(x: RemotePlayer, y: RemotePlayer) -> bool: return x.global_position.distance_to(at) < y.global_position.distance_to(at))
		if not up or friends[0].global_position.distance_to(at) + NEARER < Players.local().global_position.distance_to(at):
			_give(e, friends[0].peer_id)


static func _is_free(f: Fighter) -> bool:
	return f.move == null and f.flight == null and (f.situation == &"fight" or f.situation == &"idle" or f.situation == &"home") and not f.is_down()


func _give(e: Foe, to: int) -> void:
	if e.runs == to:
		return
	var here := is_instance_valid(e.f)
	if here and e.f.strings == null:
		e.health = e.f.health.health
		e.said = _parts_now(e)
		for path: String in e.said:   # (who has it next goes on from there)
			_say("part", [e.id, path, e.said[path]])
	e.turn += 1
	_say("yours", [e.id, to, e.health, e.took, e.turn])
	_turns_to(e, to)


func _turns_to(e: Foe, to: int) -> void:
	var was_mine := e.runs == Net.my_id()
	e.runs = to
	e.since = Fx.now()
	e.told.clear()
	e.told_at.clear()
	e.early.clear()
	Net.tracks.forget(_track(e.id))
	if to != Net.my_id():
		if was_mine:
			given += 1
			if is_instance_valid(e.f) and e.f.strings == null:
				_put_strings(e)
		for h: Array in e.on_the_way:   # (they came too late for the one who had it)
			_say("hit", h[2], to)
		return
	taken += 1
	if not is_instance_valid(e.f) or e.f.strings == null:
		return
	e.on_the_way.clear()   # (they count: it has as much left as you see)
	e.f.strings.take_off()
	e.f.rest_for(0.3)


# ---------------------------------------------------------------- how they are (Msg.WAVES)

func _send() -> void:
	var now := Time.get_ticks_msec()
	if now < _next_send:
		return
	_next_send = now + int(1000.0 / maxf(Net.send_rate, 1.0))
	var to := _others()
	var mine := _mine()
	if to.is_empty():
		return
	var a := _arena()
	var out := StreamPeerBuffer.new()
	out.put_double(NetTracks.now())
	out.put_float(a.layouts.run if a != null else 0.0)
	for e: Foe in mine:
		_write(out, e)
	for id: int in to:
		Net.send_to(id, [Net.Msg.WAVES, Net.place(), _try, out.data_array], false)


static func _write(out: StreamPeerBuffer, e: Foe) -> void:
	var f := e.f
	var at := f.get_global_transform_interpolated().origin
	var shows := -1
	var time := -1.0
	if f._anim != null and f._anim.assigned_animation != &"":
		shows = e.names.find(f._anim.assigned_animation)
		if f._anim.is_playing():
			time = f._anim.current_animation_position
			e.ended = &""
		elif e.ended == f._anim.assigned_animation:
			time = f._anim.get_animation(e.ended).length
	out.put_u16(e.id)
	for v: float in [at.x, at.y, at.z]:
		out.put_16(clampi(roundi(v * 100.0), -32767, 32767))
	out.put_u16(roundi(fposmod(f.rotation.y, TAU) / TAU * 65535.0))
	out.put_u8(shows & 255)
	out.put_u8(f.swing & 255)
	out.put_u8(Fighter.SITUATIONS.find(f.situation) | clampi(f.phase, 0, 15) << 4)
	out.put_u8((NetWatch.IN_THE_AIR if f.in_air() else 0) | (NetWatch.MOVING if f.move != null else 0) | (int(f.stage) << NetWatch.STAGE_BIT))
	out.put_u8(roundi(clampf(f.open_left(), 0.0, 1.0) * 255.0))
	out.put_u16(clampi(roundi(time * 1000.0), 0, 65534) if time >= 0.0 else 65535)


# One enemy out of a packet (after its number), as NetWatch's frame.
static func _row_in(b: StreamPeerBuffer, clock: float) -> Array:
	var at := Vector3(b.get_16(), b.get_16(), b.get_16()) * 0.01
	var yaw := b.get_u16() / 65535.0 * TAU
	var shows := b.get_u8()
	var swing := b.get_u8()
	var does := b.get_u8()
	var bits := b.get_u8()
	var open := b.get_u8() / 255.0
	var ms := b.get_u16()
	return [clock, at, yaw, 1.0, 0, does >> 4, shows if shows < 255 else -1, swing, does & 15, bits, open, ms * 0.001 if ms < 65535 else -1.0]


func _read(from: int, bytes: PackedByteArray) -> void:
	if bytes.size() < HEADER or (bytes.size() - HEADER) % ROW != 0:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var clock := b.get_double()
	var run := b.get_float()
	if not is_finite(clock) or not is_finite(run):
		return
	if not _runs.has(from) or clock > float(_runs[from][0]):
		_runs[from] = [clock, run]
		Net.tracks.file(_run_of(from), from, [clock, Vector3(run, 0.0, 0.0), 0.0, 0.0])
	frames_read += 1
	@warning_ignore("integer_division")
	for i in (bytes.size() - HEADER) / ROW:
		var id := b.get_u16()
		var e := _foes.get(id) as Foe
		var frame := _row_in(b, clock)
		if e != null and e.runs == from:
			e.heard = Fx.now()
			Net.tracks.file(_track(id), from, frame)
	for e: Foe in _foes.values():   # (they don't speak of it any more: it's dead, and word of that went past you as it changed hands)
		if e.runs == from and e.there and Fx.now() - maxf(e.heard, e.since) > GONE_AFTER:
			_dies(e, [], from)


# ---------------------------------------------------------------- what happens (Msg.WAVE)

# To everyone in the fight, or to one of them.
func _say(what: String, args: Array = [], to := 0) -> void:
	if not together():
		return
	var m := [Net.Msg.WAVE, Net.place(), _try, what, args]
	if to != 0:
		Net.send_to(to, m)
		return
	for id: int in _others():
		Net.send_to(id, m)


## (The leader) The place changes for wave `n`.
func say_change(n: int, layout: int, goes_in: float, comes_in: float, whole: bool, practice: bool, fast: float) -> void:
	_say("change", [n, layout, goes_in, comes_in, whole, practice, fast])


## Everyone is down: it's over, for all of you.
func say_lost() -> void:
	_say("lost")


## Once more, please: the leader's game starts it for everyone.
func ask_again() -> void:
	_say("go again", [], Net.fights.leader())


## A message about the waves (Net).
func take(from: int, m: Array) -> void:
	if not together() or m.size() < 4 or not m[1] is int or int(m[1]) != Net.place() or not m[2] is int or not _others().has(from):
		return
	var a := _arena()
	if a == null or a.get_instance_id() != _arena_id:
		return
	if int(m[0]) == Net.Msg.WAVES:
		if _in_it and int(m[2]) == _try and m[3] is PackedByteArray:
			_read(from, m[3])
		return
	if m.size() < 5 or not m[3] is String or not m[4] is Array:
		return
	for x: Variant in m[4]:
		if (x is Vector3 and not (x as Vector3).is_finite()) or (x is float and not is_finite(x)):
			return
	var what: String = m[3]
	var args: Array = m[4]
	if leads():
		match what:
			"look":
				_say("as it is", [a.number, a.stands_in(), a.practicing()] + [_foes.values().map(_row.bind(a)), a.layouts.run, a.layouts.to_move()], from)
				if a.lost:
					_say("lost", [], from)
				return
			"go again":
				if a.can_retry():
					a.retry()
				return
	elif from == Net.fights.leader():
		if what == "again":
			if _in_it and int(m[2]) != _try:
				_try = int(m[2])
				a.goes_again()
			return
		if what == "as it is":
			_as_it_is(a, int(m[2]), args)
			return
	if not _in_it:
		if from != Net.fights.leader():   # (theirs up to now are in their answer)
			_before.append([from, int(m[2]), what, args])
	elif int(m[2]) == _try:
		_happens(a, from, what, args)


func _happens(a: EndlessArena, from: int, what: String, args: Array) -> void:
	var by_leader := from == Net.fights.leader()
	match what:
		"change":
			if by_leader and NetLink.fits(args, [TYPE_INT, TYPE_INT, NetLink.NUMBER, NetLink.NUMBER, TYPE_BOOL, TYPE_BOOL, NetLink.NUMBER]):
				a.changes(int(args[0]), int(args[1]), float(args[2]), float(args[3]), args[4], args[5], float(args[6]))
			return
		"comes":
			if by_leader and NetLink.fits(args, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, TYPE_INT, NetLink.NUMBER, TYPE_BOOL]) and not _foes.has(args[0]) and a.scene_of(args[1]) != null:
				_add(args[0], args[1], args[3])
				a.sends(a.scene_of(args[1]), args[2], clampf(float(args[4]), 0.0, 30.0), args[5], args[0])
			return
		"lost":
			a.lose()
			return
		"born":
			if NetLink.fits(args, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, NetLink.NUMBER, TYPE_INT]) and not _foes.has(args[0]):
				_born(a, from, args)
			return
	var e := _foes.get(args[0]) as Foe if not args.is_empty() and args[0] is int else null
	if e == null and what == "shown":   # (its last hit made it burst)
		e = _dead.get(args[0]) as Foe
	if e == null:   # (dead already, for you: you told them, or they're about to hear)
		return
	if what == "died":
		if NetLink.fits(args, [TYPE_INT, TYPE_ARRAY]):
			_dies(e, args[1], from)
		return
	if what == "hit":
		_take_hit(e, from, args)
		return
	if what == "yours":
		if NetLink.fits(args, [TYPE_INT, TYPE_INT, NetLink.NUMBER, TYPE_DICTIONARY, TYPE_INT]) and (int(args[4]) > e.turn or int(args[4]) == e.turn and by_leader):
			e.turn = args[4]
			e.took = args[3]
			_has_left(e, float(args[2]), args[3])
			_turns_to(e, args[1])
		return
	if what == "shot down":   # (by you, and flying still)
		if NetLink.fits(args, [TYPE_INT, TYPE_VECTOR3]):
			shoots_down(e.f, args[1])
		return
	if from != e.runs:
		return
	match what:
		"left":
			if NetLink.fits(args, [TYPE_INT, NetLink.NUMBER, TYPE_DICTIONARY]):
				_has_left(e, float(args[1]), args[2])
		"part":
			if NetLink.fits(args, [TYPE_INT, TYPE_STRING, TYPE_ARRAY]):
				e.said[args[1]] = args[2]
				_part_shows(e, args[1], args[2])
		"shown":
			var p := _part(e, args[1]) if NetLink.fits(args, [TYPE_INT, TYPE_STRING]) else null
			if p != null and p.has_method(&"show_it"):
				p.call(&"show_it")


func _part(e: Foe, path: String) -> Node:
	var p: Variant = e.parts.get(path)
	return p as Node if is_instance_valid(p) and is_instance_valid(e.f) else null


func _part_shows(e: Foe, path: String, what: Array) -> void:
	var p := _part(e, path)
	if p != null and p.has_method(&"shows"):
		p.call(&"shows", what.duplicate(true).map(_with_foe))


func _with_foe(v: Variant) -> Variant:
	if not v is Dictionary or not (v as Dictionary).has("foe"):
		return v
	var e := _foes.get((v as Dictionary).get("foe", 0)) as Foe
	return e.f if e != null and is_instance_valid(e.f) else null


func _has_left(e: Foe, health: float, took: Dictionary) -> void:
	if health < 0.0:
		return
	e.health = health
	var last := int(took.get(Net.my_id(), 0))
	e.on_the_way = e.on_the_way.filter(func(h: Array) -> bool: return int(h[0]) > last)
	if is_instance_valid(e.f) and e.f.strings != null:
		e.f.strings.has_left(health - e.on_the_way.reduce(func(sum: float, h: Array) -> float: return sum + float(h[1]), 0.0))


# It's dead for `from`: so it is for you, whoever runs it.
func _dies(e: Foe, hit: Array, from: int) -> void:
	died_there += 1
	_foes.erase(e.id)
	if is_instance_valid(e.f) and not e.f.health.is_dead:
		var h := FighterStrings.unpack(e.f, hit, _friend(from))
		if e.f.strings != null:
			_dead[e.id] = e
			e.f.strings.dies(h)
		else:
			hits_taken += 1
			FighterStrings.lands(e.f, h, e.f.health.health, true)
	Net.tracks.forget(_track(e.id))


func _born(a: EndlessArena, from: int, args: Array) -> void:
	var scene := a.scene_of(args[1])
	var mother := _foes.get(args[4]) as Foe
	if scene == null or (int(args[4]) != 0 and mother == null):   # (she's dead already, so it soon is too)
		return
	var e := _add(args[0], args[1], from)
	e.mother = args[4]
	a.has_young(scene, mother.f if mother != null and is_instance_valid(mother.f) else null, args[2], float(args[3]), args[0])


## You shot down what `by` threw at a friend (Shot): the real one flies in one of their games.
func say_shot_down(by: Fighter, at: Vector3) -> void:
	var e := _of(by)
	if e != null:
		_say("shot down", [e.id, at])


## The one `by` threw that's nearest to `at` goes off, if it's a real one. Returns it.
static func shoots_down(by: Fighter, at: Vector3) -> Shot:
	var best: Shot = null
	if is_instance_valid(by) and by.is_inside_tree():
		for n in by.get_tree().get_nodes_in_group("shots"):
			var s := n as Shot
			if s != null and s.shooter == by and not (s.cosmetic or s.ended or s.is_parried or s.def.shoot_size <= 0.0) \
					and (best == null or s.global_position.distance_to(at) < best.global_position.distance_to(at)):
				best = s
	if best != null:
		best.set_off()
	return best


# Your hit on one that another game runs (FighterStrings).
func _on_your_hit(h: HitInfo, r: HitResult, e: Foe) -> void:
	hits_told += 1
	if r.killed:
		_say("died", [e.id, FighterStrings.pack(e.f, h)])
		return
	_hits += 1
	var m := [e.id, _hits, r.damage, FighterStrings.pack(e.f, h)]
	e.on_the_way.append([_hits, r.damage, m])
	_say("hit", m, e.runs)


# A friend's hit on one you run. (It has turned to somebody else meanwhile: they hear so, and say it again there.)
func _take_hit(e: Foe, from: int, args: Array) -> void:
	if not NetLink.fits(args, [TYPE_INT, TYPE_INT, NetLink.NUMBER, TYPE_ARRAY]) or e.runs != Net.my_id():
		return
	if not e.there:
		e.early.append([from, args])
		return
	if not is_instance_valid(e.f) or e.f.health.is_dead or int(args[1]) <= int(e.took.get(from, 0)):
		return
	var h := FighterStrings.unpack(e.f, args[3], _friend(from))
	if h == null:
		return
	hits_taken += 1
	e.took[from] = args[1]
	FighterStrings.lands(e.f, h, clampf(float(args[2]), 0.0, 100000.0), false)


# ---------------------------------------------------------------- coming in in the middle of it

# (The leader) All there is to know of one of them.
func _row(e: Foe, a: EndlessArena) -> Array:
	var there := is_instance_valid(e.f)
	var at: Vector3 = e.f.global_position if there else a.comes_at(e.id)
	return [e.id, e.file, at, e.f.rotation.y if there else 0.0, e.runs, e.f.health.health if there else -1.0, e.mother, 0.0 if there else a.comes_in(e.id), e.turn, _parts_now(e)]


func _remember_you() -> void:
	var me := Players.local()
	if me != null:
		_you_were = {fight = Net.fights.fight.id, this_try = _try, health = me.health, down = Net.down.down}


# (You started the mode again by yourself, in the middle of this same try.)
func _as_you_were() -> void:
	var me := Players.local()
	if me == null or _you_were.is_empty() or _you_were.fight != Net.fights.fight.id or _you_were.this_try != _try:
		return
	me.health = minf(me.health, float(_you_were.health))
	if _you_were.down:
		me.health = 0.0
		Net.down.go_down(me)


func _as_it_is(a: EndlessArena, which_try: int, args: Array) -> void:
	if _in_it or not NetLink.fits(args, [TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_ARRAY, NetLink.NUMBER, NetLink.NUMBER]):
		return
	_try = which_try
	_in_it = true
	a.is_at(args[0], args[1], args[2], float(args[4]), float(args[5]))
	_as_you_were()
	for row: Variant in args[3]:
		if not row is Array or not NetLink.fits(row, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, NetLink.NUMBER, TYPE_INT, NetLink.NUMBER, TYPE_INT, NetLink.NUMBER, TYPE_INT, TYPE_DICTIONARY]):
			continue
		var scene := a.scene_of(row[1])
		if scene == null or not (row[2] as Vector3).is_finite():
			continue
		var e := _add(row[0], row[1], row[4])
		e.health = float(row[5])
		e.mother = row[6]
		e.turn = row[8]
		for path: Variant in row[9]:   # (also of those you still run yourself: you started again and know nothing of them)
			if path is String and row[9][path] is Array:
				e.said[path] = row[9][path]
		if e.mother != 0:
			var mother := _foes.get(e.mother) as Foe
			a.has_young(scene, mother.f if mother != null and is_instance_valid(mother.f) else null, row[2], float(row[3]), e.id)
		else:
			a.sends(scene, row[2], clampf(float(row[7]), 0.0, 30.0), float(row[7]) > 0.1, e.id)
	var before := _before
	_before = []
	for b: Array in before:
		if b[1] == _try:
			_happens(a, b[0], b[2], b[3])
