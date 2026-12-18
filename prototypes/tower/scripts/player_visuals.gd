class_name PlayerVisuals
extends RefCounted

# The player's RENDERING bundle (P4 slice 2): the drag rubber band, the
# trajectory gauge, the flight trail and the squash&stretch spring —
# everything that DRAWS, nothing that plays. Pure RefCounted like the
# disaster modules: no node, no tree lookups; the player hands over the
# Line2D/AnimatedSprite2D nodes at setup and fills a FrameState each frame,
# so the whole bundle is headless-testable. The tuning knobs moved here from
# player.gd with the SAME defaults (player.tscn never overrode any, so no
# scene values migrated; tune these in code now, not the inspector).

# Squash & stretch spring (drag squeeze + landing/launch squish)
var squash_stiffness := 360.0
var squash_damping := 16.0
var squash_pivot := 16.0
var squash := 0.0
var squash_vel := 0.0

# Rubber band (the two-point drag line)
var rubber_band_width := 4.0:
	set(v):
		rubber_band_width = v
		if _rubber_band and _style_applied != AimStyle.ARROW:
			_configure_rubber_band()

# Trail (the fading flight ribbon)
var trail_enabled := true
var trail_length := 20
var trail_width := 12.0
var trail_color := Color(1.0, 0.85, 0.4, 0.6)
var trail_lifetime := 0.5

# AIM STYLE (2026-12-04, owner: "an option to change between the old and the new one").
#   CLASSIC = the old rubber band from the press point + the 10 px colour wedge.
#   ARROW   = a launch arrow drawn FROM THE KNIGHT in the launch direction: its LENGTH grows with
#             the pull, its colour steps green -> yellow -> orange -> red, a white pop when it hits
#             full, grey when the pull is too short to fling (snow's long minimum included).
#             It shows direction + power only, never the arc (rage rule). Same two Line2D nodes
#             (the band node becomes the arrow's black outline) + two tiny Polygon2D heads.
# One global choice, saved in user://tower_settings.cfg (Settings.load/save_aim_style).
enum AimStyle { CLASSIC = 0, ARROW = 1 }
static var aim_style := -1   # -1 = not read from the settings file yet

static func get_aim_style() -> int:
	if aim_style < 0:
		aim_style = TowerSettings.load_aim_style()
	return aim_style

static func set_aim_style(style: int) -> void:
	aim_style = style
	TowerSettings.save_aim_style(style)

const ARROW_GAP := 9.0     # starts just outside the knight's 14 px body
const ARROW_MIN := 8.0     # length at the smallest pull (head included)
const ARROW_MAX := 28.0    # length at full power
const ARROW_W := 2.0       # shaft width (world px; 6 screen px), +1 px black edge each side
const HEAD_LEN := 5.0
const HEAD_HALF := 3.0
const ARROW_POP_TIME := 0.15
const ARROW_DEAD := Color(0.55, 0.55, 0.62)
const ARROW_STEPS: Array[Color] = [
	Color(0.35, 0.95, 0.35),   # green  (< 1/3)
	Color(1.0, 0.9, 0.25),     # yellow (< 2/3)
	Color(1.0, 0.55, 0.15),    # orange (< full)
	Color(1.0, 0.2, 0.15),     # red    (full)
]

var _style_applied := -1
var _head_fill: Polygon2D
var _head_edge: Polygon2D
var _arrow_full := false
var _arrow_pop := 0.0

var _animated_sprite: AnimatedSprite2D
var _trajectory_line: Line2D
var _rubber_band: Line2D
var _trail_line: Line2D
var _trail_points: Array[Vector2] = []
var _trail_ages: Array[float] = []

# The per-frame snapshot the player mutates and passes to update() (ONE
# preallocated instance — no per-tick allocation on weak phones).
class FrameState extends RefCounted:
	var delta := 0.0
	var dragging := false
	var drag_origin := Vector2.ZERO  # drag_start (world px)
	var pull := Vector2.ZERO         # clamped drag pull
	var drag_ratio := 0.0            # pull length / max drag (0..1)
	var power := 0.0                 # power-curve value (0..1, hysteresis)
	var min_drag := 0.0              # the knight's min_sling_drag (a shorter pull does not fling; snow raises it)
	var no_fling := false            # standing with no fling left (rage, a dry step): nothing will fire
	var body_pos := Vector2.ZERO     # player.global_position
	var body_rotation := 0.0
	var shape_pos := Vector2.ZERO    # collision_shape.global_position
	var speed := 0.0                 # |linear_velocity|


func setup(animated_sprite: AnimatedSprite2D, trajectory_line: Line2D, rubber_band: Line2D, trail_line: Line2D) -> void:
	_animated_sprite = animated_sprite
	_trajectory_line = trajectory_line
	_rubber_band = rubber_band
	_trail_line = trail_line
	var taper := Slingshot.taper()
	_trail_line.width_curve = taper
	_trajectory_line.width_curve = taper
	_configure_rubber_band()
	squash_impulse(0.22)


