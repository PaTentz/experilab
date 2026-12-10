class_name GunKit
## The parts every gun model is built from, and the one palette they share, so every gun looks
## like it comes from the same world: graphite metal, brass details, a dark slot black, and one
## furniture colour per gun (the sniper's deep green, the rifle's deep purple, the shotgun's
## crimson), with one small glowing accent (the sniper's lens, the rifle's sight dot, the
## shotgun's bead). Models call these in _init(); materials are shared between models.

const GRAPHITE := Color(0.3, 0.32, 0.38)     ## the metal of every gun
const DARK := Color(0.12, 0.12, 0.15)        ## darker metal: rails, vents' surrounds, the bore
const SLOT := Color(0.05, 0.05, 0.07)        ## slots and holes
const BRASS := Color(0.9, 0.64, 0.3)         ## knobs, lines, shells
const GREEN := Color(0.16, 0.4, 0.31)        ## the sniper's furniture
const PURPLE := Color(0.27, 0.2, 0.42)       ## the rifle's furniture
const CRIMSON := Color(0.55, 0.11, 0.17)     ## the shotgun's furniture
const LENS := Color(0.95, 0.18, 0.24)        ## the sniper's lens
const ACID := Color(0.62, 1.0, 0.3)          ## the rifle's sight dot

static var _mats := {}


## A shared material: metal (shiny) or furniture (toon-lit, like the world).
static func mat(c: Color, metal: bool) -> StandardMaterial3D:
	var key := "%s/%s" % [c.to_html(), metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if metal:
		m.metallic = 0.65
		m.roughness = 0.32
	else:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	_mats[key] = m
	return m


## A glowing material (a lens, a sight dot): each model gets its own, so it can shimmer.
static func glow(c: Color, energy := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.metallic = 0.8
	m.roughness = 0.15
	return m


static func box(parent: Node, size: Vector3, at: Vector3, m: Material, part_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	if part_name != "":
		mi.name = part_name
	parent.add_child(mi)
	return mi


## A cylinder lying along the barrel (Z).
static func cyl(parent: Node, r: float, length: float, at: Vector3, m: Material, part_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 16
	mi.mesh = c
	mi.material_override = m
	mi.rotation.x = PI * 0.5
	mi.position = at
	if part_name != "":
		mi.name = part_name
	parent.add_child(mi)
	return mi


## A moving part: an empty node the pieces hang off (a bolt, a pump, a magazine).
static func part(parent: Node, part_name: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = part_name
	n.position = at
	parent.add_child(n)
	return n


## A rail along the top: a strip with small teeth.
static func rail(parent: Node, length: float, at: Vector3) -> void:
	var dark := mat(DARK, true)
	box(parent, Vector3(0.05, 0.012, length), at, dark)
	var n := int(length / 0.03)
	for i in n:
		box(parent, Vector3(0.056, 0.008, 0.012), at + Vector3(0.0, 0.009, -length * 0.5 + (i + 0.5) * length / n), dark)


## Vents down both sides of a handguard / brake.
static func vents(parent: Node, count: int, from: Vector3, step: float, size: Vector3, half_width: float) -> void:
	var slot := mat(SLOT, false)
	for i in count:
		for x: float in [-half_width, half_width]:
			box(parent, size, from + Vector3(x, 0.0, -step * i), slot)


## No shadows from your own gun (a friend's turns them on: WeaponDef.make_friend_model).
static func no_shadows(root: Node) -> void:
	for g: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 0 before the step, 1 after, eased in between.
static func step(k: float, s: Vector2) -> float:
	return smoothstep(s.x, s.y, k)
