class_name DeadBodyLook
extends Resource
## An enemy that stays when it dies, and what your hits do to it then (DeadBody; KillLook.body): each hit throws blood, what you hit comes
## off, then it's opened up, and the last hit is the big splatter. Each enemy has its own: its section "Dead body" of the Lab.

## On: it goes limp and stays when it dies, and you can go on hitting it until it bursts. Off: it dies as it did before (its other kill settings come back).
@export var enabled := true

@export_group("How long it stays")
## How long it lies there before it sinks into its blood, in seconds, counted from your last hit on it. More = more bodies around.
@export_range(0.5, 120.0, 0.5) var stay_time := 15.0
## How long the sinking takes, in seconds.
@export_range(0.1, 20.0, 0.1) var sink_time := 3.0

@export_group("Hitting it")
## How many hits until it's opened up: its skin gone, its ribs and guts out. A hit is a pistol shot, a cut, a punch; a weaker one (a rifle bullet) counts for less.
@export_range(1.0, 50.0, 1.0) var hits_to_open := 3.0
## How many hits until the last one: it bursts and only a stain is left. More = you can play with it longer.
@export_range(1.0, 100.0, 1.0) var hits_to_burst := 8.0
## How much damage from shots one part of it takes before it comes off (an arm, a leg, the head). 10 = one pistol shot, 0 = the first bullet.
@export_range(0.0, 200.0, 1.0) var part_off_damage := 10.0
## How hard a shot jerks what it hits (m/s). 0 = it doesn't move.
@export_range(0.0, 60.0, 0.5) var shot_push := 7.0
## How hard a cut knocks what it cuts apart, the way the blade goes (m/s). 0 = the halves only come away from each other (Cut Part Speed). (The cut that kills it has its own: Sword kill.)
@export_range(0.0, 60.0, 0.5) var cut_push := 5.0
## How fast the two halves of what you cut come away from each other (m/s), so you see into it. 0 = only Cut Push moves them.
@export_range(0.0, 30.0, 0.1) var cut_part_speed := 1.0
## How much a cut makes the half that comes off turn over. 0 = not at all.
@export_range(0.0, 30.0, 0.1) var cut_tumble := 2.6
## How brightly the edge of a cut glows right after it. 0 = no glow, only the meat.
@export_range(0.0, 20.0, 0.1) var cut_glow := 2.2
## The colour of that glow. Dark is best: bright red means "only dodge".
@export var cut_glow_color := Color(0.55, 0.03, 0.015)
## How long that glow takes to go, in seconds.
@export_range(0.05, 30.0, 0.05) var cut_cool_time := 1.6
## The colour of the meat you see where it's cut.
@export var inside_color := Color(0.22, 0.008, 0.01)
## How fast a punch sends the dead body flying, the way you look (m/s). (The punch that kills it has its own: Punch kill.)
@export_range(0.0, 100.0, 0.5) var punch_speed := 20.0
## How fast an explosion throws its torn parts (m/s).
@export_range(0.0, 100.0, 0.5) var blast_speed := 16.0
## How fast a ground slam throws it up (m/s).
@export_range(0.0, 60.0, 0.5) var slam_speed := 9.0
## How hard it has to hit a wall or the floor to splat there (m/s lost in the hit): that opens it up, and once it's open it bursts. More = it only bounces.
@export_range(1.0, 100.0, 0.5) var splat_at := 13.0
## How fast it falls: 1 = like a thrown stone, 2 = twice as heavy.
@export_range(0.1, 6.0, 0.1) var gravity := 2.0
## How much it bounces off the floor and the walls. 0 = it drops and lies there, 0.8 = it hops on and on, each time a bit lower.
@export_range(0.0, 1.0, 0.01) var bounce := 0.0

@export_group("Blood")
## How much blood every hit throws: 1 = as it comes, 2 = twice as much, 0 = no blood at all, no stains either. (How many drops fit in the air at once: Hits & kills > When you kill, Max Blood Drops.) What colour it is: in its Blood, the same as alive (and one that has none alive has none dead).
@export_range(0.0, 5.0, 0.1) var blood := 1.0
## How much more blood each hit throws than the one before: 0.15 = 15% more every time, 0 = always the same.
@export_range(0.0, 1.0, 0.01) var more_each_hit := 0.15
## How wide the pool under it gets, in metres. 0 = none.
@export_range(0.0, 12.0, 0.1) var pool_size := 3.2
## How wide the stain is where it bursts, in metres (on a wall it splats on: a bit less; where a loose part hits: a third). 0 = none.
@export_range(0.0, 15.0, 0.1) var splash_size := 4.5

@export_group("The last hit")
## How many lumps of meat fly when it bursts. 0 = only blood.
@export_range(0, 60) var lumps := 16
## How fast those lumps fly (m/s).
@export_range(0.0, 60.0, 0.5) var lump_speed := 9.0
## How long they lie there before they shrink away, in seconds.
@export_range(0.1, 60.0, 0.1) var lump_time := 3.0

@export_group("In the open")
## With nothing to hit: it bursts in the air once it's this far from where you last hit it, in metres.
@export_range(5.0, 500.0, 1.0) var farthest := 60.0
## The same by time: it bursts after this many seconds of touching nothing (thrown off the map).
@export_range(0.5, 30.0, 0.1) var longest_fall := 4.0
## There are too many dead bodies (Lab > Hits & kills > When you kill, Max Dead Bodies) and all of them still fly. On: this one flies on, and the first that comes to rest sinks away. Off: the oldest bursts in the air.
@export var flies_out := false

@export_group("Its body")
## What its torn ends, its guts and its lumps are made of. Empty = the same as its skin (a skin that is a picture of its own body, laid out on it, has to say it here).
@export var gore: Material
## Parts that go out or disappear when it dies, by name (* = anything): lit eyes, thin strands.
@export var leaves_out := PackedStringArray()
## What it looks like opened up: the part's name -> the mesh put in its place.
@export var opened: Dictionary[String, Mesh] = {}
## The part its guts hang out of once it's open ("" = none).
@export var guts_from := ""


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]}, ["gore", "leaves_out", "opened", "guts_from"])   # (these are set in its file, not in the Lab)
	for setting: String in ["cut_glow_color", "cut_cool_time"]:
		out[setting]["cut_glow"] = [LabKnobs.SOME]
	for setting: String in ["more_each_hit", "pool_size", "splash_size"]:
		out[setting]["blood"] = [LabKnobs.SOME]
	for setting: String in ["pool_size", "splash_size"]:
		out[setting]["FX/blood_marks"] = [true]
	return out
