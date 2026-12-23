class_name SpeedLines
extends HudWidget
## The streaks at the edges of the screen when you go fast: they come out of the point you're heading to and stream past you, more and
## brighter the faster you go, with a burst on every dash.

@export_group("Speed lines")
@export var speed_lines_color := Color.WHITE   ## the colour of the streaks; the colour's own transparency counts too. With the sword in hand they start from this and go to gold as you speed up (speed_lines_sword_colors off = always this)
@export var speed_lines := true   ## streaks at the edges of the screen when you go fast; more and brighter the faster you go (falling and dives count too)
@export var speed_lines_follow := true   ## the streaks come from where you are really heading and stream past you: they burst out of that point going forward, run flat across going sideways, up past you falling, into the middle going back (off: they always creep in to the middle of the screen, whichever way you go)
@export var speed_lines_from := 13.0   ## the speed (m/s) where the first faint streaks show (running is 9.5, a dash about 26)
@export var speed_lines_full := 40.0   ## the speed (m/s) where the streaks are at their thickest (lower = full streaks sooner)
@export_range(20.0, 150.0, 1.0, "or_greater") var speed_lines_most := 60.0   ## faster than Speed Lines Full Speed the streaks grow on, more and brighter (Extra Speed Lines says how much): this is the speed (m/s) where they have all of it. Set it higher than Speed Lines Full Speed; at or below it, all the extra streaks come at once
@export_range(0.2, 5.0, 0.1) var speed_lines_fade := 1.0   ## how slowly each streak fades in and out again: 1 = quick flickers (about 0.15 seconds), 3 = long soft ones
@export_range(0.0, 2.0) var speed_lines_strength := 1.0   ## how bright the streaks are (0 = none, 2 = twice as bright)
@export_range(0, 150) var speed_lines_count := 36   ## how many streaks there are at full speed (the first faint ones are a sixth of that). More = a denser rush, less = a few clean streaks
@export_range(0.2, 4.0, 0.05) var speed_lines_thickness := 1.0   ## how thick each streak is (1 = 1.5 to 4 pixels). More = bolder, heavier lines
@export_range(0.1, 3.0, 0.05) var speed_lines_length := 1.4   ## how long each streak is. Its end near the middle stays where it is (speed_lines_clear_center); more = it grows outward, toward the edge of the screen and past it
@export_range(0.0, 0.95, 0.01) var speed_lines_clear_center := 0.55   ## how much of the middle of the screen stays empty: no streak ever comes into it, however long. 0 = they start right at your crosshair, 0.55 = a bit over half of the way to the edges is free, 0.9 = only at the very edges
@export_range(0.0, 5.0, 0.1) var speed_lines_slide := 1.0   ## how fast each streak streams past while it lives: outward when you go forward, inward when you go back, across when you go sideways. 0 = they stand still, more = they rush
@export_range(0.0, 2.0, 0.05) var speed_lines_dash := 1.0   ## how strongly a dash flashes them on, whatever your speed. 0 = a dash adds nothing
@export_range(0.0, 1.0, 0.05) var speed_lines_top_bottom := 1.0   ## 1 = streaks all round the screen; less = fewer over and under you; 0 = only at the left and right edges
@export var speed_lines_pointed := false   ## each streak thins to a point at its inner end (off: the same thickness all along)
@export var speed_lines_sword_colors := true   ## with the sword in hand the streaks go from their own colour to gold as your speed raises its damage, all gold at the most speed gives (off: always speed_lines_color)

const TURN := 18.0     ## how quickly they follow where you're heading (about 0.05 s behind)
const SPREAD := 0.4    ## how far out from the empty middle they may start: this much of the way from its border to the edge of the screen

var _streaks: Array[Dictionary] = []   # each one's path and life (_new_streak)
var _intensity := 0.0
var _more := 1.0            # past Speed Lines Full Speed: how many times more and brighter (MoveFeel.fast_lines)
var _way := Vector3.ZERO    # where you're heading (m/s), a little behind your velocity, so they glide round instead of twitching


