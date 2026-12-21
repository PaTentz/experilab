extends RefCounted
## One fight of RITUAL LOOP: the ring, the flame, your hand, the thing in the middle. Pure rules, no drawing.
## Every step: (one swap) -> the rune under the flame fires -> a lap that ends sets off your rite -> burn bites ->
## it does the move it showed -> your shield fades by half -> the flame moves on; that rune is now SEALED.
## Nothing random happens after you press the key: only which move joins the end of its queue is drawn from its deck.

const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")

const ANGER_EVERY := 10
const BURN_CAP := 16
const CURSE_COST := 6
const HATCH := 3
const HAND := 4
const MAX_SLOTS := 8

## The six rings you can play as. Each changes how the flame runs or what a swap is.
const CIRCLE := 0
const TWINS := 1
const PENDULUM := 2
const EIGHT := 3
const WOUND := 4
const CLOSED := 5

## Rites: best first. Numbers are for a ring of 5; each slot more adds 35%.
const RITE_NONE := 0
const TRINITY := 1
const BRAID := 2
const LITANY := 3
const DEVOTION := 4
const RITE_NAMES := ["", "TRINITY", "BRAID", "GATHERING", "DEVOTION"]

# the ring
var ring: Array[int] = []
var grow: Array[int] = []      # bonus a slot earned this fight
var age: Array[int] = []       # times the rune in it fired since it was put there
var idle: Array[int] = []      # steps since the slot last fired
var rust: Array[int] = []      # 1: it misfires next time
var nail: Array[int] = []      # steps it can't be swapped
var moved: Array[int] = []     # 1: you swapped it this fight
var egg: Array[int] = []       # steps until the egg in it hatches
var gone: Array[int] = []      # steps until an eaten slot grows back (the flame jumps it)
var shape := CIRCLE
var path: Array[int] = []      # the slots in the order the flame visits them
var nbr: Array = []            # each slot's neighbours
var opp: Array[int] = []       # each slot's opposite
var at := 0                    # where the flame is on its path (flame = path[at])
var hand: Array[int] = []
var hand_max := HAND
var stolen: Array[int] = []
var lost: Array[int] = []      # your runes that curses, eggs and Eater swallowed (back after the fight)

var flame := 0
var dir := 1
var steps := 0
var lap_steps := 0
var laps := 0
var lap_swaps := 0
var lap_hurt := 0
var used := 0                  # bits: Turn, Skip, Again already worked this lap

# you
var hp := 60
var hp_max := 60
var shield := 0
var keep := false              # the shield doesn't fade this step
var thorns := 0
var reflect := 0
var echo := false
var hunger := 0
var last := 0                  # the last rune that fired
var fury := 0
var coal := 0
var blooms := 0
var graves := 0
var swapped := false
var picks := 1                 # seal breaks left (Bent Nail)
var swaps := 1                 # swaps left this step
var fired := 0                 # bits: rune kinds that fired this lap (the Bookkeeper reads it)
var winds := 0                 # Unpaid Debt left
var rites_done := 0            # bits
var charms := {}

# it
var key := ""
var crowned := -1
var e_hp := 1
var e_max := 1
var e_block := 0
var burn := 0
var hexed := false
var swell := 0
var boss := false
var toll := 0
var noon := false
var drops := 0
var armour := 0
var fine := 0
var hides := false
var order := false
var lesson := false            # a new player's first fight (E.LESSON): the teacher walks you through it
var two := false               # two bodies: e_hp is the right one, e2_hp the left
var e2_hp := 0
var foe := -1                  # Ouroboros' own flame: the slot it's on
var phase := 0
var phases: Array = []
var mute := -1                 # a family that is silent...
var mute_t := 0                # ...for this many steps
# the night's omen and depth
var m_anger := ANGER_EVERY
var m_hit := 100
var m_mine := 100
var m_rite := 100
var m_curse := CURSE_COST
var m_still := false           # nothing fades
var queue: Array = []          # [kind, value, times, slot]: its next moves; slot = what a ring attack will hit
var deck: Array = []
var full_deck: Array = []
var rng := 1
var dealt_n := 0               # moves drawn so far
var blind := false             # a bot's what-if: beyond the 3 shown moves it only sees an average one
var took := 0                  # damage it took this step
var biggest := 0

# what happened, for the screen (and the tally)
var rec := true
var ev: Array = []
var t_curses := 0
var t_rites := 0
var t_hurt := 0
var t_blocked := 0


