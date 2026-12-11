@tool
class_name EventZone
extends Node3D
## A box in a level that fires a level event when you walk in (docs/hazards.md): rocks start
## falling, a platform drops, the lasers switch on. Inside a fight arena it fires the arena's
## event (its Events animation plays too); anywhere else it goes to LevelEvents. Its origin is
## the middle of its bottom, like level pieces. Seen in the editor as a see-through box.

signal entered(who: Node3D)

@export_group("Placed")
## The event word it fires (movers and hazards set to Event with the same word react).
@export var event := ""
## The box you walk into.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector3(4, 3, 4):
	set(v):
		size = v
		_preview()
## Only the first time (off: every time you walk in again).
@export var once := true
@export_group("")

var fired := 0   ## times it fired (tests)
var _inside := false
var _box: MeshInstance3D


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()


func contains(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.z * 0.5 and l.y >= 0.0 and l.y <= size.y


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or (once and fired > 0):
		return
	var who: Player = null
	for p: Player in Players.all():
		if contains(p.global_position + Vector3.UP * 0.5):
			who = p
			break
	if who != null and not _inside:
		fire()
		entered.emit(who)
	_inside = who != null


## Fire its event now.
func fire() -> void:
	fired += 1
	var arena := FightArena.of(self)
	if arena != null:
		arena.fire(event, not once)   # (the arena passes it on to LevelEvents)
	else:
		LevelEvents.fire(get_tree(), event)


func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _box == null:
		_box = MeshInstance3D.new()
		add_child(_box, false, Node.INTERNAL_MODE_BACK)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.3, 0.9, 1.0, 0.18)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_box.material_override = m
	var bm := BoxMesh.new()
	bm.size = size
	_box.mesh = bm
	_box.position = Vector3.UP * size.y * 0.5