func _process(delta: float) -> void:
	_update_streaks(delta)
	redraw_while(not _streaks.is_empty())


func draw_widget() -> void:
	if _streaks.is_empty():
		return
	var c := middle()
	var col := lines_color_now()
	var solid := col.a
	for s: Dictionary in _streaks:
		var ends := streak_ends(s)
		var t: float = 1.0 - s["life"] / s["max"]
		col.a = solid * sin(t * PI) * minf(0.3 * _intensity * _more * speed_lines_strength * player.move_feel.move_feel, 1.0)
		if speed_lines_pointed:
			_draw_wedge(c, ends, s["w"], col)
		else:
			draw_line(c + ends[0], c + ends[1], col, s["w"])


## A point inside, its full thickness at its outer end, or at the edge of the screen if it runs past it.
func _draw_wedge(c: Vector2, ends: PackedVector2Array, wide: float, col: Color) -> void:
	var along := (ends[1] - ends[0]).normalized()
	var side := along.orthogonal() * wide * 0.5
	var out := ends[0] + along * minf(ends[0].distance_to(ends[1]), _to_screen_edge(ends[0], along) + wide * 2.0)
	draw_colored_polygon(PackedVector2Array([c + ends[0], c + out + side, c + out - side]), col)


## How strong the speed lines are right now, 0..1: from speed_lines_from to
## speed_lines_full (eased, so a dash already shows plenty), and a burst on every dash.
func speed_amount() -> float:
	if not speed_lines:
		return 0.0
	var t := clampf((player.velocity.length() - speed_lines_from) / maxf(speed_lines_full - speed_lines_from, 0.1), 0.0, 1.0)
	return maxf(pow(t, 0.6), minf(player.dash.flash * speed_lines_dash, 1.0))


## The streaks' colour: speed_lines_color, or from there to the held weapon's own (WeaponHandler.speed_tint: the sword's
## gold for the damage your speed gives).
func lines_color_now() -> Color:
	var h := player.held_handler() if speed_lines_sword_colors else null
	if h != null:
		return h.speed_tint(speed_lines_color)
	return speed_lines_color


## Speed-line streaks: each lives ~0.15 s, fades in/out and streams along,
## so the effect flows instead of strobing every frame.
func _update_streaks(delta: float) -> void:
	var fxv := speed_amount()
	_intensity = lerpf(_intensity, fxv, 1.0 - exp(-12.0 * delta))
	for i in range(_streaks.size() - 1, -1, -1):
		_streaks[i]["life"] -= delta
		if _streaks[i]["life"] <= 0.0:
			_streaks.remove_at(i)
	_way = _way.lerp(player.velocity, 1.0 - exp(-TURN * delta))
	_more = 1.0 + player.move_feel.fast_lines * clampf((player.velocity.length() - speed_lines_full) / maxf(speed_lines_most - speed_lines_full, 0.1), 0.0, 1.0)
	var wanted := int(speed_lines_count * (1.0 + 5.0 * _intensity) / 6.0 * _more) if _intensity > 0.02 else 0
	if _streaks.size() >= wanted:
		return
	var way := _way_on_screen()
	while _streaks.size() < wanted:
		_streaks.append(_new_streak(way))


## Where you're heading as you see it, 1 long: x = right, y = down the screen, z = into it.
## Switched off (speed_lines_follow) = always the same: the lines creep in to the middle, as if you went backwards.
func _way_on_screen() -> Vector3:
	if not speed_lines_follow:
		return Vector3(0.0, 0.0, -1.0)
	if _way.length() < 0.5:   # (a dash from a standstill, its first frame)
		return Vector3(0.0, 0.0, 1.0)
	var v := (player.camera.global_basis.orthonormalized().inverse() * _way).normalized()
	return Vector3(v.x, -v.y, -v.z)


