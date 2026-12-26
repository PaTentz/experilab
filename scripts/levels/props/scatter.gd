@tool
class_name Scatter
extends Node3D
## Lots of small things sprinkled over a patch: grass tufts or flowers. Looks only (you walk
## through them), drawn in one go however many there are. Round patch (radius) or a rectangle
## (size, when radius is 0), around this node. Keep places clear with ScatterHole children
## (paths, a pond, a statue). On a hill (a HillPiece, or the top of a BallPiece, in the same scene) they sit on its slope,
## beside its path. None in a RockPiece.
## Shows in the editor as you change it; `variety` shuffles where they go.

enum Kind { GRASS, FLOWERS }

## What's sprinkled.
@export var kind := Kind.GRASS:
	set(v):
		kind = v
		_changed()
## A round patch this wide (from the middle). 0: use size instead.
@export_custom(PROPERTY_HINT_RANGE, "0,200,0.5,or_greater,suffix:m") var radius := 5.0:
	set(v):
		radius = v
		_changed()
## A rectangular patch (x, z), when radius is 0.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector2(10, 10):
	set(v):
		size = v
		_changed()
## Keeps the middle of a round patch clear (a flower bed round a statue).
@export_custom(PROPERTY_HINT_RANGE, "0,100,0.1,or_greater,suffix:m") var hole := 0.0:
	set(v):
		hole = v
		_changed()
## How many to try to place (ones landing in a hole are left out).
@export_range(1, 20000, 1, "or_greater") var count := 200:
	set(v):
		count = v
		_changed()
## Shuffles where they go.
@export var variety := 0:
	set(v):
		variety = v
		_changed()
## Their colours: each one gets one of these at random.
@export var colors: PackedColorArray = PackedColorArray([Color(0.22, 0.55, 0.2), Color(0.29, 0.6, 0.23), Color(0.36, 0.66, 0.26)]):
	set(v):
		colors = v
		_changed()
## How big the smallest are: grass tufts about 0.05, flower heads about 0.06.
@export_custom(PROPERTY_HINT_RANGE, "0.01,2,0.01,or_greater,suffix:m") var min_size := 0.05:
	set(v):
		min_size = v
		_changed()
## How big the biggest are: grass tufts about 0.09, flower heads about 0.1.
@export_custom(PROPERTY_HINT_RANGE, "0.01,2,0.01,or_greater,suffix:m") var max_size := 0.09:
	set(v):
		max_size = v
		_changed()

var drawn := true   ## off: it draws nothing, somebody else grows something there (points(): ParkLook)
var placed := 0   ## how many it drew (tests)
var _drawn: Array[Node] = []
static var _mats := {}
static var _meshes := {}


func _ready() -> void:
	_rebuild()


func _changed() -> void:
	if is_inside_tree():
		if Engine.is_editor_hint():
			_rebuild.call_deferred()
		else:
			_rebuild()


## The points it covers (world), in the order they're drawn, and each one's random numbers.
func points() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = variety
	var holes: Array[ScatterHole] = []
	for c in get_children():
		if c is ScatterHole:
			holes.append(c)
	var hills: Array = []   # (each can tell how high it is somewhere: top_at)
	var root := owner if owner != null else self
	for b in root.find_children("*", "BallPiece", true, false):
		if not (b as BallPiece).whole():
			hills.append(b)
	var lands: Array[HillPiece.Land] = []
	for h in root.find_children("*", "HillPiece", true, false):
		lands.append((h as HillPiece).land())
	hills.append_array(lands)
	var rocks := root.find_children("*", "RockPiece", true, false)
	var out: Array = []
	for i in count:
		var local: Vector3
		if radius > 0.0:
			var a := rng.randf() * TAU
			var d := lerpf(hole, radius, sqrt(rng.randf())) if hole > 0.0 else sqrt(rng.randf()) * radius
			local = Vector3(sin(a), 0, cos(a)) * d
		else:
			local = Vector3(rng.randf_range(-size.x, size.x) * 0.5, 0, rng.randf_range(-size.y, size.y) * 0.5)
		var r := [rng.randf(), rng.randf(), rng.randf(), rng.randi()]
		var p := global_transform * local
		if holes.any(func(h: ScatterHole) -> bool: return h.covers(p)) or lands.any(func(l: HillPiece.Land) -> bool: return l.off_way(p.x, p.z) < 0.0) \
				or rocks.any(func(s: RockPiece) -> bool: return s.covers(p)):
			continue
		for h: Object in hills:
			p.y = maxf(p.y, h.call("top_at", p.x, p.z))
		out.append([p, r])
	return out


func _rebuild() -> void:
	for n in _drawn:
		if is_instance_valid(n):
			n.queue_free()
	_drawn.clear()
	if not drawn:
		return
	var pts := points()
	placed = pts.size()
	var inv := global_transform.affine_inverse()
	var heads: Array[Transform3D] = []
	var stems: Array[Transform3D] = []
	var cols: Array[Color] = []
	for e: Array in pts:
		var p: Vector3 = inv * (e[0] as Vector3)
		var r: Array = e[1]
		var s := lerpf(min_size, max_size, float(r[0]))
		var c: Color = colors[int(r[3]) % colors.size()] if not colors.is_empty() else Color.WHITE
		if kind == Kind.GRASS:
			var tilt := lerpf(-0.2, 0.2, float(r[2]))
			heads.append(Transform3D(Basis(Vector3.UP, float(r[1]) * TAU) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(s, s * 3.5, s)), p + Vector3.UP * s * 1.6))
		else:
			var h: float = 0.14 + float(r[1]) * 0.12
			heads.append(Transform3D(Basis().scaled(Vector3.ONE * s), p + Vector3.UP * h))
			stems.append(Transform3D(Basis.from_scale(Vector3(0.012, h, 0.012)), p + Vector3.UP * h * 0.5))
		cols.append(c)
	if kind == Kind.GRASS:
		_multi(_mesh("blade"), _mat("tint", Color.WHITE), heads, cols, false)
	else:
		_multi(_mesh("ball"), _mat("tint", Color.WHITE), heads, cols, true)
		_multi(_mesh("stem"), _mat("stem", Color(0.2, 0.5, 0.18)), stems, [], false)


func _multi(mesh: Mesh, mat: Material, xfs: Array[Transform3D], cols: Array, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if not cols.is_empty():
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi, false, Node.INTERNAL_MODE_BACK)
	_drawn.append(mmi)


static func _mesh(what: String) -> Mesh:
	if not _meshes.has(what):
		match what:
			"blade":
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = 1.0
				c.height = 1.0
				c.radial_segments = 4
				c.rings = 1
				_meshes[what] = c
			"ball":
				var b := SphereMesh.new()
				b.radius = 1.0
				b.height = 2.0
				b.radial_segments = 6
				b.rings = 3
				_meshes[what] = b
			_:
				var s := CylinderMesh.new()
				s.top_radius = 1.0
				s.bottom_radius = 1.0
				s.height = 1.0
				s.radial_segments = 4
				s.rings = 1
				_meshes[what] = s
	return _meshes[what]


static func _mat(what: String, c: Color) -> StandardMaterial3D:
	if not _mats.has(what):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		if what == "tint":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true   # (the colours are picked by eye)
		m.roughness = 0.8
		_mats[what] = m
	return _mats[what]
