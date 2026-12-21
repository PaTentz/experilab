extends RefCounted
## The teacher: one short box at a time, the first time something matters, never two new things in one step.
## A lesson goes away when you've done it (or read it and gone on), and never comes back. The first fight teaches by doing:
## the flame waits until you've put the shield where the big hit lands (owner, 2026-12-21: "rebuild it").

const T = preload("res://prototypes/ritual_loop/view/table.gd")
const R = preload("res://prototypes/ritual_loop/data/runes.gd")
const E = preload("res://prototypes/ritual_loop/data/enemies.gd")
const F = preload("res://prototypes/ritual_loop/rules/fight.gd")

## Every lesson, in the order they're wanted. A test can mark them all as known.
const IDS := ["burn", "bighit", "blocked", "swap", "numbers", "rite", "back", "ahead", "shield", "turn2", "ringhit", "cursed", "egg", "ash",
	"neighbours", "anger", "hold"]
## These stay up while the trouble lasts (3 steps at most), not just for one step.
const STAYS := ["ringhit", "cursed", "egg", "ash"]
## These stay until you've done what they say. BIGHIT also holds the flame until you have.
const WAITS := ["swap", "bighit", "back"]

var g
var _now := ""
var _step := -1
var _since := 0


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
	if what != "swap" or g.screen == null or not ("f" in g.screen):
		return
	if g.screen.f.lesson:
		learn("swap")                           # the first fight teaches swapping itself
	if _now == "swap" or _now == "back":
		learn(_now)
		_now = ""
	elif _now == "bighit" and _shielded(g.screen.f):
		learn("bighit")
		learn("swap")
		_now = ""
		g._note_t = 0.0                         # "first put the shield..." is done


## The first fight's big hit: the slot it lands on, and whether a shield stands there now.
func _big(f) -> int:
	return f.where(1)


func _shielded(f) -> bool:
	var r: int = f.ring[_big(f)]
	return r < R.CURSE and R.fam(r) == R.WARD


## Why SPACE can't go on yet ("" = it can).
func waits(s) -> String:
	var f = s.f
	if g.demo or s.over or not f.lesson or f.steps != 1 or known("bighit") or _shielded(f):
		return ""
	var n: int = f.move_power(1)
	return ("First put the blue SHIELD from your hand on the rune with the big %d beside it." % n) if f.swaps > 0 else \
		("Not that one. Press UNDO (Z) and put the SHIELD on the rune with the big %d beside it." % n)


