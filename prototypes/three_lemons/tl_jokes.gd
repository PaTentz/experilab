class_name TLJokes
extends RefCounted
## Every joke line in the game, in one place. Text only: the rules never read this.

const POPUPS := {
	"fart": ["PFFFRRRT", "BRAAAAP", "THHHBBBT", "*wet noises*", "WHO DID THAT", "THAT ONE HAD TEETH",
		"CHECK YOUR PANTS", "SMELLS LIKE PROFIT", "A CRIME AGAINST GOD", "BEAN-POWERED", "BRRRRT (WET)",
		"THE PAINT IS PEELING", "EVACUATE THE ROW", "ORGANIC REMOVAL", "SOMETHING DIED IN THERE"],
	"flush": ["FLUSHED", "WHOOOSH", "SEE YA", "DOWN THE PIPES", "GLUG GLUG", "TO THE SEWER WITH YOU",
		"SWIRLY!", "OFF TO THE OCEAN", "THE PLUMBER WEEPS", "BYE BYE"],
	"boom": ["KABOOM", "WELL THAT'S GONE", "BITS. JUST BITS.", "RIP", "LOOK MA, NO SYMBOLS",
		"TACTICAL REMOVAL", "EARS RINGING", "OOPS ALL CRATER", "MEDIC!", "SCATTERED LIKE CONFETTI"],
	"defused": ["WAAAAAH", "*baby screams*", "DEFUSED BY CRYING", "TOO LOUD TO EXPLODE",
		"THE FUSE GAVE UP", "BABY 1, BOMB 0", "*diaper detonates instead*"],
	"cat": ["NOM", "CRUNCH", "*purrs smugly*", "BONES. NOW.", "NO REGRETS", "UPGRADE?!",
		"*coughs up a hairball*", "THE CAT FEELS NOTHING", "SKELETONS ARE WORTH MORE", "VALUE ADDED"],
	"pigeon": ["*plop*", "THANKS PIGEON", "IT ATE IT AND THEN...", "DIRECT HIT", "RAT WITH WINGS",
		"FROM BOTH ENDS", "BIRD LAW", "SPLAT", "AIRSTRIKE"],
	"spread": ["IT'S SPREADING", "*squelch*", "THE POOP GROWS", "CONTAINMENT FAILED",
		"THE BROWN TIDE", "POOPOCALYPSE", "IT'S IN THE WALLS", "GOLDEN POOP SOON?", "RISKY BUSINESS"],
	"clown": ["HONK", "HONK HONK", "SPIN THE MACHINE", "CLOWN LAW", "HONK (THREATENING)",
		"WHO INVITED THEM", "CIRCUS RULES", "*horn noises intensify*", "WHEEEE", "SIDEWAYS NOW"],
	"mirror": ["*admires self*"],
	"lemon2": ["LEMON. LEMON.", "TWO LEMONS (USELESS)", "SO CLOSE", "THE LEMONS MOCK YOU",
		"JUICE IN YOUR EYE", "SOUR.", "AAAH MY EYES", "TWO LEMONS PAY NOTHING. LOUDLY."],
	"lemon3": ["THREE LEMONS!!!", "LEMONADE!!!", "LEMON SUPREMACY!!!", "PUCKER UP!!!", "THE SOUR GODS PROVIDE!!!"],
	"grandma": ["GRANDMA UNBOTHERED", "GRANDMA HAS SEEN WORSE", "GRANDMA DIDN'T NOTICE",
		"GRANDMA SURVIVED 1944. THIS IS NOTHING", "GRANDMA: \"IS IT DINNER?\"", "GRANDMA IS IMMORTAL",
		"GRANDMA KEEPS KNITTING"],
	"spam": ["CALM DOWN", "IT'S ALREADY SPINNING", "THE LEVER IS ALREADY PULLED, ANIMAL",
		"STOP. JUST STOP.", "YOU'RE GOING TO BREAK IT", "PATIENCE, GOBLIN"],
	"pin_twice": ["CAN'T HOLD THE SAME SPOT TWICE", "NOT THERE AGAIN, CHEATER", "NICE TRY"],
	"pig_say": ["Grandma will notice.", "She was saving that for your birthday.", "It was her emergency pig. This was an emergency.", "She has more pigs."],
	"pig_break": ["OINK. CRUNCH.", "THE PIG HAD IT COMING", "SAVINGS: LIBERATED", "GRANDMA WILL NOTICE", "PORCELAIN EVERYWHERE"],
	"hold_grandma": ["NOBODY HOLDS GRANDMA", "SHE WON'T SIT STILL", "HANDS OFF GRANDMA", "SHE'S WILD. YOU CAN'T TAME HER"],
	"win_streak": ["", "", "TWO IN A ROW", "ON FIRE", "UNSTOPPABLE", "IS THIS LEGAL", "SOMEONE CALL SECURITY"],
	"stand": ["SHE'S JUST STRETCHING HER BACK", "*CRACK* OOH, THAT'S BETTER", "GRANDMA STOOD UP", "MIND HER HIP",
		"SHE'S UP. EVERYONE BEHAVE", "STRETCHY GRANDMA"],
	"bag_tease": ["ONE COIN SHORT OF THE PURSE...", "3 COINS: SHE REACHES FOR HER HANDBAG", "NOT THE PURSE. THE HANDBAG."],
	"bag_teeth": ["CHOMP!", "SHE BIT YOU", "HER TEETH! BAG CLOSED", "THE TOP SET!", "THE BOTTOM SET!", "*CLACK CLACK*"],
	"nudge_offer": ["Perhaps a nudge, sir? Or madam. Or goblin.", "Allow me. No, you do it. I'm on a break.", "The management permits a small push.",
		"A gentle nudge. We don't call it cheating in here. We call it service.", "Might I suggest the reel that isn't on fire?"],
	"nudge_bored": ["The butler sighed and nudged it himself.", "The butler waited 30 seconds. He nudged. He judged.",
		"\"I'll do it then.\" The butler nudged."],
	"bag_end": ["Grandma snapped the handbag shut. It smells of mints and regret.", "She wants her teeth back. Now.",
		"\"Don't tell your mother I carry that.\"", "Nobody knows what else is in there. Nobody will."],
}

