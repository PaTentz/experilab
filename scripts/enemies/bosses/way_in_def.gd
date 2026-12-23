class_name WayInDef
extends Resource
## How a boss comes into its hall, instead of the 3-2-1 (WayIn plays it, docs/bosses.md, "The way in and its hall"): it cuts a hole in the wall, the piece bursts in, it
## stands there in the light for a moment, then it leaps to its place and the fight is on. You can move all the time; until it lands
## nothing hurts it or you.

## Off = the usual 3-2-1, and it stands in its place from the start.
@export var on := true

@export_group("When")
## Seconds it takes the first time, from the dark until it lands and the fight starts.
@export_range(0.3, 15.0, 0.05) var time_first_try := 3.0
## Seconds it takes when you try again after a death. Less = you're back in the fight sooner.
@export_range(0.2, 15.0, 0.05) var time_after_a_death := 1.0

@export_group("The hole")
## How high the hole it cuts is, metres.
@export_range(3.5, 18.0, 0.1) var height := 13.0
## How wide, metres.
@export_range(1.5, 12.0, 0.1) var width := 5.6
## How bright the light is that falls in behind it. 0 = none.
@export_range(0.0, 60.0, 0.5) var light := 22.0
## How much of that light is left once it's in. 0 = the hole goes dark.
@export_range(0.0, 1.0, 0.01) var light_left := 0.04

@export_group("Feel")
## How much the view shakes as the wall bursts, and as it lands.
@export_range(0.0, 1.0, 0.05) var thud := 0.6
## The sparks where its blade comes through the wall.
@export var sparks: SparkLook
## The stone that flies in as the wall bursts.
@export var stones: SparkLook
## The sound of each of its two cuts.
@export var cut_sound: SoundDef
## The sound of the wall bursting.
@export var burst_sound: SoundDef
## The sound of it landing.
@export var land_sound: SoundDef


## (The Lab) What does nothing with it switched off.
func lab_needs() -> Dictionary:
	var out := {}
	for k: String in ["time_first_try", "time_after_a_death", "height", "width", "light", "light_left", "thud"]:
		out[k] = {"on": [true]}
	return out
