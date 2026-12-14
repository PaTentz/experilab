@tool
class_name Checkpoint
extends LevelZone
## Walk in and this is where you come back from now on (docs/zones.md): falling off the level,
## or dying, puts you here, facing the way it faces (its -Z, the blue arrow in the editor).
## A ring on the floor shows it: dim until you take it, bright while it's yours.
## Lab > Checkpoints switches them all off.

const GROUP := "checkpoints"

@export var enabled := true:   ## checkpoints work (off: you always come back at the level's start)
	set(v):
		enabled = v
		if not v and is_inside_tree() and not Engine.is_editor_hint():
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
		Fx.shockwave(global_position + Vector3.UP * 0.05, 1.6, Color(0.45, 1.0, 0.6, 0.6))


func _lose(p: Player) -> void:
	taken_by.erase(p)
	_show()


# Switched off: whoever had it comes back at the level's start again.
func _back_to_start() -> void:
	var g: Node = get_parent()
	while g != null and not (g is Greybox):
		g = g.get_parent()
	for p: Player in taken_by.duplicate():
		if g != null and is_instance_valid(p):
			var lvl := g as Greybox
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


func _build_look() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.75
	tm.outer_radius = 0.9
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.3, 1.0)
	ring.position = Vector3.UP * 0.04
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.45, 1.0, 0.6)
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring, false, Node.INTERNAL_MODE_BACK)
	var post := MeshInstance3D.new()   # a short post with a light on top, beside the ring
	var pb := BoxMesh.new()
	pb.size = Vector3(0.08, 1.3, 0.08)
	post.mesh = pb
	post.position = Vector3(0.95, 0.65, 0)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.2, 0.22, 0.24)
	post.material_override = post_mat
	add_child(post, false, Node.INTERNAL_MODE_BACK)
	var lamp := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.2, 0.2, 0.2)
	lamp.mesh = lb
	lamp.position = Vector3(0.95, 1.4, 0)
	lamp.material_override = _ring_mat
	add_child(lamp, false, Node.INTERNAL_MODE_BACK)
	_show()
	if Engine.is_editor_hint():   # which way you'll face
		_arrow = MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.5, 0.8, 0.08)
		_arrow.mesh = pm
		_arrow.rotation = Vector3(-PI * 0.5, 0, 0)
		_arrow.position = Vector3(0, 0.1, -1.2)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.3, 0.6, 1.0)
		_arrow.material_override = m
		add_child(_arrow, false, Node.INTERNAL_MODE_BACK)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Checkpoints"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
