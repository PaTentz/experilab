class_name Quips
## The game's voice: menu taglines, pause lines, death roasts, loading nonsense. Rules: a joke
## never hides what you need to know (numbers, buttons stay plain), and it's picked once per
## screen so it doesn't flicker.

const TAGLINES := [
	"a lab for play: build things, try them, keep what feels good",
	"where game feel goes to get poked with a stick",
	"100% organic, free-range hitboxes",
	"now with more swords than strictly necessary",
	"contains physics, opinions and one very angry blob",
	"made by one guy and an AI with no hands. we're doing our best",
	"every bug is just a feature nobody tuned yet",
	"the bosses have been informed. they are not happy about it",
	"press buttons. feel things. repeat until good.",
	"tested on zero animals. tested on several friends.",
	"fast, loud, and held together with spite",
]

## Mode title -> the line under the list when it's picked (the plain note stays on the button).
const MODE_BLURBS := {
	"CIRCUIT": "the big one: every enemy, every move, and doors to the bosses. go absolutely feral.",
	"BONK": "the tutorial boss. a blob with one eye and zero chill. it teaches you things by hitting you.",
	"SPINDL": "the parry boss. it throws shit at you, you throw it back. basically therapy.",
	"MOLTO": "the floor is lava. not a metaphor. it is literally lava. pack sunscreen.",
	"GLOOP": "hit it and it splits. hit those and they split. math is now your enemy.",
	"PIQUE": "a duelist. hard. it has read the manual. you clearly haven't.",
	"ARENA": "no boss, just practice. things that mostly don't hit back. mostly.",
}

const PAUSE := [
	"the bosses are waiting. impatiently.",
	"time is frozen. your problems are not.",
	"go drink some water, you absolute gremlin",
	"everything's fine. probably.",
	"the game is paused. the judgement is not.",
	"stretch your wrists. you'll need them.",
	"take your time. the blob certainly isn't going anywhere.",
	"nothing can hurt you here. except the settings menu.",
	"breathe. then go back and hit things.",
]

const LOADING := [
	"loading…", "reticulating blobs…", "convincing the physics to cooperate…",
	"sharpening the sword (emotionally)…", "teaching the boss new swear words…",
	"warming up the lava…", "spawning regret…", "counting pixels… lost count…",
	"untangling the grappling rope…", "polishing hitboxes…",
]

const GET_READY := ["get ready", "get ready", "hands on the controls", "deep breath", "here it comes", "try not to die"]

const DEATH_TITLE := {
	"BONK": "YOU GOT BONKED", "SPINDL": "SPUN AND DONE", "MOLTO": "MELTED",
	"GLOOP": "GLOOPED", "PIQUE": "PIQUED. FATALLY.",
}

## Roasts by how much health the boss still had.
const ROAST := [
	[0.95, ["it didn't even notice you were there", "bold strategy: no damage whatsoever", "was that a warm-up? please say it was a warm-up"]],
	[0.6, ["you made it mildly uncomfortable", "a scratch. a respectable little scratch.", "it felt that. barely."]],
	[0.25, ["halfway there. emotionally too.", "it's sweating. it would be, if it had glands.", "decent. now do the other half."]],
	[0.05, ["so close it hurts. it hurts you, specifically.", "it's on a sliver. go back and finish the fucking job.", "that boss is limping home on pure spite"]],
	[0.0, ["A SLIVER. A FUCKING SLIVER.", "it survived on spite and one pixel", "you were one hit away. sit with that."]],
]

const WIN := ["clean.", "that's how it's done.", "it had a family. probably. anyway.", "absolutely demolished.",
	"the blob council has been notified.", "go tell someone. they won't care, but go tell them."]
const NEW_BEST := ["NEW BEST. frame it.", "NEW BEST. you're getting scary.", "NEW BEST. the leaderboard is just you, but still."]


static func pick(list: Array) -> String:
	return list[randi() % list.size()] if not list.is_empty() else ""


static func death_title(boss: String) -> String:
	return DEATH_TITLE.get(boss.to_upper(), "YOU DIED. BADLY.")


static func roast(boss_left: float) -> String:
	for r: Array in ROAST:
		if boss_left >= float(r[0]):
			return pick(r[1])
	return pick(ROAST[-1][1])


static func mode_blurb(title: String, note: String) -> String:
	return MODE_BLURBS.get(title.to_upper(), note)

const LOW_HP := ["low health. maybe stop doing that.", "you're dying, dumbass", "health: concerning",
	"one more hit and it's codex time", "this is fine. (it is not fine.)", "consider: not getting hit"]
