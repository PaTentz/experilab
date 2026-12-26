class_name ScopeView
extends HudWidget
## The view through a scope, with a scoped gun fully aimed: dark all round a round window, the lens darkening at its edge, a cross of
## wires (thick outside, thin near the middle), a red dot, and faint ticks under it for how far a bullet drops.

const DARK := Color(0.02, 0.02, 0.04)
const INK := Color(0.03, 0.03, 0.05, 0.92)   ## the wires
const WINDOW := 0.44                         ## the window's radius, as a share of the screen's height
const TICKS := [200, 250, 300]               ## distances (metres) it marks for bullet drop


func _process(_delta: float) -> void:
	redraw_while(player.scoped())


func draw_widget() -> void:
	if not player.scoped():
		return
	var c := middle()
	var r := size.y * WINDOW
	var past := size.length()
	draw_arc(c, r + past * 0.5, 0.0, TAU, 96, Color(DARK, 0.97), past)
	for i in 14:   # the lens darkens toward its rim
		var t := float(i) / 14.0
		draw_arc(c, r - 2.0 - t * 28.0, 0.0, TAU, 128, Color(DARK, 0.16 * (1.0 - t) * (1.0 - t)), 2.6)
	draw_arc(c, r, 0.0, TAU, 128, Color(0.0, 0.0, 0.0, 0.9), 4.0)
	draw_arc(c, r - 2.5, 0.0, TAU, 128, Color(1.0, 0.9, 0.8, 0.18), 1.0)
	var thin := r * 0.34   # thin wires up to here, then thick ones to the rim
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(c + way * 7.0, c + way * thin, INK, 1.2)
		draw_line(c + way * thin, c + way * (r - 2.0), INK, 5.0 if way != Vector2.UP else 3.0)
	for metres: int in TICKS:
		var y := holdover_px(float(metres))
		if y >= 4.0 and y <= thin:   # (closer than that it sits on the dot)
			draw_line(c + Vector2(-3.0, y), c + Vector2(3.0, y), INK, 1.0)
	UiStyle.dot(self, c, 2.6, Color(0, 0, 0, 0.8))
	UiStyle.dot(self, c, 1.7, Color(1.0, 0.22, 0.25))


## Pixels under the dot where a target `dist` metres away must sit for a shot to land on it (the gun's bullet drop at that distance, at
## the zoom right now). 0: no drop there.
func holdover_px(dist: float) -> float:
	var stats: WeaponStats = player.arsenal.stats_of(player.arsenal.slot_of(player.gun))
	if stats == null or dist <= 0.0:
		return 0.0
	return stats.drop_at(dist) / dist / tan(deg_to_rad(player.camera.fov) * 0.5) * size.y * 0.5
