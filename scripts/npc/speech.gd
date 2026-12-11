class_name Speech
## The lines NPCs say over their heads (the leprechauns, the Consultant): one look and one
## reading time for all of them. Compact, shown only up close (they show through walls),
## and up long enough for a person to read.

const RANGE := 5.0          ## a line shows only when you're this close, in metres
const FONT := 20            ## its font size (on screen, it stays the same size at any distance)
const WIDTH := 340.0        ## how wide a line gets before it wraps
const PIXEL := 0.0028       ## how big it draws on screen (fixed size: the same at any distance)


## Seconds a line stays up: enough to read it (the timing is Talk's, Lab > Talking).
static func read_time(text: String) -> float:
	var talk: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Talk")   # (by path: Speech loads without the autoloads too)
	if talk == null:
		return maxf(4.0, 3.3 + text.length() * 0.068)
	return maxf(talk.line_min_time, talk.line_base_time + text.length() * talk.line_per_letter)


## Make a line label compact and only seen up close.
static func style(l: Label3D) -> void:
	l.pixel_size = PIXEL
	l.font_size = FONT
	l.outline_size = 7
	l.width = WIDTH
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.visibility_range_end = RANGE
	l.visibility_range_end_margin = 0.5
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
