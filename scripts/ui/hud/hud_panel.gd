class_name HudPanel
extends HudWidget
## The box at the bottom left: the weapon in your hands with its ammo (shown while it matters), your health, and one row of charges:
## your dashes (rectangles), a throwable (diamonds), the heal flask (pips). Over it your conditions, and the weapon list when you switch.
##
## Drawn again only when what it shows changes (_state): its backing and dots are the dearest things on the HUD. A new thing drawn
## here must go in that list too, or it won't update.

@export_group("Panel")
## How solid the box at the bottom left is (weapon, ammo, health, dashes).
@export_range(0.0, 1.0, 0.05) var panel_opacity := 1.0:
	set(v):
		panel_opacity = v
		modulate.a = v
## How wide each dash rectangle in that box is, in pixels.
@export_range(2.0, 60.0, 0.5) var dash_box_width := 18.0
## How tall each dash rectangle is, in pixels. Less = thin bars, more = blocks.
@export_range(2.0, 30.0, 0.5) var dash_box_height := 8.0
## The space between the dash rectangles, in pixels.
@export_range(0.0, 20.0, 0.5) var dash_box_gap := 4.0

const LEFT := 16.0             ## how far it sits from the left edge and the bottom, in pixels
const WIDTH := 270.0
const RIGHT := LEFT + WIDTH    ## where it ends: what stands at the bottom centre keeps clear of it (the boss bar, the key hints)
const PAD := 12.0              ## the room round its text and bars
const TALL := 86.0             ## its height with the weapon part
const LOW := 52.0              ## ...and without
const HEALTH_BAR := Vector2(WIDTH - 80.0, 10.0)
const EMPTY := Color(1, 1, 1, 0.08)              ## the empty part of the health bar
const HARD := Color(0.12, 0.02, 0.04, 0.9)       ## the end hard damage closed off
const DIAMOND_STEP := 19.0
const PIP := Vector2(10, 14)
const PIP_STEP := 16.0
const CONDITION_HEIGHT := 22.0
const MOST_CONDITIONS := 4

var _was: Array = []        # _state as it was drawn
var _readout := {}          # what the weapon in your hands says, this frame (worked out once, for _state and the drawing)
var _weapon_shows := 0.0    # how much the weapon part shows, 0..1


func _process(_delta: float) -> void:
	var ars := player.arsenal
	var counts: WeaponHandler = player.gun if ars.paired() else player.held_handler()
	hud.note_value("ammo", counts.count() if counts != null else -1)
	hud.note_value("weapon", [ars.coming(), ars.other_to if ars.swapping else ars.other, Arsenal.main_side if ars.paired() else 0])
	var state := _state()
	if state != _was:
		_was = state
		queue_redraw()


## Everything it shows, as values: when this changes, it's drawn again.
func _state() -> Array:
	var held := player.held_handler()
	_readout = held.readout(player.arsenal.def(), hud) if held != null else {}
	if player.arsenal.paired():   # (the gun in the other hand has the place while it has something to say: its magazine, a reload)
		var beside := player.gun.readout(player.gun.def(), hud)
		if beside.get("show", false) or (beside.get("counts", false) and hud.shown("ammo") > 0.0):
			_readout = beside
	_weapon_shows = _how_much_weapon(held)
	var list := hud.shown("weapon")
	var s: Array = [dash_box_width, dash_box_height, dash_box_gap, hud.counters.corner_opacity, size, held, _readout, _weapon_shows, list, player.health, player.max_health]
	var heal := player.healing
	if heal != null:
		s.append_array([heal.rally_amount, heal.hard_damage, heal.hard])
	if player.abilities != null:
		for a: Ability in player.abilities.all():
			s.append_array(a.charges_readout())
	for it: Item in [_belt(Item.THROW), _belt(Item.USE)]:
		s.append(it)
		if it != null:
			s.append_array([it.charges, it.charges_max, it.in_use(), it.progress() if it.in_use() else 0.0, it.verb, it.none_left])
	var ars := player.arsenal
	s.append_array([ars.weapon, ars.swap_to, ars.other, ars.other_to, Arsenal.main_side, ars.swapping])
	if list > 0.0:   # (only while it shows: working out what you carry costs ~0.1 ms)
		s.append(player.arsenal.loadout())
		if player.loadout != null:
			s.append_array([player.loadout.carry, player.loadout.radial_weapons()])
	if player.conditions != null:
		for d in player.conditions.shown():
			s.append_array([d, player.conditions.left_frac(d)])
	return s


