@tool
class_name LetGo
extends RefCounted
## What a node was drawn with stays a picture or two longer than the node, and goes in the right order: meshes and materials first, their textures after them.
## Godot 4.8 can freeze for good otherwise, most easily while something is read or drawn on another core: a material thrown away in the same picture it was
## last changed in takes itself out of a list that another core may be writing into, and a texture of its own that goes before it counts as such a change.
## (Godot's issue 125309, mended in 4.9: then this file can go. tests/perf/apart.sh with "makers" makes that moment come often.)
## A node that leaves is seen to by itself. Whoever keeps a look of his own (a list, a cache) or takes one off a node that stays gives it to later() as he
## lets go of it. Not seen to: what Godot makes inside (each new text of a Label3D), and what goes while no picture is made (the window is down).

const NO_PICTURE := 3   ## frames without one (the window is down): they go all the same

static var _gone := {}      # what went since the last picture...
static var _before := {}    # ...and what went before that one
static var _textures: Array = []   # of those that went just now
static var _on := false      # (in the game: not in the editor, that knows nothing of all this)
static var _frames := 0     # since the last picture
static var _names := {}     # a shader (its id) or a kind of material -> the names of its textures


## At the game's start.
static func begins(tree: SceneTree) -> void:
	_on = true
	tree.node_removed.connect(LetGo._out)
	RenderingServer.frame_pre_draw.connect(LetGo._is_drawn)
	tree.process_frame.connect(LetGo._a_frame)


## This mesh, material or environment isn't needed any more.
static func later(what: Resource) -> void:
	if _on and what != null:
		_gone[what] = true


static func _out(n: Node) -> void:
	if n is GeometryInstance3D:
		later((n as GeometryInstance3D).material_override)
		later((n as GeometryInstance3D).material_overlay)
		if n is MeshInstance3D:
			later((n as MeshInstance3D).mesh)
			for i in (n as MeshInstance3D).get_surface_override_material_count():
				later((n as MeshInstance3D).get_surface_override_material(i))
		elif n is MultiMeshInstance3D:
			later((n as MultiMeshInstance3D).multimesh)
		elif n is GPUParticles3D:
			later((n as GPUParticles3D).process_material)
			for i in (n as GPUParticles3D).draw_passes:
				later((n as GPUParticles3D).get_draw_pass_mesh(i))
		elif n is CPUParticles3D:
			later((n as CPUParticles3D).mesh)
	elif n is CanvasItem:
		later((n as CanvasItem).material)
	elif n is WorldEnvironment:
		later((n as WorldEnvironment).environment)


static func _is_drawn() -> void:
	_frames = 0
	_a_picture()


static func _a_frame() -> void:
	_frames += 1
	if _frames > NO_PICTURE:
		_a_picture()


# A picture is about to be made; the one before is done, and with it all that was changed for it.
static func _a_picture() -> void:
	if _before.is_empty() and _gone.is_empty() and _textures.is_empty():
		return
	var textures: Array = []
	var seen := {}   # (a hundred pieces of a body can wear the same)
	for what: Resource in _before:
		if what is Material:
			_textures_of(what as Material, textures, seen)
		elif what is Mesh:
			_textures_in(what as Mesh, textures, seen)
		elif what is MultiMesh and (what as MultiMesh).mesh != null:
			_textures_in((what as MultiMesh).mesh, textures, seen)
		elif what is Environment and (what as Environment).sky != null:
			_textures_of((what as Environment).sky.sky_material, textures, seen)
	_textures = textures   # (those of the picture before go now; these stay one more. Not in here: the loop still holds the last one it looked at)
	_before = _gone
	_gone = {}


static func _textures_in(mesh: Mesh, into: Array, seen: Dictionary) -> void:
	if mesh is PrimitiveMesh:
		_textures_of((mesh as PrimitiveMesh).material, into, seen)
		return
	for i in mesh.get_surface_count():
		_textures_of(mesh.surface_get_material(i), into, seen)


static func _textures_of(m: Material, into: Array, seen: Dictionary) -> void:
	while m != null and not seen.has(m):
		seen[m] = true
		var look := m as ShaderMaterial
		if look == null:
			for its: StringName in _names_of(m):
				into.append(m.get(its))
		elif look.shader != null:
			for its: StringName in _names_in(look.shader):
				into.append(look.get_shader_parameter(its))
		m = m.next_pass


static func _names_of(m: Material) -> Array:
	var kind := StringName(m.get_class())
	if not _names.has(kind):
		_names[kind] = ClassDB.class_get_property_list(kind).filter(func(p: Dictionary) -> bool: return p.type == TYPE_OBJECT and "Texture" in str(p.hint_string)).map(
			func(p: Dictionary) -> StringName: return StringName(p.name))
	return _names[kind]


# (Asked of the renderer once for each shader. Here that's cheap: a picture has just been finished.)
static func _names_in(shader: Shader) -> Array:
	var id := shader.get_instance_id()
	if not _names.has(id):
		_names[id] = shader.get_shader_uniform_list().filter(func(u: Dictionary) -> bool: return u.type in [TYPE_OBJECT, TYPE_ARRAY]).map(
			func(u: Dictionary) -> StringName: return StringName(u.name))
	return _names[id]
