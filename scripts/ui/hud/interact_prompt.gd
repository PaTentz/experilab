class_name InteractPrompt
extends HudWidget
## The words under the crosshair for what you can use here ("e  enter molto"). Gone while you talk: the talk shows its own keys.

@export_group("Words under the crosshair")
@export var interact_prompt := true        ## shows a prompt like "e  enter molto" when something you can use is in reach
@export_range(0.0, 1.0, 0.05) var prompt_fade_in := 0.0    ## how long that prompt takes to appear, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_fade_out := 0.0   ## how long that prompt takes to go away, in seconds. 0 = at once
@export_range(0.0, 1.0, 0.05) var prompt_opacity := 1.0   ## how solid that prompt is (and the word "dodge", when it's on): 1 = solid, 0 = gone
@export_range(0.3, 4.0, 0.05) var prompt_size := 1.0      ## how big they are (1 = normal)

const BELOW := 96.0     ## how far under the crosshair, in pixels
const TEXT_SIZE := 16

var _text := ""     # the last one there was: it's still there while it fades out
var _up := 0.0      # how visible it is, 0..1


func _process(delta: float) -> void:
	if _allowed():
		_follow(player.interactor.prompt(), delta)
	redraw_while(_up > 0.0 and _allowed())


func _allowed() -> bool:
	return interact_prompt and not Talk.is_open and player.interactor != null


func _follow(text: String, delta: float) -> void:
	if text != "":
		_text = text
		_up = minf(_up + delta / prompt_fade_in, 1.0) if prompt_fade_in > 0.0 else 1.0
	else:
		_up = maxf(_up - delta / prompt_fade_out, 0.0) if prompt_fade_out > 0.0 else 0.0


func draw_widget() -> void:
	if _up <= 0.0 or not _allowed():
		return
	var edge := hud.crosshair.crosshair_edge_color
	var a := prompt_opacity * _up
	draw_set_transform(middle() + Vector2(0.0, BELOW), 0.0, Vector2.ONE * prompt_size)
	UiStyle.centred_text(self, Vector2.ZERO, _text, TEXT_SIZE, Color(1, 1, 1, 0.95 * a), 5, Color(edge, edge.a * a))
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (The word "dodge" goes by this one's opacity and size.)
func lab_needs() -> Dictionary:
	var words := {LabKnobs.ANY: [{"interact_prompt": [true]}, {"dodge_word": [true]}]}
	return {"prompt_fade_in": {"interact_prompt": [true]}, "prompt_fade_out": {"interact_prompt": [true]}, "prompt_opacity": words, "prompt_size": words}
