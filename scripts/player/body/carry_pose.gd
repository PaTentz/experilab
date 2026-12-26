class_name CarryPose
extends Resource
## How he carries a kind of weapon, as others see him (resources/player/carry/; a weapon picks one: WeaponDef, "carry"). Where
## the weapon is; his hands go to it by themselves, to the HandHolds in the weapon's own scene (WholeBody).
## Places are in metres of a man 1.8 m tall, from the middle between his shoulders: +X his right, +Y up, -Z ahead.

@export var aims := true   ## it points where he looks and goes up and down with his eyes (a gun). Off: it's held as "points" says (a blade)
@export var left_leads := false   ## his left hand is the one that carries it: the places below are where that one is (a bow; the right one is on its string)
@export var grip := Vector3(0.12, -0.12, -0.32)   ## where his right hand holds it
@export var grip_aimed := Vector3(0.05, 0.02, -0.34)   ## the same while he looks down its sights
@export var grip_fast := Vector3(0.12, -0.12, -0.32)   ## the same at full speed
@export var points := Vector3(0.2, -0.3, 0.93)   ## (not aiming) the way the weapon points
@export var points_fast := Vector3(0.25, -0.12, 0.96)   ## the same at full speed
@export var edge := Vector3(0.0, -1.0, -0.3)   ## (not aiming) the way its edge, or its top, faces
@export_range(-90.0, 90.0, 1.0) var chest_turn := 25.0   ## how far his chest turns to the right, away from what he aims at (degrees); below 0: his right shoulder forward
@export var elbow_right := Vector3(0.55, -0.8, 0.35)   ## the way his right elbow points
@export var elbow_left := Vector3(-0.45, -0.9, 0.15)   ## the way his left elbow points
@export_range(0.0, 0.3, 0.005) var kick := 0.05   ## how far a shot pushes it back (metres)
@export_range(0.0, 60.0, 1.0) var kick_up := 6.0   ## how far a shot throws its muzzle up (degrees)

## A gun in one hand, on Keres: she carries it down by her side, throws it up at the crosshair to shoot or charge, and lets it down again (KeresFigure).
@export_group("Down by her side")
@export var hangs := false   ## on: she carries it like that. Off: it points where she looks all the time, and the rest of these do nothing
@export var low := Vector3(0.17, -0.50, -0.16)   ## where her hand is as she carries it, from her shoulder (metres)
@export_range(0.0, 1.0, 0.01) var low_swings := 0.57   ## how much that arm swings with her steps as she runs, next to an empty one (1 = as far; 0 = it hangs still)
@export_range(0.0, 0.4, 0.01) var low_aside := 0.16   ## how much further out to her side that arm swings as she runs than an empty one (metres). More: the gun stays clear of her leg
@export_range(0.3, 0.75, 0.01) var reach := 0.66   ## how far from her shoulder she holds it as she shoots (metres). More: a straighter arm
@export_range(0.0, 5.0, 0.1) var stays_up := 0.9   ## seconds it stays up after a shot
@export_range(0.0, 0.5, 0.01) var goes_up := 0.06   ## seconds it takes up as she charges a shot. (A shot itself has it up at once.)
@export_range(0.0, 2.0, 0.05) var goes_down := 0.4   ## seconds it takes down again
@export_range(0.0, 60.0, 1.0) var kick_arm := 32.0   ## how far a shot throws her whole arm up (degrees)
@export_range(0.0, 90.0, 1.0) var kick_gun := 40.0   ## ...and the gun's muzzle (degrees)
