extends RefCounted
## Everything that makes one night different from the next: rings, omens, depths, events, prices, how strong things are.

## The six rings you can play as. shape: rules/fight.gd. `by`: what opens it.
const RINGS := [
	{"key": "circle", "name": "THE CIRCLE", "shape": 0, "ring": [1, 9, 1, 9, 17], "hand": [1, 25], "hp": 70,
		"text": "One flame, going round. The way it's always been done.", "by": ""},
	{"key": "twins", "name": "THE TWINS", "shape": 1, "ring": [1, 9, 17, 1, 9, 25], "hand": [1, 9], "hp": 70,
		"text": "Two flames, so two runes go off every step. All of them weaker.", "by": "Survive level 1"},
	{"key": "pendulum", "name": "THE PENDULUM", "shape": 2, "ring": [1, 9, 17, 9, 1], "hand": [1, 25], "hp": 70,
		"text": "A line, not a ring. The flame swings back and forth.", "by": "Survive level 2"},
	{"key": "eight", "name": "THE EIGHT", "shape": 3, "ring": [25, 1, 9, 1, 9, 17], "hand": [1, 9], "hp": 70,
		"text": "Two loops. The slot where they cross goes off twice, and has four neighbours.", "by": "Survive a night"},
	{"key": "wound", "name": "THE OPEN WOUND", "shape": 4, "ring": [1, 9, 1, 9, 17], "hand": [41, 25], "hp": 58,
		"text": "You may swap the locked rune for 3 blood. But your jar holds less.", "by": "Survive with two rings"},
	{"key": "closed", "name": "THE CLOSED HAND", "shape": 5, "ring": [1, 9, 25, 1, 9, 17, 33], "hand": [], "hp": 80,
		"text": "No hand. Two runes in your ring trade places instead.", "by": "Survive at difficulty 3"},
]

## One twist per night. mods are read by rules/fight.gd, the rest by rules/run.gd.
const OMENS := {
	"quiet": {"name": "A QUIET NIGHT", "text": "Nothing is different. That's suspicious.", "mods": {}},
	"blood": {"name": "BLOOD MOON", "text": "Creatures hit much harder. So do you.", "mods": {"hit": 145, "mine": 133}},
	"calm": {"name": "DEAD CALM", "text": "Your shield and burn never fade. But creatures hit harder.", "mods": {"still": true, "hit": 148}},
	"plague": {"name": "PLAGUE", "text": "Every creature can curse you. But a curse costs only 3 blood.", "mods": {"plague": true, "curse": 3, "hit": 88}},
	"ninth": {"name": "HOLY NIGHT", "text": "Rites are twice as strong. Runes are a quarter weaker.", "mods": {"rite": 200, "mine": 75}},
	"backwards": {"name": "BACKWARDS NIGHT", "text": "The flame starts the other way. Turn shows up a lot.", "mods": {"backwards": true}, "gift": 29},
	"beggar": {"name": "BEGGAR'S NIGHT", "text": "Only 1 rune after a fight, not 2. But it's carved.", "mods": {"hit": 112}, "takes": 1, "carved": true},
	"crowded": {"name": "NIGHT OF KINGS", "text": "All creatures are crowned. Each gives you a charm.", "mods": {}, "crowned": true, "strength": 1.03},
	"candle": {"name": "SHORT CANDLE", "text": "Creatures get angry twice as fast, but have less health.", "mods": {"anger": 5}, "strength": 0.75},
	"strangers": {"name": "A GIFT", "text": "After a fight, one rune to choose from is carved.", "mods": {"hit": 108}, "one_carved": true},
}

## After a win, the next depth opens. Each adds one line to all the ones before it.
const DEPTHS := [
	{"name": "LET ME HOLD YOUR HAND", "text": "The normal game. It still won't hold your hand."},
	{"name": "THIS WILL HURT", "text": "Creatures have 10% more health."},
	{"name": "I DESERVE THIS", "text": "Sleeping heals 5 less."},
	{"name": "NO GOD IS LISTENING", "text": "Creatures hit 10% harder."},
	{"name": "HEAVY CROWNS", "text": "One more crowned creature on every level."},
	{"name": "BAD BLOOD", "text": "Your jar holds 8 less blood."},
	{"name": "PICKED CLEAN", "text": "After a fight you choose from one rune less."},
	{"name": "SHORT TEMPER", "text": "Creatures get angry every 9 steps, not 10."},
	{"name": "KNEEL", "text": "Bosses have 15% more health."},
	{"name": "WORSE CURSES", "text": "Curses cost 8 blood, not 6."},
	{"name": "HEAVIER HANDS", "text": "Creatures hit another 5% harder."},
	{"name": "STINGY BOSSES", "text": "Dead bosses give you only half the blood."},
	{"name": "ALL KINGS", "text": "On the last level every creature is crowned."},
]

## How strong the creatures of each circle are: [health x, hits %]. Set by the bots (tests/balance.py).
static var STRENGTH := {1: [1.0, 84], 2: [1.0, 80], 3: [1.0, 80]}

const REST_HEAL := 20
const BOSS_HEAL := 25
const PRICE := {"rune": 6, "carved": 11, "charm": 14, "remove": 3, "carve": 10}