## GRANDMA'S NOTEBOOK: what she writes under your records, by how it's going.
const BOOK_SAYS := {
	"down": ["\"You're a good customer, dear. The machine says so.\"", "\"I've seen worse. I've DONE worse.\"",
		"\"I'm writing it all down. For the will.\"", "\"That's a holiday, that is. A small one. In a caravan.\""],
	"up": ["\"You're ahead? Write that down. No, I'll write it down. In pencil.\"", "\"Enjoy it while it lasts, dear. It won't.\""],
	"new": ["\"A fresh page. How exciting. For the machine.\""],
}

## The more spins in a row that pay nothing, the worse it gets.
const NOPE_TIERS := [
	["NOPE", "NOTHING", "ZERO. ZILCH.", "BOLD STRATEGY", "SKILL ISSUE", "WOW. NOTHING."],
	["STILL NOTHING", "AGAIN?", "IMPRESSIVELY BAD", "THE REELS ARE EMBARRASSED FOR YOU", "NOTHING, BUT HARDER"],
	["ARE YOU PULLING WITH YOUR FEET", "WORLD-CLASS NOTHING", "A MASTERCLASS IN LOSS", "THE TROMBONE IS TIRED", "UNINSTALL"],
	["THIS IS ART NOW", "LEGENDARY FAILURE", "SCIENTISTS WANT TO STUDY YOU", "%d IN A ROW. HISTORIC.", "THE TROMBONE IS DYING"],
]

const WIN_TITLES := {
	5: ["NICE", "NOT BAD", "OK FINE", "TASTY"],
	15: ["HUGE", "FILTHY RICH", "DISGUSTING WIN", "MONEY GO BRRR"],
	40: ["ABSOLUTELY DERANGED WIN", "OBSCENE", "ILLEGAL AMOUNTS OF MONEY", "CALL YOUR ACCOUNTANT", "BEANS FOR EVERYONE"],
}

const TAGLINES := [
	"a slot machine with problems", "now with 40% more poop", "not legally a casino",
	"smells like beans", "the lemons know", "pull responsibly (don't)", "100% grandma-tested",
	"no refunds", "certified bio-hazard",
]

const OPENERS := [
	"[color=#ffd23f]New machine.[/color] Freshly wiped. Mostly. SPACE spins, Up/Down changes the bet, click a symbol to HOLD it.",
	"[color=#ffd23f]New machine.[/color] It's sticky for some reason. SPACE spins, Up/Down changes the bet, click a symbol to HOLD it.",
	"[color=#ffd23f]New machine.[/color] Do not lick the reels. SPACE spins, Up/Down changes the bet, click a symbol to HOLD it.",
]

