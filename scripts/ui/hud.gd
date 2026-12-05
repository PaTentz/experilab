class_name Hud
extends Control
## Crosshair, hitmarker, dash charge pips, speed lines, speed readout, kill counter.
## Listens to the player's gun via signals.

@export var player: Player

@onready var speed_label: Label = $SpeedLabel
@onready var kills_label: Label = $KillsLabel
@onready var help_label: Label = $HelpLabel

var _hit := 0.0
var _kill := false
var _crit := false
var _kills := 0
var _streaks: Array[Dictionary] = []
var _streak_intensity := 0.0
var _hurt := 0.0
var _parry := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if player != null:
		player.gun.hit_confirmed.connect(_on_hit_confirmed)
		player.hit_confirmed.connect(_on_hit_confirmed)
		player.hurt.connect(func(_amount: float) -> void: _hurt = 1.0)
		player.melee.parried.connect(func(_count: int) -> void: _parry = 1.0)
	_update_kills()
	_update_help()


## Controls line follows the current sprint setting (changeable live in the Dev Lab).
func _update_help() -> void:
	var sprint_mode: bool = player != null and player.sprint_mode
	var move := "SHIFT sprint   Q dash" if sprint_mode else "SHIFT/Q dash"
	help_label.text = "WASD move   SPACE jump   CTRL/C slide   %s   LMB shoot   SPACE near wall = wall-kick   F1 dev lab   ESC free mouse" % move


func _on_hit_confirmed(result: HitResult) -> void:
	_hit = 1.0
	_kill = result.killed
	_crit = result.crit
	if result.killed:
		_kills += 1
		_update_kills()


func _update_kills() -> void:
	kills_label.text = "POPPED: %d" % _kills


func _process(delta: float) -> void:
	_hit = maxf(_hit - delta * 5.0, 0.0)
	_hurt = maxf(_hurt - delta * 3.0, 0.0)
	_parry = maxf(_parry - delta * 2.5, 0.0)
	if player != null:
		if Engine.get_process_frames() % 30 == 0:
			_update_help()
		var spd := player.get_horizontal_speed()
		speed_label.text = "%d" % int(spd)
		var t := clampf((spd - player.run_speed) / 15.0, 0.0, 1.0)
		speed_label.add_theme_color_override("font_color", Color.WHITE.lerp(Color(1.0, 0.45, 0.2), t))
	_update_streaks(delta)
	queue_redraw()


## Speed-line streaks: each lives ~0.15 s, fades in/out and slides inward,
## so the effect flows instead of strobing every frame.
func _update_streaks(delta: float) -> void:
	var fxv := player.speed_fx() if player != null else 0.0
	_streak_intensity = lerpf(_streak_intensity, fxv, 1.0 - exp(-12.0 * delta))
	for i in range(_streaks.size() - 1, -1, -1):
		var s := _streaks[i]
		s["life"] -= delta
		s["r0"] -= delta * 0.6
		if s["life"] <= 0.0:
			_streaks.remove_at(i)
	var wanted := int(6.0 + 30.0 * _streak_intensity) if _streak_intensity > 0.02 else 0
	while _streaks.size() < wanted:
		var max_life := randf_range(0.1, 0.22)
		_streaks.append({
			"ang": randf() * TAU,
			"r0": randf_range(0.55, 0.85),
			"life": max_life,
			"max": max_life,
			"w": randf_range(1.5, 4.0),
		})


func _draw() -> void:
	var c := size * 0.5
	var outline := Color(0.1, 0.05, 0.2, 0.8)

	# Speed lines
	var edge := size.length() * 0.5
	for s: Dictionary in _streaks:
		var ang: float = s["ang"]
		var dirv := Vector2(cos(ang), sin(ang))
		var t: float = 1.0 - s["life"] / s["max"]
		var a := sin(t * PI) * 0.3 * _streak_intensity
		draw_line(c + dirv * edge * float(s["r0"]), c + dirv * edge, Color(1, 1, 1, a), s["w"])

	# Hurt flash
	if _hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.1, 0.2, 0.22 * _hurt))

	# Crosshair
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 5.0, c + d * 13.0, outline, 4.0)
		draw_line(c + d * 5.0, c + d * 13.0, Color(1, 1, 1, 0.95), 2.0)

	# Parry: cyan ring bursting out of the crosshair
	if _parry > 0.0:
		var pr := 18.0 + (1.0 - _parry) * 40.0
		draw_arc(c, pr, 0.0, TAU, 48, Color(0.3, 0.95, 1.0, _parry), 3.0 + 3.0 * _parry)

	# Hitmarker: white = hit, orange = headshot, big red = kill
	if _hit > 0.0:
		var hc := Color(1, 1, 1, _hit)
		var mark_len := 9.0
		var width := 3.0
		if _crit:
			hc = Color(1.0, 0.55, 0.1, _hit)
			mark_len = 12.0
		if _kill:
			hc = Color(1.0, 0.15, 0.25, _hit)
			mark_len = 16.0
			width = 4.0
		var r := 10.0 + (1.0 - _hit) * 6.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * r, c + n * (r + mark_len), outline, width + 2.0)
			draw_line(c + n * r, c + n * (r + mark_len), hc, width)

	# Dash charge pips: bottom center, under the speed readout (center stays crosshair-only)
	if player != null:
		var cyan := Color(0.3, 0.95, 1.0)
		var row := Vector2(size.x * 0.5, size.y - 64.0)
		for i in player.dash_charges_max:
			var p := row + Vector2((float(i) - float(player.dash_charges_max - 1) * 0.5) * 24.0, 0.0)
			var fill := clampf(player.dash_charges - float(i), 0.0, 1.0)
			draw_circle(p, 9.0, outline)
			if fill >= 1.0:
				draw_circle(p, 7.0, cyan)
			elif fill > 0.0:
				draw_arc(p, 6.0, -PI * 0.5, -PI * 0.5 + TAU * fill, 24, Color(cyan, 0.8), 2.5)

	# Health bar: bottom-left, above the controls line
	if player != null:
		var bar := Rect2(Vector2(24.0, size.y - 78.0), Vector2(240.0, 14.0))
		var frac := clampf(player.health / player.max_health, 0.0, 1.0)
		draw_rect(bar.grow(2.0), outline)
		var hp_col := Color(0.35, 1.0, 0.55).lerp(Color(1.0, 0.25, 0.3), 1.0 - frac)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), hp_col)
