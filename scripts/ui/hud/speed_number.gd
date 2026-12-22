class_name SpeedNumber
extends HudWidget
## Your speed as a number under the crosshair, turning orange as you go faster than you run.

@export_group("Speed number")
@export var show_speed := false           ## shows your speed as a number under the crosshair

const FAST := Color(1.0, 0.45, 0.2)
const FAST_AT := 15.0   ## this much faster than running (m/s) it's all orange

@onready var label: Label = $Number

var _color := Color.TRANSPARENT   # what it was last set to


func setup() -> void:
	label.visible = show_speed   # (paused from its first frame, the example in the scene would show)


func _process(_delta: float) -> void:
	label.visible = show_speed
	if not show_speed:
		return
	var speed := player.velocity.length()   # (up and down too: what damage and healing count)
	label.text = "%d" % int(speed)
	var col := Color.WHITE.lerp(FAST, snappedf(clampf((speed - player.run_speed) / FAST_AT, 0.0, 1.0), 0.05))
	if col != _color:   # (setting it lays the label out again)
		_color = col
		label.add_theme_color_override("font_color", col)
