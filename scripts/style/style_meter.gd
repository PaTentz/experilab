class_name StyleMeter
extends Node
## The style meter (docs/style_meter.md): everything cool you do in a fight is named in the feed
## and gives style points; enough points make a rank (D up to X). Going quiet drains it, higher
## ranks drain faster, and getting hit drops it by as much as the hit took from you. The player
## builds it (player.style). Its ranks, moves and modifiers are data: resources/style/style_book.tres.
## Offline only for now (the plan: online it's off, nothing is sent).

## A move (or several at once) was named: its text in the feed and the points it gave.
signal scored(text: String, points: float)
## The rank changed (-1 = no rank). `by_hit`: you got hit.
signal rank_changed(rank: int, up: bool, by_hit: bool)
## A move done for the first time ever (the style book: NEW!).
signal found_move(id: StringName)

const BOOK := "res://resources/style/style_book.tres"
## The moves you have ever done (the style book in the Codex): { move id: true }, kept on disk.
const FOUND_PATH := "user://style_book.json"
static var found_path := FOUND_PATH   ## (tests point this at a throwaway file)
static var found := {}
static var _found_loaded := false

## The meter works (off: no points, no feed, no rank).
@export var on := true
## Style points per point of damage you deal to an enemy (so every weapon earns the same for the
## same damage; the moves give their own points on top). More = ranks come faster from plain hits.
@export_range(0.0, 200.0, 0.5, "or_greater") var points_per_damage := 20.0
## How many ranks a hit that took ALL your health would cost; a hit takes this times its share
## of your health (4: a quarter of your health = one rank, half = two). 0 = hits don't drop it.
@export_range(0.0, 10.0, 0.1, "or_greater") var drop_ranks_per_health := 4.0
## Seconds without any style before it drains faster (less = you have to keep it going).
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:s") var quiet_time := 3.0
## How much faster it drains once you've gone quiet (or the fight is over).
@export_range(1.0, 20.0, 0.1, "or_greater") var quiet_drain_mult := 3.0
## Seconds after the last enemy stops fighting that things you do still count (the kill that
## ends a fight, a reload right after).
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:s") var fight_linger := 3.0
## Two kills within this many seconds make a MULTI KILL (0 = never).
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var multi_kill_window := 1.5
## Seconds a feed line stays (the same move again in that time adds to its count instead).
@export_range(0.5, 10.0, 0.1, "or_greater", "suffix:s") var feed_time := 2.5
## At most this many feed lines at once (the oldest go first).
@export_range(1, 20, 1) var feed_lines := 6

## The first time ever you do a move it says NEW! and gives this many points on top (the style
## book in the Codex keeps what you found). 0 = just the NEW! tag.
@export_range(0.0, 1000.0, 1.0, "or_greater") var new_bonus := 100.0

@export_group("Heals")
## Your rank multiplies the life good play gives back (each rank's heal_mult in the book: D x1 up
## to X x2.5). Off: heals are the same at every rank.
@export var boosts_heals := true
## Which heals it boosts (the reason a heal gives: "rally", "hit", "parry", "finisher", "rip"). Not regen or
## the flask: those aren't from playing well.
@export var boosted := PackedStringArray(["rally", "hit", "parry", "finisher", "rip"])

@export_group("Freshness")
## Freshness (docs/style_meter.md, section 4): every weapon action (a weapon's shot, its hold,
## a sword move) and every verb (punch, hook, slam, parry, guard) wears out as you use it and
## pays less (FRESH x1.5, USED x1, STALE x0.5, DEAD x0: the levels are in the book). Using other
## things and time rest it. Off: everything always pays x1.
@export var fresh_on := true
## Damage dealt with one thing that wears it one step (the book's levels: about 1.5 steps is
## still FRESH, 6 is DEAD). Less = things wear out faster, you have to switch more.
@export_range(0.05, 50.0, 0.05, "or_greater") var damage_per_wear := 4.0
## Wear a named verb move adds each time (a hook punch, a parry...).
@export_range(0.0, 5.0, 0.05, "or_greater") var verb_wear := 1.0
## When one thing wears, every other thing rests by this much of it (1 = as much: switching
## weapons and moves is how you keep them fresh). 0 = only time rests them.
@export_range(0.0, 3.0, 0.05, "or_greater") var rest_on_other := 1.0
## Wear every thing loses per second on its own (more = a short break makes things fresh again).
@export_range(0.0, 5.0, 0.01, "or_greater", "suffix:/s") var rest_per_second := 0.25
## The most wear a thing can hold (so a dead thing comes back in a while, not never).
@export_range(1.0, 50.0, 0.5, "or_greater") var wear_max := 7.0