# ------------------------------------------------------------------ setup
func start(enemy: String, ring_: Array, hand_: Array, hp_: int, hp_max_: int, seed_: int, crown := -1, charms_ := {}, strength := 1.0,
		shape_ := CIRCLE, mods := {}, their_ring := []) -> void:
	key = enemy
	var d: Dictionary = E.T[enemy]
	crowned = crown
	charms = charms_
	shape = shape_
	hand_max = 0 if shape == CLOSED else HAND + (1 if charms.has("sixth") else 0)
	ring.assign(ring_)
	hand.assign(hand_)
	var n := ring.size()
	for a: Array in [grow, age, idle, rust, nail, moved, egg, gone]:
		a.resize(n)
		a.fill(0)
	_lay_out()
	dir = -1 if mods.get("backwards", false) else 1
	at = 0
	flame = path[0]
	hp = hp_
	hp_max = hp_max_
	m_anger = mods.get("anger", ANGER_EVERY)
	if charms.has("candle"):
		m_anger += 5
	if charms.has("plates"):
		m_anger = maxi(3, m_anger - 2)
		shield = 14
	m_hit = mods.get("hit", 100)
	m_mine = mods.get("mine", 100) * (37 if shape == TWINS else 100) / 100
	m_rite = mods.get("rite", 100) * (62 if shape == TWINS else 100) / 100
	m_curse = mods.get("curse", CURSE_COST)
	if charms.has("scab"):
		m_curse = 2
	m_still = mods.get("still", false)
	e_max = int(round(d["hp"] * strength * (1.3 if crown >= 0 else 1.0)))
	e_hp = e_max
	boss = d.get("boss", false)
	toll = d.get("toll", 0)
	noon = d.get("noon", false)
	drops = d.get("drops", 0)
	armour = d.get("armour", 0)
	fine = d.get("fine", 0)
	hides = d.get("hides", false)
	order = d.get("order", false)
	two = d.get("two", false)
	e2_hp = e_max if two else 0
	foe = (n >> 1) if d.get("foe", false) else -1
	phases = d.get("phases", [])
	picks = 1 if charms.has("lockpick") else 0
	winds = 1 if charms.has("secondwind") else 0
	swaps = 2 if charms.has("twohands") else 1
	full_deck = d["deck"].duplicate()
	if d.get("mirror", false) and not their_ring.is_empty():
		full_deck = E.mirror_deck(their_ring)
	if crown >= 0:
		full_deck.append(E.CROWNS[crown])
	if mods.get("plague", false):
		full_deck.append([E.CURSE, 0])
	rng = (seed_ * 2654435761 + 12345) & 0x7fffffff
	deck = []
	queue = []
	for k in 3:
		_deal()


## Who is whose neighbour, who is opposite, and the flame's way round: the only thing that differs between rings.
func _lay_out() -> void:
	var n := ring.size()
	path = []
	nbr = []
	opp = []
	match shape:
		PENDULUM:
			for i in n:
				path.append(i)
			for i in range(n - 2, 0, -1):
				path.append(i)
			for i in n:
				var a := []
				if i > 0:
					a.append(i - 1)
				if i < n - 1:
					a.append(i + 1)
				nbr.append(a)
				opp.append(n - 1 - i)
		EIGHT:
			# slot 0 is the crossing; 1..h is one loop, h+1..n-1 the other
			var h := n >> 1
			path.append(0)
			for i in range(1, h + 1):
				path.append(i)
			path.append(0)
			for i in range(h + 1, n):
				path.append(i)
			for i in n:
				nbr.append([])
			for k in path.size():
				var a: int = path[k]
				var b: int = path[(k + 1) % path.size()]
				if b not in nbr[a]:
					nbr[a].append(b)
				if a not in nbr[b]:
					nbr[b].append(a)
			opp.append(h)
			for i in range(1, n):
				opp.append(mini(n - 1, i + h) if i <= h else i - h)
		_:
			for i in n:
				path.append(i)
				nbr.append([posmod(i - 1, n), (i + 1) % n])
				opp.append((i + (n >> 1)) % n)
	if charms.has("opposites"):
		for i in n:
			if opp[i] != i and opp[i] not in nbr[i]:
				nbr[i].append(opp[i])


## The slot the flame will be on k steps from now, if nothing turns it.
func where(k: int) -> int:
	return path[posmod(at + dir * k, path.size())]


func _rand(n: int) -> int:
	rng = (rng * 1103515245 + 12345) & 0x7fffffff
	return (rng >> 8) % n


## Adds the next move to the queue. Its slot is chosen now, so what you see is what will happen.
func _deal() -> void:
	dealt_n += 1
	var k := queue.size()          # it happens k steps from now
	if toll > 0 and dealt_n % 5 == 0:
		queue.append([E.HIT, toll, 1, -1])
		return
	if blind:
		queue.append([E.HIT, 4 if e_max < 100 else (5 if e_max < 180 else 6), 1, -1])
		return
	if deck.is_empty():
		_shuffle_deck()
	var m: Array = deck.pop_back()
	if dealt_n <= 2 and _is_ring(m[0]):       # nothing touches your ring in the first 2 steps
		deck.push_front(m)
		m = [E.HIT, 4]
	var slot := -1
	if _is_ring(m[0]):
		slot = _aim(m[0], k)
	queue.append([m[0], m[1], m[2] if m.size() > 2 else 1, slot])


## A fresh deck, shuffled; two attacks on your ring never come back to back if it has anything else to do.
func _shuffle_deck() -> void:
	deck = full_deck.duplicate()
	if order:
		deck.reverse()
		return
	for i in range(deck.size() - 1, 0, -1):
		var j := _rand(i + 1)
		var x = deck[i]
		deck[i] = deck[j]
		deck[j] = x
	var before: bool = not queue.is_empty() and _is_ring(queue[-1][0])
	for i in range(deck.size() - 1, -1, -1):  # dealt from the back
		if before and _is_ring(deck[i][0]):
			for j in range(i - 1, -1, -1):
				if not _is_ring(deck[j][0]):
					var x = deck[i]
					deck[i] = deck[j]
					deck[j] = x
					break
		before = _is_ring(deck[i][0])


