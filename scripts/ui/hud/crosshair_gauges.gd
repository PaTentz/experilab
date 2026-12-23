class_name CrosshairGauges
extends HudWidget
## What fills and empties round the crosshair: a gun's reload ring, charge, heat and low ammo count (GunHud draws them), the sword's
## guard (SwordHud), the hook's ring (Grapple). Here are their settings; whoever has a draw_meter draws its own.

@export_group("Rings round the crosshair")
@export_range(0.0, 1.0, 0.05) var gauge_opacity := 1.0:   ## how solid the reload ring, the charge, the sword's guard, the hook's ring, the heat arc and the low ammo count are: 1 = solid, 0 = gone. (The ring with your health and dashes has its own: Ring Opacity)
	set(v):
		gauge_opacity = v
		modulate.a = v
@export var reload_sweet_color := Color(1.0, 0.62, 0.2)   ## the colour of the sweet spot on the reload ring, and of the burst when you hit it
@export var charge_color := Color(0.3, 0.95, 1.0)         ## the colour of the ring that fills while you charge a shot
@export_range(0.3, 3.0, 0.05) var gauge_size := 1.0:      ## how big the reload ring, the charge, the sword's guard, the hook's ring, the heat arc and the low ammo count are (1 = normal). At another size the heat arc no longer sits right on the health ring, which stays as big as it is
	set(v):
		gauge_size = v
		scale = Vector2.ONE * v
@export_enum("Bar (bottom left)", "Ring (round the crosshair)", "Both") var reload_style := 2   ## where the active-reload timing shows: a bar in the panel at the bottom left, a ring around the crosshair, or both
@export var reload_ring_radius := 36.0     ## how far the reload ring sits from the centre of the screen, in pixels
## A small ammo count shows by the crosshair once the magazine is down to this share (0.25 =
## a quarter). 0 = never.
@export_range(0.0, 1.0) var low_ammo_at := 0.25
## How far that count sits from the middle of the screen, in pixels (down and to the right). More = further out of the way of your aim.
@export_range(0.0, 200.0, 1.0) var low_ammo_distance := 55.0

@export_group("Heat arc")
## A gun that heats (the AR): an arc under the crosshair, on the ring, fills as it heats (left to right), flickers when
## it's nearly overheated and pulses while it's overheated. Gone once it's cold. Thickness and edge: the ring's.
@export var heat_arc := true
## How wide that arc is, in degrees.
@export_range(10.0, 170.0, 0.5) var heat_arc_span := 60.0
## How far outside the ring it sits, in pixels (it clears wide health and dash arcs). 0 = on the ring itself.
@export_range(0.0, 40.0, 0.5) var heat_arc_gap := 4.0
## Its colour while it's warm, ...
@export var heat_color := Color(1.0, 0.42, 0.1)
## ... nearly overheated, ...
@export var heat_full_color := Color(1.0, 0.92, 0.7)
## ... and overheated (it can't fire).
@export var overheat_color := Color(1.0, 0.12, 0.06)


func _process(_delta: float) -> void:
	queue_redraw()


## Who has something to draw here now: the weapon in your hands, and every move with a meter.
func drawers() -> Array[Object]:
	var out: Array[Object] = []
	if player.held_handler() != null:
		out.append(player.held_handler())
	if player.abilities != null:
		for a: Ability in player.abilities.all():
			if a.has_meter():
				out.append(a)
	return out


func draw_widget() -> void:
	var c := middle()
	var edge := hud.crosshair.crosshair_edge_color
	var held := player.held_handler()
	if held != null and hud.crosshair.showing():
		held.draw_over_crosshair(hud, self, c, edge, hud.crosshair.style(), hud.crosshair.spread_radius())
	for who: Object in drawers():   # (a WeaponHandler or an Ability)
		who.call("draw_meter", hud, self, c, edge)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var ring := {"Ammo/endless": [false], "reload_style": [1, 2]}
	var arc := {"crosshair": [true], "heat_arc": [true]}
	return {"reload_style": {"Ammo/endless": [false]}, "heat_arc": {"crosshair": [true]}, "charge_color": {"crosshair": [true]},
		"reload_sweet_color": ring, "reload_ring_radius": ring,
		"low_ammo_at": {"Ammo/endless": [false]}, "low_ammo_distance": {"Ammo/endless": [false], "low_ammo_at": [LabKnobs.SOME]},
		"heat_arc_span": arc, "heat_arc_gap": arc, "heat_color": arc, "heat_full_color": arc, "overheat_color": arc}