## One streak, for going `way` (_way_on_screen). It streams the way the air there would pass you: out of the point
## you're heading to (the middle when you go straight ahead), flat across when you go sideways, into the middle
## when you go back. It starts outside the empty middle and reaches outward from there, and keeps its path for its short life.
func _new_streak(way: Vector3) -> Dictionary:
	var half := size * 0.5
	var edge := size.length() * 0.5
	var max_life := randf_range(0.1, 0.22) * speed_lines_fade
	var ang := randf_range(-1.0, 1.0) * lerpf(PI / 6.0, PI * 0.5, speed_lines_top_bottom) + (PI if randf() < 0.5 else 0.0)   # (a side, then how far up or down from it)
	var dirv := Vector2.from_angle(ang)
	var long := edge * randf_range(0.15, 0.45) * speed_lines_length
	var across := Vector2(way.x, way.y).length()   # 0 = straight ahead or back, 1 = sideways, up or down
	# Where its inner end sits: the empty middle is an oval shaped like the screen (a round one would leave no room over
	# and under you), and they start at different distances outside it, or you'd see the oval.
	var oval := speed_lines_clear_center / (dirv / half).length()
	var border := minf(half.x / maxf(absf(dirv.x), 0.001), half.y / maxf(absf(dirv.y), 0.001))
	# (a flat one over or under you stays at its height, so those lie all the way out to the edge of the screen, or it would be
	# empty there; falling, the same at your sides)
	var flat := absf(dirv.cross(Vector2(way.x, way.y)))   # 1 = it passes right over, under or beside you
	var from := pow(randf(), lerpf(1.0, 0.55, flat)) * lerpf(SPREAD, 1.0, flat)   # (leaning to the edge, or the last strip stays thin)
	var place := dirv * maxf(lerpf(oval, border, from), edge * 0.05)
	var focal := half.y / tan(deg_to_rad(player.camera.fov) * 0.5)
	var go := place / focal * way.z - Vector2(way.x, way.y)
	go = go.normalized() if go.length() > 0.001 else dirv
	var out := 1.0 if (go / half).dot(place / half) >= 0.0 else -1.0
	# A flat one that passes clear over or under the middle needn't start at your middle: it lies anywhere along its way.
	if absf((place / half).cross((go / half).normalized())) >= speed_lines_clear_center:
		place -= go * out * long * randf() * smoothstep(0.7, 1.0, across)
	# It streams over at most half of the room left to the edge of the screen: with a lot of drift it was gone before it faded in.
	var room := _to_screen_edge(place, go * out)
	return {
		"ang": ang, "life": max_life, "max": max_life,
		"w": randf_range(1.5, 4.0) * speed_lines_thickness,
		"mid": place,   # where its inner end is when it's closest to the middle of the screen (measured from there)
		"go": go,   # the way it streams
		"travel": minf(edge * max_life * 0.6 * speed_lines_slide, room * 0.5),
		"out": out,   # it reaches away from the middle: along `go`, or against it
		"across": across,
		"long": long,
	}


## How far it is from `from` to the edge of the screen, going `way` (1 long). Both measured from the middle.
func _to_screen_edge(from: Vector2, way: Vector2) -> float:
	var half := size * 0.5
	var x := (half.x * signf(way.x) - from.x) / way.x if absf(way.x) > 0.001 else INF
	var y := (half.y * signf(way.y) - from.y) / way.y if absf(way.y) > 0.001 else INF
	return maxf(minf(x, y), 0.0)


## A streak right now: its inner end and its outer end, from the middle of the screen. Streaming outward it starts at
## its place, streaming inward it ends there: never closer to the middle.
func streak_ends(s: Dictionary) -> PackedVector2Array:
	var go: Vector2 = s["go"]
	var left: float = s["life"] / s["max"]   # 1 = just made, 0 = gone
	var inner: Vector2 = s["mid"] + go * float(s["travel"]) * ((1.0 - left) if float(s["out"]) > 0.0 else -left)
	return PackedVector2Array([inner, inner + go * float(s["out"]) * float(s["long"])])