var book: StyleBook
var player: Player
var points := 0.0
var rank := -1            ## index into book.ranks; -1 = no rank yet
var rank_word := ""       ## the word picked for the rank now
## The feed, newest last: {key, text, count, points, t, born, tag, tag_color} (tag: STALE, DEAD).
var feed: Array[Dictionary] = []
var _clock := 0.0
var _quiet := 0.0
var _since_fight := 1.0e6
var _last_kill := -1.0e6
## How worn each thing is (thing -> wear; freshness). A weapon action is "rifle/fire", a verb "hook".
var wear := {}
var _last_action := {}   ## (weapon id -> the action it last started: whose hits are whose, when the hit doesn't say)
## This fight so far (kept through your death, for the death screen, the records and the run
## recordings; a new fight starts it again): see fight_stats().
var fight := {}
var _was_in := false


func _ready() -> void:
	book = load(BOOK) as StyleBook
	if player == null:
		player = get_parent() as Player
	_wire.call_deferred()   # (the player's melee, sword and gun are built after this)


func _wire() -> void:
	if player == null:
		return
	player.hurt.connect(_on_hurt)
	player.died.connect(reset)
	player.respawned.connect(reset)
	_hook_fighters()   # (the ones there before this player)
	player.perfect_dodged.connect(func() -> void: event("perfect_dodge"))
	player.did.connect(func(what: StringName) -> void: event(String(what)))   # (your named moments: the book's moves with that event)
	if player.arsenal != null:
		player.arsenal.used.connect(func(d: WeaponDef, action: StringName) -> void:
			if d != null:
				_last_action[d.id] = action)


# ---------------------------------------------------------------- reading it

## The rank now, or null (no rank yet).
func rank_def() -> StyleRankDef:
	return book.ranks[rank] if rank >= 0 and rank < book.ranks.size() else null


## The letter now ("" = no rank).
func letter() -> String:
	var r := rank_def()
	return r.letter if r != null else ""


## How far into the rank now (0..1): the bar under the letter.
func progress() -> float:
	var p := _pos(points)
	return p - floorf(p)


## How much a heal for this reason is multiplied by now (1 = normal: no rank, D, switched off,
## or a heal it doesn't boost).
func heal_mult(why: String) -> float:
	var r := rank_def()
	if r == null or not boosts_heals or not boosted.has(why) or not _counts():
		return 1.0
	return maxf(r.heal_mult, 1.0)


## What the rank does to your heals now, for the screen (1 = nothing).
func heal_boost_now() -> float:
	var r := rank_def()
	return maxf(r.heal_mult, 1.0) if r != null and boosts_heals and not boosted.is_empty() and _counts() else 1.0


## How fresh this thing is now (a weapon action "rifle/fire", a verb "hook"); null = freshness off
## or no levels in the book. "" (a burn ticking, nothing to wear) is always the plain level.
func fresh_of(thing: String) -> StyleFreshDef:
	if not fresh_on or thing == "" or book == null or book.freshness.is_empty():
		return null
	return book.fresh_level(float(wear.get(thing, 0.0)))


## What this thing's points are multiplied by now (1 = freshness off).
func fresh_mult(thing: String) -> float:
	var f := fresh_of(thing)
	return f.mult if f != null else 1.0


## This fight in numbers (the death screen, the records, the run recordings):
##   score (style points earned), best_rank (-1 = none) and best_letter, top_time (seconds at that
##   best rank), rank_time (letter -> seconds), moves (lines named), used (thing -> damage dealt
##   with it) and most_used, went_stale (times something wore to a tagged level: STALE, DEAD).
func fight_stats() -> Dictionary:
	if fight.is_empty():
		_new_fight()
	var s := fight.duplicate(true)
	var bd: StyleRankDef = book.ranks[int(s["best_rank"])] if int(s["best_rank"]) >= 0 and int(s["best_rank"]) < book.ranks.size() else null
	s["best_letter"] = bd.letter if bd != null else ""
	s["best_color"] = bd.color if bd != null else Color.WHITE
	var most := ""
	for k: String in s["used"]:
		if most == "" or float(s["used"][k]) > float(s["used"][most]):
			most = k
	s["most_used"] = most
	return s


## A fight is on now (or just ended): what you do counts.
func in_fight() -> bool:
	return _since_fight <= fight_linger or _fighting()


# ---------------------------------------------------------------- earning it

