class_name Throwables
extends Node
## Your throwables belt (G / Circle). For now one type: the impact explosive.
## Charges come back on their own; no pickups. The blast hurts everything near it,
## pushes you away (throw it at your feet or a wall beside you to blast-jump),
## and wipes enemy shots it catches.

signal thrown
signal blasted(at: Vector3, hits: int)

const TYPES := ["impact"]

@export_group("Throw")
@export var enabled := true               ## you can throw explosives (G / Circle)
@export_range(1, 6) var charges_max := 2  ## how many you can throw in a row before waiting
@export var refill_time := 8.0            ## seconds for one charge to come back
@export var throw_cooldown := 0.35        ## seconds between two throws
@export var throw_speed := 30.0           ## how fast it leaves your hand, in m/s (higher = flatter, reaches further)
@export var throw_lift := 2.0             ## a small upward toss added to every throw, in m/s (more = higher arc)
@export var inherit_speed := 1.0          ## how much of your own movement it keeps (1 = all: throwing while running or flying feels right)
@export var gravity := 12.0               ## how fast it drops (lower = flatter, more like a rocket)
@export var fuse := 2.0                   ## if it touches nothing for this many seconds, it goes off anyway

@export_group("Blast")
@export var damage := 90.0                ## damage at the centre of the blast (falls off toward the edge)
@export var edge_damage := 0.35           ## how much of the damage is left at the edge of the blast (0.35 = 35%)
@export var blast_radius := 5.0           ## how far the blast reaches, in metres
@export var self_push := 17.0             ## how hard your own blast throws you, in m/s (blast-jump strength; 0 = no push)
@export var push_radius := 4.5            ## how close you must be to get pushed, in metres
@export var push_up_bias := 0.45          ## how much the push points upward (0 = straight away from the blast, 1 = always up)
@export var self_damage := 0.0            ## damage your own blast does to you at the centre (0 = blast-jumps are free)
@export var clears_shots := true          ## the blast destroys enemy shots inside it

@export_group("Combos")
@export var shot_power := 1.35            ## shoot it in the air: it goes off early, this much bigger and stronger
@export var shot_slack := 0.35            ## how near a bullet must pass to hit it, in metres (bigger = easier to shoot)
@export var bat_enabled := true           ## punch or slash it to send it where you're looking
@export var bat_speed := 45.0             ## how fast it flies after a punch or slash, in m/s
@export var bat_power := 1.2              ## a punched or slashed one hits this much harder
@export var bat_reach := 3.2              ## how far away you can punch or slash it, in metres

var player: Player
var charges := 0.0
var selected := 0
var _cd := 0.0
var _batted_this: Dictionary = {}   ## grenade -> true: one bat per punch/slash


func _ready() -> void:
	player = get_parent() as Player
	charges = float(charges_max)
	set_physics_process(player != null)
	if player != null and player.gun != null:
		player.gun.shot.connect(_on_shot)


func count() -> int:
	return TYPES.size() if enabled else 0


func names() -> Array:
	return TYPES.duplicate() if enabled else []


func cycle(dir: int) -> void:
	selected = posmod(selected + dir, TYPES.size())


func refill() -> void:
	charges = float(charges_max)
	_cd = 0.0


func can_throw() -> bool:
	return enabled and charges >= 1.0 and _cd <= 0.0 and player.health > 0.0 and not player.is_healing() \
		and not Pad.blocked()   # (paused, or the mouse is out for a menu)


func _physics_process(delta: float) -> void:
	_cd -= delta
	charges = minf(charges + delta / maxf(refill_time, 0.05), float(charges_max))
	if InputMap.has_action("throw") and Input.is_action_just_pressed("throw") and can_throw():
		throw()
	_try_bat()


## Throw one now (also from tests / console). Returns it (null if blocked point blank and it went off).
func throw() -> Grenade:
	charges -= 1.0
	_cd = throw_cooldown
	var cam := player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var start := eye + fwd * 0.5 - cam.global_basis.y * 0.15 + cam.global_basis.x * 0.12
	thrown.emit()
	player.camera.add_trauma(0.05)
	Telemetry.log_event("throw", {"type": TYPES[selected]})
	# Something right in your face (a wall you're hugging): it goes off there.
	var q := PhysicsRayQueryParameters3D.create(eye, start)
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	var g := Grenade.new()
	g.owner_thrower = self
	g.gravity = gravity
	g.fuse = fuse
	g.velocity = fwd * throw_speed + Vector3.UP * throw_lift + player.velocity * inherit_speed
	player.get_parent().add_child(g)
	g.global_position = start
	if not hit.is_empty():
		g.explode(hit["position"] + (hit["normal"] as Vector3) * 0.1)
		return null
	return g


