class_name SpeechBubble
extends Label3D
## The line over an NPC's head: up long enough to read, and only seen up close (it shows
## through walls). How it looks is its scene, scenes/npc/speech_bubble.tscn; the Consultant and
## every leprechaun have one, in their own colours. A talk (Talk) puts its lines here too.

const UP_CLOSE := &"read_up_close"   ## the group of every line you can only read from near: in third person the camera is further off than you are (ThirdPerson)

var time_left := 0.0   ## seconds until the line goes


func _ready() -> void:
	add_to_group(UP_CLOSE)
	hide_line()


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		hide_line()


## Show a line for `time` seconds, or longer if it takes longer to read.
func say(line: String, time := 0.0) -> void:
	text = line
	time_left = maxf(time, read_time(line))
	visible = true
	set_physics_process(true)


func hide_line() -> void:
	time_left = 0.0
	visible = false
	set_physics_process(false)


## Seconds it takes to read a line (the numbers are Talk's: Lab > World > People talking).
static func read_time(line: String) -> float:
	var talk: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"Talk")   # (by path: the tests name this class before the autoloads are there)
	return maxf(talk.line_min_time, talk.line_base_time + line.length() * talk.line_per_letter)
