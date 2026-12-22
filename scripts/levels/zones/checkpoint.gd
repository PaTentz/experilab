@tool
class_name Checkpoint
extends LevelZone
## Walk in and this is where you come back from now on (docs/zones.md): falling off the level,
## or dying, puts you here, facing the way it faces (its -Z, the blue arrow in the editor).
## A ring on the floor shows it: dim until you take it, bright while it's yours.
## Lab > Checkpoints switches them all off.

const GROUP := "checkpoints"
const LOOK := preload("res://scenes/level_kit/looks/checkpoint.tscn")   ## its look (Ring, Post, Lamp, Arrow)

@export var enabled := true:   ## checkpoints work (off: you always come back at the level's start)
	set(v):
		var was := enabled
		enabled = v
		if v == was or not is_inside_tree() or Engine.is_editor_hint():
			return
		if v:   # (whoever stands in it now takes it)
			for p: Player in inside:
				_on_enter(p)
		else:
			_back_to_start()

var taken_by: Array[Player] = []   ## whose it is now (tests)
var _ring_mat: StandardMaterial3D
var _arrow: MeshInstance3D


func zone_color() -> Color:
	return Color(0.45, 1.0, 0.6)


func _ready() -> void:
	super()
	_build_look()
	if not Engine.is_editor_hint():
		add_to_group(GROUP)
		add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


func _on_enter(p: Player) -> void:
	if not enabled or taken_by.has(p):
		return
	for c: Node in get_tree().get_nodes_in_group(GROUP):   # (yours was another's: not any more)
		if c != self:
			(c as Checkpoint)._lose(p)
	taken_by.append(p)
	p.set_respawn(spot())
	_show()
	if p == Players.local():
		Sfx.play("coins", global_position, 0.5, 0.7)
		Fx.shockwave(global_position + Vector3.UP * 0.05, 1.6, Color(0.45, 1.0, 0.6, 0.6), Fx.checkpoint_ring)


func _lose(p: Player) -> void:
	taken_by.erase(p)
	_show()


# Switched off: whoever had it comes back at the level's start again.
func _back_to_start() -> void:
	var lvl := Level.of(self)
	for p: Player in taken_by.duplicate():
		if lvl != null and is_instance_valid(p):
			p.set_respawn(Transform3D(Basis(Vector3.UP, lvl.spawn_yaw), lvl.global_transform * lvl.spawn))
		_lose(p)


## Where you come back: on its origin, facing its -Z (level, no tilt).
func spot() -> Transform3D:
	var f := -global_basis.z
	f.y = 0.0
	var yaw := atan2(-f.x, -f.z) if f.length() > 0.01 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * 0.1)


func _show() -> void:
	if _ring_mat == null:
		return
	var mine := taken_by.has(Players.local())
	_ring_mat.albedo_color = Color(0.45, 1.0, 0.6) if mine else Color(0.3, 0.38, 0.34)
	_ring_mat.emission_energy_multiplier = 1.6 if mine else 0.0


## Its look: scenes/level_kit/looks/checkpoint.tscn. Ring and Lamp share one material, this
## checkpoint's own (dim, bright while it's yours); Arrow (editor only): which way you'll face.
func _build_look() -> void:
	var look := LookPart.make(LOOK)
	add_child(look, false, Node.INTERNAL_MODE_BACK)
	var ring := look.get_node_or_null("Ring") as MeshInstance3D
	_ring_mat = LookPart.own_material(look, ring.material_override) as StandardMaterial3D if ring != null else null
	_arrow = look.get_node_or_null("Arrow")
	_show()


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Checkpoints"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
