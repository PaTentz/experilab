class_name GloopBlob
extends CharacterBody3D
## One jelly blob of GLOOP. Hits on it come out of GLOOP's shared health bar; when
## its own share runs out it splits into two smaller, faster blobs (the smallest
## just pop). Between GLOOP's attacks it crawls and hops at you on its own. A blob
## that GLOOP pairs up for a merge crawls to its partner instead (glowing white).
## Collides with the world only (mask 1), so it never stands on the player:
## landing on you is a hit (Gloop.blob_landed), not a hat.

var gloop: Gloop
var tier := 0
var radius := 2.6
var hp := 1.0
var age := 0.0
var merging: GloopBlob = null
var hold := 0.0          ## winding up for an attack: no crawling or hopping
var hop_kind: StringName = &""   ## the hop in the air right now (&"hop", &"stomp", &"rally")

var _hop_cd := 1.5
var _air_t := 0.0
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _turn: Node3D       ## faces the player (rotation only)
var _visual: Node3D     ## jelly wobble (scale only) - kept apart so scaling never scrambles the facing
var _mat: StandardMaterial3D
var _base_color: Color
var _flash := 0.0
var _squash: Tween


func setup(owner_gloop: Gloop, size_tier: int) -> void:
	gloop = owner_gloop
	tier = size_tier
	radius = gloop.blob_radius(tier)
	hp = gloop.blob_health(tier)
	_hop_cd = gloop.hop_cooldown(tier) * randf_range(0.6, 1.0)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("gloop_blobs")
	top_level = true
	global_basis = Basis.IDENTITY   # don't inherit the brain's turn (it faces the player too)
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.9
	cyl.height = radius * 1.5
	shape.shape = cyl
	shape.position.y = radius * 0.75
	add_child(shape)
	_build_visual()


func _build_visual() -> void:
	_turn = Node3D.new()
	add_child(_turn)
	_visual = Node3D.new()
	_turn.add_child(_visual)
	_base_color = Color.from_hsv(0.36 - tier * 0.03, 0.75 - tier * 0.08, 0.9)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color
	_mat.roughness = 0.25
	_mat.rim_enabled = true
	_mat.rim = 0.8
	_mat.emission_enabled = true
	_mat.emission = _base_color
	_mat.emission_energy_multiplier = 0.15
	var body := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.6
	body.mesh = sphere
	body.material_override = _mat
	body.position.y = radius * 0.8
	_visual.add_child(body)
	# Big cartoon eyes on the front (-Z), looking at you.
	var white := StandardMaterial3D.new()
	white.albedo_color = Color.WHITE
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.08)
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = radius * 0.24
		em.height = radius * 0.48
		eye.mesh = em
		eye.material_override = white
		eye.position = Vector3(s * radius * 0.34, radius * 1.05, -radius * 0.84)
		_visual.add_child(eye)
		var pupil := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = radius * 0.11
		pm.height = radius * 0.22
		pupil.mesh = pm
		pupil.material_override = black
		pupil.position = eye.position + Vector3(0, 0, -radius * 0.2)
		_visual.add_child(pupil)
	# Landing marker: where a hop comes down (so you can get out from under it).
	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius + 0.6
	disc.bottom_radius = radius + 0.6
	disc.height = 0.04
	_shadow.mesh = disc
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(1.0, 0.25, 0.3, 0.45)
	_shadow.material_override = _shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	_shadow.visible = false
	add_child(_shadow)


## Body for hit detection: [a, b, radius] (a squashed ball).
func get_hit_capsule() -> Array:
	var c := global_position + Vector3.UP * radius * 0.8
	return [c, c, radius * 0.9]


func take_hit(amount: float, at: Vector3) -> HitResult:
	if gloop == null or not is_instance_valid(gloop):
		return HitResult.new()
	return gloop.blob_hit(self, amount, at)


func in_air() -> bool:
	return hop_kind != &""


## Jump so it comes down on `target` after `air_time` seconds.
func hop_to(target: Vector3, air_time: float, kind: StringName = &"hop") -> void:
	var g := gloop.gravity
	var to := target - global_position
	to.y = 0.0
	velocity = to / air_time + Vector3.UP * (g * air_time * 0.5)
	hop_kind = kind
	_air_t = 0.0
	_shadow.visible = true
	_shadow.global_position = Vector3(target.x, global_position.y + 0.03, target.z)
	_shadow_mat.albedo_color = Color(1.0, 0.25, 0.3, 0.45) if kind != &"stomp" else Color(1.0, 0.1, 0.2, 0.6)
	_pulse(Vector3(0.85, 1.25, 0.85))


