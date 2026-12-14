@tool
class_name JumpPad
extends Node3D
## A pad that throws you when you land on it or walk over it (docs/zones.md): straight up, or
## up and along its -Z (`push`). Tilt the pad to tilt the throw. It gives your air jumps back,
## so you can still steer at the top. Its origin is the middle of its bottom (it sits on the floor).
## In the editor it draws the path you'll fly (from the movement numbers in use, with the Lab's
## saved changes), so you can aim it at a ledge. Lab > Jump pads tunes them all.

const GROUP := "jump_pads"

@export var enabled := true                  ## jump pads throw you (off: they're just floor)
@export_range(0.25, 3.0, 0.05) var power_scale := 1.0   ## every pad's throw times this (more = higher and further)
@export var refresh_air := true              ## a pad gives your air jump and double jump back

@export_group("Placed")
## How fast it throws you up, in m/s (about 16 = 5 m up, 24 = 12 m up).
@export_range(1.0, 80.0, 0.5, "or_greater", "suffix:m/s") var power := 18.0:
	set(v):
		power = v
		_preview()
## How fast it throws you along its -Z (the arrow), in m/s (0 = straight up).
@export_range(0.0, 80.0, 0.5, "or_greater", "suffix:m/s") var push := 0.0:
	set(v):
		push = v
		_preview()
## Its size: the pad's radius.
@export_range(0.3, 6.0, 0.05, "suffix:m") var radius := 1.2:
	set(v):
		radius = v
		_preview()
@export_group("")

signal launched(who: Player)

var throws := 0   ## times it threw someone (tests)
var _cd := {}     ## player instance id -> seconds before it can throw them again
var _look: Node3D
var _glow: StandardMaterial3D
var _flash := 0.0


func _ready() -> void:
	_build_look()
	if not Engine.is_editor_hint():
		add_to_group(GROUP)
		add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


## The throw it gives (world, m/s).
func throw_velocity() -> Vector3:
	return global_basis.orthonormalized() * Vector3(0.0, power, -push) * power_scale


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for k: int in _cd.keys():
		_cd[k] -= delta
		if _cd[k] <= 0.0:
			_cd.erase(k)
	_flash = maxf(_flash - delta * 3.0, 0.0)
	if _glow != null:
		_glow.emission_energy_multiplier = 1.0 + _flash * 4.0
	if not enabled:
		return
	var inv := global_transform.affine_inverse()
	for p: Player in Players.all():
		if _cd.has(p.get_instance_id()) or p.health <= 0.0:
			continue
		var l := inv * p.global_position
		if Vector2(l.x, l.z).length() > radius or l.y < -0.3 or l.y > 0.6:
			continue
		var v := throw_velocity()
		if push <= 0.0:   # (straight up: you keep the speed you came in with)
			v += Vector3(p.velocity.x, 0.0, p.velocity.z)
		if p.velocity.dot(v.normalized()) > v.length() * 0.8:   # (already flying off it)
			continue
		_cd[p.get_instance_id()] = 0.4
		p.launch(v)
		if refresh_air:
			p.refresh_air()
		throws += 1
		_flash = 1.0
		launched.emit(p)
		Sfx.play("jump", global_position, 1.0, 0.6)
		Fx.shockwave(global_position + global_basis.y * 0.05, radius * 1.4, Color(0.4, 0.9, 1.0, 0.6))


## Where a throw from here goes (world points), under the player's gravity, for `t` seconds.
func flight(g: float, t := 3.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var v := throw_velocity()
	var o := global_position
	var n := int(t / 0.05)
	for i in n + 1:
		var s := i * 0.05
		pts.append(o + v * s + Vector3.DOWN * 0.5 * g * s * s)
	return pts


func _build_look() -> void:
	if _look != null:
		_look.queue_free()
	_look = Node3D.new()
	add_child(_look, false, Node.INTERNAL_MODE_BACK)
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.08
	cyl.height = 0.12
	base.mesh = cyl
	base.position = Vector3.UP * 0.06
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.16, 0.18, 0.22)
	bm.metallic = 0.5
	base.material_override = bm
	_look.add_child(base)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.62
	tm.outer_radius = radius * 0.8
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.position = Vector3.UP * 0.13
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.4, 0.9, 1.0)
	_glow.emission_enabled = true
	_glow.emission = Color(0.4, 0.9, 1.0)
	ring.material_override = _glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(ring)
	if push > 0.0:   # which way it throws
		var arrow := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(radius * 0.5, radius * 0.7, 0.04)
		arrow.mesh = pm
		arrow.rotation = Vector3(-PI * 0.5, 0, 0)
		arrow.position = Vector3(0, 0.14, -radius * 0.1)
		arrow.material_override = _glow
		_look.add_child(arrow)
	if Engine.is_editor_hint():
		_draw_flight()


## In the editor: the path you'll fly, as a thin line (gravity from the movement numbers).
func _draw_flight() -> void:
	if not is_inside_tree():
		return
	var g: float = MovementRuler.saved_numbers().get("gravity", 24.0)
	var pts := flight(g)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var inv := global_transform.affine_inverse()
	for p in pts:
		im.surface_add_vertex(inv * p)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.4, 0.9, 1.0)
	mi.material_override = m
	_look.add_child(mi)


func _preview() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		_build_look()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and is_inside_tree():
		_build_look()   # (the path follows where the pad points)


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Jump pads"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
