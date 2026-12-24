class_name ScapegoatThreads
extends Node3D
## The threads of dark blood between the ones you hit and the goat that takes it (ScapegoatBears). Each shoots across, hangs there a moment and is
## drawn into the wound. A few of them, used again and again; only to look at.

const SKIN := preload("res://assets/materials/comic/scapegoat_thread.tres")
const MANY := 8

class Strand:
	var node: MeshInstance3D
	var from: Node3D            ## the one you hit, and where on it
	var from_at := Vector3.ZERO
	var to: Node3D              ## the wound
	var to_at := Vector3.ZERO
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var age := -1.0             ## seconds; below 0: it isn't there

static var _rope: Mesh          # a metre of it, bent by its shader

var _threads: Array[Strand] = []
var _next := 0
var _by: ScapegoatBears


func _init() -> void:
	name = "Threads"
	top_level = true
	if _rope == null:
		var c := CylinderMesh.new()
		c.height = 1.0
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.radial_segments = 8
		c.rings = 30
		_rope = c
	for i in MANY:
		var t := Strand.new()
		t.node = MeshInstance3D.new()
		t.node.mesh = _rope
		t.node.material_override = SKIN
		t.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		t.node.visible = false
		add_child(t.node)
		_threads.append(t)
	set_process(false)


## One, from `at` on `from` to `into` on `to`.
func fly(from: Node3D, at: Vector3, to: Node3D, into: Vector3, by: ScapegoatBears) -> void:
	_by = by
	var t := _threads[_next]
	_next = (_next + 1) % MANY
	t.from = from
	t.from_at = from.to_local(at)
	t.to = to
	t.to_at = to.to_local(into)
	t.a = at
	t.b = into
	t.age = 0.0
	t.node.set_instance_shader_parameter(&"seed", randf() * 10.0)
	_put(t)
	t.node.visible = true
	set_process(true)


## How many are in the air now.
func flying() -> int:
	return _threads.filter(func(t: Strand) -> bool: return t.age >= 0.0).size()


func _process(delta: float) -> void:
	var any := false
	for t in _threads:
		if t.age < 0.0:
			continue
		t.age += delta
		if t.age >= _by.thread_time:
			t.age = -1.0
			t.node.visible = false
			continue
		any = true
		_put(t)
	if not any:
		set_process(false)


func _put(t: Strand) -> void:
	if is_instance_valid(t.from) and t.from.is_inside_tree():
		t.a = t.from.to_global(t.from_at)
	if is_instance_valid(t.to) and t.to.is_inside_tree():
		t.b = t.to.to_global(t.to_at)
	var flies := minf(_by.thread_flies, _by.thread_time * 0.5)
	var goes := clampf(t.age / flies, 0.0, 1.0)
	var ends := clampf((t.age - flies * 1.3) / maxf(_by.thread_time - flies * 1.3, 0.01), 0.0, 1.0)
	var rise: float = t.a.distance_to(t.b) * _by.thread_rises * (1.0 - ends * 0.6)
	t.node.set_instance_shader_parameter(&"a", t.a)
	t.node.set_instance_shader_parameter(&"b", t.b)
	t.node.set_instance_shader_parameter(&"head", maxf(goes, 0.12))
	t.node.set_instance_shader_parameter(&"tail", ends * ends)
	t.node.set_instance_shader_parameter(&"rise", rise)
	t.node.set_instance_shader_parameter(&"age", t.age)
	var box := AABB(t.a, Vector3.ZERO).expand(t.b)
	box.size.y += rise
	t.node.custom_aabb = box.grow(0.6)
