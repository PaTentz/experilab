class_name DisasterFX

# Shared hand-drawn disaster FX for the in-game DisasterManager AND the menu storm.
# Callers own the pool arrays and pass them in each frame.

# Storm darkening targets — dark red-brown, kept off near-black so sprites stay readable
const SKY_DARK := Color(0.34, 0.12, 0.15)
const CLOUD_DARK := Color(0.18, 0.08, 0.11)

const RAIN_COUNT := 140
const INTENSIFIED_RAIN_COUNT := 180
const WIND_COUNT := 26
const STREAK_LIFE := 2.4

# Wind streak ribbons: segment count, length, wave growing toward the free end
const WIND_SEGMENTS := 5
const SEGMENT_LENGTH := 3.6
const WAVE_AMPLITUDE := 2.2
const WAVE_SPEED := 9.0

# HAIL (shared pool; DisasterManager adds the player hits)
const HAIL_SPEED_MIN := 300.0
const HAIL_SPEED_MAX := 400.0
const HAIL_COLOR := Color(0.92, 0.97, 1.0)

# EMBER (inverted hail; shared pool)
const EMBER_SPEED_MIN := 200.0
const EMBER_SPEED_MAX := 300.0
const EMBER_COLOR := Color(1.0, 0.58, 0.24)        # hot orange core
const EMBER_HALO := Color(1.0, 0.35, 0.12, 0.30)    # soft warm halo around it

# BLACKOUT (shared curve)
const BLACKOUT_FLASH_TIME := 0.4    # the telegraph flash before the dark
const BLACKOUT_FADE_IN := 0.35     # darkness slams in fast (the flash warned you)
const BLACKOUT_HOLD := 6.0         # how long the darkness holds
const BLACKOUT_RECOVER := 0.9      # ... and eases back out
const BLACKOUT_SKY := Color(0.05, 0.04, 0.08)   # near-black backdrop targets —
const BLACKOUT_CLOUD := Color(0.04, 0.03, 0.06) # never near-black, see below

# LIGHTNING STRIKE VISUALS (shared telegraph + bolt drawing)
const STRIKE_WARN_TIME := 0.8     # telegraph duration before impact
const STRIKE_BOLT_TIME := 0.18    # how long the drawn bolt lingers

# POOLS — drops/streaks start off-screen (y = 1e6) and respawn around the view
static func make_rain() -> Array[Vector2]:
	var drops: Array[Vector2] = []
	drops.resize(RAIN_COUNT)
	drops.fill(Vector2(0.0, 1.0e6))
	return drops

static func make_rain_speeds(count: int = RAIN_COUNT) -> Array[float]:
	var speeds: Array[float] = []
	speeds.resize(count)
	speeds.fill(360.0)
	return speeds

static func make_streaks() -> Array[Vector2]:
	var streaks: Array[Vector2] = []
	streaks.resize(WIND_COUNT)
	streaks.fill(Vector2(0.0, 1.0e6))
	return streaks

static func make_streak_ages() -> Array[float]:
	var ages: Array[float] = []
	ages.resize(WIND_COUNT)
	for i in WIND_COUNT:
		ages[i] = randf() * STREAK_LIFE
	return ages

# LIGHTNING — intensity since the pulse started: spike, dip, spike, decay (double-strobe)
static func lightning_pulse(t: float) -> float:
	if t < 0.0 or t > 0.75:
		return 0.0
	if t < 0.10:
		return 1.0
	if t < 0.18:
		return 0.4
	if t < 0.26:
		return 0.9
	return 0.9 * pow(1.0 - (t - 0.26) / 0.49, 2.0)

# SIMULATION — seed pools through the whole view when a storm rolls in
static func seed_rain(drops: Array[Vector2], speeds: Array[float], view: Vector2) -> void:
	for i in drops.size():
		drops[i] = Vector2(view.x + randf_range(-160.0, 160.0), view.y + randf_range(-200.0, 200.0))
		speeds[i] = randf_range(300.0, 440.0)

# Wind ribbons: staggered ages so the showcase is fully formed on roll-in
static func seed_streaks(streaks: Array[Vector2], ages: Array[float], view: Vector2) -> void:
	for i in streaks.size():
		streaks[i] = Vector2(view.x + randf_range(-130.0, 130.0), view.y + randf_range(-185.0, 185.0))
		ages[i] = randf() * STREAK_LIFE

# Drops fall + drift with the wind; recycle in a band above the view top
static func update_rain(drops: Array[Vector2], speeds: Array[float], wind: float, dt: float, view: Vector2) -> void:
	for i in drops.size():
		drops[i].y += speeds[i] * dt
		drops[i].x += wind * 0.5 * dt
		if drops[i].y > view.y + 220.0 or absf(drops[i].x - view.x) > 230.0:
			drops[i] = Vector2(view.x + randf_range(-160.0, 160.0), view.y - randf_range(210.0, 300.0))
			speeds[i] = randf_range(300.0, 440.0)

