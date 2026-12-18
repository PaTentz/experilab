class_name MenuFX
extends RefCounted

# =============================================================================
#  MENU FX -- the decorative per-frame menu effects, extracted from menu.gd:
#  the title idle bob and the Play button "come closer" pulse. Pure visuals —
#  the owner scene calls tick(delta) from its _process. Golden-rule cheap: a
#  few sin()/lerp calls, then idle.
# =============================================================================

# --- Title idle bob ---
const BOB_AMPLITUDE := 1.0   # px
const BOB_SPEED := 6.5       # rad/s (~5 s per full cycle)

# --- Play button "come closer" pulse ---
const WIGGLE_EVERY := 5.0        # seconds between pulses
const SCALE_TIME := 0.5          # how long the scale-up ("come closer") lasts
const SCALE_MAX := 1.15          # peak scale during the pulse
const WIGGLE_TIME := 0.4         # how long each wiggle lasts
const SHRINK_TIME := 0.3         # how long the scale-down (return) lasts
const WIGGLE_ANGLE := 0.08       # radians (~4.6 deg) each way
const WIGGLE_CYCLES := 4         # back-and-forth cycles during a wiggle

var title_line1: Control
var title_line2: Control
var play_button: Control

var _title_time := 0.0
var _title_base_y1 := 0.0
var _title_base_y2 := 0.0

var _play_wiggle_countdown := WIGGLE_EVERY
var _play_scale_t := 0.0              # 0..1 progress of the scale-up phase
var _play_wiggle_phase := 0.0
var _play_shrink_t := 0.0             # 0..1 progress of the scale-down phase


# Call once from the owner's _ready (AFTER any centering layout that moves the
# title), so the bob floats around the title's final resting spot and the
# wiggle rocks around the button's CENTER (not its top-left corner).
func setup(title1: Control, title2: Control, button: Control) -> void:
	title_line1 = title1
	title_line2 = title2
	play_button = button
	_title_base_y1 = title1.position.y
	_title_base_y2 = title2.position.y
	button.pivot_offset = button.size * 0.5


# Call every frame from the owner's _process(delta).
func tick(delta: float) -> void:
	# Gentle idle bob on the title: both lines move together, so the whole
	# title floats as one piece. ONE sin() per frame — golden-rule safe.
	_title_time += delta
	var bob: float = sin(_title_time * BOB_SPEED) * BOB_AMPLITUDE
	title_line1.position.y = _title_base_y1 + bob
	title_line2.position.y = _title_base_y2 + bob

	# Play button "come closer" pulse: count down; when it fires, first scale
	# UP exponentially (as if approaching), then wiggle, then scale back down
	# exponentially to 1.0.
	_play_wiggle_countdown -= delta
	if _play_wiggle_countdown <= 0.0:
		if _play_scale_t < 1.0:
			# Phase 1: grow toward the viewer (exponential ease-in).
			_play_scale_t += delta / SCALE_TIME
			var grow: float = ease(minf(_play_scale_t, 1.0), 4.0)
			play_button.scale = Vector2.ONE * lerpf(1.0, SCALE_MAX, grow)
			play_button.rotation = 0.0
			if _play_scale_t >= 1.0:
				_play_wiggle_phase = 0.0
		elif _play_wiggle_phase < 1.0:
			# Phase 2: wiggle while HOLDING the enlarged size.
			_play_wiggle_phase += delta / WIGGLE_TIME
			play_button.scale = Vector2.ONE * SCALE_MAX
			if _play_wiggle_phase >= 1.0:
				play_button.rotation = 0.0
				_play_shrink_t = 0.0
			else:
				var shrink: float = 1.0 - _play_wiggle_phase
				play_button.rotation = sin(_play_wiggle_phase * PI * 2.0 * WIGGLE_CYCLES) * WIGGLE_ANGLE * shrink
		else:
			# Phase 3: shrink back to original (exponential ease-out).
			_play_shrink_t += delta / SHRINK_TIME
			var down: float = ease(clampf(_play_shrink_t, 0.0, 1.0), -4.0)
			play_button.scale = Vector2.ONE * lerpf(1.0, SCALE_MAX, 1.0 - down)
			if _play_shrink_t >= 1.0:
				play_button.scale = Vector2.ONE
				_play_scale_t = 0.0
				_play_wiggle_phase = 0.0
				_play_shrink_t = 0.0
				_play_wiggle_countdown = WIGGLE_EVERY