## A new player's first fight: the moves come in a fixed order (E.LESSON) and it has less health.
func make_lesson() -> void:
	lesson = true
	order = true
	full_deck = E.LESSON.duplicate(true)
	e_max = E.LESSON_HP
	e_hp = e_max
	deck = []
	queue = []
	dealt_n = 0
	for k in 3:
		_deal()


static func _is_ring(kind: int) -> bool:
	return (kind >= E.RUST and kind <= E.STEAL) or (kind >= E.EGG and kind <= E.EAT) or kind == E.MUTE or kind == E.BOTH


## Which slot a ring attack k steps from now will hit: 2 to 4 steps ahead of the flame by then, so there's time to answer.
## An egg goes right behind the flame: nearly a whole lap away.
func _aim(kind: int, k: int) -> int:
	var n := ring.size()
	if kind == E.EGG:
		return where(k - 1)
	if kind == E.STEAL:
		return _rand(64)
	if kind == E.TURN or kind == E.MUTE:
		return -1
	var off := 2 + _rand(3)
	var here := where(k)
	for t in n:
		var s := where(k + off + t)
		if s == here:
			continue
		var taken := false
		for q: Array in queue:
			if q[3] == s and q[0] != E.STEAL:
				taken = true
		if not taken and ring[s] < R.CURSE:
			return s
	return where(k + 2)


# ------------------------------------------------------------------ asking
func status() -> int:             # 0 playing, 1 won, 2 lost
	return 1 if e_hp <= 0 and e2_hp <= 0 else (2 if hp <= 0 else 0)


func anger() -> int:
	@warning_ignore("integer_division")
	return steps / m_anger


func sealed(slot: int) -> bool:
	return slot == flame or (shape == TWINS and slot == opp[flame])


func can_swap(slot: int) -> bool:
	if swaps <= 0 or nail[slot] > 0 or gone[slot] > 0:
		return false
	return not sealed(slot) or picks > 0 or (shape == WOUND and hp > 3)


func count(f: int) -> int:
	var n := 0
	for r in ring:
		if r < R.CURSE and R.T[r & 63][1] == f:
			n += 1
	return n


func slot_fam(i: int) -> int:
	if rust[i] > 0 or gone[i] > 0 or ring[i] >= R.CURSE:
		return -1
	var f: int = R.T[ring[i] & 63][1]
	return -1 if f == mute and mute_t > 0 else f


## The rite this ring would set off now: [kind, family (Trinity), slots that make it].
func rite() -> Array:
	var f: Array[int] = []
	var bad := -1
	var bads := 0
	for i in ring.size():
		var x := slot_fam(i)
		f.append(x)
		if x < 0:
			bads += 1
			bad = i
	var best := _rite_of(f)
	if bads > 0 and charms.has("stubborn"):      # one spoiled slot counts as whatever helps most
		for x in 6:
			f[bad] = x
			var r := _rite_of(f)
			if r[0] > best[0]:
				best = r
	return best


func _rite_of(f: Array[int]) -> Array:
	var n := f.size()
	var seen := 0
	var clean := true
	for x in f:
		if x < 0:
			clean = false
		else:
			seen |= 1 << x
	if clean:
		var kinds := 0
		for x in 6:
			kinds += (seen >> x) & 1
		if kinds == 1:
			return [DEVOTION, f[0], range(n)]
		if kinds >= 5:
			return [LITANY, -1, range(n)]
		if kinds == 2:
			var same := 0
			for i in path.size():
				if f[path[i]] == f[path[(i + 1) % path.size()]]:
					same += 1
			if same <= (n & 1 if shape != PENDULUM else 0):
				return [BRAID, -1, range(n)]
	var pref := [BLADE_, BLOOD_, WARD_, FIRE_, ECHO_, GROWTH_]
	var m := path.size()
	for want: int in pref:
		for i in m:
			var a := path[i]
			var b := path[(i + 1) % m]
			var c := path[(i + 2) % m]
			if f[a] == want and f[b] == want and f[c] == want and a != c:
				return [TRINITY, want, [a, b, c]]
	return [RITE_NONE, -1, []]

const LONE := ["lone0", "lone1", "lone2", "lone3", "lone4", "lone5"]
const BLADE_ := 0
const WARD_ := 1
const FIRE_ := 2
const ECHO_ := 3
const GROWTH_ := 4
const BLOOD_ := 5


## What a rite is worth right now: {"hit", "shield", "burn", "heal", "grow", "echo"}.
func rite_gives(r: Array) -> Dictionary:
	var p := (1.0 + (ring.size() - 5) * 0.35) * m_rite / 100.0
	var o := {"hit": 0, "shield": 0, "burn": 0, "heal": 0, "grow": 0, "echo": false}
	match r[0]:
		DEVOTION:
			o["hit"] = int(round(40 * p))
		LITANY:
			o["hit"] = int(round(12 * p))
			o["shield"] = int(round(9 * p))
			o["heal"] = int(round(2 * p))
		BRAID:
			o["hit"] = int(round(16 * p))
			o["shield"] = int(round(9 * p))
		TRINITY:
			match r[1]:
				BLADE_: o["hit"] = int(round(14 * p))
				WARD_: o["shield"] = int(round(17 * p))
				FIRE_: o["burn"] = int(round(8 * p))
				ECHO_:
					o["hit"] = int(round(13 * p))
					o["echo"] = true
				GROWTH_:
					o["hit"] = int(round(9 * p))
					o["grow"] = 1
				BLOOD_:
					o["hit"] = int(round(11 * p))
					o["heal"] = int(round(5 * p))
	return o


