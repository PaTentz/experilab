class_name SwordHud
extends RefCounted
## What the sword draws on the screen: its crosshair (with the speed curves, the combo's dots, the guard's bar and the
## brackets on what a slash would lunge at), its guard meter and its weapon part (the damage your speed gives).
## The Sword owns one and hands it the HUD's calls (WeaponHandler).

const BRACKET := 18.0   ## pixels from the middle of what you'd lunge at to a corner of its brackets

var _sword: Sword


func _init(sword: Sword) -> void:
	_sword = sword


## The weapon part: the damage your speed gives right now ("x1.4", from white to gold as it climbs: speed_tint) and,
## with momentum on, a bar from standing still to top speed with a tick at each step (x1, x2...). Shown while it's
## above the standing-still damage.
func readout() -> Dictionary:
	var still := _sword.st.still_mult
	var momentum := _sword.player.momentum
	var pw := _sword.power()
	var col := _sword.speed_tint() if pw >= 0.99 else Color(0.8, 0.85, 0.95, 0.9)
	var r := {show = pw > still + 0.05, big = "x%.1f" % pw, big_color = col}
	if momentum.speed_damage and momentum.top() > 1.0:
		var top := momentum.top()
		r.bar = clampf(inverse_lerp(still, top, pw), 0.0, 1.0)
		r.bar_color = Color(col, 0.9)
		r.ticks = range(1, int(top)).map(func(x: int) -> float: return clampf(inverse_lerp(still, top, x), 0.0, 1.0))
	return r


func draw_crosshair(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var st := _sword.st
	var white := hud.crosshair.crosshair_color
	var col := _sword.speed_tint(white)
	white.a *= hud.crosshair.crosshair_opacity
	col.a *= hud.crosshair.crosshair_opacity
	hud.crosshair.draw_mark(cv, c, st.crosshair, outline, white)
	var r := 13.0   # (the room kept free in the middle: the dots and the guard's bar sit outside it)
	if st.curves:
		var k := curves()
		r = maxf(r, k.radius)
		k.draw(hud, cv, c, outline, white, col, curves_seen(hud))
	if dots_show():
		for i in st.combo_hits:
			var p := c + Vector2((float(i) - float(st.combo_hits - 1) * 0.5) * 9.0, r + 10.0)
			UiStyle.dot(cv, p, 3.2, outline)
			UiStyle.dot(cv, p, 2.0, col if i <= _sword.swing.step else Color(1, 1, 1, 0.25))
	if _sword.guard.up:
		_draw_guard_bar(cv, Vector2(c.x, c.y - r - 8.0), outline)
	var t := _sword.lunge.target
	if t != null and is_instance_valid(t) and not _sword.swinging():
		_draw_brackets(cv, Combat.center(t), outline, col)


## The curves at the damage your speed gives now.
func curves() -> SpeedCurves:
	return SpeedCurves.new(_sword.st, _sword.player.momentum, _sword.power())


func curves_seen(hud: Hud) -> float:
	return SpeedCurves.seen(_sword.st, hud, _sword.power())


## The combo's dots under the crosshair: switched on, and a slash is on or only just over.
func dots_show() -> bool:
	var st := _sword.st
	return st.combo_dots and st.combo_hits > 1 and _sword.since_swing < st.swing_time * st.finisher_time_mult + st.combo_window


## A bar across while guarding, bright in the perfect window.
func _draw_guard_bar(cv: CanvasItem, mid: Vector2, outline: Color) -> void:
	var perfect := _sword.guard.perfect()
	var half := Vector2(26.0, 0.0)
	cv.draw_line(mid - half, mid + half, outline, 6.5 if perfect else 4.5)
	cv.draw_line(mid - half, mid + half, Color(0.6, 1.0, 1.0) if perfect else Color(1, 1, 1, 0.75), 3.5 if perfect else 2.0)


## Corner brackets on what a slash would lunge at.
func _draw_brackets(cv: CanvasItem, at: Vector3, outline: Color, col: Color) -> void:
	var cam: Camera3D = _sword.player.camera
	if cam.is_position_behind(at):
		return
	var sp := cam.unproject_position(at) / PixelHud.bigger
	for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var corner := sp + d * BRACKET
		var pts := PackedVector2Array([corner - Vector2(d.x * 8.0, 0.0), corner, corner - Vector2(0.0, d.y * 8.0)])
		cv.draw_polyline(pts, outline, 4.5)
		cv.draw_polyline(pts, Color(col, 0.9), 2.0)


## The guard meter: an arc under the crosshair while you guard or it fills back up (amber, then red as it runs low;
## a broken guard flashes red).
func draw_meter(cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var left := _sword.guard.left()
	var broken := _sword.guard.broken()
	if not (_sword.guard.up or left < 0.999 or broken):
		return
	var span := deg_to_rad(110.0)
	var from := PI * 0.5 + span * 0.5   # (centred under the crosshair, filling from the left)
	cv.draw_arc(c, 30.0, from, from - span, 32, Color(outline, 0.6), 6.0)
	if broken:
		cv.draw_arc(c, 30.0, from, from - span, 32, Color(1.0, 0.2, 0.15, 0.5 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))), 3.5)
	elif left > 0.0:
		var col := Color(0.45, 0.9, 1.0).lerp(Color(1.0, 0.75, 0.3), clampf(1.0 - left / 0.6, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), clampf(1.0 - left / 0.3, 0.0, 1.0))
		cv.draw_arc(c, 30.0, from, from - span * left, 32, Color(col, 0.9 if _sword.guard.up else 0.5), 3.5)
