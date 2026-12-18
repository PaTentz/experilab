class_name TLMachine
extends RefCounted
## THREE LEMONS rules: a normal slot machine. Pure data, no nodes, deterministic for a given seed.
##
## You have credits. Each spin costs your bet. Reels land (a HELD cell keeps its symbol) -> neighbours
## react, for this spin only, in a fixed order (see _react) -> the 5 lines pay -> TUMBLES (below).
## Every payout is "x bet". The reels never change.
##
## The gambling hooks (all deliberate, all in the open):
## - THE SOUR POT: a progressive jackpot fed by every bet; 3 lemons win it, but only your share of it
##   (your bet / your max bet). Bet small, win small. That's how they get you. It MUST DROP before
##   it reaches POT_CAP: a hidden point between the seed and the cap is picked; the paid spin that
##   pushes the pot past it drops the pot (your share again; Grandma pockets the rest).
## - FLUSH FRENZY: a toilet on all 3 reels = free spins with every win doubled (more toilets, more spins).
## - MYSTERY PIGEON: any spin, rarely, a pigeon poops coins on you.
## - GRANDMA'S PIGGY BANK: 4% of every paid bet drops into a pig that is kept between sessions. It
##   MUST BREAK within PIG_MAX paid spins (a hidden point from PIG_MIN on is picked) and then pays
##   everything in it, so it pays back exactly what went in: 4% of all betting, at any bet, whatever
##   you do (no "vulture" play: raising the bet near the end adds nothing). Paid for out of the
##   pigeon's budget (the pigeon used to return ~5.3%; now ~1.3%), so the total payback stays put.
## - DUE-O-METER: losing spins fill it; when full, the machine "feels bad" and gives pity spins.
## - FEVER: every paid spin in a row heats it up (line wins x1.05 ... x1.5); pause and it dies.
## - DOUBLE OR POO: after a win, gamble it on a 50/50, up to 5 times.
## - RANKS: the more you wager, the higher your rank, the bigger the bets you may place, and the
##   more GAMES this one cabinet will play (a multi-game cabinet, like real casinos have). A promotion
##   pays NOTHING: a cash bonus gave back ~36% of the early wagering, so betting 1 slowly won money
##   (tests/bust_check.gd). A real machine pays the same share whatever you do.
## - NO WAY TO BEAT IT: every way of playing pays back under 100% (tests/edge_check.gd). Grandma can't
##   be HELD: a held wild every spin paid back ~125%.
## - WHEEL OF MISFORTUNE: a bell on all 3 reels (finally, the bell does something) spins the wheel.
## - THE MACHINE HAS A DAY: now and then an event takes over for a few spins (happy hour, power cut,
##   pigeon flock, a cold, Grandma next door, the inspector).
## - TUMBLES: the winning symbols pop (what the neighbours destroyed stays gone: that's the joke);
##   the column drops and the reel refills from above, then everything reacts and pays again, each
##   tumble at a CHAIN multiplier that climbs (x1, x2, x3, ...). Grandma never pops (a sticky wild).
##   A line pays again only if something on it is new.
## - GRANDMA'S PURSE (hold and spin): 4+ coins land anywhere -> the coins stick with a value each,
##   3 respins; every new coin resets them to 3. When they run out, every coin pays. A full grid is
##   the GRAND (+100x). Rolled on the events dice, so it never shifts the reels.
## - GRANDMA'S HANDBAG (a pick bonus): EXACTLY 3 coins (one short of the purse) open her handbag:
##   9 things, 2 of them her false teeth (top and bottom set). Every pick pays, until a set of teeth
##   turns up. The first pick is always safe. The order is decided when the coins land (any pocket
##   you click reveals the next thing), so no way of picking does better than another.
## - GRANDMA STANDS UP (an expanding wild): a Grandma who lands sometimes stands up and fills her
##   whole reel (she's stretching her back). Before anything reacts; she stays up for the whole
##   tumble chain (Grandma never pops). Not while the inspector is watching.
## - THE BUTLER'S NUDGES (LEMONS VIP only; the fruit-machine NUDGE): after a paid spin that landed
##   with no win, the butler sometimes offers 1-3 nudges. Each nudge moves one reel DOWN one notch
##   (the next symbol on the strip comes in at the top). You choose the reels; then the spin pays as
##   usual (reactions, lines, tumbles, coins, scatters, all on the nudged grid). A reel with a HELD
##   symbol can't be nudged. The reels and the offer never change: only your choice does, so this is
##   the one place where playing well pays (a little): LEMONS VIP pays back a little more than LEMONS,
##   like a real high-limit room. spin() lets the butler pick (nudge_mode); the screen calls
##   spin_land(), nudge() and spin_settle() itself.
## - GRANDMA'S IOU BOOK: broke? Grandma lends you money, but every loan is an IOU. While you owe
##   her, she takes HALF of every win until it's paid back. At most 3 IOUs open; pay one off and she
##   lends again. Every IOU you pay off raises her trust, so her next loan is bigger. With 3 open and
##   no money, her PENSION is the safety net: a free 100 every 4 real hours.
## - FILLED REELS (modern video-slot style, owner 2026-12-10): no empty gaps on the strips. Where an
##   old fruit machine has blanks, these reels have cheap JUNK (a few kinds per game) that pays a
##   little and never reacts, like the A K Q J 10 of a modern slot. What the reactions destroy is
##   stuffed with junk straight after they're done (a "refill" event), so the screen is never left
##   with holes. Junk pays only 3 of the SAME on a line (Grandma doesn't stand in for junk) and a junk
##   line doesn't pop or tumble. In a tumble a line pays again only if a NEW symbol is on it.
## Each reaction is recorded as an event with a grid snapshot, so the screen can replay it.