# ------------------------------------------------------------------ your one swap
func swap(slot: int, h: int) -> bool:
	if slot < 0 or slot >= ring.size() or h < 0 or h >= hand.size() or not can_swap(slot) or status() != 0:
		return false
	if hand[h] >= R.CURSE:
		return false               # a curse in your hand is dead weight
	_break_seal(slot)
	var old := ring[slot]
	ring[slot] = hand[h]
	if old == R.ASH or old == R.EGG:
		hand.remove_at(h)
	else:
		hand[h] = old
	_touched(slot)
	_swap_done()
	return true


## The Closed Hand's swap: two slots of the ring trade places. (Onto an egg: it's crushed.)
func swap_slots(a: int, b: int) -> bool:
	if shape != CLOSED or a == b or a < 0 or b < 0 or a >= ring.size() or b >= ring.size() or status() != 0:
		return false
	if not can_swap(a) or not can_swap(b):
		return false
	for x in [a, b]:
		_break_seal(x)
	var t := ring[a]
	ring[a] = ring[b]
	ring[b] = t
	for x in [a, b]:
		if ring[x] == R.EGG:
			ring[x] = lost.pop_back() if not lost.is_empty() else R.ASH
		_touched(x)
	_swap_done()
	return true


func _break_seal(slot: int) -> void:
	if sealed(slot):
		if picks > 0:
			picks -= 1
		else:
			_bleed(3)


func _touched(slot: int) -> void:
	egg[slot] = 0
	grow[slot] = 0
	age[slot] = 0
	idle[slot] = 0
	moved[slot] = 1                   # rust stays: it's the slot that's rusty, not the rune
	for s: int in nbr[slot]:
		if ring[s] & 63 == 40 and ring[s] < R.CURSE and rust[s] == 0:
			_shield(R.T[40][6 if ring[s] >= R.CARVED else 4], s)


func _swap_done() -> void:
	swaps -= 1
	swapped = true
	lap_swaps += 1
	if charms.has("twohands") and swaps == 0:
		hp = maxi(1, hp - 1)


# ------------------------------------------------------------------ one step
func step() -> Array:
	ev = []
	took = 0
	keep = false
	thorns = 0
	reflect = 0
	var n := ring.size()
	var s := flame
	var stay := false
	var jump := false
	var id := _burn_slot(s, true)
	if shape == TWINS and opp[s] != s:
		_burn_slot(opp[s], false)
	match id:
		29:
			if used & 1 == 0:
				used |= 1
				dir = -dir
				_say("turn", s, dir)
		30:
			if used & 2 == 0:
				used |= 2
				jump = true
		31:
			if used & 4 == 0:
				used |= 4
				stay = true
	lap_steps += 1
	if lap_steps >= n:
		if status() == 0:
			_do_rite()
			if charms.has("quiet") and lap_swaps == 0:
				_shield(8, -1)
			if charms.has("clean") and lap_hurt == 0:
				_heal(2)
		lap_steps = 0
		lap_swaps = 0
		lap_hurt = 0
		used = 0
		fired = 0
		laps += 1
	if burn > 0 and status() == 0:
		_say("burn", -1, burn)
		_hit(burn, -1, false)
		if not (m_still or coal > 0 or (charms.has("hoard2") and count(FIRE_) >= 3 and steps % 2 == 0)):
			burn -= 1
	coal = maxi(0, coal - 1)
	if status() == 0:
		_enemy_move()
	if drops > 0 and took >= drops:
		_give_back()
	if not keep and not m_still:
		var half := shield >> 1
		if charms.has("hoard1") and count(WARD_) >= 4:
			half = maxi(half, shield - 5)
		shield = half
	for i in n:
		idle[i] += 1
		if nail[i] > 0:
			nail[i] -= 1
		if gone[i] > 0:
			gone[i] -= 1
	mute_t = maxi(0, mute_t - 1)
	if not stay:
		var m := path.size()
		at = posmod(at + dir * (2 if jump else 1), m)
		for t in m:                          # it jumps a slot that was eaten
			if gone[path[at]] == 0:
				break
			at = posmod(at + dir, m)
		flame = path[at]
	if foe >= 0:
		foe = posmod(foe - 1, n)
	steps += 1
	swapped = false
	swaps = 2 if charms.has("twohands") else 1
	if hp <= 0 and winds > 0 and status() != 1:
		winds -= 1
		hp = 1
		_say("debt", -1, 1)
	if status() == 1:
		hp = maxi(1, hp)                     # it's dead: so you are not
		if charms.has("slaughter") and took >= 15:
			_heal(4)
	elif phase < phases.size() and e_hp * (phases.size() + 1) <= e_max * (phases.size() - phase):
		full_deck = phases[phase].duplicate()
		deck = []
		phase += 1
		_say("phase", -1, phase)
	queue.pop_front()
	_deal()
	return ev


