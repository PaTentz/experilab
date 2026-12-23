class_name BurstLook
extends Resource
## A small burst (Fx.kill_burst): a white flash, a ring, their light and some sparks. The heal flask's,
## lava burning you, cover breaking (resources/fx/bursts/): one file each, its own sections of the Lab.

## How big the white flash is (1 = 3 metres across). 0 = none.
@export_range(0.0, 20.0, 0.1) var flash_size := 1.0
## How solid the flash, the ring and their light are. 0 = gone.
@export_range(0.0, 1.0, 0.05) var flash_opacity := 1.0
## How long they take to fade out: 1 = as normal (about 0.3 seconds), 2 = twice as long.
@export_range(0.1, 20.0, 0.1) var flash_fade_out := 1.0
## How strongly it lights up the place around it (1 = normal, 0 = not at all).
@export_range(0.0, 30.0, 0.1) var light := 1.0
## How far the ring goes (1 = 4 metres). 0 = no ring.
@export_range(0.0, 20.0, 0.1) var ring_size := 1.0
## How wide that ring is, as a share of its size: 0.02 = a thin line, 1 = filled to the middle.
@export_range(0.01, 1.0, 0.01) var ring_width := 0.15
## Its sparks (a section of their own in the Lab).
@export var sparks: SparkLook

## What of another section it needs to do anything at all (LabKnobs lab_needs); set by who puts it in the Lab.
var only_with := {}


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, only_with, ["sparks"]) if not only_with.is_empty() else {}
