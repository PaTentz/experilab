class_name HitchWatch
extends RefCounted
## What a slow frame was busy with, for the recording (Telemetry): what happened in it and in the one before (shots, hits,
## swaps, jumps), how many nodes came in, which scenes for the first time (their effects are the usual suspects: the graphics
## card builds them then), and where the time went. While the picture is drawn on a core of its own (Swarm.apart) a slow one is only
## felt a frame later: then it's the two before.

var _now := {}             ## tag -> how often, this frame
var _before := {}          ## ... and the frame before
var _long_before := {}     ## ... and the one before that (drawn on a core of its own)
var _spawned := 0
var _spawned_before := 0
var _spawned_long_before := 0
var _new: Array[String] = []          ## scenes seen for the first time
var _new_before: Array[String] = []
var _new_long_before: Array[String] = []
var _seen := {}
var _last_us := 0


## Something happened this frame.
func note(tag: String) -> void:
	if _now.size() < 16 or _now.has(tag):
		_now[tag] = int(_now.get(tag, 0)) + 1


func came_in(n: Node) -> void:
	_spawned += 1
	var scene := n.scene_file_path
	if scene != "" and not _seen.has(scene):
		_seen[scene] = true
		if _new.size() < 8:
			_new.append(scene.get_file().get_basename())


## How long the last frame really took (ms; a frame's delta is scaled by hit-stop). Once a frame.
func frame_ms() -> float:
	var us := Time.get_ticks_usec()
	var ms := (us - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = us
	return ms


## The next frame begins. (They change places and the oldest is emptied: nothing new made every frame.)
func turn() -> void:
	var t := _long_before
	_long_before = _before
	_before = _now
	_now = t
	_now.clear()
	_spawned_long_before = _spawned_before
	_spawned_before = _spawned
	_spawned = 0
	var n := _new_long_before
	_new_long_before = _new_before
	_new_before = _new
	_new = n
	_new.clear()


## The report on a frame that took `ms`.
func report(ms: int, vp: RID) -> Dictionary:
	var late := Swarm.apart
	var d := {"ms": ms, "spawned": _spawned_before + _spawned + (_spawned_long_before if late else 0)}
	var happened := _before.duplicate()
	for other: Dictionary in ([_now, _long_before] if late else [_now]):
		for k: String in other:
			happened[k] = int(happened.get(k, 0)) + int(other[k])
	if not happened.is_empty():
		d["before"] = happened
	var fresh: Array = (_new_long_before if late else []) + _new_before + _new
	if not fresh.is_empty():
		d["new"] = fresh
	d["cost"] = {"proc": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
		"phys": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1),
		"draw_cpu": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), 0.1),
		"gpu": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp), 0.1),
		"calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	d["win"] = {"focus": DisplayServer.window_is_focused(), "mode": DisplayServer.window_get_mode(), "mouse": Input.mouse_mode, "paused": Screens.is_waiting()}
	return d
