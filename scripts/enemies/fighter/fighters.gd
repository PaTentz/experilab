class_name Fighters
extends RefCounted
## Every kit enemy and boss alive in the game, in one list (docs/boss_kit.md, "Many fighters").
## Each Fighter joins when it's ready and leaves when it's freed, so asking is cheap: no tree
## search, no polling. Systems that watch fighters (rip it out, the style meter, the fight UI,
## the Lab, recordings) listen to `events` instead of looking for them.
##   all()            every fighter (dead ones too, until their body goes)
##   near(at, r)      the ones within r metres (alive)
##   any_fighting()   is anything fighting you right now
##   events.joined(f) / events.left(f) / events.died(f)
##
## The group rule lives here too: attack tickets (only so many attack you at once; the rest
## keep their distance and wait their turn) and the pack (one that notices you calls the
## ones near it).

## A signal holder (a static class can't have signals).
class Events:
	extends RefCounted
	signal joined(f: Fighter)
	signal left(f: Fighter)
	signal died(f: Fighter)
	signal glint(f: Fighter, at: Node3D, left: float)   ## a blow you can parry lands in `left` seconds, from `at` (its limb)


const CELL := 4.0         ## the cell size of the grid they're looked up in by where they stand, metres
const WAITS_TICKS := 20   ## one that asked for its turn within this many ticks is waiting for it (they ask 4 times a second)

static var events := Events.new()
static var _all: Array[Fighter] = []
static var _grid := {}   # Vector2i cell -> [fighter, where it stood this tick] for each living one in it
static var _grid_tick := -1
static var _cells: Array = []   # the grid's cells in order (row by row), for a look that covers more cells than are taken
static var _music_on := false   # (a fighter's music is playing: Music.fight)

## Lab > Enemies > All enemies > enemy_attackers: how many tickets the enemies around one player share: an attack takes its
## FighterDef.attack_cost (most 2, a few 1 or 3; the bosses and Winch 0: they never wait), so 3 = one of 2 and one of 1, or three of 1. The rest wait their turn. More = a crowd that swarms you; less = one at a time, readable.
static var attack_tickets := 3
## Lab > Enemies > All enemies > enemy_shooters: how many may shoot at one player at once, apart from the ones that attack up close
## (MoveDef.only_shoots). Each counts as one, whatever its attack_cost; with a cost of 0 it never waits here either.
static var shooters := 10
## The fight you're in lets more attack at once than that (Encounter.at_once, FightArena.at_once; two
## fights on together: the most of the two). 0 = it doesn't say. Up close only. Set by fight_on() and fight_over().
static var fight_tickets := 0
## Lab > Enemies > All enemies > enemy_pack_range: one that notices you calls the idle ones within this many metres (its pack)
## to the fight too. 0 = each one notices you on its own.
static var pack_range := 12.0

static var _holders := {}   # target instance id -> {fighter instance id: cost}
static var _fights := {}    # the fights that are on: instance id -> the tickets it allows


## This fight is on, and lets this many tickets' worth of enemies attack at once (0 = the usual number).
static func fight_on(fight: Node, tickets: int) -> void:
	_fights[fight.get_instance_id()] = tickets
	fight_tickets = _fights.values().max()


static func fight_over(fight: Node) -> void:
	_fights.erase(fight.get_instance_id())
	fight_tickets = 0 if _fights.is_empty() else _fights.values().max()


static func join(f: Fighter) -> void:
	if _all.has(f):
		return
	_all.append(f)
	_grid_tick = -1   # (the grid again at the next ask)
	events.joined.emit(f)


static func leave(f: Fighter) -> void:
	if not _all.has(f):
		return
	_all.erase(f)
	_grid_tick = -1
	release(f)
	if _music_on:
		music_check()   # (it went mid-fight: an arena left, a group cleared away)
	events.left.emit(f)


## Every fighter there is (don't change the array you get).
static func all() -> Array[Fighter]:
	return _all


