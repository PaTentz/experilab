class_name Spindl
extends BossBase
## SPINDL - the parry boss. A big spinning top in an ARMORED shell:
## bullets barely scratch it (armor_mult). Only PARRIED shots crack the shell
## (golden shots crack twice). Enough cracks and the shell bursts: the glowing
## core is open for stun_time seconds and takes core_multiplier damage, then
## the shell grows back.
##   Spiral   - rotating arms of shots (bullet hell)  -> weave through, parry the close ones
##   Ring     - bursts of shots in a circle with a gap -> find the gap / parry
##   Gold     - slow golden shot aimed at you          -> PARRY IT (2 cracks)
##   Ricochet - spins up and pinballs off the walls    -> dash out of the way
## Phase 2 (half health): more arms, faster spin, more rings, two gold shots,
## and ricochets get common.

@export_group("Shell")
@export var shell_cracks_needed := 3   ## how many parried shots it takes to break SPINDL's shell open
@export var armor_mult := 0.1              ## how much damage gets through the shell (bullets, punches, slams); 0.1 = 10%
@export var core_multiplier := 3.0         ## damage on the open core (3 = triple)
@export var armored_hint := true           ## shows "PARRY IT!" when you keep shooting the shell

@export_group("Spiral")
@export var spiral_windup := 0.5   ## seconds of spin-up before the spiral attack
@export var spiral_time := 3.5   ## how long the spiral attack lasts, in seconds
@export var spiral_arms := 3   ## how many arms of shots the spiral has
@export var spiral_turn_deg := 80.0        ## how fast the arms rotate, in degrees per second
@export var spiral_rate := 0.13            ## seconds between shots on each arm (lower = denser)
@export var spiral_speed := 10.0   ## how fast spiral shots fly, in m/s
@export var spiral_damage := 8.0   ## damage of each spiral shot

@export_group("Ring")
@export var ring_windup := 0.6   ## seconds before the ring attack
@export var ring_waves := 2   ## how many rings of shots it fires
@export var ring_count := 20   ## how many shots make up each ring
@export var ring_gap_shots := 3            ## how many shots are missing from each ring: the gap you go through
@export var ring_wave_gap := 0.6   ## seconds between rings
@export var ring_speed := 13.0   ## how fast ring shots fly, in m/s
@export var ring_damage := 10.0   ## damage of each ring shot

@export_group("Gold Shot")
@export var gold_windup := 0.8   ## seconds before the gold shot (the chime)
@export var gold_speed := 9.0   ## how fast the gold shot flies, in m/s
@export var gold_damage := 18.0   ## damage if the gold shot hits you
@export var gold_radius := 0.6   ## how big the gold shot is, in metres

@export_group("Ricochet")
@export var ricochet_windup := 1.0   ## seconds of spin-up before SPINDL starts bouncing around
@export var ricochet_time := 3.5   ## how long it bounces around, in seconds
@export var ricochet_speed := 20.0   ## how fast it moves while bouncing, in m/s
@export var ricochet_homing := 0.3         ## how much each bounce turns toward you (0 = not at all, 1 = straight at you)
@export var ricochet_damage := 22.0   ## damage if it hits you while bouncing
@export var ricochet_knockback := 14.0   ## how hard that hit knocks you back

const SHOT_HEIGHT := 1.1        ## shots fly at chest height
const SCALE := 1.5              ## Visual is scaled up this much in the scene
const RIM_RADIUS := 3.45
const CORE_LINE := 2.55         ## hits above this (local y) are on the core when it's open

var cracks := 0
var _spin := 4.0
var _spin_target := 4.0
var _spiral_angle := 0.0
var _spiral_dir := 1.0
var _ring_gap := 0.0
var _ricochet_dir := Vector3.ZERO
var _contact_cd := 0.0
var _parry_hit := false
var _armored_hits := 0
var _hint_cd := 0.0

var _shell: Node3D
var _shell_mat: StandardMaterial3D
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _face_node: Node3D
var _eye_mats: Array[StandardMaterial3D] = []


func _setup() -> void:
	stun_word = "CRACKED!"
	stun_message = "SHELL CRACKED — SHOOT THE CORE!"
	stars_height = 4.6
	pop_height = 8.6
	_build_body()


func _register_attacks() -> void:
	_add_state(&"spiral", _spiral_enter, _spiral_update)
	_add_state(&"ring", _ring_enter, _ring_update)
	_add_state(&"gold", _gold_enter, _gold_update)
	_add_state(&"ricochet", _ricochet_enter, _ricochet_update)


