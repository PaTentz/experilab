class_name TLSymbols
extends RefCounted
## Every symbol: its icon (placeholder emoji), what three on a line pay, and what it does.
## Reactions themselves live in TLMachine (fixed order, see there).

const DATA := {
	&"blank": {"icon": "", "name": "Nothing", "pay3": 0, "desc": "A hole. It never lasts: junk drops in."},
	&"cherry": {"icon": "🍒", "name": "Cherry", "pay3": 5, "fruit": true, "desc": "3 on a line pay x{p}, 2 pay x1. The reliable, boring one. Pigeons love it TOO much."},
	&"bell": {"icon": "🔔", "name": "Bell", "pay3": 10, "desc": "3 on a line pay x{p}. It's a bell. It does nothing. Respect it."},
	&"seven": {"icon": "7️⃣", "name": "Lucky 7", "pay3": 25, "desc": "3 on a line pay x{p}. Lucky for someone, probably."},
	&"lemon": {"icon": "🍋", "name": "Lemon", "pay3": 50, "fruit": true, "desc": "3 on a line pay x{p}: the jackpot. 2 pay nothing, LOUDLY. Sour, smug, worth it."},
	&"bean": {"icon": "🫘", "name": "Bean", "pay3": 4, "desc": "Two Beans touching FART: everything else in that row is blown away (pays x1). Open a window."},
	&"toilet": {"icon": "🚽", "name": "Toilet", "pay3": 6, "desc": "Flushes everything touching it off the grid. Great for poop. Terrible for your lemons."},
	&"cat": {"icon": "🐱", "name": "Cat", "pay3": 8, "desc": "Eats any Fish touching it: the Fish becomes Bones (which pay MORE). Shows no remorse."},
	&"fish": {"icon": "🐟", "name": "Fish", "pay3": 7, "desc": "3 on a line pay x{p}. Cats eat it. Smells like a fish, because it is one."},
	&"bones": {"icon": "🦴", "name": "Bones", "pay3": 16, "desc": "What a cat leaves of a Fish. 3 on a line pay x{p}. Recycling!"},
	&"pigeon": {"icon": "🐦", "name": "Pigeon", "pay3": 6, "desc": "Eats one fruit touching it and leaves Poop in its place. Cherry to Poop: fine. Lemon to Poop: tragedy."},
	&"poop": {"icon": "💩", "name": "Poop", "pay3": 4, "desc": "2+ Poops visible: each one turns something touching it into Poop. 3 on a line: GOLDEN POOP, x{p}. Toilets flush it."},
	&"dynamite": {"icon": "🧨", "name": "Dynamite", "pay3": 0, "desc": "Blows up itself and everything touching it. A Baby touching it defuses it. Safety third."},
	&"baby": {"icon": "👶", "name": "Baby", "pay3": 12, "desc": "Defuses Dynamite it touches (by crying). 3 on a line pay x{p}: daycare. Earplugs not included."},
	&"grandma": {"icon": "👵", "name": "Grandma", "pay3": 30, "desc": "Wild: counts as anything on a line. Survives every explosion, fart and flush. Now and then she stands up and fills her reel. 3 Grandmas pay x{p}."},
	&"mirror": {"icon": "🪞", "name": "Mirror", "pay3": 20, "desc": "Becomes a copy of whatever is on its left (or its right). Identity crisis."},
	&"cake": {"icon": "🎂", "name": "Birthday Cake", "pay3": 28, "fruit": true, "desc": "3 on a line pay x{p}. Counts as fruit, legally. Pigeons agree."},
	&"candle": {"icon": "🕯️", "name": "Candle", "pay3": 8, "desc": "Sets fire to everything touching it. If Grandma touches it, she blows it out and makes a wish: x3."},
	&"gift": {"icon": "🎁", "name": "Present", "pay3": 0, "desc": "Mystery! Every present on screen unwraps into the SAME random symbol. Could be a lemon. Could be poop."},
	&"tooth": {"icon": "🦷", "name": "Grandma's Teeth", "pay3": 12, "desc": "Touching Grandma: she puts them in and smiles. Any line through her pays DOUBLE."},
	&"rat": {"icon": "🐀", "name": "Rat", "pay3": 6, "desc": "Two rats touching breed a third onto junk next to them. A rat touching the Ring steals it."},
	&"croc": {"icon": "🐊", "name": "Sewer Croc", "pay3": 20, "desc": "Eats every Rat touching it (x2 each). The rats become bones. Nobody flushed this one."},
	&"ring": {"icon": "💍", "name": "Lost Ring", "pay3": 60, "desc": "Somebody flushed their wedding ring. 3 on a line pay x{p}. Rats steal it."},
	&"tp": {"icon": "🧻", "name": "Toilet Paper", "pay3": 5, "desc": "Clogs any Toilet touching it: that toilet flushes nothing. Too much paper. Classic."},
	&"coin": {"icon": "🪙", "name": "Grandma's Coin", "pay3": 0, "desc": "Exactly 3 anywhere: GRANDMA'S HANDBAG (pick pockets). 4 or more: GRANDMA'S PURSE. The coins stick, 3 respins, every new coin resets them. Fill the grid: GRAND."},
	&"sock": {"icon": "🧦", "name": "Odd Sock", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p} (your bet back). Where the other one went is the real jackpot."},
	&"banana": {"icon": "🍌", "name": "Banana", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. Not a fruit, says the machine, legally."},
	&"can": {"icon": "🥫", "name": "Tin Can", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. Beans, probably. Expired, definitely."},
	&"balloon": {"icon": "🎈", "name": "Balloon", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. Slowly losing the will to float."},
	&"candy": {"icon": "🍬", "name": "Hard Candy", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. From the bottom of Grandma's bag. Since 1987."},
	&"party": {"icon": "🎉", "name": "Party Popper", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. Already popped."},
	&"worm": {"icon": "🪱", "name": "Worm", "pay3": 1, "junk": true, "desc": "Junk. 3 on a line pay x{p}. Lives here. Pays rent."},
	&"clown": {"icon": "🤡", "name": "Clown", "pay3": 10, "desc": "Two or more Clowns: the whole grid turns a quarter turn before anything pays (columns become rows). Honk."},
}

## Things nothing can destroy, flush or fart away.
const IMMUNE := [&"grandma"]

static func icon(id: StringName) -> String:
	return DATA[id]["icon"]


static func title(id: StringName) -> String:
	return DATA[id]["name"]


## The description, with {p} filled in from the paytable (so the text never goes stale).
static func desc(id: StringName) -> String:
	return String(DATA[id]["desc"]).replace("{p}", str(pay3(id)))


static func pay3(id: StringName) -> int:
	return DATA[id]["pay3"]


## Junk fills the reels where an old machine had blanks: it pays a little and never reacts.
static func is_junk(id: StringName) -> bool:
	return DATA.get(id, {}).get("junk", false)


static func is_fruit(id: StringName) -> bool:
	return DATA[id].get("fruit", false)