## The flame burns what's in slot s. Returns the kind of rune that fired (0: none did).
func _burn_slot(s: int, main: bool) -> int:
	var r := ring[s]
	idle[s] = -1 if r >= R.CURSE or r & 63 != 24 else idle[s]
	if r == R.CURSE:
		_bleed(m_curse)
		t_curses += 1
		graves += 1
		_say("curse", s, m_curse)
		if not charms.has("scab"):
			ring[s] = _ash()
		return 0
	if r >= R.CURSE:
		if r == R.EGG:
			ring[s] = _ash()
			egg[s] = 0
		elif shape == CLOSED:
			ring[s] = _ash()
		_say("dud", s, 0)
		return 0
	if gone[s] > 0:
		return 0
	if rust[s] > 0:
		rust[s] = 0
		_say("misfire", s, 0)
		return 0
	var id := r & 63
	if mute_t > 0 and R.T[id][1] == mute:
		_say("silent", s, 0)
		return 0
	var times := 1
	if echo:
		times += 1
		echo = false
	if main and lap_steps == 0 and charms.has("first"):
		times += 1
	for k in times:
		if status() == 0:
			_fire(r, s, m_mine, 0)
	age[s] += 1
	idle[s] = -1
	if fine > 0:
		if (fired >> id) & 1 == 1:
			_bleed(fine)
			_say("fined", s, fine)
		fired |= 1 << id
	if id == 38:
		var from := ring[path[posmod(at - dir, path.size())]]
		if from < R.CURSE and from & 63 != 38:
			ring[s] = from
			_say("become", s, from)
	last = r
	return id


## What's left when something in the ring burns out. A Closed Hand has no hand to clear it with, so the old rune crawls back.
func _ash() -> int:
	if shape == CLOSED and not lost.is_empty():
		return lost.pop_back()
	return R.ASH


func _give_back() -> void:
	if stolen.is_empty():
		return
	for x in stolen:
		hand.append(x)
	stolen.clear()
	_say("returned", -1, 0)


func _say(kind: String, slot: int, n: int) -> void:
	if rec:
		ev.append([kind, slot, n])


func _hit(n: int, slot: int, pierce: bool) -> void:
	if n <= 0:
		return
	var b := 0 if pierce else mini(e_block, n)
	e_block -= b
	n -= b
	if b > 0:
		_say("guarded", slot, b)
	if armour > 0 and not pierce and n > 0 and n < armour:
		n = 1
	if n <= 0:
		return
	if two:
		# the right half of the ring hits the right one; anything from the whole ring hits the flame's side
		var x := slot if slot >= 0 else flame
		var left := x * 2 > ring.size()
		if (left and e2_hp > 0) or e_hp <= 0:
			e2_hp -= n
			_say("hit2", slot, n)
		else:
			e_hp -= n
			_say("hit", slot, n)
	else:
		e_hp -= n
		_say("hit", slot, n)
	took += n


func _bleed(n: int) -> void:
	hp -= n
	lap_hurt += n
	t_hurt += n


func _pay(n: int, slot: int) -> void:
	if charms.has("hoard5") and count(BLOOD_) >= 3:
		_heal(1)
		return
	hp = maxi(1, hp - n) if hp > 1 else 1          # a bargain never kills you: the thing does that
	_say("pay", slot, n)


func _heal(n: int) -> void:
	var x := mini(hp_max - hp, n)
	if x > 0:
		hp += x
		_say("heal", -1, x)


func _shield(n: int, slot: int) -> void:
	if n > 0:
		shield += n
		_say("shield", slot, n)


func _burn(n: int, slot: int) -> void:
	burn = mini(BURN_CAP, burn + n)
	_say("ignite", slot, n)


func _near(s: int, f: int) -> int:
	var c := 0
	for x: int in nbr[s]:
		if ring[x] < R.CURSE and R.T[ring[x] & 63][1] == f:
			c += 1
	return c


