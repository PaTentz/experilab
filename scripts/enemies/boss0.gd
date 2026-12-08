class_name Boss0
extends BossBase
## BONK - the first boss. A big cartoon blob with one huge eye (the weak spot).
## Each attack is answered by one of the player's mechanics:
##   Volley    - fans of slow pink balls          -> parry them back (F)
##   Shockwave - jumps and slams, a ring rolls out -> jump it, or stand on cover
##   Charge    - telegraphs a line, then rushes    -> dash aside; if it hits a
##               wall it is STUNNED and its eye takes extra damage
## At half health it enters phase 2: faster, more shots, a second ring, and it
## follows charges with a shockwave.
## The brain is a LimboAI state machine (LimboHSM) built in code; every number
## is an export, so it is all tunable live in the Dev Lab ("Boss" tab). Shared boss plumbing
## (brain, stun, death, phase 2) lives in BossBase.

@export_group("Weak Spot")
@export var weak_spot_multiplier := 2.5   ## damage on BONK's eye (2.5 = two and a half times)
@export var stunned_weak_multiplier := 4.0   ## damage on the eye while BONK is stunned
@export var stun_eye_target := true       ## while BONK is stunned, its eye turns yellow and pulses to show where to shoot

@export_group("Volley")
@export var volley_bursts := 3   ## how many fans of balls one volley fires
@export var volley_shots := 5   ## how many balls in each fan
@export var volley_spread_deg := 24.0   ## how wide each fan spreads, in degrees
@export var volley_windup := 0.6   ## seconds the eye glows before a volley
@export var volley_gap := 0.5   ## seconds between fans
@export var volley_speed := 17.0   ## how fast the balls fly, in m/s
@export var volley_damage := 10.0   ## damage of each ball

@export_group("Shockwave")
@export var slam_windup := 0.5   ## seconds BONK crouches before jumping for a shockwave
@export var slam_jump := 13.0   ## how high BONK jumps before slamming (upward speed in m/s)
@export var ring_speed := 15.0   ## how fast the shock ring rolls out, in m/s
@export var ring_height := 0.6             ## how high your feet must be off the floor to clear the ring, in metres (a full jump peaks about 1.7, a tap about 0.8)
@export var ring_damage := 20.0   ## damage of the shock ring
@export var ring_max_radius := 45.0   ## how far the ring travels before it fades, in metres
@export var ring_spare_rising := true      ## if you're already jumping upward as the ring passes, it never hits you (forgiving timing)

@export_group("Charge")
@export var charge_windup := 0.9   ## seconds BONK turns red (with a red line on the floor) before charging
@export var charge_speed := 30.0   ## how fast the charge moves, in m/s
@export var charge_distance := 34.0   ## how far the charge goes, in metres
@export var charge_damage := 28.0   ## damage if the charge hits you
@export var charge_knockback := 16.0   ## how hard the charge knocks you back

@onready var eye: Node3D = $Visual/Eye
@onready var muzzle: Node3D = $Visual/Eye/Muzzle

var _charge_dir := Vector3.ZERO
var _charge_from := Vector3.ZERO
var _charge_hit := false
var _airborne := false
var _telegraph: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _eye_albedo: Color

const WEAK_RADIUS := 0.85
const BODY_RADIUS := 1.6


func _setup() -> void:
	stun_message = "STUNNED — HIT THE EYE!"
	var eye_white := eye.get_node("White") as MeshInstance3D
	_eye_mat = (eye_white.material_override as StandardMaterial3D).duplicate()
	eye_white.material_override = _eye_mat
	_eye_albedo = _eye_mat.albedo_color
	_build_telegraph()


func _register_attacks() -> void:
	_add_state(&"volley", _volley_enter, _volley_update)
	_add_state(&"shockwave", _shockwave_enter, _shockwave_update)
	_add_state(&"charge", _charge_enter, _charge_update)


func _attack_weights(dist: float) -> Dictionary:
	var weights := {&"volley": 1.0, &"shockwave": 1.0, &"charge": 1.0}
	if dist > 20.0:
		weights[&"charge"] += 1.5
	elif dist < 9.0:
		weights[&"shockwave"] += 1.5
	return weights


func _on_leave_state() -> void:
	_show_telegraph(false, false)


# ---------------------------------------------------------------- volley

func _volley_enter() -> void:
	_begin_attack(&"volley")


