@tool
class_name LavaPool
extends Node3D
## A lava field in a level (VERTIGO's foundry): always molten.
## It brings its own floor (top at `top`), outside the level's geometry, so the navmesh
## leaves it out: walkers go round it instead of strolling through. The grapple still
## hooks it (layer 1). Standing in it burns you and pops you up ("hot foot", like MOLTO's
## lava), and the HUD says LAVA! while you're over it. Drawn with Look's lava material,
## with embers drifting off it.
## Place it in the editor (you see the field there) or set `rects` (and the numbers) before
## adding it to the tree.

signal player_burned

@export_group("Placed")
@export var rects: Array[Rect2] = []:   ## the field, as x/z rectangles (from its position)
	set(v):
		rects = v
		_preview()
@export var top := 0.0                 ## the lava's surface height (from its position)
@export var damage := 12.0             ## damage each time it burns you
@export var bounce := 10.0             ## upward kick (m/s) when it burns you
@export var cooldown := 0.4            ## seconds between burns while you stand in it
@export_group("")

var floor_body: StaticBody3D
var surfaces: Array[MeshInstance3D] = []
var embers: Array[GPUParticles3D] = []
var _cd := 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()
		return
	add_to_group("lava")
	floor_body = StaticBody3D.new()
	floor_body.name = "Floor"
	add_child(floor_body)
	for r in rects:
		var c := r.get_center()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(r.size.x, 1.0, r.size.y)
		cs.shape = box
		cs.position = Vector3(c.x, top - 0.5, c.y)
		floor_body.add_child(cs)
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r.size
		mi.mesh = plane
		mi.position = Vector3(c.x, top + 0.02, c.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		surfaces.append(mi)
		embers.append(_make_embers(r))
	Look.lava_look_changed.connect(_restyle)
	_restyle()


## In the editor: the field as flat orange, redrawn as you change it.
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	for c in get_children(true):
		if c.has_meta("preview"):
			c.queue_free()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.4, 0.08)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.35, 0.05)
	for r in rects:
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r.size
		mi.mesh = plane
		mi.material_override = m
		mi.position = Vector3(r.get_center().x, top + 0.02, r.get_center().y)
		mi.set_meta("preview", true)
		add_child(mi, false, Node.INTERNAL_MODE_BACK)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	if Look.lava_look_changed.is_connected(_restyle):
		Look.lava_look_changed.disconnect(_restyle)


## Is this point over the field (x/z only)?
func contains(p: Vector3) -> bool:
	var o := global_position if is_inside_tree() else position
	for r in rects:
		if r.has_point(Vector2(p.x - o.x, p.z - o.z)):
			return true
	return false


## For the HUD: 2 while you stand in the lava or hang just above it (nothing in between),
## else 0. (MOLTO's tiles also say 1 = heating up; this lava is always hot.)
func danger_under_player() -> int:
	var p := Players.local()   # the HUD warning: yours
	if p == null or not contains(p.global_position) or p.global_position.y > global_position.y + top + 1.5:
		return 0
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.1, p.global_position + Vector3.DOWN * 1.6)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 2 if not hit.is_empty() and hit["collider"] == floor_body else 0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_cd -= delta
	if Combat.zones_on:
		for r in rects:
			var c := r.get_center()
			Combat.zone_box(global_position + Vector3(c.x, top + 0.15, c.y), Vector3(r.size.x, 0.3, r.size.y))
	if _cd > 0.0:
		return
	for p: Player in Players.all():   # everyone standing in it
		if not p.is_on_floor() or p.global_position.y > global_position.y + top + 0.3 or not contains(p.global_position):
			continue
		_cd = cooldown
		p.take_hit(damage, Vector3.ZERO, "lava")
		p.launch(Vector3(p.velocity.x, bounce, p.velocity.z))
		Fx.kill_burst(p.global_position + Vector3.UP * 0.2, Color(1.0, 0.45, 0.1))
		player_burned.emit()


## The Lab switched the lava look: the shader or the old flat orange, embers on or off.
func _restyle() -> void:
	var mat := Look.lava_material()
	for mi in surfaces:
		mi.material_override = mat
	for e in embers:
		e.emitting = Look.lava_embers
		e.visible = Look.lava_embers


## Sparks rising off one rectangle of the field: a few per 25 m², drifting up and fading.
func _make_embers(r: Rect2) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.amount = clampi(int(r.get_area() / 25.0), 6, 160)
	e.lifetime = 2.6
	e.preprocess = 2.6
	e.randomness = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(r.size.x * 0.5, 0.05, r.size.y * 0.5)
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.4, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	fade.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	e.process_material = pm
	e.draw_pass_1 = _ember_mesh()
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := r.get_center()
	e.position = Vector3(c.x, top + 0.1, c.y)
	e.visibility_aabb = AABB(Vector3(-r.size.x * 0.5, -0.5, -r.size.y * 0.5), Vector3(r.size.x, 8.0, r.size.y))
	add_child(e)
	return e


## One small glowing billboard square, shared by every ember.
static func _ember_mesh() -> Mesh:
	return Shapes.shared("lava_ember", func() -> Resource:
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m
		return q)
