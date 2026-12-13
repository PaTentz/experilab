class_name Molto
extends BossBase
## MOLTO - the floor-is-lava boss. A squat volcano that never moves. It heats the
## arena floor in waves (tiles glow orange, then turn to lava): keep moving, or get
## up high - ramps, towers, pillars and covers never burn.
## Its rock crust shrugs off bullets (armor_mult). The way in: step on one of the
## steam VENTS around it, fly over the crater and SLAM down into it. That cracks the
## crust: it's stunned, the lava cools, and everything does full damage (the crater
## on top takes crater_multiplier). Landing on top without a slam = it burps you off.
##   Rings - alternating bands of lava around it   -> step from band to band
##   Sweep - a wall of lava rolls across the arena -> cross through the orange before it turns red, or get high
##   Flood - the whole floor except a few blue safe tiles -> safe tile, high ground or a vent
##   Spit  - fireball volleys at you (more often when you're up high)
## Phase 2 (half health): faster, two sweeps, more spit, and it spits during floods.

@export_group("Crust")
@export var armor_mult := 0.25             ## how much damage gets through MOLTO's rock crust (bullets, punches); 0.25 = 25%
@export var crater_multiplier := 2.5       ## while MOLTO is stunned: damage on the crater at the top (2.5 = two and a half times)
@export var crater_slam_damage := 350.0    ## damage for slamming into the crater
@export var burp_damage := 8.0             ## damage for standing on its hot top without slamming (it burps you off)
@export var burp_push := 12.0   ## how hard the burp throws you off
@export var armored_hint := true           ## shows "SLAM THE CRATER!" when you keep shooting the crust

@export_group("Vents")
@export var vent_distance := 11.0   ## how far the steam vents are from MOLTO, in metres
@export var vent_launch := 19.0            ## how hard a vent throws you up (m/s); the throw carries you over the crater
@export var vent_cooldown := 0.6   ## seconds before the same vent can throw you again

@export_group("Lava")
@export var lava_damage := 14.0   ## damage each time you touch lava
@export var lava_bounce := 10.0            ## touching lava makes you hop up at this speed (m/s), like stepping on something hot

@export_group("Rings")
@export var rings_warn := 1.4   ## seconds the ring bands glow orange before they turn to lava
@export var rings_hot := 2.6   ## seconds the ring bands stay lava
@export var rings_band := 2.0              ## how wide each ring band is, in floor tiles

@export_group("Sweep")
@export var sweep_warn := 0.9   ## seconds each row glows orange before it turns to lava
@export var sweep_hot := 0.6   ## seconds each row stays lava
@export var sweep_step := 0.4              ## seconds between rows as the sweep rolls across the floor

@export_group("Flood")
@export var flood_warn := 2.2   ## seconds the whole floor glows before it turns to lava
@export var flood_hot := 3.0   ## seconds the floor stays lava
@export var flood_safe_tiles := 5   ## how many blue safe tiles stay cool during a flood

@export_group("Spit")
@export var spit_windup := 0.6   ## seconds before MOLTO spits fireballs
@export var spit_volleys := 3   ## how many volleys it spits
@export var spit_shots := 3   ## how many fireballs in each volley
@export var spit_spread_deg := 9.0   ## how far apart the fireballs spread, in degrees
@export var spit_gap := 0.45   ## seconds between volleys
@export var spit_speed := 18.0   ## how fast fireballs fly, in m/s
@export var spit_damage := 10.0   ## damage of each fireball

const TOP := 4.0          ## crater height
const TOP_RADIUS := 2.4
const BASE_RADIUS := 4.0

var lava: LavaFloor
var vents: Array[Node3D] = []
var _vent_cd := 0.0
var _burp_cd := 0.0
var _armored_hits := 0
var _hint_cd := 0.0
var _slam_hit := false
var _floor_end := 0.0     ## when this floor attack's lava is all placed
var _launched_t := 9.0    ## seconds since a vent threw the player (for the slam hint)

