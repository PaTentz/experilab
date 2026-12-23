class_name HealthRing
extends HudWidget
## The thin ring round the crosshair: your health on the left (it fills from the bottom), your dashes on the right. Each side shows by
## itself for a moment when it changes: a dash shows the dashes, a hit or a real heal your health (the slow regen and a dash coming back
## don't). Low health stays.

@export_group("Health ring")
## Your health (left) and dash charges (right) as a thin ring round the crosshair, shown for
## a moment when they change; low health stays (the pause menu's "crosshair ring" too).
@export var crosshair_ring := true
@export_range(0.0, 1.0, 0.05) var ring_opacity := 1.0    ## how solid the ring with your health and dashes is: 1 = solid, 0 = gone
## The ring never fades: your health and dashes always show round the crosshair.
@export var ring_always := false
## How long (seconds) the ring stays after a change before it fades.
@export var ring_fade_after := 1.0
## How far from the centre that ring sits, in pixels.
@export var ring_radius := 50.0
## Keeps the ring this many pixels outside the gun's spread circle, pushing it out when the spread grows (the sniper from the hip). 0 = off: the ring sits exactly at Ring Radius, even on top of the spread.
@export_range(0.0, 40.0, 0.5) var ring_space_from_spread := 0.0
## How thick the ring's arcs are, in pixels. More = bolder and easier to read at a glance (ULTRAKILL's biggest is very thick); less = a hairline.
@export_range(0.5, 20.0, 0.5) var ring_thickness := 2.5
## How much of the circle each side covers, in degrees (health on the left, dashes on the right). More = long arcs that nearly meet top and bottom.
@export_range(10.0, 170.0, 0.5) var ring_arc := 74.5
## How thick the dark edge round the ring's arcs is, in pixels on each side (its colour is Crosshair Edge Color). 0 = none (hard to see on bright walls).
@export_range(0.0, 6.0, 0.25) var ring_edge := 1.25
## The colour of the empty part of the arcs (health lost, dashes used).
@export var ring_empty_color := Color(1.0, 1.0, 1.0, 0.12)
## Your dashes as small dots (as it was) instead of arc pieces mirroring the health arc.
@export var dashes_as_dots := false
## The gap between the dash pieces, in degrees. 0 = one unbroken arc.
@export_range(0.0, 30.0, 0.5) var dash_gap := 4.0
## How far apart the dash dots on the crosshair ring sit, in pixels.
@export var dash_dot_gap := 11.0

const LOW_STAYS := 0.85      ## how solid the health side stays while your health is low
const CIRCLE_TICKS := 7.0    ## how far the circle crosshair's ticks reach outside it, in pixels


func setup() -> void:
	player.hurt.connect(func(_amount: float) -> void: hud.note("ring_health"))
	if player.healing != null:
		player.healing.healed.connect(func(_amount: float, why: String) -> void:
			if why != "regen" and why != "rally":
				hud.note("ring_health"))


func _process(_delta: float) -> void:
	if player.dash != null:
		hud.note_fall("ring_dash", snappedf(player.dash.charges, 0.25))
	queue_redraw()


## How visible each side is now: x = health, y = dashes.
func alphas() -> Vector2:
	if player.health <= 0.0:
		return Vector2.ZERO
	if hud.always_show or ring_always:
		return Vector2.ONE
	var health := hud.shown("ring_health", ring_fade_after)
	if _low():
		health = maxf(health, LOW_STAYS)
	return Vector2(health, hud.shown("ring_dash", ring_fade_after))


func _low() -> bool:
	return player.max_health > 0.0 and player.health / player.max_health <= hud.edges.low_health_at


## Its radius: Ring Radius, or with Space From Spread, that far outside the weapon's spread when that's further.
func radius() -> float:
	var shape := hud.crosshair.style()
	if ring_space_from_spread <= 0.0 or not hud.crosshair.crosshair or not shape in [Crosshair.CIRCLE, Crosshair.DOT, Crosshair.SMALL_CROSS]:
		return ring_radius
	var spread := hud.crosshair.spread_radius() + (CIRCLE_TICKS if shape == Crosshair.CIRCLE else 0.0)
	return maxf(ring_radius, spread + ring_space_from_spread + ring_thickness * 0.5 + ring_edge)


