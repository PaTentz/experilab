class_name LastActDef
extends Resource
## How a fighter ends a phase (PhaseDef.last_act) in a hall with a floor that can come loose (LooseFloor): it goes limp, cuts all the way
## round the hall, comes down in the middle, the whole floor goes down with you both on it, and the fight goes on there (LastAct plays it,
## docs/bosses.md, "Breaking the floor"). Nothing hurts you meanwhile, and you can move all the time.

## Off = you're both down there at once.
@export var on := true

@export_group("When")
## Seconds it hangs limp on its blade first. More = a longer breath before it goes.
@export_range(0.0, 5.0, 0.05) var limp_for := 0.7
## Seconds its leap to the wall takes.
@export_range(0.05, 2.0, 0.05) var leap_for := 0.3
## Seconds it takes to cut once round the whole hall. Less = faster than you can follow.
@export_range(0.3, 10.0, 0.05) var round_for := 2.3
## Seconds its last leap takes, from the wall to the middle: the loose floor hangs that long.
@export_range(0.1, 3.0, 0.05) var down_for := 0.65
## Seconds the floor goes down before it starts to get dark.
@export_range(0.0, 10.0, 0.05) var fall_for := 1.0
## Seconds until it's all dark.
@export_range(0.05, 5.0, 0.05) var dark_for := 0.8
## Seconds until you see again. Nothing hurts you before that, and it waits till then.
@export_range(0.05, 5.0, 0.05) var light_for := 0.7

@export_group("The floor")
## How far the floor drops when it's cut loose, metres, before it hangs.
@export_range(0.0, 2.0, 0.05) var drop := 0.35
## Bits of stone that fly out of the cut as it goes.
@export var rubble: SparkLook

@export_group("Feel")
## How much the view shakes while it cuts. 0 = not at all.
@export_range(0.0, 1.0, 0.05) var rumble := 0.25
## How much it shakes as the floor drops, and as it goes down.
@export_range(0.0, 1.0, 0.05) var thud := 0.6
## The bits its blade throws up as it cuts.
@export var sparks: SparkLook
## The stone it throws up behind it as it cuts.
@export var stones: SparkLook
## How bright the pale light on its blade is while it cuts and goes down: you see where it is, and it lights the floor. 0 = none.
@export_range(0.0, 20.0, 0.1) var glow := 5.0
## The sound as the body goes limp.
@export var limp_sound: SoundDef
## The sound of it cutting round the hall.
@export var cut_sound: SoundDef
## The sound of the floor coming loose.
@export var drop_sound: SoundDef
## The sound of the floor going down.
@export var break_sound: SoundDef


## (The Lab) What does nothing with it switched off.
func lab_needs() -> Dictionary:
	var out := {}
	for k: String in ["limp_for", "leap_for", "round_for", "down_for", "fall_for", "dark_for", "light_for", "drop", "rumble", "thud", "glow"]:
		out[k] = {"on": [true]}
	return out
