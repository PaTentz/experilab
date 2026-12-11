class_name Murmur
extends BossBase
## MURMUR - the flock. A swarm of dark glass shards round a bright core, building itself
## into one shape after another. Each shape has its own answer, and it watches what you use:
##   SHELL  - a closed seed of armour plates (blue). Plates shrug off almost everything;
##            the SNIPER cracks one per shot (so does a full rail charge), a parried gold shard breaks one
##            outright. Where a plate is gone, every weapon hits the core. All plates gone:
##            it's OPEN. Attacks: quake (rises, red disc, slams: jump the ring), barrage
##            (a fan of shards; the gold ones can be parried back).
##   SWARM  - the shards fly free (green). The core hides in the flock (hits barely land);
##            kill the shards: each one takes a chunk of its health, and PELLETS SHRED THEM.
##            Thin the flock enough and the core drops, OPEN. Attacks: dive (a few shards
##            glow hot and dive at you), engulf (the flock closes round you: get out).
##   BLADE  - a tall figure with two blade arms (red). Guns glance off its front; from
##            behind they land. Its strikes flash white just before they land: hit it then
##            with a sword cut or a punch to COUNTER and it staggers, OPEN. Attacks: cleave,
##            flurry (the last strike flashes), rush (dashes at you; counter at impact).
##   Reading - it keeps count of what hurts it (the last ~20 s). It picks its next shape
##            away from your favourite weapon's answer, and if one weapon does most of your
##            damage it ADAPTS: that weapon does half damage for a while.
## Phase 2 (2/3 health): faster, shorter shapes, and the arena's outer floor falls into the
## lava. Phase 3 (1/3): faster again, half the middle ring falls, and shards guard it in
## every shape, diving at you between its attacks.
## Souls rules for this fight, like PIQUE (the same heals); drinking one in front of it
## gets you attacked.

@export_group("Shapes")
@export_range(1.0, 2.0, 0.05) var size := 1.4   ## how big it is: its shapes, its hitbox and its reach on screen grow with it. Bigger = easier to hit and read from afar. Takes effect on the next fight
@export var stance_time := 14.0   ## how long it holds a shape in phase 1 before it changes, in seconds (breaking it open changes it sooner)
@export var stance_time_p2 := 11.0   ## ...in phase 2
@export var stance_time_p3 := 8.0   ## ...in phase 3
@export var reform_time := 1.1   ## seconds it takes to rebuild into the next shape (it can't attack meanwhile; hits still land)
@export var open_mult := 1.5   ## while it's OPEN (shell broken, core dropped, countered) everything does this many times its damage
@export var phase3_at := 0.33   ## phase 3 starts when its health drops to this share (0.33 = a third)
@export var phase3_speed := 1.55   ## in phase 3, wind-ups and pauses are this much faster

@export_group("Shell")
@export_range(2, 8) var plates := 8   ## armour plates on the shell
@export var plate_hp := 48.0   ## how much a plate takes before it breaks (a sniper shot does 50, a full rail shot 60)
@export var rail_plate_mult := 1.0   ## sniper and rail shots do this share of their damage to a plate
@export var other_plate_mult := 0.07   ## rifle, shotgun, cuts and punches do this share to a plate (they glance off)
@export var plate_break_damage := 117.0   ## breaking a plate hurts the core this much
@export var shell_open_time := 3.2   ## seconds it stays OPEN after its last plate breaks
@export var quake_windup := 0.9   ## seconds it rises before slamming down (the red disc shows where)
@export var quake_damage := 28.0   ## damage where it lands
@export var quake_radius := 4.0   ## the landing hits within this many metres
@export var quake_ring_damage := 18.0   ## the ring the landing sends out (jump it)
@export var barrage_count := 5   ## shards in one barrage fan
@export var barrage_damage := 14.0   ## damage of one barrage shard
@export var barrage_speed := 18.0   ## how fast barrage shards fly, in m/s

@export_group("Swarm")
@export_range(8, 40) var swarm_shards := 26   ## shards flying free in phase 1 (more later)
@export_range(8, 40) var swarm_shards_late := 32   ## ...in phases 2 and 3
@export var shard_hp := 11.0   ## a shard's health (a rifle bullet does 10, a shotgun pellet 6 x pellet_mult)
@export var pellet_mult := 2.0   ## shotgun pellets do this many times their damage to shards (one or two pellets each)
@export var shard_share := 25.0   ## killing a shard takes this much from its health
@export var shroud_mult := 0.15   ## hits on the core while the flock hides it do this share
@export var expose_at := 0.35   ## the core drops OPEN once this share of the flock is left
@export var exposed_time := 2.8   ## seconds the core lies OPEN
@export var dive_group := 5   ## shards in one dive
@export var dive_windup := 0.6   ## seconds diving shards glow hot first
@export var dive_damage := 14.0   ## damage of a diving shard that hits you
@export var touch_damage := 5.0   ## damage of flying into a drifting shard
@export var shard_speed := 16.0   ## how fast shards fly to their places in the flock, in m/s
@export var shard_dive_speed := 24.0   ## how fast a diving shard comes at you, in m/s (more = harder to dodge)
@export var engulf_windup := 0.8   ## seconds the flock gathers before closing round you
@export var engulf_time := 2.4   ## seconds the flock takes to close in (get out before it does)

@export_group("Blade")
@export var blade_speed := 8.0   ## how fast the blade figure closes in, in m/s
@export var guard_mult := 0.25   ## guns hitting its front do this share (from behind: full)
@export var counter_window := 0.3   ## seconds before a strike lands when a cut or punch counters it (the blade flashes white)
@export var counter_stun := 2.2   ## seconds it stays OPEN after a counter
@export var cleave_windup := 0.6   ## seconds it raises its blade before a cleave
@export var cleave_damage := 30.0   ## damage of a cleave
@export var cleave_reach := 6.0   ## a cleave reaches this many metres, in a wide arc in front
@export var flurry_hits := 3   ## strikes in a flurry in phase 1 (one more each phase)
@export var flurry_damage := 16.0   ## damage of each flurry strike
@export var rush_windup := 0.5   ## seconds it crouches before rushing at you
@export var rush_speed := 26.0   ## how fast it rushes, in m/s
@export var rush_damage := 28.0   ## damage if the rush's thrust hits you

@export_group("Reading you")
@export var habit_window := 20.0   ## it remembers roughly this many seconds of what hurt it
@export_range(0.3, 1.0) var adapt_share := 0.6   ## if one weapon did this share of your recent damage, it adapts to it
@export var adapt_min := 900.0   ## ...once you've done at least this much damage recently
@export var adapt_mult := 0.5   ## an adapted-to weapon does this share of its damage
@export var adapt_time := 10.0   ## how long an adaptation lasts, in seconds

@export_group("Phase 3")
@export_range(0, 16) var escorts := 8   ## shards guarding it in its shell and blade shapes in phase 3 (they dive at you)
@export var escort_dive_every := 4.0   ## seconds between escort dives

@export_group("Fight")
@export var souls_rules_fight := true   ## turn on Souls rules for you during this fight (no regen, the same heals as PIQUE)
@export var punish_heals := true   ## drinking a heal in front of it makes it attack right away
@export var camp_height := 4.5   ## you standing this many metres above the floor...
@export var camp_time := 4.0   ## ...for this many seconds: it sends shards up after you

