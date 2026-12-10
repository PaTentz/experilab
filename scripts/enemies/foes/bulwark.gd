class_name Bulwark
extends Critter
## Shield brute: big, slow, turns slowly, a slab of shield in front. Hits on the shield
## barely scratch it (grey marker). Get behind it (dash, wallrun, grapple), SLAM down on
## it (full damage and it staggers), or PARRY a shot into it (the shield breaks for a
## while). Up close it winds up a ground stomp: jump and the shockwave passes under you.

@export_group("Shield brute")
@export var walk_speed := 3.0   ## how fast the shield brute walks, in m/s
@export var turn_speed := 1.6           ## how fast it turns to face you (slow on purpose, so dashing past puts you behind it)
@export var shield_cover := 0.35        ## how wide its shield protects: lower = wider
@export var shield_damage_mult := 0.1   ## how much damage gets through the shield (0.1 = 10%)
@export var shield_break_time := 6.0    ## a parried shot knocks its shield away for this many seconds
@export var slam_mult := 1.5            ## how much harder your slams hit it (1.5 = 50% more)
@export var stagger_time := 1.5         ## after you slam it, it can't turn or stomp for this many seconds
@export var stomp_range := 5.0   ## it stomps when you're within this many metres
@export var stomp_windup := 0.9   ## seconds it lifts its foot before stomping
@export var stomp_radius := 5.5   ## the stomp hits within this many metres
@export var stomp_damage := 25.0   ## damage of the stomp
@export var stomp_cooldown := 2.5   ## seconds between stomps

enum S { IDLE, WALK, WINDUP, STAGGER }
var state := S.IDLE
var _t := 0.0
var _cool := 0.0
var _shield_down := 0.0
var _shield: MeshInstance3D


func _init() -> void:
	kind = "bulwark"
	coins = 4
	color = Color(1.0, 0.62, 0.2)
	body_radius = 0.85
	body_height = 2.5
	head_height = 1.95
	max_health = 100.0
	aggro_range = 30.0
	forget_range = 45.0


func _ready() -> void:
	super._ready()
	_shield = MeshInstance3D.new()
	_shield.mesh = Shapes.box(Vector3(2.0, 2.1, 0.25))
	_shield.material_override = Shapes.lit(Color(0.55, 0.6, 0.7), 0.6, 0.35)
	_shield.position = Vector3(0, 1.15, -(body_radius + 0.25))
	visual.add_child(_shield)


func shield_up() -> bool:
	return _shield_down <= 0.0 and state != S.STAGGER


func _think(delta: float) -> void:
	_t -= delta
	_cool -= delta
	_shield_down = maxf(_shield_down - delta, 0.0)
	_shield.visible = shield_up()
	match state:
		S.IDLE:
			tell(0.0)
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if aggro:
				state = S.WALK
		S.WALK:
			if not aggro:
				state = S.IDLE
				return
			var goal := nav.next(self, player.global_position, delta)   # round walls; straight at you once it can
			face(goal, delta, turn_speed)
			var to := player.global_position - global_position
			var flat := Vector2(to.x, to.z).length()
			if flat > 2.5:
				walk_toward(global_position + forward() * 3.0, walk_speed, delta, 12.0)   # walks where it faces
			else:
				velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if flat < stomp_range and absf(to.y) < 2.0 and _cool <= 0.0 and is_on_floor():
				state = S.WINDUP
				_t = stomp_windup
		S.WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			var k := 1.0 - _t / stomp_windup
			tell(k)
			visual.scale = Vector3(1.0 + k * 0.15, 1.0 - k * 0.2, 1.0 + k * 0.15)
			if _t <= 0.0:
				_stomp()
				visual.scale = Vector3.ONE
				state = S.WALK
				_cool = stomp_cooldown
		S.STAGGER:
			tell(0.0)
			visual.rotation.z = sin(_t * 30.0) * 0.08
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			if _t <= 0.0:
				visual.rotation.z = 0.0
				state = S.WALK if aggro else S.IDLE


func _stomp() -> void:
	Fx.shockwave(global_position + Vector3.UP * 0.05, stomp_radius, Color(1.0, 0.6, 0.25))
	Fx.shake(0.3)
	var p := player
	var d := p.global_position - global_position
	if Vector2(d.x, d.z).length() < stomp_radius and absf(d.y) < 0.6 and p.call("is_on_floor"):
		p.call("take_hit", stomp_damage, Vector3(d.x, 0, d.z).normalized(), "shield brute")


func take_hit(amount: float, at: Vector3) -> HitResult:
	if puppet:   # (online, a friend's copy: the host works out the shield)
		return super.take_hit(amount, at)
	if health.is_dead:
		return HitResult.new()
	aggro = true
	var slam: bool = player != null and player.slam.last_slam_frame == Engine.get_physics_frames()
	if slam:
		var r := super.take_hit(amount * slam_mult, at)
		state = S.STAGGER
		_t = stagger_time
		return r
	if shield_up() and _from_front():
		var r := HitResult.new()
		r.armored = true
		r.damage = amount * shield_damage_mult
		r.killed = health.take_damage(r.damage, at, false)
		return r
	return super.take_hit(amount, at)


## A parried shot knocks the shield off.
func take_parry_hit(amount: float, at: Vector3, _kind := 1) -> HitResult:
	_shield_down = shield_break_time
	Fx.shake(0.3)
	return super.take_hit(amount * 2.0, at)


func _from_front() -> bool:
	if player == null:
		return true
	var to := player.global_position - global_position
	to.y = 0.0
	if player.global_position.y > global_position.y + body_height + 0.5:
		return false   # from above: over the shield
	return to.normalized().dot(forward()) > shield_cover


func _on_death() -> void:
	state = S.IDLE
	_shield_down = 0.0
	visual.scale = Vector3.ONE
	visual.rotation.z = 0.0
	tell(0.0)


func net_extra() -> PackedFloat32Array:
	return PackedFloat32Array([1.0 if _shield.visible else 0.0])


func net_show(extra: PackedFloat32Array) -> void:
	if extra.size() >= 1:
		_shield.visible = extra[0] > 0.5


## Staggered (a hook punch): its stomp wind-up is off.
func _on_stagger() -> void:
	if state == S.WINDUP:
		state = S.WALK
		_t = 0.0
		visual.scale = Vector3.ONE
