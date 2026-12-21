extends RefCounted
## One night: three circles, a map each, fights, stops, what you own. Pure rules, no drawing.
## Four separate streams of chance (map, offers, creatures, events), so one can't change another.

const F = preload("res://prototypes/ritual_loop/rules/fight.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const C = preload("res://prototypes/ritual_loop/data/charms.gd")
const N = preload("res://prototypes/ritual_loop/data/nights.gd")

var seed_ := 0
var ring_i := 0                 # which of the six rings
var depth := 0
var omen := "quiet"
var endless := false
var first_night := false        # a new player's first: THE WRONG NUMBER teaches
var pool: Array = []            # rune kinds that may be offered
var old_ring: Array = []        # the ring you last lost with

var circle := 1                 # 1..3, and on in an endless night
var map: Array = []             # layers of nodes {kind, key, crown, to}
var layer := -1
var spot := 0
var state := "map"              # map fight reward charm pick rest butcher event won lost
var ring: Array = []
var hand: Array = []
var hp := 60
var hp_max := 60
var charms := {}
var debt_used := false
var fight = null                # the fight going on (rules/fight.gd)
var fight_pays := 1
var offers: Array = []          # runes on offer
var takes := 0                  # how many you may still take
var charm_offers: Array = []
var event := ""
var todo: Array = []            # effects of an event still to do
var pick_for := ""              # what a chosen rune of yours is for: carve remove copy trade
var stock: Array = []           # the butcher's table: [what, value, price, sold]
var after := ""                 # where to go when this screen is done
var seen_events: Array = []
var streams: Array = [1, 1, 1, 1]
var cheated := false
var grew := false               # the ring got a slot when this circle began
var told := false               # this circle's page has been read
var secret := -1                # where on the map the room under the room is (-1: not this time)

var stats := {"fights": 0, "steps": 0, "rites": 0, "biggest": 0, "curses": 0, "hurt": 0, "seconds": 0, "crowns": 0, "bosses": 0, "killer": ""}
var lap_log: Array = []         # the last steps of the fight, for the death screen

enum {MAP, OFFER, BEAST, CHANCE}


# ------------------------------------------------------------------ chance
func rnd(stream: int, n: int) -> int:
	streams[stream] = (int(streams[stream]) * 1103515245 + 12345) & 0x7fffffff
	return (int(streams[stream]) >> 8) % maxi(1, n)


func one(stream: int, from: Array):
	return from[rnd(stream, from.size())]


func shuffled(stream: int, from: Array) -> Array:
	var a := from.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rnd(stream, i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x
	return a


# ------------------------------------------------------------------ a new night
func begin(s: int, ring_kind := 0, depth_ := 0, omen_ := "", pool_: Array = [], old: Array = [], endless_ := false) -> void:
	seed_ = s
	for k in 4:
		streams[k] = (s * 2654435761 + (k + 1) * 40503) & 0x7fffffff
		rnd(k, 2)
	ring_i = ring_kind
	depth = depth_
	endless = endless_
	pool = pool_ if not pool_.is_empty() else R.FIRST
	old_ring = old
	omen = omen_ if omen_ != "" else one(CHANCE, N.OMENS.keys())
	var d: Dictionary = N.RINGS[ring_kind]
	ring = d["ring"].duplicate()
	hand = d["hand"].duplicate()
	if first_night and ring_kind == 0:
		hand = [9, 25]             # the first fight's lesson needs a Shield in your hand
	hp_max = d["hp"] - (8 if depth >= 5 else 0)
	hp = hp_max
	circle = 1
	_draw_map()
	state = "map"


func shape() -> int:
	return N.RINGS[ring_i]["shape"]


func hand_max() -> int:
	return 0 if shape() == F.CLOSED else F.HAND + (1 if charms.has("sixth") else 0)


func place() -> int:             # which of the 3 places this circle looks and fights like
	return mini(circle, 3)


## How much stronger than written a creature is: the circle, the omen, the depth, how long an endless night has gone on.
func strength(is_boss: bool) -> float:
	var x: float = N.STRENGTH[place()][0] * N.OMENS[omen].get("strength", 1.0)
	if depth >= 1:
		x *= 1.1
	if depth >= 8 and is_boss:
		x *= 1.15
	if circle > 3:
		x *= pow(1.35, circle - 3)
	return x


func mods() -> Dictionary:
	var m: Dictionary = N.OMENS[omen]["mods"].duplicate()
	var h: float = m.get("hit", 100) * N.STRENGTH[place()][1] / 100.0
	if depth >= 3:
		h *= 1.1
	if depth >= 10:
		h *= 1.05
	if circle > 3:
		h *= pow(1.25, circle - 3)
	m["hit"] = int(round(h))
	if depth >= 7:
		m["anger"] = maxi(3, m.get("anger", F.ANGER_EVERY) - 1)
	if depth >= 9 and not m.has("curse"):
		m["curse"] = 8
	return m


# ------------------------------------------------------------------ the map
## Five layers: a fight, a choice, a fight (or a crown), a stop, the boss. 2-3 fights and the boss; every path has a stop.
func _draw_map() -> void:
	var beasts := []
	var all_crowned: bool = N.OMENS[omen].get("crowned", false) or (depth >= 12 and circle >= 3)
	var make := func(kind: String) -> Dictionary:
		var d := {"kind": kind, "key": "", "crown": -1, "to": []}
		if kind == "fight" or kind == "crown":
			if beasts.is_empty():
				beasts.append_array(shuffled(MAP, E.CIRCLE[place()]))
			d["key"] = beasts.pop_back()
			if kind == "crown" or all_crowned:
				d["kind"] = "crown"
				d["crown"] = rnd(MAP, E.CROWNS.size())
		elif kind == "boss":
			d["key"] = one(MAP, E.BOSSES[place()])
		return d
	map = []
	map.append([make.call("fight")])
	if circle == 1 and (first_night or rnd(MAP, 4) == 0):
		map[0][0]["key"] = E.FIRST
	map.append(shuffled(MAP, ["event", one(MAP, ["fight", "crown"]), one(MAP, ["butcher", "event"])]).map(make))
	map.append(shuffled(MAP, ["fight", "crown", "crown" if depth >= 4 else one(MAP, ["fight", "event"])]).map(make))
	map.append(shuffled(MAP, ["rest", one(MAP, ["butcher", "event"])] + (["rest"] if rnd(MAP, 2) == 0 else [])).map(make))
	map.append([make.call("boss")])
	for l in map.size() - 1:
		var a: Array = map[l]
		var b: Array = map[l + 1]
		for i in a.size():
			for j in b.size():
				# a node leads to the ones roughly below it
				var x := (i + 0.5) / a.size()
				var y := (j + 0.5) / b.size()
				if absf(x - y) <= 0.36 or a.size() == 1 or b.size() == 1:
					a[i]["to"].append(j)
	layer = -1
	spot = 0
	told = false
	secret = rnd(MAP, 1000) if rnd(MAP, 3) == 0 and "under" not in seen_events else -1


## There's a room on the map that shouldn't be there. You don't lose your place by going in.
func go_secret() -> bool:
	if state != "map" or secret < 0 or layer < 0:
		return false
	secret = -1
	event = "under"
	seen_events.append(event)
	todo = []
	state = "event"
	return true


## After the last boss: keep going, for as long as you last.
func go_deeper() -> bool:
	if state != "won":
		return false
	endless = true
	hp = mini(hp_max, hp + N.BOSS_HEAL)
	_offer_runes(5, 3)
	_offer_charms(3)
	after = "charm"
	return true


## The nodes you can go to now.
func ways() -> Array:
	if layer < 0:
		return [0]
	return map[layer][spot]["to"] if layer < map.size() - 1 else []


func node() -> Dictionary:
	return map[layer][spot]


func go(i: int) -> bool:
	if state != "map" or i not in ways():
		return false
	layer += 1
	spot = i
	match node()["kind"]:
		"fight", "crown", "boss":
			fight_pays = 1
			_start_fight(node()["key"], node()["crown"])
		"rest":
			state = "rest"
		"butcher":
			_open_butcher()
		"event":
			_open_event()
	return true


# ------------------------------------------------------------------ fights
func _start_fight(key: String, crown: int) -> void:
	fight = F.new()
	var ch := charms.duplicate()
	if debt_used:
		ch.erase("secondwind")
	fight.start(key, ring, hand, hp, hp_max, rnd(BEAST, 0x3fffffff), crown, ch, strength(E.T[key].get("boss", false)), shape(), mods(), old_ring)
	if first_night and stats["fights"] == 0 and key == E.FIRST and ring_i == 0 and crown < 0 and 9 in hand:
		fight.make_lesson()
	lap_log = []
	state = "fight"


## The fight is over (rules/fight.gd says how). Everything the creature did to your ring is undone.
func end_fight() -> void:
	var f = fight
	stats["fights"] += 1
	stats["steps"] += f.steps
	stats["rites"] += f.t_rites
	stats["curses"] += f.t_curses
	stats["hurt"] += f.t_hurt
	stats["biggest"] = maxi(stats["biggest"], f.biggest)
	if charms.has("secondwind") and not debt_used and f.winds == 0:
		debt_used = true
	if f.status() != 1:
		stats["killer"] = f.key
		hp = 0
		state = "lost"
		return
	hp = f.hp
	_take_back(f)
	if f.boss:
		stats["bosses"] += 1
		hp = mini(hp_max, hp + (N.BOSS_HEAL >> 1 if depth >= 11 else N.BOSS_HEAL))
	if f.crowned >= 0:
		stats["crowns"] += 1
	fight = null
	var om: Dictionary = N.OMENS[omen]
	if f.boss and circle == 3 and not endless:
		state = "won"
		return
	_offer_runes(5 + (1 if charms.has("choice") else 0) - (1 if depth >= 6 else 0), om.get("takes", 2) * fight_pays + (1 if f.boss else 0))
	after = "charm" if f.boss or f.crowned >= 0 or fight_pays > 1 else "map"
	if after == "charm":
		_offer_charms(3 if f.boss else 2)


## Your ring and hand as the fight left them, minus curses and ash, plus everything it took.
func _take_back(f) -> void:
	var left: Array = ring + hand
	var r2: Array = []
	for r: int in f.ring:
		if r < R.CURSE and r in left:
			left.erase(r)
			r2.append(r)
		else:
			r2.append(-1)
	var h2: Array = []
	for r: int in f.hand:
		if r < R.CURSE and r in left:
			left.erase(r)
			h2.append(r)
	for i in r2.size():
		if r2[i] < 0:
			r2[i] = left.pop_front() if not left.is_empty() else h2.pop_front()
	ring = r2
	hand = h2 + left


# ------------------------------------------------------------------ runes and charms on offer
func rune_offer(carved_pct: int) -> int:
	var id: int = one(OFFER, pool)
	return id + (R.CARVED if rnd(OFFER, 100) < carved_pct else 0)


func _offer_runes(n: int, take: int) -> void:
	offers = []
	var om: Dictionary = N.OMENS[omen]
	var pct: int = 100 if om.get("carved", false) else [0, 4, 12, 20][place()]
	var fams := {}
	for t in 80:
		if offers.size() >= n:
			break
		var r := rune_offer(pct)
		if offers.any(func(x): return x & 63 == r & 63):
			continue
		var f := R.fam(r)
		if fams.get(f, 0) >= 2:                # never more than 2 of a family: always a real choice
			continue
		fams[f] = fams.get(f, 0) + 1
		offers.append(r)
	if om.has("gift") and rnd(OFFER, 2) == 0 and om["gift"] not in offers:
		offers[0] = om["gift"]
	if om.get("one_carved", false):
		offers[0] = offers[0] | R.CARVED
	takes = mini(take, offers.size())
	state = "reward"


func take_rune(i: int) -> bool:
	if state != "reward" or takes <= 0 or i < 0 or i >= offers.size():
		return false
	hand.append(offers[i])
	offers.remove_at(i)
	takes -= 1
	return true


func _offer_charms(n: int) -> void:
	var can: Array = C.T.keys().filter(func(k): return not charms.has(k))
	var bargain := false
	charm_offers = []
	for k: String in shuffled(OFFER, can):
		if k in C.BARGAINS:
			if bargain:
				continue
			bargain = true
		charm_offers.append(k)
		if charm_offers.size() >= n:
			break


## i = -1: take none.
func take_charm(i: int) -> bool:
	if state != "charm" or i >= charm_offers.size():
		return false
	if i >= 0:
		gain_charm(charm_offers[i])
	charm_offers = []
	_leave()
	return true


func gain_charm(k: String) -> void:
	charms[k] = true
	if k == "bigheart":
		hp_max += 20
		hp += 20
	elif k == "candle":
		hp_max = maxi(20, hp_max - 12)
		hp = mini(hp, hp_max)


## How many runes you must still burn before you can go on.
func too_many() -> int:
	return maxi(0, hand.size() - hand_max())


func burn_rune(i: int) -> bool:
	if state == "fight" or i < 0 or i >= hand.size():
		return false
	hand.remove_at(i)
	return true


## Between fights you may lay out your ring any way you like. a, b: ["ring" or "hand", index]
func lay(a: Array, b: Array) -> bool:
	if state == "fight":
		return false
	var la: Array = ring if a[0] == "ring" else hand
	var lb: Array = ring if b[0] == "ring" else hand
	if a[1] < 0 or b[1] < 0 or a[1] >= la.size() or b[1] >= lb.size():
		return false
	var t = la[a[1]]
	la[a[1]] = lb[b[1]]
	lb[b[1]] = t
	return true


## Done with this screen: on to the next one.
func leave() -> bool:
	if state != "reward" or too_many() > 0:
		return false
	offers = []
	takes = 0
	_leave()
	return true


func _leave() -> void:
	if not todo.is_empty():
		state = "event"
		_do_effects()
		return
	state = "map"
	if after == "charm" and not charm_offers.is_empty():
		state = "charm"
	after = ""
	if state == "map" and layer >= map.size() - 1:
		_next_circle()


func _next_circle() -> void:
	circle += 1
	grew = ring.size() < F.MAX_SLOTS and (circle <= 3 or circle % 2 == 0)
	if grew:
		ring.append(hand.pop_front() if not hand.is_empty() else 1)         # the ring grows by one slot
	_draw_map()
	state = "map"


# ------------------------------------------------------------------ stops
func rest_heal() -> int:
	if charms.has("bigheart"):
		return 0
	return N.REST_HEAL - (5 if depth >= 2 else 0)


func do_rest(heal: bool) -> bool:
	if state != "rest":
		return false
	if heal:
		hp = mini(hp_max, hp + rest_heal())
		_leave()
	else:
		pick_for = "carve"
		if pickable().is_empty():
			return false
		state = "pick"
	return true


func pickable() -> Array:
	var out := []
	for i in ring.size():
		if can_pick(["ring", i]):
			out.append(["ring", i])
	for i in hand.size():
		if can_pick(["hand", i]):
			out.append(["hand", i])
	return out


func can_pick(w: Array) -> bool:
	var l: Array = ring if w[0] == "ring" else hand
	if w[1] < 0 or w[1] >= l.size():
		return false
	if pick_for == "carve":
		return l[w[1]] < R.CARVED
	if pick_for == "remove":
		return w[0] == "hand" or not hand.is_empty()
	return true


## You chose one of your runes: carve it, lose it, copy it, or trade it.
func pick(w: Array) -> bool:
	if state != "pick" or not can_pick(w):
		return false
	var l: Array = ring if w[0] == "ring" else hand
	match pick_for:
		"carve":
			l[w[1]] = l[w[1]] | R.CARVED
		"copy":
			hand.append(l[w[1]])
		"trade":
			var was: int = l[w[1]]
			var r := was
			while r & 63 == was & 63:
				r = one(OFFER, pool)
			l[w[1]] = r | R.CARVED
		"remove":
			if w[0] == "ring":
				l[w[1]] = hand.pop_front()
			else:
				l.remove_at(w[1])
	pick_for = ""
	if not stock.is_empty():
		state = "butcher"
	elif event != "":
		state = "event"
		_do_effects()
	else:
		_leave()
	return true


func _open_butcher() -> void:
	stock = []
	for k in 3:
		var r := rune_offer(30)
		stock.append(["rune", r, N.PRICE["carved" if r >= R.CARVED else "rune"], false])
	_offer_charms(1)
	if not charm_offers.is_empty():
		stock.append(["charm", charm_offers[0], N.PRICE["charm"], false])
	charm_offers = []
	stock.append(["carve", 0, N.PRICE["carve"], false])
	stock.append(["remove", 0, N.PRICE["remove"], false])
	state = "butcher"


func can_buy(i: int) -> bool:
	if state != "butcher" or i < 0 or i >= stock.size() or stock[i][3] or hp <= stock[i][2]:
		return false
	if stock[i][0] in ["carve", "remove"]:
		pick_for = stock[i][0]
		var ok := not pickable().is_empty()
		pick_for = ""
		return ok
	return true


func buy(i: int) -> bool:
	if not can_buy(i):
		return false
	var s: Array = stock[i]
	hp -= s[2]
	s[3] = true
	match s[0]:
		"rune": hand.append(s[1])
		"charm": gain_charm(s[1])
		_:
			pick_for = s[0]
			state = "pick"
	return true


func close_butcher() -> bool:
	if state != "butcher" or too_many() > 0:
		return false
	stock = []
	_leave()
	return true


# ------------------------------------------------------------------ events
func _open_event() -> void:
	var can: Array = N.EVENTS.keys().filter(func(k): return k not in seen_events and k != "under")
	if can.is_empty():
		seen_events = ["under"]
		can = N.EVENTS.keys().filter(func(k): return k != "under")
	event = one(CHANCE, can)
	seen_events.append(event)
	todo = []
	state = "event"


func choose(i: int) -> bool:
	if state != "event" or not todo.is_empty():
		return false
	var o: Array = N.EVENTS[event]["options"]
	if i < 0 or i >= o.size() or not can_choose(i):
		return false
	todo = o[i][2].duplicate(true)
	todo.append(["end"])
	_do_effects()
	return true


## You can't pay blood you don't have.
func can_choose(i: int) -> bool:
	for e: Array in N.EVENTS[event]["options"][i][2]:
		if e[0] == "hp" and e[1] < 0 and hp + e[1] <= 0:
			return false
		if e[0] == "max" and e[1] < 0 and hp_max + e[1] < 15:
			return false
		if e[0] == "give" and charms.has(e[1]):
			return false
	return true


func _do_effects() -> void:
	while not todo.is_empty():
		var e: Array = todo.pop_front()
		match e[0]:
			"hp":
				hp = clampi(hp + e[1], 1, hp_max)
			"max":
				hp_max += e[1]
				hp = clampi(hp + maxi(0, e[1]), 1, hp_max)
			"charm":
				_offer_charms(2)
				if not charm_offers.is_empty():
					state = "charm"
					return
			"bargain":
				charm_offers = shuffled(OFFER, C.BARGAINS.filter(func(k): return not charms.has(k))).slice(0, 2)
				if not charm_offers.is_empty():
					state = "charm"
					return
			"give":
				gain_charm(e[1])
			"rune":
				var some: Array = pool.filter(func(x): return e[1] == "any" or R.fam(x) == R.BLOOD)
				hand.append(one(OFFER, some) | (R.CARVED if e[2] else 0))
			"runes":
				for k in e[1]:
					hand.append(one(OFFER, pool))
			"choose":
				_offer_runes(3, 1)
				return
			"shift":
				var i := rnd(CHANCE, ring.size())
				var was: int = ring[i]
				while ring[i] & 63 == was & 63:
					ring[i] = one(OFFER, pool) | (was & R.CARVED)
			"pick":
				pick_for = e[1]
				if not pickable().is_empty():
					state = "pick"
					return
				pick_for = ""
			"fight":
				event = ""
				todo = []
				fight_pays = 2
				var crown := rnd(BEAST, E.CROWNS.size()) if e[1] > 0 else -1
				_start_fight(one(BEAST, E.CIRCLE[place()]), crown)
				return
			"end":
				todo = []
				event = ""
				if too_many() > 0:            # burn what you can't carry
					offers = []
					takes = 0
					state = "reward"
					return
				_leave()
				return


# ------------------------------------------------------------------ the score
func score() -> int:
	var s: int = stats["fights"] * 100 + stats["bosses"] * 500 + stats["crowns"] * 150 + stats["rites"] * 10 + stats["biggest"] * 5
	if state == "won":
		s += 2000 + hp * 20
	@warning_ignore("integer_division")
	return s * (100 + depth * 15) / 100


# ------------------------------------------------------------------ saving
const KEPT := ["seed_", "ring_i", "depth", "omen", "endless", "first_night", "pool", "old_ring", "circle", "map", "layer", "spot", "state", "ring", "hand",
	"hp", "hp_max", "debt_used", "fight_pays", "offers", "takes", "charm_offers", "event", "todo", "pick_for", "stock", "after",
	"seen_events", "streams", "cheated", "stats", "lap_log", "told", "grew", "secret"]


func save() -> Dictionary:
	var d := {"v": 2, "charms": charms.keys()}
	for k: String in KEPT:
		var x = get(k)
		d[k] = x.duplicate(true) if x is Array or x is Dictionary else x
	if fight != null:
		d["fight"] = fight.save()
	return d


func restore(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 2:
		return false
	for k: String in KEPT:
		if not d.has(k):
			return false
		var now = get(k)
		set(k, int(d[k]) if now is int else _whole(d[k]))
	charms = {}
	for c in d["charms"]:
		charms[c] = true
	fight = null
	if d.has("fight"):
		fight = F.new()
		fight.restore(d["fight"])
	return true


## JSON turns every number into a float: back to whole numbers, all the way down.
static func _whole(x):
	if x is float:
		return int(x)
	if x is Array:
		return x.map(_whole)
	if x is Dictionary:
		var o := {}
		for k in x:
			o[k] = _whole(x[k])
		return o
	return x
