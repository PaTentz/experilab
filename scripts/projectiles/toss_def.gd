@tool
class_name TossDef
extends ShotDef
## Something you toss up instead of firing it (the pistol's unfired bullet: resources/weapons/pistol/
## tossed_bullet_shot.tres). It harms nobody by itself and is gone when it lands. Hit it in the air with any weapon and
## it ignites: `ignites` flies from there at the enemy nearest your crosshair (Shot.set_off).

## What flies out of it when you hit it (a shot file).
@export var ignites: ShotDef

@export_group("Look")
## How big it is. 1 = as it's made (about 20 cm long). How close you have to hit is another setting.
@export_range(0.1, 10.0, 0.05) var look_size := 1.0
## How fast it tumbles end over end, degrees per second. 0 = it doesn't.
@export_range(0.0, 3600.0, 10.0) var tumble := 900.0

@export_group("Flight")
## How fast it goes up, in m/s. More = higher, and longer in the air.
@export_range(0.0, 40.0, 0.25) var toss_up := 7.5
## How much of your own speed it takes along. 1 = all of it, so it stays in front of you while you run; 0 = none.
@export_range(0.0, 1.0, 0.05) var toss_carry := 1.0

@export_group("Shot in the air")
## How far from the bullet it looks for an enemy to fly at, in metres. With none in sight it flies where you look.
@export_range(0.0, 300.0, 1.0) var find_range := 80.0
## On = it goes for the enemy's weak spot: its head, or a part marked as one. Off = the middle of the body.
@export var weak_aim := true
## How long the game freezes when you hit a bullet in the air, in seconds. 0 = no freeze.
@export_range(0.0, 0.5, 0.01) var hit_freeze := 0.05

@export_group("Chain")
## How far it can jump to another bullet you have in the air, in metres. It goes through all of them, the nearest first, and only then at the enemy. 0 = it never does.
@export_range(0.0, 100.0, 1.0) var chain_range := 40.0
## Extra damage for every bullet it bounces off, next to the burning bullet's own. 1 = as much again each time: two bullets do double, three do triple. 0 = no extra.
@export_range(0.0, 5.0, 0.05) var chain_damage := 1.0
## How long the game freezes at every bounce, in seconds. 0 = no freeze.
@export_range(0.0, 0.5, 0.01) var chain_freeze := 0.03
