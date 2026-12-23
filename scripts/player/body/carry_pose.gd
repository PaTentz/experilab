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