func _volley_update(delta: float) -> void:
	_t += delta
	_face(_flat_to_player(), delta, 8.0)
	var windup := volley_windup / _speed()
	var gap := volley_gap / _speed()
	var bursts := volley_bursts + (1 if phase == 2 else 0)
	# Eye glows during each wind-up.
	var since := _t - windup - float(_step) * gap
	_set_eye_glow(clampf(1.0 - absf(since) / 0.3, 0.0, 1.0))
	if _step < bursts and _t >= windup + float(_step) * gap:
		_fire_fan(volley_shots + (2 if phase == 2 else 0))
		_step += 1
	if _step >= bursts and _t >= windup + float(bursts) * gap + 0.3:
		_set_eye_glow(0.0)
		_go(&"recover")


func _fire_fan(count: int) -> void:
	var p := _prey()
	if p == null:
		return
	var from := muzzle.global_position
	var aim := (p.global_position + Vector3.UP * 1.0 - from).normalized()
	var spread := deg_to_rad(volley_spread_deg)
	for i in count:
		var a := lerpf(-spread, spread, float(i) / float(maxi(count - 1, 1))) if count > 1 else 0.0
		var proj := Projectile.new()
		proj.velocity = aim.rotated(Vector3.UP, a) * volley_speed
		proj.damage = volley_damage
		proj.radius = 0.35
		proj.source = self
		proj.label = "bonk volley"
		get_tree().current_scene.add_child(proj)
		proj.global_position = from
	cue.emit(&"boss_shot")
	_pulse(Vector3(1.15, 0.9, 1.15))


# ---------------------------------------------------------------- shockwave

func _shockwave_enter() -> void:
	_begin_attack(&"shockwave")
	_airborne = false


func _shockwave_update(delta: float) -> void:
	_t += delta
	var windup := slam_windup / _speed()
	match _step:
		0:   # crouch
			_face(_flat_to_player(), delta)
			visual.scale = Vector3.ONE.lerp(Vector3(1.3, 0.65, 1.3), clampf(_t / windup, 0.0, 1.0))
			if _t >= windup:
				visual.scale = Vector3(0.85, 1.3, 0.85)
				velocity.y = slam_jump
				_airborne = true
				_step = 1
		1:   # in the air -> land
			visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
			if _t > windup + 0.15 and is_on_floor():
				_land_shock()
				_step = 2
				_t = 0.0
		2:   # second ring in phase 2
			if phase == 2 and _t >= 0.35 and _step == 2:
				_spawn_ring()
				_step = 3
			if _t >= 0.6:
				_go(&"recover")
		3:
			if _t >= 0.6:
				_go(&"recover")


func _land_shock() -> void:
	cue.emit(&"boss_land")
	_airborne = false
	_pulse(Vector3(1.4, 0.6, 1.4))
	Fx.shake(0.45)
	Fx.shockwave(global_position + Vector3.UP * 0.05, 6.0, Color(1.0, 0.5, 0.7))
	_spawn_ring()


func _spawn_ring() -> void:
	var r := ShockRing.new()
	r.speed = ring_speed * _speed()
	r.height = ring_height
	r.damage = ring_damage
	r.max_radius = ring_max_radius
	r.spare_rising = ring_spare_rising
	r.radius = BODY_RADIUS
	r.label = "bonk shockwave"
	get_tree().current_scene.add_child(r)
	r.global_position = Vector3(global_position.x, global_position.y + 0.02, global_position.z)


# ---------------------------------------------------------------- charge

func _charge_enter() -> void:
	_begin_attack(&"charge")
	_charge_hit = false


func _charge_update(delta: float) -> void:
	_t += delta
	var windup := charge_windup / _speed()
	match _step:
		0:   # aim + telegraph line
			var to := _flat_to_player()
			_face(to, delta, 10.0)
			_charge_dir = -global_basis.z
			_charge_dir.y = 0.0
			_charge_dir = _charge_dir.normalized()
			_show_telegraph(true, fmod(_t * 8.0, 1.0) < 0.6)
			_body_mat.albedo_color = body_color.lerp(Color(1.0, 0.2, 0.3), clampf(_t / windup, 0.0, 1.0))
			visual.scale = Vector3(1.1, 0.85, 1.25)
			if _t >= windup:
				_show_telegraph(false, false)
				_charge_from = global_position
				_step = 1
		1:   # rush
			velocity.x = _charge_dir.x * charge_speed
			velocity.z = _charge_dir.z * charge_speed
			_check_charge_hit()
			var travelled := Vector2(global_position.x - _charge_from.x, global_position.z - _charge_from.z).length()
			if is_on_wall() and _t > windup + 0.1:
				_end_charge(true)
			elif travelled >= charge_distance:
				_end_charge(false)


