@tool
class_name MovementRuler
extends Node3D
## Drop it into a level in the editor and it shows how far you can get from where it stands,
## worked out from the movement numbers in use (the player's and its moves' defaults, with the
## Lab's saved changes on top: res://lab/active.json). Move it to a gap or a ledge to see if
## it's makeable. Change the jump in the Lab and it shows the new reach (it re-reads the file).
##   rings on the floor: how far a running jump, a double jump and a double jump with your dashes
##   carry you (flat ground to flat ground, about), a wall-run's length, the hook's range
##   marks going up: a jump, a double jump, the highest ledge you can still climb onto
## Only in the editor (in the game it's gone), unless show_in_game is on.

const BUILT_GRAVITY := 24.0   ## every throw and lift in the levels was made for a jump this heavy, one even arc (Player.thrown makes up for another)
const SOURCES := {   # Lab section -> the script its knobs live on
	"Player": "res://scripts/player/player.gd",
	"Dash": "res://scripts/abilities/dash.gd",
	"Double jump": "res://scripts/abilities/double_jump.gd",
	"Mantle": "res://scripts/abilities/mantle.gd",
	"Wall-run": "res://scripts/abilities/wallrun.gd",
	"Grapple": "res://scripts/abilities/grapple/grapple.gd",
}

@export var show_in_game := false   ## keep it visible while playing (to check a spot)
@export var show_hook := true       ## the hook's range ring (big: 42 m)

var _drawn: Node3D
var _seen_mtime := -1


func _ready() -> void:
	if not Engine.is_editor_hint() and not show_in_game:
		queue_free()
		return
	_redraw()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or Engine.get_process_frames() % 60 != 0:
		return
	var t := FileAccess.get_modified_time("res://lab/active.json") if FileAccess.file_exists("res://lab/active.json") else 0
	if t != _seen_mtime:
		_seen_mtime = t
		_redraw()


## The movement numbers in use: the scripts' defaults with `overrides` ({section: {knob: value}},
## like the Lab's saved file) on top.
static func numbers(overrides: Dictionary) -> Dictionary:
	var out := {}
	for section: String in SOURCES:
		var script: Script = load(SOURCES[section])
		var ov: Dictionary = overrides.get(section, {})
		for knob in ["run_speed", "jump_height", "jump_rise_time", "dash_speed", "dash_time", "dash_charges_max",
				"double_jump", "double_jump_height", "double_jump_rise_time", "double_jump_fall", "double_jump_hang", "double_jump_hang_speed", "mantle_enabled", "mantle_reach", "wallrun_max_time", "grapple_range",
				"fall_gravity", "hang_gravity", "hang_speed", "jump_boost"]:
			var d: Variant = script.get_property_default_value(knob)
			if d != null and not out.has(knob):
				out[knob] = ov.get(knob, d)
	var pl: Dictionary = overrides.get("Player", {})   # (an old file: its jump in speed and gravity)
	var v := float(pl.get("jump_velocity", 0.0))
	var g := float(pl.get("gravity", 0.0))
	if (v > 0.0 or g > 0.0) and not pl.has("jump_height"):
		v = v if v > 0.0 else 8.8
		g = g if g > 0.0 else 24.0
		out["jump_height"] = v * v / (2.0 * g) + v * 0.5 / Engine.physics_ticks_per_second
		out["jump_rise_time"] = v / g
	out["jump_velocity"] = 2.0 * float(out["jump_height"]) / (float(out["jump_rise_time"]) + 1.0 / Engine.physics_ticks_per_second)
	out["gravity"] = out["jump_velocity"] / float(out["jump_rise_time"])
	return out


## The movement numbers in use right now: defaults + the Lab's saved changes (res://lab/active.json).
static func saved_numbers() -> Dictionary:
	var ov := {}
	if FileAccess.file_exists("res://lab/active.json"):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://lab/active.json"))
		if j is Dictionary:
			ov = j
	return numbers(ov)


## Rising from speed v (gravity g, lighter by hg below hs m/s): Vector2(height, seconds).
static func _rise(v: float, g: float, hg: float, hs: float) -> Vector2:
	if hg >= 1.0 or hs <= 0.0:
		return Vector2(v * v / (2.0 * g), v / g)
	var slow := minf(v, hs)
	return Vector2((v * v - slow * slow) / (2.0 * g) + slow * slow / (2.0 * g * hg), (v - slow) / g + slow / (g * hg))


## Seconds to fall h metres from a standstill (gravity g, lighter by hg below hs m/s).
static func _drop(h: float, g: float, hg: float, hs: float) -> float:
	if hg >= 1.0 or hs <= 0.0:
		return sqrt(2.0 * h / g)
	var light := hs * hs / (2.0 * g * hg)
	if h <= light:
		return sqrt(2.0 * h / (g * hg))
	return hs / (g * hg) + (sqrt(hs * hs + 2.0 * g * (h - light)) - hs) / g