## Something happened (a perfect dodge, a parry, a shatter...): its move goes in the feed, if
## there is one for it and a fight is on. `details` narrow it ("crit", "hook", "shatter").
func event(name: String, details: Array = [], at: Variant = null, flags := -1) -> void:
	if not _counts() or not in_fight():
		return
	var ms := book.moves_for(name, details)
	if not ms.is_empty():
		score(ms, at, flags)


## Name these moves together (with whatever modifiers apply) and give their points. `at`: where
## the target was (for POINT BLANK / FROM FAR); `flags`: what you were doing back then (-1: now);
## `thing`: what did it (a weapon action, a verb: its freshness multiplies it; "" = the first
## move's verb, if it has one). Moves with a verb wear it.
func score(ms: Array[StyleMoveDef], at: Variant = null, flags := -1, thing := "") -> float:
	if ms.is_empty() or not _counts():
		return 0.0
	var ids: Array = []
	var words: PackedStringArray = []
	var base := 0.0
	for m: StyleMoveDef in ms:
		ids.append(m.id)
		base += m.points
		if thing == "" and m.verb != &"":
			thing = String(m.verb)
	var fresh := fresh_of(thing)
	var dist := -1.0
	if at is Vector3 and player != null:
		dist = player.global_position.distance_to(at)
	var mult := 1.0
	var key_parts: PackedStringArray = []
	for d: StyleModDef in book.mods:
		if d != null and d.applies(player.state if player != null else null, flags, dist, ids):
			mult *= d.mult
			words.append(d.word)
			key_parts.append(String(d.id))
	for m: StyleMoveDef in ms:
		words.append(m.word())
		key_parts.append(String(m.id))
	var tag := ""
	var tag_color := Color.WHITE
	if fresh != null:
		mult *= fresh.mult
		if fresh.tagged:
			tag = fresh.word
			tag_color = fresh.color
			key_parts.append(tag)
	var pts := base * mult
	var new_ids := _first_time(ms)
	if not new_ids.is_empty():   # (the first time ever: NEW!, a bonus, a page in the style book)
		tag = "NEW!"
		tag_color = Color(1.0, 0.82, 0.3)
		key_parts.append(tag)
		pts += new_bonus * new_ids.size()
	_ensure_fight()
	fight["moves"] = int(fight["moves"]) + 1
	add_points(pts)
	_to_feed(" + ".join(key_parts), " + ".join(words), pts, tag, tag_color)
	scored.emit(" + ".join(words) + ((" " + tag) if tag != "" else ""), pts)
	for m: StyleMoveDef in ms:
		if m.verb != &"":
			_wear(String(m.verb), verb_wear)
	return pts


## Plain points (damage you dealt): no feed line.
func add_points(p: float) -> void:
	if p <= 0.0 or not _counts():
		return
	_ensure_fight()
	fight["score"] = float(fight["score"]) + p
	points = minf(points + p, _cap())
	_quiet = 0.0
	_update_rank(false)


## Back to nothing (you died, a retry, a respawn).
func reset() -> void:
	points = 0.0
	feed.clear()
	wear.clear()
	_was_in = false   # (a death, a retry: the next thing that counts is a new fight; its numbers stay till then)
	_last_kill = -1.0e6
	_quiet = 0.0
	_update_rank(false)


# ---------------------------------------------------------------- what it hears

func _on_fighter_hit(hit: HitInfo, r: HitResult) -> void:
	if hit == null or r == null or hit.by != player or not _counts():
		return
	_since_fight = 0.0   # (a hit on an enemy is a fight, even the one that ends it)
	var thing := _thing_of(hit)
	var fm := fresh_mult(thing)   # (how fresh it was when it hit: the wear comes after)
	add_points(r.damage * points_per_damage * fm)
	var ms: Array[StyleMoveDef] = []
	if r.killed:
		ms.append_array(book.moves_for("kill", ["crit"] if r.crit else []))
		if multi_kill_window > 0.0 and _clock - _last_kill <= multi_kill_window:
			ms.append_array(book.moves_for("multi_kill"))
		_last_kill = _clock
	var kind := _kind_of(hit)
	if kind.style_move:   # (a hook, a slam, a parry: moves of their own)
		ms.append_array(book.moves_for("hit", [kind.style_verb]).filter(func(m: StyleMoveDef) -> bool: return m.detail != ""))
	if not ms.is_empty():
		score(ms, hit.at, hit.moves if hit.moves != 0 else -1, thing)
	if thing != "":
		_ensure_fight()
		fight["used"][thing] = float(fight["used"].get(thing, 0.0)) + r.damage
		if damage_per_wear > 0.0:
			_wear(thing, r.damage / damage_per_wear)