func squash_impulse(amount: float) -> void:
	squash = amount
	squash_vel = 0.0


func update(s: FrameState) -> void:
	if s.dragging:
		squash = s.drag_ratio * 0.25
		squash_vel = 0.0
	_update_squash(s)
	var style := get_aim_style()
	if style != _style_applied:
		_apply_aim_style(style)
	if style == AimStyle.ARROW:
		_update_arrow(s)
	else:
		_update_trajectory(s)
		_update_rubber_band(s)
	_update_trail(s)

# Switches the two line nodes between the classic look and the arrow (only when the choice changes).
func _apply_aim_style(style: int) -> void:
	_style_applied = style
	if style == AimStyle.ARROW:
		_trajectory_line.width_curve = null
		_trajectory_line.width = ARROW_W
		_trajectory_line.z_index = 1
		_trajectory_line.begin_cap_mode = Line2D.LINE_CAP_NONE
		_trajectory_line.end_cap_mode = Line2D.LINE_CAP_NONE
		_rubber_band.texture = null
		_rubber_band.width = ARROW_W + 2.0
		_rubber_band.default_color = Color.BLACK
		_rubber_band.z_index = 0   # the black edge sits under the coloured shaft
		if _head_fill == null:
			_head_edge = Polygon2D.new()
			_head_edge.color = Color.BLACK
			_rubber_band.add_child(_head_edge)   # (both lines are top-level at the origin: world coords)
			_head_fill = Polygon2D.new()
			_trajectory_line.add_child(_head_fill)
	else:
		_trajectory_line.width_curve = Slingshot.taper()
		_trajectory_line.z_index = 1
		_rubber_band.z_index = 1
		_configure_rubber_band()
		if _head_fill:
			_head_fill.hide()
			_head_edge.hide()
	_trajectory_line.hide()
	_rubber_band.hide()

# The launch arrow. Too short to fling (below the knight's min_sling_drag, e.g. on snow, or at the
# poke floor), or no fling left to fire = grey. The knight's min drag comes in the FrameState (s.min_drag).
func _update_arrow(s: FrameState) -> void:
	if not s.dragging or s.pull.length() < 1.0:
		_trajectory_line.hide()
		_rubber_band.hide()
		_head_fill.hide()
		_head_edge.hide()
		_arrow_full = false
		_arrow_pop = 0.0
		return
	var p: float = clampf(s.power, 0.0, 1.0)
	var dead: bool = s.no_fling or s.pull.length() < s.min_drag or p <= Slingshot.POWER_FLOOR
	if p >= 1.0 and not _arrow_full:
		_arrow_pop = 1.0          # just reached full: white pop + a short stretch
	_arrow_full = p >= 1.0
	_arrow_pop = maxf(_arrow_pop - s.delta / ARROW_POP_TIME, 0.0)

	var dir: Vector2 = -s.pull.normalized()
	var side: Vector2 = dir.orthogonal()
	var start: Vector2 = s.shape_pos + dir * ARROW_GAP
	var length: float = lerpf(ARROW_MIN, ARROW_MAX, p) + _arrow_pop * 3.0
	var tip: Vector2 = start + dir * length
	var base: Vector2 = tip - dir * HEAD_LEN
	var col: Color = ARROW_DEAD
	if not dead:
		col = ARROW_STEPS[3] if p >= 1.0 else ARROW_STEPS[mini(int(p * 3.0), 2)]
		col = col.lerp(Color.WHITE, _arrow_pop)

	_trajectory_line.clear_points()
	_trajectory_line.add_point(start.round())
	_trajectory_line.add_point(base.round())
	_trajectory_line.default_color = col
	_trajectory_line.width = ARROW_W
	_rubber_band.clear_points()
	_rubber_band.add_point((start - dir).round())
	_rubber_band.add_point(base.round())
	var half: float = HEAD_HALF * (1.0 + _arrow_pop * 0.5)
	_head_fill.polygon = PackedVector2Array([tip.round(), (base + side * half).round(), (base - side * half).round()])
	_head_fill.color = col
	var e_tip: Vector2 = tip + dir * 1.5
	var e_base: Vector2 = base - dir
	_head_edge.polygon = PackedVector2Array([e_tip.round(), (e_base + side * (half + 1.5)).round(), (e_base - side * (half + 1.5)).round()])
	_trajectory_line.show()
	_rubber_band.show()
	_head_fill.show()
	_head_edge.show()