const CORE_Y := 3.0
const PLATE_R := 2.45      ## plates sit this far out from the core (just outside the shards)
const SHARDS := 40
## The long guns: what cracks the shell (MURMUR counts them as one, "long").
const LONG_GUNS := ["sniper", "rail"]
const ANSWER := {&"shell": "long", &"swarm": "shotgun", &"blade": "melee"}
const STANCE_COLOR := {&"shell": Color(0.55, 0.82, 1.0), &"swarm": Color(0.55, 1.0, 0.35), &"blade": Color(1.0, 0.22, 0.32)}
const CORE_COLOR := Color(1.0, 0.4, 0.85)
const ARENA_R := 25.0

var stance: StringName = &"shell"
var melee_incoming := false   ## the hit being taken is a cut or a punch (drones set it too)
var parry_incoming := false
var habit := {"rifle": 0.0, "shotgun": 0.0, "long": 0.0, "melee": 0.0, "parry": 0.0, "other": 0.0}
var adapted := ""            ## the weapon it's adapted to right now ("" = none)
var _long_name := "sniper"   ## the long gun that last hit it (what "long" is called on screen)
var adapt_left := 0.0
var drones: Array[MurmurDrone] = []
var counters := 0            ## (tests, recording)
var plates_broken := 0       ## this fight (tests)
var stances_seen: Array[StringName] = []   ## (tests)

var _plate_hp: Array[float] = []
var _plate_nodes: Array[Node3D] = []
var _plate_dirs: Array[Vector3] = []
var _stance_t := 0.0
var _next: StringName = &""
var _force_reform := false
var _exposed := false
var _counter_open := false
var _swarm_total := 0
var _camp_t := 0.0
var _escort_t := 0.0
var _touch_cd := 0.0
var _target := Vector3.ZERO
var _from := Vector3.ZERO
var _hits_left := 0
var _hit_done := false
var _floor_y := 0.0

# Looks
var _shards: MultiMeshInstance3D
var _shard_pos: Array[Vector3] = []
var _shard_basis: Array[Basis] = []
var _shard_delay: Array[float] = []
var _shard_body_mat: StandardMaterial3D
var _shard_edge_mat: StandardMaterial3D
var _core_light: OmniLight3D
var _rings: Array[MeshInstance3D] = []
var _blades: Array[MeshInstance3D] = []   ## the glowing edges of the blade arms (right, left)
var _blade_mat: StandardMaterial3D
var _blade_dir := [Vector3(0.35, -0.55, -0.75), Vector3(-0.35, -0.55, -0.75)]   ## local, right / left arm
var _eye: MeshInstance3D
var _disc: MeshInstance3D
var _glow := 1.0
var _form_mix := 1.0           ## 0 = shards in flight between shapes, 1 = settled
var _bob := 0.0

static var _shard_mesh_cache: ArrayMesh


# ---------------------------------------------------------------- set up

func _setup() -> void:
	stun_message = "OPEN — HIT IT!"
	stun_word = "OPEN!"
	stars_height = 5.6
	pop_height = 7.4
	collision_mask = 0   # it flies: it moves where it means to
	var col := get_node("CollisionShape3D") as CollisionShape3D
	col.shape = (col.shape as CapsuleShape3D).duplicate()
	visual.scale = _rest_scale * size
	_rest_scale = visual.scale
	stars_height *= size
	pop_height *= size
	for i in plates:
		_plate_hp.append(plate_hp)
	_plate_dirs = _make_plate_dirs()
	_build_looks()
	_set_shape_collision()
	stances_seen.append(stance)


func _register_attacks() -> void:
	_add_state(&"reform", _reform_enter, _reform_update)
	_add_state(&"quake", _quake_enter, _quake_update)
	_add_state(&"barrage", _barrage_enter, _barrage_update)
	_add_state(&"dive", _dive_enter, _dive_update)
	_add_state(&"engulf", _engulf_enter, _engulf_update)
	_add_state(&"cleave", _cleave_enter, _cleave_update)
	_add_state(&"flurry", _flurry_enter, _flurry_update)
	_add_state(&"rush", _rush_enter, _rush_update)


func _attack_weights(dist: float) -> Dictionary:
	match stance:
		&"shell":
			return {&"quake": 2.0 if dist < 16.0 else 1.0, &"barrage": 1.5 if dist < 16.0 else 3.0}
		&"swarm":
			return {&"dive": 2.5, &"engulf": 1.5 if dist < 14.0 else 0.6}
		_:
			return {&"cleave": 2.5 if dist < 7.0 else 0.5, &"flurry": 2.0 if dist < 7.0 else 0.3, &"rush": 0.8 if dist < 7.0 else 3.0}


func _practice_ready(attack: StringName) -> bool:
	return attack == &"reform" or _stance_of(attack) == stance


func _stance_of(attack: StringName) -> StringName:
	if attack in [&"quake", &"barrage"]:
		return &"shell"
	if attack in [&"dive", &"engulf"]:
		return &"swarm"
	return &"blade"


func _on_leave_state() -> void:
	_counter_open = false
	_hit_done = false
	if _disc != null:
		_disc.visible = false
	_blade_dir = [Vector3(0.35, -0.55, -0.75), Vector3(-0.35, -0.55, -0.75)]


func _speed() -> float:
	if phase == 3:
		return phase3_speed
	return phase2_speed if phase == 2 else 1.0


func player_node() -> Node3D:
	return _player()


func glow_color() -> Color:
	return STANCE_COLOR[stance]


# ---------------------------------------------------------------- frame

func _tick(delta: float) -> void:
	if health.is_dead:
		_tick_looks(delta)
		return
	_touch_cd -= delta
	_decay_habit(delta)
	if active and state_name() not in [&"stunned", &"reform", &"idle"]:
		_stance_t += delta
	_hsm.update(delta)
	_keep_in_arena()
	move_and_slide()
	_tick_drones(delta)
	_tick_escorts(delta)
	_tick_camping(delta)
	_tick_looks(delta)


func _keep_in_arena() -> void:
	var flat := Vector2(global_position.x + velocity.x * 0.02, global_position.z + velocity.z * 0.02)
	if flat.length() > ARENA_R:
		var out := Vector3(flat.x, 0.0, flat.y).normalized()
		var v_out := velocity.dot(out)
		if v_out > 0.0:
			velocity -= out * v_out
	if global_position.y < -0.5 and velocity.y < 0.0:
		velocity.y = 0.0


## The height it stands on: the floor, or the height you're at if you're up on a lip.
func _ground_y() -> float:
	var p := _player()
	if p != null and p.is_on_floor():
		_floor_y = maxf(p.global_position.y, 0.0)
	return _floor_y


# ---------------------------------------------------------------- recover: per shape

