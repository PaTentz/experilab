class_name Target
extends StaticBody3D
## Cartoon target dummy: watches the player, squashes when hit, pops into
## confetti on death, respawns after a moment. Health lives in HealthComponent.

@export var color := Color(1.0, 0.35, 0.35):
	set(value):
		color = value
		_apply_color()
@export var move_amp := 0.0             ## side-to-side movement distance (0 = static)
@export var move_speed := 1.5
@export var respawn_time := 2.5
@export var head_height := 1.25         ## hits above this height (from feet) are headshots
@export var crit_multiplier := 2.0

@onready var visual: Node3D = $Visual
@onready var body_mesh: MeshInstance3D = $Visual/Body
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var health: HealthComponent = $HealthComponent

var _body_mat: StandardMaterial3D
var _base_pos := Vector3.ZERO
var _t := 0.0
var _player: Node3D
var _squash: Tween


func _ready() -> void:
	add_to_group("targets")
	add_to_group("enemies")
	# Each target tints its own copy of the body material.
	_body_mat = (body_mesh.material_override as StandardMaterial3D).duplicate()
	body_mesh.material_override = _body_mat
	_apply_color()
	_base_pos = position
	_t = randf() * TAU
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	health.revived.connect(_on_revived)


func _apply_color() -> void:
	if _body_mat != null:
		_body_mat.albedo_color = color


func _physics_process(delta: float) -> void:
	_t += delta * move_speed
	if move_amp > 0.0:
		position = _base_pos + Vector3(sin(_t) * move_amp, 0.0, 0.0)
	if health.is_dead:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		var d := _player.global_position - global_position
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta))
	visual.position.y = absf(sin(_t * 2.0)) * 0.15


## Called by weapons. Works out headshots and applies damage.
func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.crit = at.y - global_position.y - visual.position.y > head_height
	r.damage = amount * (crit_multiplier if r.crit else 1.0)
	r.killed = health.take_damage(r.damage, at, r.crit)
	return r


func _physics_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	_spawn_number(amount, at, crit)
	_body_mat.albedo_color = Color.WHITE
	create_tween().tween_property(_body_mat, "albedo_color", color, 0.12)
	if _squash != null:
		_squash.kill()
	visual.scale = Vector3(1.35, 0.7, 1.35) if crit else Vector3(1.25, 0.8, 1.25)
	_squash = _physics_tween()
	_squash.tween_property(visual, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_died(crit: bool) -> void:
	collider.set_deferred("disabled", true)
	if _squash != null:
		_squash.kill()
	var tw := _physics_tween()
	tw.tween_property(visual, "scale", Vector3(1.6, 1.6, 1.6), 0.07)
	tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.1)
	Fx.hitstop(0.09 if crit else 0.06)
	Fx.shake(0.55 if crit else 0.45)
	Fx.kill_burst(global_position + Vector3(0.0, 1.1, 0.0), color)
	get_tree().create_timer(respawn_time).timeout.connect(health.revive)


func _on_revived() -> void:
	collider.set_deferred("disabled", false)
	_body_mat.albedo_color = color
	_physics_tween().tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	Fx.world().add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.2)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)
