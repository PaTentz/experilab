class_name HitSparkLook
extends SparkLook
## The sparks that fly off an enemy where you hit it (Fx.hit_bits; resources/fx/hits/). One file for each
## thing you hit with (WeaponDef.hit_sparks, ShotDef.hit_sparks, your fists, the slam), each its own section of
## the Lab. How many and how fast are the two below (a SparkLook's own Count and Speed aren't used).

@export_group("Sparks")
## How many sparks fly off an enemy when this hits it; more for bigger hits. 1 = normal, 0 = none.
@export_range(0.0, 100.0, 0.05) var hit_bits := 1.0
## How fast they fly (m/s). More = a violent burst, less = they drop off.
@export_range(0.0, 200.0, 0.5) var hit_bits_speed := 9.0


## How many sparks a hit of this `damage` throws (`strength`: times that, FightFeel.fight_feel).
func count_for(damage: float, strength := 1.0) -> int:
	return roundi(clampf(damage / 80.0, 2.0, 14.0) * hit_bits * strength)