func _recover_update(delta: float) -> void:
	_t += delta
	var p := _player()
	var to := _flat_to_player()
	var dist := to.length()
	_face(to, delta, 4.0)
	_bob += delta
	match stance:
		&"shell":
			var want := Vector3.ZERO
			if dist > 14.0:
				want = to.normalized()
			elif dist < 9.0:
				want = -to.normalized()
			_steer(want * 4.0 * _speed(), _ground_y() + sin(_bob * 1.3) * 0.3, delta)
		&"swarm":
			var around := Vector3(sin(_bob * 0.7), 0.0, cos(_bob * 0.7)) * 9.0
			var aim := (p.global_position if p != null else Vector3.ZERO) + around
			var d := aim - global_position
			d.y = 0.0
			_steer(d.limit_length(9.0) * 1.2, (p.global_position.y if p != null else 0.0) + 1.5, delta)
		_:
			var want := Vector3.ZERO
			if dist > 5.0:
				want = to.normalized()
			elif dist < 3.0:
				want = -to.normalized()
			want += to.normalized().cross(Vector3.UP) * sin(_bob * 1.1) * 0.5
			_steer(want * blade_speed * _speed(), _ground_y(), delta)
	if not active:
		_go(&"idle")
		return
	if p != null and punish_heals and p.is_using_item() and _t > 0.15:
		_log("heal_punished")
		_go({&"shell": &"barrage", &"swarm": &"dive", &"blade": &"rush"}[stance])
		return
	var hold := stance_time_p3 if phase == 3 else (stance_time_p2 if phase == 2 else stance_time)
	if _force_reform or (_stance_t >= hold and practice_name() == &""):
		_go(&"reform")
		return
	if _t >= recover_time / _speed():
		_go(_pick_attack(dist))


## Fly with this flat velocity toward height y (it hovers; nothing pushes it).
func _steer(flat_v: Vector3, y: float, delta: float) -> void:
	var k := 1.0 - exp(-6.0 * delta)
	velocity.x = lerpf(velocity.x, flat_v.x, k)
	velocity.z = lerpf(velocity.z, flat_v.z, k)
	velocity.y = clampf((y - global_position.y) * 4.0, -14.0, 14.0)


# ---------------------------------------------------------------- reform: the next shape

func _reform_enter() -> void:
	_begin_attack(&"reform")
	_force_reform = false
	_next = _choose_next()
	cue.emit(&"spin_up")
	pop_word(String(_next).to_upper(), STANCE_COLOR[_next])
	if stance == &"swarm":
		_end_swarm()
	_form_mix = 0.0
	for i in SHARDS:
		_shard_delay[i] = randf() * 0.35


func _reform_update(delta: float) -> void:
	_t += delta
	velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	var k := clampf(_t / (reform_time / _speed()), 0.0, 1.0)
	_glow = 1.0 + 2.0 * sin(k * PI)
	if k >= 1.0:
		_set_stance(_next)
		_go(&"recover")


## Away from your favourite weapon's answer, never the same shape twice.
func _choose_next() -> StringName:
	var shares := habit_shares()
	var w := {}
	var total := 0.0
	for s: StringName in [&"shell", &"swarm", &"blade"]:
		if s == stance:
			continue
		w[s] = 0.25 + (1.0 - float(shares.get(ANSWER[s], 0.0)))
		total += float(w[s])
	var roll := randf() * total
	for s: StringName in w:
		roll -= float(w[s])
		if roll <= 0.0:
			return s
	return w.keys()[0]


func _set_stance(s: StringName) -> void:
	stance = s
	_stance_t = 0.0
	_exposed = false
	stances_seen.append(s)
	_log("murmur_shape", {"shape": String(s), "phase": phase})
	if s == &"shell":
		plates_reset()
	elif s == &"swarm":
		_start_swarm()
	_set_shape_collision()
	if phase == 3 and s != &"swarm":
		_spawn_escorts()


func plates_reset() -> void:
	for i in _plate_hp.size():
		_plate_hp[i] = plate_hp
		_plate_nodes[i].visible = true
		_plate_nodes[i].scale = Vector3.ONE
		_plate_seam(i).emission = STANCE_COLOR[&"shell"]


# ---------------------------------------------------------------- SHELL: plates, quake, barrage

func _quake_enter() -> void:
	_begin_attack(&"quake")
	var p := _player()
	_target = p.global_position if p != null else global_position
	_target.y = maxf(_target.y, 0.0)
	_from = global_position
	_disc.visible = true
	_disc.global_position = _target + Vector3.UP * 0.05


func _quake_update(delta: float) -> void:
	_t += delta
	var up := quake_windup / _speed()
	match _step:
		0:   # rise above the disc
			var k := clampf(_t / up, 0.0, 1.0)
			var at := _from.lerp(_target, k * 0.85) + Vector3.UP * (7.0 * sin(k * PI * 0.5))
			velocity = (at - global_position) / maxf(delta, 0.001)
			if k >= 1.0:
				_step = 1
				_t = 0.0
		1:   # slam
			velocity = (_target - global_position) / 0.18
			if _t >= 0.18:
				velocity = Vector3.ZERO
				_quake_land()
				_step = 2
				_t = 0.0
		2:
			velocity = Vector3.ZERO
			if _t >= 0.7 / _speed():
				_go(&"recover")


func _quake_land() -> void:
	_disc.visible = false
	cue.emit(&"boss_land")
	Fx.shake(0.6)
	Fx.shockwave(global_position + Vector3.UP * 0.05, quake_radius, STANCE_COLOR[&"shell"])
	Combat.zone_sphere(global_position, quake_radius, Combat.ZONE_HOLD)
	_pulse(Vector3(1.2, 0.75, 1.2))
	var p := _player()
	if p != null and p.global_position.distance_to(global_position) < quake_radius:
		var away := p.global_position - global_position
		away.y = 0.0
		_hurt(quake_damage, away.normalized(), "murmur quake")
		p.launch(away.normalized() * 9.0 + Vector3.UP * 6.0)
	var r := ShockRing.new()
	r.speed = 17.0 * _speed()
	r.height = 0.6
	r.damage = quake_ring_damage
	r.max_radius = 30.0
	r.radius = 1.5
	r.color = STANCE_COLOR[&"shell"]
	r.label = "murmur ring"
	get_tree().current_scene.add_child(r)
	r.global_position = global_position + Vector3.UP * 0.02


func _barrage_enter() -> void:
	_begin_attack(&"barrage")
	_hits_left = 2 if phase >= 2 else 1


func _barrage_update(delta: float) -> void:
	_t += delta
	velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	_face(_flat_to_player(), delta, 8.0)
	_glow = 1.0 + 2.0 * clampf(_t / (0.6 / _speed()), 0.0, 1.0)
	if _t >= 0.6 / _speed():
		_fire_fan()
		_hits_left -= 1
		_t = 0.0
		if _hits_left <= 0:
			_go(&"recover")


func _fire_fan() -> void:
	var p := _player()
	if p == null:
		return
	var from := global_position + Vector3.UP * core_y()
	var aim: Vector3 = (p.global_position + Vector3.UP * 1.0 + p.velocity * 0.25 - from).normalized()
	var n := barrage_count
	for i in n:
		var a := (float(i) - (n - 1) * 0.5) * 0.16
		var dir := aim.rotated(Vector3.UP, a)
		var gold := i % 3 == 1
		var s := shoot(from + dir * 2.2, dir * barrage_speed * (0.8 if gold else 1.0), barrage_damage, 0.45 if gold else 0.35, i == n / 2, gold)
		s.label = "murmur barrage"


