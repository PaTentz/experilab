class_name ShrikeEcho
extends CharacterBody3D
## An echo of you (SHRIKE, phase 3): a glassy figure that runs a stretch of the path YOU
## took earlier in this fight, at your pace, and fires at you when it can see you (a glow
## first). One hit breaks it. Your old habits come back to shoot at you.

var path: Array = []          ## [Vector3, ...] your positions, 0.1 s apart
var shot_every := 1.8
var damage := 8.0
var shot_speed := 28.0
var boss: Node3D
var dead := false
var _t := 0.0
var _shot_t := 1.2
var _tell := 0.0
var _body: Node3D
var _mat: StandardMaterial3D
var _fade := 0.0

const STEP := 0.1


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("shrike_echoes")
	top_level = true
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.45, 0.95, 1.0, 0.0)
	_mat.emission_enabled = true
	_mat.emission = Color(0.3, 0.85, 1.0)
	_mat.emission_energy_multiplier = 1.2
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_body = Node3D.new()
	add_child(_body)
	# a simple you-shaped figure: body, head, the gun held out
	_part(_capsule(0.28, 0.95), Vector3(0, 1.05, 0))
	_part(_sphere(0.2), Vector3(0, 1.72, 0))
	_part(_capsule(0.11, 0.8), Vector3(-0.13, 0.42, 0))
	_part(_capsule(0.11, 0.8), Vector3(0.13, 0.42, 0))
	var gun := _part(_box(Vector3(0.1, 0.12, 0.6)), Vector3(0.2, 1.3, -0.4))
	gun.name = "Gun"
	if path.size() > 0:
		global_position = path[0]


func _part(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)
	return mi


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	var n := path.size()
	var f := _t / STEP
	var i := mini(int(f), n - 1)
	var j := mini(i + 1, n - 1)
	var at: Vector3 = (path[i] as Vector3).lerp(path[j], clampf(f - i, 0.0, 1.0))
	var move: Vector3 = (path[j] as Vector3) - (path[i] as Vector3)
	global_position = at
	var p := Players.nearest_target(global_position)
	var face := move
	if p != null and _tell > 0.0:
		face = p.global_position - at
	face.y = 0.0
	if face.length() > 0.05:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-10.0 * delta))
	# fade in, fade out at the end of the stretch
	var left := (n - 1) * STEP - _t
	_fade = clampf(minf(_t / 0.4, left / 0.6), 0.0, 1.0)
	_mat.albedo_color.a = 0.45 * _fade + (0.4 if _tell > 0.0 else 0.0)
	_mat.emission_energy_multiplier = 1.2 + _tell * 5.0
	if left <= 0.0:
		queue_free()
		return
	# fire at you when it can see you: a glow, then a shot
	if p == null:
		return
	if _tell > 0.0:
		_tell -= delta
		if _tell <= 0.0:
			_fire(p)
		return
	_shot_t -= delta
	if _shot_t <= 0.0 and left > 0.8 and _sees(p):
		_tell = 0.45
		Sfx.play("glint", global_position, 0.6, 1.3)


func _sees(p: Node3D) -> bool:
	var eye := global_position + Vector3.UP * 1.6
	var q := PhysicsRayQueryParameters3D.create(eye, p.global_position + Vector3.UP * 1.0)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit["collider"] == p


func _fire(p: Node3D) -> void:
	_shot_t = shot_every
	var from := global_position + Vector3.UP * 1.35
	var to := p.global_position + Vector3.UP * 1.0
	var pr := Projectile.new()
	pr.velocity = (to - from).normalized() * shot_speed
	pr.damage = damage
	pr.radius = 0.22
	pr.source = boss if boss != null else self
	pr.label = "shrike echo"
	pr.glow_light = false
	get_tree().current_scene.add_child(pr)
	pr.global_position = from
	Sfx.play("shot", from, 0.5, 1.4)


func take_hit(amount: float, _at: Vector3) -> HitResult:
	var r := HitResult.new()
	if dead:
		return r
	r.damage = amount
	r.killed = true
	die()
	return r


func take_punch(amount: float, at: Vector3) -> HitResult:
	return take_hit(amount, at)


func die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	Fx.kill_burst(global_position + Vector3.UP, Color(0.45, 0.95, 1.0), [Color(0.45, 0.95, 1.0), Color(0.8, 1.0, 1.0)])   # glass shards
	Sfx.play("pop", global_position)
	queue_free()


## Online: what the friends' games need to build their copy of this echo (NetLook props).
func net_spawn() -> Dictionary:
	return {}


## Online: a friend's copy, built on their copy of SHRIKE. It sleeps there.
static func net_make(o: Node3D, _d: Dictionary) -> Node3D:
	var e := ShrikeEcho.new()
	e.boss = o
	return e
