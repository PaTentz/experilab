extends RefCounted
## Every rune, one line each. Change a number here and the whole game follows.
## id: [key, family, name, a, b, carved a, carved b, text]
## A carved rune is id + CARVED. Text: {a} {b} are the numbers of the version you hold.

enum {BLADE, WARD, FIRE, ECHO, GROWTH, BLOOD}
const FAMILIES := ["BLADE", "WARD", "FIRE", "ECHO", "GROWTH", "FLESH"]
const CARVED := 64
const CURSE := 200
const ASH := 201
const EGG := 202

const T := {
	1: ["strike", BLADE, "Strike", 5, 0, 8, 0, "{a} damage."],
	2: ["twin", BLADE, "Twin Fang", 5, 5, 6, 7, "{a} damage, +{b} for each Blade beside it."],
	3: ["whetstone", BLADE, "Sharpen", 5, 1, 7, 2, "{a} damage. All your Blades hit {b} harder for this fight."],
	4: ["guillotine", BLADE, "Guillotine", 18, 0, 25, 0, "{a} damage, but you lose all your shield."],
	5: ["swarm", BLADE, "Knife Swarm", 5, 0, 6, 0, "{a} damage for every Blade in your ring."],
	6: ["backstab", BLADE, "Backstab", 7, 0, 10, 0, "{a} damage. Double if the rune opposite is a Blade."],
	7: ["butcher", BLADE, "Cleaver", 9, 0, 13, 0, "{a} damage. Goes straight through guard and armour."],
	8: ["lastcut", BLADE, "Old Grudge", 4, 3, 5, 2, "{a} damage, +1 for every {b} steps this fight has lasted."],
	9: ["ward", WARD, "Shield Stone", 6, 0, 9, 0, "{a} shield."],
	10: ["wall", WARD, "Wall", 6, 5, 8, 7, "{a} shield, +{b} for each Ward beside it."],
	11: ["bastion", WARD, "Fortress", 8, 0, 12, 0, "{a} shield. None of your shield fades this step."],
	12: ["spikes", WARD, "Spikes", 5, 0, 9, 0, "Damage equal to your shield (24 at most), +{a}."],
	13: ["thorns", WARD, "Thorns", 4, 8, 5, 14, "{a} shield. If the creature attacks this step, it takes {b}."],
	14: ["mirrorskin", WARD, "Mirror Skin", 5, 50, 7, 100, "{a} shield. The creature takes {b}% of what you block this step."],
	15: ["anvil", WARD, "Anvil", 5, 4, 7, 6, "{a} shield, +{b} for each Blade beside it."],
	16: ["laststand", WARD, "Last Stand", 5, 0, 8, 0, "{a} shield. Double when you have less than half your blood."],
	17: ["ember", FIRE, "Ember", 2, 0, 4, 0, "+{a} burn."],
	18: ["kindle", FIRE, "Fuel", 3, 0, 5, 0, "+{a} burn. If another Fire is beside it, the burn doubles first."],
	19: ["furnace", FIRE, "Furnace", 4, 0, 8, 0, "Damage equal to the burn, +{a}."],
	20: ["flashpoint", FIRE, "Explosion", 2, 4, 3, 6, "{b} damage, +{a} for each point of burn. Uses up all the burn."],
	21: ["slowcoal", FIRE, "Slow Coal", 2, 0, 4, 0, "+{a} burn. Burn doesn't fade for one lap."],
	22: ["wildfire", FIRE, "Wildfire", 2, 0, 3, 0, "+{a} burn for every Fire in your ring."],
	23: ["ashwalker", FIRE, "Ashwalker", 5, 5, 7, 8, "{a} damage, +{b} for every ash slot in your ring."],
	24: ["wick", FIRE, "Wick", 1, 5, 3, 7, "+{a} burn, and 1 more for each step it waited ({b} at most)."],
	25: ["echo", ECHO, "Double", 0, 0, 5, 0, "The next rune goes off twice."],
	26: ["mirror", ECHO, "Repeat", 2, 0, 7, 0, "{a} damage. Sets off the last rune again."],
	27: ["farvoice", ECHO, "Across", 3, 0, 8, 0, "{a} damage. Sets off the rune opposite."],
	28: ["chorus", ECHO, "Chorus", 0, 0, 5, 0, "Sets off both neighbours at half strength."],
	29: ["turn", ECHO, "Turn", 7, 0, 11, 0, "{a} damage. The flame turns round. Works once per lap."],
	30: ["skip", ECHO, "Skip", 9, 0, 14, 0, "{a} damage. The flame skips the next slot. Works once per lap."],
	31: ["again", ECHO, "Again", 6, 0, 10, 0, "{a} damage. The flame stays, so it goes off again. Once per lap."],
	32: ["hush", ECHO, "Hush", 5, 0, 8, 0, "{a} shield. Cancels the next attack on your ring."],
	33: ["seed", GROWTH, "Seed", 4, 4, 6, 6, "{a} damage, +{b} each time it goes off. Moving it resets this."],
	34: ["root", GROWTH, "Root", 2, 2, 4, 3, "{a} damage. Both neighbours get +{b} power for this fight."],
	35: ["harvest", GROWTH, "Harvest", 5, 1, 6, 2, "{a} damage, +{b} for each rune before it in this lap."],
	36: ["bloom", GROWTH, "Bloom", 3, 30, 5, 44, "{a} damage. Every third time it does {b} instead."],
	37: ["moss", GROWTH, "Moss", 4, 1, 5, 2, "{a} shield. Heals {b} for each Growth beside it."],
	38: ["vine", GROWTH, "Vine", 4, 0, 7, 0, "{a} damage. Then it turns into a copy of the rune before it."],
	39: ["heartwood", GROWTH, "Old Tree", 3, 1, 4, 2, "{a} damage. Runes you haven't swapped this fight get +{b} power."],
	40: ["thicket", GROWTH, "Hedge", 4, 3, 6, 5, "{a} shield. Swapping a rune beside it gives {b} shield."],
	41: ["drain", BLOOD, "Drain", 5, 2, 8, 3, "{a} damage. Heals you for {b}."],
	42: ["pact", BLOOD, "Pact", 15, 3, 22, 3, "{a} damage. Costs you {b} blood."],
	43: ["leech", BLOOD, "Leech", 4, 13, 6, 19, "{a} damage. Below half your blood: {b}, and heals 2."],
	44: ["hex", BLOOD, "Hex", 3, 0, 6, 0, "{a} damage. The creature's next hit is halved."],
	45: ["eater", BLOOD, "Eater", 24, 0, 34, 0, "{a} damage. The next rune turns to ash."],
	46: ["purge", BLOOD, "Cleanse", 5, 10, 8, 15, "{a} damage. Cleans its neighbours, +{b} for each curse or egg."],
	47: ["gravedigger", BLOOD, "Gravedigger", 4, 6, 6, 8, "{a} damage, +{b} for each curse that hit you and rune Eater ate."],
	48: ["hunger", BLOOD, "Hunger", 1, 9, 1, 14, "Costs {a} blood. The next rune gets +{b} power."],
}