const START_CREDITS := 100
const BETS: Array[int] = [1, 2, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000]
const POT_SEED := 200.0  # the pot's seed and cap up to a top bet of 250; they grow with your top bet above it
const POT_RATE := 0.04  # share of every paid bet that goes into the pot
const POT_CAP := 500.0  # the pot MUST DROP before it gets here (see pot_cap())
const POT_BASE_BET := 250.0
## GRANDMA'S IOU BOOK
const LOAN_SIZES: Array[int] = [100, 200, 500, 1000, 2500, 5000]  # by trust (IOUs paid off)
const MAX_IOUS := 3
const GRANDMA_CUT := 0.5  # of every win, while you owe her
const PENSION := 100
const PENSION_EVERY := 4 * 3600  # seconds (real time)
const FRENZY_SPINS := 7
const FRENZY_RETRIGGER := 5
const FRENZY_MULT := 2
const PITY_FULL := 15
## Beginner's luck: on a brand-new save the free spin meter fills after 5 losses (not 15) for the
## first 30 spins. Shown on the meter and in the log; nothing hidden.
const BEGINNER_SPINS := 30
const BEGINNER_PITY := 5
const PITY_SPINS := 3
const MYSTERY_CHANCE := 1.0 / 1000.0  # was 1/250 (~5.3%); 4 points of it went to the piggy bank
const PIG_RATE := 0.04  # share of every paid bet that goes into the pig
const PIG_MIN := 60  # the pig never breaks before this many paid spins...
const PIG_MAX := 240  # ...and always by this many
const MYSTERY_PAYS: Array[int] = [2, 3, 5, 5, 8, 10, 10, 15, 25, 50]
const FEVER_MAX := 10
const GAMBLE_MAX := 5
const MAX_TUMBLES := 8
const CHAIN_MAX := 8  # the chain multiplier stops climbing here
const PURSE_TRIGGER := 4  # coins that start GRANDMA'S PURSE
const PURSE_COINS := 2  # coins per reel, every game, as ONE stack (so the purse rate never depends on the layout)
const PURSE_RESPINS := 3
const PURSE_HIT := 0.075  # chance an empty cell lands a coin on a respin
## The Sewer's purse is a little stingier: its strips pay more, and at top bet (full jackpot share)
## with smart holds it measured 99.6%. Not by blanks: 23 or 24 blanks reshuffle the strips (88-108%).
const PURSE_HIT_GAME := {"sewer": 0.055}
const PURSE_VALUES: Array[int] = [1, 1, 1, 1, 2, 2, 2, 3, 3, 5, 10, 25]  # x bet; 25 = MINI
const PURSE_GRAND := 100
## GRANDMA'S HANDBAG: exactly this many coins open it (one more is the purse).
const BAG_TRIGGER := 3
const BAG_TEETH := 2  # her false teeth, top set and bottom set: either one ends it
## What else is in the bag: [icon, x bet, weight, name]. Drawn for each pocket.
const BAG_ITEMS := [
	["tp", 1, 44, "a used tissue"],
	["bean", 1, 28, "one (1) bean"],
	["pin", 2, 12, "a hat pin"],
	["coin", 2, 8, "a loose coin"],
	["candle", 3, 4, "a birthday candle"],
	["gift", 5, 2.6, "a present for you"],
	["ring", 10, 1, "her ring"],
	["moneybag", 25, 0.4, "her secret savings"],
]
## GRANDMA STANDS UP: the chance that a Grandma who lands stands up and fills her reel.
const STAND_CHANCE := 0.012
static var stand_override := -1.0  # tuning only (tests/rtp_long.gd stand=...)
## THE BUTLER'S NUDGES (LEMONS VIP)
const NUDGE_GAMES := ["vip"]
const NUDGE_CHANCE := 0.035  # of paid spins that landed with no win (about 1 paid spin in 35)
const NUDGE_COUNTS: Array[int] = [1, 1, 1, 2]
## What spin() does with an offer: "best" (the butler's pick, what a careful player finds),
## "none" (never nudge), "random". Tuning and tests only; the screen asks you.
static var nudge_mode := "best"
static var nudge_chance_override := -1.0  # tests only
static var nudge_count_override := 0  # tests only
## A spin that has landed but not paid yet (spin_land -> nudge -> spin_settle).
var nudges_left := 0
var _pend: Dictionary = {}
## GRANDMA'S NOTEBOOK: lifetime records, no gameplay (see `book`).
const BOOK := {"since": 0, "seconds": 0.0, "spins": 0, "nudges": 0, "nudge_wins": 0, "since_wagered": 0, "won": 0, "dry": 0, "dry_best": 0, "best_x": 0,
	"chain_best": 0, "stood": 0, "bags": 0, "bag_best": 0, "purses": 0, "grands": 0, "pigs": 0,
	"pots": 0, "wheels": 0, "frenzies": 0, "lemons": 0, "poos": 0}
const REFILL_HOLES := true  # what reactions destroy refills from above, after the reactions (see _fill_holes)
## [total wagered needed, title, highest bet index allowed]
const RANKS := [
	[0, "Curious Tourist", 3],
	[150, "Recreational Bean Counter", 4],
	[600, "Problem Enjoyer", 5],
	[2000, "Grandma's Biggest Regret", 6],
	[6000, "Legally A Casino", 7],
	[20000, "High Roller (Low Ceiling)", 8],
	[60000, "Knows The Cleaner By Name", 9],
	[200000, "Whale In Training", 10],
	[600000, "Whale", 11],
	[2000000, "Grandma's Heir", 12],
	[6000000, "Owns A Yacht (Inflatable)", 13],
	[20000000, "The House", 14],
]
## The games this one cabinet plays. Same credits, pot and rank; own reels, symbols and look.
const GAMES := {
	"classic": {"title": "THREE LEMONS", "rank": 0, "icon": "lemon"},
	"birthday": {"title": "GRANDMA'S 100TH", "rank": 1, "icon": "cake"},
	"sewer": {"title": "THE SEWER", "rank": 2, "icon": "croc"},
	"vip": {"title": "LEMONS VIP", "rank": 3, "icon": "crown"},
}
const GAME_ORDER := ["classic", "birthday", "sewer", "vip"]
## The wheel: [x bet, label]. -1 = 5 free frenzy spins, -2 = spin again.
const WHEEL := [[5, "x5"], [10, "x10"], [0, "GRANDMA\nTAKES IT"], [20, "x20"], [8, "x8"], [-1, "FREE\nSPINS"],
	[5, "x5"], [50, "x50"], [12, "x12"], [-2, "SPIN\nAGAIN"], [5, "x5"], [15, "x15"]]
## Events: [id, spins it lasts].
const EVENTS := [["happy", 5], ["dark", 3], ["flock", 5], ["cold", 5], ["granny", 5], ["inspector", 3]]
const EVENT_CHANCE := 1.0 / 60.0
const FLOCK_CHANCE := 1.0 / 3.0
const FLOCK_PAYS: Array[int] = [1, 1, 1, 2, 2, 3, 5]
const GRANNY_TIP := 6
const GIFT_POOL: Array[StringName] = [&"cherry", &"cherry", &"bell", &"seven", &"lemon", &"cake", &"cake",
	&"grandma", &"poop", &"bean", &"candle", &"tooth"]
const LINES := [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	[Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 2)],
	[Vector2i(0, 2), Vector2i(1, 1), Vector2i(2, 0)],
]
const NO_CELL := Vector2i(-1, -1)
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
## The reels of each game: symbols only; the blanks are added by count (BLANKS). Every reel of a
## game is the same mix except where noted; the ORDER on the strip is fixed by STRIP_SEEDS.
## Tuned with tests/rtp_long.gd so each game pays back a bit under 100% (~96%).
const CLASSIC_REEL := [&"cherry", &"cherry", &"cherry", &"cherry", &"bell", &"bell", &"seven", &"lemon", &"bean", &"bean",
	&"fish", &"fish", &"pigeon", &"toilet", &"toilet", &"dynamite", &"clown", &"mirror", &"grandma", &"baby", &"poop"]
## The middle classic reel has cats where the others have fish (a cat touching a fish = bones).
const CLASSIC_MIDDLE := {&"fish": &"cat"}
## The VIP game plays the classic reels (Very Identical Payouts).
const BIRTHDAY_REEL := [&"cherry", &"cherry", &"cherry", &"bell", &"bell", &"seven", &"lemon", &"cake", &"cake",
	&"gift", &"gift", &"candle", &"candle", &"tooth", &"tooth", &"grandma", &"bean", &"bean", &"pigeon", &"baby",
	&"toilet", &"toilet", &"poop"]
const SEWER_REEL := [&"cherry", &"cherry", &"cherry", &"bell", &"bell", &"seven", &"lemon", &"rat", &"rat", &"rat",
	&"croc", &"ring", &"tp", &"tp", &"toilet", &"toilet", &"poop", &"poop", &"fish", &"fish", &"pigeon", &"grandma",
	&"bean", &"bean"]
## JUNK per reel, per game (it fills the gaps a fruit machine leaves blank), split evenly between
## that game's kinds of junk (FILLER). The tuning knob for each game's payback, as blanks used to be.
const BLANKS := {"classic": 28, "birthday": 27, "sewer": 28}
const FILLER := {"classic": [&"sock", &"banana", &"can", &"worm"], "birthday": [&"balloon", &"candy", &"party", &"sock"],
	"sewer": [&"worm", &"can", &"sock", &"banana"]}
## Reel-strip order per game (see _build_strips), picked with tests/rtp_long.gd -- seeds=...
const STRIP_SEEDS := {"classic": 6, "birthday": 8, "sewer": 8}
## Tuning only (tests/rtp_long.gd blanks=...): overrides BLANKS (the junk count).
static var blanks_override: Dictionary = {}

