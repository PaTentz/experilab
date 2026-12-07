class_name WeaponStats
extends Resource
## All numbers that define how a gun behaves. One .tres per weapon (and later,
## per weapon part that modifies these).

@export_group("Damage")
@export var damage := 22.0
@export var fire_rate := 10.0           ## shots per second
@export var max_range := 250.0

@export_group("Pellets")
@export var pellets := 1                ## bullets per shot (a shotgun fires a cone of them)
@export var falloff_start := 0.0        ## metres: full damage up to here (0 = no falloff)
@export var falloff_end := 0.0          ## metres: damage is down to falloff_min_mult from here on
@export var falloff_min_mult := 1.0

@export_group("Accuracy")
@export var spread_first := 0.002       ## first shot of a spray
@export var spread_max := 0.012         ## spread once fully ramped
@export var spread_ramp_shots := 6      ## shots to go from first to max
@export var spread_air := 0.008         ## extra spread while airborne

@export_group("Stance Spread")
@export var spread_move := 0.02         ## extra spread when moving at full run speed (less when slower)
@export var spread_crouch_mult := 0.6  ## crouched and slow: spread multiplied by this
@export var spread_recover := 9.0      ## how fast spread follows your stance (higher = snappier)

@export_group("Crosshair")
@export_enum("cross", "circle", "dot") var crosshair := 0   ## cross: gap = spread. circle: the cone itself (shotguns). dot: tiny, for precise guns

@export_group("Recoil")
@export var recoil_climb := 0.012       ## camera kick up per shot (radians)
@export var recoil_climb_shots := 8     ## shots of full climb before it flattens
@export var recoil_late_climb_scale := 0.35
@export var recoil_wiggle := 0.006      ## sideways drift late in the spray
@export var pattern_reset_time := 0.25  ## stop firing this long and the pattern restarts
@export var shake_per_shot := 0.12

@export_group("Aim (ADS)")
@export var ads_enabled := true         ## right mouse to aim down sights (off = hip-fire only)
@export var ads_time := 0.12            ## seconds to fully raise / lower
@export var ads_zoom := 0.72            ## FOV multiplier when fully aimed
@export var ads_spread_mult := 0.35
@export var ads_recoil_mult := 0.7
@export var ads_move_mult := 0.6        ## ground speed multiplier while aimed
@export var ads_sens_mult := 1.0        ## extra aimed-sensitivity for this gun, on top of zoom matching + the Settings slider (1 = none)

@export_group("Magazine")
@export var magazine_enabled := true    ## off = infinite ammo, no reloads
@export var magazine_size := 30
@export var reload_time := 1.4
@export var auto_reload := true         ## trying to fire on empty starts a reload

@export_group("Active Reload")
@export var active_reload_enabled := true ## press reload again inside the sweet spot
@export var perfect_start := 0.35       ## sweet spot start, as a fraction of the reload bar
@export var perfect_width := 0.12
@export var jam_slowdown := 1.6         ## missing the sweet spot makes the rest of the reload this much slower
@export var perfect_damage_mult := 1.3
@export var perfect_buff_time := 4.0

@export_group("Blast Jump")
@export var blast_jump := 0.0           ## look down and fire: the blast launches you (m/s up, 0 = off)
@export var blast_jump_angle := 40.0    ## how far below level you must aim (degrees) for the blast to lift you
@export var blast_jump_push := 0.6      ## sideways shove from an angled shot, as a fraction of the lift
@export var blast_jumps_in_air := 2     ## launches per airtime (landing refills them)

@export_group("Charge")
@export var charge_time := 0.0          ## hold fire this long for a full charge, release to shoot (0 = normal trigger)
@export var charge_min := 0.3           ## damage of an instant (uncharged) release, as a fraction of full
@export var charge_spread_mult := 0.15  ## spread at full charge (charging steadies your aim, the crosshair closes)
@export var pierce := 0                 ## a FULL charge goes through this many targets (walls still stop it)
@export var ads_scope := false          ## fully aimed: the gun hides and a scope frames the view

@export_group("Point Blank")
@export var close_range := 0.0          ## metres: pellets landing this close hit harder (0 = off)
@export var close_mult := 1.0           ## ...damage x this
@export var close_hitstop := 0.0        ## a blast that lands most of its pellets up close freezes the game this long (s): the meaty one
@export var close_hitstop_pellets := 5  ## ...needs at least this many close pellets on targets

@export_group("Air Kick")
@export var air_kick := 0.0             ## fired in the air or on the grapple rope: the blast shoves you back this much (m/s). Never upward (that's the blast jump)
