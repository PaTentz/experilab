class_name KitShot
extends Projectile
## One projectile fired by a fight-kit enemy (docs/projectiles.md), flying by its ShotDef:
## speeding up or slowing, falling, homing, curving, weaving, stopping to aim again, bouncing;
## ending in a blast, a split into a new volley, or something left on the floor. It is a
## Projectile, so a punch or a perfect guard sends it back (unless its def says it can't be),
## the HUD warns of it, and a fight's end clears it. Walls stop it (and what's behind them is
## safe); bodies don't.

## At most this many in the air at once (more are simply not fired): keeps a bullet storm cheap.
static var max_alive := 500
## Every shot's speed times this (the Lab's enemy_shot_speed).
static var speed_scale := 1.0
## At most this many have their own light at once (the rest glow without lighting things).
const MAX_LIGHTS := 12

static var alive := 0
static var _lit := 0
static var _meshes := {}   ## shape -> Mesh
static var _mats := {}     ## colour -> material

var def: ShotDef
var shooter: Node3D          ## who fired it (its target, the death screen's name)
var target: Node3D           ## who it homes on / aims at again
var depth := 0               ## splits of splits: how deep (splits stop at 3)
var spawn_at := Vector3.ZERO  ## where it starts (set before it enters the tree)
var _age := 0.0
var _path := Vector3.ZERO    ## where it would be without its weave
var _bounced := 0
var _paused := false
var _resumed := false
var _ended := false
var _has_light := false
var _passed := {}   ## players who dashed through it (it doesn't hit them again)


func _enter_tree() -> void:
	alive += 1


func _ready() -> void:
	add_to_group("projectiles")
	add_to_group("kit_shots")
	_init_looks()
	radius = def.radius
	life = def.life
	damage = def.damage
	glow_light = false
	global_position = spawn_at
	_path = spawn_at
	if def.look != null:
		add_child(def.look.instantiate())
	_ball = MeshInstance3D.new()
	_ball.mesh = _mesh_for(def.shape)
	_ball.material_override = _mat_for(def.color)
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.visible = def.look == null
	add_child(_ball)
	_fit_look()
	if def.glow and _lit < MAX_LIGHTS:
		_lit += 1
		_has_light = true
		_light = OmniLight3D.new()
		_light.light_color = def.color
		_light.omni_range = maxf(2.5, def.radius * 6.0)
		_light.light_energy = 1.5
		add_child(_light)


func _exit_tree() -> void:
	alive -= 1
	if _has_light:
		_lit -= 1
		_has_light = false


func parryable() -> bool:
	return def.flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) == 0


func blockable() -> bool:
	return def.flags & HitInfo.UNBLOCKABLE == 0


## Sent back. One that was hanging still (a waiting shot) goes at its own speed.
func parry(direction: Vector3, speed_mult: float, damage_mult: float, by: Player = null) -> void:
	if velocity.length() < 0.5:
		velocity = direction.normalized() * maxf(def.speed, 8.0)
	_resumed = true
	super.parry(direction, speed_mult, damage_mult, by)


func _physics_process(delta: float) -> void:
	if _ended:
		return
	_age += delta
	life -= delta
	if life <= 0.0:
		_end(global_position, Vector3.ZERO, false)
		return
	if not is_parried:
		_steer(delta)
	else:
		velocity.y -= def.gravity * delta
	var from := global_position
	_path += velocity * delta
	var to := _path + _weave()
	# The level first (walls, floors, ceilings): nothing behind it this tick can be hit.
	var hit := _level_hit(from, to)
	var reach: Vector3 = to if hit.is_empty() else hit["position"]
	if is_parried:
		if _hit_enemy(from, reach):
			return
	else:
		Combat.zone_sphere(reach, radius)
		if _hit_player(from, reach):
			return
	if not hit.is_empty():
		if _bounced < def.bounces:
			_bounced += 1
			var n: Vector3 = hit["normal"]
			velocity = velocity.bounce(n)
			_path = (hit["position"] as Vector3) + n * (radius + 0.02)
			global_position = _path
			return
		var piece := hit["collider"] as ArenaPiece   # (breakable cover wears down under fire)
		if piece != null and piece.breakable:
			piece.receive_hit(HitInfo.make(damage, velocity.normalized(), _killer(), 0, def.tags))
		_end(hit["position"], hit["normal"], true)
		return
	global_position = to
	_fit_look()