## What to say in this fight, right now. {} = nothing.
func say(s) -> Dictionary:
	if g.demo or s.over:
		return {}
	var f = s.f
	if f.steps != _step:                        # you went on
		if _now != "" and _now not in WAITS and (_now not in STAYS or f.steps - _since >= 3):
			learn(_now)
			_now = ""
		elif _now != "bighit" and f.steps - _since >= 3:
			learn(_now)                         # not needed yet: don't keep saying it
			_now = ""
		_step = f.steps
	var P: Array = T.places(f.shape, f.ring.size())
	var here: Vector2 = P[f.flame]
	var rite: Array = f.rite()
	var how := {F.TRINITY: "3 runes of one colour side by side", F.BRAID: "two colours taking turns all the way round",
		F.LITANY: "5 different colours", F.DEVOTION: "one colour only"}
	var big: int = f.move_power(1) if f.lesson and f.steps == 1 and f.queue.size() > 1 else 0
	var list := [
		["burn", f.steps == 0, "Kill the creature before it kills you. The flame is on this rune: press SPACE (or STEP) and the rune goes off. Then the creature does what the sign beside the rune says.", here + Vector2(0, 22)],
		["bighit", f.lesson and f.steps == 1 and not _shielded(f),
			("Look at the %d: when the flame gets to THIS rune, the creature hits you for %d. Drag the blue SHIELD from your hand onto this rune. It goes off first and blocks the hit." % [big, big] if f.swaps > 0
			else "Not that one. Press UNDO (Z), then drag the blue SHIELD onto the rune with the %d beside it." % big), P[_big(f)]],
		["blocked", f.lesson and f.steps == 3 and _unhurt(), "Your shield took that big hit: you lost nothing. That's the whole game. See what the creature will do, and put the right rune where the flame will be by then.", P[f.where(-1)]],
		["swap", not f.lesson and f.steps >= 1 and f.swaps > 0 and not f.hand.is_empty() and not s.closed(), "Before each step you may swap ONE rune: drag it from your hand onto any rune but the one the flame is on (that one is locked). Use it to put the right rune where the flame will be when the creature hits.", P[f.where(1)]],
		["numbers", f.steps >= 2, "The number on a rune is what it will do. White is damage, blue is shield, orange is burn (fire that keeps hurting).", here + Vector2(0, 16)],
		["rite", f.steps > 0 and f.lap_steps == f.path.size() - 1,
			("When the flame has been all the way round, your WHOLE ring is judged. Yours has %s: that's a %s, and it goes off now. See the top left." % [how.get(rite[0], ""), F.RITE_NAMES[rite[0]]] if rite[0] != F.RITE_NONE
			else "When the flame has been all the way round, your WHOLE ring is judged. 3 runes of the same colour side by side make a RITE, a big extra blow. Yours has none yet."), Vector2(57, 102)],
		["back", f.lesson and f.steps >= 6 and f.hand.has(1) and f.swaps > 0 and f.can_swap(2), "Shields keep you alive, but they don't kill. Now the big hit is over, swap the red Strike from your hand back in, where it was.", P[2]],
		["ahead", not f.lesson and f.steps >= 3, "Top right: your blood and the creature's health 3 steps from now. It's never wrong. Hold a rune over a slot to see what that swap would change.", Vector2(583, 102)],
		["shield", not f.lesson and f.steps >= 4, "Half of your shield fades after every step. So put it up right before a big hit, not long before.", Vector2(150, 342)],
		["turn2", f.laps >= 1 and rite[0] == F.RITE_NONE, "That lap gave you no rite. Put 3 runes of the same colour side by side.", Vector2(57, 102)],
		["ringhit", _ring_attack(f) >= 0, "A purple sign attacks your RING, not you. The mark shows which rune. ! means this step, 1 means the next. Save a good rune by swapping it out.", P[maxi(0, _ring_attack(f))]],
		["cursed", f.ring.has(R.CURSE), "A CURSE. It costs you %d blood when the flame gets here. Swap it into your hand: there it does nothing." % f.m_curse, P[maxi(0, f.ring.find(R.CURSE))]],
		["egg", f.ring.has(R.EGG), "An EGG. Put any rune on it before it hatches into a curse.", P[maxi(0, f.ring.find(R.EGG))]],
		["ash", f.ring.has(R.ASH), "ASH is a dead slot, and it spoils your rite. Put any rune from your hand on it.", P[maxi(0, f.ring.find(R.ASH))]],
		["neighbours", _has(f, [2, 10, 15, 18]), "Some runes get better from their NEIGHBOURS, the two runes chained to them. Point at a rune to read what it wants.", P[maxi(0, _find(f, [2, 10, 15, 18]))]],
		["anger", not f.lesson and f.steps >= 8, "When this candle has burned down, the creature gets ANGRY: from then on every hit does 1 more. Don't take too long.", Vector2(600, 340)],
		["hold", not f.lesson and f.steps >= 12, "Happy with your ring? Hold SPACE and it keeps going on its own.", Vector2(583, 260)],
	]
	if _now in STAYS:                           # its trouble is over: learned
		for l: Array in list:
			if l[0] == _now and not l[1]:
				learn(_now)
				_now = ""
	for l: Array in list:
		if known(l[0]) or not l[1]:
			continue
		if _now != "" and _now != l[0]:
			continue
		if _now != l[0]:
			_since = f.steps
		_now = l[0]
		return {"text": l[2], "at": Vector2(320, 146), "to": l[3]}
	return {}


## The last step cost you no blood.
func _unhurt() -> bool:
	var log_: Array = g.run.lap_log if g.run != null else []
	return not log_.is_empty() and int(log_[-1]["hp"]) >= int(log_[-1]["was"])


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
