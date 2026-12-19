extends Control
## Run overlay: the 3-2-1 before a fight. A Fight Kit fight's bar, death and win screens are
## the fight UI's (scripts/kit/fight_ui.gd). Pure _draw, reads the Run node every frame.
## (The old bosses' top bar, clock and end screen with its summary are in
## legacy/scripts/ui/run_ui.gd.)

## How solid the 3-2-1 before a fight is: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var countdown_opacity := 1.0
## How big the 3-2-1 is (1 = normal).
@export_range(0.2, 2.0, 0.05) var countdown_size := 1.0

var lab_section := "Countdown"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"

const OUTLINE := Color(0, 0, 0, 0.85)

var _run: Run


func _ready() -> void:
	add_to_group(LabKnobs.GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if _run == null or not is_instance_valid(_run):
		_run = get_tree().get_first_node_in_group("run") as Run
	if _run == null:
		return
	queue_redraw()


func _draw() -> void:
	if _run == null or _run.state != Run.State.WARMUP or _run.way_in != null:   # (its boss comes in instead of a 3-2-1)
		return
	var font := get_theme_default_font()
	var cx := size.x * 0.5
	var n := int(ceil(_run.warmup_left))
	var t := "%d" % n if n > 0 else "GO!"
	var s := 120.0 + 40.0 * fmod(_run.warmup_left, 1.0)
	_text_c(font, Vector2(cx, size.y * 0.42), t, int(s), UiStyle.GOLD)
	_text_c(font, Vector2(cx, size.y * 0.42 - 130), "get ready", 22, Color(1, 1, 1, 0.85))


func _text_c(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	sz = maxi(int(sz * countdown_size), 4)
	col.a *= countdown_opacity
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 5), Color(OUTLINE, OUTLINE.a * col.a))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## The death screen's headline: each fight's boss keeps its own in its FighterDef.
static func death_title(boss: String) -> String:
	for m in Modes.LIST:
		if m.is_kit() and m.fighter != null and m.boss.to_upper() == boss.to_upper() and m.fighter.death_title != "":
			return m.fighter.death_title
	return "YOU DIED"
