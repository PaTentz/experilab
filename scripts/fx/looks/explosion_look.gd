class_name ExplosionLook
extends Resource
## How one kind of explosion looks (Fx.explosion): its fire, ring, smoke, sparks, and how it throws what
## lies around. Everything that explodes has one of its own, with its own section in the Lab (ShotDef.explosion,
## air_explosion; Hazard.explosion); Fx.explosions is only for something that was given none.
## A new one starts with the look the others have (a faint thin ring, 300 big sparks): copy other_explosions.tres and explosion_sparks.tres.

## Its sparks (a section of their own in the Lab).
@export var sparks: SparkLook

@export_group("Fire")
@export_range(0.1, 10.0, 0.05) var explosion_size := 1.0       ## how big explosions look: 1 = the fire fills everything it can hurt, 0.5 = half that, 2 = double. Only the look: what it hurts stays the same
@export_range(0.0, 1.0, 0.05) var explosion_opacity := 1.0    ## how solid explosions are: the fire, the smoke and their light. Less = you see who's still standing in there
@export_range(0.0, 5.0, 0.01) var explosion_time := 0.12      ## how long the fire burns at full strength before it fades, in seconds. More = easier to see, but it hides what's behind it longer
@export_range(0.02, 5.0, 0.01) var explosion_grow_time := 0.22  ## how long the fire takes to swell to its full size, in seconds. Less = a sudden bang, more = a slow bloom
@export_range(0.1, 20.0, 0.1) var explosion_fade_out := 1.0    ## how long the fire of an explosion takes to fade out: 1 = as normal (0.25 seconds), 2 = twice as long. The smoke and the ring have their own
@export_range(0.0, 5.0, 0.05) var explosion_core_size := 0.5  ## how big the white-hot middle is, as a share of the fire. 0 = none
@export_range(0.0, 30.0, 0.1) var explosion_light := 1.0       ## how strongly an explosion lights up the place around it (1 = normal, 0 = not at all)
@export_range(0.0, 2.0, 0.05) var explosion_shake := 0.35  ## how hard an explosion shakes your view when you're in it; less the further away you are. 0 = not at all
@export_range(0.5, 20.0, 0.5) var explosion_shake_range := 4.0  ## how far away you still feel that shake: 4 = up to four times the explosion's size
@export var explosion_sooty := false  ## on: dirty fire, flames churning through soot that burn out into black smoke. Off: a clean ball of light
@export var explosion_own_color := false  ## off: it has the colour of what made it; on: the colour below
@export var explosion_color := Color(1.0, 0.6, 0.15)  ## the fire's, the light's and the ring's colour, with Explosion Own Color on

@export_group("Ring")
@export_range(0.0, 1.0, 0.05) var explosion_ring := 0.15       ## how solid the ring is that bursts out to the edge of what the explosion hurts. 0 = no ring
@export_range(0.1, 10.0, 0.05) var explosion_ring_size := 1.0  ## how far the ring goes: 1 = to the edge of what the explosion hurts, 2 = twice as far
@export_range(0.02, 5.0, 0.01) var explosion_ring_time := 0.22  ## how long the ring takes to get there, in seconds
@export_range(0.0, 5.0, 0.01) var explosion_ring_hold := 0.12  ## how long the ring stays at full strength before it starts to fade, in seconds
@export_range(0.02, 10.0, 0.01) var explosion_ring_fade := 0.25  ## how long the ring takes to fade out, in seconds
@export_range(0.01, 1.0, 0.01) var explosion_ring_width := 0.02  ## how wide that ring is, as a share of the explosion's size: 0.02 = a thin line, 0.15 = a broad band, 1 = filled to the middle

@export_group("Smoke")
@export_range(0.0, 1.0, 0.05) var explosion_smoke := 1.0  ## how solid the smoke is. 0 = none
@export_range(1, 50, 1) var explosion_smoke_puffs := 8  ## how many balls of smoke there are. 1 = one in the middle, more = a ragged cloud
@export_range(0.1, 10.0, 0.05) var explosion_smoke_size := 0.75  ## how big the smoke gets, as a share of the fire
@export_range(0.1, 20.0, 0.1) var explosion_smoke_time := 1.0  ## how long the smoke takes to grow, rise and fade away, in seconds
@export_range(0.0, 10.0, 0.1) var explosion_smoke_rise := 0.6  ## how far the smoke rises, as a share of the explosion's size
@export var explosion_smoke_color := Color(0.12, 0.1, 0.09)  ## the smoke's colour

@export_group("What lies around")
@export var explosion_throws := true  ## on: an explosion throws everything loose around it: cut halves, pieces of broken bodies, empty shells, and the pieces of what it just killed if that breaks apart (an explosion's kill burns away whole instead, unless you switch that off). Off: it leaves them lying. Only the look: it never moves you or an enemy
@export_range(0.0, 100.0, 0.5) var explosion_throw_speed := 14.0  ## how fast they fly off from the middle of the explosion (m/s); less toward the edge
@export_range(0.1, 10.0, 0.05) var explosion_throw_reach := 1.5  ## how far away it still throws things: 1 = as far as the explosion hurts, 2 = twice as far. Walls stop it
@export_range(0.0, 3.0, 0.05) var explosion_throw_up := 0.6  ## how much they're thrown up into the air: 0 = straight away from the explosion, 1 = as much up as away
@export_range(0.0, 60.0, 0.5) var explosion_throw_spin := 12.0  ## how fast they spin as they fly


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := {explosion_color = {explosion_own_color = [true]}}
	for setting: String in ["explosion_throw_speed", "explosion_throw_reach", "explosion_throw_up", "explosion_throw_spin"]:
		out[setting] = {explosion_throws = [true]}
	return out