func _update_squash(s: FrameState) -> void:
	if _animated_sprite == null:
		return
	var d: float = minf(s.delta, 0.033)
	var force: float = -squash_stiffness * squash - squash_damping * squash_vel
	squash_vel += force * d
	squash += squash_vel * d
	# Body rotation first, then world-aligned squash after it (S·R)
	var sx := 1.0 + squash
	var sy := 1.0 - squash
	var cos_t := cos(s.body_rotation)
	var sin_t := sin(s.body_rotation)
	_animated_sprite.transform = Transform2D(
		Vector2(sx * cos_t, sy * sin_t),
		Vector2(-sx * sin_t, sy * cos_t),
		Vector2(
			s.body_pos.x + 12.0 * sin_t,
			s.body_pos.y - 12.0 * cos_t + squash_pivot * squash
		)
	)

func _configure_rubber_band() -> void:
	var h := maxi(3, int(round(rubber_band_width)))
	var img := Image.create(16, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var c: Color
		if y == 0 or y == h - 1:
			c = Color.BLACK
		elif h > 3 and y == 1:
			c = Color(0.45, 0.95, 0.9)
		elif h > 3 and y == h - 2:
			c = Color(0.1, 0.5, 0.47)
		else:
			c = Color(0.2, 0.75, 0.7)
		img.fill_rect(Rect2i(0, y, 16, 1), c)
	_rubber_band.texture = ImageTexture.create_from_image(img)
	_rubber_band.texture_mode = Line2D.LINE_TEXTURE_TILE
	_rubber_band.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rubber_band.width = float(h)
	_rubber_band.joint_mode = Line2D.LINE_JOINT_SHARP
	_rubber_band.begin_cap_mode = Line2D.LINE_CAP_NONE
	_rubber_band.end_cap_mode = Line2D.LINE_CAP_NONE
	_rubber_band.default_color = Color.WHITE

func _update_rubber_band(s: FrameState) -> void:
	if not s.dragging:
		_rubber_band.hide()
		return
	_rubber_band.show()
	_rubber_band.clear_points()
	if s.pull.length() < 1.0:
		_rubber_band.hide()
		return
	var power: float = s.power
	var base_w: float = float(maxi(3, int(round(rubber_band_width))))
	_rubber_band.width = base_w + power * 2.0
	_rubber_band.default_color = Color(0.8, 0.8, 0.8).lerp(Color.WHITE, power)
	var end: Vector2 = s.drag_origin + s.pull
	# At full power the band quivers like an elastic about to snap
	if power >= 1.0:
		var side: Vector2 = s.pull.normalized().orthogonal()
		end += side * randf_range(-1.0, 1.0)
	_rubber_band.add_point(s.drag_origin.round())
	_rubber_band.add_point(end.round())

func _update_trajectory(s: FrameState) -> void:
	if not s.dragging:
		_trajectory_line.hide()
		return
	if s.pull.length() < 1.0:
		_trajectory_line.hide()
		return
	_trajectory_line.show()
	_trajectory_line.width = 6.0
	_trajectory_line.clear_points()
	# Pure drag gauge: linear length, green->red by power, white-hot pulse at max
	##_trajectory_line.add_point(s.drag_origin)
	##_trajectory_line.add_point(s.drag_origin - s.pull * 0.8)
	var direction := s.pull.normalized()
	var fixed_length := 10.0  # pixels - whatever you want
	_trajectory_line.add_point(s.drag_origin)
	_trajectory_line.add_point(s.drag_origin - direction * fixed_length)
	
	var power: float = s.power
	if s.no_fling:
		_trajectory_line.default_color = ARROW_DEAD
	elif power >= 1.0:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
		_trajectory_line.default_color = Color.WHITE.lerp(Color(1.0, 0.55, 0.15), pulse)
	else:
		_trajectory_line.default_color = Color.from_hsv(remap(power, 0.0, 1.0, 0.33, 0.0), 1.0, 1.0)

func _update_trail(s: FrameState) -> void:
	if not trail_enabled:
		_trail_line.hide()
		return
	if _trail_points.is_empty() or _trail_points[0].distance_squared_to(s.shape_pos) > 1.0:
		_trail_points.push_front(s.shape_pos)
		_trail_ages.push_front(0.0)
	var i := _trail_points.size() - 1
	while i >= 0:
		_trail_ages[i] += s.delta
		if _trail_ages[i] > trail_lifetime:
			_trail_points.remove_at(i)
			_trail_ages.remove_at(i)
		i -= 1
	while _trail_points.size() > trail_length:
		_trail_points.pop_back()
		_trail_ages.pop_back()
	_trail_line.clear_points()
	for pt in _trail_points:
		_trail_line.add_point(pt)
	_trail_line.default_color = trail_color
	_trail_line.default_color.a = clampf(s.speed / 400.0, 0.0, trail_color.a)
	_trail_line.width = trail_width
	_trail_line.visible = _trail_points.size() >= 2