## Its flight this tick: a pause (then aim again), homing, curving, speed, the fall.
func _steer(delta: float) -> void:
	if def.pause_after > 0.0 and not _resumed:
		if _age >= def.pause_after and not _paused:
			_paused = true
			_dir_kept = velocity.normalized() if velocity.length() > 0.01 else -global_basis.z
			velocity = Vector3.ZERO
		if _paused and _age >= def.pause_after + def.pause_for:
			_resumed = true
			var dir := _dir_kept
			if def.then_aim and _target_ok():
				dir = (_aim_point() - global_position).normalized()
			velocity = dir * (def.then_speed if def.then_speed > 0.0 else def.speed) * speed_scale
		if _paused and not _resumed:
			return
	var spd := velocity.length()
	if spd < 0.001:
		return
	var dir := velocity / spd
	if def.homing > 0.0 and _age <= def.homing_for and _target_ok():
		var want := (_aim_point() - global_position).normalized()
		var ang := dir.angle_to(want)
		var step := deg_to_rad(def.homing) * delta
		if ang > 0.0001:
			dir = dir.slerp(want, minf(step / ang, 1.0)).normalized()
	if def.curve != 0.0:
		dir = dir.rotated(Vector3.UP, deg_to_rad(def.curve) * delta)
	spd = clampf(spd + def.accel * speed_scale * delta, def.min_speed * speed_scale, def.max_speed * speed_scale)
	velocity = dir * spd
	velocity.y -= def.gravity * delta


var _dir_kept := Vector3.FORWARD


## Its weave, sideways to its flight (0 without one).
func _weave() -> Vector3:
	if def.wave <= 0.0 or velocity.length() < 0.01:
		return Vector3.ZERO
	var side := velocity.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	return side * sin(_age * TAU * def.wave_rate) * def.wave


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree()


func _aim_point() -> Vector3:
	return target.global_position + Vector3.UP * 0.9


## The level between a and b (not bodies, not its shooter): the ray's hit, or {}.
func _level_hit(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D):
			return hit
		skip.append(hit["rid"])
	return {}


func _hit_player(from: Vector3, to: Vector3) -> bool:
	for p: Node3D in Players.targets():
		if _passed.has(p):   # (dodged through it already: it flies on past you)
			continue
		var feet := p.global_position
		if _seg_dist(from, to, feet + Vector3.UP * 0.45, feet + Vector3.UP * 1.35) >= radius + PLAYER_RADIUS:
			continue
		var at := Geometry3D.get_closest_point_to_segment(feet + Vector3.UP * 0.9, from, to)
		var dir := velocity.normalized() if velocity.length() > 0.01 else (feet - from).normalized()
		var before: float = p.get("health")
		if p.has_method("receive_hit"):
			var h := HitInfo.make(def.damage * Fighter.damage_scale, dir, _killer(), def.flags, def.tags)
			h.at = at
			h.by = shooter if is_instance_valid(shooter) else null
			h.build = def.builds
			var ab: Variant = p.get("abilities")
			if ab != null and ab.evades(h):   # a dash through it: it goes on (a dodge roll through a bullet)
				_passed[p] = true
				continue
			p.call("receive_hit", h)
		else:
			p.call("take_hit", def.damage * Fighter.damage_scale, dir, _killer())
		if def.knockback > 0.0 and p is CharacterBody3D and float(p.get("health")) < before:
			(p as CharacterBody3D).velocity += dir * def.knockback
		_end(at, Vector3.ZERO, true)
		return true
	return false


## Sent back (parried): it hits the enemies, the one who fired it too.
func _hit_enemy(from: Vector3, to: Vector3) -> bool:
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.can_hurt(t):
			continue
		var cap := Combat.hit_capsule(t)
		if _seg_dist(from, to, cap[0], cap[1]) < radius + float(cap[2]):
			var hit_at := Geometry3D.get_closest_point_to_segment(Combat.center(t), from, to)
			Combat.builds = def.builds
			var result := Combat.strike(t, &"parry", damage, hit_at)
			Combat.builds = {}
			if is_instance_valid(parried_by) and result != null and result.damage > 0.0:
				parried_by.hit_confirmed.emit(result)
			_end(hit_at, Vector3.ZERO, true)
			return true
	return false


## "Killed by": the enemy's name and the projectile's.
func _killer() -> String:
	var who: String = shooter.get("title") if shooter != null and is_instance_valid(shooter) and shooter.get("title") != null else ""
	return ("%s %s" % [who.to_lower(), def.title()]).strip_edges()


