extends Node
## Cartoon look, tuned from the Lab's "Look" tab (both off by default):
##   Outline - ink lines on silhouettes and creases (a screen-space pass on the camera,
##             assets/shaders/outline.gdshader)
##   Toon    - banded light and hard highlights on every lit material (StandardMaterial3D
##             diffuse/specular "toon" modes), including things spawned mid-fight

const OUTLINE_SHADER := preload("res://assets/shaders/outline.gdshader")

@export_group("Outline")
@export var outline := false:   ## draws dark outlines around shapes, like a cartoon
	set(v):
		outline = v
		_sync_outline()
@export_range(0.5, 5.0) var thickness := 2.0:            ## how thick the outlines are, in pixels (at 1080p)
	set(v):
		thickness = v
		_param("thickness", v)
@export var line_color := Color(0.13, 0.07, 0.2):   ## the colour of the outlines
	set(v):
		line_color = v
		_param("line_color", v)
@export_range(0.02, 2.0) var depth_sensitivity := 0.25:  ## how easily outlines appear around the edges of objects (lower = more lines)
	set(v):
		depth_sensitivity = v
		_param("depth_sensitivity", v)
@export_range(0.05, 1.5) var normal_sensitivity := 0.5:  ## how easily lines appear on corners and creases (lower = more lines)
	set(v):
		normal_sensitivity = v
		_param("normal_sensitivity", v)
@export_range(5.0, 200.0) var fade_start := 40.0:        ## corner lines start thinning out beyond this many metres
	set(v):
		fade_start = v
		_param("fade_start", v)
@export_range(10.0, 300.0) var fade_end := 110.0:   ## corner lines are gone beyond this many metres
	set(v):
		fade_end = v
		_param("fade_end", v)

@export_group("Toon shading")
@export var toon := false:                                ## cartoon lighting: light in flat bands with hard highlights
	set(v):
		toon = v
		_apply_toon_all()

var _mat: ShaderMaterial
var _quad: MeshInstance3D
var _original := {}     ## StandardMaterial3D -> [diffuse_mode, specular_mode] before toon


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = OUTLINE_SHADER
	_mat.render_priority = 100   # after every other transparent thing
	for p: String in ["thickness", "line_color", "depth_sensitivity", "normal_sensitivity", "fade_start", "fade_end"]:
		_param(p, get(p))
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	_sync_outline()


## Keep the outline quad on whatever camera is rendering (scenes reload on restart).
func _sync_outline() -> void:
	if _mat == null:
		return
	if _quad == null or not is_instance_valid(_quad):   # freed along with the last scene's camera
		_quad = MeshInstance3D.new()
		_quad.name = "OutlinePass"
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_quad.mesh = q
		_quad.material_override = _mat
		_quad.extra_cull_margin = 16384.0
		_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if not outline or cam == null:
		if _quad.get_parent() != null:
			_quad.get_parent().remove_child(_quad)
		return
	if _quad.get_parent() != cam:
		if _quad.get_parent() != null:
			_quad.get_parent().remove_child(_quad)
		cam.add_child(_quad)


func outline_active() -> bool:
	return _quad != null and is_instance_valid(_quad) and _quad.is_inside_tree()


func _param(p: String, v: Variant) -> void:
	if _mat != null:
		_mat.set_shader_parameter(p, v)


func _exit_tree() -> void:
	if _quad != null and is_instance_valid(_quad) and not _quad.is_inside_tree():
		_quad.free()


# ---------------------------------------------------------------- toon

func _on_node_added(n: Node) -> void:
	if toon and n is GeometryInstance3D:
		_toon_node.call_deferred(n)   # materials are often set right after add_child


func _apply_toon_all() -> void:
	if not is_inside_tree():
		return
	if toon:
		_toon_tree(get_tree().root)
	else:
		for m: StandardMaterial3D in _original:
			if is_instance_valid(m):
				m.diffuse_mode = _original[m][0]
				m.specular_mode = _original[m][1]
		_original.clear()


func _toon_tree(n: Node) -> void:
	if n is GeometryInstance3D:
		_toon_node(n)
	for c in n.get_children():
		_toon_tree(c)


func _toon_node(n: Variant) -> void:   # Variant: short-lived effects can be freed before the deferred call
	if not is_instance_valid(n) or not toon:
		return
	var g := n as GeometryInstance3D
	_toon_mat(g.material_override)
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			_toon_mat(mi.get_surface_override_material(i))
			_toon_mat(mi.mesh.surface_get_material(i))
	var csg := n as CSGShape3D
	if csg != null and csg.get("material") != null:
		_toon_mat(csg.get("material"))


func _toon_mat(m: Material) -> void:
	var s := m as StandardMaterial3D
	if s == null or s.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or _original.has(s):
		return
	_original[s] = [s.diffuse_mode, s.specular_mode]
	s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	s.specular_mode = BaseMaterial3D.SPECULAR_TOON


## How many materials are toon-shaded right now (tests).
func toon_count() -> int:
	return _original.size()