## What dealt this hit, for freshness: a verb (punch, hook, slam, a shot sent back = parry) or the
## weapon action that fired it ("shotgun/fire"); "" = nothing to wear (a burn ticking, a hazard).
func _thing_of(hit: HitInfo) -> String:
	if hit.kind == &"condition" or hit.kind == &"hazard":
		return ""
	var kind := _kind_of(hit)
	if kind.style_verb != "" and (not kind.verb_only_bare or Combat.now.weapon == null):   # (a swung weapon lands as a punch too, with itself as the weapon: that one's its action)
		return kind.style_verb
	if Combat.now.weapon == null or Combat.now.weapon.id == &"":
		return ""
	var act: StringName = Combat.now.action if Combat.now.action != &"" else _last_action.get(Combat.now.weapon.id, &"")
	return "%s/%s" % [Combat.now.weapon.id, act]


## The way a hit landed (HitKind): a body slam lands as a "hit" tagged "slam".
func _kind_of(hit: HitInfo) -> HitKind:
	if hit.tags.has("slam") and Combat.now.weapon == null:
		return HitKinds.of(&"slam")
	return HitKinds.of(hit.kind)


## Use wears `thing` by `amount`; every other thing rests by rest_on_other of it.
func _wear(thing: String, amount: float) -> void:
	if not fresh_on or thing == "" or amount <= 0.0:
		return
	for k: String in wear.keys():
		if k != thing:
			wear[k] = float(wear[k]) - amount * rest_on_other
			if float(wear[k]) <= 0.0:
				wear.erase(k)
	var before := fresh_of(thing)
	wear[thing] = minf(float(wear.get(thing, 0.0)) + amount, wear_max)
	var after := fresh_of(thing)
	if after != null and after.tagged and (before == null or not before.tagged):
		_ensure_fight()
		fight["went_stale"] = int(fight["went_stale"]) + 1


## The moves among these never done before: now found (saved; found_move for each).
func _first_time(ms: Array[StyleMoveDef]) -> Array[StringName]:
	var got: Array[StringName] = []
	_load_found()
	for m: StyleMoveDef in ms:
		if m.id != &"" and not found.has(String(m.id)) and not got.has(m.id):
			got.append(m.id)
			found[String(m.id)] = true
	if not got.is_empty():
		_save_found()
		for id in got:
			found_move.emit(id)
	return got


## Have you ever done this move? (the style book)
static func is_found(id: StringName) -> bool:
	_load_found()
	return found.has(String(id))


static func _load_found() -> void:
	if _found_loaded:
		return
	_found_loaded = true
	found = {}
	if FileAccess.file_exists(found_path):
		var data: Variant = SafeFile.read_json(found_path)
		if data is Dictionary:
			for k in data:
				found[String(k)] = true


## (scripted runs with --lab-defaults don't write: they'd mark moves found you never did)
static func _save_found() -> void:
	if found_path == FOUND_PATH and OS.get_cmdline_user_args().has("--lab-defaults"):
		return
	SafeFile.write_text(found_path, JSON.stringify(found, "  "))


## (tests) Point the style book at another file and forget what was loaded.
static func use_found_file(path: String) -> void:
	found_path = path
	found = {}
	_found_loaded = false


## A fight starts its numbers again (the first thing that counts after no fight).
func _ensure_fight() -> void:
	if not _was_in or fight.is_empty():
		_new_fight()
	_was_in = true


func _new_fight() -> void:
	fight = {"score": 0.0, "best_rank": rank, "top_time": 0.0, "rank_time": {}, "moves": 0, "used": {}, "went_stale": 0}


func _on_hurt(amount: float) -> void:
	if amount <= 0.0 or points <= 0.0 or player == null or player.max_health <= 0.0:
		return
	var ranks := amount / player.max_health * drop_ranks_per_health
	points = _points_at(_pos(points) - ranks)
	_update_rank(true)


## Hooks every fighter there is now (the ones that come: _enter_tree); tests call it too.
func _hook_fighters() -> void:
	for f in Fighters.all():
		_hook(f)


func _hook(f: Fighter) -> void:
	if f == null or f.hit_taken.is_connected(_on_fighter_hit):
		return
	f.hit_taken.connect(_on_fighter_hit)
	f.part_broken.connect(func(_p: BodyPart) -> void: event("part_broken", [], Combat.center(f)))
	f.windup_cut.connect(func() -> void: event("windup_cut", [], Combat.center(f)))
	f.phase_changed.connect(func(_n: int) -> void: event("phase"))
	if f.tether != null:
		f.tether.crashed.connect(func(who: Fighter) -> void: event("crash", [], Combat.center(who)))
	if f.conditions != null:
		f.conditions.reacted.connect(func(rd: ReactionDef) -> void: event("reaction", [String(rd.id)], Combat.center(f)))
	if f.arena != null and not f.arena.won_fight.is_connected(_on_won):
		f.arena.won_fight.connect(_on_won)