## A hit on the shell: the plate on that side takes it (a long gun: full, a parried shard: breaks
## it), or the core if that plate is gone.
func _hit_plate(i: int, amount: float, tool: String, at: Vector3) -> HitResult:
	var r := HitResult.new()
	var d := amount * (rail_plate_mult if tool == "long" else other_plate_mult)
	if tool == "parry":
		d = _plate_hp[i]
	r.armored = tool != "long" and tool != "parry"
	_plate_hp[i] -= d
	r.damage = d
	Fx.damage_number(at, d, false, 0.8)
	var seam := _plate_seam(i)
	seam.emission = STANCE_COLOR[&"shell"].lerp(Color(1.0, 0.5, 0.1), 1.0 - clampf(_plate_hp[i] / plate_hp, 0.0, 1.0))
	var n := _plate_nodes[i]
	n.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.06
	if _plate_hp[i] <= 0.0:
		_break_plate(i, at)
		r.killed = health.is_dead
	return r


func _break_plate(i: int, at: Vector3) -> void:
	_plate_hp[i] = 0.0
	plates_broken += 1
	var n := _plate_nodes[i]
	n.visible = false
	Fx.kill_burst(n.global_position, STANCE_COLOR[&"shell"])
	Fx.shake(0.25)
	cue.emit(&"crack")
	_log("murmur_plate", {"left": plates_left()})
	health.take_damage(plate_break_damage, at, true)
	_check_phase()
	if plates_left() == 0 and not health.is_dead:
		pop_word("SHELL BROKEN", STANCE_COLOR[&"shell"])
		_open_up(shell_open_time)


func plates_left() -> int:
	return _plate_hp.filter(func(h: float) -> bool: return h > 0.0).size()


func _plate_at(at: Vector3) -> int:
	var local := (global_basis.inverse() * (at - global_position)) - Vector3.UP * core_y()
	var best := -1
	var best_dot := -2.0
	for i in _plate_dirs.size():
		var d := _plate_dirs[i].dot(local.normalized())
		if d > best_dot:
			best_dot = d
			best = i
	return best


# ---------------------------------------------------------------- SWARM: free shards

func _start_swarm() -> void:
	var n := swarm_shards_late if phase >= 2 else swarm_shards
	_swarm_total = n
	for i in n:
		var d := _new_drone(_shard_pos[i % SHARDS])
		d.slot = _swarm_slot(i, n)
	_shards.visible = false


## The flock's shape: points on a loose, slowly turning torus round the core.
func _swarm_slot(i: int, n: int) -> Vector3:
	var a := TAU * i / n
	var b := TAU * fmod(i * 0.618, 1.0)
	var r := 3.2 + 1.2 * cos(b)
	return Vector3(cos(a) * r, sin(b) * 1.6, sin(a) * r)


func _new_drone(at: Vector3) -> MurmurDrone:
	var d := MurmurDrone.new()
	d.murmur = self
	d.hp = shard_hp
	d.max_hp = shard_hp
	get_tree().current_scene.add_child(d)
	d.global_position = at
	drones.append(d)
	return d


func _end_swarm() -> void:
	var live := swarm_drones()
	for i in SHARDS:
		_shard_pos[i] = live[i].global_position if i < live.size() else global_position + Vector3.UP * core_y()
	for d in live:
		if not d.get_meta("escort", false):
			drones.erase(d)
			d.queue_free()
	_shards.visible = true


func swarm_drones() -> Array[MurmurDrone]:
	var out: Array[MurmurDrone] = []
	for d in drones:
		if is_instance_valid(d) and not d.dead and not d.get_meta("escort", false):
			out.append(d)
	return out


func _tick_drones(delta: float) -> void:
	drones.assign(drones.filter(func(d: MurmurDrone) -> bool: return is_instance_valid(d) and not d.dead))
	var core := global_position + Vector3.UP * core_y()
	var t := Time.get_ticks_msec() * 0.001
	var engulf := state_name() == &"engulf" and _step == 1
	var close := clampf(_t / (engulf_time / _speed()), 0.0, 1.0) if engulf else 0.0
	var spin := Basis(Vector3.UP, t * 0.9) * Basis(Vector3.RIGHT, sin(t * 0.5) * 0.5)
	for d in drones:
		if d.get_meta("escort", false):
			continue
		var target: Vector3
		if _exposed:
			target = core + d.slot.normalized() * 11.0 + Vector3.UP * 4.0   # scattered: the core is alone
		elif engulf:
			var flat := Vector3(d.slot.x, 0.0, d.slot.z).normalized()
			target = _target + flat * lerpf(6.0, 1.0, close) + Vector3.UP * (1.0 + d.slot.y * 0.5)
		else:
			target = core + spin * d.slot * size
		d.fly(target, delta, _speed())


func drone_hit(d: MurmurDrone, amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if d.dead or health.is_dead:
		return r
	var tool := _tool()
	_note(tool, amount)
	var m := pellet_mult if tool == "shotgun" else 1.0
	if tool == adapted:
		m *= adapt_mult
	r.damage = amount * m
	d.hp -= r.damage
	d.flash()
	if d.hp <= 0.0:
		r.killed = true
		drones.erase(d)
		d.die()
		health.take_damage(shard_share, at, false)
		_check_phase()
		if stance == &"swarm" and not _exposed and not health.is_dead \
				and swarm_drones().size() <= int(ceil(_swarm_total * expose_at)):
			_expose()
	else:
		Fx.damage_number(at, r.damage, false, 0.7)
	return r


func _expose() -> void:
	_exposed = true
	pop_word("CORE EXPOSED", CORE_COLOR)
	_log("murmur_exposed")
	_open_up(exposed_time)


func _dive_enter() -> void:
	_begin_attack(&"dive")
	_hits_left = phase   # waves: 1, 2, 3
	_pick_divers()


func _pick_divers() -> void:
	var p := _player()
	if p == null:
		return
	var live := swarm_drones()
	live.sort_custom(func(a: MurmurDrone, b: MurmurDrone) -> bool:
		return a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position))
	for i in mini(dive_group, live.size()):
		live[i].set_meta("diver", true)
		live[i].heat = 1.0


func _dive_update(delta: float) -> void:
	_t += delta
	velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * delta))
	var p := _player()
	var divers := swarm_drones().filter(func(d: MurmurDrone) -> bool: return d.get_meta("diver", false))
	for d: MurmurDrone in divers:
		d.heat = 1.0
	if _t >= dive_windup / _speed() and p != null:
		for d: MurmurDrone in divers:
			d.set_meta("diver", false)
			d.start_dive(p.global_position + Vector3.UP * 1.0 + p.velocity * 0.2, 1.1)
			Fx.tracer(d.global_position, p.global_position + Vector3.UP, Color(1.0, 0.5, 0.2), 2.0, 0.15)
		cue.emit(&"boss_shot")
		_hits_left -= 1
		_t = 0.0
		if _hits_left <= 0 or swarm_drones().is_empty():
			_go(&"recover")
		else:
			_pick_divers()


func _engulf_enter() -> void:
	_begin_attack(&"engulf")
	_step = 0
	for d in swarm_drones():
		d.heat = 0.6


func _engulf_update(delta: float) -> void:
	_t += delta
	var p := _player()
	velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * delta))
	match _step:
		0:
			_glow = 1.0 + 2.0 * clampf(_t / engulf_windup, 0.0, 1.0)
			if _t >= engulf_windup / _speed():
				_step = 1
				_t = 0.0
				_target = p.global_position if p != null else global_position
				cue.emit(&"rumble")
		1:   # the flock closes on where you stood
			Combat.zone_cylinder(_target, lerpf(6.0, 1.0, clampf(_t / (engulf_time / _speed()), 0.0, 1.0)), _target.y, _target.y + 2.5)
			if _t >= engulf_time / _speed():
				_go(&"recover")