var rng := RandomNumberGenerator.new()
## Events and the wheel roll on their own dice, so they never shift the reels.
var ev_rng := RandomNumberGenerator.new()
var game := "classic"
var strip_seed := -1  # -1 = the tuned STRIP_SEEDS (tests/rtp_long.gd can try others)
var event_kind := ""
var event_left := 0
var events_on := true
var _double: Dictionary = {}  # Grandma cells with her teeth in this spin
var _dropped_in: Dictionary = {}  # cells the last _tumble filled from the reel (new symbols)
static var chain_cap := 0  # tuning only: the highest chain multiplier (0 = CHAIN_MAX)
static var junk_pays := true  # tuning only
static var junk_wild := false  # tuning only: does Grandma stand in for junk on a line?
static var junk_pops := false  # tuning only: does a junk line pop and tumble?
var _top: Array = [0, 0, 0]  # per column: the strip index of the top cell (tumbles refill from above it)
## strips[reel] = Array of symbol ids, top to bottom (it wraps).
var strips: Array = [[], [], []]
## grid[col][row] = symbol id on screen.
var grid: Array = []
## src[col][row] = Vector2i(strip, index) the cell came from.
var src: Array = []
var credits := START_CREDITS
var bet_index := 0
var hold := NO_CELL
var last_hold := NO_CELL
var pot := POT_SEED
var pot_drop_at := 0.0  # hidden: the pot drops when it passes this (between the pot and POT_CAP)
var pig := 0.0  # coins in Grandma's piggy bank (4% of every paid bet since it last broke)
var pig_spins := 0  # paid spins since it last broke
var pig_break_at := 0  # hidden: it breaks on this paid spin (PIG_MIN..PIG_MAX)
var free_spins := 0
var free_kind := ""  # "frenzy" or "pity"
var free_bet := 1
var pity := 0
var fever := 0
var at_stake := 0
var gamble_rounds := 0
var total_wagered := 0
var grandma_loans := 0  # every loan ever (a stat; the milestones count it)
var ious: Array = []  # what you still owe on each open IOU, oldest first
var trust := 0  # IOUs paid off: her next loan is LOAN_SIZES[trust]
var pension_at := 0  # unix time her next pension can be collected
var lending := true  # Grandma's loans and pension. Off when playing on a real wallet: no free money.
# Stats.
var total_spins := 0
var best_win := 0
var farts := 0
var explosions := 0
var poops_made := 0
## Grandma's notebook (lifetime records; saved). "won" counts everything paid back (gambles
## included), from when the notebook started: `since_wagered` is what you had bet before that, so
## an old save's "lost" is honest. "since" and "seconds" are written by the screen (real time).
var book: Dictionary = BOOK.duplicate()


func setup(seed_value: int) -> void:
	rng.seed = seed_value
	ev_rng.seed = seed_value + 7919
	_build_strips()
	event_kind = ""
	event_left = 0
	credits = START_CREDITS
	bet_index = 0
	pot = pot_seed()
	_pick_drop()
	pig = 0.0
	pig_spins = 0
	_pick_pig()
	free_spins = 0
	free_kind = ""
	pity = 0
	fever = 0
	at_stake = 0
	total_wagered = 0
	grandma_loans = 0
	ious = []
	trust = 0
	pension_at = 0
	hold = NO_CELL
	last_hold = NO_CELL
	total_spins = 0
	best_win = 0
	farts = 0
	explosions = 0
	poops_made = 0
	book = BOOK.duplicate()
	nudges_left = 0
	_pend = {}
	_land(NO_CELL)


## The reels of the current game, in a FIXED order (like a real machine's reel strips). The order
## decides which symbols land next to each other, so it changes the payout rate a lot: every player
## gets the same tuned strips. strip_seed = -1 uses the tuned seed from STRIP_SEEDS.
func _build_strips() -> void:
	strips = []
	var srng := RandomNumberGenerator.new()
	var base: int = strip_seed if strip_seed >= 0 else int(STRIP_SEEDS.get("classic" if game == "vip" else game, 1))
	var reels := reels_of(game)
	for i in reels.size():
		var all: Array = (reels[i] as Array)
		var s: Array = all.filter(func(x: StringName) -> bool: return x != &"coin")
		srng.seed = base * 31 + i
		for k in range(s.size() - 1, 0, -1):
			var j := srng.randi_range(0, k)
			var t = s[k]
			s[k] = s[j]
			s[j] = t
		# Grandma's coins go in as one stack (a real reel-strip convention).
		var at := srng.randi_range(0, s.size())
		for k in all.count(&"coin"):
			s.insert(at, &"coin")
		strips.append(s)


static func reels_of(id: String) -> Array:
	var g := "classic" if id == "vip" else id
	var mix: Array = {"classic": CLASSIC_REEL, "birthday": BIRTHDAY_REEL, "sewer": SEWER_REEL}.get(g, CLASSIC_REEL)
	var blanks: int = blanks_override.get(g, BLANKS.get(g, 20))
	var out: Array = []
	for i in 3:
		var r: Array = []
		for sym in mix:
			r.append(CLASSIC_MIDDLE.get(sym, sym) if g == "classic" and i == 1 else sym)
		for k in PURSE_COINS:
			r.append(&"coin")
		var junk: Array = FILLER.get(g, FILLER["classic"])
		for k in blanks:
			r.append(junk[k % junk.size()])
		out.append(r)
	return out


## Every symbol the current game can show (for the paytable and the reactions card).
func symbols() -> Array:
	var out: Array = []
	for r in reels_of(game):
		for s in r:
			if s != &"blank" and not out.has(s):
				out.append(s)
	return out


func game_unlocked(id: String) -> bool:
	return rank() >= int(GAMES[id]["rank"])


## Switch the cabinet to another game. Not during free spins, not when it's locked.
func set_game(id: String) -> bool:
	if not GAMES.has(id) or not game_unlocked(id) or free_spins > 0 or at_stake > 0:
		return false
	game = id
	_build_strips()
	hold = NO_CELL
	last_hold = NO_CELL
	_land(NO_CELL)
	return true


func bet() -> int:
	return BETS[bet_index]


func change_bet(step: int) -> void:
	bet_index = clampi(bet_index + step, 0, max_bet_index())


func can_spin() -> bool:
	return _pend.is_empty() and (free_spins > 0 or credits >= bet())


## True between spin_land() and spin_settle().
func landed_pending() -> bool:
	return not _pend.is_empty()


func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if total_wagered >= RANKS[i][0]:
			r = i
	return r


func rank_title() -> String:
	return RANKS[rank()][1]


func max_bet_index() -> int:
	return RANKS[rank()][2]


## Fever multiplier on line wins: x1.0 cold, up to x1.5 when you never stop.
func fever_mult() -> float:
	return 1.0 + 0.05 * fever


## You paused. The fever dies.
func cool_down() -> void:
	fever = 0


## The pot's seed and cap: 200 and 500 up to a top bet of 250, then they grow with your top bet.
func pot_seed() -> float:
	return POT_SEED * maxf(1.0, BETS[max_bet_index()] / POT_BASE_BET)


func pot_cap() -> float:
	return POT_CAP * maxf(1.0, BETS[max_bet_index()] / POT_BASE_BET)


## What you owe Grandma in total.
func owed() -> int:
	var t := 0
	for a in ious:
		t += int(a)
	return t


## Her next loan (it grows with every IOU you pay off).
func loan_size() -> int:
	return LOAN_SIZES[mini(trust, LOAN_SIZES.size() - 1)]


func can_borrow() -> bool:
	return lending and ious.size() < MAX_IOUS


## Broke: Grandma lends you money and writes an IOU. Returns the amount (0: the book is full).
func insert_coin() -> int:
	if not can_borrow():
		return 0
	var a := loan_size()
	credits += a
	ious.append(a)
	grandma_loans += 1
	return a


## Seconds until her pension comes (0: it's here). `now` is unix time.
func pension_wait(now: int) -> int:
	return maxi(0, pension_at - now)


## Her pension: a free 100 (a gift, not a loan), every PENSION_EVERY seconds. Returns the amount.
func collect_pension(now: int) -> int:
	if not lending or pension_wait(now) > 0:
		return 0
	credits += PENSION
	pension_at = now + PENSION_EVERY
	return PENSION


## While you owe her, Grandma takes half of a win toward the oldest IOU. Returns [cut, IOUs paid off].
func _grandma_cut(win: int) -> Array:
	var cut := mini(owed(), int(win * GRANDMA_CUT))
	var left := cut
	var paid := 0
	while left > 0 and not ious.is_empty():
		var take := mini(left, int(ious[0]))
		ious[0] = int(ious[0]) - take
		left -= take
		if int(ious[0]) <= 0:
			ious.pop_front()
			paid += 1
	trust += paid
	return [cut, paid]


