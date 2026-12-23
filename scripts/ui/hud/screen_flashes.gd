class_name ScreenFlashes
extends HudWidget
## What flashes over the whole screen: white on a parry (its look: Lab > Hits & kills > When you parry), red when you're hit, and a cyan
## frame round the screen on a perfect dodge, with the word "dodge" if you switch it on.

@export_group("Red flash")
@export_range(0.0, 1.0, 0.01) var hurt_flash := 0.22       ## how red the whole screen flashes when you're hit. 0 = none
@export var hurt_flash_color := Color(1.0, 0.1, 0.2)       ## the colour of that flash
@export_range(0.0, 1.0, 0.01) var hurt_flash_fade_in := 0.0 ## how long that red takes to come up, in seconds. 0 = at once, more = it swells instead of flashing
@export_range(0.05, 2.0, 0.05) var hurt_flash_time := 0.35 ## how long that red takes to fade, in seconds

@export_group("Perfect dodge")
@export var dodge_word := false   ## shows the word "dodge" under the crosshair on a perfect dodge
@export_range(0.0, 1.0, 0.01) var dodge_fade_in := 0.0      ## how long the perfect dodge's frame and word take to appear, in seconds. 0 = at once
@export_range(0.05, 3.0, 0.05) var dodge_time := 0.5        ## how long they take to fade out, in seconds
@export_range(0.0, 1.0, 0.05) var dodge_frame := 0.45      ## how solid the cyan frame round the screen on a perfect dodge is. 0 = none

const FRAME := 28.0       ## how thick the dodge's frame is as it starts, in pixels
const WORD_SIZE := 26     ## the word "dodge": this big, times Prompt Size
const WORD_COLOR := Color(0.4, 1.0, 1.0)

var _hurt := HudFlash.new()
var _dodge := HudFlash.new()


func setup() -> void:
	player.hurt.connect(func(_amount: float) -> void: _hurt.start())
	player.perfect_dodged.connect(_dodge.start)


func _process(delta: float) -> void:
	_hurt.tick(delta, hurt_flash_fade_in, hurt_flash_time)
	_dodge.tick(delta, dodge_fade_in, dodge_time)
	queue_redraw()


func draw_widget() -> void:
	var parry := player.fight_feel.flash
	if parry > 0.0:
		var col := player.fight_feel.parry_flash_color
		draw_rect(Rect2(Vector2.ZERO, size), Color(col, parry * col.a))
	if _hurt.left > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(hurt_flash_color, hurt_flash * _hurt.left * hurt_flash_color.a * _hurt.risen(hurt_flash_fade_in)))
	if _dodge.left > 0.0:
		_draw_dodge()


func _draw_dodge() -> void:
	var t := FRAME * _dodge.left
	var col := Color(UiStyle.MOVE, dodge_frame * _dodge.left * _dodge.risen(dodge_fade_in))
	draw_rect(Rect2(0.0, 0.0, size.x, t), col)
	draw_rect(Rect2(0.0, size.y - t, size.x, t), col)
	draw_rect(Rect2(0.0, t, t, size.y - t * 2.0), col)
	draw_rect(Rect2(size.x - t, t, t, size.y - t * 2.0), col)
	if dodge_word:
		var a := _dodge.left * hud.prompt.prompt_opacity * _dodge.risen(dodge_fade_in)
		var edge := hud.crosshair.crosshair_edge_color
		draw_set_transform(middle() + Vector2(0.0, 60.0 - _dodge.left * 10.0), 0.0, Vector2.ONE * hud.prompt.prompt_size)
		UiStyle.centred_text(self, Vector2.ZERO, "dodge", WORD_SIZE, Color(WORD_COLOR, a), 6, Color(edge, edge.a * a))
		draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var red := {"hurt_flash": [LabKnobs.SOME]}
	var dodge := {LabKnobs.ANY: [{"dodge_word": [true]}, {"dodge_frame": [LabKnobs.SOME]}]}
	return {"hurt_flash_color": red, "hurt_flash_fade_in": red, "hurt_flash_time": red, "dodge_fade_in": dodge, "dodge_time": dodge}
