extends CanvasLayer
## Scene changes go through here: fade to black, swap the scene, stay black until the new
## scene runs smoothly (the first frames hitch while the GPU builds new effects), fade in.
## A small "loading…" sits in the corner while black (the freezes happen then: the screen
## can't redraw mid-freeze, so it has to be up before). Tuned from the Lab's "Transition" section.
## The black and the label are a scene (scenes/ui/transition.tscn).
## Files read in the background (BackgroundReader: the next place, what it brings in) are waited for while black, not inside
## the swap's frame (a frozen frame instead of a "loading…" screen).

@export var enabled := true                                ## fade to black when switching scenes (off: they swap instantly)
@export_range(0.0, 1.0) var fade_out := 0.15               ## seconds to fade to black
@export_range(0.0, 1.0) var fade_in := 0.25                ## seconds to fade back in from black
@export_range(1, 20) var smooth_frames := 8                ## waits for this many smooth frames in a row before fading back in, so you don't see the loading stutter
@export_range(0.1, 3.0) var max_wait := 2.0                ## stops waiting for smooth frames after this many seconds
@export var loading_text := true                           ## shows "loading…" in the corner while the screen is black
@export var color := Color(0.03, 0.02, 0.06)   ## the colour of the fade

signal started   ## leaving this scene (the music fades out)
signal swapped   ## the new scene is in (still black)
signal finished  ## faded back in

const SCENE := preload("res://scenes/ui/transition.tscn")   ## the black and the "loading…" label: edit them there

enum Phase { IDLE, OUT, WAIT, IN }

var phase := Phase.IDLE
var force_fades := false   ## tests: fade even when headless (headless swaps instantly to keep tests fast)

var _target := ""          ## scene to load; "" = reload the current one
var _just_read := false   ## files were still being read last frame: the end of a read lands on the main thread, so the swap takes the frame after
var _alpha := 0.0
var _wait_t := 0.0
var _smooth := 0
var _last_us := 0
var _rect: ColorRect
var _label: Label


func _ready() -> void:
	layer = UiLayers.TRANSITION
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := SCENE.instantiate()
	add_child(root)
	_rect = root.get_node("%Black")
	_label = root.get_node("%Loading")
	_show(0.0)
	PlayAlone.begin.call_deferred(get_tree())   # (once the first scene is there)


func busy() -> bool:
	return phase != Phase.IDLE


## On its way to black, or black: whoever comes in waits, or you would miss it.
func is_black() -> bool:
	return phase == Phase.OUT or phase == Phase.WAIT


## Black, and the next place still being read: nothing on the screen moves.
func is_waiting() -> bool:
	return phase == Phase.OUT and _alpha >= 1.0


## Load this scene (res:// path), or reload the current one with "".
func go(path: String = "") -> void:
	started.emit()
	_target = path
	if phase == Phase.WAIT or phase == Phase.IN:   # (this scene is only just in, and already off to another: back to black, from as dark as it is now)
		phase = Phase.OUT
		_wait_t = 0.0
	if busy():
		return   # already on the way: the newest target wins
	if not enabled or (DisplayServer.get_name() == "headless" and not force_fades):
		_swap()
		finished.emit()
		return
	phase = Phase.OUT
	_wait_t = 0.0
	_last_us = Time.get_ticks_usec()
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP   # no clicks through while fading


func reload() -> void:
	go("")


func _process(_delta: float) -> void:
	if phase == Phase.IDLE:
		return
	# Real time: slow-mo and pause mustn't stretch the fade; a loading hitch counts in full.
	var now := Time.get_ticks_usec()
	var dt := (now - _last_us) / 1_000_000.0
	_last_us = now
	match phase:
		Phase.OUT:
			_show(_alpha + dt / maxf(fade_out, 0.001))
			var reading: bool = BackgroundReader.holds_up() or Look.comic.world.behind   # (or the comic still paints what was read)
			var hold := (reading or _just_read) and _wait_t < max_wait
			_just_read = reading
			if _alpha >= 1.0 and hold:   # (black: "loading…" while the files finish, and one frame more)
				_label.visible = loading_text
				_wait_t += dt
			elif _alpha >= 1.0:
				_label.visible = loading_text
				_swap()
				phase = Phase.WAIT
				_wait_t = 0.0
				_smooth = 0
				swapped.emit()
		Phase.WAIT:
			_wait_t += dt
			_smooth = _smooth + 1 if dt < 1.0 / 40.0 and not BackgroundReader.holds_up() else 0   # (what the place reads for itself stutters as it comes in: an arcade game, 0.4 s)
			if _smooth >= smooth_frames or _wait_t >= max_wait:
				phase = Phase.IN
				_label.visible = false
		Phase.IN:
			_show(_alpha - dt / maxf(fade_in, 0.001))
			if _alpha <= 0.0:
				phase = Phase.IDLE
				_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				finished.emit()


func _swap() -> void:
	BackgroundReader.settle()   # (still reading after max_wait, or something else)
	if _target == "":
		if get_tree().current_scene != null:
			get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(_target)


func _show(a: float) -> void:
	_alpha = clampf(a, 0.0, 1.0)
	_rect.color = Color(color, _alpha)
	visible = _alpha > 0.0
	if _alpha <= 0.0:
		_label.visible = false


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


func _exit_tree() -> void:
	# The game closes.
	BackgroundReader.stop()
	# Godot 4.8 never ends when more work is still queued for its low-priority threads than there are of those (3 of 12): the drawing
	# pipelines a new exe makes, sounds, cuts. They take it in turn, so once this last bit is done nothing is queued any more.
	# (Drawn on a core of its own, the last picture may still have to ask for its pipelines: that one ends first.)
	RenderingServer.force_sync()
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Transition"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in