## A drifting shard brushing you: at most one sting every 0.3 s, however many touch you.
func can_touch() -> bool:
	if _touch_cd > 0.0:
		return false
	_touch_cd = 0.3
	return true


# ---------------------------------------------------------------- BLADE: strikes and counters

func _cleave_enter() -> void:
	_begin_attack(&"cleave")


func _cleave_update(delta: float) -> void:
	_t += delta
	var up := cleave_windup / _speed()
	match _step:
		0:   # step in, blade raised back
			_face(_flat_to_player(), delta, 7.0)
			var to := _flat_to_player()
			_steer(to.normalized() * (blade_speed * 0.6 if to.length() > 3.5 else 0.0), _ground_y(), delta)
			var k := clampf(_t / up, 0.0, 1.0)
			_blade_dir[0] = Vector3(0.35, -0.55, -0.75).lerp(Vector3(0.9, 0.35, 0.4), k).normalized()
			_window(up - _t)
			if _t >= up:
				_step = 1
				_t = 0.0
				_hit_done = false
				cue.emit(&"slash")
		1:   # the sweep, right to left
			velocity = Vector3.ZERO
			var k := clampf(_t / 0.16, 0.0, 1.0)
			_blade_dir[0] = Vector3(0.9, 0.05, 0.2).slerp(Vector3(-0.9, 0.0, -0.45).normalized(), k).normalized()
			_counter_open = false
			if not _hit_done:
				_hit_done = true
				_sector_hit(cleave_reach, 0.0, cleave_damage, "murmur cleave")
			if _t >= 0.45 / _speed():
				_go(&"recover")


func _flurry_enter() -> void:
	_begin_attack(&"flurry")
	_hits_left = flurry_hits + phase - 1


func _flurry_update(delta: float) -> void:
	_t += delta
	var last := _hits_left == 1
	var up := (0.5 if last else 0.3) / _speed()
	_face(_flat_to_player(), delta, 9.0)
	var to := _flat_to_player()
	_steer(to.normalized() * (blade_speed * 0.5 if to.length() > 3.0 else 0.0), _ground_y(), delta)
	var arm := _hits_left % 2
	var k := clampf(_t / up, 0.0, 1.0)
	var side := 1.0 if arm == 0 else -1.0
	_blade_dir[arm] = Vector3(0.35 * side, -0.55, -0.75).lerp(Vector3(0.8 * side, 0.5, 0.2), k).normalized()
	if last:
		_window(up - _t)
	if _t >= up:
		_counter_open = false
		_blade_dir[arm] = Vector3(-0.7 * side, -0.2, -0.7).normalized()
		cue.emit(&"slash")
		_sector_hit(4.5, 0.2, flurry_damage, "murmur flurry")
		_hits_left -= 1
		_t = 0.0
		if _hits_left <= 0:
			_go(&"recover")


func _rush_enter() -> void:
	_begin_attack(&"rush")


func _rush_update(delta: float) -> void:
	_t += delta
	var p := _player()
	match _step:
		0:   # crouch, both blades back
			velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
			_face(_flat_to_player(), delta, 9.0)
			_blade_dir = [Vector3(0.6, -0.2, 0.75).normalized(), Vector3(-0.6, -0.2, 0.75).normalized()]
			if _t >= rush_windup / _speed():
				_step = 1
				_t = 0.0
				_from = global_position
				_target = (p.global_position + p.velocity * 0.15) if p != null else global_position - global_basis.z * 10.0
				cue.emit(&"draw")
		1:   # the rush: straight at where you were, rising to your height
			var to := _target - global_position
			var flat := Vector3(to.x, 0.0, to.z)
			var dir := flat.normalized() if flat.length() > 0.1 else -global_basis.z
			velocity = dir * rush_speed * minf(_speed(), 1.3)
			velocity.y = clampf((_target.y - global_position.y) * 5.0, -20.0, 20.0)
			_blade_dir = [Vector3(0.2, 0.0, -1.0).normalized(), Vector3(-0.2, 0.0, -1.0).normalized()]
			_face(dir, delta, 12.0)
			var gap := p.global_position.distance_to(global_position) if p != null else 99.0
			var near := gap < 3.6
			_window((gap - 3.6) / maxf(velocity.length(), 1.0))   # opens just before it reaches you
			if near or flat.length() < 1.0 or _t > 1.2:
				_step = 2
				_t = 0.0
		2:   # the thrust (the counter window closes as it lands)
			velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
			if not _hit_done:
				_hit_done = true
				_counter_open = false
				cue.emit(&"slash")
				_sector_hit(3.6, 0.5, rush_damage, "murmur rush")
			if _t >= 0.6 / _speed():
				_go(&"recover")


## The counter window: open (blades flash white) in the last counter_window seconds before
## a strike lands.
func _window(left: float) -> void:
	var was := _counter_open
	_counter_open = left <= counter_window and left >= 0.0
	if _counter_open and not was:
		cue.emit(&"glint")


## A strike: you within `reach`, in front (dot >= min_dot), not far above or below.
func _sector_hit(reach: float, min_dot: float, dmg: float, label: String) -> void:
	var p := _player()
	if p == null:
		return
	var fwd := -global_basis.z
	Combat.zone_sector(global_position, fwd, reach, min_dot, global_position.y - 0.5, global_position.y + 4.5)
	var d := p.global_position - global_position
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() > reach or d.y > 4.5 or d.y < -1.0:
		return
	if flat.length() > 0.5 and flat.normalized().dot(fwd) < min_dot:
		return
	_hurt(dmg, flat.normalized(), label)
	p.launch(flat.normalized() * 7.0 + Vector3.UP * 3.0)


func _countered() -> void:
	counters += 1
	_counter_open = false
	pop_word("COUNTERED", Color(1.0, 0.95, 0.8))
	Fx.hitstop(0.12)
	Fx.shake(0.4)
	cue.emit(&"clang")
	_log("murmur_counter")
	_open_up(counter_stun, false)


func _front(at: Vector3) -> bool:
	var d := at - global_position
	d.y = 0.0
	return d.length() < 0.1 or d.normalized().dot(-global_basis.z) > -0.2


# ---------------------------------------------------------------- open, phases, escorts

## Knocked OPEN for `time` seconds; it changes shape right after (not after a counter).
func _open_up(time: float, reform := true) -> void:
	stun_time = time
	_force_reform = _force_reform or reform
	_go(&"stunned")


func _stunned_update(delta: float) -> void:
	super._stunned_update(delta)
	var y := _ground_y() - (1.6 if stance == &"swarm" else 0.0)   # a dropped core sinks to the floor
	_steer(Vector3.ZERO, maxf(y, -0.5), delta)


func _after_hit(_r: HitResult) -> void:
	_check_phase()


func _check_phase() -> void:
	if health.is_dead:
		return
	var share := health.health / health.max_health
	if phase == 1 and share <= phase2_at:
		_enter_phase2()
	if phase == 2 and share <= phase3_at:
		_enter_phase3()