func _enter_tree() -> void:   # (every fighter that comes)
	if not Fighters.events.joined.is_connected(_hook):
		Fighters.events.joined.connect(_hook)


func _exit_tree() -> void:   # (the list outlives this player)
	if Fighters.events.joined.is_connected(_hook):
		Fighters.events.joined.disconnect(_hook)


func _on_won() -> void:
	_since_fight = 0.0
	event("won")


# ---------------------------------------------------------------- keeping it

func _process(delta: float) -> void:
	_clock += delta
	_since_fight = 0.0 if _fighting() else _since_fight + delta
	_quiet += delta
	if not in_fight():
		_was_in = false   # (the next thing that counts starts a new fight's numbers)
	elif _was_in and rank >= 0:
		var l := letter()
		fight["rank_time"][l] = float(fight["rank_time"].get(l, 0.0)) + delta
		if rank == int(fight["best_rank"]):
			fight["top_time"] = float(fight["top_time"]) + delta
	if points > 0.0:
		var r := rank_def()
		var drain := r.drain if r != null else (book.ranks[0].drain if not book.ranks.is_empty() else 5.0)
		if _quiet > quiet_time or not in_fight():
			drain *= quiet_drain_mult
		points = maxf(points - drain * delta, 0.0)
		_update_rank(false)
	while not feed.is_empty() and (_clock - float(feed[0]["t"]) > feed_time or feed.size() > feed_lines):
		feed.pop_front()
	if not wear.is_empty() and rest_per_second > 0.0:
		for k: String in wear.keys():
			wear[k] = float(wear[k]) - rest_per_second * delta
			if float(wear[k]) <= 0.0:
				wear.erase(k)


func _to_feed(key: String, text: String, pts: float, tag := "", tag_color := Color.WHITE) -> void:
	for e: Dictionary in feed:
		if e["key"] == key and _clock - float(e["t"]) <= feed_time:
			e["count"] = int(e["count"]) + 1
			e["points"] = float(e["points"]) + pts
			e["t"] = _clock
			feed.erase(e)
			feed.append(e)   # (back to newest)
			return
	feed.append({"key": key, "text": text, "count": 1, "points": pts, "t": _clock, "born": _clock, "tag": tag, "tag_color": tag_color})


func _update_rank(by_hit: bool) -> void:
	var r := int(floorf(_pos(points)))
	r = clampi(r, -1, book.ranks.size() - 1)
	if r == rank:
		return
	var up := r > rank
	rank = r
	if _was_in and not fight.is_empty() and rank > int(fight["best_rank"]):
		fight["best_rank"] = rank
		fight["top_time"] = 0.0
	var d := rank_def()
	rank_word = (d.words[randi() % d.words.size()] if not d.words.is_empty() else d.letter) if d != null else ""
	rank_changed.emit(rank, up, by_hit)


## Points as a rank position: -1..0 below D, 0..1 in D, 1..2 in C... (the top rank runs to the cap).
func _pos(p: float) -> float:
	var n := book.ranks.size()
	if n == 0:
		return -1.0
	var lo := 0.0
	for i in range(-1, n):
		var hi: float = book.ranks[i + 1].points if i + 1 < n else _cap()
		if p < hi or i == n - 1:
			return float(i) + clampf((p - lo) / maxf(hi - lo, 0.001), 0.0, 1.0)
		lo = hi
	return float(n - 1)


## The other way round: a rank position back to points.
func _points_at(pos: float) -> float:
	var n := book.ranks.size()
	if n == 0 or pos <= -1.0:
		return 0.0
	var i := clampi(int(floorf(pos)), -1, n - 1)
	var frac := clampf(pos - float(i), 0.0, 1.0)
	var lo: float = book.ranks[i].points if i >= 0 else 0.0
	var hi: float = book.ranks[i + 1].points if i + 1 < n else _cap()
	return lo + (hi - lo) * frac


## The most points it holds: the top rank and a quarter more.
func _cap() -> float:
	return book.ranks[book.ranks.size() - 1].points * 1.25 if not book.ranks.is_empty() else 0.0


func _counts() -> bool:
	return on and book != null and Net.state == Net.State.OFFLINE


func _fighting() -> bool:
	return Fighters.any_fighting()


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Style meter"   ## its section in the Lab (F1)
var lab_tab := "Health & style"   ## the Lab tab that section sits in
