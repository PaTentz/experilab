class_name LandingMarker
extends Node3D
## Where a shot that drops will land (weapons_plan 14b 11, docs/weapons.md "Arcing shots"): a ring
## on what it would hit first, while you hold a weapon whose shot flies and falls (the fire bow,
## the bomb launcher). It follows the shot's own flight (its file's speed and fall, the gun's
## draw): drawing a bow, the ring walks out as the draw fills; not drawing, it shows a full
## draw. A bomb shows its first landing (it bounces on from there). Only you see it: it's an aim
## help, like the crosshair. Lab > Weapons > "Landing ring (bow and bombs)".

## Show the ring. Off: you judge the arc yourself.
@export var on := true
## The ring's size, in metres across. Bigger = easier to see far away, hides more of the ground.
@export_range(0.2, 3.0, 0.05) var size := 0.9
## How far ahead it looks, in seconds of flight. A shot still in the air after this shows no ring.
@export_range(0.5, 6.0, 0.25) var look_ahead := 3.0
## How see-through it is (1 = solid).
@export_range(0.1, 1.0, 0.05) var opacity := 0.75

@export var player: Player   ## the player it belongs to
var shown := false        ## the ring is up this frame (tests)
var landing := Vector3.ZERO   ## where it is (tests)
var _ring: MeshInstance3D
var _mat: StandardMaterial3D

const STEP := 1.0 / 30.0


func _ready() -> void:
	top_level = true
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.no_depth_test = false
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	torus.rings = 24
	torus.ring_segments = 6
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.material_override = _mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	visible = false
	set_physics_process(player != null)


func _physics_process(_delta: float) -> void:
	shown = false
	var flight := _flight()
	if flight.is_empty():
		visible = false
		return
	var hit := _first_hit(flight.from, flight.vel, flight.gravity)
	if hit.is_empty():
		visible = false
		return
	shown = true
	landing = hit["position"]
	var n: Vector3 = hit["normal"]
	global_position = landing + n * 0.03
	var up := n if n.length() > 0.5 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	global_basis = Basis(side, up, side.cross(up)).scaled(Vector3.ONE * size)
	_mat.albedo_color = Color(flight.color, opacity)
	visible = true


## The shot in your hands right now, if it flies and drops: {from, vel, gravity, color}; {} if none.
func _flight() -> Dictionary:
	if not on or player == null or player.gun == null or not player.gun.in_hand() or player.health <= 0.0:
		return {}
	var g: Gun = player.gun
	var a := g._shot_action()
	if a == null or a.delivery != WeaponAction.Delivery.PROJECTILE or a.shot == null or a.shot.gravity <= 0.0:
		return {}
	var cam := player.camera
	var dir := -cam.global_basis.z
	var draw := g.charge if g.charging else 1.0
	var speed := a.shot.speed * a.shot_speed * (lerpf(g.stats.charge_min_speed, 1.0, draw) if g.charges() else 1.0)
	return {from = cam.global_position + dir * 0.6, vel = dir * minf(speed, a.shot.max_speed * a.shot_speed), gravity = a.shot.gravity, color = a.shot.color}


## Steps the arc until it meets the level or a body; returns the ray hit ({} if nothing in reach).
func _first_hit(from: Vector3, vel: Vector3, gravity: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.SOLID | Layers.PARTS
	q.exclude = [player.get_rid()]
	var p := from
	var v := vel
	var t := 0.0
	while t < look_ahead:
		v.y -= gravity * STEP
		var nxt := p + v * STEP
		q.from = p
		q.to = nxt
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return hit
		p = nxt
		t += STEP
	return {}


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Landing marker"   ## its section in the Lab (F1)
var lab_tab := "Weapons"   ## the Lab tab that section sits in
