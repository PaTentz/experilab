class_name WeaponStats
extends Resource
## All numbers that define how a gun behaves. One .tres per weapon (and later,
## per weapon part that modifies these).

@export_group("Damage")
@export var damage := 22.0
@export var fire_rate := 10.0           ## shots per second
@export var max_range := 250.0

@export_group("Accuracy")
@export var spread_first := 0.002       ## first shot of a spray
@export var spread_max := 0.012         ## spread once fully ramped
@export var spread_ramp_shots := 6      ## shots to go from first to max
@export var spread_air := 0.008         ## extra spread while airborne

@export_group("Recoil")
@export var recoil_climb := 0.012       ## camera kick up per shot (radians)
@export var recoil_climb_shots := 8     ## shots of full climb before it flattens
@export var recoil_late_climb_scale := 0.35
@export var recoil_wiggle := 0.006      ## sideways drift late in the spray
@export var pattern_reset_time := 0.25  ## stop firing this long and the pattern restarts
@export var shake_per_shot := 0.12