func _attack_weights(dist: float) -> Dictionary:
	var w := {&"spiral": 1.2, &"ring": 1.0, &"gold": 1.0, &"ricochet": 0.4}
	if phase == 2:
		w[&"ricochet"] = 1.3
	if dist < 8.0:
		w[&"ricochet"] += 0.8   # too close: knock you away
	return w


## [cracks, needed] for the shell pips in the run UI.
func shell_state() -> Array:
	return [cracks, shell_cracks_needed]


func _physics_process(delta: float) -> void:
	super(delta)
	if health.is_dead:
		return
	_spin = lerpf(_spin, _spin_target, 1.0 - exp(-3.0 * delta))
	body_mesh.rotation.y += _spin * delta
	_hint_cd = maxf(_hint_cd - delta, 0.0)
	_contact_cd = maxf(_contact_cd - delta, 0.0)


func _idle_anim(t: float) -> void:
	_spin_target = 4.0
	visual.position.y = 0.0 if t < 0.0 else sin(t * 3.0) * 0.12


func _on_leave_state() -> void:
	_set_eyes(0.0)


# ---------------------------------------------------------------- spiral

func _spiral_enter() -> void:
	_begin_attack(&"spiral")
	_spiral_dir = -_spiral_dir
	_spiral_angle = randf() * TAU
	_spin_target = 12.0


func _spiral_update(delta: float) -> void:
	_t += delta
	var windup := spiral_windup / _speed()
	if _t < windup:
		_set_eyes(_t / windup)
		return
	var arms := spiral_arms + (1 if phase == 2 else 0)
	var turn := deg_to_rad(spiral_turn_deg) * _speed() * _spiral_dir
	_spiral_angle += turn * delta
	var shots_due := int((_t - windup) / spiral_rate)
	while _step < shots_due:
		_step += 1
		for a in arms:
			_shoot_flat(_spiral_angle + TAU * a / arms, spiral_speed, spiral_damage, false)
	if _t >= windup + spiral_time:
		_go(&"recover")


# ---------------------------------------------------------------- ring

func _ring_enter() -> void:
	_begin_attack(&"ring")
	_spin_target = 9.0


func _ring_update(delta: float) -> void:
	_t += delta
	var windup := ring_windup / _speed()
	var waves := ring_waves + (1 if phase == 2 else 0)
	var gap := ring_wave_gap / _speed()
	var since := _t - windup - float(_step) * gap
	_set_eyes(clampf(1.0 - absf(since) / 0.3, 0.0, 1.0))
	if _step < waves and _t >= windup + float(_step) * gap:
		if _step == 0:
			_ring_gap = randf() * TAU
		_fire_ring(_ring_gap + float(_step) * 0.6)
		_step += 1
	if _step >= waves and _t >= windup + float(waves) * gap + 0.3:
		_go(&"recover")


func _fire_ring(gap_angle: float) -> void:
	var step := TAU / ring_count
	for i in ring_count:
		var a := gap_angle + step * i
		if i < ring_gap_shots:   # the opening
			continue
		_shoot_flat(a, ring_speed, ring_damage, i % 5 == 0)
	_pulse(Vector3(1.15, 0.85, 1.15))


# ---------------------------------------------------------------- gold shot

func _gold_enter() -> void:
	_begin_attack(&"gold")
	_spin_target = 6.0


func _gold_update(delta: float) -> void:
	_t += delta
	_face(_flat_to_player(), delta, 8.0)
	var windup := gold_windup / _speed()
	var shots := 2 if phase == 2 else 1
	_set_eyes(1.0 if fmod(_t * 6.0, 1.0) < 0.6 else 0.3)
	if _step < shots and _t >= windup + float(_step) * 0.6:
		var p := _player()
		if p != null:
			var from := global_position + Vector3.UP * (SHOT_HEIGHT + 0.6) - global_basis.z * RIM_RADIUS
			var aim := (p.global_position + Vector3.UP * 1.0 - from).normalized()
			var proj := shoot(from, aim * gold_speed, gold_damage, gold_radius, true, true)
			proj.life = 8.0
			_pulse(Vector3(1.1, 0.9, 1.1))
		_step += 1
	if _step >= shots and _t >= windup + float(shots) * 0.6:
		_go(&"recover")


# ---------------------------------------------------------------- ricochet