## Thrown (split apart): flies without a landing hit.
func fling(v: Vector3) -> void:
	velocity = v
	hop_kind = &"fling"
	_air_t = 0.0


func flash() -> void:
	_flash = 1.0


func pop() -> void:
	remove_from_group("enemies")
	remove_from_group("gloop_blobs")
	collision_layer = 0
	queue_free()


func _physics_process(delta: float) -> void:
	if gloop == null or not is_instance_valid(gloop) or gloop.health.is_dead:
		return
	age += delta
	hold = maxf(hold - delta, 0.0)
	velocity.y -= gloop.gravity * delta
	if in_air():
		_air_t += delta
		if _air_t > 0.1 and is_on_floor():
			_land()
	else:
		_ground(delta)
	move_and_slide()
	_animate(delta)


func _ground(delta: float) -> void:
	var dir := Vector3.ZERO
	var speed := gloop.crawl(tier)
	var p := gloop.player_node()
	if merging != null and is_instance_valid(merging):
		dir = merging.global_position - global_position
		speed *= 1.6
	elif p != null and gloop.active:
		dir = p.global_position - global_position
	else:
		merging = null
	dir.y = 0.0
	if hold > 0.0 or not gloop.active:
		dir = Vector3.ZERO
	var want := dir.normalized() * speed if dir.length() > radius else Vector3.ZERO
	var k := 1.0 - exp(-6.0 * delta)
	velocity.x = lerpf(velocity.x, want.x, k)
	velocity.z = lerpf(velocity.z, want.z, k)
	if not gloop.active or hold > 0.0 or merging != null or p == null:
		return
	_hop_cd -= delta * gloop.rate()
	if _hop_cd <= 0.0:
		_hop_cd = gloop.hop_cooldown(tier) * randf_range(0.85, 1.15)
		var lead: Vector3 = p.velocity * 0.25
		lead.y = 0.0
		hop_to(gloop.clamp_arena(p.global_position + lead), gloop.hop_air_time)


func _land() -> void:
	var kind := hop_kind
	hop_kind = &""
	_shadow.visible = false
	_pulse(Vector3(1.3, 0.7, 1.3))
	velocity.x *= 0.2
	velocity.z *= 0.2
	if kind != &"fling":
		gloop.blob_landed(self, kind)


func reset_hop(t: float) -> void:
	_hop_cd = t


func _animate(delta: float) -> void:
	var p := gloop.player_node()
	if p != null:
		var to := p.global_position - global_position
		if to.length_squared() > 0.01:
			var want := atan2(-to.x, -to.z)
			_turn.rotation.y = lerp_angle(_turn.rotation.y, want, 1.0 - exp(-8.0 * delta))
	if _squash == null or not _squash.is_running():
		var w := sin(age * (5.0 + tier * 1.5)) * 0.05
		_visual.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
		if hold > 0.0:   # winding up: swell
			_visual.scale *= 1.0 + 0.12 * sin(age * 30.0) + 0.1
	_flash = maxf(_flash - delta * 8.0, 0.0)
	var glow := _flash
	var col := _base_color
	if merging != null:
		glow = maxf(glow, 0.5 + 0.5 * sin(age * 16.0))
	_mat.emission = col.lerp(Color.WHITE, glow)
	_mat.emission_energy_multiplier = 0.15 + glow * 1.5


func _pulse(to: Vector3) -> void:
	if _squash != null:
		_squash.kill()
	_visual.scale = to
	_squash = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_squash.tween_property(_visual, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Online: what the friends' games need to build their copy of this blob (NetLook props).
func net_spawn() -> Dictionary:
	return {tier = tier}


## Online: a friend's copy, built from net_spawn on their copy of GLOOP. It sleeps there.
static func net_make(o: Node3D, d: Dictionary) -> Node3D:
	if not o is Gloop:
		return null
	var b := GloopBlob.new()
	b.name = "Blob"
	b.setup(o as Gloop, clampi(int(d.get("tier", 0)), 0, 9))
	(o as Gloop).blobs.append(b)   # (its status line counts them)
	return b