func draw_widget() -> void:
	if not crosshair_ring or not hud.centre_free() or player.crawling:
		return
	var r := radius()
	var a := alphas() * ring_opacity
	if a.x > 0.0:
		_draw_health(r, a.x)
	if a.y <= 0.0 or player.dash == null:
		return
	if player.dash.waiting():
		a.y *= WAITING_DIM
	if dashes_as_dots:
		_draw_dash_dots(r, a.y)
	else:
		_draw_dash_arcs(r, a.y)


## Where the health side starts: its lower end, on the left (it fills upward; screen angles grow downward).
func health_from() -> float:
	return PI - deg_to_rad(ring_arc) * 0.5


func _draw_health(r: float, a: float) -> void:
	var span := deg_to_rad(ring_arc)
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	_draw_piece(r, health_from(), health_from() + span, ring_empty_color, a, true)
	if frac <= 0.0:
		return
	var col := UiStyle.health_color(frac)   # (the same as the health bar)
	if _low():
		col.a *= 0.7 + 0.3 * sin(hud.now() * TAU * 1.5)
	_draw_piece(r, health_from(), health_from() + span * frac, col, a, false)


## Pieces of arc on the right, the first charge lowest, filling upward like the health side.
func _draw_dash_arcs(r: float, a: float) -> void:
	var most: int = player.dash.max_charges()
	var span := deg_to_rad(ring_arc)
	var gap := deg_to_rad(dash_gap)
	var piece := (span - gap * float(most - 1)) / float(most)
	for i in most:
		var from := span * 0.5 - float(i) * (piece + gap)
		var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
		_draw_piece(r, from, from - piece, ring_empty_color, a, true)
		if fill > 0.0:
			_draw_piece(r, from, from - piece * fill, Color(UiStyle.MOVE, UiStyle.MOVE.a * (1.0 if fill >= 1.0 else 0.55)), a, false)


func _draw_dash_dots(r: float, a: float) -> void:
	var most: int = player.dash.max_charges()
	for i in most:
		var turn := (float(most - 1) * 0.5 - float(i)) * dash_dot_gap / r
		var at := middle() + Vector2(cos(turn), sin(turn)) * r
		var fill := clampf(player.dash.charges - float(i), 0.0, 1.0)
		UiStyle.dot(self, at, 4.5, Color(0, 0, 0, 0.5 * a))
		UiStyle.dot(self, at, 3.0, Color(UiStyle.MOVE, (0.95 if fill >= 1.0 else 0.15 + 0.4 * fill) * a))


## One arc of the ring, `r` from the middle (edge: with its dark edge under it).
func _draw_piece(r: float, from: float, to: float, col: Color, a: float, edge: bool) -> void:
	var points := maxi(4, int(absf(to - from) * 18.0))
	if edge and ring_edge > 0.0:
		var dark := hud.crosshair.crosshair_edge_color
		draw_arc(middle(), r, from, to, points, Color(dark, dark.a * a), ring_thickness + 2.0 * ring_edge)
	draw_arc(middle(), r, from, to, points, Color(col, col.a * a), ring_thickness)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (The heat arc goes by this ring's radius and look: those stay while either is on.)
func lab_needs() -> Dictionary:
	var ring := {"crosshair_ring": [true]}
	var arc := {"crosshair": [true], "heat_arc": [true]}
	return {
		"ring_opacity": ring, "ring_arc": ring, "dashes_as_dots": ring,
		"ring_always": {"crosshair_ring": [true], "always_show": [false]},
		"ring_fade_after": {"crosshair_ring": [true], "always_show": [false], "ring_always": [false]},
		"ring_radius": {LabKnobs.ANY: [ring, arc]},
		"ring_space_from_spread": {"crosshair": [true], "weapon_crosshairs": [true], LabKnobs.ANY: [ring, arc]},
		"ring_thickness": {LabKnobs.ANY: [ring, arc]}, "ring_edge": {LabKnobs.ANY: [ring, arc]}, "ring_empty_color": {LabKnobs.ANY: [ring, arc]},
		"dash_gap": {"crosshair_ring": [true], "dashes_as_dots": [false]},
		"dash_dot_gap": {"crosshair_ring": [true], "dashes_as_dots": [true]},
	}
