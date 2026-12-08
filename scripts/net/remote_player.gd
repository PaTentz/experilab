class_name RemotePlayer
extends Node3D
## A friend's player as you see it online: a figure in their own colour, a visor showing
## where they look, their name over their head (seen through walls, so you can find each
## other). Moves through the positions their game sends, shown a little behind real time
## (Net.smoothing) so a bumpy connection still looks smooth. Only a picture: nothing
## collides with it and nothing here can hurt it.

const HEIGHT := 1.8
const LOW_HEIGHT := 1.0

var peer_id := 0
var shown_name := ""
var travelled := 0.0       ## metres it has moved since it appeared (tests)
var _snaps: Array = []   ## [arrival time, pos, yaw, pitch, low], oldest first
var _delay := 0.1
var _body: Node3D
var _head: Node3D
var _tag: Label3D
var _height := HEIGHT


func setup(their_name: String, id: int) -> void:
	shown_name = their_name
	peer_id = id
	add_to_group("remote_players")


func _ready() -> void:
	var col := Color.from_hsv(fmod(float(peer_id) * 0.618034, 1.0), 0.55, 0.95)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	_body = Node3D.new()
	add_child(_body)
	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.45
	torso.mesh = cap
	torso.material_override = mat
	torso.position.y = 0.72
	_body.add_child(torso)
	_head = Node3D.new()
	_head.position.y = 1.58
	_body.add_child(_head)
	var skull := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	skull.mesh = sphere
	skull.material_override = mat
	_head.add_child(skull)
	var visor := MeshInstance3D.new()   # the side they're looking at
	var vb := BoxMesh.new()
	vb.size = Vector3(0.36, 0.1, 0.06)
	visor.mesh = vb
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.08, 0.08, 0.12)
	visor.material_override = vmat
	visor.position = Vector3(0, 0.02, -0.22)
	_head.add_child(visor)
	_tag = Label3D.new()
	_tag.text = shown_name
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.fixed_size = true
	_tag.pixel_size = 0.0035
	_tag.font_size = 24
	_tag.outline_size = 8
	_tag.modulate = col.lightened(0.3)
	_tag.outline_modulate = Color(UiStyle.INK, 0.9)
	_tag.no_depth_test = true   # through walls: find each other
	_tag.position.y = 2.25
	add_child(_tag)
	visible = false   # until the first position arrives


## A new position from their game.
func push(pos: Vector3, yaw: float, pitch: float, low: bool, delay: float) -> void:
	_delay = delay
	_snaps.append([_now(), pos, yaw, pitch, low])
	if _snaps.size() > 40:
		_snaps.pop_front()
	if not visible:   # first one: be there at once
		_place(pos, yaw, pitch, low)
		visible = true


func _process(_delta: float) -> void:
	if _snaps.is_empty():
		return
	var t := _now() - _delay
	while _snaps.size() >= 2 and float(_snaps[1][0]) <= t:
		_snaps.pop_front()   # (keep the one just before t)
	var a: Array = _snaps[0]
	if _snaps.size() < 2 or t <= float(a[0]):
		_place(a[1], a[2], a[3], a[4])
		return
	var b: Array = _snaps[1]
	var k := clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	_place((a[1] as Vector3).lerp(b[1], k), lerp_angle(float(a[2]), float(b[2]), k), lerpf(float(a[3]), float(b[3]), k), bool(b[4]))


func _place(pos: Vector3, yaw: float, pitch: float, low: bool) -> void:
	if visible and is_inside_tree():
		travelled += global_position.distance_to(pos)
	global_position = pos
	rotation.y = yaw
	_head.rotation.x = pitch
	_height = lerpf(_height, LOW_HEIGHT if low else HEIGHT, 0.3)
	_body.scale.y = _height / HEIGHT


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
