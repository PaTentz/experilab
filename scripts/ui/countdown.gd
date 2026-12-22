class_name Countdown
extends Control
## The 3-2-1 before a run (none when its boss comes in with a scene of his own). A boss's bar and the screens a fight ends with are
## FightUi's.

## How solid the 3-2-1 before a fight is: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var countdown_opacity := 1.0
## How big the 3-2-1 is (1 = normal).
@export_range(0.2, 2.0, 0.05) var countdown_size := 1.0

var lab_section := "Countdown"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"

const OUTLINE := Color(0, 0, 0, 0.85)

var _run: Run
var _was_on := false


func _ready() -> void:
	add_to_group(LabKnobs.GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	_run = get_tree().get_first_node_in_group("run") as Run
	var on := _counting()
	if on or _was_on:   # (once more as it ends, to wipe it)
		queue_redraw()
	_was_on = on


func _counting() -> bool:
	return _run != null and _run.state == Run.State.WARMUP and _run.way_in == null


func _draw() -> void:
	if not _counting():
		return
	var at := Vector2(size.x * 0.5, size.y * 0.42)
	var n := ceili(_run.warmup_left)
	_say(at, "%d" % n if n > 0 else "GO!", int(120.0 + 40.0 * fmod(_run.warmup_left, 1.0)), UiStyle.GOLD)
	_say(at - Vector2(0.0, 130.0), "get ready", 22, Color(1, 1, 1, 0.85))


func _say(at: Vector2, text: String, px: int, col: Color) -> void:
	px = maxi(int(px * countdown_size), 4)
	col.a *= countdown_opacity
	@warning_ignore("integer_division")
	UiStyle.centred_text(self, at, text, px, col, maxi(4, px / 5), Color(OUTLINE, OUTLINE.a * col.a))