func _on_phase2() -> void:
	pop_word("FASTER", Color(1.0, 0.3, 0.4))
	var arena := get_tree().get_first_node_in_group("murmur_arena") as RoostArena
	if arena != null:
		arena.drop("outer", 2.0)


func _enter_phase3() -> void:
	phase = 3
	Fx.shake(0.8)
	Fx.kill_burst(global_position + Vector3.UP * core_y(), CORE_COLOR)
	pop_word("ALL OF US", CORE_COLOR)
	var arena := get_tree().get_first_node_in_group("murmur_arena") as RoostArena
	if arena != null:
		for i in [0, 2, 4, 6]:
			arena.drop("mid%d" % i, 2.0)
	if stance != &"swarm":
		_spawn_escorts()
	phase_changed.emit(3)


func _spawn_escorts() -> void:
	for d in drones:
		if is_instance_valid(d) and d.get_meta("escort", false) and not d.has_meta("life"):
			return   # still out
	for i in escorts:
		var d := _new_drone(global_position + Vector3.UP * core_y())
		d.set_meta("escort", true)
		d.slot = Vector3(cos(TAU * i / maxi(escorts, 1)), 0.25 * sin(i * 2.0), sin(TAU * i / maxi(escorts, 1))) * 3.6
	_escort_t = escort_dive_every


func _tick_escorts(delta: float) -> void:
	var guards := drones.filter(func(d: MurmurDrone) -> bool: return is_instance_valid(d) and d.get_meta("escort", false))
	if guards.is_empty():
		return
	var core := global_position + Vector3.UP * core_y()
	var spin := Basis(Vector3.UP, Time.get_ticks_msec() * 0.0015)
	for d: MurmurDrone in guards:
		d.fly(core + spin * d.slot * size, delta, _speed())
		if d.has_meta("life"):   # sent up after a camper: gone after a while
			d.set_meta("life", float(d.get_meta("life")) - delta)
			if float(d.get_meta("life")) <= 0.0:
				drones.erase(d)
				d.die()
	_escort_t -= delta
	var p := _player()
	if _escort_t <= 0.0 and p != null and active and not stunned:
		_escort_t = escort_dive_every / _speed()
		guards.sort_custom(func(a: MurmurDrone, b: MurmurDrone) -> bool:
			return a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position))
		for i in mini(3, guards.size()):
			(guards[i] as MurmurDrone).start_dive(p.global_position + Vector3.UP, 1.1)


## Camping high on the lip: shards come up after you.
func _tick_camping(delta: float) -> void:
	var p := _player()
	if p == null or not active or stance == &"swarm":
		_camp_t = 0.0
		return
	if p.is_on_floor() and p.global_position.y > camp_height:
		_camp_t += delta
	else:
		_camp_t = maxf(_camp_t - delta * 2.0, 0.0)
	if _camp_t >= camp_time:
		_camp_t = 0.0
		_log("murmur_anticamp")
		for i in 4:
			var d := _new_drone(global_position + Vector3.UP * core_y())
			d.set_meta("escort", true)
			d.set_meta("life", 6.0)
			d.slot = Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 3.0
			d.start_dive(p.global_position + Vector3.UP, 1.4)


# ---------------------------------------------------------------- damage

## What dealt the hit being taken: rifle, shotgun, long (the sniper or the rail), melee (cut /
## punch), parry, other.
func _tool() -> String:
	if melee_incoming:
		return "melee"
	if parry_incoming:
		return "parry"
	var t := hitter_tool()   # (online: a friend's hit names their weapon)
	if t in LONG_GUNS:
		_long_name = t
		return "long"
	return t


func _hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	var tool := _tool()
	_note(tool, amount)
	var m := adapt_mult if tool == adapted else 1.0
	if stunned:
		m *= open_mult
	else:
		match stance:
			&"shell":
				var i := _plate_at(at)
				if i >= 0 and _plate_hp[i] > 0.0:
					return _hit_plate(i, amount * (adapt_mult if tool == adapted else 1.0), tool, at)
			&"swarm":
				if not _exposed:
					m *= shroud_mult
					r.armored = true
			_:
				if tool != "melee" and _front(at):
					m *= guard_mult
					r.armored = true
	r.damage = amount * m
	r.killed = health.take_damage(r.damage, at, r.crit)
	_after_hit(r)
	return r


## Cuts and punches (the sword and the fist call this): during a strike's flash, a counter.
func _punch(amount: float, at: Vector3) -> HitResult:
	if health.is_dead:
		return HitResult.new()
	if stance == &"blade" and _counter_open and not stunned:
		_countered()
	melee_incoming = true
	var r := take_hit(amount, at)
	melee_incoming = false
	return r


func _hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_punch(amount, at)


## A parried shot coming back (a gold barrage shard breaks the plate it hits).
func _parry_hit(amount: float, at: Vector3, _cracks := 1) -> HitResult:
	parry_incoming = true
	var r := take_hit(amount, at)
	parry_incoming = false
	return r


## What hurt it, fading over habit_window; one weapon doing most of it = it adapts.
func _note(tool: String, amount: float) -> void:
	if not habit.has(tool) or amount <= 0.0:
		return
	habit[tool] = float(habit[tool]) + amount
	if adapted != "" or tool in ["other", "parry"]:
		return
	var total := 0.0
	for v: float in habit.values():
		total += v
	if total >= adapt_min and float(habit[tool]) / total >= adapt_share:
		adapted = tool
		adapt_left = adapt_time
		pop_word("ADAPTED: " + _say(tool).to_upper(), Color(1.0, 0.85, 0.3))
		_log("murmur_adapt", {"tool": tool})


func _decay_habit(delta: float) -> void:
	var k := exp(-delta / maxf(habit_window * 0.5, 0.1))
	for t: String in habit:
		habit[t] = float(habit[t]) * k
	if adapted != "":
		adapt_left -= delta
		if adapt_left <= 0.0:
			habit[adapted] = float(habit[adapted]) * 0.3   # it forgets it a little
			adapted = ""


## Each weapon's share of what hurt it recently (0..1).
func habit_shares() -> Dictionary:
	var total := 0.0
	for v: float in habit.values():
		total += v
	var out := {}
	for t: String in habit:
		out[t] = float(habit[t]) / total if total > 0.0 else 0.0
	return out


func _hurt(dmg: float, dir: Vector3, source: String) -> void:
	var p := _player()
	if p != null:
		p.take_hit(dmg, dir, source)


func get_hit_capsule() -> Array:
	var b := global_position
	var s := size
	match stance:
		&"shell":
			return [b + Vector3.UP * (CORE_Y - 1.2) * s, b + Vector3.UP * (CORE_Y + 1.2) * s, 2.1 * s]
		&"swarm":
			return [b + Vector3.UP * core_y(), b + Vector3.UP * (core_y() + 0.05), 0.8 * s]
		_:
			return [b + Vector3.UP * 0.8 * s, b + Vector3.UP * 4.4 * s, 0.85 * s]


## The core's height above its feet (grows with size).
func core_y() -> float:
	return CORE_Y * size