## Fire rune r from slot s at pct strength. depth > 0: another rune fired it, and it can't fire a third.
func _fire(r: int, s: int, pct: int, depth: int) -> void:
	var d: Array = R.T[r & 63]
	var k := 2 if r >= R.CARVED else 0
	var a: int = d[3 + k]
	var b: int = d[4 + k]
	var f: int = d[1]
	var n := ring.size()
	var g := grow[s] + hunger
	hunger = 0
	if f == BLADE_:
		g += fury
		if charms.has("hoard0") and count(BLADE_) >= 4:
			g += 3
	elif f == BLOOD_ and charms.has("hoard5") and count(BLOOD_) >= 3:
		_heal(1)
	if charms.has("ashen"):
		for o: int in nbr[s]:
			if ring[o] == R.ASH:
				g += 4
	if not charms.is_empty() and charms.has(LONE[f]) and count(f) == 1 and f != ECHO_:
		pct *= 2
	_say("fire", s, r)
	var hit := 0
	var sh := 0
	var bu := 0
	var pierce := false
	match r & 63:
		1: hit = a + g
		2: hit = a + b * _near(s, BLADE_) + g
		3:
			hit = a + g
			fury += b
		4:
			hit = a + g
			shield = 0
		5: hit = a * count(BLADE_) + g
		6: hit = (a + g) * (2 if slot_fam(opp[s]) == BLADE_ else 1)
		7:
			hit = a + g
			pierce = true
		8:
			@warning_ignore("integer_division")
			hit = a + steps / b + g
		9: sh = a + g
		10: sh = a + b * _near(s, WARD_) + g
		11:
			sh = a + g
			keep = true
		12: hit = mini(shield, 24) + a + g
		13:
			sh = a + g
			thorns += b
		14:
			sh = a + g
			reflect = maxi(reflect, b)
		15: sh = a + b * _near(s, BLADE_) + g
		16: sh = (a + g) * (2 if hp * 2 < hp_max else 1)
		17: bu = a + (g >> 1)
		18:
			if _near(s, FIRE_) > 0:
				burn = mini(BURN_CAP, burn * 2)
			bu = a + (g >> 1)
		19: hit = burn + a + g
		20:
			hit = burn * a + b + g
			burn = 0
		21:
			bu = a + (g >> 1)
			coal = n
		22: bu = a * count(FIRE_) + (g >> 1)
		23: hit = a + b * ring.count(R.ASH) + g
		24: bu = a + mini(b, maxi(0, idle[s])) + (g >> 1)
		25:
			if depth == 0:
				echo = true
			hit = a + (g if a > 0 else 0)
		26:
			if depth == 0 and last > 0 and last & 63 not in [26, 27, 28]:
				_fire(last, s, pct, 1)
			hit = a
		27:
			if depth == 0:
				var o := opp[s]
				if o != s and slot_fam(o) >= 0 and ring[o] & 63 not in [26, 27, 28]:
					_fire(ring[o], o, pct, 1)
			hit = a
		28:
			if depth == 0:
				for o: int in nbr[s]:
					if slot_fam(o) >= 0 and ring[o] & 63 not in [26, 27, 28]:
						_fire(ring[o], o, pct >> 1, 1)
			hit = a
		29, 30, 31: hit = a + g
		32:
			sh = a + g
			for q: Array in queue:
				if _is_ring(q[0]):
					q[0] = E.REST
					q[3] = -1
					_say("hushed", -1, 0)
					break
		33: hit = a + b * age[s] + g
		34:
			hit = a + g
			for o: int in nbr[s]:
				grow[o] += b
		35: hit = a + b * lap_steps + g
		36:
			blooms += 1
			hit = (b if blooms % 3 == 0 else a) + g
		37:
			sh = a + g
			_heal(b * _near(s, GROWTH_))
		38: hit = a + g
		39:
			hit = a + g
			for o in n:
				if moved[o] == 0:
					grow[o] += b
		40: sh = a + g
		41:
			hit = a + g
			_heal(b)
		42:
			hit = a + g
			_pay(b, s)
		43:
			if hp * 2 < hp_max:
				hit = b + g
				_heal(2)
			else:
				hit = a + g
		44:
			hit = a + g
			hexed = true
		45:
			hit = a + g
			var o := where(1)
			if ring[o] != R.ASH and o != s:
				if ring[o] < R.CURSE:
					lost.append(ring[o])
				ring[o] = R.ASH
				_clear(o)
				graves += 1
				_say("eaten", o, 0)
		46:
			hit = a + g
			for o: int in nbr[s]:
				rust[o] = 0
				nail[o] = 0
				if ring[o] == R.CURSE or ring[o] == R.EGG:
					ring[o] = R.ASH
					egg[o] = 0
					hit += b
					_say("purged", o, 0)
		47: hit = a + b * graves + g
		48:
			_pay(a, s)
			hunger = b
	if f == ECHO_ and charms.has("hoard3") and count(ECHO_) >= 3:
		hit += 5
	if f == ECHO_ and charms.has("lone3") and count(ECHO_) == 1:
		hit += 10
	if pct != 100:
		@warning_ignore("integer_division")
		hit = (hit * pct + 99) / 100
		@warning_ignore("integer_division")
		sh = (sh * pct + 99) / 100
		@warning_ignore("integer_division")
		bu = (bu * pct + 99) / 100
	if sh > 0:
		_shield(sh, s)
	if bu > 0:
		_burn(bu, s)
	if hit > 0:
		_hit(hit, s, pierce)
		biggest = maxi(biggest, hit)


func _clear(s: int) -> void:
	grow[s] = 0
	age[s] = 0
	rust[s] = 0
	nail[s] = 0
	egg[s] = 0
	gone[s] = 0


func _do_rite() -> void:
	var r := rite()
	if r[0] == RITE_NONE:
		_say("norite", -1, 0)
		return
	t_rites += 1
	_say("rite", r[1], r[0])
	var o := rite_gives(r)
	if o["shield"] > 0:
		_shield(o["shield"], -1)
	if o["burn"] > 0:
		_burn(o["burn"], -1)
	if o["heal"] > 0:
		_heal(o["heal"])
	if o["echo"]:
		echo = true
	var up: int = o["grow"]
	if charms.has("hoard4") and count(GROWTH_) >= 3:
		up += 1
	if up > 0:
		for i in ring.size():
			grow[i] += up
	if o["hit"] > 0:
		_hit(o["hit"], -1, false)
		biggest = maxi(biggest, o["hit"])
	var bit: int = 1 << (r[0] * 6 + maxi(0, r[1]))
	if charms.has("novelty") and rites_done & bit == 0:
		_heal(3)
	rites_done |= bit