const LOG := {
	"fart": ["Two beans touched. [b]FART.[/b] %d symbols blown away", "Bean contact. [b]The row has been evacuated.[/b] %d symbols gone",
		"[b]BRAAAP.[/b] %d symbols blown clean off the reel", "The beans did what beans do (FART). %d casualties"],
	"flush": ["The toilet flushed %d symbols", "Toilet: %d symbols went for a swim", "Toilet swirly! %d symbols down the pipes"],
	"boom": ["Dynamite! %d symbols destroyed", "Dynamite: [b]KABOOM.[/b] %d symbols are now a fine mist", "Dynamite: bits everywhere. %d symbols gone"],
	"defused": ["A baby cried at the dynamite. It gave up.", "The baby screamed so loud the fuse went out.",
		"Dynamite meets baby. Dynamite loses."],
	"cat": ["The cat ate the fish. [color=#6ee7a0]Bones (they pay more, somehow).[/color]",
		"Cat ate fish. Cat feels nothing. [color=#6ee7a0]Bones: an upgrade.[/color]"],
	"pigeon": ["The pigeon ate a %s and left [color=#c8a04a]poop in its place.[/color]",
		"The pigeon ate a %s, and then it [i]un-ate[/i] it. [color=#c8a04a]Poop.[/color]"],
	"spread": ["[color=#c8a04a]The poop spread[/color] onto a %s. Golden poop pays... if it leaves your lemons alone.",
		"[color=#c8a04a]The poop is breeding.[/color] Goodbye, %s. A toilet would fix this.",
		"[color=#c8a04a]More poop[/color] (it got a %s). Gamble or flush?"],
	"clown": ["Two clowns: the whole grid turned sideways. Honk.", "Clown law: the machine got turned a quarter turn. Nobody asked.",
		"HONK. Columns are rows now. Deal with it."],
}

## More popups (new reactions, and extra lines for the old ones so they repeat less).
const MORE := {
	"purse_tease": ["ONE MORE COIN...", "GRANDMA'S PURSE IS RATTLING", "3 COINS. SO CLOSE. SO POOR.", "NEED ONE MORE COIN"],
	"purse_last": ["LAST RESPIN...", "GRANDMA IS CLOSING THE PURSE", "ONE MORE CHANCE", "THE CLASP IS CLICKING"],
	"purse_end": ["Grandma snapped the purse shut. It smells of mints.", "She counted every coin twice. Out loud.",
		"Grandma's purse: 40% coins, 60% tissues.", "She wants a thank-you card."],
	"pot_rest": ["GRANDMA POCKETED THE REST", "THE REST WENT TO GRANDMA'S HIP SURGERY", "GRANDMA: 'FINDERS KEEPERS'",
		"THE REST IS IN GRANDMA'S BRA NOW", "BET MORE, COWARD"],
	"pot_rest_say": ["Grandma pocketed the rest. She says it's for 'emergencies'.", "The rest went straight into Grandma's handbag. You will never see it again.",
		"Grandma took the rest. She has been waiting by the machine since 1987.", "Bet the max next time and it's ALL yours. (That's how they get you.)"],
	"tumble": ["TUMBLE!", "THE REELS HAVE SECONDS", "GRAVITY: STILL ON", "REFILL!", "IT'S RAINING SYMBOLS",
		"THE MACHINE BURPED UP MORE", "AGAIN, BUT DOWNWARDS"],
	"chain_end": ["CHAIN REACTION. CALL A SCIENTIST.", "THE MACHINE IS SPIRALLING", "THIS IS NOT NORMAL",
		"SOMEONE STOP IT (DON'T)", "THE PHYSICS DEPARTMENT IS CONCERNED", "DOMINO EFFECT, BUT FRUIT"],
	"fart": ["NOSE: OFFLINE", "THE CURTAINS MOVED", "A SYMPHONY IN B-FLAT", "GRANDMA BLAMES THE DOG", "TOXIC ASSET",
		"WIND WARNING ISSUED", "THAT WAS A WET ONE", "OLFACTORY ASSAULT", "MAYDAY MAYDAY"],
	"flush": ["GONE. REDUCED TO PLUMBING.", "NEPTUNE SAYS THANKS", "HYDRO-YEET", "THE SEWER ACCEPTS YOUR OFFERING"],
	"boom": ["THE NEIGHBOURS CALLED", "INSURANCE WON'T COVER THIS", "MICHAEL BAY APPROVES", "FINE DUST"],
	"cat": ["THE CAT IS NOT SORRY", "FISH: DELETED", "PURR-FORMANCE REVIEW: A+"],
	"lemon2": ["SO CLOSE. SO SOUR.", "THE THIRD LEMON IS ON A BREAK", "LEMON INTERRUPTUS"],
	"unwrap": ["SURPRISE!", "YOU SHOULDN'T HAVE", "IT'S WHAT YOU ALWAYS WANTED (NO)", "RE-GIFTED", "OH. SOCKS. NO WAIT"],
	"fire": ["FIRE!", "THE CAKE IS ON FIRE", "WHO LIT THAT", "STOP DROP AND ROLL", "TOASTY", "SMOKE ALARM: SCREAMING"],
	"wish": ["MAKE A WISH!", "SHE WISHED FOR MONEY", "PFFFFFT (BIRTHDAY EDITION)", "100 YEARS OF LUNG POWER"],
	"teeth": ["*CLACK*", "SHE PUT THEM IN", "GRANDMA SMILES. DOUBLE.", "DENTURE POWER"],
	"croc": ["CHOMP", "RAT TARTARE", "THE CROC IS FULL (LIE)", "NOM NOM NOM", "SEWER JUSTICE"],
	"steal": ["THE RAT HAS YOUR RING", "STOP THAT RAT", "HE'S ENGAGED NOW", "RING: STOLEN"],
	"breed": ["MORE RATS", "RAT BABY", "THE RATS ARE MULTIPLYING", "THEY'RE IN LOVE. GROSS."],
	"clog": ["CLOGGED", "TOO MUCH PAPER", "BLORP", "CALL A PLUMBER", "IT WON'T GO DOWN"],
	"sneeze": ["ACHOO!", "BLESS YOU", "GESUNDHEIT", "*WET SNEEZE*", "SNEEZED IT RIGHT OFF"],
}