var _crater: MeshInstance3D
var _crater_mat: StandardMaterial3D
var _cracks: Array[MeshInstance3D] = []
var _crack_mat: StandardMaterial3D
var _eye_mats: Array[StandardMaterial3D] = []
var _vent_mats: Array[StandardMaterial3D] = []
var _plumes: Array[MeshInstance3D] = []


func _setup() -> void:
	stationary = true
	stun_word = "CRUST CRACKED!"
	stun_message = "CRUST CRACKED — SHOOT IT! (crater = crit)"
	stars_height = TOP + 1.2
	pop_height = TOP + 3.0
	_build_body()
	lava = LavaFloor.new()
	lava.name = "Lava"
	add_child(lava)
	_build_vents()
	_bind_player.call_deferred()


func _bind_player() -> void:
	var p := _player()
	if p != null and not p.slammed.is_connected(_on_player_slammed):
		p.slammed.connect(_on_player_slammed)


func _register_attacks() -> void:
	_add_state(&"rings", _rings_enter, _floor_update)
	_add_state(&"sweep", _sweep_enter, _floor_update)
	_add_state(&"flood", _flood_enter, _floor_update)
	_add_state(&"spit", _spit_enter, _spit_update)


## Practice: a floor attack waits until the last one has cooled (there must be a way out).
func _practice_ready(attack: StringName) -> bool:
	return attack == &"spit" or lava == null or not lava.busy()


func _attack_weights(_dist: float) -> Dictionary:
	var w := {&"rings": 1.0, &"sweep": 1.0, &"flood": 0.8, &"spit": 0.7}
	if lava != null and lava.busy():   # never stack floor attacks: there must be a way out
		w = {&"spit": 1.0}
	var p := _player()
	if p != null and p.global_position.y > 2.0:
		w[&"spit"] = w.get(&"spit", 0.0) + 1.5   # camping up high gets you shot
	if phase == 2:
		w[&"spit"] = w.get(&"spit", 0.0) + 0.3
	return w


func _tick(delta: float) -> void:
	super(delta)
	if health.is_dead:
		return
	_hint_cd = maxf(_hint_cd - delta, 0.0)
	_vent_cd = maxf(_vent_cd - delta, 0.0)
	_burp_cd = maxf(_burp_cd - delta, 0.0)
	_launched_t += delta
	if lava != null:
		lava.damage = lava_damage
		lava.bounce = lava_bounce
	_animate(delta)
	_check_vents()
	_check_top()


# ---------------------------------------------------------------- floor attacks

func _rings_enter() -> void:
	_begin_attack(&"rings")
	var bt := lava.tile_at(global_position)
	var a: Array[Vector2i] = []
	var b: Array[Vector2i] = []
	for t in lava.all_tiles():
		var band := int(Vector2(t - bt).length() / rings_band) % 2
		(a if band == 0 else b).append(t)
	var warn := rings_warn / _speed()
	var hot := rings_hot / _speed()
	lava.heat(a, warn, hot)
	# B starts warning while A burns, and only goes hot a moment after A cools.
	var b_delay := warn + hot - warn * 0.45
	lava.heat(b, warn, hot, b_delay)
	_floor_end = b_delay + warn
	if phase == 2:   # and back again
		lava.heat(a, warn, hot * 0.7, b_delay + warn + hot - warn * 0.45)


func _sweep_enter() -> void:
	_begin_attack(&"sweep")
	_floor_end = _queue_sweep(randi() % 2, 0.0)
	if phase == 2:
		_floor_end = maxf(_floor_end, _queue_sweep(randi() % 2, 2.5 / _speed()))


## One wall of lava rolling across the arena toward the player. Returns when it's placed.
func _queue_sweep(axis: int, delay: float) -> float:
	var p := _player()
	var pt := lava.tile_at(p.global_position if p != null else Vector3.ZERO)
	var bt := lava.tile_at(global_position)
	var p_row := pt.x if axis == 0 else pt.y
	var b_row := bt.x if axis == 0 else bt.y
	var ascending := p_row >= b_row
	var step := sweep_step / _speed()
	var warn := sweep_warn / _speed()
	var last := 0.0
	for k in lava.grid:
		var row := k if ascending else lava.grid - 1 - k
		var tiles: Array[Vector2i] = []
		for j in lava.grid:
			tiles.append(Vector2i(row, j) if axis == 0 else Vector2i(j, row))
		last = delay + k * step
		lava.heat(tiles, warn, sweep_hot, last)
	return last + warn