## Events. An option: [what you see, what happens (shown), effects]. Effects are done by rules/run.gd in order.
const EVENTS := {
	"phone": {"name": "THE PHONE IS RINGING", "text": "You never owned a phone like this. It's for you. They know your middle name.", "options": [
		["ANSWER IT", "Lose 12 blood. Choose a charm.", [["hp", -12], ["charm"]]],
		["LET IT RING", "You get used to it. Your jar holds 4 more blood.", [["max", 4]]]]},
	"second": {"name": "A SECOND RING", "text": "Somebody drew one here before you. It's better than yours, and it's still burning.", "options": [
		["COPY IT", "Choose a rune of yours. You get another one just like it.", [["pick", "copy"]]],
		["FINISH IT", "Fight what's in it, crowned. Twice as many runes, and a charm.", [["fight", 1]]],
		["WARM YOUR HANDS", "Heal 8.", [["hp", 8]]]]},
	"mouth": {"name": "THE MOUTH IN THE WALL", "text": "It's hungry. It can smell what you're carrying.", "options": [
		["FEED IT A RUNE", "Lose one of your runes. Carve another.", [["pick", "remove"], ["pick", "carve"]]],
		["FEED IT A FINGER", "Lose 9 blood. Carve a rune.", [["hp", -9], ["pick", "carve"]]],
		["WALK PAST", "Nothing happens. It remembers you.", []]]},
	"ritual": {"name": "SOMEONE ELSE'S RITUAL", "text": "Five of them, kneeling. They haven't noticed you. They haven't noticed anything for years.", "options": [
		["TAKE THEIR RUNES", "Lose 8 blood. Get 3 random runes.", [["hp", -8], ["runes", 3]]],
		["KNEEL WITH THEM", "Heal 14.", [["hp", 14]]]]},
	"chalk": {"name": "CHALK MADE OF TEETH", "text": "A full box. Every tooth is labelled. One label is blank.", "options": [
		["USE IT", "Carve 2 of your runes. Your jar holds 6 less blood.", [["max", -6], ["pick", "carve"], ["pick", "carve"]]],
		["COUNT YOURS", "They're all there. Heal 5.", [["hp", 5]]]]},
	"demon": {"name": "THE POLITE DEMON", "text": "\"Good evening. I have an offer, and you have so many ribs.\"", "options": [
		["SHAKE HIS HAND", "Choose a charm that has a price.", [["bargain"]]],
		["SELL A RIB", "Choose a charm. Your jar holds 8 less blood.", [["max", -8], ["charm"]]],
		["\"NO, THANK YOU\"", "He respects that. Heal 6.", [["hp", 6]]]]},
	"scream": {"name": "A RUNE THAT SCREAMS", "text": "It's carved, it's strong, and it will not shut up.", "options": [
		["KEEP IT", "Lose 6 blood. Get a random carved Flesh rune.", [["hp", -6], ["rune", "blood", true]]],
		["BURY IT", "You bury one of your own runes with it.", [["pick", "remove"]]]]},
	"grave": {"name": "YOUR OWN GRAVE", "text": "The date is tonight. The stone is nicely done, actually.", "options": [
		["LIE DOWN", "Heal completely. But your jar holds 10 less blood.", [["max", -10], ["hp", 99]]],
		["DIG", "Lose 7 blood. Get a random carved rune.", [["hp", -7], ["rune", "any", true]]],
		["CORRECT THE DATE", "Your jar holds 5 more blood.", [["max", 5]]]]},
	"dog": {"name": "THE DOG KNOWS", "text": "A good dog. It stares at the corner behind you and will not stop.", "options": [
		["LOOK BEHIND YOU", "Fight it. Twice as many runes, and a charm.", [["fight", -1]]],
		["PET THE DOG", "Heal 10. Good dog.", [["hp", 10]]],
		["GIVE IT A BONE", "One of your runes turns into a random carved one.", [["pick", "trade"]]]]},
	"wrong": {"name": "WRONG HOUSE", "text": "Wallpaper. A clock. A family at dinner, not moving. This isn't your cellar.", "options": [
		["SIT DOWN AND EAT", "Heal 18. A random rune in your ring turns into another one.", [["hp", 18], ["shift"]]],
		["TAKE THE CLOCK", "Get Long Candle: creatures get angry later, but your jar holds 12 less.", [["give", "candle"]]],
		["LEAVE QUIETLY", "Take 1 of 3 runes.", [["choose"]]]]},
	"minute": {"name": "THE LONG MINUTE", "text": "The flame has stopped moving. So has everything else. You can still blink.", "options": [
		["WAIT", "Lose 10 blood. Carve 2 of your runes.", [["hp", -10], ["pick", "carve"], ["pick", "carve"]]],
		["BLOW IT OUT", "Copy one of your runes. Lose another.", [["pick", "copy"], ["pick", "remove"]]]]},
	"trade": {"name": "TRADE PLACES", "text": "Your reflection has better runes than you. It wants to make a deal.", "options": [
		["SWAP TWO RUNES", "Two of your runes turn into random carved ones.", [["pick", "trade"], ["pick", "trade"]]],
		["SWAP BLOOD", "Lose 14 blood. Choose a charm.", [["hp", -14], ["charm"]]],
		["BREAK THE MIRROR", "Nothing happens. For seven years.", []]]},
	"under": {"name": "THE ROOM UNDER THE ROOM", "text": "It isn't on any map. A desk, a lamp, a notebook about tonight. Your name is in it, crossed out, and written again.", "options": [
		["READ THE LAST PAGE", "Choose a charm.", [["charm"]]],
		["TAKE THE PEN", "Carve 2 of your runes.", [["pick", "carve"], ["pick", "carve"]]],
		["TURN OFF THE LAMP", "Heal 20.", [["hp", 20]]]]},
}
