class_name Crosshair
extends HudWidget
## The crosshair: each weapon's own shape (its file says which), sized from its live spread, so it grows when you run or jump and
## tightens when you stop, crouch or aim. Gone while a scope is up (the scope has its own).

@export_group("Indicators")
@export var crosshair := true              ## shows a crosshair (off: nothing in the middle, but hit markers and the grapple dot still show)
@export var weapon_crosshairs := true      ## each gun has its own crosshair that grows and shrinks with its real accuracy (off: one fixed cross)

@export_group("Crosshair look")
@export var crosshair_color := Color(1.0, 1.0, 1.0, 0.95)        ## the crosshair's colour, for every weapon (the curves round it start from it)
@export_range(0.0, 1.0, 0.05) var crosshair_opacity := 1.0   ## how solid the crosshair and its dark edge are: 1 = solid, 0 = gone
@export var crosshair_edge_color := Color(0.1, 0.05, 0.2, 0.8)   ## the dark edge round the crosshair, the hit marker, the rings and the word "dodge" under it. More solid = reads better on bright walls
@export_range(0.5, 4.0, 0.1) var crosshair_dot_size := 2.2   ## how big the dot crosshair is, for every gun that uses the dot (the white, its radius in pixels). Less = a smaller, sharper dot; more = easier to see
@export_range(0.2, 4.0, 0.05) var crosshair_dot_width := 1.0   ## the dot's width, times its size: 1 = round, 2 = twice as wide (a dash), 0.5 = half as wide
@export_range(0.2, 4.0, 0.05) var crosshair_dot_height := 1.0   ## the dot's height, times its size: 1 = round, 2 = twice as tall, 0.5 = half as tall (a flat line)
@export_range(1.0, 20.0, 0.5) var small_cross_size := 3.5   ## only for weapons set to the small cross: how long each of its four lines is, from the middle, in pixels. Less = tinier
@export_range(0.5, 6.0, 0.25) var small_cross_thickness := 1.5   ## only for weapons set to the small cross: how thick its lines are, in pixels
@export_range(0.0, 15.0, 0.5) var small_cross_gap := 0.0   ## only for weapons set to the small cross: the empty space in its middle, in pixels. 0 = a full plus, more = four separate lines
@export_range(0.0, 3.0, 0.1) var crosshair_edge := 1.0   ## how thick the dark edge round every crosshair is, in pixels on each side of its lines (round the dots a little more, x1.3). Less = more of it is white (0 = no edge, hard to see on bright walls); more = a heavier outline
@export_range(0.3, 3.0, 0.05) var crosshair_size := 1.0   ## how big the cross and the circle are, for weapons set to one of those (and the one fixed cross, with Crosshair Per Weapon off): the length and thickness of their lines and the circle's middle dot (the gap and the circle still show the real spread). Less = smaller and finer; more = bigger and bolder

## The shapes (WeaponDef.crosshair has the same numbers).
enum { PLAIN = -1, CROSS, CIRCLE, DOT, OWN, SMALL_CROSS }

const FOUR := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
const RING_ALPHA := 0.37   ## how solid the faint spread ring round a dot is


func _process(_delta: float) -> void:
	queue_redraw()


## It's there now (crawling, down: nothing to aim).
func showing() -> bool:
	return crosshair and not player.scoped() and not player.crawling


## The shape of the crosshair of what's in your hands; PLAIN: the fixed cross (Crosshair Per Weapon off).
func style() -> int:
	if not weapon_crosshairs or player == null or player.arsenal == null:
		return PLAIN
	var d := player.arsenal.def()
	var stats := player.arsenal.held_stats()
	return d.crosshair_style(stats) if d != null else (stats.crosshair if stats != null else CROSS)


## Pixels from the centre to the edge of the live spread: every bullet lands inside. From the weapon's real spread and the camera's real
## field of view, so stance, spread, aiming and the field of view setting all keep it honest. 0 = the plain cross.
func spread_radius() -> float:
	if style() == PLAIN:
		return 0.0
	var spread := 0.0
	for held in player.hands():
		spread = maxf(spread, held.current_spread())
	return spread / tan(deg_to_rad(player.camera.fov) * 0.5) * size.y * 0.5


func draw_widget() -> void:
	if not showing():
		return
	var c := middle()
	var held := player.held_handler()
	var shape := style()
	var cone := spread_radius()
	var rim := Color(crosshair_edge_color, crosshair_edge_color.a * crosshair_opacity)
	var white := Color(crosshair_color, crosshair_color.a * crosshair_opacity)
	if shape == CIRCLE:
		_draw_circle(c, cone, rim, white)
	elif shape == DOT or shape == SMALL_CROSS:
		draw_mark(self, c, shape, rim, white)
		_draw_spread(c, cone, shape, white)
	elif shape == OWN and held != null and held.draw_crosshair(hud, self, c, rim):
		_draw_spread(c, cone, DOT, white)   # (of the gun in your other hand)
	else:
		_draw_cross(c, maxf(2.0 * crosshair_size, cone) if shape == CROSS else 5.0 * crosshair_size, rim, white)
	if held != null:
		held.draw_with_crosshair(hud, self, c, rim, cone)


