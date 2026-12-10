class_name Critter
extends CharacterBody3D
## Small enemy base: a greybox body (capsule + eyes), health, noticing the player,
## dying and coming back home after a while, and its online part (the Foes contract: friends
## see copies, their hits come here). Each kind adds its behaviour in _think() and has a
## FoeDef in Foes (resources/foes/): a new kind = a script extending this + a FoeDef + a line
## at the end of Foes.FILES.
## Kinds are built so a move is the clean answer: chargers -> dash / height,
## snipers -> sidestep at the lock / rail back, floaters -> parry / hook punch,
## shield brutes -> flank / slam / parried shot.

@export_group("Body")
@export var max_health := 27.0   ## the enemy's full health
@export var respawn_time := 8.0          ## seconds after dying before it comes back at its spot
@export var aggro_range := 35.0          ## it notices you within this many metres (if it can see you)
@export var forget_range := 55.0         ## it gives up chasing beyond this many metres
@export var coins := 1   ## coins you get for killing one (more: they pay better; 0: nothing)

@export_group("Stagger")
## A hook punch (hook it with the grapple, punch it on the rope or as you land) staggers it:
## whatever it was winding up is called off, it stops, reels with dizzy stars, then starts over.
@export var stagger_mult := 1.0   ## how long a stagger lasts on this kind, times the grapple's hook_stagger (0 = it can't be staggered)
@export var stagger_knock := 4.0  ## how hard the punch shoves it back as it's staggered (m/s)

@export_group("Encounters")
## The roaming encounters send this kind, and its set pieces stand at their spots (off: none
## of this kind appear on their own; ones a level places by hand still do).
@export var encounters_on := true

var kind := "critter"
var color := Color(1, 0.3, 0.3)
var body_radius := 0.6
var body_height := 1.8
var head_height := 1.35                  ## hits above this (from the feet) are headshots
var flying := false
var gravity := 24.0

var home := Vector3.ZERO
var player: Node3D                        ## who it goes after: a player, or online a friend's stand-in (FriendTarget)
var health: HealthComponent
var aggro := false
var sees := false                        ## line of sight to the player (checked a few times a second)
var visual: Node3D
var body_mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _shape: CollisionShape3D
var _squash: Tween
var _see_t := 0.0
var nav := NavPath.new()                 ## walking round walls (Lab > Game > pathfinding)
var respawns := true                     ## comes back at its spot after respawn_time (off: removed when it dies)
## Online, on a friend's PC: a copy of the host's enemy. It doesn't think or move by itself
## (Net places it from the host's snapshots); your hits on it go to the host.
var puppet := false
var net_id := 0                          ## (online) which enemy this is, the same on every PC
var tell_k := 0.0                        ## how much it glows right now (tell): snapshots carry it
var _my_kill := false                    ## (puppet) your hit took its last health
var _by_friend := false                  ## (online, host) a friend's hit took its last health: their coins, not yours
var stagger_left := 0.0                 ## seconds of stagger left (0 = not staggered)
var _stagger_len := 0.0
var _stars: DizzyStars


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("critters")
	add_to_group("foes")
	add_to_group(kind + "s")
	collision_layer = 1   # bullets, the grapple and the world all see it
	collision_mask = 1
	home = global_position
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_health = max_health
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	health.revived.connect(_on_revived)
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = body_height
	_shape.shape = cap
	_shape.position.y = body_height * 0.5
	add_child(_shape)
	_build_visual()


func _build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	body_mesh = MeshInstance3D.new()
	body_mesh.mesh = Shapes.capsule(body_radius, body_height)   # shared; the material is its own (hit flash)
	body_mesh.material_override = _mat
	body_mesh.position.y = body_height * 0.5
	visual.add_child(body_mesh)
	var white := Shapes.unshaded(Color.WHITE)
	var dark := Shapes.unshaded(Color(0.05, 0.05, 0.12))
	for side in [-1.0, 1.0]:
		var eye := _sphere(body_radius * 0.28, white)
		eye.position = Vector3(side * body_radius * 0.4, head_height + 0.1, -body_radius * 0.8)
		visual.add_child(eye)
		var pupil := _sphere(body_radius * 0.13, dark)
		pupil.position = eye.position + Vector3(0, 0, -body_radius * 0.25)
		visual.add_child(pupil)