func _check_charge_hit() -> void:
	if _charge_hit:
		return
	Combat.zone_cylinder(global_position, BODY_RADIUS + 0.6, global_position.y - 1.0, global_position.y + 4.0)
	for p: Node3D in Players.targets():   # whoever is in the way (online: friends too)
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
		if d.length() < BODY_RADIUS + 0.6 and p.global_position.y < global_position.y + 4.0:
			_charge_hit = true
			hurt(p, charge_damage, _charge_dir, "bonk charge", _charge_dir * charge_knockback + Vector3.UP * 5.0)


func _end_charge(hit_wall: bool) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	visual.scale = Vector3.ONE
	_body_mat.albedo_color = body_color
	if hit_wall:
		cue.emit(&"wall")
		Fx.shake(0.6)
		Fx.shockwave(global_position + Vector3.UP * 0.05 + _charge_dir * BODY_RADIUS, 4.0, Color(1, 1, 1))
		_go(&"stunned")
	else:
		if phase == 2:
			_queued = &"shockwave"
		_go(&"recover")


# ---------------------------------------------------------------- stunned / damage

func _stun_tick(_delta: float) -> void:
	if stun_eye_target:
		var pulse := 0.5 + 0.5 * sin(_t * 16.0)
		_eye_mat.emission_energy_multiplier = 1.5 + pulse * 3.0
		eye.scale = Vector3.ONE * (1.0 + pulse * 0.18)


func _on_stun_fx(on: bool) -> void:
	_set_eye_glow(1.0 if on else 0.0)
	if on and stun_eye_target:
		_eye_mat.albedo_color = Color(1.0, 0.85, 0.1)
		_eye_mat.emission = Color(1.0, 0.75, 0.0)
	else:
		_eye_mat.albedo_color = _eye_albedo
		_eye_mat.emission = Color(1, 0.85, 0.3)
		eye.scale = Vector3.ONE


## Body for hit detection: vertical capsule through the blob.
func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 1.4, base + Vector3.UP * 3.0, BODY_RADIUS]


## [center, radius] of the eye.
func get_weak_spot() -> Array:
	return [eye.global_position, WEAK_RADIUS]


func _damage_mult(at: Vector3, r: HitResult) -> float:
	r.crit = at.distance_to(eye.global_position) <= WEAK_RADIUS + 0.15
	if r.crit:
		return stunned_weak_multiplier if stunned else weak_spot_multiplier
	return 1.0


# ---------------------------------------------------------------- visuals

func _idle_anim(t: float) -> void:
	visual.position.y = 0.0 if t < 0.0 else absf(sin(t * 6.0)) * 0.25


func _set_eye_glow(g: float) -> void:
	_eye_mat.emission_energy_multiplier = 0.2 + g * 3.0


func _build_telegraph() -> void:
	_telegraph = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(BODY_RADIUS * 2.0, 0.04, 1.0)
	_telegraph.mesh = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.2, 0.3, 0.45)
	_telegraph.material_override = m
	_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph.top_level = true
	_telegraph.visible = false
	add_child(_telegraph)


func _show_telegraph(on: bool, bright: bool) -> void:
	_telegraph.visible = on
	if not on:
		return
	var mid := global_position + _charge_dir * (charge_distance * 0.5)
	mid.y = global_position.y + 0.05
	_telegraph.global_transform = Transform3D(Basis.looking_at(_charge_dir, Vector3.UP), mid)
	_telegraph.scale = Vector3(1.0, 1.0, charge_distance)
	(_telegraph.material_override as StandardMaterial3D).albedo_color.a = 0.55 if bright else 0.25


# ---------------------------------------------------------------- online (a copy, BossBase.net_apply)

## [eye glow, eye size, eye stunned-yellow, charge line on, charge line bright, charge x, charge z]
func net_extra() -> PackedFloat32Array:
	return PackedFloat32Array([_eye_mat.emission_energy_multiplier, eye.scale.x, 1.0 if _eye_mat.albedo_color != _eye_albedo else 0.0,
		1.0 if _telegraph.visible else 0.0, (_telegraph.material_override as StandardMaterial3D).albedo_color.a, _charge_dir.x, _charge_dir.z])


func net_show(e: PackedFloat32Array) -> void:
	if e.size() < 7:
		return
	_eye_mat.emission_energy_multiplier = e[0]
	if not stunned:
		eye.scale = Vector3.ONE * e[1]
	_charge_dir = Vector3(e[5], 0.0, e[6])
	if e[3] > 0.5 and _charge_dir.length() > 0.1:
		_charge_dir = _charge_dir.normalized()
		_show_telegraph(true, e[4] > 0.4)
	else:
		_telegraph.visible = false
