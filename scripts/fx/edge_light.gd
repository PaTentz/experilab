class_name EdgeLight
extends MeshInstance3D
## The light that fills the edge of what's about to hit you while a blow you can parry winds up (AttackColors.edge_light, docs/boss_kit.md, "What the colour of an attack means"):
## a thin line along it that creeps out from its root and grows brighter, and is full as it glints (ParryGlint: then you parry). The fighter
## says how far along it is (Fighter._edge_tick); this draws it where its hit shape is now, every frame. It shows through everything, as the glint.

const FADE := 0.12   ## seconds it takes to go once its blow glints or its cut leaves
const WIDE := 0.02   ## half its width (with its halo) per metre away: about a hundredth of the screen's height across, near or far

var at: Node3D       ## what will hit you (a hit shape: the line runs along its longest side)
var near := Vector3.ZERO   ## the fighter's middle: the line starts from the end nearest it
var grow := 0.0      ## how far along the edge it has crept, 0..1
var bright := 0.0    ## how bright, 0..1 (times Edge Light Strength)

static var _material: StandardMaterial3D

var _im := ImmediateMesh.new()


func _init() -> void:
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.no_depth_test = true
		_material.vertex_color_use_as_albedo = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.render_priority = 9
		var g := Gradient.new()   # (across it: a hot thin middle in a soft halo, so it shows on a pale blade too, against what's behind)
		g.offsets = PackedFloat32Array([0.0, 0.3, 0.44, 0.5, 0.56, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.75), Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
		t.width = 4
		t.height = 64
		_material.albedo_texture = t
	material_override = _material
	visible = false


func _ready() -> void:
	global_transform = Transform3D.IDENTITY


## Where the line is now, root first (world), or [] if it has no long side.
func ends() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if at == null or not is_instance_valid(at) or not at.is_inside_tree():
		return out
	var root := at.get_parent().get_node_or_null("Root") as Node3D   # (a weapon with a trail: its edge runs from Root to Tip, as you see it)
	var tip := at.get_parent().get_node_or_null("Tip") as Node3D
	if root != null and tip != null:
		out = [root.global_position, tip.global_position]
		return out
	for c in at.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var half := Vector3.ZERO
		if cs.shape is BoxShape3D:
			var s := (cs.shape as BoxShape3D).size
			var i := 0 if s.x >= s.y and s.x >= s.z else (1 if s.y >= s.z else 2)
			half[i] = s[i] * 0.5
		elif cs.shape is CapsuleShape3D:
			half.y = (cs.shape as CapsuleShape3D).height * 0.5
		elif cs.shape is CylinderShape3D:
			half.y = (cs.shape as CylinderShape3D).height * 0.5
		else:
			continue
		var mid := cs.global_position
		var a := mid + cs.global_basis * half
		var b := mid - cs.global_basis * half
		if a.distance_to(near) < b.distance_to(near):   # (the root: the end nearest its body)
			out = [a, b]
		else:
			out = [b, a]
		return out
	return out


func _process(_delta: float) -> void:
	if grow <= 0.0 or bright <= 0.0:   # (dark: most of the time)
		if visible:
			visible = false
			_im.clear_surfaces()
		return
	_im.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var e := ends()
	visible = grow > 0.0 and bright > 0.0 and cam != null and e.size() == 2
	if not visible:
		return
	var from := e[0]
	var to := from.lerp(e[1], clampf(grow, 0.0, 1.0))
	var mid := (from + to) * 0.5
	var far := cam.global_position.distance_to(mid)
	var side := (to - from).cross(cam.global_position - mid)
	if side.length() < 0.0001:
		return
	side = side.normalized() * clampf(far * WIDE, 0.04, 1.2)   # (as thick on screen near or far)
	var k := clampf(bright, 0.0, 1.0) * AttackColors.LOOK.edge_strength
	var c := AttackColors.LOOK.parry
	var root := Color(c * 1.6, k * 0.6)   # (over 1: it blooms a little where the world glows)
	var tip := Color(c * 1.6, k)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var front := from.lerp(to, 0.8)   # (its front narrows to a point: it creeps out along the edge)
	var mid_c := root.lerp(tip, 0.8)
	for p: Array in [[from + side * 0.7, root, 0.0], [from - side * 0.7, root, 1.0], [front + side, mid_c, 0.0], [front - side, mid_c, 1.0], [to + side * 0.15, tip, 0.0], [to - side * 0.15, tip, 1.0]]:
		_im.surface_set_color(p[1])
		_im.surface_set_uv(Vector2(0.5, p[2]))
		_im.surface_add_vertex(p[0])
	_im.surface_end()
