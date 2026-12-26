class_name ThirdPersonGhosts
extends Node3D
## What a dash leaves of him behind, seen from outside: shapes of how he was in his own colour (yours are red), one every few metres, that stay where they are
## and thin out. A body can bring its own look for them (ThirdPersonFigure.ghost_look).

const MOST := 8
const NEAR := Vector2(2.5, 6.0)   ## metres from the camera: nearer than x you don't see them, from y on wholly
const BESIDE := Vector2(0.7, 1.4)   ## metres beside him, as far away as he is: nearer than x a solid shape isn't drawn, from y on wholly
const HANGS: Array[StringName] = [&"blow", &"leg", &"ground"]   ## how his coat hangs: a ghost has it as he had it then
const SHADER: Shader = preload("res://assets/shaders/third_person/ghost.gdshader")
const SOFT: Shader = preload("res://assets/shaders/third_person/ghost_strands.gdshader")

var left := 0            ## (tests) how many were left behind
var _ghosts: Array[One] = []
var _last := Vector3.INF
var _skin := ShaderMaterial.new()
var _hot := Color(1.0, 0.05, 0.03)


class One:
	var node := Node3D.new()
	var bones: Skeleton3D
	var parts: Array[GeometryInstance3D] = []   ## his body, then his coat (in the order of _coat_of)
	var blade := MeshInstance3D.new()
	var skin: ShaderMaterial   ## what his body and his blade are drawn with here
	var soft: Array[MeshInstance3D] = []        ## his hair and loose cloth, if this body has such (ThirdPersonFigure.soft)
	var time := 9.0
	var his: ThirdPersonFigure   ## who left it


func _init() -> void:
	top_level = true
	_skin.shader = SHADER


func paint(c: Color) -> void:
	_hot = c
	_skin.set_shader_parameter(&"hot", c)
	forget()   # (their coats have the old colour)


## The next ones are made anew: another colour, another body.
func forget() -> void:
	for g in _ghosts:
		g.node.queue_free()
	_ghosts.clear()


func _coat_of(him: WholeBody) -> Array[GeometryInstance3D]:
	return [him.tails, him.flaps[0], him.flaps[1], him.strips]


func _make(him: ThirdPersonFigure) -> One:
	var g := One.new()
	g.skin = him.ghost_look if him.ghost_look != null else _skin
	add_child(g.node)
	g.bones = _bones_like(him.bones)
	g.node.add_child(g.bones)
	for m: Node in him.bones.get_children():
		if m is MeshInstance3D:
			var body := _like(m as MeshInstance3D)
			body.material_override = g.skin
			g.bones.add_child(body)
			body.skeleton = ^".."
			g.parts.append(body)
	for c: MeshInstance3D in _coat_of(him):
		var cloth := _like(c)
		cloth.material_override = c.material_override
		for i in cloth.get_surface_override_material_count():   # (his colour is on these)
			cloth.set_surface_override_material(i, c.get_surface_override_material(i))
		g.node.add_child(cloth)
		g.parts.append(cloth)
	g.blade.material_override = g.skin
	g.node.add_child(g.blade)
	g.parts.append(g.blade)
	var things := him.soft()
	for i in things.size():
		var look := him.ghost_soft_looks[i] if i < him.ghost_soft_looks.size() else null
		var shape := things[i].shape_of(look.shader if look != null else SOFT)
		var its := shape.material_override as ShaderMaterial
		if look == null:
			its.set_shader_parameter(&"hot", _hot)
		else:   # (its own colours; where its strands are is set already)
			for n: StringName in _names_of(look.shader):
				if look.get_shader_parameter(n) != null:
					its.set_shader_parameter(n, look.get_shader_parameter(n))
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.node.add_child(shape)
		g.soft.append(shape)
	for p in g.parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


# (Not Node.duplicate(): that asks the renderer what a thing's paint was told, and waits till it's done with the picture. One picture for every shape of a first dash.)
static func _like(m: MeshInstance3D) -> MeshInstance3D:
	var its := MeshInstance3D.new()
	its.mesh = m.mesh
	its.skin = m.skin
	its.transform = m.transform
	its.layers = m.layers
	its.custom_aabb = m.custom_aabb
	its.extra_cull_margin = m.extra_cull_margin
	PaintTold.follow(m.get_instance(), its.get_instance(), {}, [] as Array[StringName])
	return its


