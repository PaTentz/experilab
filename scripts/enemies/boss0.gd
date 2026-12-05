class_name Boss0
extends CharacterBody3D
## BONK - the first boss. A big cartoon blob with one huge eye (the weak spot).
## Each attack is answered by one of the player's mechanics:
##   Volley    - fans of slow pink balls          -> parry them back (F)
##   Shockwave - jumps and slams, a ring rolls out -> jump it, or stand on cover
##   Charge    - telegraphs a line, then rushes    -> dash aside; if it hits a
##               wall it is STUNNED and its eye takes extra damage
## At half health it enters phase 2: faster, more shots, a second ring, and it
## follows charges with a shockwave.
## The brain is a LimboAI state machine (LimboHSM) built in code; every number
## is an export, so it is all tunable live in the Dev Lab ("Boss" tab).

signal phase_changed(phase: int)
signal attack_started(attack: StringName)
signal defeated

@export var boss_name := "BONK"
@export var active := false             ## AI on/off (the run turns it on when the fight starts)

@export_group("Body")
@export var max_health := 4000.0:
	set(v):
		max_health = maxf(v, 1.0)
		# Live-tunable from the Lab while the boss is untouched.
		if is_node_ready() and not health.is_dead and health.health >= health.max_health:
			health.max_health = max_health
			health.health = max_health
@export var weak_spot_multiplier := 2.5
@export var stunned_weak_multiplier := 4.0
@export var gravity := 30.0
@export var body_color := Color(0.55, 0.3, 0.95)

@export_group("Rhythm")
@export var recover_time := 1.3         ## pause between attacks
@export var phase2_at := 0.5            ## health fraction that starts phase 2
@export var phase2_speed := 1.35        ## phase 2: wind-ups and pauses divided by this
@export var move_speed := 5.0
@export var keep_distance := 13.0       ## drifts to stay about this far from you between attacks

@export_group("Volley")
@export var volley_bursts := 3
@export var volley_shots := 5
@export var volley_spread_deg := 24.0
@export var volley_windup := 0.6
@export var volley_gap := 0.5
@export var volley_speed := 17.0
@export var volley_damage := 10.0

@export_group("Shockwave")
@export var slam_windup := 0.5
@export var slam_jump := 13.0
@export var ring_speed := 15.0
@export var ring_height := 0.6             ## feet must be this high above the floor to clear it (full jump peaks ~1.7, a tap ~0.8)
@export var ring_damage := 20.0
@export var ring_max_radius := 45.0
@export var ring_spare_rising := true      ## a player already jumping up is never hit (forgiving timing)

@export_group("Charge")
@export var charge_windup := 0.9
@export var charge_speed := 30.0
@export var charge_distance := 34.0
@export var charge_damage := 28.0
@export var charge_knockback := 16.0
@export var stun_time := 1.8

@export_group("Stun Feedback")
@export var stun_stars := true            ## dizzy stars circling its head
@export var stun_eye_target := true       ## eye turns yellow and pulses: shoot here
@export var stun_pop := true              ## big "STUNNED!" word when it starts
@export var stun_bar := true              ## draining stun timer under the boss bar

@onready var health: HealthComponent = $HealthComponent
@onready var visual: Node3D = $Visual
@onready var body_mesh: MeshInstance3D = $Visual/Body
@onready var eye: Node3D = $Visual/Eye
@onready var muzzle: Node3D = $Visual/Eye/Muzzle

var phase := 1
var stunned := false
var current_attack: StringName = &""

var _hsm: LimboHSM
var _states := {}
var _t := 0.0
var _step := 0
var _last_attack: StringName = &""
var _queued: StringName = &""
var _charge_dir := Vector3.ZERO
var _charge_from := Vector3.ZERO
var _charge_hit := false
var _airborne := false
var _telegraph: MeshInstance3D
var _body_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _squash: Tween
var _stars: Node3D
var _eye_albedo: Color

const WEAK_RADIUS := 0.85
const BODY_RADIUS := 1.6


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health.max_health = max_health
	health.health = max_health
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_body_mat = (body_mesh.material_override as StandardMaterial3D).duplicate()
	_body_mat.albedo_color = body_color
	body_mesh.material_override = _body_mat
	var eye_white := eye.get_node("White") as MeshInstance3D
	_eye_mat = (eye_white.material_override as StandardMaterial3D).duplicate()
	eye_white.material_override = _eye_mat
	_eye_albedo = _eye_mat.albedo_color
	_build_telegraph()
	_build_brain()


# ---------------------------------------------------------------- brain

