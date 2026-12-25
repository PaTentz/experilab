class_name ThirdPersonGhosts
extends Node3D
## What a dash leaves of him behind, seen from outside: shapes of how he was in his own colour (yours are red), one every few metres, that stay where they are
## and thin out.

const MOST := 8
const NEAR := Vector2(2.5, 6.0)   ## metres from the camera: nearer than x you don't see them, from y on wholly
const SHADER: Shader = preload("res://assets/shaders/third_person/ghost.gdshader")

var left := 0            ## (tests) how many were left behind
var _ghosts: Array[One] = []
var _last := Vector3.INF
var _skin := ShaderMaterial.new()


class One:
	var node := Node3D.new()
	var bones: Skeleton3D
	var parts: Array[GeometryInstance3D] = []   ## his body, then his coat (in the order of _coat_of)
	var blade := MeshInstance3D.new()
	var time := 9.0


func _init() -> void:
	top_level = true
	_skin.shader = SHADER


func paint(c: Color) -> void:
	_skin.set_shader_parameter(&"hot", c)
	for g in _ghosts:   # (their coats have the old colour)
		g.node.queue_free()
	_ghosts.clear()


func _coat_of(him: WholeBody) -> Array[GeometryInstance3D]:
	return [him.tails, him.flaps[0], him.flaps[1], him.strips]


func _make(him: WholeBody) -> One:
	var g := One.new()
	add_child(g.node)
	g.bones = him.bones.duplicate() as Skeleton3D
	g.node.add_child(g.bones)
	for m: MeshInstance3D in g.bones.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, null)
		m.material_override = _skin
		g.parts.append(m)
	for c in _coat_of(him):
		var cloth := c.duplicate() as GeometryInstance3D
		g.node.add_child(cloth)
		g.parts.append(cloth)
	g.blade.material_override = _skin
	g.node.add_child(g.blade)
	g.parts.append(g.blade)
	for p in g.parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## `dashing`: he leaves them now.
func go(delta: float, dashing: bool, him: ThirdPersonFigure, set_by: ThirdPersonBody) -> void:
	for g in _ghosts:
		if not g.node.visible:
			continue
		g.time += delta
		var k := 1.0 - g.time / set_by.ghosts_time
		if k <= 0.0:
			g.node.visible = false
			continue
		_fade(g, k)
	if not dashing:
		_last = Vector3.INF
		return
	var at := him.global_position
	if _last == Vector3.INF:
		_last = at
		_leave(him)
	var way := at - _last
	var apart := maxf(set_by.ghosts_apart, 0.3)
	while way.length() > apart:   # (a dash goes a metre and more in one picture)
		_last += way.normalized() * apart
		_leave(him, _last - at)
		way = at - _last


func _leave(him: ThirdPersonFigure, off := Vector3.ZERO) -> void:
	var g: One = null
	for i in range(_ghosts.size() - 1, -1, -1):
		var other := _ghosts[i]
		if other.node.visible:
			continue
		if other.parts[other.parts.size() - 2].material_override != him.strips.material_override:   # (made while he had another look: the comic on or off)
			other.node.queue_free()
			_ghosts.remove_at(i)
		else:
			g = other
	if g == null:
		if _ghosts.size() >= MOST:
			return
		g = _make(him)
		_ghosts.append(g)
	left += 1
	g.time = 0.0
	g.node.visible = true
	g.node.global_transform = him.figure.global_transform.translated(off)
	for i in him.bones.get_bone_count():
		g.bones.set_bone_pose(i, him.bones.get_bone_pose(i))
	var coat := _coat_of(him)
	for i in coat.size():
		var c := g.parts[g.parts.size() - 1 - coat.size() + i]
		c.transform = coat[i].transform
		for p: StringName in [&"blow", &"leg", &"ground"]:
			c.set_instance_shader_parameter(p, coat[i].get_instance_shader_parameter(p))
	g.blade.visible = false
	for c: Node in him.held.get_children():
		var sword := c as SwordModel
		if sword != null and sword.visible:
			var metal := sword.find_child("Blade") as MeshInstance3D
			g.blade.mesh = metal.mesh
			g.blade.global_transform = metal.global_transform.translated(off)
			g.blade.visible = true
	_fade(g, 1.0)


func _fade(g: One, k: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:   # (between him and the camera they would hide him)
		k *= smoothstep(NEAR.x, NEAR.y, cam.global_position.distance_to(g.node.global_position + Vector3.UP))
	for p in g.parts:
		if p.material_override == _skin:
			p.set_instance_shader_parameter(&"left", k)
		else:
			p.transparency = 1.0 - 0.55 * k * k


func clear() -> void:
	_last = Vector3.INF
	for g in _ghosts:
		g.node.visible = false