## The explosion: damage with falloff, your push, effects. Returns how many things it hurt.
func blast(at: Vector3, power: float, batted: bool) -> int:
	var r := blast_radius * sqrt(power)
	var hits := 0
	for t: Node in Combat.hittables(get_tree()):
		if not Combat.can_hurt(t):
			continue
		var d := maxf(Combat.surface_distance(t, at), 0.0)
		if d > r:
			continue
		var dmg := damage * power * lerpf(1.0, edge_damage, d / r)
		var result: HitResult = t.call("take_hit", dmg, Combat.closest_point(t, at))
		hits += 1
		if result.damage > 0.0:
			player.hit_confirmed.emit(result)
	if clears_shots:
		for p: Node in get_tree().get_nodes_in_group("projectiles"):
			var proj := p as Projectile
			if proj != null and not proj.is_parried and proj.global_position.distance_to(at) <= r:
				Fx.impact(proj.global_position, Color(1.0, 0.6, 0.3), 1.0)
				proj.queue_free()
	_push_player(at, power)
	# Effects
	var hot := Color(1.0, 0.95, 0.6) if batted or power > 1.01 else Color(1.0, 0.6, 0.15)
	Fx.explosion(at, r, hot)
	Fx.confetti(at, [Color(1.0, 0.55, 0.1), Color(1.0, 0.85, 0.3), Color(0.25, 0.22, 0.2)])
	Fx.shockwave(at, r, Color(1.0, 0.65, 0.25))
	var near := clampf(1.0 - player.camera.global_position.distance_to(at) / 30.0, 0.0, 1.0)
	Fx.shake(0.25 + 0.4 * near * power)
	if hits > 0:
		Fx.hitstop(0.04)
	Telemetry.log_event("blast", {"hits": hits, "power": snappedf(power, 0.01), "batted": batted})
	blasted.emit(at, hits)
	return hits


## Thrown away from the blast: the blast-jump. Downward speed into it is cancelled first.
func _push_player(at: Vector3, power: float) -> void:
	var center := player.global_position + Vector3.UP * 0.9
	var d := center.distance_to(at)
	var pr := push_radius * sqrt(power)
	if d > pr:
		return
	var away := (center - at).normalized() if d > 0.05 else Vector3.UP
	var dir := away.lerp(Vector3.UP, push_up_bias).normalized()
	if dir.y < 0.2 and _grounded():   # a blast above you on the ground pushes you along it, never into it
		dir.y = 0.2
		dir = dir.normalized()
	var strength := self_push * sqrt(power) * lerpf(1.0, 0.4, d / pr)
	var v := player.velocity
	if v.dot(dir) < 0.0:   # falling into it: that part of the speed goes, so the jump always lifts
		v -= dir * v.dot(dir)
	if strength > 0.0:
		player.launch(v + dir * strength)
	if self_damage > 0.0:
		player.take_hit(self_damage * lerpf(1.0, edge_damage, d / pr), -away, "your explosive")


## Standing on something (a ray, not is_on_floor(): that one lags a tick after a teleport or a landing).
func _grounded() -> bool:
	if player.is_on_floor():
		return true
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.1, player.global_position + Vector3.DOWN * 0.25)
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	return not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A bullet passing through a flying one sets it off (bigger).
func _on_shot(origin: Vector3, end_point: Vector3, _hit_target: bool, _hit_world: bool) -> void:
	for g: Node in get_tree().get_nodes_in_group("grenades"):
		var gr := g as Grenade
		if gr != null and gr.owner_thrower == self and gr.on_line(origin, end_point, shot_slack):
			gr.shot(shot_power)


## A punch or slash in progress knocks nearby ones where you're looking.
func _try_bat() -> void:
	var punching := player.melee != null and player.melee.since_punch < player.melee.active_time
	var slashing := player.sword != null and player.sword.swinging()
	if not (punching or slashing):
		_batted_this.clear()
		return
	if not bat_enabled:
		return
	var cam := player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	for g: Node in get_tree().get_nodes_in_group("grenades"):
		var gr := g as Grenade
		if gr == null or _batted_this.has(gr):
			continue
		var to := gr.global_position - eye
		if to.length() <= bat_reach and (to.length() < 0.8 or to.normalized().dot(fwd) >= 0.3):
			_batted_this[gr] = true
			gr.bat(_aim_dir(gr.global_position, fwd), bat_speed, bat_power)
			Fx.hitstop(0.05)
			player.camera.add_trauma(0.15)
			Telemetry.log_event("bat", {"by": "slash" if slashing else "punch"})


## Toward the enemy nearest the crosshair (if it's close to it), else straight ahead.
func _aim_dir(from: Vector3, fwd: Vector3) -> Vector3:
	var best_dot := 0.96
	var best := Vector3.ZERO
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var c := Combat.center(t)
		var d := (c - player.camera.global_position).normalized().dot(fwd)
		if d > best_dot:
			best_dot = d
			best = c
	return (best - from).normalized() if best != Vector3.ZERO else fwd
