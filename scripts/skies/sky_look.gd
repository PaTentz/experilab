@icon("res://assets/editor_icons/place_data.svg")
class_name SkyLook
extends Resource
## One world's sky and light (a .tres in resources/skies/). Places that belong to the same
## world point at the same SkyLook. Skies (the autoload) puts it on the screen: the sky shader
## (assets/shaders/sky.gdshader) gets the numbers below, the world gets the ambient light and
## the moonlight, the haze takes haze_color. The sky itself does not light the world: a dark
## sky with a lit-enough arena is a choice made here, so fights stay readable.

@export var title := ""   ## the world's name (the Lab shows it)

@export_group("Gradient")
@export var top_color := Color(0.0, 0.03, 0.025)       ## straight up
@export var mid_color := Color(0.0, 0.1, 0.075)        ## half-way up
@export var horizon_color := Color(0.0, 0.24, 0.18)    ## the band at the horizon
@export var below_color := Color(0.0, 0.02, 0.015)     ## below the horizon (where no cloud sea is)
@export_range(0.0, 3.0) var horizon_glow := 1.0        ## how bright the horizon band is
@export_range(0.0, 12.0, 1.0) var bands := 0.0         ## toon steps in the gradient (0: smooth)

@export_group("Veins")
@export_range(0.0, 2.0) var veins := 1.0               ## the marbled veins across the sky (0: none)
@export var vein_a := Color(0.5, 0.0, 0.16)            ## their main colour
@export var vein_b := Color(0.0, 1.0, 0.7)             ## their second colour
@export_range(0.0, 1.0) var vein_mix := 0.3            ## how much of the second colour (0: none)
@export_range(0.3, 4.0) var vein_scale := 1.4          ## higher: smaller, busier marble
@export_range(0.0, 3.0) var vein_warp := 1.3           ## how much the marble swirls
@export_range(2.0, 40.0) var vein_thin := 14.0         ## higher: thinner, sharper veins
@export_range(0.0, 5.0) var vein_glow := 2.2           ## their brightness (above ~1.2 they bloom)
@export_range(0.0, 1.0) var vein_cover := 0.4          ## how much of the sky has veins (the rest stays dark; 1: all of it)

@export_group("Stars")
@export_range(0.0, 2.0) var stars := 1.0               ## how bright the stars are (0: none)
@export var star_color := Color(0.85, 1.0, 0.95)
@export_range(0.0, 0.3) var star_density := 0.05       ## how many

@export_group("Moon")
@export_range(0.0, 1.0) var moon := 1.0                ## the moon (0: none). It sits where the light comes from
@export var moon_color := Color(1.0, 0.25, 0.22)
@export var halo_color := Color(0.6, 0.0, 0.1)         ## the glow round it
@export_range(0.01, 0.4) var moon_size := 0.09         ## its radius (radians: 0.09 = a big moon)
@export_range(0.0, 3.0) var moon_halo := 0.5           ## how far its glow spreads
@export_range(0.0, 6.0) var moon_bright := 2.0         ## how bright its face is (above ~1.2 it blooms)
@export_range(5.0, 85.0) var moon_low := 35.0          ## its height above the horizon (degrees) varies per visit between these
@export_range(5.0, 85.0) var moon_high := 55.0
@export_range(-1.0, 360.0) var moon_yaw := -1.0        ## which way it is, degrees (0: north, 90: east). Below 0: somewhere else every visit
@export_range(0.0, 1.0) var eclipse := 0.0             ## 1: the moon is black, only a ring of light round it (0: not)
@export_range(0.0, 3.0) var corona := 0.0              ## tongues of light standing out of that ring all round, like a crown (0: none)

@export_group("Skyline")
@export_range(0.0, 1.0) var skyline := 1.0             ## far spires round the horizon (0: none)
@export var skyline_color := Color(0.0, 0.015, 0.012)
@export var window_color := Color(0.0, 1.0, 0.7)       ## a few lit windows in them
@export_range(0.0, 0.3) var skyline_height := 0.07     ## how tall the tallest are

@export_group("Below and above")
@export_range(0.0, 2.0) var cloud_sea := 0.0           ## a sea of clouds below the horizon (0: none)
@export var cloud_color := Color(0.05, 0.12, 0.1)
@export_range(0.0, 2.0) var aurora := 0.0              ## aurora curtains up high (0: none; the aurora storm brings them)
@export var aurora_color := Color(0.0, 1.0, 0.7)
@export var flash_color := Color(0.8, 1.0, 0.95)       ## lightning in the veins
@export_range(-3.0, 3.0) var turn := 0.0               ## the sky turning slowly round you (the veins, stars and grid; not the moon). 0: still, minus: the other way
@export_range(0.0, 2.0) var grid := 0.0               ## a faint grid of lines on the sky (it feels like practice; 0: none)
@export var grid_color := Color(0.3, 0.9, 1.0)

@export_group("Light")
@export var ambient_color := Color(0.35, 0.5, 0.48)    ## the light everything gets from everywhere (not from the sky)
@export_range(0.0, 3.0) var ambient_energy := 0.7
@export var moon_light_color := Color(1.0, 0.72, 0.72) ## the light that casts the shadows (from the moon)
@export_range(0.0, 3.0) var moon_light_energy := 0.9
@export var haze_color := Color(0.03, 0.12, 0.1)       ## far things fade into this (where a place has haze)
@export_range(0.0, 3.0) var glow_intensity := 1.0      ## the bloom's strength here

@export_group("Life")
@export_range(0.0, 5.0) var speed := 1.0               ## how fast the veins drift
@export_range(30.0, 900.0) var tide_period := 300.0    ## seconds of one slow tide (the moon and veins swell and calm)
@export_range(0.0, 1.0) var tide_depth := 0.5          ## how much the tide changes (0: none)
@export_enum("blood_moon", "aurora_storm", "eclipse", "lightning") var events := PackedStringArray()   ## the rare sky events that can happen here (what each does: Skies.EVENTS)

## The numbers the sky shader takes, by its uniform names.
const SHADER_KEYS := ["top_color", "mid_color", "horizon_color", "below_color", "horizon_glow", "bands",
	"veins", "vein_a", "vein_b", "vein_mix", "vein_scale", "vein_warp", "vein_thin", "vein_glow", "vein_cover",
	"stars", "star_color", "star_density",
	"moon", "moon_color", "halo_color", "moon_size", "moon_halo", "moon_bright", "eclipse", "corona",
	"skyline", "skyline_color", "window_color", "skyline_height",
	"cloud_sea", "cloud_color", "aurora", "aurora_color", "flash_color", "turn", "grid", "grid_color"]
## And the world's light.
const LIGHT_KEYS := ["ambient_color", "ambient_energy", "moon_light_color", "moon_light_energy", "haze_color", "glow_intensity", "speed"]


## Everything Skies moves, by name (shader uniforms and the world's light).
func values() -> Dictionary:
	var d := {}
	for k: String in SHADER_KEYS + LIGHT_KEYS:
		d[k] = get(k)
	return d


## a -> b by t, key by key (colours and numbers; anything else jumps at the half).
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := a.duplicate()
	for k: String in b:
		if not a.has(k):
			out[k] = b[k]
		elif a[k] is Color:
			out[k] = (a[k] as Color).lerp(b[k], t)
		elif a[k] is float or a[k] is int:
			out[k] = lerpf(float(a[k]), float(b[k]), t)
		else:
			out[k] = b[k] if t >= 0.5 else a[k]
	return out
