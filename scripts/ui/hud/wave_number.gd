class_name WaveNumber
extends HudWidget
## The wave you're on in the endless mode (EndlessArena), top middle, with your best one under it. It jumps up as a new wave begins.
## Before the first one (online): who it waits for.

@export_group("Wave number")
@export var show_wave := true             ## shows the wave you're on in the endless mode, and your best one
@export_range(0.0, 1.0, 0.05) var wave_opacity := 1.0    ## how solid the wave number is. 0 = gone

const POP := 1.5         ## how big it gets as a new wave begins
const POP_TIME := 0.35

@onready var number: Label = $Number
@onready var best: Label = $Best

var _wave := 0   # the wave it shows
var _pop: Tween


func setup() -> void:
	number.hide()
	best.hide()


func lab_needs() -> Dictionary:
	return {"wave_opacity": {"show_wave": [true]}}


func _process(_delta: float) -> void:
	var a := player.fight as EndlessArena
	var on := show_wave and a != null and a.number > 0 and not a.lost   # (the death screen says it)
	var waits := Net.waves.waits_for() if show_wave and a != null and a.number == 0 else ""
	number.visible = on
	best.visible = (on and a.best_before > 0) or waits != ""
	if waits != "":
		modulate.a = wave_opacity
		best.text = waits
	if not on:
		_wave = 0
		return
	modulate.a = wave_opacity
	if a.number == _wave:
		return
	_wave = a.number
	number.text = "WAVE %d" % _wave
	best.text = "new best" if _wave > a.best_before and not a.practicing() else "best %d" % a.best_before
	if _pop != null:
		_pop.kill()
	number.pivot_offset = number.size * 0.5
	number.scale = Vector2.ONE * POP
	_pop = create_tween()
	_pop.tween_property(number, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
