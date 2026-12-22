@tool
@icon("res://assets/editor_icons/zone.svg")
class_name FallLine
extends Node3D
## How far down you can fall in this level (docs/zones.md): below its height you're out:
## back at your last checkpoint (or the level's start), or (kills) a death. Without one a level
## uses the player's own line (30 m below zero). Put one per level, just under the lowest place
## you can land. Seen in the editor as a faint red sheet (`size` is only how big it's drawn).
## Enemies that fall below it are gone too.

@export_group("Placed")
## Falling below it is a death (off: you're put back at your last checkpoint, unhurt).
@export var kills := false
## How big the sheet is drawn in the editor (the line itself goes on forever).
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector2(80, 80):
	set(v):
		size = v
		_preview()
@export_group("")

var _before := {}   ## player instance id -> [their own line, fall_kills] (given back when it's gone)
var _sheet: MeshInstance3D


func _get_configuration_warnings() -> PackedStringArray:
	if owner is Level:
		var first := owner.find_children("*", "FallLine", true, false)[0]
		if first != self:
			return PackedStringArray(["This level already has a fall line (%s): delete one of them." % first.name])
	return PackedStringArray()


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var y := global_position.y
	for p: Player in Players.all():
		var id := p.get_instance_id()
		if not _before.has(id):
			_before[id] = [p.kill_plane_y, p.fall_kills]
		p.kill_plane_y = y
		if kills:
			p.fall_kills = true
	if Engine.get_physics_frames() % 6 != 0:   # (enemies below it: looked for 10 times a second, plenty for a fall)
		return
	for e: Node in Combat.enemies(get_tree()):
		if e is Node3D and (e as Node3D).global_position.y < y - 2.0 and not e.is_queued_for_deletion():
			var h := e.get_node_or_null("HealthComponent") as HealthComponent
			if h != null and not h.is_dead:
				h.take_damage(h.health + 1.0, (e as Node3D).global_position)
			elif h == null:
				e.queue_free()


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	for p: Player in Players.all():
		var was: Array = _before.get(p.get_instance_id(), [])
		if not was.is_empty():
			p.kill_plane_y = was[0]
			p.fall_kills = was[1]
	_before.clear()


func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _sheet == null:
		_sheet = MeshInstance3D.new()
		_sheet.material_override = EditorView.see_through(Color(1.0, 0.2, 0.15, 0.12))
		add_child(_sheet, false, Node.INTERNAL_MODE_BACK)
	var pm := PlaneMesh.new()
	pm.size = size
	_sheet.mesh = pm