func _sphere(r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.sphere(r)   # shared (every enemy's eyes use the same few)
	mi.material_override = mat
	return mi


func _physics_process(delta: float) -> void:
	if stagger_left > 0.0:
		_tick_stagger(delta)
	if health.is_dead or puppet:
		return
	_leap_cd -= delta
	player = Players.nearest_target(global_position)   # whoever is closest, every frame (online: friends too)
	if player == null:
		return
	_see_t -= delta
	if _see_t <= 0.0:
		_see_t = 0.2
		sees = _line_of_sight()
		var d := global_position.distance_to(player.global_position)
		if not aggro and sees and d < aggro_range:
			aggro = true
		elif aggro and d > forget_range:
			aggro = false
	if stagger_left > 0.0:   # staggered: no thinking, it slides to a stop
		var slow := 14.0 * delta
		velocity.x = move_toward(velocity.x, 0.0, slow)
		velocity.z = move_toward(velocity.z, 0.0, slow)
		if flying:
			velocity.y = move_toward(velocity.y, 0.0, slow)
	else:
		Fx.mirror += 1   # (online, host: its effects and sounds show on friends' screens too)
		_think(delta)
		Fx.mirror -= 1
	if not flying:
		if not is_on_floor():
			velocity.y -= gravity * delta
	move_and_slide()
	if global_position.y < -25.0:   # fell out of the world: back home
		_go_home()



# ---------------------------------------------------------------- stagger

## Staggered for `time` seconds (times stagger_mult), shoved away from `from`. Online, on a
## friend's copy it shows now and asks the host, whose enemy it really is.
func stagger(time: float, from: Vector3) -> void:
	time *= stagger_mult
	if time <= 0.0 or health.is_dead:
		return
	if puppet:
		Net.stagger_enemy(net_id, time, from)
		show_stagger(time)
		return
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		velocity = away.normalized() * stagger_knock + Vector3(0.0, velocity.y if flying else 0.0, 0.0)
	leaping = false
	_on_stagger()
	tell(0.0)
	show_stagger(time)
	Net.mirror_fx("foe_stagger", [str(net_id), time])   # (online, host: friends see it reel too)
	Telemetry.log_event("stagger", {"kind": kind, "time": snappedf(time, 0.01)})


## Is it staggered right now?
func staggered() -> bool:
	return stagger_left > 0.0


## The look of it: reeling, stars round its head (also on friends' copies).
func show_stagger(time: float) -> void:
	stagger_left = maxf(stagger_left, time)
	_stagger_len = stagger_left
	if _stars == null:
		_stars = DizzyStars.make(body_radius * 1.1, 0.16)
		visual.add_child(_stars)
	_stars.position = Vector3.UP * (body_height + 0.25)
	_stars.visible = true
	Sfx.play("dazed", global_position + Vector3.UP * body_height)


## What it was doing is called off (override: back to a calm state, wind-ups reset).
func _on_stagger() -> void:
	pass


func _tick_stagger(delta: float) -> void:
	stagger_left = maxf(stagger_left - delta, 0.0)
	var k := stagger_left / maxf(_stagger_len, 0.01)
	visual.rotation.z = sin(stagger_left * 16.0) * 0.22 * k   # (the reel fades as it comes round)
	if _stars != null:
		_stars.spin(delta)
	if stagger_left <= 0.0:
		_end_stagger()


func _end_stagger() -> void:
	stagger_left = 0.0
	visual.rotation.z = 0.0
	if _stars != null:
		_stars.visible = false


## Behaviour, every physics tick while alive (override).
func _think(_delta: float) -> void:
	pass


func eye_pos() -> Vector3:
	return global_position + Vector3.UP * (head_height + 0.1)


func player_chest() -> Vector3:
	return player.global_position + Vector3.UP * 1.1


func _line_of_sight() -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye_pos(), player_chest())
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == player


## Turn the whole body toward a point (yaw only).
func face(at: Vector3, delta: float, speed := 10.0) -> void:
	var d := at - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-speed * delta))


