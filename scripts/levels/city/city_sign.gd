@tool
class_name CitySign
extends Node3D
## A sign in the city: glowing letters, a board behind them, some light on the street. Only a look. Faces
## along its own +Z; put it a few centimetres off the wall. No red or white ones that flicker (those colors
## tell you about attacks), no purple ones (that's what you can hook).

@export_multiline var text := "OPEN":   ## what it says
	set(v):
		text = v
		_build()
@export var color := Color(0.2, 1.0, 0.7):   ## the letters' light
	set(v):
		color = v
		_build()
@export_range(0.1, 4.0, 0.05, "suffix:m") var letter_height := 0.6:   ## how high a line is
	set(v):
		letter_height = v
		_build()
@export_range(0.0, 6.0, 0.1) var glow := 1.5:   ## how bright the letters are (under 1: plain paint)
	set(v):
		glow = v
		_build()
@export var board := Vector2(3, 1):   ## the board behind them, metres (0, 0 = none)
	set(v):
		board = v
		_build()
@export var board_color := Color(0.03, 0.03, 0.035):   ## the board's color
	set(v):
		board_color = v
		_build()
@export var font: Font:   ## its letters (empty = Godot's plain ones)
	set(v):
		font = v
		_build()
@export_range(0.0, 8.0, 0.1) var street_light := 1.5   ## the light it throws (0 = none)
@export_range(0.0, 20.0, 0.5, "suffix:m") var light_range := 7.0   ## how far that reaches
@export var flickers := false   ## a tube that's nearly gone

static var _boards := {}   # size -> its box, colour -> what it's made of: the city's 170 boards share them (the card draws those that are the same in one go)

var _label: Label3D
var _lamp: OmniLight3D
var _t := 0.0


func _ready() -> void:
	_build()
	set_process(flickers and not Engine.is_editor_hint())


func _build() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	for c in get_children(true):
		if c.has_meta(&"made"):
			c.free()
	_label = Label3D.new()
	_label.text = text
	_label.font = font
	_label.font_size = 96
	_label.pixel_size = letter_height / 96.0
	_label.outline_size = 10
	_label.modulate = Color(color.r * glow, color.g * glow, color.b * glow)
	_label.outline_modulate = Color(color.r * 0.2, color.g * 0.2, color.b * 0.2)
	_label.double_sided = false
	_label.line_spacing = -12.0
	_label.position.z = 0.05
	_keep(_label)
	if board.x > 0.0 and board.y > 0.0:
		var mi := MeshInstance3D.new()
		if not _boards.has(board):
			_boards[board] = Piece.box_mesh(Vector3(board.x, board.y, 0.06))
		if not _boards.has(board_color):
			var m := StandardMaterial3D.new()
			m.albedo_color = board_color
			m.roughness = 0.6
			m.set_meta(ComicWorld.STAYS, true)
			_boards[board_color] = m
		mi.mesh = _boards[board]
		mi.material_override = _boards[board_color]
		_keep(mi)
	if street_light > 0.0:
		_lamp = OmniLight3D.new()
		_lamp.light_color = color
		_lamp.light_energy = street_light
		_lamp.omni_range = light_range
		_lamp.position.z = 0.9
		_lamp.distance_fade_enabled = true
		_lamp.distance_fade_begin = 60.0
		_lamp.distance_fade_length = 20.0
		_keep(_lamp)


func _keep(n: Node) -> void:
	n.set_meta(&"made", true)
	add_child(n, false, Node.INTERNAL_MODE_BACK)


func _process(delta: float) -> void:
	_t += delta
	var on := 0.25 if fmod(_t, 3.7) < 0.09 or (fmod(_t, 5.3) > 1.0 and fmod(_t, 5.3) < 1.06) else 1.0
	_label.modulate = Color(color.r * glow * on, color.g * glow * on, color.b * glow * on)
	if _lamp != null:
		_lamp.light_energy = street_light * on
