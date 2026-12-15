extends Logger
## Catches errors and warnings (script errors, push_error / push_warning, engine errors) so
## the run recording shows what went wrong on a friend's PC, with where it happened.
## Telemetry owns it: OS.add_logger() while recording, drain() once a frame on the main
## thread (Godot may call the _log_* functions from any thread, so they only queue).
##
## Each distinct error (same place, same text) is written FULL_REPEATS times; after that it
## is only counted, so one error firing every frame can't flood the file. counts() has the
## totals for the end of the session.

const FULL_REPEATS := 3      ## times one error is written out in full
const MAX_DISTINCT := 300    ## distinct errors tracked per session (then only counted together, as "other")
const MAX_QUEUE := 200
const TYPES := ["error", "warning", "script", "shader"]

var _mutex := Mutex.new()
var _queue: Array = []        ## entries waiting for the main thread
var _seen := {}               ## key -> times seen
var _dropped := 0


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
	var msg := rationale if rationale != "" else code
	var where := "%s:%d" % [file, line]
	if function != "":
		where += " @ " + function
	var trace := PackedStringArray()
	for bt: Variant in script_backtraces:   # the GDScript call stack, when the build tracks it
		if bt is ScriptBacktrace and (bt as ScriptBacktrace).get_frame_count() > 0:
			var sb := bt as ScriptBacktrace
			for i in mini(sb.get_frame_count(), 6):
				trace.append("%s:%d @ %s" % [sb.get_frame_file(i), sb.get_frame_line(i), sb.get_frame_function(i)])
			break
	if not trace.is_empty():   # a script's own line beats the engine's C++ one
		where = trace[0]
	var kind: String = TYPES[error_type] if error_type >= 0 and error_type < TYPES.size() else "error"
	_add(kind, msg, where, trace)


func _log_message(_message: String, _error: bool) -> void:
	pass   # print() / printerr() are chatter, not faults


func _add(kind: String, msg: String, where: String, trace: PackedStringArray) -> void:
	var key := kind + "|" + where + "|" + msg
	_mutex.lock()
	if not _seen.has(key) and _seen.size() >= MAX_DISTINCT:
		key = "other"
	var n: int = int(_seen.get(key, 0)) + 1
	_seen[key] = n
	if n <= FULL_REPEATS and key != "other":
		if _queue.size() < MAX_QUEUE:
			var e := {"kind": kind, "msg": msg.left(300), "where": where, "n": n}
			if not trace.is_empty():
				e["trace"] = Array(trace)
			_queue.append(e)
		else:
			_dropped += 1
	_mutex.unlock()


## Entries to write now (main thread).
func drain() -> Array:
	_mutex.lock()
	var out := _queue
	_queue = []
	if _dropped > 0:
		out.append({"kind": "error", "msg": "%d more errors not written (too many at once)" % _dropped, "where": "", "n": 1})
		_dropped = 0
	_mutex.unlock()
	return out


## How often each error happened this session (only the ones seen more than FULL_REPEATS).
func counts() -> Dictionary:
	_mutex.lock()
	var out := {}
	for k: String in _seen:
		if int(_seen[k]) > FULL_REPEATS:
			out[k] = _seen[k]
	_mutex.unlock()
	return out
