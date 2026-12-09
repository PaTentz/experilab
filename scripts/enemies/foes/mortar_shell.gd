class_name MortarShell
extends Node3D
## A mortar's shell: a slow, high arc to a spot it chose when it fired. A red circle on
## the ground shows where it lands and fills up as it falls, so you always know where
## not to be. It bursts on the first thing it touches (a roof over you is cover) and
## hurts anyone in the circle who the blast can reach (not through walls), harder in
## the middle, with a shove away from the centre.

var velocity := Vector3.ZERO
var gravity := 20.0
var damage := 25.0
var blast_radius := 3.5
var knock := 9.0              ## shove speed from the middle of the blast, in m/s
var flight_time := 1.8        ## for the circle's fill
var source: Node3D
## Online, a friend's PC: a copy of the host's shell (it falls the same way and bursts, but
## hurts nobody: the host's shell does that).
var cosmetic := false
var net_id := 0

var _t := 0.0
var _marker: Node3D
var _fill: MeshInstance3D

static var _shell_mesh: SphereMesh
static var _shell_mat: StandardMaterial3D
static var _ring_mat: StandardMaterial3D
static var _fill_mat: StandardMaterial3D

const COLOR := Color(1.0, 0.45, 0.15)


func _ready() -> void:
	add_to_group("mortar_shells")
	add_to_group("hazards")   # cleared when a fight ends
	if _shell_mesh == null:
		_shell_mesh = SphereMesh.new()
		_shell_mesh.radius = 0.32
		_shell_mesh.height = 0.64
		_shell_mat = StandardMaterial3D.new()
		_shell_mat.albedo_color = Color(0.2, 0.16, 0.12)
		_shell_mat.emission_enabled = true
		_shell_mat.emission = COLOR
		_shell_mat.emission_energy_multiplier = 1.2
		_ring_mat = _flat(Color(1.0, 0.3, 0.15, 0.55))
		_fill_mat = _flat(Color(1.0, 0.35, 0.15, 0.3))
	var ball := MeshInstance3D.new()
	ball.mesh = _shell_mesh
	ball.material_override = _shell_mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var glow := OmniLight3D.new()
	glow.light_color = COLOR
	glow.omni_range = 3.0
	glow.light_energy = 1.2
	add_child(glow)


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


## Where the landing circle sits (the shell's own spot if it has none).
func landing() -> Vector3:
	return _marker.global_position - Vector3.UP * 0.04 if _marker != null else global_position


## The landing circle at `at` (the floor where the shell will come down).
func mark(at: Vector3) -> void:
	_marker = Node3D.new()
	_marker.top_level = true   # stays on the floor while the shell flies; goes with it
	add_child(_marker)
	_marker.global_position = at + Vector3.UP * 0.04
	var ring := MeshInstance3D.new()
	ring.mesh = Shapes.torus(blast_radius - 0.18, blast_radius)
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.add_child(ring)
	_fill = MeshInstance3D.new()
	_fill.mesh = Shapes.cylinder(blast_radius, blast_radius, 0.02, 32)
	_fill.material_override = _fill_mat
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fill.scale = Vector3(0.05, 1.0, 0.05)
	_marker.add_child(_fill)


func _physics_process(delta: float) -> void:
	_t += delta
	if _fill != null:
		var k := clampf(_t / maxf(flight_time, 0.01), 0.05, 1.0)
		_fill.scale = Vector3(k, 1.0, k)
	if _t > flight_time * 3.0:   # flew off the world
		_burst(global_position, false)
		return
	var from := global_position
	velocity.y -= gravity * delta
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1 | 4   # the world and the player
	if source != null and is_instance_valid(source) and source is CollisionObject3D:
		q.exclude = [(source as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_burst(hit["position"], true)
		return
	global_position = to


func _burst(at: Vector3, real: bool) -> void:
	if real:
		Fx.shockwave(at + Vector3.UP * 0.1, blast_radius, COLOR)
		Fx.impact(at, COLOR.lightened(0.3), 3.0)
		Fx.shake(0.25)
		Sfx.play("boss_land", at, 0.7)
		Combat.zone_sphere(at, blast_radius, 0.15)
		_hurt(at)
	queue_free()


## Damage the player if the blast reaches them: full in the inner half, down to half at
## the edge; walls between block it.
func _hurt(at: Vector3) -> void:
	if cosmetic:
		return
	for p: Node3D in Players.targets():   # (online, host: friends' stand-ins too)
		_hurt_one(at, p)


func _hurt_one(at: Vector3, player: Node3D) -> void:
	var chest := player.global_position + Vector3.UP * 1.0
	var d := at.distance_to(chest)
	if d > blast_radius + 0.5:
		return
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, chest)
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return   # something solid in between
	var k := clampf((d - blast_radius * 0.5) / (blast_radius * 0.5), 0.0, 1.0)
	var away := chest - at
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.ZERO
	if player is FriendTarget:   # (their game takes it; the shove only if it lands)
		(player as FriendTarget).take_hit_and_launch(damage * lerpf(1.0, 0.5, k), away if away != Vector3.ZERO else Vector3.DOWN, "mortar",
			away * knock * (1.0 - 0.5 * k) + Vector3.UP * 5.0)
		return
	var p := player as Player
	var hp := p.health
	p.take_hit(damage * lerpf(1.0, 0.5, k), away if away != Vector3.ZERO else Vector3.DOWN, "mortar")
	if p.health < hp:   # it landed (not dodged): shove
		p.launch(p.velocity * 0.3 + away * knock * (1.0 - 0.5 * k) + Vector3.UP * 5.0)
