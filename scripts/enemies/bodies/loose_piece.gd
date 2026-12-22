class_name LoosePiece
extends RigidBody3D
## A piece of something that came apart: it falls, knocks on the floor, lies there a while and shrinks away.

const FALLS_TO := 80.0   ## fallen further than this (metres), it's gone

var _clang: SoundDef
var _pitch := 1.0
var _last := -1.0


## A new one in the world at `at` (its scale is left out: `scale_now` is how big its meshes are), gone after about `lies_for` seconds.
static func make(at: Transform3D, mass_: float, lies_for: float, scale_now := 1.0, bounce := 0.28) -> LoosePiece:
	var rb := LoosePiece.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.collision_layer = Layers.DEBRIS   # (as the spent shells: nothing walks into them)
	rb.collision_mask = Layers.SOLID
	rb.mass = mass_
	rb.gravity_scale = 1.8
	rb.angular_damp = 0.6
	var mat := PhysicsMaterial.new()
	mat.bounce = bounce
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
				(c as MeshInstance3D).scale = Vector3.ONE * s, scale_now, 0.01, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(rb.queue_free)
	return rb


## A mesh on it, as big as `from` was.
func carry(from: MeshInstance3D, k: float, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = from.mesh
	m.material_override = from.material_override
	m.scale = Vector3.ONE * k
	m.position = at
	add_child(m)
	return m


func shape(s: Shape3D, at := Transform3D.IDENTITY) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	add_child(c)


## It sounds as it knocks on things: the harder, the louder.
func clangs(sound: SoundDef, pitch: float) -> void:
	_clang = sound
	_pitch = pitch
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_knock)


func _knock(_b: Node) -> void:
	var now := Fx.now()
	if now - _last > 0.16 and linear_velocity.length() + angular_velocity.length() > 1.2:
		_last = now
		Sfx.play_def(_clang, global_position, clampf(linear_velocity.length() / 9.0, 0.25, 1.0), _pitch)
