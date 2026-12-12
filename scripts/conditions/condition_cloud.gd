@tool
class_name ConditionCloud
extends Node3D
## Something left on the ground for a while (docs/conditions.md): a cloud of steam you can't see
## through, burning ground, a puddle of oil. Everything with conditions inside it (enemies on
## the kit, players) has its `gives` built up while it stands there; `blocks_sight` makes
## enemies unable to see through it. A scene each in res://scenes/conditions/ (reactions and
## shots leave them).

const GROUP := "condition_clouds"

@export_range(0.5, 20.0, 0.25) var radius := 3.0   ## how far it reaches (metres)
@export_range(0.5, 20.0, 0.25) var height := 2.5   ## how high it reaches
@export_range(0.5, 60.0, 0.5) var life := 5.0      ## seconds it stays (it fades out over the last second)
## Builds this up on everything inside it (burning ground: burning). Empty: nothing.
@export var gives: ConditionDef
@export_range(0.0, 1000.0, 5.0) var gives_per_s := 80.0   ## how fast it builds it (per second)
## Enemies can't see through it (steam, smoke): their moves that need to see you wait.
@export var blocks_sight := false
@export var color := Color(1, 1, 1, 0.5)
## What it looks like: a soft dome of puffs (steam, smoke) or flames licking up off the ground.
@export_enum("Puffs", "Flames", "Puddle") var style := 0

var by: Node   ## who made it (credit for what it does)
var _t := 0.0
var _parts: CPUParticles3D
var _disc: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	if blocks_sight:
		add_to_group("sight_blockers")
	_build_look()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if _t >= life:
		queue_free()
		return
	var fade := clampf(life - _t, 0.0, 1.0)
	if _parts != null:
		_parts.emitting = fade > 0.3
	if _disc != null:
		(_disc.material_override as StandardMaterial3D).albedo_color.a = color.a * fade
	if gives != null:
		var at := global_position
		for c in Conditions.near(at + Vector3.UP * height * 0.5, radius + height):
			var p := Combat.center(c.body)
			if Vector2(p.x - at.x, p.z - at.z).length() <= radius and p.y >= at.y - 0.5 and p.y <= at.y + height + 0.5:
				c.build(gives, gives_per_s * delta, by)


## Does it block the line from `a` to `b` (seen from above, a cylinder)?
func blocks(a: Vector3, b: Vector3) -> bool:
	if not blocks_sight or _t >= life - 0.5:
		return false
	var c := global_position + Vector3.UP * height * 0.5
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var p := a + ab * t
	return Vector2(p.x - c.x, p.z - c.z).length() <= radius * 0.9 and absf(p.y - c.y) <= height * 0.5


## Is the line from `a` to `b` blocked by any cloud you can't see through?
static func sight_blocked(tree: SceneTree, a: Vector3, b: Vector3) -> bool:
	for n in tree.get_nodes_in_group("sight_blockers"):
		if n is ConditionCloud and (n as ConditionCloud).blocks(a, b):
			return true
	return false


func _build_look() -> void:
	if style == 2:   # a flat puddle
		_disc = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.03
		_disc.mesh = cyl
		_disc.position.y = 0.03
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = color
		m.metallic = 0.6
		m.roughness = 0.1
		_disc.material_override = m
		_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_disc)
		return
	_parts = CPUParticles3D.new()
	_parts.local_coords = false
	_parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var mesh := QuadMesh.new()
	mesh.material = ConditionLook.soft_material()
	_parts.mesh = mesh
	var fade := Gradient.new()
	if style == 1:   # flames
		mesh.size = Vector2(0.35, 0.35)
		_parts.amount = int(clampf(radius * radius * 10.0, 16.0, 120.0))
		_parts.lifetime = 0.7
		_parts.emission_box_extents = Vector3(radius * 0.8, 0.05, radius * 0.8)
		_parts.direction = Vector3.UP
		_parts.spread = 10.0
		_parts.gravity = Vector3(0, 3.0, 0)
		_parts.initial_velocity_min = 0.6
		_parts.initial_velocity_max = 1.6
		fade.set_color(0, Color(color, 0.9))
		fade.set_color(1, Color(color.darkened(0.5), 0.0))
	else:   # puffs
		mesh.size = Vector2(1.2, 1.2) * clampf(radius / 3.0, 0.6, 2.0)
		_parts.amount = int(clampf(radius * radius * 6.0, 20.0, 90.0))
		_parts.lifetime = 2.2
		_parts.emission_box_extents = Vector3(radius * 0.75, height * 0.4, radius * 0.75)
		_parts.position.y = height * 0.45
		_parts.direction = Vector3.UP
		_parts.spread = 180.0
		_parts.gravity = Vector3(0, 0.25, 0)
		_parts.initial_velocity_min = 0.05
		_parts.initial_velocity_max = 0.3
		_parts.preprocess = 1.0
		fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		fade.colors = PackedColorArray([Color(color, 0.0), color, Color(color, 0.0)])
	_parts.color_ramp = fade
	add_child(_parts)
	_parts.emitting = true
