class_name GunHud
extends RefCounted
## What a gun shows on the HUD: its ammo and reload bar in the weapon part, and round the crosshair its
## charge, heat, bolt, reload ring and low ammo. The Gun hands the HUD's calls on to this (WeaponHandler:
## readout, draw_*); it only reads the gun.

const TOP := -PI * 0.5                     ## the arcs round the crosshair start at the top
const LOW_AMMO_WAY := Vector2(0.55, 0.95)  ## the low ammo count sits this way from the middle: down, a bit right
const JAM := Color(1.0, 0.3, 0.35)         ## a jammed reload's ring


# ---------------------------------------------------------------- the weapon part (bottom left)

## The ammo, big, and the magazine; while reloading, the active-reload bar (its gold zone, where you are)
## in place of the name; the word "perfect" after a perfect reload. No magazine: only the name. With Speed
## Adds Damage on: its damage from your speed after its name ("x1.4", white to gold), while it's above normal.
static func readout(gun: Gun, hud: Hud) -> Dictionary:
	var r := _ammo(gun, hud)
	if not gun.player.momentum.speed_damage or r.has("note"):
		return r
	var m := gun.speed_mult()
	if m > 1.05:
		r.note = "x%.1f" % m
		r.note_color = gun.speed_tint(UiStyle.INFO)
		r.show = true
	return r


static func _ammo(gun: Gun, hud: Hud) -> Dictionary:
	if not gun.has_magazine():
		return {}
	var stats := gun.stats
	var flash: float = hud.perfect_flash if hud != null else 0.0
	var on_bar: bool = hud == null or hud.gauges.reload_style != 1
	var low := gun.ammo * 5 <= stats.magazine_size
	var spare := gun.player.ammo.rounds(gun.player.arsenal.weapon)   # (-1: reloads never run out)
	var r := {
		show = gun.ammo < stats.magazine_size or gun.reloading or flash > 0.0 or (spare >= 0 and spare < stats.magazine_size),
		counts = true,
		big = "%d" % gun.ammo,
		big_color = UiStyle.REWARD if gun.perfect_buff > 0.0 else (UiStyle.DANGER if low else UiStyle.INFO),
		sub = " / %d" % (stats.magazine_size if spare < 0 else spare),   # (ammo on: what's left to reload with)
	}
	if spare == 0 and gun.ammo <= 0 and not gun.reloading:
		r.label = "no ammo"
		r.label_color = UiStyle.DANGER
	elif gun.reloading and on_bar:
		var jammed := gun.inst.jammed
		r.bar = -1.0
		if stats.active_reload_enabled and not jammed:
			r.zone = Vector2(stats.perfect_start, stats.perfect_width)
			r.zone_color = Color(UiStyle.REWARD, 0.9 if not gun.inst.tried else 0.3)
		r.marker = clampf(gun.reload_progress, 0.0, 1.0)
		r.marker_color = UiStyle.DANGER if jammed else UiStyle.INFO
		r.label = "jammed" if jammed else "reload: %s in the gold" % Keys.name_of("reload", false, false)
		r.label_color = UiStyle.DANGER if jammed else UiStyle.HUD_DIM
	elif flash > 0.0:
		r.note = "perfect"
		r.note_color = Color(UiStyle.REWARD, flash)
	return r


# ---------------------------------------------------------------- round the crosshair

## With Speed Adds Damage on: the sword's two curves (their settings are the sword's: Lab > HUD & screen >
## Rings round the crosshair) for this gun's speed damage, outside its spread.
static func draw_curves(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, cone: float) -> void:
	if not gun.player.momentum.speed_damage:
		return
	var st := gun.player.sword.st
	if not st.curves:
		return
	var m := gun.speed_mult()
	var k := SpeedCurves.new(st, gun.player.momentum, m)
	k.radius = maxf(k.radius, cone + 6.0)
	var white := Color(hud.crosshair.crosshair_color, hud.crosshair.crosshair_color.a * hud.crosshair.crosshair_opacity)
	k.draw(hud, cv, c, outline, white, Color(gun.speed_tint(hud.crosshair.crosshair_color), white.a), SpeedCurves.seen(st, hud, m))