const OVER_TITLES := ["THE MACHINE WINS", "BANKRUPT", "BROKE AND STINKY", "THE LEMONS WIN", "GO HOME", "WASTED"]

## What Grandma says each time she lends you money ({a}: the amount, {n}: loan number; the last repeats).
const GRANDMA_LOANS := [
	"Grandma lends you {a}. \"Just this once, sweetie.\" She writes an IOU.",
	"Grandma lends you another {a}. She's writing it down.",
	"Grandma sighs and opens the biscuit tin. {a} more.",
	"Grandma sold the good china. {a} more. She's not mad. She's disappointed.",
	"Grandma remortgaged the house. Here's {a}.",
	"Grandma is now ALSO at a slot machine. She's winning. She sends {a}.",
	"Grandma sold your bike. {a}.",
	"Loan #{n}. Grandma has hired a lawyer. Here's {a} anyway.",
]
## The IOU book is full (3 open): what she says instead of lending.
const GRANDMA_NO := [
	"\"Three IOUs, sweetie. Pay one back first.\"",
	"Grandma taps the notebook. Three IOUs. She's not opening the biscuit tin.",
	"\"I'm not a bank, dear. Banks have LIMITS. So do I. It's three.\"",
]
## Her pension: a gift, not a loan.
const GRANDMA_PENSION := [
	"Grandma's pension came in. She gives you 100. \"Don't tell your mother.\"",
	"Pension day! 100 from Grandma. No IOU. She just likes you. (Less than before.)",
	"Grandma slips you 100 from her pension. It smells of mints.",
]

## The win counter climbs these while the credits roll up (x your bet).
const LADDER := [[15, "BIG WIN"], [25, "MEGA WIN"], [40, "SUPER MEGA WIN"], [70, "ULTRA SUPER MEGA WIN"],
	[120, "GRANDMA'S WILL HAS BEEN UPDATED"]]

