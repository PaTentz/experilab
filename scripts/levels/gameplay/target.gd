@icon("res://assets/editor_icons/enemy.svg")
class_name Target
extends StaticBody3D
## Cartoon target dummy: watches the player, squashes when hit, pops into
## confetti on death, respawns after a moment. Health lives in HealthComponent.

@export var color := Color(1.0, 0.35, 0.35):   ## the colour of the target
	set(value):
		color = value
		_apply_color()
@export var move_amp := 0.0             ## how far the target slides side to side, in metres (0 = stands still)
@export var move_speed := 1.5   ## how fast the target slides
@export var respawn_time := 2.5   ## seconds before a destroyed target comes back
@export var kill: KillLook   ## how it dies, its own (a KillLook file: resources/fx/kills/); empty: the plain one
@export var head_height := 1.25         ## hits above this height (metres from its feet) count as head shots

@onready var visual: Node3D = $Visual
@onready var body_mesh: MeshInstance3D = $Visual/Body
@onready var collider: CollisionShape3D = $CollisionShape3D
@onready var health: HealthComponent = $HealthComponent

var _body_mat: StandardMaterial3D
var _base_pos := Vector3.ZERO
var _t := 0.0
var _player: Player
var _squash: Tween
var _hit_at := Vector3.ZERO    ## where the last hit landed
var _hit_way := Vector3.ZERO   ## the way the last hit went (its burst flies that way)
var _halves: Array[RigidBody3D] = []   ## what a blade or an explosion left of it


func _ready() -> void:
	add_to_group("targets")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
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
	_player = Players.nearest(global_position)
	if _player != null:
		var d := _player.global_position - global_position
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * delta))
	visual.position.y = absf(sin(_t * 2.0)) * 0.15


## Called by weapons. Works out headshots and applies damage.
func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.crit = at.y - global_position.y - visual.position.y > head_height and Combat.now.head_mult > 1.0   # (the weapon's head bonus)
	r.damage = amount * (Combat.now.head_mult if r.crit else 1.0)
	_hit_at = at
	_hit_way = Combat.now.travel
	if _hit_way == Vector3.ZERO and Players.local() != null:   # (not a projectile: from you to where it landed)
		_hit_way = at - Players.local().global_position
	r.killed = health.take_damage(r.damage, at, r.crit)
	return r


func _physics_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit)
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
	var dies := kill if kill != null else Fx.kill_look
	var cut := Combat.now.cut if dies.cut.enabled else null
	var flies := Combat.now.throws != Vector3.ZERO and dies.punch.enabled
	var burns := not flies and cut == null and Combat.now.tags.has("explosive") and dies.burn.enabled
	if flies:   # (killed by a fist: it flies off whole and breaks where it lands)
		Fx.throw_body(visual, Combat.now.throws * (dies.punch.hook_punch_mult if Combat.now.source == &"hook punch" else 1.0), color, [], Callable(), dies)
		tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.001)
	elif burns:   # (killed by an explosion: it burns away whole)
		var b := Fx.burn_away(visual, _hit_at, dies)
		if b != null:
			_halves = [b]
		tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.001)
	elif cut != null:   # (killed by a blade: it falls in two)
		_halves = Fx.cut_apart(visual, cut, _hit_way, dies)
		tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.001)
	else:
		tw.tween_property(visual, "scale", Vector3(1.6, 1.6, 1.6), 0.07)
		tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.1)
	Fx.hitstop(0.09 if crit else 0.06)
	Fx.shake(0.55 if crit else 0.45)
	if not flies and (cut == null or dies.cut.burst_too) and (not burns or dies.burn.burst_too):
		Fx.kill(global_position + Vector3(0.0, 1.1, 0.0), color, [], _hit_way, dies)
	get_tree().create_timer(respawn_time).timeout.connect(health.revive)


func _on_revived() -> void:
	for h: Variant in _halves:   # (it comes back where its lower half may still stand)
		if is_instance_valid(h):
			(h as Node).queue_free()
	_halves.clear()
	collider.set_deferred("disabled", false)
	_body_mat.albedo_color = color
	_physics_tween().tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Targets"   ## its section in the Lab (F1)
var lab_tab := "Enemies"   ## the Lab tab that section sits in


## Its health has its own section (every target's together).
func lab_sections() -> Array:
	return [["Target Health", [get_node_or_null("HealthComponent")], "Enemies", false]]
