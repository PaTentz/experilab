class_name Grenade
extends Node3D
## Your impact explosive. Flies on a slight arc, sweeps its path every physics tick
## (never tunnels), and goes off on the first thing it touches: world, enemy, boss.
## Touches nothing for `fuse` seconds -> goes off anyway (no duds). Shoot it in the
## air and it goes off early and bigger; punch or slash it and it flies where you look.
## The blast itself (damage, push, effects) is Explosive.blast().

signal exploded(at: Vector3, hits: int)

var velocity := Vector3.ZERO
var gravity := 12.0
var fuse := 2.0
var radius := 0.18          ## body size for touching things
var owner_thrower: Explosive
var moves := -1             ## what you were doing when you threw it (PlayerState flags): its blast's hits carry it
var power := 1.0            ## blast size/damage multiplier (shot early or batted = more)
var batted := false
var age := 0.0
var ghost := false          ## a friend's, flying on your screen (online): only looks - touches nothing, hurts nothing, vanishes when theirs goes off

static var _mesh: SphereMesh
static var _mat: StandardMaterial3D
static var _mat_hot: StandardMaterial3D

var _ball: MeshInstance3D
var _light: OmniLight3D
var _done := false


func _ready() -> void:
	add_to_group("ghost_grenades" if ghost else "grenades")   # (a ghost can't be shot or batted here: theirs is the real one)
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.5
		_mesh.height = 1.0
		_mesh.radial_segments = 12
		_mesh.rings = 6
		_mat = Projectile._glow(Color(1.0, 0.55, 0.12))
		_mat_hot = Projectile._glow(Color(1.0, 0.95, 0.6))
	_ball = MeshInstance3D.new()
	_ball.mesh = _mesh
	_ball.material_override = _mat
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.scale = Vector3.ONE * radius * 2.0
	add_child(_ball)
	_light = OmniLight3D.new()
	_light.light_color = _mat.albedo_color
	_light.omni_range = 2.5
	_light.light_energy = 1.2
	add_child(_light)


func _physics_process(delta: float) -> void:
	if _done:
		return
	age += delta
	# Blinks faster as the no-dud fuse runs out.
	var left := fuse - age
	_ball.material_override = _mat_hot if left < 0.6 and fmod(left, 0.12) < 0.06 else _mat
	if age >= fuse:
		explode(global_position)
		return
	_warn(left)
	velocity.y -= gravity * delta
	var from := global_position
	var to := from + velocity * delta
	if ghost:   # (flies on its arc until it touches the world; their blast clears it)
		var gq := PhysicsRayQueryParameters3D.create(from, to)
		gq.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_ray(gq).is_empty():
			queue_free()
			_done = true
			return
		global_position = to
		return

	# Bodies first (a boss's capsule may not be on the physics layer).
	for t: Node in Combat.hittables(get_tree()):
		if not Combat.is_alive(t):
			continue
		var cap := Combat.hit_capsule(t)
		var pts := Geometry3D.get_closest_points_between_segments(from, to, cap[0], cap[1])
		if pts[0].distance_to(pts[1]) < radius + float(cap[2]):
			explode(pts[0])
			return

	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	if owner_thrower != null and owner_thrower.player != null:
		q.exclude = [owner_thrower.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		explode(hit["position"] + (hit["normal"] as Vector3) * 0.1)
		return
	global_position = to


# Enemies' reflexes see it coming (ThreatReader): LOB while it flies (around where it is now),
# BLAST in its last moments (as far as the blast reaches).
var _warn_t := 0.0


func _warn(left: float) -> void:
	if ghost:
		return
	_warn_t -= get_physics_process_delta_time()
	if _warn_t > 0.0:
		return
	_warn_t = 0.1
	var reader := ThreatReader.find(get_tree())
	if reader == null:
		return
	var reach := 5.0 * sqrt(power)
	if owner_thrower != null and is_instance_valid(owner_thrower):
		reach = owner_thrower.blast_radius * sqrt(power)
	reader.announce(ThreatReader.LOB, global_position, 3.0, 0.25)
	if left < 0.6:
		reader.announce(ThreatReader.BLAST, global_position, reach, 0.25)


## Knocked away by a punch or slash: flies along `dir`, faster, a bit stronger, fresh fuse.
func bat(dir: Vector3, speed: float, power_mult: float) -> void:
	velocity = dir.normalized() * speed
	batted = true
	power = maxf(power, power_mult)
	age = 0.0
	_ball.scale = Vector3.ONE * radius * 2.6
	_light.light_energy = 3.0


## Hit by a bullet: goes off right here, bigger.
func shot(power_mult: float) -> void:
	power = maxf(power, power_mult)
	explode(global_position)


func explode(at: Vector3) -> void:
	if _done:
		return
	_done = true
	var hits := 0
	if owner_thrower != null and is_instance_valid(owner_thrower):
		hits = owner_thrower.blast(at, power, batted, moves)
	exploded.emit(at, hits)
	queue_free()


## (online) A friend's grenade went off at `at`: its copy flying here goes.
static func clear_ghost_near(at: Vector3, tree: SceneTree = null) -> void:
	var t := tree if tree != null else Engine.get_main_loop() as SceneTree
	var best: Node3D = null
	for g: Node in t.get_nodes_in_group("ghost_grenades"):
		var n := g as Node3D
		if best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = n
	if best != null and best.global_position.distance_to(at) < 12.0:
		best.queue_free()


## Is a line (a bullet's path) close enough to hit it?
func on_line(a: Vector3, b: Vector3, slack: float) -> bool:
	var p := Geometry3D.get_closest_point_to_segment(global_position, a, b)
	return p.distance_to(global_position) <= radius + slack
