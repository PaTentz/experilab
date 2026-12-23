class_name PairDef
extends Resource
## Two fighters that are one boss (Pair plays it, docs/bosses.md, "Two that are one boss"): where they stand, the strings they share, and what your parry
## does when they stand in line. "The first" is the one whose health bar is on top, "the second" the one under it.

## The name of the two of them together (the end screen, the PLAY list).
@export var title := ""
## The two of them, the first and the second (their files).
@export var both: Array[FighterDef] = []

@export_group("Where they stand")
## How far from you the near one stands between attacks, metres.
@export_range(2.0, 15.0, 0.1) var near_at := 5.2
## Further from you than this (metres) they come nearer first, before they begin a string.
@export_range(5.0, 60.0, 0.5) var begins_within := 16.0
## How far from you the one behind you stands, metres.
@export_range(2.0, 20.0, 0.1) var behind_at := 6.5
## You run: they head for where you'll be in this many seconds, so one of them is always ahead of you. More = harder to run from.
@export_range(0.0, 1.5, 0.05) var cuts_off := 0.4
## How fast the first one runs round you to get behind you, metres a second (more when you run fast).
@export_range(2.0, 60.0, 0.5) var first_goes_round := 16.0
## How fast the second one does.
@export_range(2.0, 60.0, 0.5) var second_goes_round := 23.0

@export_group("The line")
## You got past one of them: this long (seconds) the first one stays where it is, in line behind the other, before it runs round behind you.
## More = more time to parry them both.
@export_range(0.0, 4.0, 0.05) var first_stays := 1.1
## The same for the second one.
@export_range(0.0, 4.0, 0.05) var second_stays := 0.75
## They're in line when, from where you stand, they're no further apart than this (degrees). More = easier.
@export_range(2.0, 90.0, 1.0) var line_width := 24.0
## ...and neither is further from you than this (metres).
@export_range(4.0, 60.0, 0.5) var line_far := 24.0
## The one you got past turns round and strikes at once (what it answers with: below), so getting past one is always a chance to parry them
## both. Off = its next blow comes when it comes.
@export var strikes_when_passed := true
## The light that goes through them both when your parry does. Off = you only see them open.
@export var through_light := true
## How long that light stays, seconds.
@export_range(0.05, 2.0, 0.05) var through_time := 0.45
## You parry one of them out of line: how far that throws it back, metres.
@export_range(0.0, 15.0, 0.25) var thrown_back := 3.5

@export_group("Their strings")
## The strings they share.
@export var strings: Array[PairString] = []
## The shortest break between the last blow of a string and the next string, seconds.
@export_range(0.0, 5.0, 0.05) var rest_min := 0.35
## The longest.
@export_range(0.0, 5.0, 0.05) var rest_max := 0.8
## The break after they were both open, seconds.
@export_range(0.0, 5.0, 0.05) var rest_after_open := 0.5
## Two blows never land closer together than this, seconds.
@export_range(0.1, 3.0, 0.05) var never_closer := 0.45
## The one you can't see winds up this many times as long.
@export_range(1.0, 4.0, 0.05) var unseen_winds_up := 1.35
## At most this many blows from where you can't see in one string. The next one waits until you look, or doesn't come.
@export_range(0, 10) var unseen_blows := 1
## ...it waits this long for you to look, seconds.
@export_range(0.0, 5.0, 0.05) var waits_for_look := 0.8
## Further from you than this (metres), it uses its move for when you're far.
@export_range(3.0, 40.0, 0.5) var far_from := 9.5
## You higher over it than this (metres) and not about to come down: the same.
@export_range(1.0, 20.0, 0.1) var high_from := 2.6
## The rush: how far past you they stop, metres. Less = nearer to each other, easier to have in line.
@export_range(0.0, 10.0, 0.1) var rush_past := 1.2

@export_group("What they learn")
## You go past the same one this many times in a row: from then on it holds its blow back until the other is behind you again. Go past the
## other one and it forgets. 0 = never.
@export_range(0, 10) var learns_after := 2
## The longest it holds a blow back, seconds.
@export_range(0.0, 5.0, 0.05) var holds_most := 1.3

@export_group("What they answer with")
## What the first one does as you get past it, or as you cut the second one without an opening.
@export var first_answers := &""
## The same for the second one.
@export var second_answers := &""

@export_group("You cut without an opening")
## This many cuts into one that isn't open, and the other one attacks at once. 0 = never.
@export_range(0, 20) var scratches := 2
## ...within this many seconds of each other.
@export_range(0.2, 10.0, 0.1) var scratches_within := 2.0

@export_group("The end of phase 1")
## It ends when the two together have lost this much health.
@export_range(10.0, 2000.0, 10.0, "or_greater") var ends_after := 600.0

@export_group("How it begins")
## They stand with their backs to you until you're this near to them (metres).
@export_range(0.0, 200.0, 1.0) var turn_when_near := 26.0
## Seconds they take to turn round before they come at you.
@export_range(0.0, 5.0, 0.05) var turn_time := 1.1
## After you died they turn round at once as you start again. Off = you walk up to them every time.
@export var turned_after_a_death := true


## (The Lab) What does nothing in a file of one of the two: here the pair says when they attack, how long they rest and where they walk.
const NOT_THEIR_OWN: PackedStringArray = ["rest_min", "rest_max", "circle_speed", "wait_distance", "attack_cost", "take_turns", "turns_within",
	"jumps_floors", "hide_out_of_reach"]


## (The Lab) What only shows with a switch set.
func lab_needs() -> Dictionary:
	return {"through_time": {"through_light": [true]}}