func _ricochet_enter() -> void:
	_begin_attack(&"ricochet")
	_spin_target = 30.0


func _ricochet_update(delta: float) -> void:
	_t += delta
	var windup := ricochet_windup / _speed()
	if _t < windup:
		_set_eyes(1.0 if fmod(_t * 10.0, 1.0) < 0.5 else 0.0)
		visual.position.y = absf(sin(_t * 20.0)) * 0.25   # rattling in place
		var to := _flat_to_player()
		_ricochet_dir = to.normalized() if to.length_squared() > 0.01 else -global_basis.z
		return
	visual.position.y = 0.0
	if is_on_wall():
		var n := get_wall_normal()
		n.y = 0.0
		_ricochet_dir = _ricochet_dir.bounce(n.normalized()).normalized()
		var to := _flat_to_player().normalized()
		_ricochet_dir = _ricochet_dir.lerp(to, ricochet_homing).normalized()
		Fx.shake(0.25)
		Fx.shockwave(global_position + Vector3.UP * 0.05, 3.0, Color(1, 1, 1))
		cue.emit(&"bounce")
	velocity.x = _ricochet_dir.x * ricochet_speed * _speed()
	velocity.z = _ricochet_dir.z * ricochet_speed * _speed()
	_check_contact()
	if _t >= windup + ricochet_time:
		velocity.x = 0.0
		velocity.z = 0.0
		_go(&"recover")


func _check_contact() -> void:
	if _contact_cd > 0.0:
		return
	Combat.zone_cylinder(global_position, RIM_RADIUS + 0.5, global_position.y - 1.0, global_position.y + 3.0)
	var p := _player()
	if p == null:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
	if d.length() < RIM_RADIUS + 0.5 and p.global_position.y < global_position.y + 3.0:
		_contact_cd = 0.8
		var push := Vector3(d.x, 0.0, d.y).normalized()
		p.take_hit(ricochet_damage, push, "spindl ricochet")
		p.velocity += push * ricochet_knockback + Vector3.UP * 5.0


# ---------------------------------------------------------------- shell / damage

func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 1.2, base + Vector3.UP * 3.6, 3.1]


## [center, radius] of the core.
func get_weak_spot() -> Array:
	return [_core.global_position, 1.45 * SCALE]


## A parried projectile hit us: full damage, and it cracks the shell.
func take_parry_hit(amount: float, at: Vector3, crack_value := 1) -> HitResult:
	_parry_hit = true
	var r := take_hit(amount, at)
	_parry_hit = false
	if not r.killed and not stunned and not health.is_dead:
		_crack(crack_value)
	return r


func _damage_mult(at: Vector3, r: HitResult) -> float:
	if stunned:   # shell open
		r.crit = at.y - global_position.y >= CORE_LINE
		return core_multiplier if r.crit else 1.0
	if _parry_hit:
		return 1.0
	r.armored = true
	_armored_hits += 1
	if armored_hint and _armored_hits >= 12 and _hint_cd <= 0.0:
		_armored_hits = 0
		_hint_cd = 6.0
		pop_word("PARRY IT!", Color(0.3, 0.95, 1.0))
	return armor_mult


func _crack(n: int) -> void:
	cracks = mini(cracks + n, shell_cracks_needed)
	_log("shell_crack", {"cracks": cracks})
	cue.emit(&"crack")
	Fx.kill_burst(global_position + Vector3.UP * 2.6, Color(0.75, 0.9, 1.0))
	Fx.shake(0.3)
	_add_crack_line()
	_shell_mat.albedo_color = _shell_color().lerp(Color(1.0, 0.5, 0.4), float(cracks) / float(shell_cracks_needed) * 0.6)
	if cracks >= shell_cracks_needed:
		_go(&"stunned")