## What a hit of its next move number k really is: anger, the clock, hex. (Shown on the plates.)
func move_power(k: int) -> int:
	var m: Array = queue[k]
	if m[0] not in [E.HIT, E.MULTI, E.LEECH, E.SPOIL, E.BOTH]:
		return m[1]
	@warning_ignore("integer_division")
	var v: int = (m[1] + (steps + k) / (m_anger * (2 if m[0] == E.MULTI else 1))) * m_hit
	v = maxi(1, (v + 50) / 100)      # many small bites get angry slower
	if m[0] == E.LEECH:
		v += swell
	if two and (e_hp <= 0 or e2_hp <= 0):
		v += 3                              # the one that's left is furious
	if noon and where(k) == 0:
		v *= 2
	return v


func _enemy_move() -> void:
	e_block = 0
	for i in ring.size():            # eggs hatch on their own clock
		if egg[i] > 0:
			egg[i] -= 1
			if egg[i] == 0 and ring[i] == R.EGG:
				ring[i] = R.CURSE
				e_hp = mini(e_max, e_hp + 6)
				_say("hatch", i, 6)
	var m: Array = queue[0]
	match m[0]:
		E.HIT, E.MULTI, E.LEECH, E.COPY, E.SPOIL, E.BOTH:
			var v := move_power(0)
			if m[0] == E.COPY:
				v = mini(took, m[1])
			elif m[0] == E.SPOIL and took >= 10:
				v = 0
				_say("spoiled", -1, 0)
			if hexed:
				@warning_ignore("integer_division")
				v = (v + 1) / 2
				hexed = false
			var total: int = v * m[2]
			var blocked := mini(shield, total)
			shield -= blocked
			var through := total - blocked
			t_blocked += blocked
			_say("attack", -1, total)
			if blocked > 0:
				_say("blocked", -1, blocked)
			if through > 0:
				_bleed(through)
				_say("hurt", -1, through)
			if m[0] == E.BOTH and ring[m[3]] < R.CURSE:
				rust[m[3]] = 1
				_say("rust", m[3], 0)
			if m[0] == E.LEECH:
				swell += 1
				if through > 0:
					e_hp = mini(e_max, e_hp + through)
					_say("drinks", -1, through)
			if thorns > 0:
				if total > 0:
					_hit(thorns, -1, true)
			if reflect > 0 and blocked > 0:
				@warning_ignore("integer_division")
				_hit(blocked * reflect / 100, -1, true)
		E.GUARD:
			e_block = m[1]
			_say("guard", -1, m[1])
		E.RUST:
			if ring[m[3]] < R.CURSE:
				rust[m[3]] = 1
			_say("rust", m[3], 0)
		E.NAIL:
			nail[m[3]] = ring.size() + 1
			_say("nail", m[3], 0)
		E.CURSE:
			if charms.has("bounce") and rites_done & 1 == 0:
				rites_done |= 1
				_hit(12, -1, true)
				_say("bounce", m[3], 0)
			else:
				_swallow(m[3], R.CURSE)
				_say("cursed", m[3], 0)
		E.EGG:
			_swallow(m[3], R.EGG)
			egg[m[3]] = HATCH
			_say("egg", m[3], 0)
		E.STEAL:
			if shape == CLOSED:             # no hand: it takes from the ring
				var x := where(2)
				_swallow(x, R.CURSE)
				_say("cursed", x, 0)
				return
			var can: Array[int] = []
			for i in hand.size():
				if hand[i] < R.CURSE:
					can.append(i)
			if not can.is_empty():
				var i: int = can[m[3] % can.size()]
				stolen.append(hand[i])
				_say("stolen", i, hand[i])
				hand.remove_at(i)
		E.TURN:
			dir = -dir
			_say("turned", -1, dir)
		E.SHUFFLE:
			var a: int = m[3]
			var b := hook(0)
			for list: Array in [ring, grow, age, rust, egg]:
				var t = list[a]
				list[a] = list[b]
				list[b] = t
			_say("hooked", a, b)
		E.EAT:
			gone[m[3]] = ring.size() + 1
			_say("bitten", m[3], 0)
		E.MUTE:
			mute = most()
			mute_t = 3                      # this step's end takes one
			_say("muted", -1, mute)
		E.REST:
			_say("rest", -1, 0)
	if foe >= 0 and steps % 3 == 2 and ring[foe] < R.CURSE:
		rust[foe] = 1
		_say("rust", foe, 0)


func _swallow(s: int, by: int) -> void:
	if ring[s] < R.CURSE:
		lost.append(ring[s])
	ring[s] = by
	_clear(s)


## The slot a SHUFFLE will trade with: two further along.
func hook(k: int) -> int:
	return (queue[k][3] + 2) % ring.size()


## Your most common family (what THE QUIET goes for). Ties: the first in the book.
func most() -> int:
	var best := 0
	for f in range(1, 6):
		if count(f) > count(best):
			best = f
	return best