# Streaks drift sideways and fade in/out over their life
static func update_streaks(streaks: Array[Vector2], ages: Array[float], wind: float, dt: float, view: Vector2) -> void:
	for i in streaks.size():
		streaks[i].x += wind * 1.5 * dt
		ages[i] += dt
		# Recycle when a streak ages out or drifts past the view's side.
		if ages[i] > STREAK_LIFE or absf(streaks[i].x - view.x) > 160.0:
			streaks[i] = Vector2(view.x + randf_range(-130.0, 130.0), view.y + randf_range(-185.0, 185.0))
			ages[i] = 0.0

# DRAWING — each element has its own visual language so they never blur:
# rain = faint blue slanted lines, wind = wavy white ribbons, hail = white
# squares. Split into draw_rain/draw_streaks so each disaster module draws
# its own pool (both managers run the modules now).
static func draw_rain(canvas: CanvasItem, drops: Array[Vector2], rain_intensity: float, wind: float) -> void:
	var rain_a := 0.45 * clampf(rain_intensity, 0.0, 1.0)
	if rain_a > 0.02:
		var drop_len := 2.0 + 1.5 * clampf(rain_intensity, 0.0, 1.0)
		var col := Color(0.62, 0.75, 0.92, rain_a)
		var slant := Vector2(wind * 0.012, drop_len)
		for d in drops:
			canvas.draw_line(d, d + slant, col, 1.0)

static func draw_streaks(canvas: CanvasItem, streaks: Array[Vector2], ages: Array[float], wind: float, wind_strength: float) -> void:
	var wind_a := 0.55 * clampf(absf(wind) / wind_strength, 0.0, 1.0)
	if wind_a > 0.02:
		var dir := Vector2(signf(wind), 0.0)
		for i in streaks.size():
			var fade := sin(PI * ages[i] / STREAK_LIFE)
			var p := streaks[i]
			var prev := p
			var phase := ages[i] * WAVE_SPEED
			for j in WIND_SEGMENTS:
				var t := float(j + 1) / float(WIND_SEGMENTS)
				# Wave grows toward the free end like a flag fluttering
				var wave := sin(phase + float(j) * 1.9) * WAVE_AMPLITUDE * t
				var q: Vector2 = p + dir * (float(j + 1) * SEGMENT_LENGTH) + Vector2(0.0, wave)
				var stroke_alpha: float = wind_a * (0.15 + 0.75 * t) * fade
				canvas.draw_line(prev, q, Color(0.62, 0.8, 1.0, stroke_alpha * 0.22), 4.0)
				canvas.draw_line(prev, q, Color(1.0, 1.0, 1.0, stroke_alpha), 1.5)
				prev = q

# HAIL — stones start off-screen; the first `count` are active (fade-in by count)
static func make_hail(count: int) -> Array[Vector2]:
	var hail: Array[Vector2] = []
	hail.resize(count)
	hail.fill(Vector2(0.0, 1.0e6))
	return hail

static func make_hail_speeds(count: int) -> Array[float]:
	var speeds: Array[float] = []
	speeds.resize(count)
	speeds.fill(480.0)
	return speeds

# Move the first `count` stones and recycle any that left the view
static func update_hail(hail: Array[Vector2], speeds: Array[float], count: int, wind: float, dt: float, view: Vector2) -> void:
	for i in count:
		hail[i].y += speeds[i] * dt
		hail[i].x += wind * 0.25 * dt
		if hail[i].y > view.y + 220.0 or absf(hail[i].x - view.x) > 300.0:
			respawn_hail(hail, speeds, i, view)

# Spawn high above the view with a wide spread so stones arrive staggered
static func respawn_hail(hail: Array[Vector2], speeds: Array[float], i: int, view: Vector2) -> void:
	hail[i] = Vector2(view.x + randf_range(-160.0, 160.0), view.y - randf_range(210.0, 650.0))
	speeds[i] = randf_range(HAIL_SPEED_MIN, HAIL_SPEED_MAX)

# Bright white chunky solids — unmistakable next to the faint rain mist
static func draw_hail(canvas: CanvasItem, hail: Array[Vector2], count: int) -> void:
	for i in count:
		canvas.draw_rect(Rect2(hail[i].x - 3.0, hail[i].y - 3.5, 6.0, 7.0), Color(0.58, 0.76, 1.0, 0.2))
		canvas.draw_rect(Rect2(hail[i].x - 2.0, hail[i].y - 2.5, 4.0, 5.0), HAIL_COLOR)

# EMBER — the hail pool mirrored: rising, not falling; fades in by count
static func make_ember(count: int) -> Array[Vector2]:
	var embers: Array[Vector2] = []
	embers.resize(count)
	# Start far ABOVE the view (the hail mirror) so the first update recycles them
	embers.fill(Vector2(0.0, -1.0e6))
	return embers

