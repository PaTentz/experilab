class_name SlashTrail
extends RefCounted
## The arc a swung sword leaves: a ribbon from part of the way up the blade to its tip, clear at the inside, bright at the
## tip, fading with age. Yours (SwordView) and the one on a friend's sword (SwordModel) are the same.

const TIP := 1.02   ## how far out along the blade the ribbon's edge runs (1 = the tip)

var points: Array[Point] = []   ## oldest first
var thin := false               ## a dash cut's: a thin line in the hot colour (you have to see past it)
var node: MeshInstance3D
var _mesh := ImmediateMesh.new()


class Point:
	var inner: Vector3
	var tip: Vector3
	var age := 0.0   ## seconds


## Makes its node, a child of `under` named Trail. in_world: its points are places in the world, so it stays where they
## are drawn while `under` moves on (else they are places in `under`: yours, in your camera's space).
func _init(under: Node3D, in_world := false) -> void:
	node = MeshInstance3D.new()
	node.name = "Trail"
	node.top_level = in_world   # (before it is in the tree: after, it would keep the place `under` is at, on top of its points')
	node.mesh = _mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = _material()
	under.add_child(node)


## A new arc: the points of the last one go.
func start(as_thin := false) -> void:
	points.clear()
	thin = as_thin


## Gone at once.
func wipe() -> void:
	points.clear()
	_mesh.clear_surfaces()


## The points get older; those over `life` seconds go.
func grow_old(delta: float, life: float) -> void:
	for p in points:
		p.age += delta
	points = points.filter(func(p: Point) -> bool: return p.age < life)


## The blade is here now (`blade`: the hand and which way it's turned; `length`: hand to tip): one point more, the
## ribbon starting `inner` of the way up.
func add(blade: Transform3D, length: float, inner: float) -> void:
	var p := Point.new()
	p.inner = blade.origin + blade.basis.y * length * inner
	p.tip = blade.origin + blade.basis.y * length * TIP
	points.append(p)


## peak: how bright the newest end is; white: how white its tip.
func draw(life: float, col: Color, peak: float, white := 0.55) -> void:
	_mesh.clear_surfaces()
	if points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in points:
		var left := 1.0 - p.age / maxf(life, 0.01)
		_mesh.surface_set_color(Color(col, 0.0))
		_mesh.surface_add_vertex(p.inner)
		_mesh.surface_set_color(Color(col.lerp(Color.WHITE, white), left * left * peak))
		_mesh.surface_add_vertex(p.tip)
	_mesh.surface_end()


static func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX   # additive vanished on the bright floors
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = false
	return m
