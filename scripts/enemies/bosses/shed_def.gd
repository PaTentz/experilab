@icon("res://assets/editor_icons/enemy_data.svg")
class_name ShedDef
extends Resource
## How a fighter begins a phase by shedding (PhaseDef.sheds, docs/bosses.md, "The dark phase"): it stops, its hide falls off it in strips, the light of
## the place runs out of the cuts in its wall into its blade, and it's dark. What was under the hide hangs dead off the blade from then on.
## Shed plays it. Nothing hurts you meanwhile, and you can move all the time.

## Off = it's all done at once: no standing still, no hide falling, no light running into it. It's dark and its body hangs dead all the same.
@export var on := true
## Seconds it stands there while it happens. Nothing hurts either of you meanwhile, and your time stands.
@export_range(0.5, 10.0, 0.1) var takes := 4.0

@export_group("The hide")
## Its hide falls off it in strips, and they lie on the floor. Off = it's gone at once.
@export var hide_falls := true
## How many strips fall off it.
@export_range(1, 60) var strips := 18
## How far from it a strip can land, metres.
@export_range(0.5, 10.0, 0.1) var strips_reach := 2.5
## Seconds the strips lie on the floor before they sink into it.
@export_range(0.5, 120.0, 0.5) var strips_stay := 30.0

@export_group("The light")
## The light runs out of each cut in the wall into its blade, one cut after another, and each goes dark. Off = the light just goes out.
@export var light_flows := true
## How bright the light that runs into it is.
@export_range(0.1, 5.0, 0.05) var flow_brightness := 1.5


## The settings that only mean something with a switch on (the Lab shows them only then).
func lab_needs() -> Dictionary:
	var out := {}
	for k: String in ["takes", "hide_falls", "strips", "strips_reach", "strips_stay", "light_flows", "flow_brightness"]:
		out[k] = {"on": [true]}
	for k: String in ["strips", "strips_reach", "strips_stay"]:
		out[k]["hide_falls"] = [true]
	out["flow_brightness"]["light_flows"] = [true]
	return out