## The ticker, when you stop spinning for a while. %d = the pot.
const IDLE := [
	"THERE ARE NO CLOCKS ON THIS MACHINE. IT IS ALWAYS 9 PM.",
	"THE NEXT SPIN IS THE ONE. (IT IS NOT. OR IS IT.)",
	"GRANDMA SAYS: ONE MORE SPIN.",
	"THE LEMONS ARE GETTING RESTLESS.",
	"THE SOUR POT IS AT %d. SOMEBODY HAS TO WIN IT. WHY NOT YOU.",
	"HAVE YOU TRIED BETTING MORE?",
	"THE MACHINE IS LONELY. PULL THE LEVER.",
	"A PIGEON IS CIRCLING. IT HAS COINS.",
	"WINDOWS? NO. DAYLIGHT? NEVER HEARD OF IT.",
	"YOU'RE NOT ADDICTED. YOU'RE COMMITTED.",
	"FUN FACT: THE HOUSE ALWAYS WINS. LESS FUN FACT: YOU ARE NOT THE HOUSE.",
	"THE BELL WANTS TO RING. LET IT RING. (A BELL ON EVERY REEL SPINS THE WHEEL.)",
	"SOMEWHERE, GRANDMA IS WINNING.",
	"THE RATS IN THE SEWER GAME SAY HI.",
	"THIS MACHINE HAS 4 GAMES INSIDE. LIKE A TURDUCKEN.",
	"YOUR FEVER MISSES YOU.",
]

## The games on this one cabinet: what the ticker says when you switch to one.
const GAME_INTROS := {
	"classic": "[color=#ffd23f]THREE LEMONS.[/color] The original. Beans, toilets, Grandma. You know the drill.",
	"birthday": "[color=#ff7ac8]GRANDMA'S 100TH BIRTHDAY.[/color] Presents unwrap into mystery symbols. Candles burn things. Her teeth double her lines.",
	"sewer": "[color=#7dff6e]THE SEWER.[/color] Where everything you flushed ended up. Rats breed. The croc eats rats. Someone's ring is down here.",
	"vip": "[color=#ffd23f]LEMONS VIP.[/color] Gold cabinet. Velvet rope. The same payouts, plus a butler who offers NUDGES when you lose: you pick which reel moves down one. VIP means Very Important Pushing.",
}
## A locked game, teasing you.
const GAME_TEASE := {
	"birthday": "GRANDMA'S 100TH: YOU'RE NOT INVITED YET",
	"sewer": "THE SEWER: STAFF ONLY (FOR NOW)",
	"vip": "VIP: YOU ARE NOT A VERY IMPORTANT PERSON. YET.",
}
const VIP_BUTLER := ["Your winnings, sir. Or madam. Or goblin.", "Shall I polish the lemons?", "A complimentary mint has been placed in the coin tray. Don't eat it.",
	"The VIP experience includes me, sighing.", "Champagne? We only have lemonade.", "Very good. Very identical."]

## The machine has a day: [title, what it does, icon].
const EVENT_INFO := {
	"happy": ["HAPPY HOUR!", "the bar next door is closing: all line wins x2", "beer"],
	"dark": ["POWER CUT!", "no lights, no cameras, no rules: line wins x3. Use the flashlight (your mouse).", "flashlight"],
	"flock": ["PIGEON FLOCK!", "the pigeons are back. They brought friends. And coins.", "pigeon"],
	"cold": ["THE MACHINE HAS A COLD", "it sneezes a symbol off every spin (a coin falls out of its nose)", "sneeze"],
	"granny": ["GRANDMA SAT DOWN NEXT TO YOU", "she's playing the machine next door. She'll tip you when she leaves.", "grandma"],
	"inspector": ["THE INSPECTOR IS HERE", "ACT NATURAL. The symbols are on their best behaviour: no reactions.", "detective"],
}
const EVENT_END := {
	"happy": "HAPPY HOUR IS OVER. THE BAR IS SAD.",
	"dark": "THE LIGHTS ARE BACK. EVERYONE LOOKS GUILTY.",
	"flock": "THE PIGEONS LEFT. THE SMELL STAYED.",
	"cold": "THE MACHINE FEELS BETTER. THANKS FOR ASKING.",
	"granny": "GRANDMA IS LEAVING. SHE TIPS YOU.",
	"inspector": "THE INSPECTOR LEFT. CHAOS RESUMES.",
}
const GRANNY_NEXT := ["Grandma (next machine): \"Ooh, three sevens. Again.\"", "Grandma: \"Is yours broken, dear?\"",
	"Grandma: \"I've won four times. I don't even know what I'm doing.\"", "Grandma: \"Do you want a toffee? No? More for me.\"",
	"Grandma: \"In my day slot machines had one lemon and it was sad.\"", "Grandma: \"JACKPOT. Oh sorry, I'm loud.\""]