## Over the crosshair: a charge fills an arc clockwise from the top (full = a solid white ring); right
## mouse resting fills a thin ring, gone when it's ready; working the bolt fills a thin arc.
static func draw_over_crosshair(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, style: int, cone: float) -> void:
	var tiny := style == 2 or style == 4   # (the dot, the small cross)
	var room := maxf(cone, 6.0)
	if gun.charging:
		_draw_charge(hud, cv, c, room + (6.0 if tiny else 16.0), gun.charge, outline)
	if gun.second_charging:
		_draw_charge(hud, cv, c, room + (6.0 if tiny else 16.0), gun.second_charge, outline)
	_draw_heat(gun, hud, cv, c)
	var rested := gun.second_rested()
	if rested < 1.0 and not gun.second_charging:
		cv.draw_arc(c, room + 16.0, TOP, TOP + TAU * rested, 40, Color(1.0, 1.0, 1.0, 0.45), 1.5)
	var bolt := gun.bolt_progress()
	if bolt >= 0.0:
		var r := 9.0 if tiny else room + 10.0
		cv.draw_arc(c, r, TOP, TOP + TAU * bolt, 32, outline, 4.0)
		cv.draw_arc(c, r, TOP, TOP + TAU * bolt, 32, Color(1.0, 0.85, 0.6, 0.85), 1.8)


static func _draw_charge(hud: Hud, cv: CanvasItem, c: Vector2, r: float, amount: float, outline: Color) -> void:
	cv.draw_arc(c, r, TOP, TOP + TAU * amount, 48, outline, 5.0)
	cv.draw_arc(c, r, TOP, TOP + TAU * amount, 48, hud.gauges.charge_color if amount < 1.0 else Color.WHITE, 2.5)


## A gun that heats: an arc under the crosshair, on the ring (Lab > HUD & screen > Rings round the crosshair).
static func _draw_heat(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2) -> void:
	if gun.stats.heat_shots <= 0 or not hud.gauges.heat_arc:
		return
	var heat := gun.heat()
	var stopped := gun.overheated_now()
	if heat <= 0.001 and not stopped:
		return
	var r := hud.health_ring.radius() + (hud.health_ring.ring_thickness + hud.gauges.heat_arc_gap if hud.gauges.heat_arc_gap > 0.0 else 0.0)
	var span := deg_to_rad(hud.gauges.heat_arc_span)
	var from := PI * 0.5 + span * 0.5   # (its left end: it fills to the right)
	var thick := hud.health_ring.ring_thickness
	var t := Time.get_ticks_msec() * 0.001
	var col := hud.gauges.heat_color.lerp(hud.gauges.heat_full_color, smoothstep(0.55, 1.0, heat))
	if stopped:
		col = hud.gauges.overheat_color
		col.a *= 0.55 + 0.45 * sin(t * 18.0)
	elif heat > 0.8 and not gun.burning_out():   # (nearly overheated: it flickers)
		col.a *= 0.65 + 0.35 * sin(t * 30.0)
	if hud.health_ring.ring_edge > 0.0:
		cv.draw_arc(c, r, from, from - span, 32, hud.crosshair.crosshair_edge_color, thick + hud.health_ring.ring_edge * 2.0)
	cv.draw_arc(c, r, from, from - span, 32, hud.health_ring.ring_empty_color, thick)
	cv.draw_arc(c, r, from, from - span * (1.0 if stopped else heat), 32, col, thick)


# ---------------------------------------------------------------- the magazine's meters