## The living ones within `r` metres of `at`. (A coarse grid of where they stand, built once a
## physics tick, so a crowd keeping apart doesn't test everyone against everyone.)
static func near(at: Vector3, r: float) -> Array[Fighter]:
	var out: Array[Fighter] = []
	var r2 := r * r
	var grid := _grid_now()
	var from := Vector2i(floori((at.x - r) / CELL), floori((at.z - r) / CELL))
	var to := Vector2i(floori((at.x + r) / CELL), floori((at.z + r) / CELL))
	if (to.x - from.x + 1) * (to.y - from.y + 1) > grid.size():   # (far round: only the cells somebody stands in, in the same order)
		if _cells.is_empty():
			_cells = grid.keys()
			_cells.sort()
		for c: Vector2i in _cells:
			if c.x >= from.x and c.x <= to.x and c.y >= from.y and c.y <= to.y:
				_those_in(grid[c], at, r2, out)
		return out
	for cx in range(from.x, to.x + 1):
		for cz in range(from.y, to.y + 1):
			var cell: Variant = grid.get(Vector2i(cx, cz))
			if cell != null:
				_those_in(cell, at, r2, out)
	return out


## Is one of the living ones within `r` metres of `at` like that (`ok`: a fighter -> true)? It stops at the first: cheaper than near() when that's all you ask.
static func any_near(at: Vector3, r: float, ok: Callable) -> bool:
	var r2 := r * r
	for cell: Array in _grid_now().values():
		for e: Array in cell:
			if (e[1] as Vector3).distance_squared_to(at) <= r2 and is_instance_valid(e[0]) and not (e[0] as Fighter).health.is_dead and ok.call(e[0]):
				return true
	return false


# The living ones of a cell at most that far (squared) from `at`, into `out`.
static func _those_in(cell: Array, at: Vector3, r2: float, out: Array[Fighter]) -> void:
	for e: Array in cell:
		if (e[1] as Vector3).distance_squared_to(at) <= r2 and is_instance_valid(e[0]) and not (e[0] as Fighter).health.is_dead:
			out.append(e[0])


## How far and which way `f` should step to keep `spread` metres from the others (flat; each
## closer one pushes it by how much too close it is). From the grid: no list made.
static func push_apart(f: Fighter, spread: float) -> Vector3:
	var out := Vector3.ZERO
	var at := f.global_position
	var grid := _grid_now()
	for cx in range(floori((at.x - spread) / CELL), floori((at.x + spread) / CELL) + 1):
		for cz in range(floori((at.z - spread) / CELL), floori((at.z + spread) / CELL) + 1):
			var cell: Variant = grid.get(Vector2i(cx, cz))
			if cell == null:
				continue
			for e: Array in cell:
				if e[0] == f:
					continue
				var away: Vector3 = at - (e[1] as Vector3)
				if away.length_squared() > spread * spread:   # (as near(): within spread, in 3D)
					continue
				away.y = 0.0
				var l := away.length()
				out += (away / l if l > 0.01 else f.global_basis.x) * (spread - l)
	return out


static func _grid_now() -> Dictionary:
	var tick := Engine.get_physics_frames()
	if tick != _grid_tick:
		_grid_tick = tick
		_grid.clear()
		_cells.clear()
		for f in _all:
			if is_instance_valid(f) and not f.health.is_dead:
				var c := Vector2i(floori(f.global_position.x / CELL), floori(f.global_position.z / CELL))
				if not _grid.has(c):
					_grid[c] = []
				_grid[c].append([f, f.global_position])
	return _grid


## Is any fighter in a fight (has seen you, alive)?
static func any_fighting() -> bool:
	for f in _all:
		if f.fighting():
			return true
	return false


