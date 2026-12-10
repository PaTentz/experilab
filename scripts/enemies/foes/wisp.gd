class_name Wisp
extends Critter
## Floater: hovers and circles high up, lobs slow shots with a glow before each one.
## Every few shots is a big GOLD one: parry it (F) and it flies back and hurts it.
## Get close and it darts away. Hook it and it holds still in the air while you're on the
## rope: a moving anchor to swing from (reel in for a hook punch). It shakes you off
## after a few seconds. It swerves away from a rail charge or a dash aimed at it (Lab: Reading you).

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
@export var hold_rope := true   ## hooking a floater makes it stop and hold still, so you can swing from it like a hook point (off: the rope pulls you straight in for a hook punch)
@export var hold_time := 4.0   ## seconds it holds you on the rope before shaking you off (0 = it never does)
@export var hold_sag := 1.5   ## how far it sinks under your weight while holding you, in metres
@export_group("Reading you")
@export var reads_attacks := true   ## it sees a rail charge or a dash aimed at it and swerves sideways (not while it holds your rope)
@export var read_time := 0.3   ## seconds it takes to react once it sees one (higher = slower, easier to catch)
@export_range(0.0, 1.0) var read_chance := 0.6   ## how often it reacts to an attack it sees (1 = every time, 0 = never)
@export var read_cooldown := 3.0   ## after a swerve, it can't react again for this many seconds: bait a swerve with a rail charge, then fire
@export var swerve_speed := 11.0   ## how fast the swerve throws it sideways, in m/s

var _orbit := 0.0
var _t := 0.0
var _shots := 0
var _bob := 0.0
var _held := 0.0                     ## seconds it has been holding the rope
var _hold_at := Vector3.ZERO
var sense: ThreatSense


func _init() -> void:
	kind = "wisp"
	coins = 1
	color = Color(0.35, 0.95, 1.0)
	body_radius = 0.55
	body_height = 1.3
	head_height = 0.9
	max_health = 18.0
	flying = true
	aggro_range = 45.0
	forget_range = 70.0


func _ready() -> void:
	super._ready()
	_orbit = randf() * TAU
	_t = shot_interval * randf_range(0.5, 1.0)
	_bob = randf() * TAU
	sense = ThreatSense.attach(self, ThreatReader.CHARGE | ThreatReader.DASH, _on_attack_seen)


func _think(delta: float) -> void:
	if _on_rope():
		_hold(delta)
		return
	_held = 0.0
	visual.position = Vector3.ZERO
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


## Does it hold the rope still (a swing point) rather than letting it reel you in?
func holds_rope() -> bool:
	return hold_rope and not health.is_dead


func _on_rope() -> bool:
	if not hold_rope or player == null:
		return false
	var g: Grapple = player.get("grapple")   # (a friend's stand-in has none here)
	return g != null and g.is_pulling() and g.hooked_enemy() == self


## Hooked: brake to a stop, sink a little under your weight, no shooting; after hold_time
## it shakes the rope off.
func _hold(delta: float) -> void:
	if _held == 0.0:
		_hold_at = global_position
		Sfx.play("hook_hit", global_position, 0.5)
	_held += delta
	var sink := _hold_at + Vector3.DOWN * hold_sag * minf(_held / 0.6, 1.0)
	velocity = velocity.lerp((sink - global_position) * 6.0, 1.0 - exp(-10.0 * delta))
	var shake := clampf((_held - (hold_time - 0.8)) / 0.8, 0.0, 1.0) if hold_time > 0.0 else 0.0
	visual.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.08 * shake
	tell(shake)
	if hold_time > 0.0 and _held >= hold_time:
		visual.position = Vector3.ZERO
		(player.get("grapple") as Grapple).release()
		_t = maxf(_t, 0.6)   # a beat before it shoots again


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


## It saw a rail charge or a dash coming (ThreatSense): swerve across its path, a little up.
func _on_attack_seen(_kind: int, travel: Vector3) -> void:
	if not aggro or _on_rope() or health.is_dead or staggered():
		return
	var side := Vector3(-travel.z, 0, travel.x) * (1.0 if randf() < 0.5 else -1.0)
	velocity = side * swerve_speed + Vector3.UP * 2.5
	Sfx.play("dash", global_position, 0.4, 1.3)
	sense.acted()


## Staggered (a hook punch): the shot it was glowing up for is off; a full wait before the next.
func _on_stagger() -> void:
	_t = shot_interval
