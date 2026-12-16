class_name StyleMoveDef
extends Resource
## Something cool you did that the style meter names in its feed (docs/style_meter.md, section 3):
## a kill, a hook punch, a perfect dodge, a shatter... Its words show; its points go on the meter.
## A new move is a new entry in the style book; the meter already hears these events:
##   kill (detail "crit": a headshot or weak-spot kill), multi_kill, hit (detail: how you
##   delivered it: "hook" = hook punch, "parry" = a shot you sent back, "slam"), perfect_dodge,
##   parry (a punch parry), perfect_guard, shots_cleared, perfect_reload, slingshot, kickback, ignited, bullet_chain,
##   reaction (detail: the reaction's id: shatter, spike, chain_shock...), part_broken,
##   windup_cut, crash (a corded enemy reeled into its Winch), phase, won.

## Its name in the book (and what repeats merge by).
@export var id := &""
## The event it answers (the list above).
@export var event := ""
## Narrows the event ("crit" for kill, "hook" for hit, "shatter" for reaction). Empty: any.
## A move with a detail wins over the plain one when both match.
@export var detail := ""
## What the feed says. Several: one at random.
@export var words := PackedStringArray()
## Style points it gives (before its modifiers multiply them).
@export_range(0.0, 1000.0, 1.0, "or_greater") var points := 50.0


## A word for it (one of its words at random; its id if it has none).
func word() -> String:
	return words[randi() % words.size()] if not words.is_empty() else String(id).to_upper()
## The verb it wears out (freshness: "hook", "slam", "parry", "guard"); doing it again and again
## pays less. Empty: never wears (kills, reactions, a fight won: those reward what you did,
## not one button).
@export var verb := &""
## How to do it, in plain words (the style book in the Codex shows it, found or not, so it
## teaches what our moves can do).
@export_multiline var hint := ""
