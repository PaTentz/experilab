extends RefCounted
## The teacher: one short box at a time, the first time something matters, never two new things in one step.
## A lesson goes away when you've done it (or seen it), and never comes back. No waiting, no locked buttons.

const T = preload("res://prototypes/ritual_loop/view/table.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const F = preload("res://prototypes/ritual_loop/rules/fight.gd")

var g
var _now := ""
var _step := -1


func _init(main) -> void:
	g = main


func known(id: String) -> bool:
	return id in g.me["taught"]


func learn(id: String) -> void:
	if not known(id) and not g.demo:
		g.me["taught"].append(id)


func forget_all() -> void:
	g.me["taught"] = []


func did(what: String) -> void:
	if what == "swap":
		if _now == "swap":
			learn("swap")
			_now = ""


## What to say in this fight, right now. {} = nothing.
func say(s) -> Dictionary:
	if g.demo or s.over:
		return {}
	var f = s.f
	if f.steps != _step:                        # you went on: that one's been read
		if _now != "" and _now != "swap" and _step >= 0:
			learn(_now)
		_now = ""
		_step = f.steps
	var P: Array = T.places(f.shape, f.ring.size())
	var here: Vector2 = P[f.flame]
	var next: Vector2 = P[f.where(1)]
	var list := [
		["burn", f.steps == 0, "The flame is on this rune. Press SPACE (or STEP) and the rune goes off. Then the creature does what the sign beside it says.", here + Vector2(0, 22)],
		["swap", f.steps >= 1 and f.swaps > 0 and not f.hand.is_empty() and not s.closed(), "Before each step you may swap ONE rune. Drag a rune from your hand onto the next slot. The rune the flame is on is locked: too late for that one.", next],
		["tags", f.steps >= 2, "The numbers on a rune are what it will do: white is damage, blue is shield, orange is burn. The signs beside them are the creature's next 3 moves.", next + Vector2(0, 16)],
		["ahead", f.steps >= 3, "Here you see your blood and the creature's health 3 steps from now. It's never wrong. Hold a rune over a slot to see what that swap would change.", Vector2(583, 102)],
		["shield", f.steps >= 4, "Half of your shield fades after every step. So get it right before a big hit, not long before.", Vector2(150, 342)],
		["rite", f.lap_steps >= f.ring.size() - 2 and f.laps == 0 and f.steps > 0, "When the flame has been all the way round, your WHOLE ring is judged. Put 3 runes of one family side by side and you get a RITE. Build your ring for it!", Vector2(57, 102)],
		["turn2", f.laps >= 1 and f.rite()[0] == F.RITE_NONE, "That lap gave you no rite. Put 3 runes of one family side by side: same colour, same shape.", Vector2(57, 102)],
		["ringhit", _ring_attack(f) >= 0, "A purple sign attacks your RING, not you. The mark shows which slot. ! means this step, 1 means the next. Save a good rune by swapping it out.", P[maxi(0, _ring_attack(f))]],
		["cursed", f.ring.has(R.CURSE), "A CURSE. It costs you %d blood when the flame gets here. Swap it into your hand: there it does nothing." % f.m_curse, P[maxi(0, f.ring.find(R.CURSE))]],
		["egg", f.ring.has(R.EGG), "An EGG. Put any rune on it before it hatches into a curse.", P[maxi(0, f.ring.find(R.EGG))]],
		["ash", f.ring.has(R.ASH), "ASH is a dead slot, and it spoils your rite. Put any rune from your hand on it.", P[maxi(0, f.ring.find(R.ASH))]],
		["neighbours", _has(f, [2, 10, 15, 18]), "Some runes get better from their NEIGHBOURS, the two runes chained to them. Point at a rune to read what it wants.", P[maxi(0, _find(f, [2, 10, 15, 18]))]],
		["anger", f.steps >= 8, "When this candle has burned down, the creature gets ANGRY: from then on every hit does 1 more. Don't take too long.", Vector2(600, 340)],
		["hold", f.steps >= 12, "Happy with your ring? Hold SPACE and it keeps going on its own.", Vector2(583, 260)],
	]
	for l: Array in list:
		if known(l[0]) or not l[1]:
			continue
		if _now != "" and _now != l[0]:
			continue
		_now = l[0]
		return {"text": l[2], "at": Vector2(320, 146), "to": l[3]}
	return {}


func _ring_attack(f) -> int:
	for q: Array in f.queue:
		if q[3] >= 0 and q[0] != E.STEAL:
			return q[3]
	return -1


func _find(f, ids: Array) -> int:
	for i in f.ring.size():
		if f.ring[i] < R.CURSE and f.ring[i] & 63 in ids:
			return i
	return -1


func _has(f, ids: Array) -> bool:
	return _find(f, ids) >= 0