## All of it while the weapon asks (a magazine not full, the sword past standing still), else for a moment after a switch or a shot.
## Carrying nothing: none.
func _how_much_weapon(held: WeaponHandler) -> float:
	if held == null:
		return 0.0
	if _readout.get("show", false):
		return 1.0
	return maxf(hud.shown("weapon"), hud.shown("ammo") if _readout.get("counts", false) else 0.0)


func _belt(which: StringName) -> Item:
	return player.items.current(which) if player.items != null else null


func draw_widget() -> void:
	var font := get_theme_default_font()
	var edge := Color(UiStyle.PANEL, 0.8)
	var bottom := size.y - LEFT
	var top := bottom - (TALL if _weapon_shows > 0.0 else LOW)
	UiStyle.hud_panel(self, Rect2(LEFT, top, WIDTH, bottom - top))
	_draw_conditions(font, top - 6.0)
	if _weapon_shows > 0.0:
		_draw_weapon(font, Vector2(LEFT + PAD, bottom - 50.0), _weapon_shows)
	_draw_health(font, Rect2(Vector2(LEFT + PAD, bottom - 38.0), HEALTH_BAR), edge)
	var y := bottom - 13.0
	var x := _draw_moves(LEFT + 18.0, y, edge)
	x = _draw_throwable(x, y, edge)
	_draw_drink(font, x, y, edge)
	var list := hud.shown("weapon") * hud.counters.corner_opacity
	if list > 0.0:
		_draw_weapon_list(font, Vector2(LEFT + 4.0, top - 10.0), list)


# ---------------------------------------------------------------- your health

func _draw_health(font: Font, bar: Rect2, edge: Color) -> void:
	var frac := clampf(player.health / player.max_health, 0.0, 1.0)
	var col := UiStyle.health_color(frac)
	draw_rect(bar.grow(2.0), edge)
	draw_rect(bar, EMPTY)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
	var heal := player.healing
	if heal != null and player.max_health > 0.0:
		var per := bar.size.x / player.max_health
		if heal.rally_amount > 0.0:   # rally: what hitting back can win back, lighter, right after your health
			draw_rect(Rect2(bar.position.x + bar.size.x * frac, bar.position.y, heal.rally_amount * per, bar.size.y), Color(col.lightened(0.5), 0.55))
		if heal.hard_damage and heal.hard > 0.0:   # hard damage: the closed-off end, dark with a line
			var from := bar.end.x - heal.hard * per
			draw_rect(Rect2(from, bar.position.y, heal.hard * per, bar.size.y), HARD)
			draw_line(Vector2(from, bar.position.y - 2.0), Vector2(from, bar.end.y + 2.0), UiStyle.DANGER, 2.0)
	UiStyle.hud_text(self, Vector2(bar.end.x + 10.0, bar.end.y + 1.0), "%d" % ceili(player.health), UiStyle.HUD_MID, col, font)


# ---------------------------------------------------------------- the row of charges (each gives back where the next one starts)

## Your moves with charges (the dash): rectangles, filling left to right; dim while you can't yet.
func _draw_moves(x: float, y: float, edge: Color) -> float:
	for a: Ability in player.abilities.all():
		var pips := a.charges_readout()
		if pips.is_empty():
			continue
		x -= 7.5
		var lit := WAITING_DIM if pips.size() > 2 and pips[2] else 1.0
		for i in int(pips[1]):
			var box := Rect2(Vector2(x, y - dash_box_height * 0.5), Vector2(dash_box_width, dash_box_height))
			var fill := clampf(float(pips[0]) - float(i), 0.0, 1.0)
			draw_rect(box.grow(2.0), edge)
			draw_rect(box, Color(UiStyle.MOVE, 0.18))
			if fill >= 1.0:
				draw_rect(box, Color(UiStyle.MOVE, UiStyle.MOVE.a * lit))
			elif fill > 0.0:
				draw_rect(Rect2(box.position, Vector2(box.size.x * fill, box.size.y)), Color(UiStyle.MOVE, 0.55 * lit))
			x += dash_box_width + dash_box_gap
		x += 7.5 - dash_box_gap + 4.0
	return x