func _flood_enter() -> void:
	_begin_attack(&"flood")
	var p := _player()
	var pt := lava.tile_at(p.global_position if p != null else Vector3.ZERO)
	var bt := lava.tile_at(global_position)
	var safe: Array[Vector2i] = []
	# One safe tile right next to you, so there's always a fair way out...
	var near: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var t: Vector2i = pt + Vector2i(dx, dy)
			if t != pt and t.x >= 0 and t.y >= 0 and t.x < lava.grid and t.y < lava.grid:
				near.append(t)
	safe.append(near.pick_random())
	# ...and a few more around the arena, not next to MOLTO.
	var tries := 0
	while safe.size() < flood_safe_tiles and tries < 200:
		tries += 1
		var t := Vector2i(randi() % lava.grid, randi() % lava.grid)
		if not safe.has(t) and (t - bt).length() > 2.5:
			safe.append(t)
	var hot_tiles: Array[Vector2i] = []
	for t in lava.all_tiles():
		if not safe.has(t):
			hot_tiles.append(t)
	var warn := flood_warn / _speed()
	lava.heat(hot_tiles, warn, flood_hot)
	Skies.flare(Color(1.0, 0.18, 0.04), warn)   # (the sky reddens as the floor heats: on top of the floor's own glow)
	lava.mark_safe(safe, warn + flood_hot)
	_floor_end = warn
	_step = 0


func _floor_update(delta: float) -> void:
	_t += delta
	_face(_flat_to_player(), delta, 2.0)
	_set_eyes(1.0 if fmod(_t * 4.0, 1.0) < 0.5 else 0.4)
	visual.position.y = absf(sin(_t * 25.0)) * 0.12 if _t < 0.6 else 0.0   # rumble
	if current_attack == &"flood" and phase == 2 and _step < 2 and _t >= _floor_end + float(_step) * 1.2:
		_spit_volley()
		_step += 1
	if _t >= _floor_end:
		visual.position.y = 0.0
		if current_attack != &"flood" or phase == 1 or _step >= 2:
			_go(&"recover")


# ---------------------------------------------------------------- spit

func _spit_enter() -> void:
	_begin_attack(&"spit")


func _spit_update(delta: float) -> void:
	_t += delta
	_face(_flat_to_player(), delta, 8.0)
	var windup := spit_windup / _speed()
	var volleys := spit_volleys + (1 if phase == 2 else 0)
	var gap := spit_gap / _speed()
	_set_eyes(clampf(_t / windup, 0.0, 1.0))
	if _step < volleys and _t >= windup + float(_step) * gap:
		_spit_volley()
		_step += 1
	if _step >= volleys and _t >= windup + float(volleys) * gap + 0.2:
		_go(&"recover")


func _spit_volley() -> void:
	var p := _player()
	if p == null:
		return
	var from := global_position + Vector3.UP * (TOP + 0.6)
	var aim := (p.global_position + Vector3.UP * 0.9 - from).normalized()
	for i in spit_shots:
		var off := (float(i) - float(spit_shots - 1) * 0.5) * deg_to_rad(spit_spread_deg)
		var dir := aim.rotated(Vector3.UP, off)
		shoot(from, dir * spit_speed, spit_damage, 0.45, i == 0).label = "molto spit"   # also fired during floods
	_pulse(Vector3(1.08, 0.9, 1.08))
	Fx.kill_burst(from, Color(1.0, 0.5, 0.1))


# ---------------------------------------------------------------- vents, top, slam

func _check_vents() -> void:
	if _vent_cd > 0.0:
		return
	var p := _player()
	if p == null:
		return
	for v in vents:
		var d := Vector2(p.global_position.x - v.global_position.x, p.global_position.z - v.global_position.z)
		if d.length() < 1.6 and p.global_position.y < v.global_position.y + 0.8:
			_launch_from(v, p)
			return


