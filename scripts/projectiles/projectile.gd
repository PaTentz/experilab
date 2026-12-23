class_name Projectile
extends Node3D
## Something that flies: what every shot has in common (Shot: the real ones, with their own flight and hits). How big it is, its glow, whose side
## it's on, being sent back by a punch or a guard, and which ones are coming for you (hostile).
## By itself it's only a friend's copy of the host's shot, online (Net): a glowing ball that flies straight, bursts on walls and hurts nobody.

signal parried_shot

const PLAYER_RADIUS := 0.45
## At most this many shots have their own light at once, every kind together (enemies', yours,
## a friend's copies online); the rest still glow, without lighting things.
const MAX_LIGHTS := 12

static var _lit := 0   # (shots with a light right now)
static var _mesh: SphereMesh
static var _mat_enemy: StandardMaterial3D
static var _mat_parried: StandardMaterial3D

var velocity := Vector3.ZERO
var damage := 10.0
var radius := 0.3
var is_parried := false
var sent_well := false     ## it was sent back on time: a perfect guard, a punch parry (not a guard that was just up, not a slash that met it)
var slash_damage := -1.0   ## sent back by a perfect guard: what it does to an enemy (a normal slash of yours, your speed counted). Below 0: its own damage
var parried_by: Player      ## who sent it back (their hitmarker when it lands)
var life := 6.0
var source: Node3D
var glow_light := true      ## it lights things round it (while fewer than MAX_LIGHTS shots do)
## Online, a friend's PC: a copy of the host's shot. It flies the same way and bursts on walls,
## but hurts nobody (the host's shot does that); parrying it asks the host to parry the real one.
var cosmetic := false
var net_id := 0

var _ball: MeshInstance3D
var _light: OmniLight3D
var _has_light := false


func _ready() -> void:
	add_to_group("projectiles")
	_init_looks()
	_ball = MeshInstance3D.new()
	_ball.mesh = _mesh
	_ball.material_override = _mat_enemy
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.scale = Vector3.ONE * radius * 2.0
	add_child(_ball)
	if glow_light:
		_add_light((_ball.material_override as StandardMaterial3D).albedo_color, 3.0)


## Its own light, if the shared cap allows (MAX_LIGHTS).
func _add_light(color: Color, reach: float) -> void:
	_light = take_light(color, reach)
	_has_light = _light != null
	if _has_light:
		add_child(_light)


## A light for a shot, if fewer than MAX_LIGHTS have one (else null). Whoever takes one gives it back (give_back_light).
static func take_light(color: Color, reach: float) -> OmniLight3D:
	if _lit >= MAX_LIGHTS:
		return null
	_lit += 1
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = reach
	l.light_energy = 1.5
	return l


static func give_back_light() -> void:
	_lit -= 1


func _exit_tree() -> void:
	if _has_light:   # (its light goes back to the shared cap)
		give_back_light()
		_has_light = false


## The shared looks (made once).
static func _init_looks() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.5
		_mesh.height = 1.0
		_mesh.radial_segments = 12
		_mesh.rings = 6
		_mat_enemy = glowing(Color(1.0, 0.25, 0.55))
		_mat_parried = glowing(Color(0.3, 0.95, 1.0))


## A plain material that glows in that colour.
static func glowing(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.5
	return m


## The shots coming for you (not yours, not sent back), within `reach` of `at` (reach < 0: any
## distance): what a punch, a cut or the guard can meet, and what the HUD warns about. The one
## place that looks them up. (Without a reach, those that fly by the hundreds aren't in it: ShotField.closing.)
static func hostile(tree: SceneTree, at := Vector3.ZERO, reach := -1.0) -> Array[Projectile]:
	var out: Array[Projectile] = []
	if reach >= 0.0:
		ShotField.make_real(at, reach)
	for n: Node in tree.get_nodes_in_group("projectiles"):
		var p := n as Projectile
		if p != null and not p.is_queued_for_deletion() and not p.on_your_side() and (reach < 0.0 or p.nearest(at).distance_to(at) <= reach):
			out.append(p)
	return out


## The part of it nearest to `at` (a wide one, a flying cut, can be met anywhere along it: Shot).
func nearest(_at: Vector3) -> Vector3:
	return global_position


## On your side: sent back (parried), or yours to begin with (Shot.yours). Warnings, punches,
## guards and blasts leave these alone.
func on_your_side() -> bool:
	return is_parried


## Can a punch or a perfect guard send it back? (Some enemy shots can't be: Shot.)
func parryable() -> bool:
	return true


## Does the sword's guard stop it?
func blockable() -> bool:
	return true


## What it takes off you if it gets you, and what stopping it costs the guard.
func damage_to_you() -> float:
	return damage


## Stopped dead (a guard that can't send it back): a puff, gone.
func absorb() -> void:
	_explode(global_position, 0.8)


## Send it back where the player is aiming.
func parry(direction: Vector3, speed_mult: float, damage_mult: float, by: Player = null) -> void:
	if cosmetic:
		Net.foes.parry_shot(net_id, direction, speed_mult, damage_mult)
	is_parried = true
	parried_by = by
	velocity = direction.normalized() * velocity.length() * speed_mult
	damage *= damage_mult
	_turn_yours()
	parried_shot.emit()


# Sent back: bigger, brighter, in the colour of that, with time to get there.
func _turn_yours() -> void:
	life = 4.0
	radius *= 1.4
	_ball.material_override = _mat_parried
	_ball.scale = Vector3.ONE * radius * 2.0
	if _light != null:
		_light.light_color = _mat_parried.albedo_color
		_light.light_energy = 3.0


## A copy: the host's shot was sent back. Fly the new way, in the parried colour.
func show_parried(new_velocity: Vector3) -> void:
	if not new_velocity.is_finite():
		return
	if not is_parried:
		is_parried = true
		_turn_yours()
	velocity = new_velocity


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = Layers.SOLID
	if source != null and not is_parried and source is CollisionObject3D:
		q.exclude = [(source as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and not (cosmetic and (hit["collider"] as Node).is_in_group("enemies")):
		_explode(hit["position"], 1.0)
		return
	global_position = to


## How near two lines come to each other, metres.
static func between(a1: Vector3, a2: Vector3, b1: Vector3, b2: Vector3) -> float:
	var pts := Geometry3D.get_closest_points_between_segments(a1, a2, b1, b2)
	return pts[0].distance_to(pts[1])


func _explode(at: Vector3, size: float) -> void:
	Fx.impact(at, _ball.material_override.albedo_color.lightened(0.3), size * 2.0)
	queue_free()