func _set_shape_collision() -> void:
	var col := get_node("CollisionShape3D") as CollisionShape3D
	var cap := col.shape as CapsuleShape3D
	var s := size
	match stance:
		&"shell":
			cap.radius = 2.1 * s
			cap.height = 6.6 * s
			col.position = Vector3.UP * core_y()
		&"swarm":
			cap.radius = 0.8 * s
			cap.height = 1.7 * s
			col.position = Vector3.UP * core_y()
		_:
			cap.radius = 0.85 * s
			cap.height = 4.6 * s
			col.position = Vector3.UP * 2.6 * s


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.3)
	_glow = 3.0
	if crit:
		_pulse(Vector3(1.08, 0.94, 1.08))


func _on_died(crit: bool) -> void:
	for d in drones:
		if is_instance_valid(d):
			d.die()
	drones.clear()
	for i in SHARDS:
		if i % 4 == 0:
			Fx.kill_burst(_shard_pos[i], STANCE_COLOR[stance])
	_shards.visible = false
	super._on_died(crit)


func _exit_tree() -> void:
	for d in drones:
		if is_instance_valid(d):
			d.queue_free()


# ---------------------------------------------------------------- run UI

func status_text() -> String:
	var s := ""
	match stance:
		&"shell":
			s = "SHELL · %d/%d plates · the sniper cracks them" % [plates_left(), _plate_hp.size()]
		&"swarm":
			s = "SWARM · %d shards · pellets shred them" % swarm_drones().size()
		_:
			s = "BLADE · counter its flash with a cut or a punch"
	if adapted != "":
		s += "  ·  adapted to %s (%d s)" % [_say(adapted), ceili(adapt_left)]
	return s


func shell_state() -> Array:
	return [_plate_hp.size() - plates_left(), _plate_hp.size()] if stance == &"shell" else []


func is_open() -> bool:
	return stunned


# ---------------------------------------------------------------- looks

## A shard: a flat dark-glass dart pointing -Z with a glowing spine and back edge.
static func shard_array_mesh() -> ArrayMesh:
	if _shard_mesh_cache != null:
		return _shard_mesh_cache
	var am := ArrayMesh.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.46, 1.0, 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(prism, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	st.commit(am)
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spine := BoxMesh.new()
	spine.size = Vector3(0.05, 0.05, 0.9)
	glow.append_from(spine, 0, Transform3D(Basis(), Vector3(0, 0.06, 0.04)))
	var back := BoxMesh.new()
	back.size = Vector3(0.44, 0.06, 0.05)
	glow.append_from(back, 0, Transform3D(Basis(), Vector3(0, 0.0, 0.49)))
	glow.commit(am)
	_shard_mesh_cache = am
	return am


static func shard_body_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.06, 0.1)
	m.metallic = 0.7
	m.roughness = 0.18
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.3
	return m


static func shard_edge_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.2
	return m


## A single shard as its own mesh (free-flying drones), with its own materials.
static func shard_mesh(parent: Node3D, s: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shard_array_mesh()
	var body := shard_body_mat()
	var edge := shard_edge_mat(Color(0.55, 1.0, 0.35))
	mi.set_surface_override_material(0, body)
	mi.set_surface_override_material(1, edge)
	mi.scale = Vector3.ONE * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("body_mat", body)
	mi.set_meta("edge_mat", edge)
	parent.add_child(mi)
	return mi


func _build_looks() -> void:
	# The core: the Body sphere from the scene, white-hot magenta, two rings round it.
	var core_mat := _body_mat
	core_mat.albedo_color = CORE_COLOR.lightened(0.5)
	core_mat.emission_enabled = true
	core_mat.emission = CORE_COLOR
	core_mat.emission_energy_multiplier = 3.0
	body_mesh.position = Vector3.UP * CORE_Y
	for i in 2:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 1.05 + i * 0.25
		t.outer_radius = 1.12 + i * 0.25
		ring.mesh = t
		ring.material_override = shard_edge_mat(CORE_COLOR)
		ring.position = Vector3.UP * CORE_Y
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(ring)
		_rings.append(ring)
	_core_light = OmniLight3D.new()
	_core_light.light_color = CORE_COLOR
	_core_light.omni_range = 9.0
	_core_light.light_energy = 1.6
	_core_light.position = Vector3.UP * CORE_Y
	visual.add_child(_core_light)
	# The flock in its shapes: one MultiMesh of shards, placed in world space every frame.
	var mesh := shard_array_mesh().duplicate() as ArrayMesh
	_shard_body_mat = shard_body_mat()
	_shard_edge_mat = shard_edge_mat(STANCE_COLOR[stance])
	mesh.surface_set_material(0, _shard_body_mat)
	mesh.surface_set_material(1, _shard_edge_mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = SHARDS
	_shards = MultiMeshInstance3D.new()
	_shards.name = "Shards"
	_shards.multimesh = mm
	_shards.top_level = true
	_shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_shards)
	for i in SHARDS:
		_shard_pos.append(global_position + Vector3.UP * CORE_Y)
		_shard_basis.append(Basis())
		_shard_delay.append(0.0)
	# Armour plates (SHELL): hexagonal steel shields, a glowing rim behind each, facing out
	# round the shards (child 0 = the shield, child 1 = the rim: its colour shows the damage).
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.36, 0.39, 0.48)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var hex := CylinderMesh.new()
	hex.top_radius = 1.15
	hex.bottom_radius = 1.15
	hex.height = 0.28
	hex.radial_segments = 6
	hex.rings = 1
	var rim := CylinderMesh.new()
	rim.top_radius = 1.3
	rim.bottom_radius = 1.3
	rim.height = 0.12
	rim.radial_segments = 6
	rim.rings = 1
	for i in _plate_dirs.size():
		var plate := Node3D.new()
		var n := _plate_dirs[i]
		var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD
		plate.basis = Basis.looking_at(-n, up)   # -Z of the plate faces in: its front (+Z) faces out
		plate.position = Vector3.UP * CORE_Y + n * PLATE_R
		visual.add_child(plate)
		var shield := MeshInstance3D.new()
		shield.mesh = hex
		shield.material_override = steel
		shield.rotation.x = PI * 0.5   # the hexagon's flat face out (+Z)
		plate.add_child(shield)
		var glow := MeshInstance3D.new()
		glow.mesh = rim
		glow.material_override = shard_edge_mat(STANCE_COLOR[&"shell"])
		glow.rotation.x = PI * 0.5
		glow.position.z = -0.12
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate.add_child(glow)
		_plate_nodes.append(plate)
	# Blade edges (BLADE): long thin glowing bars along each arm.
	_blade_mat = shard_edge_mat(STANCE_COLOR[&"blade"])
	for i in 2:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.3, 3.3)
		b.mesh = bm
		b.material_override = _blade_mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		visual.add_child(b)
		_blades.append(b)
	_eye = MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.6, 0.09, 0.05)
	_eye.mesh = em
	_eye.material_override = _blade_mat
	_eye.position = Vector3(0, 4.35, -0.42)
	_eye.visible = false
	visual.add_child(_eye)
	# The quake's landing disc.
	var dm := CylinderMesh.new()
	dm.top_radius = quake_radius
	dm.bottom_radius = quake_radius
	dm.height = 0.05
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.2, 0.25, 0.45)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc = MeshInstance3D.new()
	_disc.mesh = dm
	_disc.material_override = dmat
	_disc.top_level = true
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.visible = false
	add_child(_disc)


func _plate_seam(i: int) -> StandardMaterial3D:
	return (_plate_nodes[i].get_child(1) as MeshInstance3D).material_override as StandardMaterial3D