## Throw the player from a vent so they peak right over the crater.
func _launch_from(v: Node3D, p: Node3D) -> void:
	_vent_cd = vent_cooldown
	_launched_t = 0.0
	var g: float = p.gravity
	var t_peak := vent_launch / g
	var to := global_position - p.global_position
	to.y = 0.0
	var vel := to / t_peak + Vector3.UP * vent_launch
	p.launch(vel)
	cue.emit(&"vent")
	Fx.shockwave(v.global_position + Vector3.UP * 0.05, 2.5, Color(1.0, 0.9, 0.8))
	for i in 2:
		Fx.kill_burst(v.global_position + Vector3.UP * (0.5 + i), Color(0.95, 0.95, 1.0))
	_log("vent_launch")


func _on_top(p: Node3D) -> bool:
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z)
	var h := p.global_position.y - global_position.y
	return d.length() < TOP_RADIUS + 1.0 and h > TOP - 0.6 and h < TOP + 1.2


## Standing on the hot top (not stunned): it burps you off.
func _check_top() -> void:
	if stunned or _burp_cd > 0.0:
		return
	Combat.zone_cylinder(global_position, TOP_RADIUS + 1.0, global_position.y + TOP - 0.6, global_position.y + TOP + 1.2)
	var p := _player()
	if p == null or not p.is_on_floor() or not _on_top(p):
		return
	if p.slam.active():   # a slam landing resolves on the player's next tick: let it
		return
	_burp_cd = 0.8
	var out := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
	out = out.normalized() if out.length_squared() > 0.01 else Vector3.BACK
	p.take_hit(burp_damage, out, "molto burp")
	p.launch(out * burp_push + Vector3.UP * 9.0)
	cue.emit(&"burp")
	Fx.kill_burst(global_position + Vector3.UP * (TOP + 0.5), Color(1.0, 0.45, 0.1))
	if _launched_t < 3.0:
		pop_word("SLAM! (CTRL in the air)", Color(1.0, 0.85, 0.3))


func _on_player_slammed(_fall: float) -> void:
	var p := _player()
	if p == null or health.is_dead or not _on_top(p):
		return
	_slam_hit = true
	var r := take_hit(crater_slam_damage, global_position + Vector3.UP * TOP)
	_slam_hit = false
	_log("crater_slam", {"damage": r.damage})
	if r.killed:
		return
	Fx.hitstop(0.1)
	Fx.shake(0.6)
	if not stunned:
		_go(&"stunned")


func _damage_mult(at: Vector3, r: HitResult) -> float:
	if _slam_hit:
		r.crit = true
		return 1.0
	if stunned:
		r.crit = at.y - global_position.y >= TOP - 0.5
		return crater_multiplier if r.crit else 1.0
	r.armored = true
	_armored_hits += 1
	if armored_hint and _armored_hits >= 15 and _hint_cd <= 0.0:
		_armored_hits = 0
		_hint_cd = 7.0
		pop_word("SLAM THE CRATER! (use a vent)", Color(1.0, 0.75, 0.3))
	return armor_mult


func _on_stun_fx(on: bool) -> void:
	if on:   # crust cracks open: lava cools, the body glows
		if lava != null:
			lava.cool_all()
		for c in _cracks:
			c.visible = true
		_crater_mat.emission_energy_multiplier = 5.0
		for i in 4:
			Fx.kill_burst(global_position + Vector3(randf_range(-2.5, 2.5), randf_range(1.0, TOP), randf_range(-2.5, 2.5)), Color(1.0, 0.6, 0.2))
	else:
		for c in _cracks:
			c.visible = false
		_crack_mat.emission_energy_multiplier = 3.0


func _stun_tick(_delta: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 12.0)
	_crack_mat.emission_energy_multiplier = 2.5 + pulse * 3.0
	# Last second: it heats back up (get off the top!)
	if stun_time - _t < 1.0 and fmod(_t * 8.0, 1.0) < 0.5:
		_crack_mat.emission = Color(1.0, 0.2, 0.1)
	else:
		_crack_mat.emission = Color(1.0, 0.85, 0.3)


