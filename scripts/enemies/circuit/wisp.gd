class_name Wisp
extends Critter
## Floater: hovers and circles high up, lobs slow shots with a glow before each one.
## Every few shots is a big GOLD one: parry it (F) and it flies back and hurts it.
## Get close and it darts away - a grapple onto it rides you in for a hook punch.

@export_group("Floater")
@export var orbit_radius := 5.0   ## how far the floater circles from its spot, in metres
@export var orbit_speed := 0.5          ## how fast it circles
@export var fly_speed := 9.0   ## how fast it flies, in m/s
@export var shot_interval := 2.2   ## seconds between its shots
@export var windup := 0.5   ## seconds it glows before each shot
@export var shot_speed := 14.0   ## how fast its shots fly, in m/s
@export var shot_damage := 10.0   ## damage of each shot
@export var gold_every := 3             ## every this-many shots is a gold one, made to be parried
@export var flee_distance := 7.0        ## if you get this close (metres), it darts away

var _orbit := 0.0
var _t := 0.0
var _shots := 0
var _bob := 0.0


func _init() -> void:
	kind = "wisp"
	color = Color(0.35, 0.95, 1.0)
	body_radius = 0.55
	body_height = 1.3
	head_height = 0.9
	max_health = 40.0
	flying = true
	aggro_range = 45.0
	forget_range = 70.0


func _ready() -> void:
	super._ready()
	_orbit = randf() * TAU
	_t = shot_interval * randf_range(0.5, 1.0)
	_bob = randf() * TAU


func _think(delta: float) -> void:
	_orbit += orbit_speed * delta
	_bob += delta * 2.0
	var want := home + Vector3(cos(_orbit) * orbit_radius, sin(_bob) * 0.6, sin(_orbit) * orbit_radius)
	if aggro:
		var away := global_position - player.global_position
		if away.length() < flee_distance:
			away.y = maxf(away.y, 0.0)
			want = global_position + away.normalized() * 6.0 + Vector3.UP * 1.5
		face(player.global_position, delta, 6.0)
		_t -= delta
		tell(clampf(1.0 - _t / windup, 0.0, 1.0))
		if _t <= 0.0:
			_t = shot_interval
			if sees:
				_shoot()
	else:
		tell(0.0)
		face(want, delta, 3.0)
	var to := want - global_position
	if to.length() > 40.0:   # chased far off: drift back home
		to = home - global_position
	velocity = velocity.lerp(to.limit_length(fly_speed), 1.0 - exp(-3.0 * delta))


func _shoot() -> void:
	_shots += 1
	var p := Projectile.new()
	p.gold = gold_every > 0 and _shots % gold_every == 0
	var speed := shot_speed * (0.75 if p.gold else 1.0)
	var from := global_position + Vector3.UP * body_height * 0.5 + forward() * (body_radius + 0.4)
	p.velocity = (player_chest() - from).normalized() * speed
	p.damage = shot_damage
	p.radius = 0.45 if p.gold else 0.28
	p.source = self
	p.label = "floater"
	get_tree().current_scene.add_child(p)
	p.global_position = from
