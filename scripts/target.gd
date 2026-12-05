extends StaticBody3D
## Cartoon target dummy: watches the player, squashes when hit, pops into
## confetti on death, respawns after a moment.

const Fx := preload("res://scripts/fx.gd")
const HEAD_HEIGHT := 1.25   ## hits above this (from feet) are headshots

var max_health := 100.0
var move_amp := 0.0
var move_speed := 1.5
var color := Color(1.0, 0.35, 0.35)
var respawn_time := 2.5

var health := 100.0
var _base_pos := Vector3.ZERO
var _t := 0.0
var _visual: Node3D
var _body_mat: StandardMaterial3D
var _collider: CollisionShape3D
var _dead := false
var _player: Node3D
var _squash: Tween


func _ready() -> void:
	add_to_group("targets")
	health = max_health
	_base_pos = position
	_t = randf() * TAU

	_visual = Node3D.new()
	add_child(_visual)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.6
	cap.height = 2.0
	body.mesh = cap
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = color
	_body_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_body_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	body.material_override = _body_mat
	body.position.y = 1.0
	_visual.add_child(body)

	for side: float in [-1.0, 1.0]:
		var eye := _sphere(0.17, Color.WHITE)
		eye.position = Vector3(side * 0.24, 1.45, -0.48)
		_visual.add_child(eye)
		var pupil := _sphere(0.08, Color(0.05, 0.05, 0.12))
		pupil.position = Vector3(side * 0.24, 1.45, -0.63)
		_visual.add_child(pupil)

	_collider = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.6
	shape.height = 2.0
	_collider.shape = shape
	_collider.position.y = 1.0
	add_child(_collider)


func _sphere(r: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	return m


func _physics_process(delta: float) -> void:
	_t += delta * move_speed
	if move_amp > 0.0:
		position = _base_pos + Vector3(sin(_t) * move_amp, 0.0, 0.0)
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _dead:
		return
	if _player != null:
		var d := _player.global_position - global_position
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta))
	_visual.position.y = absf(sin(_t * 2.0)) * 0.15


## Returns {"killed": bool, "crit": bool}. Hits on the head (top of the capsule) deal 2x.
func take_hit(amount: float, at: Vector3) -> Dictionary:
	var result := {"killed": false, "crit": false}
	if _dead:
		return result
	var local_h := at.y - global_position.y - _visual.position.y
	var crit := local_h > HEAD_HEIGHT
	var dmg := amount * (2.0 if crit else 1.0)
	result["crit"] = crit
	health -= dmg
	_spawn_number(dmg, at, crit)

	_body_mat.albedo_color = Color.WHITE
	create_tween().tween_property(_body_mat, "albedo_color", color, 0.12)

	if _squash != null:
		_squash.kill()
	_visual.scale = Vector3(1.35, 0.7, 1.35) if crit else Vector3(1.25, 0.8, 1.25)
	_squash = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_squash.tween_property(_visual, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if health <= 0.0:
		_die(crit)
		result["killed"] = true
	return result


func _die(crit: bool) -> void:
	_dead = true
	_collider.set_deferred("disabled", true)
	if _squash != null:
		_squash.kill()
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_visual, "scale", Vector3(1.6, 1.6, 1.6), 0.07)
	tw.tween_property(_visual, "scale", Vector3(0.01, 0.01, 0.01), 0.1)
	var fx = Fx.instance
	fx.hitstop(0.09 if crit else 0.06)
	fx.shake(0.55 if crit else 0.45)
	fx.kill_burst(global_position + Vector3(0.0, 1.1, 0.0), color)
	get_tree().create_timer(respawn_time).timeout.connect(_respawn)


func _respawn() -> void:
	health = max_health
	_dead = false
	_collider.set_deferred("disabled", false)
	_body_mat.albedo_color = color
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_number(amount: float, at: Vector3, crit: bool) -> void:
	var l := Label3D.new()
	l.text = str(int(round(amount))) + ("!" if crit else "")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 110 if crit else 72
	l.outline_size = 22 if crit else 18
	l.pixel_size = 0.004
	l.modulate = Color(1.0, 0.4, 0.15) if crit else Color(1.0, 0.95, 0.3)
	l.outline_modulate = Color(0.15, 0.05, 0.2)
	Fx.instance.world().add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.2)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)
