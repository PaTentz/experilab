class_name ConsultantMind
extends RefCounted
## What the Real Estate Consultant knows about you and himself: his title (he slides down
## a ladder of 20, from "Real Estate Consultant" to "Fake Nowhere Nonsense Merchant"),
## how well you know each other (rapport -> three phases), what you've talked about, and
## what happened since you last spoke. Saved between sessions (Progress.npcs).
## The dialogue file (dialogue/consultant.dialogue) reads and changes it through the
## methods below; it's passed in as `him`.
##
## Phases:
##   1 STRANGERS  he's full macho, you don't know him. Breaking a title takes a real
##                argument: doubts_to_break good pushes (they stay between visits).
##   2 GETTING TO KNOW HIM  he opens up (all of it ridiculous). A title comes out of a
##                conversation: you have to chat first, then one good push.
##   3 KNOWN     short and easy: one line gives him a new title, or he greets you with
##                one he came up with himself.

signal title_changed(index: int)

const TITLES: Array[String] = [
	"Real Estate Consultant",
	"Fake Hut Beginner",
	"Fake Tent Misconsultant",
	"Pretend Garage Intern",
	"Bogus Couch Freeloader",
	"Unreal Basement Misinformant",
	"Counterfeit Doghouse Trainee",
	"Unreal Shack Confusionist",
	"Imaginary Cave Disadvisor",
	"Alleged Bus-Stop Shrugologist",
	"Pretend Sleeping-Bag Squatter",
	"Fictional Cardboard-Box Guessologist",
	"Faux Porta-Potty Misadvisor",
	"Phantom Dumpster Amateur",
	"Knockoff Storm-Drain Wrongsultant",
	"Hypothetical Shopping-Cart Guesstimator",
	"Bogus Treehouse Confusion Dealer",
	"Make-Believe Blanket-Fort Wild-Guess Analyst",
	"Counterfeit Puddle Disconsultant",
	"Nonexistent Cardboard Palace Cluelessologist",
	"Fake Nowhere Nonsense Merchant",
]
## Where he "lives" at each title (his listings and brags follow it).
const HOMES: Array[String] = ["estate", "hut", "tent", "garage", "couch", "basement", "doghouse", "shack",
	"cave", "bus stop", "sleeping bag", "cardboard box", "porta-potty", "dumpster", "storm drain",
	"shopping cart", "treehouse", "blanket fort", "puddle", "cardboard palace", "nowhere"]
const LAST := 20
const PHASE2_TITLE := 2     ## phase 2 can start once he's this far down...
const PHASE3_TITLE := 10    ## ...and phase 3 once he's this far

# Tuning (the Consultant node copies its Lab knobs in here).
var doubts_to_break := 3
var rapport_to_know := 8
var rapport_to_known := 22
var self_title_chance := 0.4

# Saved.
var title_i := 0
var rapport := 0
var doubt := 0             ## good pushes toward the next title (phase 1)
var talks := 0
var dodges := 0            ## times he's dodged telling you his name
var flinches := 0
var hits := 0               ## times you've hit him, ever
var hurt := 0               ## ...since you last talked (he brings it up, then forgives you)
var topics := {}           ## topic -> times talked about
var walked_off := false    ## you left the last talk in the middle
var last_talk := 0.0       ## unix seconds of the last talk

# This conversation only.
var chatted := false       ## talked about something real this time (phase 2 flips need it)
var pushes := 0            ## titles given this sitting (he gets flustered the more you push)
var news := {}             ## what happened since you last spoke: {"boss", "won"} (from Progress.last_fight)
var away := 0.0            ## seconds since the last talk (-1 = first time)
var self_titled := false   ## he gave himself a title at the start of this talk
var caught := ""           ## what you caught him doing just before this talk (mirror, pushups, phone, boxing, nap)
var _ended_ok := false


# ---------------------------------------------------------------- for the dialogue

func title() -> String:
	return TITLES[title_i]


func next_title() -> String:
	return TITLES[mini(title_i + 1, LAST)]


func home() -> String:
	return HOMES[title_i]


func next_home() -> String:
	return HOMES[mini(title_i + 1, LAST)]