## How far you get (metres), from numbers(): jump / double jump heights, the highest ledge you
## can climb onto, running jump distances (flat to flat), a wall-run's length, the hook's range.
static func reach(n: Dictionary) -> Dictionary:
	var g: float = n["gravity"]
	var gf: float = g * float(n.get("fall_gravity", 1.0))
	var hg: float = n.get("hang_gravity", 1.0)
	var hs: float = n.get("hang_speed", 0.0)
	var run: float = n["run_speed"]
	var leap: float = run + float(n.get("jump_boost", 0.0))   # (a jump off the ground adds its boost)
	var jv: float = n["jump_velocity"]
	var dt: float = n["double_jump_rise_time"]
	var dj: float = 2.0 * float(n["double_jump_height"]) / (dt + 1.0 / Engine.physics_ticks_per_second) if n["double_jump"] else 0.0   # (its own gravity, fall and hang)
	var dg: float = dj / dt if dj > 0.0 else g
	var up1 := _rise(jv, g, hg, hs)
	var up2 := _rise(dj, dg, n["double_jump_hang"], n["double_jump_hang_speed"])
	var step := 0.5 / Engine.physics_ticks_per_second   # (the first step up comes before any gravity)
	var h1: float = up1.x + jv * step
	var h2: float = h1 + up2.x + dj * step
	var t1: float = up1.y + _drop(h1, gf, hg, hs)              # a jump: up and back down
	var t2: float = up1.y + up2.y + (_drop(h2, dg * float(n["double_jump_fall"]), n["double_jump_hang"], n["double_jump_hang_speed"]) if dj > 0.0 else _drop(h2, gf, hg, hs))      # double jump at the top of the first
	var dash_gain: float = (n["dash_speed"] - run) * n["dash_time"] * int(n["dash_charges_max"])
	return {
		"jump_height": h1,
		"double_jump_height": h2,
		"ledge_height": h2 + (n["mantle_reach"] if n["mantle_enabled"] else 0.0),
		"jump_distance": leap * t1,
		"double_jump_distance": leap * t2,
		"dash_jump_distance": leap * t2 + maxf(dash_gain, 0.0),
		"wallrun_length": run * n["wallrun_max_time"],
		"hook_range": n["grapple_range"],
	}


func _redraw() -> void:
	if _drawn != null:
		_drawn.queue_free()
	_drawn = Node3D.new()
	add_child(_drawn, false, Node.INTERNAL_MODE_BACK)
	var r := reach(saved_numbers())
	_ring(r["jump_distance"], Color(0.4, 0.9, 1.0), "running jump %.1f m" % r["jump_distance"], 0)
	_ring(r["double_jump_distance"], Color(0.5, 1.0, 0.5), "double jump %.1f m" % r["double_jump_distance"], 1)
	_ring(r["dash_jump_distance"], Color(1.0, 0.8, 0.3), "+ dashes %.1f m" % r["dash_jump_distance"], 2)
	_ring(r["wallrun_length"], Color(1.0, 0.5, 0.8), "wall-run %.1f m" % r["wallrun_length"], 3)
	if show_hook:
		_ring(r["hook_range"], Color(0.72, 0.42, 1.0), "hook %.0f m" % r["hook_range"], 4)
	_mark(r["jump_height"], Color(0.4, 0.9, 1.0), "jump %.1f m" % r["jump_height"])
	_mark(r["double_jump_height"], Color(0.5, 1.0, 0.5), "double jump %.1f m" % r["double_jump_height"])
	_mark(r["ledge_height"], Color(1.0, 0.8, 0.3), "highest ledge %.1f m" % r["ledge_height"])


func _lines(points: PackedVector3Array, color: Color) -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.no_depth_test = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for p in points:
		im.surface_add_vertex(p)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drawn.add_child(mi)


func _label(at: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0008
	l.font_size = 28
	l.outline_size = 8
	l.position = at
	_drawn.add_child(l)


func _ring(radius: float, color: Color, text: String, i: int) -> void:
	var pts := PackedVector3Array()
	var n := 64
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		pts.append(Vector3(sin(a), 0.05, cos(a)) * Vector3(radius, 1, radius))
		pts.append(Vector3(sin(b), 0.05, cos(b)) * Vector3(radius, 1, radius))
	_lines(pts, color)
	var a := 0.35 + i * 0.22   # (labels spread round so they don't stack)
	_label(Vector3(sin(a) * radius, 0.4, cos(a) * radius), text, color)


func _mark(height: float, color: Color, text: String) -> void:
	_lines(PackedVector3Array([Vector3.ZERO, Vector3(0, height, 0), Vector3(-0.6, height, 0), Vector3(0.6, height, 0)]), color)
	_label(Vector3(0.8, height, 0), text, color)
