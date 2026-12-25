class_name SpeechBubble
extends Marker3D
## Where someone's words come out: a point over their head. What they say shows there in a bubble (PassingLines puts all of them on the screen and
## keeps them apart), long enough to read, and only up close. A talk (Talk) has its bubble at the same point, in the same colours.
## Someone new who talks: put scenes/npc/speech_bubble.tscn over their head, in their colours. How every bubble looks: resources/ui/bubble_look.tres.

const GROUP := &"speech_bubbles"
const UP_CLOSE := &"read_up_close"   ## the group of every name in the world you can only read from near: in third person the camera is further off than you are (ThirdPerson)

@export var paper := Color(1.0, 0.93, 0.8)         ## the colour of their bubble: pale, the words on it are black
@export var strip := Color(1.0, 0.78, 0.22)        ## the colour of the strip with their name on it
@export_range(1.0, 60.0, 0.5) var read_from := 5.0 ## you see what they say when you're within this many metres (it shows through walls). The Consultant has his own: Text Range
@export_range(0.0, 3.0, 0.05) var face := 0.45     ## their face is this far down from here, to the chin, in metres: no words go over it

var text := ""         ## what they say now
var who := ""          ## the name over it ("" = none: you see who it is)
var time_left := 0.0   ## seconds until the line goes
var since := 0         ## when it came up, in milliseconds


func _ready() -> void:
	add_to_group(GROUP)
	hide_line()


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		hide_line()


## Show a line for `time` seconds, or longer if it takes longer to read.
func say(line: String, time := 0.0) -> void:
	text = line
	time_left = maxf(time, read_time(line))
	since = Time.get_ticks_msec()
	visible = true
	set_physics_process(true)


func hide_line() -> void:
	time_left = 0.0
	visible = false
	set_physics_process(false)


## Are its words up now? (Not when who says them is gone from sight.)
func saying() -> bool:
	return text != "" and is_visible_in_tree()


## Where it is in this frame's picture.
func at() -> Vector3:
	return get_global_transform_interpolated().origin if is_physics_interpolated_and_enabled() else global_position


## Seconds it takes to read a line (the numbers are Talk's: Lab > World > People talking).
static func read_time(line: String) -> float:
	var talk: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"Talk")   # (by path: the tests name this class before the autoloads are there)
	return maxf(talk.line_min_time, talk.line_base_time + line.length() * talk.line_per_letter)