## The first 30: what a new player can be offered. The rest unlock in packs of 6.
const FIRST := [1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 17, 18, 19, 22, 24, 25, 26, 27, 28, 33, 34, 35, 36, 37, 41, 42, 44, 45, 46]
const STARTERS := [1, 9, 17]


static func fam(r: int) -> int:
	return -1 if r >= CURSE else T[r & 63][1]


static func key(r: int) -> String:
	return {CURSE: "curse", ASH: "ash", EGG: "egg"}[r] if r >= CURSE else T[r & 63][0]


static func title(r: int) -> String:
	if r >= CURSE:
		return {CURSE: "Curse", ASH: "Ash", EGG: "Egg"}[r]
	return T[r & 63][2] + ("+" if r >= CARVED else "")


static func text(r: int) -> String:
	if r >= CURSE:
		return {CURSE: "Costs you blood when the flame gets here. Swap it out.", ASH: "A dead slot. Put any rune on it.", EGG: "Put any rune on it, before it hatches into a curse."}[r]
	var d: Array = T[r & 63]
	var k := 2 if r >= CARVED else 0
	var s: String = d[7].format({"a": d[3 + k], "b": d[4 + k]})
	if k and d[1] == ECHO and d[3] == 0:
		s += " And %d damage." % d[5]
	return s
