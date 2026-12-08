class_name ParkCatchScreen
extends CanvasLayer
## Caught: the screen goes green with "caught ×N" over it, then clears. Something can
## happen under the green (you're moved to a bench), and something when it's clear.

var _green: ColorRect
var _label: Label


func _init() -> void:
	layer = 80
	_green = ColorRect.new()
	_green.color = Color(0.12, 0.62, 0.22, 0.0)
	_green.set_anchors_preset(Control.PRESET_FULL_RECT)
	_green.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_green)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 56)
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.2, 0.06))
	_label.add_theme_constant_override("outline_size", 12)
	_label.modulate.a = 0.0
	add_child(_label)


## Green in, hold, green out (`time` seconds in all). under_green runs once it's fully
## green, done once it's clear.
func play(count: int, time: float, under_green: Callable, done: Callable) -> void:
	_label.text = "caught  x%d" % count
	var tw := create_tween()
	tw.tween_property(_green, "color:a", 1.0, 0.45)
	tw.parallel().tween_property(_label, "modulate:a", 1.0, 0.45)
	tw.tween_callback(under_green)
	tw.tween_interval(maxf(time - 0.9, 0.2))
	tw.tween_property(_green, "color:a", 0.0, 0.45)
	tw.parallel().tween_property(_label, "modulate:a", 0.0, 0.45)
	tw.tween_callback(done)
