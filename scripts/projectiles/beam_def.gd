@tool
class_name BeamDef
extends ShotDef
## A laser an enemy fires (docs/projectiles.md, "Beams"). It's a kind of shot, so any pattern fires it: one, a fan, a ring that turns, a wall of
## them. It shows as a thin line first, then it burns: it stands still, turns, or follows you, on all the time or on and off, or hangs between
## two enemies. The level stops it. How thick it is is the shot's own (Radius); it's always the red of what you can only dodge. New beam = a new file in resources/enemies/beams/.

enum Moves { STANDS, TURNS, FOLLOWS }   ## what `moves` means, in the same order

@export_group("Beam")
## How far it reaches, in metres, if no wall stops it before.
@export_range(1.0, 200.0, 1.0, "or_greater") var reach := 40.0
## Seconds it shows as a thin line before it burns. More = more time to get out of its way.
@export_range(0.0, 5.0, 0.05) var warn_time := 0.6
## Seconds it burns. (One that goes on and off: all of it, the pauses too.)
@export_range(0.05, 60.0, 0.05) var burn_time := 1.5
## Seconds between two hits while you stay in it. Less = it burns you down faster.
@export_range(0.05, 5.0, 0.05) var hit_every := 0.3
## Stands: it stays the way it was fired. Turns: it swings round. Follows you: it comes after you, never faster than Follow Speed.
@export_enum("Stands", "Turns", "Follows you") var moves := 0
## Turns: how fast, in degrees a second, once it burns. Below 0 = the other way round.
@export_range(-720.0, 720.0, 1.0) var turn_speed := 60.0
## Turns: it starts this many degrees to the side of where it was aimed, so it swings over you instead of starting on you.
@export_range(-180.0, 180.0, 1.0) var turns_from := 0.0
## Follows you: how fast it moves where you are, in metres a second. More than you run = you can't leave it behind.
@export_range(0.0, 100.0, 0.5) var follow_speed := 9.0
## It goes on and off: seconds it burns each time. 0 = it burns all the time.
@export_range(0.0, 10.0, 0.05) var blink_on := 0.0
## ...and seconds it's only a thin line in between.
@export_range(0.05, 10.0, 0.05) var blink_off := 0.6
## It goes where its enemy goes. Off = it stays where it was fired from.
@export var goes_with := true
## It hangs between its enemy and the nearest other one, wherever the two go, and it's gone when one of them dies. With nobody else near enough, it isn't fired.
@export var between_two := false
## Between two: the other one is at most this far off as it's fired, in metres. A fifth further apart than that and it breaks.
@export_range(1.0, 200.0, 1.0) var between_reach := 30.0


func _init() -> void:
	tags = PackedStringArray(["laser"])
	flags = HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE   # (red: you can only dodge it)
	radius = 0.12
	color = Color(1.0, 0.1, 0.06)


func lab_leaves_out() -> Array:
	return NOT_ON_A_BEAM.duplicate()


func _validate_property(property: Dictionary) -> void:
	super(property)
	if NOT_ON_A_BEAM.has(property["name"]):
		property["usage"] = PROPERTY_USAGE_NO_EDITOR


func lab_needs() -> Dictionary:
	return {"turn_speed": {"moves": [Moves.TURNS], "between_two": [false]}, "turns_from": {"moves": [Moves.TURNS], "between_two": [false]}, "follow_speed": {"moves": [Moves.FOLLOWS], "between_two": [false]}, "moves": {"between_two": [false]},
		"reach": {"between_two": [false]}, "goes_with": {"between_two": [false]}, "blink_off": {"blink_on": [LabKnobs.SOME]}, "between_reach": {"between_two": [true]}}


## What a shot has and a beam doesn't use: it doesn't fly, nothing comes of its end, and it's always red.
const NOT_ON_A_BEAM: Array[String] = ["color", "flags", "end_sound", "long", "slant", "shape", "draws", "body", "glow", "look", "spin", "trail_time", "trail_width", "speed", "accel", "min_speed", "max_speed", "gravity",
	"homing", "homing_for", "curve", "wave", "wave_rate", "pause_after", "pause_for", "then_aim", "then_speed", "back_straight", "bounces", "bounce_keep", "life", "pierce",
	"returns_after", "out_slow", "return_speed", "return_ramp", "blast_radius", "blast_damage", "self_push", "self_push_up", "self_damage", "split", "split_in_air", "leave",
	"leave_time", "slit", "spreads", "raises", "hatches", "hatch_count", "hatch_most", "hatch_dies_with_it", "bursts", "shoot_size", "shoot_after", "air_blast_radius",
	"air_hit_damage", "air_self_push", "air_self_push_up", "air_self_damage", "explosion", "air_explosion", "hit_sparks", "air_hit_sparks",
	"grows", "grows_to", "long_grows", "long_to", "crawls", "climbs", "stays", "hangs_after", "stays_for", "wakes_near", "wakes_in", "circles", "circle_time", "circle_turn", "circle_aims"]
