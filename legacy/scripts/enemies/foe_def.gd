class_name FoeDef
extends Resource
## One kind of small enemy (one .tres in res://resources/foes/, Inspector-editable). Says
## what it is, how to make one, where the Lab tunes it and how the roaming encounters use
## it; everything else (online copies, the encounter director, the Lab) asks this instead of
## naming kinds. A new kind = its script (extends Critter, or a scene with the same online
## part, like the turret), a FoeDef, and a line at the END of Foes.all().

## Stable: the node's own `kind` ("rusher"); its group is this + "s". Never reuse.
@export var id := &""
## How one is made: a script (the Critter kinds) or a scene (the turret). Scene wins if both.
@export var kind_script: Script
@export var scene: PackedScene

@export_group("Lab")
@export var lab_section := ""             ## its knobs' section ("Chargers")
@export var lab_tab := "Enemies"          ## the Lab tab that section sits in

@export_group("Encounters")
## What the encounter pools and set pieces call it ("charger"). Empty: never sent.
@export var encounter_name := ""
## Which spots it fits: "ground" (walkers), "roof" (snipers, mortars), "air" (floaters).
@export var slots := PackedStringArray()
## Sent as a whole group instead of one: this script makes the group, and the group makes its
## members (the hunter pack). Empty: sent one at a time.
@export var group_script: Script
@export var group_lab_section := ""       ## that group's own Lab section ("Hunter packs")


## A new one, not in the tree yet.
func make() -> Node3D:
	if scene != null:
		return scene.instantiate() as Node3D
	return kind_script.new() as Node3D if kind_script != null else null


## A new group of them (group_script), or null if it's sent one at a time.
func make_group() -> Node3D:
	return group_script.new() as Node3D if group_script != null else null
