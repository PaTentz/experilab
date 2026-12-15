class_name Keys
extends RefCounted
## On-screen names of the keys and buttons bound to actions, read from the project's input map
## (Project Settings > Input Map) and, with a controller in hand, from Pad's layout. Every hint
## that names a key asks here, so changing a key in the input map changes every hint with it.

## Short names for keys whose Godot names are long or unclear on screen.
const SHORT := {"Escape": "ESC", "Backspace": "BKSP", "QuoteLeft": "`", "Enter": "ENTER",
	"Up": "↑", "Down": "↓", "Left": "←", "Right": "→"}
const MOUSE := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN",
	MOUSE_BUTTON_XBUTTON1: "MOUSE 4", MOUSE_BUTTON_XBUTTON2: "MOUSE 5"}


## The key for `action` ("SPACE", "LMB", "F"; a controller's button while you use one). all =
## every keyboard/mouse key bound to it ("CTRL / C"). "?" when nothing is bound.
static func name_of(action: String, all := false, pad := true) -> String:
	var p := _pad() if pad else null
	if p != null and bool(p.get("using_pad")):
		var b := String(p.call("button_for", action))
		if b != "":
			return b
	var out: PackedStringArray = []
	if InputMap.has_action(action):
		for e: InputEvent in InputMap.action_get_events(action):
			var n := _event_name(e)
			if n != "" and not out.has(n):
				out.append(n)
				if not all:
					break
	return " / ".join(out) if not out.is_empty() else "?"


## The four move keys run together when each is one letter ("WASD"), else with slashes.
static func move_keys() -> String:
	var parts: PackedStringArray = []
	for a: String in ["move_forward", "move_left", "move_back", "move_right"]:
		parts.append(name_of(a, false, false))
	for p in parts:
		if p.length() != 1:
			return " / ".join(parts)
	return "".join(parts)


## The Pad autoload, found at run time (naming it here would tie every weapon file to it: a cycle).
static func _pad() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Pad") if tree != null else null


static func _event_name(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		var s := OS.get_keycode_string(code)
		return SHORT.get(s, s.to_upper())
	if e is InputEventMouseButton:
		return MOUSE.get((e as InputEventMouseButton).button_index, "MOUSE")
	return ""