func _draw_spread(c: Vector2, cone: float, shape: int, white: Color) -> void:
	if ring_shows(cone, shape):
		draw_arc(c, cone, 0.0, TAU, 48, Color(white, RING_ALPHA * white.a), 1.5)


## The gap between its lines is the spread (2 px at least, so the middle stays visible).
func _draw_cross(c: Vector2, gap: float, rim: Color, white: Color) -> void:
	var k := crosshair_size
	for way: Vector2 in FOUR:
		draw_line(c + way * gap, c + way * (gap + 8.0 * k), rim, 2.0 * k + 2.0 * crosshair_edge)
		draw_line(c + way * gap, c + way * (gap + 8.0 * k), white, 2.0 * k)


## The circle is the spread: every pellet lands inside.
func _draw_circle(c: Vector2, cone: float, rim: Color, white: Color) -> void:
	var k := crosshair_size
	var edge := crosshair_edge
	draw_arc(c, cone, 0.0, TAU, 64, rim, 1.5 * k + 2.0 * edge)
	draw_arc(c, cone, 0.0, TAU, 64, white, 1.5 * k)
	for way: Vector2 in FOUR:
		draw_line(c + way * (cone - 4.0 * k), c + way * (cone + 7.0 * k), rim, 2.0 * k + 2.0 * edge)
		draw_line(c + way * (cone - 4.0 * k), c + way * (cone + 7.0 * k), white, 2.0 * k)
	UiStyle.dot(self, c, 1.8 * k + 1.3 * edge, rim)
	UiStyle.dot(self, c, 1.8 * k, white)


## The dot or the small cross with its dark edge, on `cv`: for the guns that use one, and the sword.
func draw_mark(cv: CanvasItem, c: Vector2, shape: int, rim: Color, col: Color) -> void:
	if shape == SMALL_CROSS:
		var w := small_cross_thickness * 0.5
		var to := small_cross_gap + small_cross_size
		if crosshair_edge > 0.0:
			_plus(cv, c, w + crosshair_edge, small_cross_gap - crosshair_edge, to + crosshair_edge, rim)
		_plus(cv, c, w, small_cross_gap, to, col)
		return
	var r := Vector2(crosshair_dot_width, crosshair_dot_height) * crosshair_dot_size
	UiStyle.oval(cv, c, r + Vector2.ONE * 1.3 * crosshair_edge, rim)
	UiStyle.oval(cv, c, r, col)


## A plus of four bars, each `w` to either side of its line, running from `from` to `to` pixels out;
## no part is drawn twice, so a see-through colour stays even.
func _plus(cv: CanvasItem, c: Vector2, w: float, from: float, to: float, col: Color) -> void:
	if from <= 0.0:
		cv.draw_rect(Rect2(c - Vector2(w, w), Vector2(w, w) * 2.0), col)
	from = maxf(from, w)   # (the bars start past the middle square, drawn or not)
	if to <= from:
		return
	var n := to - from
	cv.draw_rect(Rect2(c + Vector2(from, -w), Vector2(n, w * 2.0)), col)
	cv.draw_rect(Rect2(c + Vector2(-to, -w), Vector2(n, w * 2.0)), col)
	cv.draw_rect(Rect2(c + Vector2(-w, from), Vector2(w * 2.0, n)), col)
	cv.draw_rect(Rect2(c + Vector2(-w, -to), Vector2(w * 2.0, n)), col)


## The faint ring of the spread round a dot or a small cross: as soon as the spread is wider than the mark itself.
func ring_shows(cone: float, shape := DOT) -> bool:
	if shape == SMALL_CROSS:
		return cone > small_cross_gap + small_cross_size + crosshair_edge + 1.2
	return cone > crosshair_dot_size * maxf(crosshair_dot_width, crosshair_dot_height) + 1.3 * crosshair_edge + 1.2


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (The dark edge's colour is the rings' and the words' too: always there.)
func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["weapon_crosshairs", "crosshair_color", "crosshair_opacity", "crosshair_edge", "crosshair_size"]:
		out[p] = {"crosshair": [true]}
	for p: String in ["crosshair_dot_size", "crosshair_dot_width", "crosshair_dot_height", "small_cross_size", "small_cross_thickness", "small_cross_gap"]:
		out[p] = {"crosshair": [true], "weapon_crosshairs": [true]}
	return out
