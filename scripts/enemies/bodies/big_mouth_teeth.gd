class_name BigMouthTeeth
extends Node
## A dead Big Mouth is a bag of teeth: with every hit of yours on it some fly out, with dark drops, and a lot as it bursts. It hangs on the dead
## body, and goes with it.

const TOOTH: Mesh = preload("res://assets/models/big_mouth/tooth.res")

var _dead: DeadBody
var _hits := 0.0
var _a_hit := 0              # (teeth, drops, how fast the teeth fly, how long they lie there, how far they get: BigMouthRig's settings)
var _drops := 0
var _speed := 0.0
var _time := 0.0
var _far := 0.0


## Looks after the body `f` leaves, as `rig` says; `at_once` teeth fly as `hit` kills it.
static func watch(rig: BigMouthRig, f: Fighter, hit: HitInfo, at_once: int) -> void:
	var t := BigMouthTeeth.new()
	t.name = "Teeth"
	t._a_hit = rig.teeth_a_hit
	t._drops = rig.drops_a_hit if f.def.wounds == null or f.def.wounds.blood > 0.0 else 0
	t._speed = rig.teeth_speed
	t._time = rig.teeth_time
	t._far = rig.teeth_far
	if hit != null:
		var way := (hit.cut.travel if hit.cut != null else hit.throws if hit.throws != Vector3.ZERO else hit.from_dir).normalized()
		_fly(rig.mouth(), way * 0.5, at_once, t._speed, t._time, t._far)
		BigMouthDrops.throw(hit.at, way + Vector3.UP * 0.4, t._drops * 2, 11.0, f.blood_color(), 0.35, 0.17)
	t._find(f)


# (Its body is made a moment after it died: once the slow motion of a dash slash is over, too.)
func _find(f: Fighter) -> void:
	var id := f.get_instance_id()
	var tree := f.get_tree()
	while is_instance_valid(f):
		for d: DeadBody in DeadBodies.all:
			if d.was_alive == id:
				_dead = d
				d.add_child(self)
				return
		await tree.process_frame
	queue_free()   # (never a bare free(): an exe does not know it, and then none of this script works there)


func _physics_process(_delta: float) -> void:
	if _dead.hits > _hits:
		_hits = _dead.hits
		if _dead.first != null and _hits < _dead.look.hits_to_burst - 0.001:
			_fly(_dead.first.middle(), Vector3.UP * 0.6, _a_hit, _speed, _time, _far)
			BigMouthDrops.throw(_dead.first.middle(), Vector3.UP, _drops, 8.0, _dead.blood_is, 0.6, 0.17)


func _exit_tree() -> void:
	if _dead != null and _dead.hits >= _dead.look.hits_to_burst - 0.001 and is_instance_valid(_dead.first):
		_fly.call_deferred(_dead.first.middle(), Vector3.UP, _a_hit * 3, _speed, _time, _far)
		BigMouthDrops.throw.call_deferred(_dead.first.middle(), Vector3.UP, _drops * 3, 11.0, _dead.blood_is, 0.9, 0.22)


static func _fly(from: Vector3, way: Vector3, many: int, speed: float, time: float, far: float) -> void:
	for i in many:
		var b := RigidBody3D.new()
		b.collision_layer = Layers.DEBRIS
		b.collision_mask = Layers.SOLID
		b.gravity_scale = 2.4
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		b.process_mode = Node.PROCESS_MODE_PAUSABLE
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.bounce = 0.45
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.09
		shape.shape = ball
		b.add_child(shape)
		var m := MeshInstance3D.new()
		m.mesh = TOOTH
		b.add_child(m)
		Fx.world().add_child(b)
		b.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), from + Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3)))
		b.reset_physics_interpolation()
		b.linear_velocity = (way + Vector3(randfn(0.0, 0.55), randf_range(0.25, 1.1), randfn(0.0, 0.55))) * speed * randf_range(0.6, 1.15)
		b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 18.0
		Fx.kills.keep_piece(b)
		var gone := m.create_tween()
		gone.tween_method(func(_u: float) -> void:
			if b.global_position.distance_to(from) > far:
				b.queue_free(), 0.0, 1.0, time * randf_range(0.8, 1.2))
		gone.tween_property(m, "scale", Vector3.ONE * 0.01, 0.3)
		gone.tween_callback(b.queue_free)
