class_name LavaWarning
extends HudWidget
## The red glow from the bottom of the screen while you stand in something that hurts, or the floor is about to turn to it, with its own
## word (LAVA!). Anything in the group "lava" can bring it: danger_under_player() above 0, and warning_text() for the word.

@export_group("Lava warning")
@export_range(0.0, 1.0, 0.05) var lava_opacity := 1.0    ## how strong the lava warning at the bottom is: 1 = as normal, 0 = gone
@export var lava_warning := true          ## a red band at the bottom of the screen and a word (LAVA!) when the floor under you is about to turn to lava, or you are in lava

const COLOR := Color(1.0, 0.2, 0.05)
const HIGH := 90.0          ## how far up it reaches, in pixels
const STEPS := 6
const BLINKS := 6.0         ## a second
const TEXT_SIZE := 22
const TEXT_UP := 120.0      ## how far the word is over the bottom, in pixels

var _on := false
var _word := ""


func _process(_delta: float) -> void:
	_on = lava_warning and _in_danger()
	redraw_while(_on)


## In danger now? Remembers the word of the worst of it.
func _in_danger() -> bool:
	var worst := 0
	_word = "LAVA!"
	for lava: Node in get_tree().get_nodes_in_group("lava"):
		var danger := int(lava.call("danger_under_player"))
		if danger > worst and lava.has_method("warning_text"):
			_word = str(lava.call("warning_text"))
		worst = maxi(worst, danger)
	return worst > 0


func draw_widget() -> void:
	if not _on:
		return
	var bright := fmod(Time.get_ticks_msec() / 1000.0 * BLINKS, 1.0) < 0.6
	for i in STEPS:   # a soft gradient up from the bottom edge
		var a := (0.28 if bright else 0.16) * (1.0 - i / float(STEPS)) * lava_opacity
		draw_rect(Rect2(0.0, size.y - HIGH * (i + 1) / STEPS, size.x, HIGH / STEPS), Color(COLOR, a))
	if _word != "":
		UiStyle.centred_text(self, Vector2(size.x * 0.5, size.y - TEXT_UP), _word, TEXT_SIZE, Color(COLOR.lightened(0.3), lava_opacity), 6, Color(0, 0, 0, 0.8 * lava_opacity))


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {"lava_opacity": {"lava_warning": [true]}}
