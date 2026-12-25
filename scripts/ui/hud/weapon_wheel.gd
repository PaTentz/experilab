class_name WeaponWheel
extends HudWidget
## The weapon wheel round the crosshair while you hold its key. On a controller: eight slots a page, the one under the right stick lit,
## dots for the pages. With the mouse: what you carry, each with its number key, the one you move to lit. The one in your hands is gold.

const RADIUS := 104.0         ## how far from the crosshair the names are
const RADIUS_MANY := 124.0    ## ...with more than SPACIOUS weapons (mouse)
const SPACIOUS := 6
const PAST := 44.0            ## how far the dark disc reaches past the names
const DISC := Color(0.05, 0.02, 0.12, 0.5)
const RIM := Color(1, 1, 1, 0.12)
const NAME := Color(1, 1, 1, 0.8)
const NAME_SIZE := 16
const LIT_SIZE := 20
const HINT_SIZE := 13


func _process(_delta: float) -> void:
	redraw_while(hud.wheel_open())


func draw_widget() -> void:
	if Pad.wheel_open:
		_draw_pad_wheel(middle())
	elif player.loadout != null and player.loadout.radial_open:
		_draw_mouse_wheel(middle())


## Up first, then clockwise. More than one page: dots under it, and which buttons turn them.
func _draw_pad_wheel(c: Vector2) -> void:
	_draw_disc(c, RADIUS)
	for i in Pad.SLOTS:
		var way := _way(i, Pad.SLOTS)
		var weapon: int = Pad.wheel_weapon(i)
		if weapon < 0:
			_draw_empty(c + way * RADIUS)
			continue
		var lit: bool = weapon == Pad.wheel_pick
		if lit:
			_draw_glow(c + way * RADIUS)
			_draw_pointer(c, way, RADIUS)
		_draw_name(c + way * RADIUS, weapon, lit, player.arsenal.in_hands(weapon))
	var pages: int = Pad.wheel_pages()
	if pages > 1:
		for i in pages:
			UiStyle.dot(self, c + Vector2((float(i) - float(pages - 1) * 0.5) * 14.0, RADIUS + 30.0), 4.0, UiStyle.GOLD if i == Pad.wheel_page else Color(1, 1, 1, 0.3))
		UiStyle.centred_text(self, c + Vector2(0.0, RADIUS + 56.0), "%s / %s page" % Pad.page_buttons(), HINT_SIZE, Color(1, 1, 1, 0.7), 4, hud.crosshair.crosshair_edge_color)


## A line from the middle shows where the mouse is pointing.
func _draw_mouse_wheel(c: Vector2) -> void:
	var lo := player.loadout
	var weapons := lo.radial_weapons()
	if weapons.is_empty():
		return
	var font := get_theme_default_font()
	var radius := RADIUS if weapons.size() <= SPACIOUS else RADIUS_MANY
	_draw_disc(c, radius)
	var lit_way := Vector2.ZERO
	for i in weapons.size():
		var way := _way(i, weapons.size())
		var at := c + way * radius
		var key := _number_key(i, weapons[i])
		if weapons[i] < 0:
			_draw_empty(at)
			UiStyle.hud_text(self, at + Vector2(-4.0, -12.0), key, 12, Color(1, 1, 1, 0.25), font)
			continue
		var lit: bool = weapons[i] == lo.radial_pick
		if lit:
			lit_way = way
			_draw_glow(at)
		_draw_name(at, weapons[i], lit, player.arsenal.will_hold(weapons[i]))
		var over := at - Vector2(UiStyle.hud_text_w(key, 12, font) * 0.5, (LIT_SIZE if lit else NAME_SIZE) * 0.9)
		UiStyle.hud_text(self, over, key, 12, Color(1, 1, 1, 0.45), font)
	if lit_way != Vector2.ZERO:
		_draw_pointer(c, lit_way, radius)
	var hint := "move the mouse to a weapon, let go of %s" % Keys.name_of(lo.radial_action(), false, false)
	UiStyle.hud_text(self, c + Vector2(-UiStyle.hud_text_w(hint, HINT_SIZE, font) * 0.5, radius + 70.0), hint, HINT_SIZE, Color(1, 1, 1, 0.6), font)


## The number key that picks it: its slot in a loadout, else the weapon's own (past 9: none).
func _number_key(i: int, weapon: int) -> String:
	if player.loadout.carry == Loadout.Carry.LOADOUT:
		return "%d" % (i + 1)
	var key := player.arsenal.key_of(weapon)
	return "%d" % key if key > 0 else ""


func _way(i: int, of: int) -> Vector2:
	return Vector2(sin(TAU * i / of), -cos(TAU * i / of))


func _draw_disc(c: Vector2, radius: float) -> void:
	UiStyle.dot(self, c, radius + PAST, DISC)
	draw_arc(c, radius + PAST, 0.0, TAU, 64, RIM, 1.5)


func _draw_empty(at: Vector2) -> void:
	UiStyle.dot(self, at, 4.0, Color(1, 1, 1, 0.15))


func _draw_glow(at: Vector2) -> void:
	UiStyle.dot(self, at, 38.0, Color(UiStyle.CYAN, 0.25))


func _draw_pointer(c: Vector2, way: Vector2, radius: float) -> void:
	draw_line(c + way * 22.0, c + way * (radius - 40.0), Color(UiStyle.CYAN, 0.5), 2.0)


func _draw_name(at: Vector2, weapon: int, lit: bool, held: bool) -> void:
	var px := LIT_SIZE if lit else NAME_SIZE
	var col := UiStyle.CYAN if lit else (UiStyle.GOLD if held else NAME)
	UiStyle.centred_text(self, at + Vector2(0.0, px * 0.35), Weapons.title_of(weapon), px, col, 5, hud.crosshair.crosshair_edge_color)