## It ends here: its blast, its split, what it leaves, its sound; then it's gone. Sent back
## (parried), it's yours: its blast hurts enemies, not you, and it neither splits nor leaves
## anything behind.
func _end(at: Vector3, normal: Vector3, struck: bool) -> void:
	if _ended:
		return
	_ended = true
	var space := get_world_3d().direct_space_state
	if def.blast_radius > 0.0:
		_blast(space, at + normal * 0.1)
		Fx.explosion(at, def.blast_radius * 0.6, def.color)
	if not is_parried:
		if def.split != null and depth < 3 and (struck or def.split_in_air):
			var fwd := velocity.normalized() if velocity.length() > 0.01 else Vector3.FORWARD
			if normal != Vector3.ZERO:
				fwd = fwd.bounce(normal) if fwd.dot(normal) < 0.0 else fwd
			Volley.start(def.split, shooter if is_instance_valid(shooter) else null, null, target, null, at + normal * (radius + 0.05), fwd, get_parent(), depth + 1)
		if def.leave != "":
			_leave(space, at)
	if def.end_sound != null:
		Sfx.play_def(def.end_sound, at)
	Fx.impact(at, def.color.lightened(0.3), maxf(radius * 4.0, 0.8 if not is_parried else 1.6))
	queue_free()


## Its blast: less toward its edge, stopped by walls. It wears down breakable cover either way.
func _blast(space: PhysicsDirectSpaceState3D, at: Vector3) -> void:
	var tags := def.tags.duplicate()
	if not tags.has("explosive"):
		tags.append("explosive")
	var r := def.blast_radius
	var falloff := func(d: float) -> float: return lerpf(1.0, 0.4, clampf(d / r, 0.0, 1.0))
	if is_parried:
		for t: Node in Combat.enemies(get_tree()):
			if not Combat.can_hurt(t) or not Combat.reaches(at, t):
				continue
			var d := Combat.center(t).distance_to(at)
			if d > r + 1.0:
				continue
			Combat.builds = _half_builds()
			var result := Combat.strike(t, &"parry", def.blast_damage * falloff.call(d), Combat.closest_point(t, at))
			Combat.builds = {}
			if is_instance_valid(parried_by) and result != null and result.damage > 0.0:
				parried_by.hit_confirmed.emit(result)
	else:
		for p: Node3D in Players.targets():
			var c := p.global_position + Vector3.UP * 0.9
			var d := maxf(c.distance_to(at) - PLAYER_RADIUS, 0.0)
			if d > r or Combat.level_between(space, at, c, p) or not p.has_method("receive_hit"):
				continue
			var dir := (c - at).normalized() if c.distance_to(at) > 0.05 else Vector3.UP
			var h := HitInfo.make(def.blast_damage * Fighter.damage_scale * falloff.call(d), dir, _killer(), def.flags, tags)
			h.at = c
			h.by = shooter if is_instance_valid(shooter) else null
			h.build = _half_builds()
			p.call("receive_hit", h)
	for piece: Node in get_tree().get_nodes_in_group("arena_pieces"):
		var ap := piece as ArenaPiece
		if ap != null and ap.breakable and not ap.is_broken and ap.global_position.distance_to(at) <= r + 1.5 \
				and not Combat.level_between(space, at, ap.global_position, ap):
			var h := HitInfo.make(def.blast_damage * falloff.call(ap.global_position.distance_to(at)), Vector3.ZERO, _killer(), 0, tags)
			ap.receive_hit(h)


## What it leaves on the floor under where it ended (a fire patch), for leave_time.
func _leave(space: PhysicsDirectSpaceState3D, at: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var ps := load(def.leave) as PackedScene if ResourceLoader.exists(def.leave) else null
	var n := ps.instantiate() as Node3D if ps != null else null
	if n == null:
		return
	get_parent().add_child(n)
	n.global_position = hit["position"]
	n.add_to_group("projectiles_left")
	var t := Timer.new()   # (on it: cleared early, its timer goes with it)
	t.one_shot = true
	t.wait_time = def.leave_time
	t.autostart = true
	t.timeout.connect(n.queue_free)
	n.add_child(t)


## The look follows its flight: a bolt points along it.
func _fit_look() -> void:
	var r := radius * 2.0
	match def.shape:
		1:   # bolt
			_ball.scale = Vector3(r * 0.6, r * 0.6, r * 2.2)
		2:   # disc
			_ball.scale = Vector3(r, r * 0.25, r)
		_:
			_ball.scale = Vector3.ONE * r
	if def.shape == 1 and velocity.length() > 0.1:
		var d := velocity.normalized()
		var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		_ball.global_basis = Basis.looking_at(d, up) * Basis.from_scale(_ball.scale)


static func _mesh_for(shape: int) -> Mesh:
	if not _meshes.has(shape):
		var m: Mesh
		if shape == 1:
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
		elif shape == 2:
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 16
			m = c
		else:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 12
			s.rings = 6
			m = s
		_meshes[shape] = m
	return _meshes[shape]


static func _mat_for(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		_mats[key] = _glow(c)
	return _mats[key]


## Its conditions at half (what its blast gives what it reaches).
func _half_builds() -> Dictionary:
	var out := {}
	for c: Variant in def.builds:
		out[c] = float(def.builds[c]) * 0.5
	return out