## 1 strangers, 2 getting to know him, 3 known.
func phase() -> int:
	if title_i >= PHASE3_TITLE and rapport >= rapport_to_known:
		return 3
	if title_i >= PHASE2_TITLE and rapport >= rapport_to_know:
		return 2
	return 1


func at_bottom() -> bool:
	return title_i >= LAST


## Can a title be won in this phase right now?
func can_flip() -> bool:
	if at_bottom():
		return false
	match phase():
		1:
			return title_i < PHASE2_TITLE
		2:
			return chatted and title_i < PHASE3_TITLE
	return true


## Phase 1 is stuck at the end of its titles until you know him better: true then.
func needs_rapport() -> bool:
	return not at_bottom() and not can_flip() and ((phase() == 1 and title_i >= PHASE2_TITLE) or (phase() == 2 and title_i >= PHASE3_TITLE))


## A good push in phase 1. True when it broke him (call flip()).
func push() -> bool:
	doubt += 1
	return doubt >= doubts_to_break


func flip() -> void:
	if at_bottom():
		return
	title_i += 1
	doubt = 0
	pushes += 1
	rapport += 1
	title_changed.emit(title_i)


## Talked about something: rapport (more the first time), and it counts as chatting.
func talk_about(topic: String) -> void:
	var n := int(topics.get(topic, 0))
	topics[topic] = n + 1
	rapport += 2 if n == 0 else 1
	chatted = true


func times(topic: String) -> int:
	return int(topics.get(topic, 0))


func knows(topic: String) -> bool:
	return topics.has(topic)


func dodge() -> int:
	dodges += 1
	return dodges


func chance(p: float) -> bool:
	return randf() < p


## The boss you last fought (since you spoke), "" if none.
func news_boss() -> String:
	return String(news.get("boss", ""))


func news_won() -> bool:
	return bool(news.get("won", false))


func back_soon() -> bool:
	return away >= 0.0 and away < 90.0


func long_gone() -> bool:
	return away > 3600.0 * 6.0


## You hit him (any weapon).
func got_hit() -> void:
	hits += 1
	hurt += 1


## He's explained himself about what you caught him doing.
func caught_done() -> void:
	caught = ""


## He's brought it up: water under the bridge (he lives under a bridge now, maybe).
func forgive() -> void:
	hurt = 0


func first_time() -> bool:
	return talks <= 1


## Phase 3 greeting: he's thought of a new title for himself (rolls once per talk).
func try_self_title() -> bool:
	if phase() != 3 or at_bottom() or not chance(self_title_chance):
		return false
	self_titled = true
	flip()
	return true


# ---------------------------------------------------------------- talks

## A talk starts: how long you were away, what happened since.
func begin(now: float, fight: Dictionary) -> void:
	away = now - last_talk if last_talk > 0.0 else -1.0
	talks += 1
	chatted = false
	self_titled = false
	_ended_ok = false
	news = fight
	if away < 0.0 or away > 120.0:   # a new sitting: he's calmed down
		pushes = 0


## The dialogue reached its end ($> him.done()) - not walked out of.
func done() -> void:
	_ended_ok = true


func end(now: float) -> void:
	walked_off = not _ended_ok
	last_talk = now
	news = {}


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"title": title_i, "rapport": rapport, "doubt": doubt, "talks": talks, "dodges": dodges,
		"flinches": flinches, "hits": hits, "hurt": hurt, "topics": topics, "walked_off": walked_off, "last_talk": last_talk}


func from_dict(d: Dictionary) -> void:
	title_i = clampi(int(d.get("title", 0)), 0, LAST)
	rapport = int(d.get("rapport", 0))
	doubt = int(d.get("doubt", 0))
	talks = int(d.get("talks", 0))
	dodges = int(d.get("dodges", 0))
	flinches = int(d.get("flinches", 0))
	hits = int(d.get("hits", 0))
	hurt = int(d.get("hurt", 0))
	topics = (d.get("topics", {}) as Dictionary).duplicate() if d.get("topics") is Dictionary else {}
	walked_off = bool(d.get("walked_off", false))
	last_talk = float(d.get("last_talk", 0.0))
