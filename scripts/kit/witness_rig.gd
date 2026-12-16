class_name WitnessRig
extends Node3D
## The Witness's body: gold rings turning inside each other, their eyes wandering, one black eye in the middle. In a
## fight every eye turns to you. Its rings stop your shots; the gaps between them don't. When it dies nothing holds
## them up any more: they fall, ring on the floor like coins, and every eye squeezes shut.

@export_group("Pose")
## Its eyes light up, 0..1 (its gaze is about to burn, or does).
@export_range(0.0, 1.0, 0.01) var burn := 0.0
## Every eye squeezed shut, 0..1 (it looked too long).
@export_range(0.0, 1.0, 0.01) var shut := 0.0
@export_group("Its rings")
## How fast its rings turn, degrees a second, the outermost first.
@export var ring_speeds := PackedFloat32Array([14.0, -23.0, 34.0, -48.0])
## In a fight they turn this much faster. More = the gaps you shoot through come and go quicker.
@export_range(0.0, 10.0, 0.05) var fighting_speed := 2.2
## ...and this much while its gaze burns. Less = they nearly stand still, and so does your gap.
@export_range(0.0, 10.0, 0.05) var burning_speed := 0.45
## A shot on a ring knocks it round this much faster for a moment, degrees a second. 0 = it doesn't mind.
@export_range(0.0, 1000.0, 5.0) var knocked := 130.0
@export_group("Its death")
## Its rings and its eye fall and lie there. Off = it's just gone.
@export var falls := true
## Seconds they lie there before they shrink away.
@export_range(0.2, 30.0, 0.1) var lies_for := 5.0
## The sound of a ring landing (the bigger the ring, the deeper).
@export var clang: SoundDef

const FALLS_TO := 80.0   ## fallen further than this (metres), a piece is gone
const SIDES := 14        ## boxes a ring is made of, for your shots and for the floor
const SIZES: Array[Vector3] = [Vector3(2.15, 0.46, 0.15), Vector3(1.72, 0.40, 0.13), Vector3(1.33, 0.34, 0.12), Vector3(0.98, 0.28, 0.10)]   ## each ring: how far round, how wide, how thick (tools/bodies/witness.js)

var watch := 0.0             ## 0 = its eyes look anywhere, 1 = all of them at `target`
var target := Vector3.ZERO   ## what they look at, in the world
var _f: Fighter
var _rings: Array[Node3D] = []
var _axes: Array[Vector3] = []   # (what each turns round besides itself, so the gaps between them keep changing)
var _eyes: Array[GeometryInstance3D] = []
var _rays: Array[GeometryInstance3D] = []
var _kick: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _middle: Node3D
var _pace := 1.0


func _ready() -> void:
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	process_physics_priority = 1   # (after its fighter moved)
	for i in 4:
		_rings.append(get_node("Ring%d" % (i + 1)))
		_axes.append(Vector3(sin(i * 2.4), 0.6 * cos(i * 1.7), cos(i * 2.4)).normalized())
		_eyes.append(_rings[i].get_node("Eyes"))
		_rays.append(_rings[i].get_node("Rays"))
		_rays[i].custom_aabb = AABB(Vector3.ONE * -120.0, Vector3.ONE * 240.0)   # (its points go wherever it looks)
		_rings[i].rotate_object_local(Vector3.UP, randf() * TAU)
	_middle = get_node("Middle")
	_eyes.append(_middle.get_node("Eye"))
	if _f != null:
		_f.died.connect(fall)
		_f.hit_taken.connect(_on_hit)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: Fighter.body_step)
		if _f.situation == &"dead":
			return
		delta = _f.body_step(delta)
		if delta <= 0.0:
			return
	var fights := _f != null and _f.fighting()
	watch = move_toward(watch, 1.0 if fights else 0.0, delta * 2.2)
	_pace = lerpf(_pace, (lerpf(fighting_speed, burning_speed, clampf(burn * 1.5, 0.0, 1.0)) if fights else 1.0), 1.0 - exp(-5.0 * delta))
	for i in _rings.size():
		_kick[i] = move_toward(_kick[i], 0.0, knocked * 1.6 * delta)
		var step := (deg_to_rad(ring_speeds[i % maxi(ring_speeds.size(), 1)]) * _pace if not ring_speeds.is_empty() else 0.0) * delta
		_rings[i].rotate_object_local(Vector3.UP, step)
		_rings[i].rotate(_axes[i], step * 0.7 + deg_to_rad(_kick[i]) * delta)
		_rings[i].orthonormalize()
	var look := _middle.global_position - global_basis.z
	if _f != null and _f.gaze != null and _f.gaze.mode != Gaze.Mode.OFF:
		target = _f.gaze.meets
		look = _middle.global_position + _f.gaze.way
	elif _f != null and _f.target != null and is_instance_valid(_f.target) and fights:
		target = _f.target.global_position + Vector3.UP * 0.9
		look = target
	var d := look - _middle.global_position
	if d.length_squared() > 0.01:
		var k := _middle.global_basis.get_scale()
		var to := Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
		_middle.global_basis = _middle.global_basis.orthonormalized().slerp(to, 1.0 - exp(-10.0 * delta)).scaled_local(k)