static func make_ember_speeds(count: int) -> Array[float]:
	var speeds: Array[float] = []
	speeds.resize(count)
	speeds.fill(320.0)
	return speeds

# Move the first `count` sparks (rising) and recycle any that left through the top
static func update_embers(embers: Array[Vector2], speeds: Array[float], count: int, wind: float, dt: float, view: Vector2) -> void:
	for i in count:
		embers[i].y -= speeds[i] * dt
		embers[i].x += wind * 0.25 * dt
		if embers[i].y < view.y - 220.0 or absf(embers[i].x - view.x) > 300.0:
			respawn_ember(embers, speeds, i, view)

# Spawn deep below the view so sparks drift in staggered, not as a wall
static func respawn_ember(embers: Array[Vector2], speeds: Array[float], i: int, view: Vector2) -> void:
	embers[i] = Vector2(view.x + randf_range(-160.0, 160.0), view.y + randf_range(210.0, 650.0))
	speeds[i] = randf_range(EMBER_SPEED_MIN, EMBER_SPEED_MAX)

# Hot orange sparks with a flicker + halo — fire against the crimson bricks
static func draw_embers(canvas: CanvasItem, embers: Array[Vector2], count: int, time: float) -> void:
	for i in count:
		var flick: float = 0.7 + 0.3 * absf(sin(time * 11.0 + float(i) * 2.7))
		canvas.draw_rect(Rect2(embers[i].x - 4.5, embers[i].y - 4.5, 9.0, 9.0),
			Color(1.0, 0.36, 0.12, 0.16 * flick))
		canvas.draw_rect(Rect2(embers[i].x - 3.0, embers[i].y - 3.0, 6.0, 6.0),
			Color(EMBER_HALO.r, EMBER_HALO.g, EMBER_HALO.b, EMBER_HALO.a * flick))
		canvas.draw_rect(Rect2(embers[i].x - 1.5, embers[i].y - 1.5, 3.0, 3.0),
			Color(EMBER_COLOR.r, EMBER_COLOR.g, EMBER_COLOR.b, 0.9 * flick))

# BLACKOUT — shared darkness curve; start_at/end_at < 0 = nothing scheduled
static func blackout_amount(time: float, start_at: float, end_at: float) -> float:
	if end_at < 0.0:
		return 0.0
	if time < start_at:
		return 0.0
	if time <= end_at:
		return clampf((time - start_at) / BLACKOUT_FADE_IN, 0.0, 1.0)
	return 1.0 - clampf((time - end_at) / BLACKOUT_RECOVER, 0.0, 1.0)

# LIGHTNING STRIKE VISUALS — jagged bolt polyline spanning the view height
static func make_bolt(x: float, view: Vector2) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var y: float = view.y - 260.0
	while y < view.y + 260.0:
		pts.append(Vector2(x + randf_range(-7.0, 7.0), y))
		y += randf_range(18.0, 34.0)
	pts.append(Vector2(x, view.y + 260.0))
	return pts

# Telegraph column while a strike is pending (strike_at >= 0)
static func draw_telegraph(canvas: CanvasItem, strike_x: float, strike_at: float, time: float, view_center: Vector2) -> void:
	if strike_at < 0.0:
		return
	# Pulsing pale-blue column, blinking faster the closer the impact gets
	var urgency: float = clampf(1.0 - (strike_at - time) / STRIKE_WARN_TIME, 0.0, 1.0)
	var pulse_a: float = 0.3 + 0.6 * absf(sin(time * (8.0 + 16.0 * urgency)))
	var top := Vector2(strike_x, view_center.y - 260.0)
	var bot := Vector2(strike_x, view_center.y + 260.0)
	canvas.draw_line(top, bot, Color(0.7, 0.8, 1.0, 0.18 * pulse_a), 6.0 + 20.0 * urgency)
	canvas.draw_line(top, bot, Color(0.85, 0.9, 1.0, pulse_a), 2.0)

# Draw the jagged bolt for a blink after impact (bolt_t0)
static func draw_bolt(canvas: CanvasItem, bolt_t0: float, time: float, bolt: PackedVector2Array) -> void:
	var t: float = time - bolt_t0
	if t < 0.0 or t >= STRIKE_BOLT_TIME or bolt.size() < 2:
		return
	var fade: float = 1.0 - t / STRIKE_BOLT_TIME
	canvas.draw_polyline(bolt, Color(0.58, 0.72, 1.0, 0.18 * fade), 14.0)
	canvas.draw_polyline(bolt, Color(0.7, 0.8, 1.0, 0.38 * fade), 8.0)
	canvas.draw_polyline(bolt, Color(1.0, 1.0, 1.0, fade), 3.0)