## DOUBLE OR POO: put `amount` (from your credits) at stake.
func gamble_start(amount: int) -> bool:
	if amount <= 0 or credits < amount or at_stake > 0:
		return false
	credits -= amount
	at_stake = amount
	gamble_rounds = 0
	book["won"] -= amount  # back in play: it only counts as won again when it's collected
	return true


## Pick a cup (0 or 1). One hides a lemon (double it), the other a poop (lose it all). Truly 50/50.
func gamble_pick(side: int) -> Dictionary:
	var lemon := rng.randi_range(0, 1)
	var won := side == lemon
	if won:
		at_stake *= 2
		gamble_rounds += 1
		book["lemons"] += 1
	else:
		at_stake = 0
		book["poos"] += 1
	return {"won": won, "lemon": lemon, "at_stake": at_stake, "can_go_on": won and gamble_rounds < GAMBLE_MAX}


func gamble_collect() -> int:
	var a := at_stake
	credits += a
	best_win = maxi(best_win, a)
	book["won"] += a
	at_stake = 0
	return a


## Everything worth keeping between sessions.
## A gamble still open when you save (you quit mid DOUBLE OR POO) is cashed in: the stake goes back
## into the credits and, in the notebook, back into "won" (it was taken out when the gamble began).
func to_save() -> Dictionary:
	var bk: Dictionary = book.duplicate()
	bk["won"] = int(bk["won"]) + at_stake
	return {"credits": credits + at_stake, "bet_index": bet_index, "pot": pot, "pot_drop_at": pot_drop_at, "pig": pig, "pig_spins": pig_spins, "pig_break_at": pig_break_at, "pity": pity, "total_wagered": total_wagered,
		"best_win": best_win, "total_spins": total_spins, "farts": farts, "explosions": explosions,
		"poops_made": poops_made, "grandma_loans": grandma_loans, "ious": ious, "trust": trust, "pension_at": pension_at, "free_spins": free_spins,
		"free_kind": free_kind, "free_bet": free_bet, "game": game, "event_kind": event_kind, "event_left": event_left,
		"book": bk}


func load_save(d: Dictionary) -> void:
	_pend = {}
	nudges_left = 0
	for k in d:
		if k in self:
			set(k, d[k])
	var clean: Array = []
	for a in ious:
		clean.append(int(a))
	ious = clean
	trust = int(trust)
	pension_at = int(pension_at)
	if pot_drop_at <= pot or pot_drop_at > pot_cap():
		_pick_drop()
	pig = float(pig)
	pig_spins = int(pig_spins)
	pig_break_at = int(pig_break_at)
	if pig_break_at <= pig_spins or pig_break_at > PIG_MAX:
		_pick_pig()
	# The notebook: every record it should have (a save from before it existed starts one now, so
	# "lost" only counts what was bet from here on).
	var had: Dictionary = d.get("book", {}) if d.get("book", {}) is Dictionary else {}
	book = BOOK.duplicate()
	for k in had:
		if book.has(k):
			book[k] = had[k]
	if not d.has("book"):
		book["since_wagered"] = int(total_wagered)
	credits = int(credits)
	at_stake = 0
	bet_index = clampi(int(bet_index), 0, max_bet_index())
	if not GAMES.has(game):
		game = "classic"
	_build_strips()
	_land(NO_CELL)


## HOLD a cell for the next spin (click it again to release). Not the same cell twice in a row, and
## never Grandma: holding the wild every spin would beat the machine.
func toggle_hold(cell: Vector2i) -> bool:
	if cell == last_hold or grid[cell.x][cell.y] == &"blank" or grid[cell.x][cell.y] == &"grandma":
		return false
	hold = NO_CELL if hold == cell else cell
	return true


## One spin. Costs the bet (unless it's a free spin); everything pays "x bet". Returns the events,
## lines and every bonus that happened, for the screen to replay.
## A whole spin in one call (tests, simulations, anything without a screen). Nudges, if offered,
## are taken the nudge_mode way.
func spin() -> Dictionary:
	spin_land()
	if nudges_left > 0:
		if nudge_mode == "best":
			for c in butler_pick():
				nudge(c)
		elif nudge_mode == "random":
			while nudges_left > 0:
				var ok: Array = nudge_reels()
				if ok.is_empty() or ev_rng.randf() < 0.3:
					break
				nudge(ok[ev_rng.randi_range(0, ok.size() - 1)])
	return spin_settle()


## The first half of a spin: pay for it, start an event, land the reels and maybe offer nudges.
## Returns what the screen needs to spin the reels; the rest comes from spin_settle().
func spin_land() -> Dictionary:
	assert(can_spin())
	var free := free_spins > 0
	var kind := free_kind if free else ""
	var b := free_bet if free else bet()
	var rank_before := rank()
	if free:
		free_spins -= 1
	else:
		credits -= b
		total_wagered += b
		pot += b * POT_RATE
		pig += b * PIG_RATE
		pig_spins += 1
		fever = mini(fever + 1, FEVER_MAX)
	total_spins += 1
	book["spins"] = int(book["spins"]) + 1
	# The machine has a day: maybe an event starts (only on paid spins), then it ticks down.
	var started := ""
	if not free and event_left == 0 and events_on and ev_rng.randf() < EVENT_CHANCE:
		var pick: Array = EVENTS[ev_rng.randi_range(0, EVENTS.size() - 1)]
		event_kind = pick[0]
		event_left = pick[1]
		started = event_kind
	var happening := event_kind if event_left > 0 else ""
	if event_left > 0:
		event_left -= 1
	var used_hold := hold
	_land(hold)
	_double = {}
	nudges_left = 0
	var nchance := nudge_chance_override if nudge_chance_override >= 0.0 else NUDGE_CHANCE
	if not free and NUDGE_GAMES.has(game) and not _line_win() and ev_rng.randf() < nchance:
		nudges_left = NUDGE_COUNTS[ev_rng.randi_range(0, NUDGE_COUNTS.size() - 1)]
		if nudge_count_override > 0:
			nudges_left = nudge_count_override
	_pend = {"free": free, "kind": kind, "b": b, "rank_before": rank_before, "started": started,
		"happening": happening, "used_hold": used_hold, "first": _snap(), "offered": nudges_left, "nudged": []}
	return {"landed": _snap(), "nudges": nudges_left, "free": free, "free_kind": kind, "free_left": free_spins,
		"bet": b, "hold": used_hold, "event_start": started, "event": happening, "event_left": event_left}


## Nudge reel `c` down one notch: the next symbol on its strip comes in at the top.
func nudge(c: int) -> bool:
	if nudges_left <= 0 or not nudge_reels().has(c):
		return false
	nudges_left -= 1
	var s: Array = strips[c]
	_top[c] = (_top[c] - 1 + s.size()) % s.size()
	for r in 3:
		var i: int = (_top[c] + r) % s.size()
		grid[c][r] = s[i]
		src[c][r] = Vector2i(c, i)
	_pend["nudged"].append(c)
	return true


## The reels you may nudge now (not one with a held symbol).
func nudge_reels() -> Array:
	var out: Array = []
	if nudges_left <= 0:
		return out
	for c in 3:
		if _pend.get("used_hold", NO_CELL).x != c:
			out.append(c)
	return out


## What a nudge on reel `c` would bring in at the top (you can see it above the window).
func peek_above(c: int) -> StringName:
	var s: Array = strips[c]
	return s[(_top[c] - 1 + s.size()) % s.size()]