func forward() -> Vector3:
	return -global_basis.z


## Walk toward a point: steer around walls, hop low steps, accelerate smoothly.
## use_nav: follow the navmesh round whatever is in the way (chasing you, not wandering).
func walk_toward(at: Vector3, speed: float, delta: float, accel := 40.0, use_nav := false) -> void:
	if use_nav:
		at = nav.next(self, at, delta)
	var to := at - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.3 else Vector3.ZERO
	if dir != Vector3.ZERO:
		dir = _steer(dir)
	var want := dir * speed
	velocity.x = move_toward(velocity.x, want.x, accel * delta)
	velocity.z = move_toward(velocity.z, want.z, accel * delta)


# ---------------------------------------------------------------- jumping between floors
# For walkers that can (charger, hunter): the level's jump links (NavPath.leap). The kind
# keeps its own knobs (windup, arc, cooldown) and calls these from its chase.

var leaps := 0                       ## jumps made (tests)
var leaping := false                 ## crouching for a jump, or in the air
var _leap_air := false
var _leap_t := 0.0
var _leap_cd := 0.0
var _leap_to := Vector3.ZERO


## Call while chasing, right after nav.next(): standing at a jump link's take-off and
## rested, it starts crouching for the jump. True = it's jumping now (skip the chase).
func start_leap_if_ready(windup: float) -> bool:
	if not nav.leap or _leap_cd > 0.0 or not is_on_floor() or NavPath._flat(global_position, nav.leap_from) > 1.0:
		return false
	leaping = true
	_leap_air = false
	_leap_t = windup
	_leap_to = nav.leap_to
	Sfx.play("windup_low", global_position, 0.5)
	return true


## Runs a jump while `leaping`: crouch and glow for `windup`, a high arc `clear` m above
## the landing, a stumble on landing. True on the frame it lands.
func update_leap(delta: float, windup: float, clear: float, cooldown: float) -> bool:
	_leap_t -= delta
	if not _leap_air:
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
		face(_leap_to, delta, 14.0)
		tell(1.0 - _leap_t / maxf(windup, 0.01))
		visual.scale = Vector3(1.2, 0.7, 1.2)
		if _leap_t <= 0.0:
			velocity = leap_velocity(_leap_to, clear)
			_leap_air = true
			_leap_t = 0.15   # leaving the floor
			leaps += 1
			visual.scale = Vector3(0.85, 1.2, 0.85)
		return false
	tell(0.6)
	if _leap_t > 0.0 or not is_on_floor():
		return false
	visual.scale = Vector3(1.2, 0.8, 1.2)
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.2)
	leaping = false
	_leap_cd = cooldown
	Sfx.play("boss_land", global_position, 0.35)
	nav.reset()
	return true


## The launch velocity for a jump from where it stands to `to`: an arc whose top is
## `clear` metres above the higher of the two points (so it clears a roof edge), under
## this body's gravity.
func leap_velocity(to: Vector3, clear := 1.5) -> Vector3:
	var from := global_position
	var rise := maxf(to.y - from.y, 0.0) + clear   # start -> top of the arc
	var fall := rise - (to.y - from.y)               # top of the arc -> landing
	var vy := sqrt(2.0 * gravity * rise)
	var t := vy / gravity + sqrt(2.0 * fall / gravity)
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return flat / t + Vector3.UP * vy


func _steer(dir: Vector3) -> Vector3:
	if not _blocked(dir, 0.5):
		return dir
	if is_on_floor() and not _blocked(dir, 1.3):   # knee-high step: hop it
		velocity.y = 7.0
		return dir
	for a in [0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var d := dir.rotated(Vector3.UP, a)
		if not _blocked(d, 0.5):
			return d
	return dir


func _blocked(dir: Vector3, height: float) -> bool:
	var from := global_position + Vector3.UP * height
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (body_radius + 1.2))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and not (hit["collider"] is Critter)


func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * body_radius, base + Vector3.UP * (body_height - body_radius), body_radius]


