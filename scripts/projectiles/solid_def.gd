@tool
class_name SolidDef
extends Resource
## Something solid that comes out of the floor or the wall where a shot lands (ShotDef.raises; docs/projectiles.md, "What a shot leaves"): a pillar, a
## wall you can run along, a ledge. A mark shows where, then it comes up (whoever stands there goes up with it), stays a while and sinks back. It
## never hurts. It stops shots and beams like any wall. A new one = a new file in resources/enemies/solids/.

## Its colour.
@export var color := Color(0.32, 0.3, 0.3)
## How wide it is across the shot's way, in metres. Out of a wall: how thick.
@export_range(0.1, 60.0, 0.1, "or_greater") var wide := 1.6
## How high it comes up, in metres: less when there's a roof, so you have room on it. Out of a wall: how far out.
@export_range(0.1, 60.0, 0.1, "or_greater") var high := 3.0
## How long it is along the shot's way, in metres. Out of a wall: how long, level along it.
@export_range(0.1, 60.0, 0.1, "or_greater") var long := 1.6
## Seconds a mark shows where it will come.
@export_range(0.0, 5.0, 0.05) var warn_time := 0.5
## Seconds it takes to come out. Less = it throws you up harder.
@export_range(0.05, 5.0, 0.05) var rises_in := 0.35
## Seconds it stays.
@export_range(0.2, 120.0, 0.1) var stays := 6.0
## Seconds it takes to sink back.
@export_range(0.05, 5.0, 0.05) var sinks_in := 0.6