## The butler's pick: the nudges (reels, in order) that make the best-looking landing, judged the
## way a careful player would: the lines, plus coins and scatters. Fewest nudges on a tie; [] if
## nothing helps.
func butler_pick() -> Array:
	var can := nudge_reels()
	var best: Array = []
	var best_v := _quick_value(grid)
	var n := nudges_left
	for a in n + 1:
		for bb in n + 1 - a:
			for cc in n + 1 - a - bb:
				var k := [a, bb, cc]
				var used := a + bb + cc
				if used == 0:
					continue
				var ok := true
				for c in 3:
					if k[c] > 0 and not can.has(c):
						ok = false
				if not ok:
					continue
				var g: Array = []
				for c in 3:
					var s: Array = strips[c]
					var col: Array = []
					for r in 3:
						col.append(grid[c][r] if k[c] == 0 else s[(_top[c] - k[c] + r + s.size() * 4) % s.size()])
					g.append(col)
				var v := _quick_value(g)
				if v > best_v + 0.001 or (absf(v - best_v) <= 0.001 and not best.is_empty() and used < best.size()):
					best_v = v
					best = []
					for c in 3:
						for i in k[c]:
							best.append(c)
	return best


## How good a landing looks before anything reacts: what the lines pay (x bet), plus rough values
## for coins and scatters (a careful player counts those too).
func _quick_value(g: Array) -> float:
	var keep := grid
	grid = g
	var v := 0.0
	for l in _pay_lines():
		v += float(l["coins"])
	var coins := 0
	var bells := 0
	var toilets := 0
	for c in 3:
		coins += (g[c] as Array).count(&"coin")
		bells += 1 if (g[c] as Array).has(&"bell") else 0
		toilets += 1 if (g[c] as Array).has(&"toilet") else 0
	if coins == BAG_TRIGGER:
		v += 4.5
	elif coins >= PURSE_TRIGGER:
		v += 12.0
	if bells == 3:
		v += 10.0
	if toilets == 3:
		v += 12.0
	grid = keep
	return v


## Does the grid as it stands pay on a line? (Before anything reacts.)
func _line_win() -> bool:
	for l in _pay_lines():
		if l["coins"] > 0:
			return true
	return false


## The second half of a spin: everything reacts, the lines pay, the features play out.
func spin_settle() -> Dictionary:
	assert(not _pend.is_empty())
	var free: bool = _pend["free"]
	var kind: String = _pend["kind"]
	var b: int = _pend["b"]
	var rank_before: int = _pend["rank_before"]
	var started: String = _pend["started"]
	var happening: String = _pend["happening"]
	var used_hold: Vector2i = _pend["used_hold"]
	var nudged: Array = _pend["nudged"]
	var offered: int = _pend["offered"]
	var first: Array = _pend["first"]
	_pend = {}
	nudges_left = 0
	var result := {"landed": _snap(), "events": [], "lines": [], "total": 0, "hold": used_hold, "bet": b,
		"free": free, "free_kind": kind, "free_left": free_spins, "mult": 1.0, "toilets": [], "frenzy": 0,
		"pot_win": 0, "pot_share": 0.0, "mystery": 0, "pity_spins": 0, "rank_up": -1, "rank_bonus": 0,
		"game": game, "event": happening, "event_start": started, "event_left": event_left, "wheel": [],
		"wheel_win": 0, "granny_tip": 0, "pot_drop": 0, "pot_drop_full": 0, "purse": {}, "bag": {}, "grandma_cut": 0, "ious_paid": 0, "pig": 0,
		"nudges_offered": offered, "nudged": nudged, "landed_first": first}
	# Scatters: count toilets and bells as they land (before anything reacts).
	result["toilets"] = _cells_of(&"toilet")
	var bells := {}
	for cell in _cells_of(&"bell"):
		bells[cell.x] = true
	var ev: Array = result["events"]
	_double = {}
	if happening != "inspector":
		_stand(ev)
	if happening == "cold":
		_sneeze(ev)
	if happening != "inspector":
		_react(ev)
	_fill_holes(ev, result["landed"])
	result["lines"] = _pay_lines()
	# TUMBLES: pop the winners and the holes, drop, refill, react and pay again.
	var steps: Array = []
	var before: Array = result["landed"]
	var lines_now: Array = result["lines"]
	var chain := 0
	while steps.size() < MAX_TUMBLES:
		var holes := _holes(before, lines_now)
		if holes.is_empty():
			break
		if _won_cells(lines_now) > 0:
			chain += 1
		_tumble(holes)
		var fresh: Dictionary = _dropped_in.duplicate()  # new from the reel (not what only fell)
		var dropped := _snap()
		var tev: Array = []
		if happening != "inspector":
			_react(tev)
		_fill_holes(tev, dropped)
		for c in 3:
			for r in 3:
				if grid[c][r] != dropped[c][r]:
					fresh[Vector2i(c, r)] = true
		lines_now = _pay_lines(fresh)
		var cap := chain_cap if chain_cap > 0 else CHAIN_MAX
		steps.append({"removed": holes, "grid": dropped, "events": tev, "lines": lines_now, "chain": clampi(chain, 1, cap)})
		before = dropped
	result["tumbles"] = steps
	var mult := fever_mult() if not free else 1.0
	if kind == "frenzy":
		mult = FRENZY_MULT
	if happening == "happy":
		mult *= 2.0
	elif happening == "dark":
		mult *= 3.0
	result["mult"] = mult
	# the same multiplier, factor by factor, so the screen can show where each part comes from
	var parts := []
	if kind == "frenzy":
		parts.append(["FLUSH FRENZY", float(FRENZY_MULT)])
	elif not free and fever_mult() > 1.001:
		parts.append(["fever", fever_mult()])
	if happening == "happy":
		parts.append(["HAPPY HOUR", 2.0])
	elif happening == "dark":
		parts.append(["POWER CUT", 3.0])
	result["mult_parts"] = parts
	var total := 0
	for e in ev:
		e["coins"] *= b
		total += e["coins"]
	var jackpot := false
	for l in result["lines"]:
		l["x"] = l["coins"]  # the pay in x-bet, before the bet and multiplier (the screen shows the sum)
		l["coins"] = int(round(l["coins"] * b * mult))
		total += l["coins"]
		if l["kind"] == "jackpot":
			jackpot = true
	for st in result["tumbles"]:
		for e in st["events"]:
			e["coins"] *= b
			total += e["coins"]
		for l in st["lines"]:
			l["x"] = l["coins"]
			l["coins"] = int(round(l["coins"] * b * mult * st["chain"]))
			total += l["coins"]
			if l["kind"] == "jackpot":
				jackpot = true
	if jackpot:
		var share := minf(1.0, float(b) / BETS[max_bet_index()])
		var won := int(pot * share)
		pot = maxf(pot_seed(), pot - won)
		if pot_drop_at <= pot:
			_pick_drop()
		result["pot_win"] = won
		result["pot_share"] = share
		total += won
	if happening == "flock" and ev_rng.randf() < FLOCK_CHANCE:
		result["mystery"] = b * FLOCK_PAYS[ev_rng.randi_range(0, FLOCK_PAYS.size() - 1)]
		total += result["mystery"]
	elif rng.randf() < MYSTERY_CHANCE:
		result["mystery"] = b * MYSTERY_PAYS[rng.randi_range(0, MYSTERY_PAYS.size() - 1)]
		total += result["mystery"]
	# GRANDMA'S PURSE: coins counted as they land (before anything reacts).
	var coins: Array = []
	for c in 3:
		for r in 3:
			if result["landed"][c][r] == &"coin":
				coins.append(Vector2i(c, r))
	if coins.size() >= PURSE_TRIGGER:
		result["purse"] = _purse(coins, b)
		total += result["purse"]["total"]
	elif coins.size() == BAG_TRIGGER:
		result["bag"] = _bag(b)
		total += result["bag"]["total"]
	# MUST DROP: a paid spin that pushes the pot past its hidden point drops it.
	if not free and pot >= pot_drop_at:
		var dshare := minf(1.0, float(b) / BETS[max_bet_index()])
		result["pot_drop"] = int(pot * dshare)
		result["pot_drop_full"] = int(pot)
		result["pot_share"] = dshare
		total += result["pot_drop"]
		pot = pot_seed()
		_pick_drop()
	# GRANDMA'S PIGGY BANK: on its hidden paid spin it breaks and pays everything in it.
	if not free and pig_spins >= pig_break_at:
		result["pig"] = int(pig)
		total += result["pig"]
		pig -= result["pig"]  # the odd fraction of a coin stays for next time
		pig_spins = 0
		_pick_pig()
	# WHEEL OF MISFORTUNE: a bell on every reel.
	if bells.size() == 3:
		var spins_left := 3
		while spins_left > 0:
			spins_left -= 1
			var seg := ev_rng.randi_range(0, WHEEL.size() - 1)
			result["wheel"].append(seg)
			var x: int = WHEEL[seg][0]
			if x == -2:
				continue
			if x == -1:
				if free_kind != "frenzy" or free_spins == 0:
					free_bet = b
				free_spins += 5
				free_kind = "frenzy"
			else:
				result["wheel_win"] += x * b
			break
		total += result["wheel_win"]
	if happening == "granny" and event_left == 0:
		result["granny_tip"] = GRANNY_TIP * b
		total += result["granny_tip"]
	if event_left == 0:
		event_kind = ""
	_finish(result, total, free, kind, b, used_hold, rank_before)
	return result


