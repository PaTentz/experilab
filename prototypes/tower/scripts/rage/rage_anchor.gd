class_name RageAnchor
extends Area2D

# A SKY ANCHOR (rage tower, section "Sky Anchors"): a ring in mid-air. Fly into it and it CATCHES
# the knight — all motion stops, the knight hangs upright in the ring — and gives a fling charge:
# aim calmly, then fling on. Hang too long (HOLD_TIME with no finger down) and it lets go.
#
# The ring itself has no rules and does no processing (performance rule): it only reports "a body
# entered me". The KNIGHT decides (player.gd anchor_catch, and the measuring twin the same way): a
# ring it has used is SPENT for it until it next stands on a floor, so a missed fling from a ring
# is a real fall, not a free retry. The knight also tells the ring how to look (spent, hold clock).
#
# Held position: the knight's feet exactly where they would be standing on a platform at the
# ring's row — so every reach rule for platforms applies to a fling from a ring unchanged.

const CATCH_R := 6.0      # px, the default circle: with the knight's 14 px box a catch is ~6..15 px off-centre
const DRAW_R := 9.0
const HOLD_TIME := 3.0    # s the ring holds you while no finger is down (aiming pauses the clock)
# A ring cannot stop a knight moving faster than a full-power fling (324 px/s). A fling caught ABOVE
# where it started is always slower (it lost speed climbing), so every planned catch works; a real
# FALL from more than ~3 rows rips straight through — falls stay falls ("the higher, the harder").
const MAX_CATCH_SPEED := 330.0
const COLOR_READY := Color(1.0, 0.86, 0.35)
const COLOR_SPENT := Color(1.0, 0.86, 0.35, 0.25)
const COLOR_CLOCK := Color(1.0, 1.0, 1.0)
const COLOR_CLOCK_LOW := Color(1.0, 0.35, 0.25)   # the last third of the hold: about to let go
const COLOR_CLOCK_TRACK := Color(1.0, 1.0, 1.0, 0.22)
# READABILITY (2026-12-01; fair hazards need a readable cue BEFORE it matters, the same cue every time):
# while the knight is falling too fast to be caught, every ready ring is drawn BROKEN (4 dashes) —
# "this will not catch you" — and a ring it rips through flashes.
const COLOR_TOO_FAST := Color(0.75, 0.80, 0.95, 0.55)
const COLOR_RIP := Color(1.0, 0.45, 0.35)
const BOX_CENTRE_ABOVE_ORIGIN := 12.0   # player.tscn: the 14x14 box sits 12 px above the body origin

var spec_index := -1
var catch_r := CATCH_R   # this ring's circle (a section may set smaller rings: harder catches)
var _spent := false
var _too_fast := false
var _rip := 0.0      # 1 -> 0: the flash after a knight ripped through
var _clock := -1.0   # 0..1 of the hold left while holding, else < 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 | 4   # the knight (2) and the jump bot's twins (4)
	monitorable = false
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = catch_r
	cs.shape = c
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body.has_method("anchor_catch"):
		body.anchor_catch(self)
		# the real knight came through too fast to hold (twins are on layer 4 and never flash)
		if body is TowerPlayer and not _spent and (body as TowerPlayer).linear_velocity.length() > MAX_CATCH_SPEED:
			_flash_rip()


# Drawn broken while the knight is too fast to be caught (RageManager tells every ring on a change).
func set_too_fast(v: bool) -> void:
	if v != _too_fast:
		_too_fast = v
		queue_redraw()


func _flash_rip() -> void:
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		_rip = t
		queue_redraw(), 1.0, 0.0, 0.4)


# Where a held knight's body origin goes (its box centred on the ring).
func hold_origin() -> Vector2:
	return global_position + Vector2(0.0, BOX_CENTRE_ABOVE_ORIGIN)


func set_spent(v: bool) -> void:
	if v != _spent:
		_spent = v
		queue_redraw()


# frac = share of the hold time left (1 = just caught), or < 0 when not holding.
func show_clock(frac: float) -> void:
	if absf(frac - _clock) > 0.01 or (frac < 0.0) != (_clock < 0.0):
		_clock = frac
		queue_redraw()


func _draw() -> void:
	if _spent:
		draw_arc(Vector2.ZERO, DRAW_R, 0.0, TAU, 24, COLOR_SPENT, 2.0)
	elif _too_fast and _clock < 0.0:
		for k in 4:   # broken: four dashes with gaps
			var a0 := TAU * k / 4.0 + 0.3
			draw_arc(Vector2.ZERO, DRAW_R, a0, a0 + TAU / 4.0 - 0.6, 6, COLOR_TOO_FAST, 2.0)
	else:
		draw_arc(Vector2.ZERO, DRAW_R, 0.0, TAU, 24, COLOR_READY, 2.0)
	if _rip > 0.0:
		draw_arc(Vector2.ZERO, DRAW_R + 4.0 * (1.0 - _rip), 0.0, TAU, 24, Color(COLOR_RIP, _rip), 2.0)
	if _clock >= 0.0:
		# the hold clock: a full faint track and the share left on it, thick enough to read on a stream;
		# its last third turns red, a warning before the ring lets go
		var r := DRAW_R + 4.0
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, COLOR_CLOCK_TRACK, 2.0)
		draw_arc(Vector2.ZERO, r, -PI * 0.5, -PI * 0.5 + TAU * _clock, 32, COLOR_CLOCK if _clock > 1.0 / 3.0 else COLOR_CLOCK_LOW, 2.5)