## Weapons, slams and punches call this.
func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.crit = at.y - global_position.y > head_height and Combat.head_mult > 1.0   # (the weapon's head bonus: WeaponStats.head_mult)
	r.damage = amount * (Combat.head_mult if r.crit else 1.0)
	if puppet:   # online, a friend's PC: show it now, the host does the real damage
		r.killed = health.health - r.damage <= 0.0
		_my_kill = _my_kill or r.killed
		health.health -= r.damage
		_on_damaged(r.damage, at, r.crit)
		Net.hit_enemy(net_id, amount, at, Combat.head_mult)
		return r
	aggro = true
	_by_friend = Net.friend_hitting   # (online, host: this hit came from a friend)
	r.killed = health.take_damage(r.damage, at, r.crit)
	return r


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit)
	_mat.albedo_color = Color.WHITE
	create_tween().tween_property(_mat, "albedo_color", color, 0.12)
	if _squash != null:
		_squash.kill()
	visual.scale = Vector3(1.25, 0.8, 1.25)
	_squash = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_squash.tween_property(visual, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_died(crit: bool) -> void:
	_end_stagger()
	_shape.set_deferred("disabled", true)
	visual.visible = false
	velocity = Vector3.ZERO
	aggro = false
	Fx.kill_burst(global_position + Vector3.UP * body_height * 0.55, color)
	if puppet:   # (the host keeps the score and brings it back; the freeze only for your own kill)
		if _my_kill:
			Wallet.earn(coins, global_position + Vector3.UP * body_height)
			Fx.hitstop(0.09 if crit else 0.06)
			Fx.shake(0.5)
		_on_death()
		return
	Fx.hitstop(0.09 if crit else 0.06)
	Fx.shake(0.5)
	var mine := not _by_friend
	if mine:
		Wallet.earn(coins, global_position + Vector3.UP * body_height)
	Telemetry.log_event("kill", {"kind": kind, "crit": crit, "coins": coins if mine else 0})
	_on_death()
	if respawns:
		get_tree().create_timer(respawn_time, false).timeout.connect(_respawn)
	else:   # placed by an encounter director: gone for good (it sends new ones)
		get_tree().create_timer(0.5, false).timeout.connect(queue_free)


## Extra cleanup when it dies (override: beams, shields).
func _on_death() -> void:
	pass


func _respawn() -> void:
	if not is_inside_tree():
		return
	_go_home()
	health.revive()


func _go_home() -> void:
	global_position = home
	velocity = Vector3.ZERO
	aggro = false
	nav.reset()
	leaping = false


func _on_revived() -> void:
	_shape.set_deferred("disabled", false)
	visual.visible = true
	_mat.albedo_color = color
	visual.scale = Vector3.ONE * 0.01
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Glow toward white while winding up an attack (0..1).
func tell(t: float) -> void:
	tell_k = t
	_mat.albedo_color = color.lerp(Color(1, 1, 0.85), clampf(t, 0.0, 1.0) * 0.7)
	_mat.emission_enabled = t > 0.0
	_mat.emission = Color(1, 0.9, 0.6)
	_mat.emission_energy_multiplier = t * 2.0


# ---------------------------------------------------------------- online

## (Online, host) What its friends' copies need beyond where it is and how it glows:
## a few numbers (a sniper's beam, a mortar's barrel, a brute's shield). Override.
func net_extra() -> PackedFloat32Array:
	return PackedFloat32Array()


## (Online, a friend's copy) Show those numbers. Override.
func net_show(_extra: PackedFloat32Array) -> void:
	pass


## (Online, host) How it stands: dead (1) or not (0), health left 0..1, its glow 0..1.
func net_status() -> Vector3:
	return Vector3(1.0 if health.is_dead else 0.0, health.health / maxf(health.max_health, 0.01), tell_k)


## (Online, a friend's copy) The host says how it stands: alive or dead, how hurt, its glow.
func net_apply(dead: bool, health_left: float, glow: float) -> void:
	if dead and not health.is_dead:
		health.health = 0.0
		health.is_dead = true
		health.died.emit(false)
	elif not dead and health.is_dead:
		_my_kill = false
		health.revive()
	if not dead:
		health.health = health_left * health.max_health
		if absf(glow - tell_k) > 0.02:
			tell(glow)
