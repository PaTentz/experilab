class_name SniperModel
extends WeaponModel
## The bolt-action sniper: a long barrel, a big scope, a brass bolt knob on the right. After
## each shot the hands roll the gun over and work the bolt: lift, pull back (the casing flies,
## Gun.BOLT_PULL), push forward, lock down; then it settles back. The steps are shares of the
## time between shots (stats.fire_rate), so they follow the Lab. The same in a friend's hand.
## The parts are built here (its scene has only the Grip and the Muzzle).

## Bolt steps, as shares of the time between shots: [start, end].
const LIFT := Vector2(0.15, 0.25)
const PULL := Vector2(0.25, 0.40)
const PUSH := Vector2(0.43, 0.58)
const LOCK := Vector2(0.58, 0.68)
const PULL_BACK := 0.1        ## how far the bolt comes back, metres
const LIFT_ANGLE := 1.25      ## how far the handle turns up, radians
const BOLT_Z := -0.03         ## where the bolt handle sits when it's home

const GRAPHITE := Color(0.3, 0.32, 0.38)
const GREEN := Color(0.16, 0.4, 0.31)
const BRASS := Color(0.9, 0.64, 0.3)
const LENS := Color(0.95, 0.18, 0.24)

var friend := false   ## a friend's model (set before it's added)
var _t := -1.0        ## seconds since the last shot (-1: resting)
var _bolt: Node3D     ## the handle and knob (turns up, slides back)
var _lens: StandardMaterial3D


func _init() -> void:
	var metal := _mat(GRAPHITE, true)
	var stock := _mat(GREEN, false)
	var brass := _mat(BRASS, true)
	_box(Vector3(0.09, 0.115, 0.44), Vector3(0, 0, -0.12), metal)            # receiver
	_box(Vector3(0.08, 0.13, 0.16), Vector3(0, -0.025, 0.11), stock)          # stock
	_box(Vector3(0.05, 0.04, 0.1), Vector3(0, 0.055, 0.12), stock)            # cheek rest
	_box(Vector3(0.078, 0.088, 0.32), Vector3(0, -0.008, -0.46), stock)       # handguard
	_box(Vector3(0.082, 0.012, 0.3), Vector3(0, 0.03, -0.46), brass)          # brass line along the top
	_box(Vector3(0.058, 0.12, 0.1), Vector3(0, -0.105, -0.2), metal)          # magazine
	_cyl(0.021, 0.62, Vector3(0, 0.018, -0.76), metal)                        # barrel
	_box(Vector3(0.056, 0.05, 0.085), Vector3(0, 0.018, -1.09), metal)        # muzzle brake
	for x: float in [-0.029, 0.029]:
		_box(Vector3(0.004, 0.032, 0.05), Vector3(x, 0.018, -1.09), _mat(Color(0.05, 0.05, 0.07), false))   # its vents
	# The scope: a tube on two rings, a wide front bell, a glint of lens.
	_cyl(0.03, 0.34, Vector3(0, 0.118, -0.17), metal)
	_cyl(0.046, 0.09, Vector3(0, 0.118, -0.37), metal)
	_cyl(0.04, 0.07, Vector3(0, 0.118, 0.02), metal)
	for z: float in [-0.25, -0.07]:
		_box(Vector3(0.05, 0.07, 0.03), Vector3(0, 0.07, z), metal)
	_lens = StandardMaterial3D.new()
	_lens.albedo_color = LENS
	_lens.emission_enabled = true
	_lens.emission = LENS
	_lens.emission_energy_multiplier = 0.7
	_lens.metallic = 0.8
	_lens.roughness = 0.15
	var lens := _cyl(0.04, 0.006, Vector3(0, 0.118, -0.418), _lens)
	lens.name = "Lens"
	# The bolt: a handle out to the right, a brass knob on the end.
	_bolt = Node3D.new()
	_bolt.name = "Bolt"
	_bolt.position = Vector3(0.045, 0.03, BOLT_Z)
	add_child(_bolt)
	var arm := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.009
	am.bottom_radius = 0.009
	am.height = 0.075
	arm.mesh = am
	arm.material_override = metal
	arm.rotation.z = PI * 0.5
	arm.position = Vector3(0.037, 0.0, 0.0)
	_bolt.add_child(arm)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.02
	km.height = 0.04
	knob.mesh = km
	knob.material_override = brass
	knob.position = Vector3(0.078, 0.0, 0.0)
	_bolt.add_child(knob)
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	if friend:   # (a friend's: it casts a shadow, like every gun in a friend's hand)
		for g: Node in find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func fired() -> void:
	_t = 0.0


func resume(progress: float) -> void:
	_t = progress * cycle() if progress >= 0.0 else -1.0


## The time between shots right now (the bolt's whole cycle).
func cycle() -> float:
	return 1.0 / maxf(stats.fire_rate, 0.05) if stats != null else 1.2


## How far through the cycle (0..1; -1 resting).
func phase() -> float:
	return clampf(_t / cycle(), 0.0, 1.0) if _t >= 0.0 else -1.0


func show_state(delta: float, _charge: float, _busy: bool) -> void:
	if _t >= 0.0:
		_t += delta
		if _t >= cycle():
			_t = -1.0
	var k := phase()
	var lift := 0.0
	var back := 0.0
	if k >= 0.0:
		lift = _ease(k, LIFT) * (1.0 - _ease(k, LOCK))
		back = _ease(k, PULL) * (1.0 - _ease(k, PUSH))
	_bolt.rotation.x = 0.0
	_bolt.rotation.z = lift * LIFT_ANGLE
	_bolt.position.z = BOLT_Z + back * PULL_BACK
	# The lens catches the light when the gun turns (a little shimmer while it's still).
	_lens.emission_energy_multiplier = 0.7 + sin(Time.get_ticks_msec() * 0.002) * 0.15


## Rolled over toward you to work the bolt, then back.
func hold_pose() -> Array:
	var k := phase()
	if k < 0.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var w := _ease(k, Vector2(0.08, 0.2)) * (1.0 - _ease(k, Vector2(0.66, 0.92)))
	var tug := _ease(k, PULL) * (1.0 - _ease(k, PUSH))   # the pull tugs the gun back a touch
	return [Vector3(-0.05, -0.02, 0.03 + tug * 0.02) * w, Vector3(0.1 + tug * 0.04, 0.12, 0.42) * w]


## 0 before the step, 1 after, eased in between.
static func _ease(k: float, step: Vector2) -> float:
	return smoothstep(step.x, step.y, k)


func _mat(c: Color, metal: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if metal:
		m.metallic = 0.65
		m.roughness = 0.32
	else:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	return m


func _box(size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	add_child(mi)
	return mi


## A cylinder lying along the barrel (Z).
func _cyl(r: float, length: float, at: Vector3, m: Material) -> MeshInstance3D:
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
	add_child(mi)
	return mi
