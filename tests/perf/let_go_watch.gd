extends RefCounted
## Which materials die without having gone through LetGo (scripts/fx/let_go.gd): a look swapped for another while its node stays. One of those that had a
## texture of its own, or was changed in its last picture, can freeze the game (Godot 4.8). For tests/perf/apart.gd with watch=1.
const LET := preload("res://scripts/fx/let_go.gd")

var _nodes := {}     # every node that's drawn (its id -> a weak hold on it)
var _known := {}     # a material (its id) -> [a weak hold on it, what it is]
var _went := {}      # those LetGo has or had -> in which look
var _looked := 0
var _past := {}      # what it is -> how many died without
var died := 0


func _init(tree: SceneTree) -> void:
	tree.node_added.connect(_came)
	for n: Node in tree.root.find_children("*", "", true, false):
		_came(n)
	RenderingServer.frame_pre_draw.connect(_look)


func _came(n: Node) -> void:
	if n is GeometryInstance3D or n is CanvasItem:
		_nodes[n.get_instance_id()] = weakref(n)


func _look() -> void:
	_looked += 1
	for all: Dictionary in [LET._gone, LET._before]:
		for what: Resource in all:
			for m: Material in _of(what):
				_went[m.get_instance_id()] = _looked
	for id: int in _known.keys():
		if _known[id][0].get_ref() == null:
			died += 1
			if _looked - int(_went.get(id, -99)) > 2:   # (it left one node long ago, and went now with another holder)
				_past[_known[id][1]] = _past.get(_known[id][1], 0) + 1
			_known.erase(id)
			_went.erase(id)
	for id: int in _nodes.keys():
		var n: Node = _nodes[id].get_ref()
		if n == null:
			_nodes.erase(id)
			continue
		if not n.is_inside_tree():
			continue
		if n is CanvasItem:
			_note(n.material, n)
			continue
		for m: Material in _of(n.material_override) + _of(n.material_overlay):
			_note(m, n)
		if n is MeshInstance3D:
			for m: Material in _of(n.mesh):
				_note(m, n)
			for i in n.get_surface_override_material_count():
				_note(n.get_surface_override_material(i), n)
		elif n is MultiMeshInstance3D:
			for m: Material in _of(n.multimesh):
				_note(m, n)
		elif n is GPUParticles3D:
			_note(n.process_material, n)
			for i in n.draw_passes:
				for m: Material in _of(n.get_draw_pass_mesh(i)):
					_note(m, n)


func _of(what: Resource) -> Array:
	if what is Material:
		return [what] if what.next_pass == null else [what] + _of(what.next_pass)
	if what is MultiMesh:
		return _of(what.mesh) if what.mesh != null else []
	if what is PrimitiveMesh:
		return _of(what.material) if what.material != null else []
	var all: Array = []
	if what is Mesh:
		for i in what.get_surface_count():
			if what.surface_get_material(i) != null:
				all.append_array(_of(what.surface_get_material(i)))
	return all


func _note(m: Material, on: Node) -> void:
	if m == null or _known.has(m.get_instance_id()):
		return
	var by: Node = on
	while by != null and by.get_script() == null:
		by = by.get_parent()
	var look: String = m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader != null else m.get_class()
	_known[m.get_instance_id()] = [weakref(m), "%s on %s of %s" % [look, on.name.rstrip("0123456789@"), by.get_script().resource_path.get_file() if by != null else "?"]]


func says() -> void:
	var names := _past.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _past[a] > _past[b])
	print("APART materials that died: ", died, ", without LetGo: ", _past.values().reduce(func(a: int, b: int) -> int: return a + b, 0))
	for n: String in names.slice(0, 40):
		print("APART   ", _past[n], " x ", n)
