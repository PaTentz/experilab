class_name EndlessRules
extends Node
## The numbers of the endless mode (the node "Rules" in its arena): in the Lab, Enemies > Endless mode. Who comes is the plan's (WavePlan).

## Who comes, from which wave, and what each costs.
@export var plan: WavePlan

@export_group("How hard")
@export_range(1, 50, 1, "or_greater") var start_at := 1                     ## the wave you start at, to try a later one. Above 1 it's practice: your best wave isn't saved
@export_range(1.0, 60.0, 0.5, "or_greater") var points_first := 6.0         ## the first wave's points: enemies are bought with them (a Rawhide costs 3, a Headsman 8). More: it starts with more enemies
@export_range(0.0, 20.0, 0.1, "or_greater") var points_more := 4.0          ## each wave has this many points more than the one before. More: it gets hard sooner
@export_range(0.0, 2.0, 0.01, "or_greater") var points_faster := 0.17       ## how much that itself grows the further you get. More: late waves get much bigger. 0: each wave grows by the same
@export_range(0.0, 2.0, 0.05, "or_greater") var more_per_friend := 1.0      ## online: how many more enemies come for each friend who plays with you. 1 = as many again as you get alone (two of you: twice as many), 0.5 = half as many, 0 = none more
@export_range(1, 60, 1, "or_greater") var most_alive := 30                  ## at most this many enemies at the same time; the rest of the wave waits till some are dead
@export var full_health := true                                             ## you have all your health and dashes back as each wave starts

@export_group("Coming in")
@export_range(1, 10) var together := 3                                      ## how many come in at once. More: the wave is all there sooner
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var come_every := 1.5      ## seconds between them and the next ones
@export var show_sign := true                                               ## a light shows where each enemy is about to come in
@export_range(0.0, 5.0, 0.05, "or_greater", "suffix:s") var sign_time := 1.0       ## seconds from that light till the enemy is there. More: more time to get ready
@export_range(0.0, 5.0, 0.05, "or_greater", "suffix:s") var first_rest := 0.4      ## seconds an enemy that just came in waits before its first attack
@export_range(0.0, 40.0, 0.5, "or_greater", "suffix:m") var away_from_you := 12.0  ## no enemy comes in nearer to you than this

@export_group("The place changes")
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var breath := 1.5          ## seconds from the last kill till the place starts to change
@export_range(0.1, 10.0, 0.1, "or_greater", "suffix:s") var goes_in := 1.0         ## seconds the old blocks take to go. Less: they're faster
@export_range(0.1, 10.0, 0.1, "or_greater", "suffix:s") var comes_in := 1.5        ## seconds the new blocks take to come. Less: they're faster, and throw you up harder

@export_group("While you fight")
@export var parts_move := false                                             ## parts that keep moving during a wave are there too (rust-coloured): lifts, hanging columns, ledges that come and go, a beam that turns. Off: only what stands still
@export_range(0.1, 4.0, 0.05, "or_greater") var parts_speed := 1.0          ## how fast they move (2 = twice as fast)

var lab_section := "Endless mode"   ## in the Lab (LabKnobs)
var lab_tab := "Enemies"


func _init() -> void:
	LabKnobs.join(self)


func lab_needs() -> Dictionary:
	return {"parts_speed": {"parts_move": [true]}}


## How fast the parts that move do so in the next wave (0: there are none).
func moves() -> float:
	return parts_speed if parts_move else 0.0


## The points wave `n` has, for this many of you.
func points(n: int, players := 1) -> float:
	return (points_first + points_more * (n - 1) + points_faster * (n - 1) * (n - 1)) * (1.0 + more_per_friend * (players - 1))
