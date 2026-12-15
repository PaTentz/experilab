@tool
class_name StreakDef
extends Resource
## How a gun's shot LOOKS on its way and where it lands (the shot itself lands at once: this never
## changes what you hit). One per gun (WeaponDef.streak, resources/weapons/streaks/), in the Lab's
## Weapons tab, with its gun. Fx.streak draws it.

@export_group("Bullet")
## The bullet's colour.
@export var color := Color(1.0, 0.92, 0.45)
## Its colour after a perfect reload, while your shots hit harder.
@export var boosted_color := Color(1.0, 0.55, 0.15)
## How solid the bullet and its trail are: 1 = solid, 0.5 = you see the enemy through them, 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0
## How long the bullet takes to appear, in seconds. A little (0.02) clears the view right in front of your gun. 0 = at once.
@export_range(0.0, 0.5, 0.01) var fade_in := 0.0
## How long its line hangs in the air and fades out after it lands, in seconds. 0 = it's gone as it lands.
@export_range(0.0, 3.0, 0.05) var fade_out := 0.0
## How thick it is: 1 = 3.5 cm. More = fat, easy to see; less = a hair.
@export_range(0.1, 20.0, 0.1) var width := 1.0
## How long it is, in metres. Short = a pellet, long = a laser. 0 = no bullet: a line over the whole way at once, like a beam.
@export_range(0.0, 60.0, 0.5) var length := 5.0
## How fast you see it fly, metres per second. Less = you can follow it with your eyes, more = a flash. The hit is instant whatever you set. (Not for a beam.)
@export_range(20.0, 1500.0, 5.0) var speed := 260.0
## A beam (length 0) only: how many seconds the line hangs in the air as it thins out.
@export_range(0.01, 2.0, 0.01) var beam_time := 0.07
## Thicker the more you charge it (the rail).
@export var by_charge := false

@export_group("Flash at the gun's tip")
## The colour of the flash at the gun's tip when it fires (and of its light on what's near).
@export var flash_color := Color(1.0, 0.9, 0.4)
## How big the flash at the gun's tip is: 1 = normal, 0.5 = half. Less = it covers less of what you aim at.
@export_range(0.1, 4.0, 0.05) var flash_size := 1.0
## How much the flash is a star of spikes instead of round: 0 = round, 1 = all spikes (a different turn every shot).
@export_range(0.0, 1.0, 0.05) var flash_spikes := 0.7
## How solid the flash at the gun's tip is, and how strong its light. Less = it covers less of what you aim at, 0 = none.
@export_range(0.0, 1.0, 0.05) var flash_opacity := 1.0
## How long that flash takes to appear, in seconds. 0 = at once.
@export_range(0.0, 0.3, 0.01) var flash_fade_in := 0.0
## How long that flash takes to fade out, in seconds. 0 = it just blinks off; more = it glows away.
@export_range(0.0, 1.0, 0.01) var flash_fade_out := 0.0

@export_group("Trail")
## How many seconds of its way the faint trail behind it covers. More = long lines in the air, 0 = no trail. (Not for a beam.)
@export_range(0.0, 1.0, 0.01) var trail_time := 0.06
## How thick the trail is, compared with the bullet (1 = the same).
@export_range(0.05, 3.0, 0.05) var trail_width := 0.5
## How solid the trail looks: 0 = invisible, 1 = as solid as the bullet.
@export_range(0.0, 1.0, 0.05) var trail_strength := 0.35

@export_group("Where it lands")
## How big the flash is on an enemy it hits. 0 = none.
@export_range(0.0, 8.0, 0.1) var hit_size := 1.5
## The colour of that flash.
@export var hit_color := Color(1.0, 0.85, 0.4)
## How solid the flash is, on enemies and walls. Less = you see what you're hitting, 0 = gone.
@export_range(0.0, 1.0, 0.05) var hit_opacity := 1.0
## How big the flash is on a wall or the floor. 0 = none.
@export_range(0.0, 8.0, 0.1) var wall_size := 1.0


## The colour of a hit's flash, as solid as it's set.
func hit_look() -> Color:
	return Color(hit_color, hit_color.a * hit_opacity)