const WHEEL_SPINNING := ["ROUND AND ROUND...", "COME ON COME ON COME ON", "THE WHEEL DECIDES", "NO PRESSURE", "TICK TICK TICK"]
const GRANDMA_TAKES := ["Grandma took it. \"For the church roof, dear.\"", "Grandma took it. She needed a new hip.",
	"Grandma took it. She'll put it in your birthday card. Next year."]

## Milestones: [counter, at, line]. The game notices what you've done.
const MILESTONES := [
	["total_spins", 10, "10 spins. The machine has learned your name. It's \"Wallet\"."],
	["total_spins", 100, "100 spins! You've pulled the lever more than most people pull anything."],
	["total_spins", 500, "500 spins. Your thumb has a six-pack now."],
	["total_spins", 1000, "1,000 SPINS. The machine would like to formally adopt you."],
	["total_spins", 5000, "5,000 spins. Scientists have been notified. Again."],
	["farts", 1, "Your first fart! They grow up so fast."],
	["farts", 25, "25 farts. The room has been declared a hazard zone."],
	["farts", 100, "100 FARTS. You are now the official ambassador of beans."],
	["explosions", 10, "10 explosions. Your eyebrows are gone. Worth it."],
	["explosions", 50, "50 explosions. The bomb squad sent a fruit basket."],
	["poops_made", 25, "25 poops made. The pigeons have formed a union."],
	["poops_made", 100, "100 poops. This machine needs a deep clean and a priest."],
	["grandma_loans", 3, "Grandma has started a spreadsheet about you."],
	["grandma_loans", 10, "10 loans. Grandma has named the debt. It's called \"Kevin\"."],
]
const MINUTES := {10: "You've been here 10 minutes. There are no clocks. That was on purpose.",
	30: "30 minutes. Your drink has gone warm. The machine has not.",
	60: "AN HOUR. The machine is proud of you. Your family less so.",
	120: "Two hours. The lemons have started to recognise you."}

const FEVER_LOST := ["MULTIPLIER LOST. YOU HESITATED.", "YOU BLINKED. FEVER GONE.", "COLD. STONE. COLD.",
	"THE FEVER BROKE. TRAGIC.", "THAT'S WHAT THINKING GETS YOU"]
const DOUBLE_WIN := ["LEMON! DOUBLED!", "SOUR AND RICH!", "THE LID LOVES YOU", "AGAIN? AGAIN.", "GREED IS GOOD"]
const POO_LOSE := ["POO.", "IT WAS POO.", "SMELLS LIKE BANKRUPTCY", "YOU PICKED THE POO", "SHOULD'VE COLLECTED"]
const SKILL_STOP := ["SKILL STOP!", "NICE REFLEXES (USELESS)", "STOPPED WITH SKILL (NOT REALLY)"]
const NEAR_MISS := ["SO CLOSE IT HURTS", "THE LEMON WAS RIGHT THERE", "ONE NOTCH!!", "NEXT TIME FOR SURE"]
const LDW := ["WINNER!!*", "YOU WON!!*", "WINNER WINNER!!*"]
## A "win" that only gives your bet back (3 junk, 2 cherries): celebrated anyway.
const PUSH := ["MONEY BACK!!*", "YOU WON!!* (YOUR OWN)", "BREAK EVEN!! WOW!!", "WINNER!!* (SORT OF)", "YOUR BET IS BACK!!"]


static func pick(key: String) -> String:
	var pool: Array = POPUPS.get(key, []) + MORE.get(key, [])
	if pool.is_empty():
		pool = [key.to_upper()]
	return pool.pick_random()


static func nope(streak: int) -> String:
	var tier: Array = NOPE_TIERS[clampi((streak - 1) / 2, 0, NOPE_TIERS.size() - 1)]
	var s: String = tier.pick_random()
	return s % streak if "%d" in s else s


static func win_title(total: int) -> String:
	var best := ""
	for at in WIN_TITLES:
		if total >= at:
			best = WIN_TITLES[at].pick_random()
	return best


## A verdict on how you played, from your stats.
static func verdict(farts: int, booms: int, poops: int, nopes: int, spins: int) -> String:
	var scores := {
		"Certified Bean Enjoyer": farts * 3,
		"Licensed Demolition Idiot": booms * 3,
		"Walking Biohazard": poops * 2,
		"Professional Loser": nopes,
	}
	var best := "Perfectly Average Gambler"
	var top := 2
	for k in scores:
		if scores[k] > top:
			top = scores[k]
			best = k
	if spins < 8:
		best = "Speedrunner (of losing)"
	return best
