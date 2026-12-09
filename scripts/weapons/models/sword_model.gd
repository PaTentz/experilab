class_name SwordModel
extends WeaponModel
## The sword's look, the same for everyone: a katana-ish blade from boxes (wrapped grip, gold
## guard, slightly curved steel with a glowing edge). The blade runs along +Y from the hand
## (origin); the edge faces +X. Your Sword builds it in your hand (build() into its pivot,
## its edge heating with your speed); a friend's figure holds one of these, whose edge flares
## while they swing.

const BLADE_COLOR := Color(0.86, 0.9, 1.0)
const EDGE_COLOR := Color(0.3, 0.95, 1.0)
const LENGTH := 0.9

var _edge: StandardMaterial3D
var _length := LENGTH
var _trail: ImmediateMesh   ## (a friend's) the glowing arc while they swing: the same one yours leaves
var _trail_pts: Array = []  ## [inner, tip, age], world space

const TRAIL_TIME := 0.13   ## seconds the arc stays (as Sword.trail_time)


func _ready() -> void:
	if get_child_count() == 0:   # (a friend's: built here, casting a shadow)
		var m := build(self, BLADE_COLOR, EDGE_COLOR, LENGTH, true)
		_edge = m["edge"]
		_length = m["length"]
		_trail = ImmediateMesh.new()
		var tn := MeshInstance3D.new()
		tn.name = "Trail"
		tn.mesh = _trail
		tn.top_level = true
		tn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tn.material_override = trail_material()
		add_child(tn)
		var muzzle := Marker3D.new()   # (the tip: where a friend's sword "shot" effects start)
		muzzle.name = "Muzzle"
		muzzle.position = Vector3(0.0, float(m["length"]), 0.0)
		add_child(muzzle)


## Build the sword's parts into `into`. Returns {"blade": its material, "edge": the edge's
## material, "length": hand to tip (metres)}.
static func build(into: Node3D, blade_color: Color, edge_color: Color, length := LENGTH, shadow := false) -> Dictionary:
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.22, 0.1, 0.32)
	grip_mat.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.3)
	gold.metallic = 0.8
	gold.roughness = 0.3
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = blade_color
	blade_mat.metallic = 0.85
	blade_mat.roughness = 0.18
	var edge_mat := StandardMaterial3D.new()
	edge_mat.albedo_color = edge_color
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.emission_enabled = true
	edge_mat.emission = edge_color
	_part(into, Vector3(0.026, 0.2, 0.022), Vector3(0.0, -0.06, 0.0), grip_mat, "Grip", shadow)
	for y: float in [-0.12, -0.07, -0.02]:   # wrap bands
		_part(into, Vector3(0.03, 0.008, 0.026), Vector3(0.0, y + 0.02, 0.0), gold, "Wrap", shadow)
	_part(into, Vector3(0.032, 0.018, 0.028), Vector3(0.0, -0.165, 0.0), gold, "Pommel", shadow)
	_part(into, Vector3(0.085, 0.012, 0.064), Vector3(0.0, 0.045, 0.0), gold, "Guard", shadow)
	_part(into, Vector3(0.04, 0.022, 0.018), Vector3(0.0, 0.062, 0.0), gold, "Collar", shadow)
	# Curved blade: segments, each tipped a little further back (the edge side is convex).
	var segs := 6
	var seg_len := length / float(segs)
	var y := 0.06
	var x := 0.0
	for i in segs:
		var bend := 0.035 * float(i)
		var w := lerpf(0.05, 0.036, float(i) / float(segs - 1))
		var c := Vector3(x - sin(bend) * seg_len * 0.5, y + cos(bend) * seg_len * 0.5, 0.0)
		var seg := _part(into, Vector3(w, seg_len * 1.04, 0.012), c, blade_mat, "Blade", shadow)
		seg.rotation.z = bend
		var edge := _part(into, Vector3(0.008, seg_len * 1.04, 0.014), c + Vector3(w * 0.5, 0.0, 0.0).rotated(Vector3.FORWARD, -bend), edge_mat, "Edge", shadow)
		edge.rotation.z = bend
		y += cos(bend) * seg_len
		x -= sin(bend) * seg_len
	var tip := _part(into, Vector3(0.03, 0.06, 0.012), Vector3(x - 0.006, y + 0.02, 0.0), blade_mat, "Tip", shadow)
	tip.rotation.z = 0.6
	return {"blade": blade_mat, "edge": edge_mat, "length": y}


static func _part(into: Node3D, size: Vector3, at: Vector3, mat: Material, n: String, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.name = n
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)
	return mi


func show_state(delta: float, _charge: float, busy: bool) -> void:
	if _edge != null:
		_edge.emission_energy_multiplier = 3.0 if busy else 1.6
	if _trail == null:
		return
	for p: Array in _trail_pts:
		p[2] = float(p[2]) + delta
	_trail_pts = _trail_pts.filter(func(p: Array) -> bool: return float(p[2]) < TRAIL_TIME)
	if busy and is_visible_in_tree():
		var xf := global_transform.orthonormalized()
		_trail_pts.append([xf * Vector3(0.0, _length * 0.3, 0.0), xf * Vector3(0.0, _length * 1.02, 0.0), 0.0])
	draw_trail(_trail, _trail_pts, TRAIL_TIME, EDGE_COLOR, 0.75)


## The slash arc's material (yours and friends').
static func trail_material() -> StandardMaterial3D:
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX   # additive vanished on the bright floors
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.vertex_color_use_as_albedo = true
	tm.no_depth_test = false
	return tm


## Draw the slash arc from its points ([inner, tip, age]): clear at the inside, bright at the tip, fading with age.
static func draw_trail(mesh: ImmediateMesh, pts: Array, life_t: float, col: Color, peak: float) -> void:
	mesh.clear_surfaces()
	if pts.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p: Array in pts:
		var life := 1.0 - float(p[2]) / maxf(life_t, 0.01)
		mesh.surface_set_color(Color(col, 0.0))
		mesh.surface_add_vertex(p[0])
		mesh.surface_set_color(Color(col.lerp(Color.WHITE, 0.55), life * life * peak))
		mesh.surface_add_vertex(p[1])
	mesh.surface_end()
