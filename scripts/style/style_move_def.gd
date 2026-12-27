@tool
class_name StyleMoveDef
extends Resource
## Something cool you did that the style meter names in its feed (docs/style_meter.md, "Points"):
## a kill, a hook punch, a perfect dodge, a shatter... Its words show; its points go on the meter.
## A new move is a new entry in the style book, on one of the events in EVENTS.

## What the meter hears (StyleMeter) -> when it happens. Most are your own named moments (Player.did): a weapon or an
## ability that says a new one needs a line here before a move can pick it.
const EVENTS := {
	"kill": "you finished an enemy (detail \"crit\": on its head or a weak spot)",
	"multi_kill": "another one right after it (Multi Kill Window in the Lab)",
	"hit": "a hit that is a move of its own (detail: which: \"hook\", \"slam\", \"parry\" = a shot you sent back, \"half\" = half of a bullet you cut in two)",
	"perfect_dodge": "you dashed through a hit at the last moment",
	"perfect_guard": "your guard came up just as it hit",
	"punch_parry": "you punched a blow or a shot away in time",
	"parry_rip": "you ripped into an enemy your parry had put down",
	"riposte": "a cut right after a perfect guard",
	"shots_cleared": "a shotgun blast popped enemy shots",
	"perfect_reload": "you pressed reload again in the sweet spot",
	"reloaded": "any reload was done",
	"slingshot": "you let go of the hook at the bottom of a swing",
	"hook_fired": "you fired the hook",
	"hooked": "the hook caught something",
	"kickback": "you threw yourself with the shotgun",
	"blast_jump": "your own explosion threw you",
	"ignited": "you hit a bullet you had tossed",
	"bullet_chain": "...and it bounced off another tossed one",
	"airburst": "you shot the grenade in the air",
	"bullet_cut": "your blade cut your own bullet in two",
	"cut": "a sword slash landed",
	"punched": "you threw a punch",
	"reaction": "conditions met on an enemy (detail: the reaction's id: \"shatter\", \"spike\"...)",
	"part_broken": "a part of its body broke off",
	"windup_cut": "a condition cut its wind-up",
	"crash": "a corded enemy was reeled into its Winch",
	"phase": "a boss went into its next phase",
	"won": "you won the fight",
}

## Things (thing) that only answer an enemy: they count as different, but never push your other things out.
const ANSWERS: Array[String] = ["guard"]

## What dealt a hit (HitInfo.action) that can be a move of its own, whatever weapon it came from: what two weapons do together.
const ACTIONS: Array[String] = ["half"]   # (CutBullet.HALF)

## Its name in the book (and what repeats merge by).
@export var id := &""
## The event it answers (pick one of the list; EVENTS in style_move_def.gd says when each happens).
@export var event := "":
	set(v):
		event = v
		if Engine.is_editor_hint():   # (what `detail` offers changes with it)
			notify_property_list_changed()
## Narrows the event ("crit" for kill, "hook" for hit, "shatter" for reaction). Empty: any.
## A move with a detail wins over the plain one when both match.
@export var detail := ""
## What the feed says. Several: one at random.
@export var words := PackedStringArray()
## Style points it gives (before its modifiers multiply them).
@export_range(0.0, 1000.0, 1.0, "or_greater") var points := 50.0
## The verb it wears out (freshness: "hook", "slam", "parry", "guard"); doing it again and again
## pays less. Empty: never wears (kills, reactions, a fight won: those reward what you did,
## not one button).
@export var verb := &""
## The thing of yours it counts as when it's done ("guard", "dodge", "rip"), for how many different things you do (the number beside
## the letter). A hit counts by itself, as what dealt it; this is for a move that isn't one, or that counts as another. Empty: none.
@export var thing := &""
## How to do it, in plain words (the style book in the Codex shows it, found or not, so it
## teaches what our moves can do).
@export_multiline var hint := ""


## A word for it (one of its words at random; its id if it has none).
func word() -> String:
	return words[randi() % words.size()] if not words.is_empty() else String(id).to_upper()


## The details this event can come with (none: it has no kinds).
static func details_of(what: String) -> PackedStringArray:
	var out := PackedStringArray()
	match what:
		"kill":
			out.append("crit")
		"hit":
			for k in HitKinds.all():
				if k.style_move:
					out.append(k.style_verb)
			out.append_array(ACTIONS)
		"reaction":
			for r in ConditionBook.main().reactions:
				out.append(String(r.id))
	return out


func _validate_property(property: Dictionary) -> void:
	if not Engine.is_editor_hint():
		return
	match String(property["name"]):
		"event":
			TagBook.suggest(property, PackedStringArray(EVENTS.keys()))
		"detail":
			TagBook.suggest(property, details_of(event))