## Grandma's notebook: the records a spin can set.
func _write_book(result: Dictionary, total: int, free: bool, b: int) -> void:
	book["won"] += total
	if not free:
		if total < b:
			book["dry"] += 1
			book["dry_best"] = maxi(int(book["dry_best"]), int(book["dry"]))
		else:
			book["dry"] = 0
	book["best_x"] = maxi(int(book["best_x"]), total / maxi(b, 1))
	book["chain_best"] = maxi(int(book["chain_best"]), result["tumbles"].size())
	if not result["nudged"].is_empty():
		book["nudges"] += result["nudged"].size()
		book["nudge_wins"] += 1 if total > 0 else 0
	for e in result["events"]:
		if e["kind"] == "stand":
			book["stood"] += 1
	if not result["bag"].is_empty():
		book["bags"] += 1
		book["bag_best"] = maxi(int(book["bag_best"]), int(result["bag"]["total"]))
	if not result["purse"].is_empty():
		book["purses"] += 1
		book["grands"] += 1 if result["purse"]["grand"] else 0
	book["pigs"] += 1 if result["pig"] > 0 else 0
	book["pots"] += 1 if result["pot_win"] > 0 or result["pot_drop"] > 0 else 0
	book["wheels"] += 1 if not result["wheel"].is_empty() else 0
	book["frenzies"] += 1 if result["frenzy"] > 0 and not (free and result["free_kind"] == "frenzy") else 0


## GRANDMA STANDS UP: each Grandma who landed may stand up and fill her reel (an expanding wild).
## Rolled on the events dice, so it never shifts the reels.
func _stand(ev: Array) -> void:
	var chance := stand_override if stand_override >= 0.0 else STAND_CHANCE
	for c in 3:
		var at := -1
		for r in 3:
			if grid[c][r] == &"grandma":
				at = r
		if at < 0 or ev_rng.randf() >= chance:
			continue
		var filled: Array = []
		for r in 3:
			if grid[c][r] != &"grandma":
				grid[c][r] = &"grandma"
				filled.append(Vector2i(c, r))
		if not filled.is_empty():
			_event(ev, "stand", [Vector2i(c, at)] + filled, 0)


## GRANDMA'S HANDBAG: 9 pockets, in the order you'll open them. The first is never her teeth; the
## rest are shuffled. Every find pays until the first set of teeth.
func _bag(b: int) -> Dictionary:
	var weight := 0.0
	for it in BAG_ITEMS:
		weight += float(it[2])
	var draw := func() -> Array:
		var x := ev_rng.randf() * weight
		for it in BAG_ITEMS:
			x -= float(it[2])
			if x < 0.0:
				return it
		return BAG_ITEMS[0]
	var rest: Array = []
	for i in 9 - 1 - BAG_TEETH:
		rest.append(draw.call())
	for i in BAG_TEETH:
		rest.append(["tooth", 0, 0, "her teeth"])
	for k in range(rest.size() - 1, 0, -1):
		var j := ev_rng.randi_range(0, k)
		var t = rest[k]
		rest[k] = rest[j]
		rest[j] = t
	var items: Array = [draw.call()] + rest
	var coins := 0
	var opened := 0
	for it in items:
		opened += 1
		if it[0] == "tooth":
			break
		coins += int(it[1])
	return {"items": items.map(func(it: Array) -> Array: return [it[0], int(it[1]), it[3]]),
		"opened": opened, "coins": coins, "total": coins * b}


## Everything that reacts, in a fixed order.
func _react(ev: Array) -> void:
	_gifts(ev)
	_clowns(ev)
	_mirrors(ev)
	_dynamite(ev)
	_candles(ev)
	_toilets(ev)
	_beans(ev)
	_cats(ev)
	_crocs(ev)
	_rats(ev)
	_pigeons(ev)
	_poop(ev)
	_teeth(ev)


## The rest of a spin: pity, frenzy, credits, rank.
func _finish(result: Dictionary, total: int, free: bool, kind: String, b: int, used_hold: Vector2i, rank_before: int) -> void:
	# The Due-o-meter.
	if total < b and not free:
		pity += 1
		if pity >= pity_full() and free_spins == 0:
			pity = 0
			free_spins = PITY_SPINS
			free_kind = "pity"
			free_bet = b
			result["pity_spins"] = PITY_SPINS
	elif total >= b:
		pity = 0
	# Flush Frenzy.
	var toilets: int = result["toilets"].size()
	var reels_with := {}
	for t in result["toilets"]:
		reels_with[t.x] = true
	if reels_with.size() == 3:
		var add := FRENZY_SPINS if not (free and kind == "frenzy") else FRENZY_RETRIGGER
		add += (toilets - 3) * 2
		if free_kind != "frenzy" or free_spins == 0:
			free_bet = b
		free_spins += add
		free_kind = "frenzy"
		result["frenzy"] = add
	if free_spins == 0:
		free_kind = ""
	result["free_left"] = free_spins
	result["total"] = total
	var gc := _grandma_cut(total)
	result["grandma_cut"] = gc[0]
	result["ious_paid"] = gc[1]
	credits += total - gc[0]
	best_win = maxi(best_win, total)
	_write_book(result, total, free, b)
	last_hold = used_hold
	hold = NO_CELL
	var r := rank()
	if r > rank_before:
		result["rank_up"] = r  # no cash: a promotion opens bigger bets and games (rank_bonus stays 0)
		# a bigger top bet: the pot grows with it (it stays the same size, measured in top bets)
		var grow := pot_seed() / (POT_SEED * maxf(1.0, BETS[RANKS[rank_before][2]] / POT_BASE_BET))
		if grow > 1.0:
			pot *= grow
			pot_drop_at *= grow


# --- landing ---

func _land(keep: Vector2i) -> void:
	var kept_sym: StringName = &""
	var kept_src := NO_CELL
	if keep != NO_CELL:
		kept_sym = grid[keep.x][keep.y]
		kept_src = src[keep.x][keep.y]
	grid = []
	src = []
	for c in 3:
		var s: Array = strips[c]
		var stop := rng.randi_range(0, s.size() - 1)
		_top[c] = stop
		var col: Array = []
		var col_src: Array = []
		for r in 3:
			var i := (stop + r) % s.size()
			col.append(s[i])
			col_src.append(Vector2i(c, i))
		grid.append(col)
		src.append(col_src)
	if keep != NO_CELL:
		grid[keep.x][keep.y] = kept_sym
		src[keep.x][keep.y] = kept_src


# --- reactions (fixed order) ---

func _clowns(ev: Array) -> void:
	var clowns := _cells_of(&"clown")
	if clowns.size() < 2:
		return
	# The whole grid turns a quarter turn clockwise: columns become rows, so the lines change.
	# Cell (c, r) moves to (2 - r, c).
	var g: Array = [[], [], []]
	var s: Array = [[], [], []]
	for c in 3:
		for r in 3:
			g[c].append(grid[r][2 - c])
			s[c].append(src[r][2 - c])
	grid = g
	src = s
	_event(ev, "clown", _cells_of(&"clown"), 0)


