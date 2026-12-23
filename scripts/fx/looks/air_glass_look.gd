class_name AirGlassLook
extends Resource
## How the air cracks like glass where you parry (Fx.crack_air; resources/fx/parry/parry_glass.tres). A
## section of the Lab's Hits & kills tab.

## On: a parry (fist or sword) cracks the air like glass in front of you; the shards hang there while the game is frozen, then fall. Off: no glass. The sparks, the ring and the flash of a parry have their own settings.
@export var enabled := true

@export_group("The crack")
## How big the cracked patch is: from its middle to its edge, in metres.
@export_range(0.05, 5.0, 0.05) var size := 0.75
## How far in front of you it appears, in metres. Less = it fills more of your view.
@export_range(0.3, 10.0, 0.05) var distance := 1.3
## How many cracks run out from the middle. More = smaller shards.
@export_range(3, 60, 1) var cracks := 11
## How many times those cracks are crossed on the way out. More = smaller shards.
@export_range(1, 12, 1) var rings := 4
## How long the cracks take to shoot out to the edge, in real seconds (they run while the game is frozen).
@export_range(0.0, 2.0, 0.01) var crack_time := 0.07

@export_group("How it looks")
## How thick the cracks are, in centimetres.
@export_range(0.0, 10.0, 0.1) var line := 0.8
## How brightly the cracks glow.
@export_range(0.0, 20.0, 0.1) var glow := 2.5
## How much each shard shifts what you see through it. 0 = only lines in the air, more = really broken glass.
@export_range(0.0, 0.3, 0.005) var bend := 0.02
## How much colour the shards themselves have. 0 = clear.
@export_range(0.0, 1.0, 0.01) var tint := 0.15
## Off: it has the colour of your parries (Your parries > Parry Color). On: the colour below.
@export var own_color := false
## Its colour, with Own Color on.
@export var color := Color(0.5, 0.95, 1.0)
## How solid the whole effect is. 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0

@export_group("How it falls")
## How long the shards still hang there once the game moves again, in seconds.
@export_range(0.0, 5.0, 0.01) var hang := 0.06
## How fast the shards fly apart (m/s).
@export_range(0.0, 30.0, 0.1) var push := 1.6
## How fast they fly away from you (m/s), out of your view. 0 = they drop right in front of you.
@export_range(0.0, 30.0, 0.1) var away := 2.0
## How fast they turn over.
@export_range(0.0, 50.0, 0.5) var spin := 5.0
## How fast they fall: 1 = normal, 0 = they float.
@export_range(0.0, 5.0, 0.05) var gravity := 1.0
## How long they take to fade away as they fall, in seconds.
@export_range(0.05, 10.0, 0.05) var fall_time := 0.7


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]})
	out["color"] = {enabled = [true], own_color = [true]}
	return out