func _build_brain() -> void:
	_hsm = LimboHSM.new()
	_hsm.name = "Brain"
	_hsm.update_mode = LimboHSM.MANUAL
	add_child(_hsm)
	_add_state(&"idle", _idle_enter, _idle_update)
	_add_state(&"recover", _recover_enter, _recover_update)
	_add_state(&"volley", _volley_enter, _volley_update)
	_add_state(&"shockwave", _shockwave_enter, _shockwave_update)
	_add_state(&"charge", _charge_enter, _charge_update)
	_add_state(&"stunned", _stunned_enter, _stunned_update)
	_add_state(&"dead", func() -> void: velocity = Vector3.ZERO, func(_d: float) -> void: pass)
	for s: StringName in _states:
		if s != &"dead":
			_hsm.add_transition(_hsm.ANYSTATE, _states[s], s)
	_hsm.add_transition(_hsm.ANYSTATE, _states[&"dead"], &"dead")
	_hsm.initial_state = _states[&"idle"]
	_hsm.initialize(self)
	_hsm.set_active(true)


func _add_state(id: StringName, on_enter: Callable, on_update: Callable) -> void:
	var s := LimboState.new().named(String(id)).call_on_enter(on_enter).call_on_update(on_update)
	_hsm.add_child(s)
	_states[id] = s


func _go(state: StringName) -> void:
	if stunned:
		stunned = false
		_stun_fx(false)
	_show_telegraph(false, false)
	_t = 0.0
	_step = 0
	_hsm.dispatch(state)


func state_name() -> StringName:
	var s := _hsm.get_active_state()
	return StringName(s.name) if s != null else &""


## Force an attack (console / tests).
func force_attack(attack: StringName) -> void:
	if _states.has(attack) and not health.is_dead:
		_go(attack)


func _physics_process(delta: float) -> void:
	if health.is_dead:   # collision is off once dead; don't fall through the world
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	_hsm.update(delta)
	move_and_slide()


func _speed() -> float:
	return phase2_speed if phase == 2 else 1.0


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _flat_to_player() -> Vector3:
	var p := _player()
	if p == null:
		return Vector3.ZERO
	var d := p.global_position - global_position
	d.y = 0.0
	return d


func _face(dir: Vector3, delta: float, rate := 5.0) -> void:
	if dir.length_squared() < 0.01:
		return
	var want := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-rate * delta))


# ---------------------------------------------------------------- idle / recover

func _idle_enter() -> void:
	current_attack = &""
	velocity.x = 0.0
	velocity.z = 0.0


func _idle_update(delta: float) -> void:
	_face(_flat_to_player(), delta, 3.0)
	visual.position.y = absf(sin(Time.get_ticks_msec() * 0.003)) * 0.2
	if active:
		_go(&"recover")


func _recover_enter() -> void:
	current_attack = &""


func _recover_update(delta: float) -> void:
	_t += delta
	var to := _flat_to_player()
	_face(to, delta)
	# Drift to keep a fighting distance.
	var dist := to.length()
	var move := Vector3.ZERO
	if dist > keep_distance + 3.0:
		move = to.normalized()
	elif dist < keep_distance - 3.0:
		move = -to.normalized()
	velocity.x = move.x * move_speed
	velocity.z = move.z * move_speed
	visual.position.y = absf(sin(_t * 6.0)) * 0.25
	if not active:
		_go(&"idle")
	elif _t >= recover_time / _speed():
		visual.position.y = 0.0
		_go(_pick_attack(dist))


func _pick_attack(dist: float) -> StringName:
	if _queued != &"":
		var q := _queued
		_queued = &""
		return q
	var weights := {&"volley": 1.0, &"shockwave": 1.0, &"charge": 1.0}
	if dist > 20.0:
		weights[&"charge"] += 1.5
	elif dist < 9.0:
		weights[&"shockwave"] += 1.5
	if _last_attack != &"":
		weights[_last_attack] *= 0.25   # rarely the same twice
	var total := 0.0
	for w: float in weights.values():
		total += w
	var roll := randf() * total
	for k: StringName in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return k
	return &"volley"


func _begin_attack(attack: StringName) -> void:
	current_attack = attack
	_last_attack = attack
	velocity.x = 0.0
	velocity.z = 0.0
	attack_started.emit(attack)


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
	var p := _player()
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
		get_tree().current_scene.add_child(proj)
		proj.global_position = from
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
	var p := _player()
	if p == null:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
	if d.length() < BODY_RADIUS + 0.6 and p.global_position.y < global_position.y + 4.0:
		_charge_hit = true
		p.call("take_hit", charge_damage, _charge_dir, "boss charge")
		var pv: Vector3 = p.get("velocity")
		p.set("velocity", pv + _charge_dir * charge_knockback + Vector3.UP * 5.0)


func _end_charge(hit_wall: bool) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	visual.scale = Vector3.ONE
	_body_mat.albedo_color = body_color
	if hit_wall:
		Fx.shake(0.6)
		Fx.shockwave(global_position + Vector3.UP * 0.05 + _charge_dir * BODY_RADIUS, 4.0, Color(1, 1, 1))
		_go(&"stunned")
	else:
		if phase == 2:
			_queued = &"shockwave"
		_go(&"recover")


# ---------------------------------------------------------------- stunned

func _stunned_enter() -> void:
	current_attack = &"stunned"
	stunned = true
	var tel := get_node_or_null("/root/Telemetry")
	if tel != null:
		tel.call("log_event", "boss_stunned")
	_stun_fx(true)