func _mirrors(ev: Array) -> void:
	for cell in _cells_of(&"mirror"):
		for d in [Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = cell + d
			if _inside(n):
				var s: StringName = grid[n.x][n.y]
				if s != &"mirror" and s != &"blank":
					grid[cell.x][cell.y] = s
					_event(ev, "mirror", [cell], 0, s)
					break


func _dynamite(ev: Array) -> void:
	for cell in _cells_of(&"dynamite"):
		if grid[cell.x][cell.y] != &"dynamite":
			continue  # already blown up by another stick
		var babies := _neighbours_of(cell, &"baby")
		if not babies.is_empty():
			_event(ev, "defused", [cell] + babies, 0)
			continue
		var hit: Array = [cell]
		for n in _neighbours(cell):
			var s: StringName = grid[n.x][n.y]
			if s != &"blank" and not TLSymbols.IMMUNE.has(s):
				hit.append(n)
		for h in hit:
			grid[h.x][h.y] = &"blank"
		explosions += 1
		_event(ev, "boom", hit, 0)


func _toilets(ev: Array) -> void:
	for cell in _cells_of(&"toilet"):
		if grid[cell.x][cell.y] != &"toilet":
			continue
		var paper := _neighbours_of(cell, &"tp")
		if not paper.is_empty():
			_event(ev, "clog", [cell] + paper, 0)
			continue
		var flushed: Array = []
		var pay := 0
		for n in _neighbours(cell):
			var s: StringName = grid[n.x][n.y]
			if s == &"blank" or s == &"toilet" or TLSymbols.IMMUNE.has(s):
				continue
			if s == &"poop":
				_flush_forever(n)
				pay += 3
			else:
				grid[n.x][n.y] = &"blank"
				pay += 1
			flushed.append(n)
		if not flushed.is_empty():
			_event(ev, "flush", [cell] + flushed, 0)


func _beans(ev: Array) -> void:
	var used := {}
	for cell in _cells_of(&"bean"):
		if used.has(cell) or grid[cell.x][cell.y] != &"bean":
			continue
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: Vector2i = cell + d
			if _inside(n) and not used.has(n) and grid[n.x][n.y] == &"bean":
				used[cell] = true
				used[n] = true
				var blown: Array = []
				for c in 3:
					var p := Vector2i(c, cell.y)
					var s: StringName = grid[c][cell.y]
					if s != &"bean" and s != &"blank" and not TLSymbols.IMMUNE.has(s):
						grid[c][cell.y] = &"blank"
						blown.append(p)
				farts += 1
				_event(ev, "fart", [cell, n] + blown, 1)
				break


func _cats(ev: Array) -> void:
	for cell in _cells_of(&"cat"):
		var eaten := _neighbours_of(cell, &"fish")
		if eaten.is_empty():
			continue
		for f in eaten:
			_perm(f, &"bones")
		_event(ev, "cat", [cell] + eaten, 0)


func _pigeons(ev: Array) -> void:
	for cell in _cells_of(&"pigeon"):
		for n in _neighbours(cell):
			if TLSymbols.is_fruit(grid[n.x][n.y]):
				_perm(n, &"poop")
				poops_made += 1
				_event(ev, "pigeon", [cell, n], 0)
				break


## Poop only spreads when there's a critical mass of it (2+ visible).
func _poop(ev: Array) -> void:
	var poops := _cells_of(&"poop")
	if poops.size() < 2:
		return
	for cell in poops:
		for n in _neighbours(cell):
			var s: StringName = grid[n.x][n.y]
			if s == &"poop" or s == &"blank" or s == &"toilet" or TLSymbols.IMMUNE.has(s):
				continue
			_perm(n, &"poop")
			poops_made += 1
			_event(ev, "spread", [cell, n], 0)
			break


## THE MACHINE CAUGHT A COLD: it sneezes one symbol clean off (a coin falls out of its nose).
func _sneeze(ev: Array) -> void:
	var cells: Array = []
	for c in 3:
		for r in 3:
			var s: StringName = grid[c][r]
			if s != &"blank" and not TLSymbols.IMMUNE.has(s):
				cells.append(Vector2i(c, r))
	if cells.is_empty():
		return
	var hit: Vector2i = cells[ev_rng.randi_range(0, cells.size() - 1)]
	grid[hit.x][hit.y] = &"blank"
	_event(ev, "sneeze", [hit], 1)


## Every present unwraps into the SAME random symbol.
func _gifts(ev: Array) -> void:
	var gifts := _cells_of(&"gift")
	if gifts.is_empty():
		return
	var into: StringName = GIFT_POOL[rng.randi_range(0, GIFT_POOL.size() - 1)]
	for g in gifts:
		grid[g.x][g.y] = into
	_event(ev, "unwrap", gifts, 0, into)


## Candles burn what touches them, unless Grandma blows them out (and wishes: x3).
func _candles(ev: Array) -> void:
	for cell in _cells_of(&"candle"):
		if grid[cell.x][cell.y] != &"candle":
			continue
		var gran := _neighbours_of(cell, &"grandma")
		if not gran.is_empty():
			grid[cell.x][cell.y] = &"blank"
			_event(ev, "wish", [cell] + gran, 3)
			continue
		var burnt: Array = []
		for n in _neighbours(cell):
			var s: StringName = grid[n.x][n.y]
			if s != &"blank" and s != &"candle" and not TLSymbols.IMMUNE.has(s):
				grid[n.x][n.y] = &"blank"
				burnt.append(n)
		if not burnt.is_empty():
			explosions += 1
			_event(ev, "fire", [cell] + burnt, 0)


## Crocs eat every rat touching them (x2 each); the rats become bones.
func _crocs(ev: Array) -> void:
	for cell in _cells_of(&"croc"):
		var rats := _neighbours_of(cell, &"rat")
		if rats.is_empty():
			continue
		for r in rats:
			grid[r.x][r.y] = &"bones"
		_event(ev, "croc", [cell] + rats, 2 * rats.size())


## Rats steal the ring, then two rats touching breed a third into an empty spot or onto junk.
func _rats(ev: Array) -> void:
	for cell in _cells_of(&"rat"):
		for n in _neighbours_of(cell, &"ring"):
			grid[n.x][n.y] = &"blank"
			_event(ev, "steal", [cell, n], 0)
	var bred := {}
	for cell in _cells_of(&"rat"):
		if bred.has(cell):
			continue
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var mate: Vector2i = cell + d
			if not _inside(mate) or grid[mate.x][mate.y] != &"rat" or bred.has(mate):
				continue
			for n in _neighbours(cell) + _neighbours(mate):
				if grid[n.x][n.y] == &"blank" or TLSymbols.is_junk(grid[n.x][n.y]):
					grid[n.x][n.y] = &"rat"
					bred[cell] = true
					bred[mate] = true
					bred[n] = true
					_event(ev, "breed", [cell, mate, n], 0)
					break
			break


## Grandma's teeth: touching Grandma, she puts them in. Lines through her pay double.
func _teeth(ev: Array) -> void:
	for cell in _cells_of(&"tooth"):
		for g in _neighbours_of(cell, &"grandma"):
			if _double.has(g):
				continue
			_double[g] = true
			grid[cell.x][cell.y] = &"blank"
			_event(ev, "teeth", [cell, g], 0)
			break


# --- lines ---

## Lines that pay now. With `fresh` (a tumble), only lines with a new symbol on them count.
func _pay_lines(fresh: Dictionary = {}) -> Array:
	var out: Array = []
	for li in LINES.size():
		if _tumbling_filter(fresh, li):
			continue
		var syms: Array = []
		for cell in LINES[li]:
			syms.append(grid[cell.x][cell.y])
		var target: StringName = &"grandma"
		for s in syms:
			if s != &"grandma":
				target = s
				break
		var matches := 0
		for s in syms:
			if s == target or s == &"grandma":
				matches += 1
		var lemons := syms.count(&"lemon")
		var junk_ok := not TLSymbols.is_junk(target) or (junk_pays and (junk_wild or syms.count(target) == 3))
		if matches == 3 and TLSymbols.pay3(target) > 0 and junk_ok:
			var coins := TLSymbols.pay3(target)
			for cell in LINES[li]:
				if _double.has(cell):
					coins *= 2
					break
			out.append({"line": li, "symbol": target, "coins": coins, "kind": "jackpot" if target == &"lemon" else "win"})
		elif syms.has(&"cherry") and syms.count(&"cherry") + syms.count(&"grandma") == 2:
			# 2 cherries anywhere on the line (Grandma counts as one) pay x1, whatever the third symbol is.
			out.append({"line": li, "symbol": &"cherry", "coins": 1, "kind": "win", "pair": true})
		elif lemons == 2:
			out.append({"line": li, "symbol": &"lemon", "coins": 0, "kind": "lemon2"})
	return out


# --- Grandma's purse ---

## Hold and spin: the coins stick, the rest respins; a new coin resets the respins.
func _purse(start: Array, b: int) -> Dictionary:
	var held := {}
	var first: Array = []
	for cell in start:
		var v := _coin_value()
		held[cell] = v
		first.append([cell, v])
	var rounds: Array = []  # each: [[cell, value], ...] (empty = nothing landed)
	var left := PURSE_RESPINS
	while left > 0 and held.size() < 9:
		left -= 1
		var landed: Array = []
		for c in 3:
			for r in 3:
				var cell := Vector2i(c, r)
				if not held.has(cell) and ev_rng.randf() < PURSE_HIT_GAME.get(game, PURSE_HIT):
					var v := _coin_value()
					held[cell] = v
					landed.append([cell, v])
		rounds.append(landed)
		if not landed.is_empty():
			left = PURSE_RESPINS
	var sum := 0
	for cell in held:
		sum += held[cell]
	var grand := held.size() == 9
	return {"start": first, "rounds": rounds, "coins": sum, "grand": grand,
		"total": (sum + (PURSE_GRAND if grand else 0)) * b}


func _coin_value() -> int:
	return PURSE_VALUES[ev_rng.randi_range(0, PURSE_VALUES.size() - 1)]


# --- the pot ---

## A new hidden break point for the pig (counted in paid spins since it last broke).
func _pick_pig() -> void:
	pig_break_at = ev_rng.randi_range(maxi(PIG_MIN, pig_spins + 1), PIG_MAX)


## Paid spins left before the pig MUST break (it may break sooner).
func pig_left() -> int:
	return maxi(0, PIG_MAX - pig_spins)


## A new hidden drop point, somewhere between now and the cap.
func _pick_drop() -> void:
	pot_drop_at = ev_rng.randf_range(minf(pot + 1.0, pot_cap()), pot_cap())


# --- tumbles ---

## In a tumble, a line counts only if one of its cells is NEW: dropped in from the reel, or changed by
## a reaction. (Symbols that only fell don't count: two sticky Grandmas sliding down a line would
## otherwise pay it again every tumble, with junk on the reels that was a 500% leak.)
## An empty `fresh` at step 0 means every line counts; in a tumble `fresh` is never empty.
func _tumbling_filter(fresh: Dictionary, li: int) -> bool:
	if fresh.is_empty():
		return false
	for cell in LINES[li]:
		if fresh.has(cell):
			return false
	return true


## How many winning cells would pop (not counting what the reactions destroyed).
func _won_cells(lines: Array) -> int:
	return _holes([], lines).size()


## Cells that pop in a tumble: the winning symbols on paid lines (not Grandma). (What the reactions
## destroyed has already refilled: _fill_holes.)
func _holes(before: Array, lines: Array) -> Array:
	var out := {}
	for l in lines:
		if l["kind"] == "lemon2" or l["coins"] <= 0 or (not junk_pops and TLSymbols.is_junk(l["symbol"])):
			continue
		for cell in LINES[l["line"]]:
			if grid[cell.x][cell.y] == l["symbol"] and l["symbol"] != &"grandma":
				out[cell] = true
	return out.keys()


## FILLED REELS: the machine hates a hole. Whatever the reactions left empty gets stuffed with junk
## of this game, in place (rolled on the events dice, so the reels never shift). Junk never reacts.
## (Refilling from the reel instead paid ~23 points more: every hole was a fresh chance at a line.)
func _fill_holes(ev: Array, before: Array) -> void:
	if not REFILL_HOLES:
		return
	var holes: Array = []  # what the reactions emptied (a blank that LANDED, on a rigged test strip, stays)
	for c in 3:
		for r in 3:
			if grid[c][r] == &"blank" and before[c][r] != &"blank":
				holes.append(Vector2i(c, r))
	if holes.is_empty():
		return
	var junk: Array = FILLER.get("classic" if game == "vip" else game, FILLER["classic"])
	for h in holes:
		grid[h.x][h.y] = &"blank"
	for h in holes:
		# never the kind that would finish a junk line (stuffing isn't winning); random among the rest
		var ok: Array = junk.filter(func(j: StringName) -> bool: return not _completes_line(h, j))
		var pool: Array = ok if not ok.is_empty() else junk
		grid[h.x][h.y] = pool[ev_rng.randi_range(0, pool.size() - 1)]
	_event(ev, "refill", holes, 0)


## Would `id` at `cell` make 3 of it on a line?
func _completes_line(cell: Vector2i, id: StringName) -> bool:
	for line in LINES:
		if not line.has(cell):
			continue
		var same := 0
		for c in line:
			if c != cell and grid[c.x][c.y] == id:
				same += 1
		if same == 2:
			return true
	return false


## Pop the holes, let each column drop, refill from the reel above. Grandma's teeth fall with her.
func _tumble(holes: Array) -> void:
	var gone := {}
	for h in holes:
		gone[h] = true
	var new_double := {}
	_dropped_in = {}
	for c in 3:
		var keep: Array = []  # [symbol, src, old row], top to bottom
		for r in 3:
			if not gone.has(Vector2i(c, r)):
				keep.append([grid[c][r], src[c][r], r])
		var s: Array = strips[c]
		var col: Array = []
		var col_src: Array = []
		var refill := 3 - keep.size()
		var idx: Array = []
		for k in refill:
			_top[c] = (_top[c] - 1 + s.size()) % s.size()
			idx.push_front(_top[c])
		for i in idx:
			_dropped_in[Vector2i(c, col.size())] = true
			col.append(s[i])
			col_src.append(Vector2i(c, i))
		for k in keep.size():
			col.append(keep[k][0])
			col_src.append(keep[k][1])
			if _double.has(Vector2i(c, keep[k][2])):
				new_double[Vector2i(c, refill + k)] = true
		grid[c] = col
		src[c] = col_src
	_double = new_double


# --- helpers ---

func _event(ev: Array, kind: String, cells: Array, coin: int, extra: Variant = null) -> void:
	ev.append({"kind": kind, "cells": cells, "coins": coin, "extra": extra, "grid": _snap()})


## Changes a cell for this spin (the reels themselves never change).
func _perm(cell: Vector2i, id: StringName) -> void:
	grid[cell.x][cell.y] = id


func _flush_forever(cell: Vector2i) -> void:
	grid[cell.x][cell.y] = &"blank"


func _snap() -> Array:
	var out: Array = []
	for col in grid:
		out.append((col as Array).duplicate())
	return out


## Cells holding `id`, in reading order (row by row, left to right).
func _cells_of(id: StringName) -> Array:
	var out: Array = []
	for r in 3:
		for c in 3:
			if grid[c][r] == id:
				out.append(Vector2i(c, r))
	return out


func _neighbours(cell: Vector2i) -> Array:
	var out: Array = []
	for d in DIRS:
		var n := cell + d
		if _inside(n):
			out.append(n)
	return out


func _neighbours_of(cell: Vector2i, id: StringName) -> Array:
	var out: Array = []
	for n in _neighbours(cell):
		if grid[n.x][n.y] == id:
			out.append(n)
	return out


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < 3 and c.y >= 0 and c.y < 3


## How many losses in a row fill the free spin meter right now (fewer while beginner's luck lasts).
func pity_full() -> int:
	return BEGINNER_PITY if beginner() else PITY_FULL


func beginner() -> bool:
	return total_spins < BEGINNER_SPINS
