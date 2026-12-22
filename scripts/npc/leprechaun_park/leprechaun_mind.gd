class_name LeprechaunMind
extends RefCounted
## What one leprechaun is and remembers, and what its lines read (dialogue/leprechauns.dialogue
## uses it as `lep`). Saved with the park (Progress.npcs["leprechauns"]).

const KINDS := ["bold", "shy", "grumpy", "drunk"]
const NO := ["Not today, little man.", "Back off, Lucky Charms.", "Go find yer rainbow.", "Not a chance, shorty."]
const MAYBE := ["...Maybe.", "...Ask me later.", "...We'll see."]

var name := ""
var kind := "bold"
var last := ""            ## how you left it last time: "", "no", "maybe", "hit"
var talks := 0
var answer := ""          ## what you picked in the talk going on now ("no" / "maybe"), read after it ends
var caught_total := 0     ## the park's count (set by the park before a talk)
var bosses: Array = []    ## bosses you've beaten (upper case names)
var _roll := 0.0


func to_dict() -> Dictionary:
	return {"last": last, "talks": talks}


func from_dict(d: Dictionary) -> void:
	last = String(d.get("last", ""))
	talks = int(d.get("talks", 0))


## A talk starts: fresh dice for the lines that pick at random.
func begin() -> void:
	answer = ""
	_roll = randf()


# ---------------------------------------------------------------- what the lines ask

func is_kind(k: String) -> bool:
	return kind == k


## Talked before (and it left a mark: an answer or a hit).
func remembers() -> bool:
	return last != ""


## Does it open with what you said (or did) last time? Not every time: its own lines come round too.
func brings_it_up() -> bool:
	return remembers() and _roll < 0.75


## About one talk in three opens with the legend (you, all over the park) instead.
func legend() -> bool:
	return _roll < 0.33


func caught() -> int:
	return caught_total


func beaten(boss: String) -> bool:
	return bosses.has(boss.to_upper())


func no_text() -> String:
	return NO[randi() % NO.size()]


func maybe_text() -> String:
	return MAYBE[randi() % MAYBE.size()]


## Your answer (the dialogue calls this); the park acts on it when the talk ends.
func say(a: String) -> void:
	answer = a
	last = a
	talks += 1
