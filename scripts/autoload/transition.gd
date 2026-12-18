extends CanvasLayer
## Scene changes go through here: fade to black, swap the scene, stay black until the new
## scene runs smoothly (the first frames hitch while the GPU builds new effects), fade in.
## A small "loading…" sits in the corner while black (the freezes happen then: the screen
## can't redraw mid-freeze, so it has to be up before). Tuned from the Lab's "Transition" section.
## Files read on a thread (Run.warm: the next place) are waited for while black, not inside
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

enum Phase { IDLE, OUT, WAIT, IN }

var phase := Phase.IDLE
var force_fades := false   ## tests: fade even when headless (headless swaps instantly to keep tests fast)

var _target := ""          ## scene to load; "" = reload the current one
var _reads: Array[String] = []   ## files being read on a thread for the next scene (wait_for_read)
var _just_read := false   ## they were still being read last frame: the end of a read lands on the main thread, so the swap takes the frame after
var _alpha := 0.0
var _wait_t := 0.0
var _smooth := 0
var _last_us := 0
var _rect: ColorRect
var _label: Label


func _ready() -> void:
	layer = 120   # over the HUD, pause menu and Lab
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_label = Label.new()
	_label.text = "loading…"
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_label.offset_left = -520.0
	_label.offset_top = -56.0
	_label.offset_right = -32.0
	_label.offset_bottom = -28.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	add_child(_label)
	_show(0.0)


func busy() -> bool:
	return phase != Phase.IDLE


## Load this scene (res:// path), or reload the current one with "".
func go(path: String = "") -> void:
	_pull_lab_tuning()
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


## A file the next scene needs is being read on a thread (ResourceLoader.load_threaded_request):
## once black, the swap waits for it (up to max_wait), so the read isn't inside the swap's frame.
func wait_for_read(path: String) -> void:
	if path != "" and not _reads.has(path):
		_reads.append(path)


func _still_reading() -> bool:
	for p: String in _reads.duplicate():
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_reads.erase(p)
	return not _reads.is_empty()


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
			var reading := _still_reading()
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
			_smooth = _smooth + 1 if dt < 1.0 / 40.0 else 0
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


## The Lab only binds its sections inside a fight; on the main menu read its saved
## tuning for this section directly so the first fade already uses it.
func _pull_lab_tuning() -> void:
	var ov: Variant = Lab._overrides.get("Transition", {})
	if ov is Dictionary:
		for k: String in ov:
			set(k, ov[k])


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Transition"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in
