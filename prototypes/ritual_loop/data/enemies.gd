extends RefCounted
## Every creature, one entry each. `deck` is shuffled and dealt (`order`: dealt in this order); the next 3 are shown.
## A move: [kind, value, times]. The other keys are its one special trick (rules/fight.gd knows them all).

const HIT := 0       ## value damage
const MULTI := 1     ## value damage, times times
const GUARD := 2     ## blocks value until its next move
const RUST := 3      ## a slot misfires once
const NAIL := 4      ## a slot can't be swapped for a lap
const CURSE := 5     ## a curse takes a slot
const STEAL := 6     ## takes a rune from your hand
const LEECH := 7     ## value damage; it heals what got through and bites harder next time
const REST := 8
const EGG := 9       ## hatches into a curse unless crushed
const TURN := 10     ## the flame turns round
const SHUFFLE := 11  ## two slots trade places
const EAT := 12      ## a slot is gone for a lap
const COPY := 13     ## hits you for what you just did to it
const SPOIL := 14    ## value damage, unless you do 10 or more to it that step
const MUTE := 15     ## your most common family is silent for 2 steps
const BOTH := 16     ## value damage AND rust

const T := {
	# circle 1
	"wrongnumber": {"name": "THE TELEPHONE", "hp": 67, "deck": [[HIT, 3], [HIT, 3], [HIT, 6], [GUARD, 5]],
		"text": "It won't stop ringing. It only knows how to hit."},
	"rustcherub": {"name": "RUST BABY", "hp": 77, "deck": [[RUST, 0], [HIT, 3], [HIT, 6], [RUST, 0], [HIT, 4]],
		"text": "Rusts your slots. Whatever stands there does nothing, once."},
	"gnatchoir": {"name": "SCREAMING FLIES", "hp": 67, "deck": [[MULTI, 1, 3], [MULTI, 1, 4], [MULTI, 1, 5], [CURSE, 0]],
		"text": "Many small bites, and a curse. They never shut up."},
	"toll": {"name": "THE BELL", "hp": 81, "deck": [[HIT, 2], [GUARD, 4], [REST, 0], [HIT, 3]], "toll": 16,
		"text": "Every fifth step it rings. One enormous hit."},
	"tick": {"name": "THE TICK", "hp": 61, "deck": [[LEECH, 3], [LEECH, 3], [HIT, 4], [GUARD, 4]],
		"text": "Drinks your blood, heals with it, and bites harder every time. Be quick."},
	"collector": {"name": "THE COLLECTOR", "hp": 81, "deck": [[STEAL, 0], [HIT, 4], [HIT, 6], [HIT, 4], [GUARD, 6]], "drops": 12,
		"text": "Steals from your hand. Do 12 damage in one step and it drops everything."},
	"midwife": {"name": "EGG MOTHER", "hp": 131, "boss": true, "deck": [[EGG, 0], [HIT, 3], [HIT, 5], [EGG, 0], [HIT, 3], [GUARD, 8]],
		"text": "Lays eggs in your ring. Put a rune on them before they hatch."},
	"clockwork": {"name": "CLOCKWORK ANGEL", "hp": 158, "boss": true, "deck": [[HIT, 4], [HIT, 3], [NAIL, 0], [HIT, 5], [RUST, 0]], "noon": true,
		"text": "Hits twice as hard when the flame is at the top."},
	# circle 2
	"nailer": {"name": "THE NAILER", "hp": 115, "deck": [[NAIL, 0], [HIT, 5], [HIT, 8], [NAIL, 0], [HIT, 5], [GUARD, 8]],
		"text": "Nails your slots shut. What's in there stays in there."},
	"saint": {"name": "BACKWARDS SAINT", "hp": 112, "deck": [[TURN, 0], [HIT, 5], [HIT, 7], [RUST, 0], [HIT, 4]],
		"text": "Turns the flame round when you least need it."},
	"parasite": {"name": "THE PARASITE", "hp": 101, "deck": [[CURSE, 0], [HIT, 4], [HIT, 5], [CURSE, 0], [LEECH, 3]],
		"text": "Fills your ring with curses, and drinks."},
	"glassgod": {"name": "GLASS GOD", "hp": 94, "deck": [[HIT, 4], [GUARD, 8], [HIT, 8], [HIT, 4]], "armour": 8,
		"text": "Hits weaker than 8 only do 1 damage. Hit it hard."},
	"copycat": {"name": "COPYCAT", "hp": 115, "deck": [[COPY, 14], [HIT, 4], [HIT, 6], [RUST, 0], [COPY, 14]],
		"text": "Copies you: you take the same damage you just did to it."},
	"bookkeeper": {"name": "THE BOOKKEEPER", "hp": 115, "deck": [[HIT, 4], [HIT, 7], [GUARD, 7], [STEAL, 0], [HIT, 4]], "fine": 3,
		"text": "The same rune twice in one lap? That'll be 3 blood."},
	"choirmaster": {"name": "THE CHOIRMASTER", "hp": 216, "boss": true, "deck": [[BOTH, 4], [HIT, 5], [CURSE, 0], [BOTH, 4], [MULTI, 2, 3], [GUARD, 10]],
		"text": "Does two things at once: it hits you and rusts a slot."},
	"ouroboros": {"name": "THE TAIL EATER", "hp": 225, "boss": true, "deck": [[HIT, 4], [HIT, 8], [LEECH, 3], [HIT, 4], [GUARD, 9]], "foe": true,
		"text": "Its own flame runs against yours. Every third step it rusts the slot it's on."},
	# circle 3
	"hooks": {"name": "THE HANGING FACE", "hp": 165, "deck": [[SHUFFLE, 0], [HIT, 6], [HIT, 10], [SHUFFLE, 0], [NAIL, 0], [HIT, 6]],
		"text": "Its hooks make the runes in your ring trade places."},
	"moon": {"name": "HUNGRY MOON", "hp": 158, "deck": [[EAT, 0], [HIT, 5], [HIT, 10], [EAT, 0], [HIT, 5], [GUARD, 10]],
		"text": "Bites a slot out of your ring. It grows back after a lap."},
	"judge": {"name": "BLIND JUDGE", "hp": 164, "deck": [[HIT, 5], [HIT, 10], [CURSE, 0], [HIT, 5], [GUARD, 12]], "hides": true,
		"text": "Shows you only its next 2 moves, not 3."},
	"thrones": {"name": "TWIN WHEELS", "hp": 92, "deck": [[HIT, 5], [MULTI, 2, 3], [HIT, 9], [RUST, 0], [GUARD, 9]], "two": true,
		"text": "Two of them. The right half of your ring hits the right one."},
	"falseyou": {"name": "THE IMPOSTOR", "hp": 163, "deck": [[HIT, 7], [GUARD, 10], [HIT, 8], [SPOIL, 15]], "order": true,
		"text": "It has a ring too, and rites. Do 10 damage in one step to spoil one."},
	"quiet": {"name": "THE SILENCE", "hp": 157, "deck": [[MUTE, 0], [HIT, 5], [HIT, 9], [HIT, 5], [CURSE, 0]],
		"text": "Silences the family you have most of, for 2 steps."},
	"thing": {"name": "THE THING BELOW", "hp": 368, "boss": true, "deck": [[HIT, 6], [RUST, 0], [HIT, 10], [HIT, 5], [NAIL, 0]],
		"phases": [[[HIT, 6], [CURSE, 0], [MULTI, 2, 4], [SHUFFLE, 0], [HIT, 10]], [[HIT, 7], [EAT, 0], [HIT, 12], [MUTE, 0], [BOTH, 6], [CURSE, 0]]],
		"text": "It was under you the whole time. It changes twice, and gets worse."},
	"summoner": {"name": "THE LAST SUMMONER", "hp": 360, "boss": true, "deck": [[HIT, 7], [GUARD, 12], [HIT, 7], [GUARD, 12], [RUST, 0], [SPOIL, 15]], "order": true, "mirror": true,
		"text": "It fights with a ring, like you. If you've died before, it's the one you died with."},
}