func _make_plate_dirs() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in plates:
		var upper := i % 2 == 0
		var a := TAU * i / plates + (0.0 if upper else PI / plates)
		out.append(Vector3(sin(a), 0.45 if upper else -0.35, cos(a)).normalized())
	return out


## Where shard i sits in the current shape (local to MURMUR) and which way it points.
func _slot(i: int, t: float) -> Transform3D:
	var wob := Vector3(sin(t * 3.1 + i), sin(t * 2.3 + i * 1.7), cos(t * 2.7 + i * 0.6)) * 0.05
	match stance if state_name() != &"reform" else _next:
		&"shell":
			# Scales on a closed seed round the core, pointing up its sides.
			var k := (i + 0.5) / SHARDS
			var y := 1.0 - 2.0 * k
			var rr := sqrt(maxf(1.0 - y * y, 0.0))
			var a := PI * (3.0 - sqrt(5.0)) * i
			var n := Vector3(cos(a) * rr, y, sin(a) * rr)
			var p := Vector3(n.x * 2.25, n.y * 2.5, n.z * 2.25) + Vector3.UP * CORE_Y
			var tang := (Vector3.UP - n * n.dot(Vector3.UP))
			tang = tang.normalized() if tang.length() > 0.05 else Vector3.FORWARD
			return Transform3D(Basis.looking_at(tang, n), p + wob)
		&"swarm":
			return Transform3D(Basis(), Vector3.UP * CORE_Y)
		_:
			return _blade_slot(i, wob)


## The blade figure: legs, torso, head, and two arms of shards along the blades.
func _blade_slot(i: int, wob: Vector3) -> Transform3D:
	var fwd := Vector3.FORWARD
	if i < 10:   # legs: 5 shards each, hip to foot
		var side := -1.0 if i < 5 else 1.0
		var k := (i % 5) / 4.0
		var p := Vector3(side * 0.45, lerpf(2.2, 0.35, k), 0.0)
		return Transform3D(Basis.looking_at(Vector3.DOWN + fwd * 0.1, fwd), p + wob)
	if i < 20:   # torso: a waist skirt flaring down and out, shoulders flaring up and out
		var j := i - 10
		var top := j >= 5
		var a := TAU * (j % 5) / 5.0 + (PI * 0.2 if top else 0.0)
		var out := Vector3(sin(a), 0.0, cos(a) * 0.7)
		var p := Vector3(sin(a) * (0.95 if top else 0.6), 3.55 if top else 2.35, cos(a) * (0.6 if top else 0.45))
		var aim := (Vector3.UP * 0.55 + out) if top else (Vector3.DOWN * 0.8 + out * 0.6)
		return Transform3D(Basis.looking_at(aim.normalized(), Vector3.UP if not top else -out), p + wob)
	if i < 24:   # head: a crown of four, pointing up
		var a := TAU * (i - 20) / 4.0 + PI * 0.25
		var p := Vector3(sin(a) * 0.35, 4.45, cos(a) * 0.3)
		return Transform3D(Basis.looking_at(Vector3.UP + Vector3(sin(a), 0, cos(a)) * 0.4, fwd), p + wob)
	# arms: 8 shards along each blade from the shoulder
	var arm := 0 if i < 32 else 1
	var k := float((i - 24) % 8)
	var shoulder := Vector3(0.95 if arm == 0 else -0.95, 3.6, 0.0)
	var dir: Vector3 = _blade_dir[arm]
	var p := shoulder + dir * (0.4 + k * 0.42)
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD
	return Transform3D(Basis.looking_at(dir, up), p + wob * 0.5)


func _tick_looks(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var col: Color = STANCE_COLOR[stance if state_name() != &"reform" else _next]
	_glow = move_toward(_glow, 1.0, delta * 3.0)
	# Core: pulses; small and bright when it flies alone (SWARM), inside the shapes otherwise.
	var core_scale := 0.6 if stance == &"blade" else 0.9
	if _exposed or (stunned and stance == &"swarm"):
		core_scale = 1.2
	body_mesh.scale = body_mesh.scale.lerp(Vector3.ONE * core_scale * (1.0 + 0.06 * sin(t * 6.0)), 1.0 - exp(-8.0 * delta))
	_body_mat.emission_energy_multiplier = 2.5 * _glow
	_core_light.light_energy = 1.2 + 0.8 * _glow
	for i in _rings.size():
		_rings[i].rotation = Vector3(t * (1.2 + i * 0.7), t * (0.8 - i * 1.3), 0.4 * i)
		_rings[i].visible = stance == &"swarm" or stunned
	# Edges in the shape's colour, brighter as it winds up; blades flash white in a counter window.
	_shard_edge_mat.emission = _shard_edge_mat.emission.lerp(col, 1.0 - exp(-6.0 * delta))
	_shard_edge_mat.albedo_color = _shard_edge_mat.emission
	_shard_edge_mat.emission_energy_multiplier = 1.4 * _glow
	var blade_on := stance == &"blade" and state_name() != &"reform"
	_blade_mat.emission = Color(1.0, 1.0, 1.0) if _counter_open else STANCE_COLOR[&"blade"]
	_blade_mat.albedo_color = _blade_mat.emission
	_blade_mat.emission_energy_multiplier = 7.0 if _counter_open else 2.2
	_eye.visible = blade_on
	for arm in 2:
		var b := _blades[arm]
		b.visible = blade_on
		if blade_on:
			var dir: Vector3 = _blade_dir[arm]
			var shoulder := Vector3(0.95 if arm == 0 else -0.95, 3.6, 0.0)
			var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD
			b.basis = Basis.looking_at(dir, up)
			b.position = shoulder + dir * 2.0
	# Plates only in the SHELL (and while it forms).
	var shell_on := stance == &"shell" and state_name() != &"reform" or (state_name() == &"reform" and _next == &"shell")
	for i in _plate_nodes.size():
		var n := _plate_nodes[i]
		var want := 1.0 if shell_on and _plate_hp[i] > 0.0 else 0.0
		n.scale = n.scale.lerp(Vector3.ONE * maxf(want, 0.001), 1.0 - exp(-8.0 * delta))
		n.visible = n.scale.x > 0.02
		n.position = n.position.lerp(Vector3.UP * CORE_Y + _plate_dirs[i] * PLATE_R, 1.0 - exp(-10.0 * delta))
	# The flock in its shape (not in SWARM: then the free shards are the flock).
	if not _shards.visible:
		return
	var reforming := state_name() == &"reform"
	var mm := _shards.multimesh
	for i in SHARDS:
		var ls := _slot(i, t)
		ls.origin *= size
		var slot := global_transform * ls
		var rate := 12.0
		if reforming:
			rate = 0.0 if _t < _shard_delay[i] else 6.0
		_shard_pos[i] = _shard_pos[i].lerp(slot.origin, 1.0 - exp(-rate * delta))
		_shard_basis[i] = _shard_basis[i].slerp(slot.basis.orthonormalized(), 1.0 - exp(-maxf(rate, 4.0) * delta))
		mm.set_instance_transform(i, Transform3D(_shard_basis[i].scaled(Vector3.ONE * 1.25 * size), _shard_pos[i]))


## A weapon kind as the player reads it ("long": the long gun that last hit it).
func _say(tool: String) -> String:
	return _long_name if tool == "long" else tool