func _draw_throwable(x: float, y: float, edge: Color) -> float:
	var it := _belt(Item.THROW)
	if it == null:
		return x
	x += 10.0
	for i in it.charges_max:
		var at := Vector2(x, y)
		var fill := clampf(it.charges - float(i), 0.0, 1.0)
		draw_colored_polygon(_diamond(at, 8.5), edge)
		draw_polyline(_diamond(at, 6.0, true), Color(it.color, 0.3), 1.5)
		if fill >= 1.0:
			draw_colored_polygon(_diamond(at, 6.5), it.color)
		elif fill > 0.15:
			draw_colored_polygon(_diamond(at, 6.0 * fill), Color(it.color, 0.55))
		x += DIAMOND_STEP
	return x


## A diamond (square on its corner) round `at`; closed = the first point again at the end (for outlines).
func _diamond(at: Vector2, r: float, closed := false) -> PackedVector2Array:
	var pts := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	if closed:
		pts.append(pts[0])
	return pts


## The heal flask: a pip each, filling up while you drink one, then the key that drinks.
func _draw_drink(font: Font, x: float, y: float, edge: Color) -> void:
	var it := _belt(Item.USE)
	if it == null:
		return
	x += 10.0
	var left := int(it.charges)
	for i in it.charges_max:
		var pip := Rect2(Vector2(x, y) - PIP * 0.5, PIP)
		draw_rect(pip.grow(2.0), edge)
		if i < left:
			draw_rect(pip, it.color)
		elif i == left and it.in_use():
			var high := PIP.y * it.progress()
			draw_rect(Rect2(pip.position.x, pip.end.y - high, PIP.x, high), it.color)
		else:
			draw_rect(pip, Color(1, 1, 1, 0.12))
		x += PIP_STEP
	var hint := "%s %s" % [Keys.name_of("heal", false, false), it.verb] if left > 0 else it.none_left
	UiStyle.hud_text(self, Vector2(x + 2.0, y + 5.0), hint, UiStyle.HUD_SMALL, UiStyle.HUD_DIM, font)


# ---------------------------------------------------------------- the weapon

## Its name, then what its handler reports (WeaponHandler.readout, the same for any weapon): a big number on the right (a gun's ammo
## and magazine, the sword's speed damage "x1.4"), a thin bar under them, a line in place of the name (reloading) or a word after it.
func _draw_weapon(font: Font, at: Vector2, a: float) -> void:
	var title := _in_your_hands()
	if _readout.has("label"):
		UiStyle.hud_text(self, at, String(_readout.label), UiStyle.HUD_SMALL, _faded("label_color", UiStyle.HUD_DIM, a), font)
	else:
		UiStyle.hud_text(self, at, title, UiStyle.HUD_SMALL, _fade(UiStyle.HUD_DIM, a), font)
		if _readout.has("note"):
			var after := at.x + UiStyle.hud_text_w(title, UiStyle.HUD_SMALL, font) + 12.0
			UiStyle.hud_text(self, Vector2(after, at.y), String(_readout.note), UiStyle.HUD_SMALL, _faded("note_color", UiStyle.REWARD, a), font)
	if _readout.has("big"):
		_draw_weapon_number(font, Vector2(at.x + WIDTH - PAD * 2.0, at.y + 2.0), a)
	if _readout.has("bar"):
		_draw_weapon_bar(Rect2(Vector2(at.x, at.y + 5.0), Vector2(WIDTH - PAD * 2.0, 4.0)), a)


## "pistol"; two weapons as your hands have them, the left one first: "sword + pistol".
func _in_your_hands() -> String:
	var ars := player.arsenal
	var one := Weapons.title_of(ars.coming())
	var second := ars.other_to if ars.swapping else ars.other
	if not ars.paired() or second < 0:
		return one
	var two := Weapons.title_of(second)
	return "%s + %s" % ([one, two] if Arsenal.main_side == Arsenal.LEFT else [two, one])


## The number and the small text after it, ending at `right`.
func _draw_weapon_number(font: Font, right: Vector2, a: float) -> void:
	var number := PixelHud.sign_of(String(_readout.big), PixelHud.NUMBER)
	var sub := String(_readout.get("sub", ""))
	if sub != "":
		right.x -= UiStyle.hud_text_w(sub, UiStyle.HUD_SMALL, font)
		UiStyle.hud_text(self, right, sub, UiStyle.HUD_SMALL, _fade(UiStyle.HUD_DIM, a), font)
	right.x -= UiStyle.hud_text_w(number, UiStyle.HUD_BIG, font)
	UiStyle.hud_text(self, right, number, UiStyle.HUD_BIG, _faded("big_color", UiStyle.INFO, a), font)