func _on_stun_fx(on: bool) -> void:
	if on:   # burst open
		_shell.visible = false
		_core.visible = true
		_spin_target = 1.0
		Fx.hitstop(0.08)
		for i in 3:
			Fx.kill_burst(global_position + Vector3(randf_range(-1.5, 1.5), 2.6, randf_range(-1.5, 1.5)), _shell_color())
		var tw := _core.create_tween()
		_core.scale = Vector3.ONE * 0.3
		tw.tween_property(_core, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:    # grow the shell back
		cracks = 0
		_core.visible = false
		_shell.visible = true
		for c in _shell.get_children():
			if c.name.begins_with("Crack"):
				c.queue_free()
		_shell_mat.albedo_color = _shell_color()
		_shell.scale = Vector3.ONE * 0.6
		var tw := _shell.create_tween()
		tw.tween_property(_shell, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stun_tick(_delta: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 14.0)
	_core_mat.emission_energy_multiplier = 2.0 + pulse * 3.0
	_core.scale = Vector3.ONE * (1.0 + pulse * 0.08)


func _on_phase2() -> void:
	_shell_mat.albedo_color = _shell_color()


# ---------------------------------------------------------------- helpers

## One shot outward from the rim at chest height, along a flat angle.
func _shoot_flat(angle: float, speed: float, damage: float, light: bool) -> void:
	var dir := Vector3(sin(angle), 0.0, cos(angle))
	var from := global_position + Vector3.UP * SHOT_HEIGHT + dir * RIM_RADIUS
	shoot(from, dir * speed, damage, 0.32, light)


func _shell_color() -> Color:
	return Color(0.35, 0.85, 0.95) if phase == 1 else Color(1.0, 0.55, 0.3)


func _set_eyes(g: float) -> void:
	for m in _eye_mats:
		m.emission_energy_multiplier = 0.3 + g * 3.0


func _add_crack_line() -> void:
	var m := MeshInstance3D.new()
	m.name = "Crack%d" % _shell.get_child_count()
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 1.1, 0.12)
	m.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.05, 0.15)
	m.material_override = mat
	var a := randf() * TAU
	m.position = Vector3(sin(a) * 1.55, 0.6, cos(a) * 1.55)
	m.rotation = Vector3(randf_range(-0.6, 0.6), a, randf_range(-0.5, 0.5))
	_shell.add_child(m)


func _build_body() -> void:
	# Body (lower cone, from the scene) spins; the shell dome and stripes ride on it.
	_shell = Node3D.new()
	_shell.name = "Shell"
	_shell.position = Vector3(0, 0.8, 0)
	body_mesh.add_child(_shell)
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = _shell_color()
	_shell_mat.roughness = 0.3
	_shell_mat.metallic = 0.3
	var dome := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 2.25
	cone.height = 1.5
	cone.radial_segments = 32
	dome.mesh = cone
	dome.material_override = _shell_mat
	dome.position = Vector3(0, 0.75, 0)
	_shell.add_child(dome)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(1.0, 0.95, 0.4)
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.35, 0.16, 0.6)
	for i in 6:   # rim stripes make the spin readable
		var s := MeshInstance3D.new()
		s.mesh = stripe
		s.material_override = stripe_mat
		var a := TAU * i / 6.0
		s.position = Vector3(sin(a) * 2.2, 0.05, cos(a) * 2.2)
		s.rotation.y = a
		_shell.add_child(s)
	var handle := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.18
	stick.bottom_radius = 0.28
	stick.height = 1.0
	handle.mesh = stick
	handle.material_override = stripe_mat
	handle.position = Vector3(0, 1.9, 0)
	_shell.add_child(handle)

	# Core: hidden under the shell, pops up when it cracks.
	_core = MeshInstance3D.new()
	_core.name = "Core"
	var ball := SphereMesh.new()
	ball.radius = 1.45
	ball.height = 2.9
	_core.mesh = ball
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(1.0, 0.35, 0.7)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.3, 0.65)
	_core_mat.emission_energy_multiplier = 2.0
	_core.material_override = _core_mat
	_core.position = Vector3(0, 2.6, 0)
	_core.visible = false
	visual.add_child(_core)

	# Face (doesn't spin): two cartoon eyes on the front of the dome.
	_face_node = Node3D.new()
	_face_node.name = "Face"
	visual.add_child(_face_node)
	var white := SphereMesh.new()
	white.radius = 0.38
	white.height = 0.76
	var pupil := SphereMesh.new()
	pupil.radius = 0.17
	pupil.height = 0.34
	var pupil_mat := StandardMaterial3D.new()
	pupil_mat.albedo_color = Color(0.08, 0.04, 0.12)
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = white
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(1, 1, 0.95)
		em.emission_enabled = true
		em.emission = Color(1.0, 0.85, 0.3)
		em.emission_energy_multiplier = 0.3
		e.material_override = em
		_eye_mats.append(em)
		e.position = Vector3(side * 0.55, 2.35, -1.55)
		_face_node.add_child(e)
		var p := MeshInstance3D.new()
		p.mesh = pupil
		p.material_override = pupil_mat
		p.position = Vector3(0, 0, -0.3)
		e.add_child(p)