func _stunned_update(delta: float) -> void:
	_t += delta
	visual.rotation.z = sin(_t * 18.0) * 0.12 * (1.0 - _t / stun_time)
	if _stars != null and _stars.visible:
		_stars.rotation.y += delta * 5.0
		for s: Node3D in _stars.get_children():
			s.rotation += Vector3(delta * 4.0, delta * 6.0, delta * 5.0)
	if stun_eye_target:
		var pulse := 0.5 + 0.5 * sin(_t * 16.0)
		_eye_mat.emission_energy_multiplier = 1.5 + pulse * 3.0
		eye.scale = Vector3.ONE * (1.0 + pulse * 0.18)
	if _t >= stun_time:
		_go(&"recover")


# ---------------------------------------------------------------- damage

## Body for hit detection: vertical capsule through the blob.
func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 1.4, base + Vector3.UP * 3.0, BODY_RADIUS]


## [center, radius] of the eye.
func get_weak_spot() -> Array:
	return [eye.global_position, WEAK_RADIUS]


func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	r.crit = at.distance_to(eye.global_position) <= WEAK_RADIUS + 0.15
	var mult := 1.0
	if r.crit:
		mult = stunned_weak_multiplier if stunned else weak_spot_multiplier
	r.damage = amount * mult
	r.killed = health.take_damage(r.damage, at, r.crit)
	if not r.killed and phase == 1 and health.health <= health.max_health * phase2_at:
		_enter_phase2()
	return r


func _enter_phase2() -> void:
	phase = 2
	body_color = body_color.lerp(Color(1.0, 0.25, 0.35), 0.5)
	_body_mat.albedo_color = body_color
	Fx.shake(0.7)
	Fx.kill_burst(global_position + Vector3.UP * 2.5, Color(1.0, 0.3, 0.4))
	phase_changed.emit(2)


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.3)
	_body_mat.emission_enabled = true
	_body_mat.emission = Color.WHITE
	_body_mat.emission_energy_multiplier = 0.8
	var tw := create_tween()
	tw.tween_property(_body_mat, "emission_energy_multiplier", 0.0, 0.1)
	if crit:
		_pulse(Vector3(1.12, 0.9, 1.12))


func _on_died(_crit: bool) -> void:
	active = false
	_show_telegraph(false, false)
	_go(&"dead")
	$CollisionShape3D.set_deferred("disabled", true)
	Fx.hitstop(0.25, 0.05)
	Fx.shake(1.0)
	for i in 5:
		var off := Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 4.0), randf_range(-1.5, 1.5))
		Fx.kill_burst(global_position + off, Color.from_hsv(randf(), 0.7, 1.0))
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(visual, "scale", Vector3(1.5, 1.5, 1.5), 0.12)
	tw.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
	tw.tween_callback(func() -> void: visual.visible = false)
	defeated.emit()


# ---------------------------------------------------------------- visuals

func _pulse(to: Vector3) -> void:
	if _squash != null:
		_squash.kill()
	visual.scale = to
	_squash = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_squash.tween_property(visual, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 0..1 of the stun still left (0 when not stunned).
func stun_left() -> float:
	if not stunned:
		return 0.0
	return clampf(1.0 - _t / maxf(stun_time, 0.01), 0.0, 1.0)


func _stun_fx(on: bool) -> void:
	_set_eye_glow(1.0 if on else 0.0)
	if on and stun_eye_target:
		_eye_mat.albedo_color = Color(1.0, 0.85, 0.1)
		_eye_mat.emission = Color(1.0, 0.75, 0.0)
	else:
		_eye_mat.albedo_color = _eye_albedo
		_eye_mat.emission = Color(1, 0.85, 0.3)
		eye.scale = Vector3.ONE
		visual.rotation.z = 0.0
	if on and stun_stars:
		if _stars == null:
			_build_stars()
		_stars.visible = true
	elif _stars != null:
		_stars.visible = false
	if on and stun_pop:
		_pop_word("STUNNED!")


func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "Stars"
	_stars.position = Vector3(0, 5.4, 0)
	visual.add_child(_stars)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.9, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.1)
	m.emission_energy_multiplier = 2.0
	var box := BoxMesh.new()
	box.size = Vector3(0.38, 0.38, 0.38)
	for i in 4:
		var star := Node3D.new()   # two crossed squares = 8-point star
		var a := TAU * i / 4.0
		star.position = Vector3(cos(a), sin(a * 2.0) * 0.15, sin(a)) * 1.5
		for r in [0.0, PI / 4.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation.z = r
			star.add_child(mi)
		_stars.add_child(star)


func _pop_word(text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 160
	l.outline_size = 32
	l.pixel_size = 0.005
	l.modulate = Color(1.0, 0.9, 0.2)
	l.outline_modulate = Color(0.25, 0.05, 0.3)
	l.top_level = true
	add_child(l)
	l.global_position = global_position + Vector3.UP * 7.2
	l.scale = Vector3.ONE * 0.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	tw.tween_interval(0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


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
