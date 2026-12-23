@tool
class_name StreakDef
extends Resource
## How a gun's shot LOOKS on its way and where it lands (the shot itself lands at once: this never
## changes what you hit). One per gun (WeaponDef.streak, its NAME_streak.tres), in the Lab's
## Weapons tab, with its gun. Fx.streak draws it.

@export_group("Bullet")
## 0 = a beam: a line over the whole way at once. More = a bullet you see fly, this many metres long (short = a pellet, long = a laser). A beam and a bullet each show their own settings.
@export_range(0.0, 60.0, 0.5) var length := 5.0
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
## How fast you see it fly, metres per second. Less = you can follow it with your eyes, more = a flash. The hit is instant whatever you set.
@export_range(20.0, 1500.0, 5.0) var speed := 260.0
## How many seconds the beam hangs in the air as it thins out.
@export_range(0.01, 2.0, 0.01) var beam_time := 0.07
## Thicker the more you charge it (the rail).
@export var by_charge := false
## How soft its sides are: 0 = a hard bar with sharp sides, 0.5 = soft sides, 1 = light that fades out from the middle (it looks wider). (Bullets off in Soft bullets: always a hard bar.)
@export_range(0.0, 1.0, 0.05) var bullet_softness := 0.8
## The colour of its middle, where it burns hottest (how much of it is middle: Soft glow's White Center). White = a white-hot heart; the bullet's own colour = one colour all over.
@export var middle_color := Color(1.0, 1.0, 1.0)
## How thick its front end is, compared with the Width (1 = full). Less with Back Width 1 = it points forward like a spike.
@export_range(0.0, 1.0, 0.05) var front_width := 1.0
## How thick its back end is, compared with the Width (1 = full). Less = it tapers to a point behind, like a comet.
@export_range(0.0, 1.0, 0.05) var back_width := 1.0
## How much it fades toward its back end: 0 = as solid all along, 1 = its back end fades to nothing.
@export_range(0.0, 1.0, 0.05) var back_fade := 0.6
## How brightly it burns, times Soft glow's Glow Brightness: more = it lights up the air (bloom), 0 = flat colour.
@export_range(0.0, 4.0, 0.05) var bullet_glow := 1.0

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
## How long the flash stays at full, times its usual (0.045 s for a light shot up to 0.07 s for the heaviest). More = a longer blaze, less = a blink.
@export_range(0.0, 5.0, 0.05) var flash_time := 1.0
## How far the flash stretches forward out of the barrel, times its size. More = a long tongue of fire, less = a flat burst.
@export_range(0.1, 8.0, 0.05) var flash_length := 2.3
## How wide the flash is across, times its size. More = a wide burst, less = a thin jet.
@export_range(0.1, 4.0, 0.05) var flash_width := 1.05
## How much each flash differs from the last in size and length: 0 = every one the same, 0.5 = wildly different.
@export_range(0.0, 0.8, 0.01) var flash_randomness := 0.23
## How many spikes the star has (with Flash Spikes above 0). Few = big blades, many = a spiky crown.
@export_range(2, 16) var flash_spike_count := 5
## How soft the flash's edges are: 0 = a hard shape, 0.5 = soft edges, 1 = light fading out from the middle. (Soft glow off: always hard.)
@export_range(0.0, 1.0, 0.05) var flash_softness := 0.9
## The colour of the flash's middle (how much of it is middle: Soft glow's White Center). White = white-hot; the Flash Color = one colour all over.
@export var flash_middle_color := Color(1.0, 1.0, 1.0)
## How strongly the flash lights up what's around you (the walls, your gun, your hand). 0 = no light.
@export_range(0.0, 16.0, 0.1) var flash_light := 3.0
## How far that light reaches, in metres.
@export_range(0.5, 30.0, 0.5) var flash_light_reach := 5.0

@export_group("Trail")
## How many seconds of its way the faint trail behind it covers. More = long lines in the air, 0 = no trail.
@export_range(0.0, 1.0, 0.01) var trail_time := 0.06
## How thick the trail is, compared with the bullet (1 = the same).
@export_range(0.05, 3.0, 0.05) var trail_width := 0.5
## How solid the trail looks: 0 = invisible, 1 = as solid as the bullet.
@export_range(0.0, 1.0, 0.05) var trail_strength := 0.35
## On = the trail has its own colour (Trail Color). Off = the bullet's colour.
@export var trail_own_color := false
## The trail's colour.
@export var trail_color := Color(1.0, 1.0, 1.0)
## How many seconds the trail hangs in the air where the shot went, before it fades. With this or Trail Fade Time above 0 the trail is the whole way the shot went and stays there (Trail Length is not used). 0 and 0 = it follows the bullet, as before.
@export_range(0.0, 5.0, 0.05) var trail_stays := 0.0
## How long the hanging trail takes to fade away, in seconds, each part from when the bullet passed it (so it fades from the gun outward).
@export_range(0.0, 5.0, 0.05) var trail_fade_time := 0.0

@export_group("Where it lands")
## How big the flash is on an enemy it hits. 0 = none.
@export_range(0.0, 8.0, 0.1) var hit_size := 1.5
## The colour of that flash.
@export var hit_color := Color(1.0, 0.85, 0.4)
## How solid the flash is, on enemies and walls. Less = you see what you're hitting, 0 = gone.
@export_range(0.0, 1.0, 0.05) var hit_opacity := 1.0
## How big the flash is on a wall or the floor. 0 = none.
@export_range(0.0, 8.0, 0.1) var wall_size := 1.0


## A beam and a bullet (Length) each show only what they use.
func lab_needs() -> Dictionary:
	var out := {"beam_time": {"length": [0.0]}}
	for p: String in ["speed", "back_fade", "trail_time", "trail_width", "trail_strength", "trail_own_color", "trail_color", "trail_stays", "trail_fade_time"]:
		out[p] = {"length": [LabKnobs.SOME]}
	out["trail_color"] = {"length": [LabKnobs.SOME], "trail_own_color": [true]}
	return out


## The colour of a hit's flash, as solid as it's set.
func hit_look() -> Color:
	return Color(hit_color, hit_color.a * hit_opacity)