const CIRCLE := {
	1: ["rustcherub", "gnatchoir", "toll", "tick", "collector"],
	2: ["nailer", "saint", "parasite", "glassgod", "copycat", "bookkeeper"],
	3: ["hooks", "moon", "judge", "thrones", "falseyou", "quiet"],
}
const FIRST := "wrongnumber"
## A new player's very first fight (first night, THE CIRCLE): the telephone in a fixed order. Two small moves, then a big hit of 9
## right when the flame reaches a Strike: put the Shield from your hand there and it blocks all of it. Weaker, so it doesn't drag.
const LESSON := [[HIT, 2], [GUARD, 3], [HIT, 9], [HIT, 3], [HIT, 4], [HIT, 3], [GUARD, 5], [HIT, 6]]
const LESSON_HP := 30
const BOSSES := {1: ["midwife", "clockwork"], 2: ["choirmaster", "ouroboros"], 3: ["thing", "summoner"]}

## A crowned creature gets 30% more health and one of these shuffled into its deck.
const CROWNS := [[RUST, 0], [NAIL, 0], [CURSE, 0], [STEAL, 0], [TURN, 0], [SHUFFLE, 0]]
const CROWN_TRICKS := ["it also rusts", "it also nails", "it also curses", "it also steals", "it also turns the flame", "it also moves your runes"]


## The last summoner fires the ring you lost with, rune by rune, as moves of its own. Its rite closes every lap.
static func mirror_deck(ring: Array) -> Array:
	var R = load("res://prototypes/ritual_loop/data/runes.gd")
	var out := []
	for r: int in ring:
		match R.fam(r):
			0: out.append([HIT, 8])
			1: out.append([GUARD, 13])
			2: out.append([MULTI, 2, 3])
			3: out.append([RUST, 0])
			4: out.append([HIT, 7])
			5: out.append([LEECH, 5])
			_: out.append([CURSE, 0])
	out.append([SPOIL, 15])
	return out