## The bar (a reload with its gold zone, the sword's momentum with its ticks) and the line across where it is now.
func _draw_weapon_bar(bar: Rect2, a: float) -> void:
	draw_rect(bar, Color(1, 1, 1, 0.1 * a))
	if _readout.has("zone"):
		var zone: Vector2 = _readout.zone
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * zone.x, 0.0), Vector2(bar.size.x * zone.y, bar.size.y)), _faded("zone_color", UiStyle.REWARD, a))
	var full := float(_readout.bar)
	if full > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * full, bar.size.y)), _faded("bar_color", UiStyle.INFO, a))
	for t: float in _readout.get("ticks", []):
		_line_across(bar, t, 2.0, Color(1, 1, 1, 0.6 * a), 2.0)
	if _readout.has("marker"):
		_line_across(bar, float(_readout.marker), 4.0, _fade(UiStyle.HUD_OUTLINE, a), 4.0)
		_line_across(bar, float(_readout.marker), 4.0, _faded("marker_color", UiStyle.INFO, a), 2.0)


func _line_across(bar: Rect2, share: float, past: float, col: Color, wide: float) -> void:
	var x := bar.position.x + bar.size.x * share
	draw_line(Vector2(x, bar.position.y - past), Vector2(x, bar.end.y + past), col, wide)


## A colour the weapon gave for a part (`or_this`: it gave none), `a` visible.
func _faded(part: String, or_this: Color, a: float) -> Color:
	return _fade(_readout.get(part, or_this), a)


func _fade(col: Color, a: float) -> Color:
	return Color(col, col.a * a)


# ---------------------------------------------------------------- over the panel

## "1 sword   2 pistol   3 assault rifle" (what you carry, by their keys) when you switch, the one in your hands lit.
## A loadout shows every slot, an empty one as "2 -".
func _draw_weapon_list(font: Font, at: Vector2, a: float) -> void:
	var lo := player.loadout
	var by_slots := lo != null and lo.carry == Loadout.Carry.LOADOUT
	var row: Array[int] = lo.radial_weapons() if by_slots else player.arsenal.loadout()
	if row.size() <= 1:
		return
	var labels: Array[String] = []
	var wide := 0.0
	for n in row.size():
		var key: int = n + 1 if by_slots else player.arsenal.key_of(row[n])
		labels.append(("%d " % key if key > 0 else "") + (Weapons.title_of(row[n]) if row[n] >= 0 else "-"))   # (past 9: no key, just its name)
		wide += UiStyle.hud_text_w(labels[-1], UiStyle.HUD_SMALL, font) + 10.0
	var px := UiStyle.HUD_SMALL if wide <= WIDTH else UiStyle.HUD_SMALL - 2   # (stays over the panel, clear of the boss bar)
	for n in row.size():
		var held: bool = player.arsenal.will_hold(row[n])
		UiStyle.hud_text(self, at, labels[n], px, Color(UiStyle.INFO if held else UiStyle.HUD_DIM, (1.0 if held else 0.5) * a), font)
		at.x += UiStyle.hud_text_w(labels[n], px, font) + 10.0


## Your conditions (docs/conditions.md): a small box each (the strongest first), its colour, its name, and a line under it for the
## time it has left.
func _draw_conditions(font: Font, bottom: float) -> void:
	var c := player.conditions
	if c == null or c.active.is_empty():
		return
	var a := hud.counters.corner_opacity
	var x := LEFT
	for d: ConditionDef in c.shown().slice(0, MOST_CONDITIONS):
		var label := d.label().to_upper()
		var box := Rect2(x, bottom - CONDITION_HEIGHT, UiStyle.hud_text_w(label, UiStyle.HUD_SMALL, font) + 30.0, CONDITION_HEIGHT)
		var middle_y := box.position.y + CONDITION_HEIGHT * 0.5
		UiStyle.hud_panel(self, box, a)
		UiStyle.dot(self, Vector2(x + 10.0, middle_y - 1.0), 4.5, Color(d.color, a))
		UiStyle.hud_text(self, Vector2(x + 20.0, middle_y + 4.0), label, UiStyle.HUD_SMALL, Color(d.color.lightened(0.35), a), font)
		draw_rect(Rect2(x + 4.0, box.end.y - 3.0, (box.size.x - 8.0) * c.left_frac(d), 2.0), Color(d.color, 0.9 * a))
		x = box.end.x + 6.0