## Which rune a STEAL in the queue will take from the hand you hold now (-1: none).
func steal_target(k: int) -> int:
	var can: Array[int] = []
	for i in hand.size():
		if hand[i] < R.CURSE:
			can.append(i)
	return -1 if can.is_empty() else can[queue[k][3] % can.size()]


# ------------------------------------------------------------------ copies: undo, preview, saving, bots
const PLAIN := ["shape", "at", "swaps", "fired", "winds", "armour", "fine", "hides", "order", "lesson", "two", "e2_hp", "foe", "phase", "mute", "mute_t",
	"m_anger", "m_hit", "m_mine", "m_rite", "m_curse", "m_still", "flame", "dir", "steps", "lap_steps", "laps", "lap_swaps", "lap_hurt", "used", "hp", "hp_max", "shield", "keep",
	"thorns", "reflect", "echo", "hunger", "last", "fury", "coal", "blooms", "graves", "swapped", "picks", "rites_done", "key",
	"crowned", "e_hp", "e_max", "e_block", "burn", "hexed", "swell", "boss", "toll", "noon", "drops", "rng", "dealt_n", "hand_max", "biggest",
	"t_curses", "t_rites", "t_hurt", "t_blocked"]
const LISTS := ["ring", "grow", "age", "idle", "rust", "nail", "moved", "egg", "gone", "hand", "stolen", "lost"]


## A fast exact copy of another fight into this one (bots make thousands).
func copy(o) -> void:
	ring.assign(o.ring)
	grow.assign(o.grow)
	age.assign(o.age)
	idle.assign(o.idle)
	rust.assign(o.rust)
	nail.assign(o.nail)
	moved.assign(o.moved)
	egg.assign(o.egg)
	gone.assign(o.gone)
	shape = o.shape
	path = o.path
	nbr = o.nbr
	opp = o.opp
	at = o.at
	swaps = o.swaps
	fired = o.fired
	winds = o.winds
	armour = o.armour
	fine = o.fine
	hides = o.hides
	order = o.order
	lesson = o.lesson
	two = o.two
	e2_hp = o.e2_hp
	foe = o.foe
	phase = o.phase
	phases = o.phases
	mute = o.mute
	mute_t = o.mute_t
	m_anger = o.m_anger
	m_hit = o.m_hit
	m_mine = o.m_mine
	m_rite = o.m_rite
	m_curse = o.m_curse
	m_still = o.m_still
	hand.assign(o.hand)
	stolen.assign(o.stolen)
	lost.assign(o.lost)
	flame = o.flame
	dir = o.dir
	steps = o.steps
	lap_steps = o.lap_steps
	laps = o.laps
	lap_swaps = o.lap_swaps
	lap_hurt = o.lap_hurt
	used = o.used
	hp = o.hp
	hp_max = o.hp_max
	shield = o.shield
	keep = o.keep
	thorns = o.thorns
	reflect = o.reflect
	echo = o.echo
	hunger = o.hunger
	last = o.last
	fury = o.fury
	coal = o.coal
	blooms = o.blooms
	graves = o.graves
	swapped = o.swapped
	picks = o.picks
	rites_done = o.rites_done
	charms = o.charms
	key = o.key
	crowned = o.crowned
	e_hp = o.e_hp
	e_max = o.e_max
	e_block = o.e_block
	burn = o.burn
	hexed = o.hexed
	swell = o.swell
	boss = o.boss
	toll = o.toll
	noon = o.noon
	drops = o.drops
	queue = []
	for q: Array in o.queue:
		queue.append(q.duplicate())
	deck = o.deck.duplicate()
	full_deck = o.full_deck
	rng = o.rng
	dealt_n = o.dealt_n
	hand_max = o.hand_max
	biggest = o.biggest
	t_curses = o.t_curses
	t_rites = o.t_rites
	t_hurt = o.t_hurt
	t_blocked = o.t_blocked
	blind = o.blind


func save() -> Dictionary:
	var d := {"charms": charms.keys(), "queue": queue.duplicate(true), "deck": deck.duplicate(true), "full_deck": full_deck.duplicate(true)}
	for k: String in PLAIN:
		d[k] = get(k)
	for k: String in LISTS:
		d[k] = Array(get(k))
	return d


## Also reads a save that went through JSON (where every number became a float).
func restore(d: Dictionary) -> void:
	for k: String in PLAIN:
		var now = get(k)
		var v = d.get(k, now)               # (a save from before a field existed keeps its default)
		set(k, int(v) if now is int else (bool(v) if now is bool else v))
	for k: String in LISTS:
		var a: Array[int] = []
		for x in d[k]:
			a.append(int(x))
		set(k, a)
	charms = {}
	for c in d["charms"]:
		charms[c] = true
	queue = _ints(d["queue"])
	deck = _ints(d["deck"])
	full_deck = _ints(d["full_deck"])
	phases = E.T[key].get("phases", [])
	_lay_out()


static func _ints(a: Array) -> Array:
	var out := []
	for m: Array in a:
		out.append(m.map(func(x): return int(x)))
	return out


## The same fight, n steps on, if you change nothing more: what the screen shows. Beyond the 3 moves you can see it stops.
func ahead(n: int):
	var c = get_script().new()
	c.copy(self)
	c.rec = false
	c.blind = true
	for i in mini(n, 2 if hides else 3):
		if c.status() != 0:
			break
		c.step()
	return c
