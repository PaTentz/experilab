class_name ParkCatchScreen
extends CanvasLayer
## Caught by the leprechauns: the screen goes green with the count over it, then clears
## (scenes/npc/park_catch_screen.tscn). LeprechaunPark moves you to a bench under the green.

@onready var _green: ColorRect = $Green
@onready var _count: Label = $Count


func _ready() -> void:
	hide()


## Green in, hold, green out (`time` seconds in all). under_green runs once it's fully
## green, done once it's clear.
func play(count: int, time: float, under_green: Callable, done: Callable) -> void:
	_count.text = "caught  x%d" % count
	_green.color.a = 0.0
	_count.modulate.a = 0.0
	show()
	var tw := create_tween()
	tw.tween_property(_green, "color:a", 1.0, 0.45)
	tw.parallel().tween_property(_count, "modulate:a", 1.0, 0.45)
	tw.tween_callback(under_green)
	tw.tween_interval(maxf(time - 0.9, 0.2))
	tw.tween_property(_green, "color:a", 0.0, 0.45)
	tw.parallel().tween_property(_count, "modulate:a", 0.0, 0.45)
	tw.tween_callback(hide)
	tw.tween_callback(done)
