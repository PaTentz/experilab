@tool
class_name LevelZone
extends Node3D
## A box in a level that notices you walking in and out (docs/zones.md): the base of event
## zones, checkpoints, music zones and sky zones. Its origin is the middle of its bottom, like
## level pieces; turn it with the node's rotation. In the editor it's a see-through box in its
## own colour; in the game it's invisible (unless the zone shows something of its own).

signal entered(who: Player)
signal left(who: Player)

@export_group("Placed")
## The box you walk into.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector3(4, 3, 4):
	set(v):
		size = v
		_preview()
@export_group("")

var inside: Array[Player] = []   ## the players in it now
var _box: MeshInstance3D


## Its colour in the editor.
func zone_color() -> Color:
	return Color(0.3, 0.9, 1.0)


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()


func contains(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.z * 0.5 and l.y >= 0.0 and l.y <= size.y


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for p: Player in Players.all():
		var now := contains(p.global_position + Vector3.UP * 0.5)
		var was := inside.has(p)
		if now and not was:
			inside.append(p)
			_on_enter(p)
			entered.emit(p)
		elif was and not now:
			inside.erase(p)
			_on_leave(p)
			left.emit(p)
	for p: Player in (inside.duplicate() if not inside.is_empty() else inside):   # (gone: left the game, the level changed)
		if not is_instance_valid(p) or not Players.all().has(p):
			inside.erase(p)


## Someone walked in (override).
func _on_enter(_p: Player) -> void:
	pass


## Someone walked out (override).
func _on_leave(_p: Player) -> void:
	pass


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	for p: Player in inside.duplicate():
		if is_instance_valid(p):
			_on_leave(p)
	inside.clear()


func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _box == null:
		_box = MeshInstance3D.new()
		add_child(_box, false, Node.INTERNAL_MODE_BACK)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var c := zone_color()
		m.albedo_color = Color(c, 0.18)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_box.material_override = m
	var bm := BoxMesh.new()
	bm.size = size
	_box.mesh = bm
	_box.position = Vector3.UP * size.y * 0.5
