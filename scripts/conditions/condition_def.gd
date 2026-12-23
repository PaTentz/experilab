@tool
class_name ConditionDef
extends Resource
## One condition (docs/conditions.md): burning, wet, shocked, frozen... One .tres each in
## res://resources/conditions/, listed in the book (book.tres). Hits, shots, liquids, hazards
## and clouds build it up; when its meter is full it starts on what was hit, lasts a while, does
## what it says below, and can meet other conditions (ReactionDef). Nothing in the code names a
## condition: a new one is a new file and a line in the book.

enum Stack {
	REFRESH,   ## starting again while it's on: back to its full time
	ADD,       ## starting again while it's on: one more stack (up to max_stacks), each one stronger
	KEEP,      ## starting again while it's on: nothing changes (it runs out when it runs out)
}

## Stable, never reused or renamed: recordings, online and tests know it by this.
@export var id := &""
@export var title := "Condition"   ## its name (the icon over a body, the HUD, the codex)
## A word that pops up when it starts (rarely wanted: its name already shows over the body). Empty: none.
@export var word := ""
@export_multiline var about := ""   ## what it does, in a sentence or two (the codex)

@export_group("Build-up")
## How much build-up fills it on a normal target. Hits and things add to a hidden meter; full =
## it starts. A target's resistance and tier make the meter bigger or smaller. 0 = the first
## touch starts it.
@export_range(0.0, 1000.0, 1.0, "or_greater") var meter := 100.0
## How fast its meter empties (per second), all the time: what builds it has to be faster than this.
## Higher = you have to pile it on quickly; lower = it can be built slowly over a fight.
@export_range(0.0, 500.0, 1.0) var drain := 30.0

@export_group("Lasting")
@export_range(0.05, 60.0, 0.05, "or_greater") var duration := 5.0   ## seconds it lasts (times the target's strength)
## It lasts its full time on every enemy. Off: strong enemies and bosses shake it off sooner (the Lab's Status effects tab).
@export var full_time_on_all := false
@export var stacking := Stack.REFRESH   ## starting again while it's on: Refresh = back to full time, Add = one more stack (stronger), Keep = nothing changes
@export_range(1, 10) var max_stacks := 1   ## with ADD: the most stacks at once
## Its meter filled again while it's on: it turns into this (chilled -> frozen). Empty: none.
@export var becomes: ConditionDef
## It takes control away (frozen, stunned...): on the same target it gets harder each time it
## lands and then can't land for a while (the Lab's Status effects tab), so nothing can be locked
## down for good.
@export var control := false
@export_range(0, 10) var priority := 0   ## which icons show first when a body has many (higher first)

@export_group("While it's on")
## Damage per second (times the target's strength). 0 = none.
@export_range(0.0, 200.0, 0.5, "or_greater") var damage_per_s := 0.0
## How fast it moves, turns and swings, times this (0.6 = 40% slower). Many at once multiply,
## never below the Lab's floor.
@export_range(0.0, 2.0, 0.05) var speed_mult := 1.0
## Damage it takes, times this (1.3 = 30% more).
@export_range(0.0, 4.0, 0.05) var damage_taken_mult := 1.0
## Posture damage it takes, times this.
@export_range(0.0, 4.0, 0.05) var posture_taken_mult := 1.0
## It can't act at all: no moves, no walking (frozen). On you: you can't move on the ground or shoot, but your sword still cuts and guards.
@export var stops_acting := false
## Its posture bar doesn't drain back while this is on (frozen: the damage you did stays).
@export var holds_posture := false
## Starting cuts what it was winding up (a flinch), unless the move can't be stopped.
@export var cuts_windup := false
## With cuts_windup: when nothing is winding up as it starts, it waits, and cuts the next wind-up
## it starts while this is on (once; then it ends). For "steady fire cuts its next attack".
@export var waits_for_windup := false
## No health comes back while it's on (your regen, the flask).
@export var blocks_heal := false
## Starting throws it up at this speed (m/s; launched). 0 = no throw.
@export_range(0.0, 30.0, 0.5) var launch := 0.0
## It ends when the body lands again (launched), or when its time runs out, whichever first.
@export var ends_on_landing := false

@export_group("Ending early")
## A dash shakes it off (burning, frozen: on you).
@export var dash_clears := false

@export_group("Look")
@export var color := Color(1, 1, 1)   ## its colour: what drifts off the body, its coat, its name over the head, your screen edges
## What drifts off the body while it's on: a particles scene (scenes/conditions/drift/: flames rise,
## drips fall, sparks jump, frost, motes), tinted its colour and sized to the body. Empty = nothing.
@export var drift: PackedScene
## A see-through coat of its colour over the body (ice when frozen, a sheen when oiled). 0 = none.
@export_range(0.0, 1.0, 0.05) var coat := 0.0
## The enemy itself glows its colour this strongly, and the glow fades as its time runs out (with a
## small ring beside its health bar running down). 0 = no glow.
@export_range(0.0, 1.0, 0.05) var glow := 0.0
## Its icon over the body (the first few by priority). Off: only the body shows it.
@export var badge := true
## On you: the screen edges tint its colour this strongly while it's on. 0 = not at all.
@export_range(0.0, 1.0, 0.05) var screen_tint := 0.0
@export var start_sound := ""   ## played where it starts (a sound in the Sfx bank)
## Online: friends see this one on you (its look). 0..5, each used once; -1 = not sent.
@export_range(-1, 5) var net_slot := -1


func label() -> String:
	return title if title != "" else String(id)


## (The Lab) What only shows with a switch set.
func lab_needs() -> Dictionary:
	return {"max_stacks": {"stacking": [Stack.ADD]}, "waits_for_windup": {"cuts_windup": [true]}}
