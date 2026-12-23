class_name ParryRing
extends HudWidget
## The ring that bursts out of the crosshair when you parry or guard at the perfect moment. Its colour is the parry's own
## (Lab > Hits & kills > When you parry).

@export_group("Parry ring")
@export_range(0.0, 1.0, 0.05) var parry_ring := 1.0        ## how solid the cyan ring bursting from the crosshair on a parry is. 0 = none
@export_range(0.0, 1.0, 0.01) var parry_ring_fade_in := 0.0 ## how long that ring takes to appear, in seconds. 0 = at once
@export_range(0.05, 2.0, 0.05) var parry_ring_time := 0.4   ## how long that ring takes to fade out, in seconds

const FROM := 18.0     ## how big it starts, in pixels
const GROWS := 40.0    ## how much further it opens as it fades

var burst := HudFlash.new()


func setup() -> void:
	player.did.connect(func(what: StringName) -> void:
		if what == &"punch_parry" or what == &"perfect_guard":
			burst.start()
			queue_redraw())


func _process(delta: float) -> void:
	burst.tick(delta, parry_ring_fade_in, parry_ring_time)
	redraw_while(burst.left > 0.0)


func draw_widget() -> void:
	if burst.left <= 0.0:
		return
	var col := player.fight_feel.parry_color
	draw_arc(middle(), FROM + (1.0 - burst.left) * GROWS, 0.0, TAU, 48, Color(col, burst.left * parry_ring * col.a * burst.risen(parry_ring_fade_in)), 3.0 + 3.0 * burst.left)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"parry_ring": [LabKnobs.SOME]})
