extends Logger
## Hears every error Godot, the game or a test says while a section runs (OS.add_logger), so the runner can fail that
## section: a script error stops the function it is in, and the checks after it would be missing without a word.
## Warnings aren't errors. A test that makes an error on purpose says which: _expect_errors() in tests/helpers/suite.gd.

## Harmless, and not ours to mend: only exactly these are let through, and each says why.
const HARMLESS := {
	"Condition \"!actions.custom_samplers.has(function->arguments[j].tex_builtin)\" is true. Continuing.":
		"THREE LEMONS' symbol shader hands its TEXTURE to a function: Godot 4.8 without a screen says this each time it is compiled, in a window it doesn't",
}
const KINDS := ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]   # (Logger.ErrorType)

var _mutex := Mutex.new()   # (errors come from any thread)
var _said := {}             # what was said, once each -> how many times
var _expected := {}         # pieces of the errors a test makes on purpose just now -> did one come?


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, backtraces: Array[ScriptBacktrace]) -> void:
	var what := rationale if rationale != "" else code
	if type == ERROR_TYPE_WARNING or HARMLESS.has(what):
		return
	var where := "%s:%d in %s" % [file, line, function]
	for trace in backtraces:   # (a script's own line says more than the engine's)
		if not file.ends_with(".gd") and trace.get_frame_count() > 0:
			where = "%s:%d in %s" % [trace.get_frame_file(0), trace.get_frame_line(0), trace.get_frame_function(0)]
			break
	var text := "%s: %s   (%s)" % [KINDS[type], what, where]
	_mutex.lock()
	var on_purpose := false
	for part: String in _expected:
		if text.contains(part):
			_expected[part] = true
			on_purpose = true
	if not on_purpose:
		_said[text] = _said.get(text, 0) + 1
	_mutex.unlock()


## From now on an error with one of `parts` in its line is made on purpose and isn't kept. No parts: every error counts again.
## Returns the parts asked for before this that no error had: what was to go wrong didn't.
func expect(parts: PackedStringArray) -> PackedStringArray:
	_mutex.lock()
	var never := PackedStringArray(_expected.keys().filter(func(part: String) -> bool: return not _expected[part]))
	_expected = {}
	for part in parts:
		_expected[part] = false
	_mutex.unlock()
	return never


## Was hearing errors switched off, by expect() or with Godot's own switch (off, Godot tells nobody about an error, this
## catcher neither)? It's on again after this.
func was_off() -> bool:
	var off := not _expected.is_empty() or not Engine.print_error_messages
	expect([])
	Engine.print_error_messages = true
	return off


## The errors since the last time, one line each, and forgets them.
func take() -> PackedStringArray:
	_mutex.lock()
	var said := _said
	_said = {}
	_mutex.unlock()
	var lines := PackedStringArray()
	for text: String in said:
		lines.append(text if said[text] == 1 else "%s   %d times" % [text, said[text]])
	return lines