## The boss (or mini-boss) your fight is about, the one with the big bar and the purple mark: the arena's main one, else the nearest
## that's fighting you. Null if none.
static func boss_in_focus(player: Player, arena: FightArena) -> Fighter:
	if arena != null:
		var m := arena.main_fighter()
		if m != null and m.def.tier >= FighterDef.Tier.MINI_BOSS and (m.fighting() or arena.lost):
			return m
	var best: Fighter = null
	for f in _all:
		if f.def.tier >= FighterDef.Tier.MINI_BOSS and f.fighting():
			if best == null or (player != null and f.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
				best = f
	return best


# ---------------------------------------------------------------- the group rule

## May `f` start the attack `m` on its target now? It takes a ticket (its def's attack_cost) if
## enough are free around that target, and keeps it until release(). A cost of 0 (a boss, Winch)
## always may. One it already holds: yes. One that only shoots waits for the other shooters, not for
## the ones up close, and they don't wait for it.
static func take_ticket(f: Fighter, m: MoveDef = null) -> bool:
	var cost := f.def.attack_cost if f.def != null else 1
	if f.target == null:
		return true
	var now := Engine.get_physics_frames()
	if f.def != null and f.def.take_turns > 0:
		f.asked_turn = now
		if not _its_turn(f, now):
			return false
	if cost <= 0:
		f.had_turn = now
		return true
	var key := f.target.get_instance_id()
	var held: Dictionary = _holders.get(key, {})
	var me := f.get_instance_id()
	if held.has(me):
		return true
	var shoots := m != null and m.only_shoots()
	var used := 0
	for id: int in held.keys():
		var o := instance_from_id(id) as Fighter if is_instance_id_valid(id) else null
		if o == null or not o.holds_ticket():
			held.erase(id)   # (gone, or no longer attacking: its ticket is free)
		elif o.move.only_shoots() == shoots:   # (as what it's doing now: a shot can lead into a blow)
			used += 1 if shoots else int(held[id])
	if used > 0 and used + (1 if shoots else cost) > (shooters if shoots else maxi(attack_tickets, fight_tickets)):   # (one alone may always attack, whatever its cost)
		return false
	held[me] = cost
	_holders[key] = held
	f.had_turn = now
	return true


# FighterDef.take_turns: fewer than that of its kind near it are winding an attack up or in it, and none that
# waits (it asked a moment ago) had its last turn longer ago than this one.
static func _its_turn(f: Fighter, now: int) -> bool:
	var n := 0
	for o in _all:
		if o == f or not is_instance_valid(o) or o.def != f.def or o.health.is_dead or o.global_position.distance_to(f.global_position) > f.def.turns_within:
			continue
		if o.situation == &"move" and o.move != null and o.move.is_attack():
			n += 1 if o.stage != Fighter.Stage.RECOVER and not o.legs.waits else 0
		elif o.had_turn < f.had_turn and now - o.asked_turn <= WAITS_TICKS:
			return false
	return n < f.def.take_turns


## Does `f` attack on a ticket (take_ticket gave it one)?
static func has_ticket(f: Fighter) -> bool:
	return _holders.values().any(func(held: Dictionary) -> bool: return held.has(f.get_instance_id()))


## `f` is done attacking: its ticket is free for the next one.
static func release(f: Fighter) -> void:
	var me := f.get_instance_id()
	for key: int in _holders.keys():
		var held: Dictionary = _holders[key]
		held.erase(me)
		if held.is_empty():
			_holders.erase(key)


## How many tickets are taken around `target` by the ones up close, or with `shooting` how many shoot at it (tests).
static func tickets_taken(target: Node3D, shooting := false) -> int:
	if target == null:
		return 0
	var used := 0
	for id: int in (_holders.get(target.get_instance_id(), {}) as Dictionary):
		var o := instance_from_id(id) as Fighter if is_instance_id_valid(id) else null
		if o != null and (o.move != null and o.move.only_shoots()) == shooting:
			used += 1 if shooting else int(_holders[target.get_instance_id()][id])
	return used


## `f` noticed you: the idle ones of its pack (within pack_range) come too.
static func call_pack(f: Fighter) -> void:
	if pack_range <= 0.0:
		return
	for o in near(f.global_position, pack_range):
		if o != f and o.situation == &"idle" and o.brain_on and o.pack_answers():
			o.notice()


# ---------------------------------------------------------------- fight music

## The fight music follows the fighters: the strongest one fighting you that has music (its
## phase's, else its own) sets the track; when none is left, the place's music comes back. A
## fighter calls this when it notices you, changes phase or dies.
static func music_check() -> void:
	var best: Fighter = null
	for f in _all:
		if f.fighting() and f.music_now() != null and (best == null or f.def.tier > best.def.tier):
			best = f
	if best != null:
		Music.fight(best.music_now())
		_music_on = true
	elif _music_on:
		_music_on = false
		Music.fight_over()