func _process(_delta: float) -> void:
	for e in _eyes:
		e.set_instance_shader_parameter(&"watch", watch)
		e.set_instance_shader_parameter(&"target", target)
		e.set_instance_shader_parameter(&"burn", burn)
		e.set_instance_shader_parameter(&"shut_tight", shut)
	var r: Array = _f.gaze.rays() if _f != null and _f.gaze != null and _f.situation != &"dead" else [Vector3.ZERO, 0.0, 0.0]
	for m in _rays:
		m.visible = float(r[1]) > 0.0
		if m.visible:
			m.set_instance_shader_parameter(&"meet", r[0])
			m.set_instance_shader_parameter(&"power", r[1])
			m.set_instance_shader_parameter(&"heat", r[2])


# A shot on a ring knocks it round.
func _on_hit(hit: HitInfo, _r: HitResult) -> void:
	var p := _f.part_at(hit.at)
	var i := _rings.find(p.get_parent()) if p != null else -1
	if i >= 0 and knocked > 0.0:
		var arm := hit.at - _rings[i].global_position
		_kick[i] = knocked * (1.0 if arm.cross(hit.from_dir).dot(global_basis * _axes[i]) >= 0.0 else -1.0)


## Dead: nothing holds it up.
func fall() -> void:
	if not falls or not is_inside_tree():
		return
	var k := global_basis.get_scale().x
	for i in _rings.size():
		var rb := _loose(_rings[i].global_transform, 14.0 - i * 2.5)
		for s in SIDES:
			var c := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = _box(i) * k
			c.shape = b
			var at := _side(i, s)
			c.transform = Transform3D(at.basis, at.origin * k)
			rb.add_child(c)
		for m: String in ["Gold", "Eyes"]:
			_hand_over(_rings[i].get_node(m), rb, k)
		rb.linear_velocity = _f.velocity * 0.5 + Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 1.5), randf_range(-1.0, 1.0)) * 1.6
		rb.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (1.2 + i * 0.5)
		rb.contact_monitor = true
		rb.max_contacts_reported = 1
		var last := [-1.0]
		rb.body_entered.connect(func(_b: Node) -> void:
			var now := Fx.now()
			if now - float(last[0]) > 0.16 and rb.linear_velocity.length() + rb.angular_velocity.length() > 1.2:
				last[0] = now
				Sfx.play_def(clang, rb.global_position, clampf(rb.linear_velocity.length() / 9.0, 0.25, 1.0), [0.72, 0.9, 1.15, 1.5][i]))
	var eye := _loose(_middle.global_transform, 6.0)
	var ball := CollisionShape3D.new()
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = 0.44 * k
	eye.add_child(ball)
	for m: String in ["Eye", "Nerves"]:
		_hand_over(_middle.get_node(m), eye, k)
	eye.linear_velocity = _f.velocity * 0.5


# One loose piece of it, in the world, gone after a while (or when it has fallen too far).
func _loose(at: Transform3D, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.collision_layer = 2   # (as the spent shells: nothing walks into them)
	rb.collision_mask = 1
	rb.mass = mass
	rb.gravity_scale = 1.8
	rb.angular_damp = 0.6
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.28
	mat.friction = 0.5
	rb.physics_material_override = mat
	Fx.world().add_child(rb)
	rb.global_transform = at.orthonormalized()
	rb.reset_physics_interpolation()
	var from := rb.global_position.y
	var deep := Timer.new()   # (off into nothing: not for ever)
	deep.wait_time = 0.5
	deep.autostart = true
	deep.timeout.connect(func() -> void:
		if from - rb.global_position.y > FALLS_TO:
			rb.queue_free())
	rb.add_child(deep)
	var tw := rb.create_tween()
	tw.tween_interval(lies_for * randf_range(0.85, 1.15))
	tw.tween_callback(func() -> void: rb.freeze = true)
	tw.tween_method(func(s: float) -> void:
		for c in rb.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).scale = Vector3.ONE * s, global_basis.get_scale().x, 0.01, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(rb.queue_free)
	return rb


# One of its meshes, now on a loose piece; its eyes close, one after another.
func _hand_over(from: Node, rb: RigidBody3D, k: float) -> void:
	var src := from as MeshInstance3D
	var m := MeshInstance3D.new()
	m.mesh = src.mesh
	m.material_override = src.material_override
	m.scale = Vector3.ONE * k
	rb.add_child(m)
	if from.name == &"Eyes" or from.name == &"Eye":
		m.set_instance_shader_parameter(&"watch", 0.0)
		var tw := m.create_tween()
		tw.tween_method(func(v: float) -> void: m.set_instance_shader_parameter(&"shut_tight", v), shut, 1.0, 1.4)


# A ring as boxes: how big each is, and where the `s`th of them sits on ring `i`.
static func _box(i: int) -> Vector3:
	return Vector3(SIZES[i].z, SIZES[i].y, 2.0 * SIZES[i].x * tan(PI / SIDES))


static func _side(i: int, s: int) -> Transform3D:
	var a := TAU * s / SIDES
	return Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0.0, sin(a)) * SIZES[i].x)