## The active reload as a ring round the crosshair (the HUD's reload_style 1 and 2), and a small ammo
## count by the crosshair once the magazine runs low.
static func draw_meter(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	if not gun.has_magazine():
		return
	if hud.gauges.reload_style != 0:
		if gun.reloading:
			_draw_reload_ring(gun, hud, cv, c, outline)
		elif hud.perfect_flash > 0.0:
			_draw_perfect(hud, cv, c, outline)
	if hud.centre_free() and not gun.player.crawling:
		_draw_low_ammo(gun, hud, cv, c)


## A thin track, the sweet spot as a glowing arc, a bright dot sweeping clockwise from the top; in the
## sweet spot it lights up, a jam turns it red.
static func _draw_reload_ring(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var stats := gun.stats
	var r := hud.gauges.reload_ring_radius
	var t := clampf(gun.reload_progress, 0.0, 1.0)
	var appear := clampf(t * 8.0, 0.0, 1.0)   # eases in over the first bit of the reload
	var ang := TOP + TAU * t
	var jammed := gun.inst.jammed
	cv.draw_arc(c, r, 0.0, TAU, 72, Color(outline, 0.55 * appear), 5.0, true)
	cv.draw_arc(c, r, 0.0, TAU, 72, Color(JAM, 0.5 * appear) if jammed else Color(1, 1, 1, 0.14 * appear), 2.0, true)
	if stats.active_reload_enabled and not jammed:   # (the sweet spot: rounded ends, bright while the dot is in it)
		var tried := gun.inst.tried
		var a0 := TOP + TAU * stats.perfect_start
		var a1 := a0 + TAU * stats.perfect_width
		var inside := t >= stats.perfect_start and t <= stats.perfect_start + stats.perfect_width
		var alpha := (0.3 if tried else (1.0 if inside else 0.8)) * appear
		var zone := Color(hud.gauges.reload_sweet_color, alpha * hud.gauges.reload_sweet_color.a)
		var w := 7.0 if inside and not tried else 5.0
		cv.draw_arc(c, r, a0, a1, 24, Color(outline, alpha), w + 3.0, true)
		cv.draw_arc(c, r, a0, a1, 24, zone, w, true)
		for a: float in [a0, a1]:
			UiStyle.dot(cv, c + Vector2(cos(a), sin(a)) * r, w * 0.5, zone)
	var col := JAM if jammed else Color.WHITE
	cv.draw_arc(c, r, TOP, ang, 72, Color(col, 0.45 * appear), 2.0, true)   # (a thin trail behind the dot)
	var head := c + Vector2(cos(ang), sin(ang)) * r
	UiStyle.dot(cv, head, 5.0, Color(outline, appear))
	UiStyle.dot(cv, head, 3.5, Color(col, appear))


## A perfect reload: a ring bursts outwards with the word over it.
static func _draw_perfect(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var r := hud.gauges.reload_ring_radius
	var k := 1.0 - hud.perfect_flash   # 0 -> 1 as it fades
	var alpha := hud.perfect_flash * hud.gauges.reload_sweet_color.a
	cv.draw_arc(c, r + k * 26.0, 0.0, TAU, 72, Color(hud.gauges.reload_sweet_color, alpha), 2.0 + 5.0 * hud.perfect_flash, true)
	UiStyle.centred_text(cv as Control, c - Vector2(0.0, r + 14.0 + k * 10.0), "perfect", 16, Color(hud.gauges.reload_sweet_color.lightened(0.12), alpha), 5, Color(outline, hud.perfect_flash))


## (Not while reloading: the reload ring is there then.)
static func _draw_low_ammo(gun: Gun, hud: Hud, cv: CanvasItem, c: Vector2) -> void:
	if hud.gauges.low_ammo_at <= 0.0 or not gun.in_hand() or gun.reloading:
		return
	var size := gun.stats.magazine_size
	if float(gun.ammo) > float(size) * hud.gauges.low_ammo_at:
		return
	var col := UiStyle.DANGER if gun.ammo <= 1 or gun.ammo * 10 <= size else UiStyle.USE
	var t := "%d" % gun.ammo if gun.ammo > 0 else "reload"
	UiStyle.hud_text(cv, c + LOW_AMMO_WAY.normalized() * hud.gauges.low_ammo_distance, t, UiStyle.HUD_SMALL, col, hud.get_theme_default_font())