func _on_died(crit: bool) -> void:
	if lava != null:
		lava.cool_all()
	$CollisionLow.set_deferred("disabled", true)
	super(crit)


func _idle_anim(t: float) -> void:
	visual.position.y = 0.0 if t < 0.0 else sin(t * 2.0) * 0.06


func _on_leave_state() -> void:
	_set_eyes(0.0)
	visual.position.y = 0.0


func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 1.2, base + Vector3.UP * 3.2, 3.2]


## [center, radius] of the crater.
func get_weak_spot() -> Array:
	return [global_position + Vector3.UP * TOP, TOP_RADIUS]


# ---------------------------------------------------------------- visuals

func _animate(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if not stunned:
		_crater_mat.emission_energy_multiplier = 2.0 + sin(t * 3.0) * 0.5
	for i in _vent_mats.size():
		var armed := _vent_cd <= 0.0
		_vent_mats[i].emission_energy_multiplier = (1.2 + sin(t * 5.0 + i) * 0.6) if armed else 0.3
		_plumes[i].scale = Vector3(1.0 + sin(t * 4.0 + i) * 0.08, 0.85 + sin(t * 3.0 + i * 2.0) * 0.15, 1.0 + sin(t * 4.0 + i) * 0.08) if armed else Vector3(0.6, 0.3, 0.6)


func _set_eyes(g: float) -> void:
	for m in _eye_mats:
		m.emission_energy_multiplier = 0.3 + g * 3.0


func _build_body() -> void:
	# Body (rock cone) comes from the scene. Crater lava pool on top.
	_crater = MeshInstance3D.new()
	_crater.name = "Crater"
	var pool := CylinderMesh.new()
	pool.top_radius = TOP_RADIUS - 0.35
	pool.bottom_radius = TOP_RADIUS - 0.35
	pool.height = 0.12
	pool.radial_segments = 32
	_crater.mesh = pool
	_crater_mat = StandardMaterial3D.new()
	_crater_mat.albedo_color = Color(1.0, 0.45, 0.05)
	_crater_mat.emission_enabled = true
	_crater_mat.emission = Color(1.0, 0.45, 0.0)
	_crater_mat.emission_energy_multiplier = 2.0
	_crater.material_override = _crater_mat
	_crater.position = Vector3(0, TOP + 0.02, 0)
	visual.add_child(_crater)
	# Rim ring so the crater reads from the side.
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = TOP_RADIUS - 0.4
	torus.outer_radius = TOP_RADIUS + 0.05
	rim.mesh = torus
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(1.0, 0.5, 0.1)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(1.0, 0.45, 0.05)
	rim_mat.emission_energy_multiplier = 1.6
	rim.material_override = rim_mat
	rim.position = Vector3(0, TOP, 0)
	visual.add_child(rim)
	# Lava drips down the slope from the rim, so the hot top reads from the ground.
	var drip := BoxMesh.new()
	drip.size = Vector3(0.45, 1.6, 0.18)
	for i in 7:
		var dm := MeshInstance3D.new()
		dm.mesh = drip
		dm.material_override = rim_mat
		var a := TAU * i / 7.0 + 0.2
		var r := TOP_RADIUS + 0.33
		dm.position = Vector3(sin(a) * r, TOP - 0.7, cos(a) * r)
		dm.rotation.y = a
		dm.rotate_object_local(Vector3.RIGHT, -0.38)
		dm.scale.y = randf_range(0.6, 1.2)
		visual.add_child(dm)

	# Glowing cracks: shown while the crust is cracked (stunned).
	_crack_mat = StandardMaterial3D.new()
	_crack_mat.albedo_color = Color(1.0, 0.8, 0.3)
	_crack_mat.emission_enabled = true
	_crack_mat.emission = Color(1.0, 0.85, 0.3)
	_crack_mat.emission_energy_multiplier = 3.0
	var bar := BoxMesh.new()
	bar.size = Vector3(0.22, 2.6, 0.22)
	for i in 8:
		var c := MeshInstance3D.new()
		c.mesh = bar
		c.material_override = _crack_mat
		var a := TAU * i / 8.0 + 0.3
		var r := (BASE_RADIUS + TOP_RADIUS) * 0.5 + 0.05
		c.position = Vector3(sin(a) * r, 2.0, cos(a) * r)
		c.rotation = Vector3(0.0, a, 0.0)
		c.rotate_object_local(Vector3.RIGHT, -0.38)   # lean with the slope
		c.rotate_object_local(Vector3.FORWARD, randf_range(-0.4, 0.4))
		c.visible = false
		visual.add_child(c)
		_cracks.append(c)

	# Face: two angry eyes on the front slope.
	var white := SphereMesh.new()
	white.radius = 0.42
	white.height = 0.84
	var pupil := SphereMesh.new()
	pupil.radius = 0.19
	pupil.height = 0.38
	var pupil_mat := StandardMaterial3D.new()
	pupil_mat.albedo_color = Color(0.08, 0.03, 0.03)
	var brow := BoxMesh.new()
	brow.size = Vector3(0.9, 0.18, 0.2)
	var brow_mat := StandardMaterial3D.new()
	brow_mat.albedo_color = Color(0.15, 0.07, 0.07)
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = white
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(1, 0.95, 0.85)
		em.emission_enabled = true
		em.emission = Color(1.0, 0.6, 0.2)
		em.emission_energy_multiplier = 0.3
		e.material_override = em
		_eye_mats.append(em)
		e.position = Vector3(side * 0.75, 2.6, -3.0)
		visual.add_child(e)
		var pp := MeshInstance3D.new()
		pp.mesh = pupil
		pp.material_override = pupil_mat
		pp.position = Vector3(0, -0.05, -0.32)
		e.add_child(pp)
		var b := MeshInstance3D.new()
		b.mesh = brow
		b.material_override = brow_mat
		b.position = Vector3(side * 0.7, 3.15, -2.85)
		b.rotation.z = side * 0.35   # angry slant
		visual.add_child(b)


func _build_vents() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 1.1
	ring.outer_radius = 1.5
	var disk := CylinderMesh.new()
	disk.top_radius = 1.15
	disk.bottom_radius = 1.15
	disk.height = 0.08
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.3, 0.22, 0.25)
	# Three vents (front, back-left, back-right): never two facing each other, so an
	# overshoot doesn't land you on the opposite vent and throw you straight back.
	for i in 3:
		var a := TAU * i / 3.0
		var v := Node3D.new()
		v.name = "Vent%d" % i
		v.top_level = true
		add_child(v)
		v.global_position = global_position + Vector3(sin(a), 0.0, cos(a)) * vent_distance
		var rm := MeshInstance3D.new()
		rm.mesh = ring
		rm.material_override = ring_mat
		rm.position.y = 0.1
		v.add_child(rm)
		var dm := MeshInstance3D.new()
		dm.mesh = disk
		var vm := StandardMaterial3D.new()
		vm.albedo_color = Color(0.85, 0.95, 1.0)
		vm.emission_enabled = true
		vm.emission = Color(0.7, 0.9, 1.0)
		vm.emission_energy_multiplier = 1.2
		dm.material_override = vm
		dm.position.y = 0.06
		v.add_child(dm)
		_vent_mats.append(vm)
		var arrow := MeshInstance3D.new()   # little chevron pointing at MOLTO
		var pr := PrismMesh.new()
		pr.size = Vector3(0.8, 0.6, 0.06)
		arrow.mesh = pr
		arrow.material_override = vm
		arrow.position = Vector3(0, 0.12, 0)
		arrow.rotation = Vector3(-PI * 0.5, a, 0.0)
		v.add_child(arrow)
		var plume := MeshInstance3D.new()   # steam column: "step here"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.3
		cyl.bottom_radius = 0.9
		cyl.height = 3.5
		plume.mesh = cyl
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(1, 1, 1, 0.22)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		plume.material_override = pm
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.position.y = 1.75
		v.add_child(plume)
		_plumes.append(plume)
		vents.append(v)
