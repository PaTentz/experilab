extends RefCounted
## Charms: rule changes you keep for the night. key: [name, text]

const T := {
	"quiet": ["Held Breath", "A lap without a swap gives 8 shield."],
	"first": ["Loud Start", "The first rune of every lap goes off twice."],
	"stubborn": ["Stubborn Chalk", "One spoiled slot no longer breaks your rite."],
	"novelty": ["First Time", "Each rite heals 3 the first time you do it in a fight."],
	"sixth": ["Sixth Finger", "Your hand holds one more rune."],
	"bounce": ["Bad Mirror", "The first curse of each fight misses you and does 12 damage to the creature."],
	"slaughter": ["Butcher's Grin", "If you do 15 or more damage in the last step of a fight, heal 4."],
	"clean": ["Clean Hands", "A lap without losing blood heals 2."],
	"lockpick": ["Bent Nail", "Once per fight you may swap the locked rune."],
	"hoard0": ["Knife Drawer", "With 4 or more Blades in your ring, every Blade hits 3 harder."],
	"hoard1": ["Iron Door", "With 4 or more Wards in your ring, your shield never loses more than 5 per step."],
	"hoard2": ["Dry Wood", "With 3 or more Fires in your ring, burn only fades every second step."],
	"hoard3": ["Empty Church", "With 3 or more Echoes in your ring, every Echo also does 5 damage."],
	"hoard4": ["Wet Soil", "With 3 or more Growths in your ring, every rite gives all runes +1 power."],
	"hoard5": ["Thick Skin", "With 3 or more Flesh runes in your ring, they cost no blood and each heals 1."],
	"lone0": ["Lonely Blade", "If your ring has exactly one Blade, it does double."],
	"lone1": ["Lonely Ward", "If your ring has exactly one Ward, it does double."],
	"lone2": ["Lonely Fire", "If your ring has exactly one Fire, it does double."],
	"lone3": ["Lonely Echo", "If your ring has exactly one Echo, it also does 10 damage."],
	"lone4": ["Lonely Growth", "If your ring has exactly one Growth, it does double."],
	"lone5": ["Lonely Flesh", "If your ring has exactly one Flesh rune, it does double."],
	"opposites": ["Crossed Eyes", "The rune opposite counts as a neighbour too."],
	"ashen": ["Grey Lungs", "Runes beside ash get +4 power."],
	"secondwind": ["Unpaid Debt", "Once per night, when you should die, you keep 1 blood."],
	"choice": ["Deep Pockets", "After each fight you choose from one more rune."],
	"bigheart": ["Swollen Heart", "Your jar holds 20 more blood. But sleeping no longer heals you."],
	"scab": ["Old Scab", "Curses cost only 2 blood. But they stay in your ring after they go off."],
	"twohands": ["Extra Hands", "Two swaps per step. But the second one costs 1 blood."],
	"candle": ["Long Candle", "Creatures get angry every 15 steps, not 10. But your jar holds 12 less."],
	"plates": ["Borrowed Ribs", "You start every fight with 14 shield. But creatures get angry every 8 steps."],
}

## The bargains: a gift with a price. Never more than one on offer at a time.
const BARGAINS := ["bigheart", "scab", "twohands", "candle", "plates"]
