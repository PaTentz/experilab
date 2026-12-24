@tool
class_name VolleyDef
extends Resource
## How an enemy fires (docs/projectiles.md): which projectile (a ShotDef), how many, in what
## shape (a fan, a ring, a wall with a gap, a hoop, rain from above...), aimed how, and how
## often it repeats (a turn each time makes spirals). A move fires its volleys from its
## animation: shoot(0) fires its first, shoot(1) its second. Make a new pattern = a new file in
## res://resources/enemies/volleys/.

# What `aim` and `shape` mean, in the same order as their lists.
enum Aim { AT_YOU, LEAD_YOU, FACING, ANY_WAY, UP, RAIN_ON_YOU, RAIN_ON_SPOTS }
enum Shape { SINGLE, FAN, RING, CONE, SPHERE, LINE, GRID, HOOP }

const WITH_GAPS: Array[int] = [Shape.FAN, Shape.RING, Shape.LINE, Shape.GRID, Shape.HOOP]   ## the shapes that can have holes to slip through

## The projectile it fires.
@export var shot: ShotDef

@export_group("Aim")
## Where it goes: at you, where you'll be (it leads you), the way the enemy faces, any way,
## straight up, raining down on you from above, or raining down on the arena's drop spots.
@export_enum("At you", "Lead you", "Facing", "Random", "Up", "Rain on you", "Rain on drop spots") var aim := 0
## Lead you: how much of your way up or down it counts in, in metres a second. 4 = it mostly sees you running, so
## jumping and climbing throws it off; more = it leads you in the air too.
@export_range(0.0, 100.0, 1.0) var lead_up := 4.0
## At you, or leading you: how high over your feet it aims, in metres. 0.9 = your middle; 1.25 = high enough to slide under.
@export_range(0.0, 3.0, 0.05) var aim_up := 0.9
## It flies level, at the height it starts, however high or low you are. Off = it goes up or down at you.
@export var level := false
## You're nearer than where its shots start (a cut that leaves the end of a blade): on = they fly on past you, the way it
## faces; off = they turn back at you.
@export var past_you := false
## Not fired while this many of its shots are still on their way to you. 0 = no limit. Less = never more at once than you
## can read.
@export_range(0, 20) var most_coming := 0
## Rain: how high above the floor the drops start, in metres.
@export_range(2.0, 60.0, 0.5) var rain_height := 14.0
## Rain: seconds a mark shows on the floor where each drop will land before it falls. More =
## fairer, easier to step out of.
@export_range(0.0, 5.0, 0.05) var warn_time := 0.8

## They start on the floor under it, not from its weapon or its chest: for what runs along the floor or opens on it.
@export var from_floor := false

@export_group("Shape")
## The shape one burst makes:
## Single: one. Fan: spread side to side. Ring: all round, a full circle. Cone: scattered at
## random inside a cone. Sphere: every way at once, up and down too. Line: a row side by side,
## all flying the same way. Grid: rows of them, a wall flying at you. Hoop: a circle flying at
## you (stay in the middle).
@export_enum("Single", "Fan", "Ring", "Cone", "Sphere", "Line", "Grid", "Hoop") var shape := 0
## How many in one burst (a grid: how many across). Rain: how many drops.
@export_range(1, 200, 1, "or_greater") var count := 1
## Fan and cone: how wide, in degrees.
@export_range(0.0, 360.0, 1.0) var spread := 40.0
## Line, grid and hoop: how wide, in metres (the hoop: across). Rain on you: how wide the area
## the drops land in.
@export_range(0.0, 60.0, 0.1) var width := 8.0
## Grid: how many rows high.
@export_range(1, 20) var rows := 3
## Ring: tipped up by this many degrees (0 = flat round the enemy; 90 = standing up, going
## over and under you).
@export_range(0.0, 90.0, 1.0) var tilt := 0.0
## Gaps in the shape (fan, ring, line, grid, hoop): this many holes to slip through...
@export_range(0, 10) var gaps := 0
## ...each this many places wide (a grid: whole columns).
@export_range(1, 20) var gap_width := 2
## Layers: the same burst fired this many times at once, each a bit slower (rings inside rings).
@export_range(1, 10) var layers := 1
## Layers: each one this much slower than the one before (0.15 = 15% slower).
@export_range(0.0, 0.9, 0.01) var layer_slow := 0.15
## Each projectile's speed varies at random by up to this much (0.3 = up to 30% slower): a
## burst that spreads out as it flies.
@export_range(0.0, 0.9, 0.01) var speed_jitter := 0.0

@export_group("Repeat")
## Bursts in a row (1 = just one).
@export_range(1, 200, 1, "or_greater") var repeats := 1
## Seconds between bursts.
@export_range(0.01, 5.0, 0.01) var every := 0.15
## Each burst turned this many degrees from the last one: rings that turn make spirals.
@export_range(-180.0, 180.0, 0.5) var turn := 0.0
## Each burst aimed again at you (off: they all go where the first one went).
@export var re_aim := true
## The volley stops if its move is cut short (you made it flinch, knocked it down, broke its posture): a reason
## to interrupt it. Off: it keeps firing.
@export var stops_with_move := true

@export_group("With it")
## Other volleys fired at the same moment from the same place (a ring and an aimed burst at once).
@export_custom(PROPERTY_HINT_TYPE_STRING, "24/17:VolleyDef") var also: Array = []   # (not Array[VolleyDef]: a script naming itself leaks at exit)


## It comes down from above (VolleyRain).
func rains() -> bool:
	return aim >= Aim.RAIN_ON_YOU


## Its settings that only work with one aim or shape, or with more than one layer or burst: the Lab shows them only then.
func lab_needs() -> Dictionary:
	var rain := [Aim.RAIN_ON_YOU, Aim.RAIN_ON_SPOTS]
	var again := {"repeats": [LabKnobs.MORE_THAN_ONE]}
	return {"lead_up": {"aim": [Aim.LEAD_YOU]}, "aim_up": {"aim": [Aim.AT_YOU, Aim.LEAD_YOU]}, "rain_height": {"aim": rain}, "warn_time": {"aim": rain},
		"spread": {"shape": [Shape.FAN, Shape.CONE]}, "rows": {"shape": [Shape.GRID]}, "tilt": {"shape": [Shape.RING]}, "gaps": {"shape": WITH_GAPS}, "gap_width": {"shape": WITH_GAPS},
		"width": {LabKnobs.ANY: [{"shape": [Shape.LINE, Shape.GRID, Shape.HOOP]}, {"aim": rain}]}, "layer_slow": {"layers": [LabKnobs.MORE_THAN_ONE]},
		"from_floor": {"aim": [Aim.AT_YOU, Aim.LEAD_YOU, Aim.FACING, Aim.ANY_WAY, Aim.UP]}, "every": again, "turn": again, "re_aim": again}


## Its shots' leftovers read ahead (ShotDef.warm), and those of the volleys fired with it.
func warm(depth := 0) -> void:
	if depth > 4:
		return
	if shot != null:
		shot.warm(depth + 1)
	for v: Variant in also:
		if v is VolleyDef:
			(v as VolleyDef).warm(depth + 1)