static func _bones_like(his: Skeleton3D) -> Skeleton3D:
	var its := Skeleton3D.new()
	for i in his.get_bone_count():
		its.add_bone(his.get_bone_name(i))
		its.set_bone_parent(i, his.get_bone_parent(i))
		its.set_bone_rest(i, his.get_bone_rest(i))
	its.transform = his.transform
	return its


# What can be set in it: asked once (that waits for the renderer too).
static func _names_of(s: Shader) -> Array:
	var id := s.get_instance_id()
	if not _names.has(id):
		var out: Array[StringName] = []
		for u: Dictionary in s.get_shader_uniform_list():
			out.append(StringName(u.name))
		_names[id] = out
	return _names[id]

static var _names := {}   # a shader (its id) -> those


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
	var at := him.global_position
	if not dashing:
		_last = Vector3.INF
		return
	if _last == Vector3.INF:
		_last = at
		_leave(him, him.moves_at())
	var way := at - _last
	var apart := maxf(set_by.ghosts_apart, 0.3)
	while way.length() > apart:   # (a dash goes a metre and more in one picture)
		_last += way.normalized() * apart
		_leave(him, way, _last - at)
		way = at - _last


## `going`: the way the dash takes him.
func _leave(him: ThirdPersonFigure, going: Vector3, off := Vector3.ZERO) -> void:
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
	g.his = him
	g.node.visible = true
	g.node.global_transform = him.figure.global_transform.translated(off)
	g.bones.transform = him.bones.transform   # (turned round left for right or not: WholeBody.mirrored)
	for i in him.bones.get_bone_count():
		g.bones.set_bone_pose(i, him.bones.get_bone_pose(i))
	var coat := _coat_of(him)
	for i in coat.size():
		var c := g.parts[g.parts.size() - 1 - coat.size() + i]
		c.transform = coat[i].transform
		PaintTold.copy(coat[i], c, HANGS)
	for i in g.soft.size():
		him.soft()[i].leave(g.soft[i], off)
	g.blade.visible = false
	for c: Node in him.held.get_children():
		var sword := c as SwordModel
		if sword != null and sword.visible:
			var metal := sword.find_child("Blade") as MeshInstance3D
			g.blade.mesh = metal.mesh
			g.blade.global_transform = metal.global_transform.translated(off)
			g.blade.visible = true
	if him.ghost_look != null:
		var way := going.normalized() if going.length() > 0.001 else -him.global_basis.z
		for p in g.parts:
			p.set_instance_shader_parameter(&"going", way)
		for p in g.soft:
			p.set_instance_shader_parameter(&"going", way)
	_fade(g, 1.0)


func _fade(g: One, k: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:   # (between him and the camera they would hide him)
		k *= smoothstep(NEAR.x, NEAR.y, cam.global_position.distance_to(g.node.global_position + Vector3.UP))
		if g.his.ghost_look != null:   # (these are solid)
			k *= _beside(g.node.global_position, g.his.global_position, cam.global_position)
	for p in g.parts:
		if p.material_override == g.skin:
			p.set_instance_shader_parameter(&"left", k)
		else:
			p.transparency = 1.0 - 0.55 * k * k
	for s in g.soft:
		s.set_instance_shader_parameter(&"left", k)


## 1 = a shape at `at` is well beside someone at `him`, as the camera sees them, or behind him; 0 = it stands right in front of him.
static func _beside(at: Vector3, him: Vector3, cam: Vector3) -> float:
	var there := him + Vector3.UP - cam
	var far := there.length()
	var way := there / maxf(far, 0.01)
	var it := at + Vector3.UP - cam
	var along := it.dot(way)
	if along <= 0.05 or along >= far:
		return 1.0
	return smoothstep(BESIDE.x, BESIDE.y, (it - way * along).length() * far / along)


func clear() -> void:
	_last = Vector3.INF
	for g in _ghosts:
		g.node.visible = false
