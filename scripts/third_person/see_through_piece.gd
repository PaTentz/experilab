class_name SeeThroughPiece
extends RefCounted
## One piece of an enemy you see through (ThirdPersonSeeThrough), while it's in a picture of its own (SeeThroughPicture) and not in yours. Only the renderer is told: the piece itself
## doesn't know, so what's cut out of it meanwhile, or made like it, is in yours. What it throws its shadow with stays in yours too, or that would be gone from the floor at once.

const NO_SHAPE: Array[StringName] = [&"over", &"burn", &"st_kind", &"cuts", &"hit", &"shine", &"hurt"]   ## what its paint is told that changes nothing about its shape

var of: GeometryInstance3D
var on := 0       ## the drawing layers the renderer has it on now
var shadow: RID   ## its shape in your picture, that only throws its shadow (none: it throws none)
var throws := true   ## ...and does it now? (Not while the piece is hidden)

var _layers := 0  # its own, as it is
var _base: RID    # the mesh its shadow is of
var _shape := {}  # what its shader is told about its shape, and what it was told last


func _init(g: GeometryInstance3D) -> void:
	of = g
	if (g is MeshInstance3D or g is MultiMeshInstance3D) and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.is_inside_tree():
		_make_shadow()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and shadow.is_valid():
		RenderingServer.free_rid(shadow)


func _make_shadow() -> void:
	_base = of.get_base()
	shadow = RenderingServer.instance_create2(_base, of.get_world_3d().scenario)
	RenderingServer.instance_set_layer_mask(shadow, Layers.WORLD)
	RenderingServer.instance_geometry_set_cast_shadows_setting(shadow, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if of.material_override != null:
		RenderingServer.instance_geometry_set_material_override(shadow, of.material_override.get_rid())
	if of.custom_aabb != AABB():
		RenderingServer.instance_set_custom_aabb(shadow, of.custom_aabb)
	RenderingServer.instance_set_extra_visibility_margin(shadow, of.extra_cull_margin)
	var m := of as MeshInstance3D
	if m != null:
		for i in m.get_surface_override_material_count():
			var paint := m.get_surface_override_material(i)
			if paint != null:
				RenderingServer.instance_set_surface_override_material(shadow, i, paint.get_rid())
		if m.get_skin_reference() != null:
			RenderingServer.instance_attach_skeleton(shadow, m.get_skin_reference().get_skeleton())
	for p in RenderingServer.instance_geometry_get_shader_parameter_list(of.get_instance()):
		if not StringName(p["name"]) in NO_SHAPE:
			_shape[StringName(p["name"])] = null
	follow()


## The drawing layers it's on in the renderer's eyes, till it's given back.
func put_on(layers: int) -> void:
	if on != layers or _layers != of.layers:   # (somebody gave it others meanwhile: the renderer heard that too)
		on = layers
		_layers = of.layers
		RenderingServer.instance_set_layer_mask(of.get_instance(), on)


## Each frame: its shadow goes with it.
func follow() -> void:
	if not shadow.is_valid():
		return
	var there := of.is_visible_in_tree()
	if there != throws:
		throws = there
		RenderingServer.instance_set_visible(shadow, throws)
	if not throws:
		return
	if of.get_base() != _base:   # (another mesh: a part of it was cut off)
		_base = of.get_base()
		RenderingServer.instance_set_base(shadow, _base)
	RenderingServer.instance_set_transform(shadow, of.get_global_transform_interpolated())
	for what: StringName in _shape:
		var v: Variant = of.get_instance_shader_parameter(what)
		if not is_same(v, _shape[what]) and v != null:
			_shape[what] = v
			RenderingServer.instance_geometry_set_shader_parameter(shadow, what, v)
	var m := of as MeshInstance3D
	if m != null:
		for i in m.get_blend_shape_count():
			RenderingServer.instance_set_blend_shape_weight(shadow, i, m.get_blend_shape_value(i))


## It's in your picture again.
func give_back() -> void:
	if is_instance_valid(of):
		on = of.layers
		RenderingServer.instance_set_layer_mask(of.get_instance(), on)
	if shadow.is_valid():
		RenderingServer.free_rid(shadow)
		shadow = RID()
