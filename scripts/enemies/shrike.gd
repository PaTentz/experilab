class_name Shrike
extends BossBase
## Boss 9, SHRIKE: the hunter. A rival your size with your moves and your four guns, in a
## night container port (THE STACKS). A game of hide and seek with guns:
##
## SENSES. It sees in a cone in front of it, only with nothing in between. In light (the
## floodlights, a lamp, a flare) it sees you from far; in the dark only up close, and your
## muzzle flash lights you up for a moment. Seeing you takes a moment (a "?" over its head
## fills); then it has SPOTTED you ("!"). It hears your shots, dashes, slams and hard
## landings, and goes to look. Out of its sight for long enough, it loses you: it goes to
## where it last saw you (a faint ghost of you marks the spot) and searches round there,
## then the places you like to hide (it learns your favourite spots).
## Hit it while it hasn't spotted you: UNSEEN, the hit does double.
##
## SAME RULES AS YOU. Two dash charges (pips over its head; it dodges your aimed shots and
## rail charges with them), reloads (open), three heal flasks: hurt, it runs off out of your
## sight to drink (hit it while it drinks: the flask is wasted). Its guns are yours, same
## colours: rifle bursts mid range, the shotgun up close (it dashes in), the rail from far (a
## red laser that locks just before the shot: move then), the sword (it may feint; counter
## the real cut with a punch or a slash and it staggers). Flares go where it thinks you hide:
## they burst, then burn and light the spot up. From up high it drops on you.
##
## Phase 2: the power fails, the yard goes dark but for the red alarm lights (and the lamps
## in the tunnels and the cabin). The crane stacks a container on another. Phase 3: echoes
## of you run the routes you ran earlier and shoot at you; the crane moves another.

@export_group("Senses")
@export var sight_lit := 55.0          ## how far it sees you when you're lit up (floodlights, lamps, flares, your muzzle flash), in metres
@export var sight_dark := 16.0         ## how far it sees you in the dark, in metres
@export var crouch_sight := 0.6        ## crouching (slow) shrinks how far it sees you to this share
@export var sight_cone := 65.0         ## how wide it looks: degrees either side of where it faces
@export var notice_time := 0.6         ## seconds you must stay in its sight before it has spotted you (quicker up close)
@export var forget_time := 3.5         ## seconds out of its sight before it loses you and starts searching
@export var hear_shot := 40.0          ## it hears your gunshots from this far, in metres
@export var hear_move := 14.0          ## ...your dashes, slams and hard landings from this far
@export var hear_melee := 9.0          ## ...your punches and sword swings from this far
@export var search_time := 12.0        ## seconds it searches round the spot before it gives up there and goes round your favourite spots
@export var ambush_mult := 2.0         ## a hit while it hasn't spotted you (UNSEEN) does this much
@export var show_ghost := true         ## a faint ghost of you marks where it thinks you are while it searches

@export_group("Moves")
@export var run_speed := 8.0           ## its running speed, in m/s (you run 9.5)
@export var dash_charges := 2          ## dashes in a row before it has to wait (pips over its head)
@export var dash_recharge := 2.0       ## seconds for one dash to come back
@export var dash_speed := 22.0         ## how fast its dash moves it, in m/s
@export var dodges := true             ## it sees some of your attacks coming (a long aim, a rail charge, a dash at it) and dashes aside, if it has a dash left
@export_range(0.0, 1.0) var dodge_chance := 0.6   ## how often it dodges one it sees

@export_group("Guns")
@export var swap_time := 0.4           ## seconds to change weapon (you see it change)
@export var rifle_burst := 3           ## rifle shots in one burst (more = a longer stream to get out of)
@export var rifle_damage := 7.0        ## damage of each rifle bullet
@export var rifle_speed := 75.0        ## how fast its bullets fly, in m/s (you can see them)
@export var rifle_glint := 0.4         ## seconds its rifle glints before a burst
@export var rifle_mag := 5             ## bursts before it reloads
@export var shotgun_pellets := 7       ## pellets in one blast (more = a blast up close hurts more)
@export var shotgun_damage := 5.0      ## damage of each pellet
@export var shotgun_spread := 7.0      ## degrees
@export var shotgun_tell := 0.45       ## seconds of the pump before it fires
@export var shotgun_shells := 2        ## blasts before it reloads
@export var rail_charge := 1.2         ## seconds its red laser follows you
@export var rail_lock := 0.3           ## seconds the laser holds still (white) before the shot: move!
@export var rail_damage := 32.0        ## damage of its rail shot
@export var rail_speed := 130.0        ## how fast the rail shot flies, in m/s (lower = easier to step out of its way)
@export var sword_damage := 24.0       ## damage of one sword cut
@export var sword_tell := 0.4          ## seconds its blade is raised before the cut
@export_range(0.0, 1.0) var feint_chance := 0.35   ## how often its first cut is a feint (it stops short; the real one follows)
@export var reload_time := 1.6         ## seconds a reload takes (it's open: hits do open_mult)
@export var open_mult := 1.5           ## hits while it's open (reloading, drinking, after a missed cut or a drop) do this much
@export var head_mult := 2.0           ## head shots do this much

@export_group("Flares and drops")
@export var flare_damage := 18.0       ## damage of a flare bursting next to you
@export var flare_fuse := 0.9          ## seconds a flare sputters (red ring) before it bursts
@export var flare_burn := 5.0          ## seconds it burns after the burst, lighting the spot up
@export var flare_every := 7.0         ## seconds between its flares at the most
@export var drop_damage := 28.0        ## damage when it drops on you from up high
@export var drop_windup := 0.6         ## seconds it crouches up high (a red disc under you) before it drops on you

@export_group("Heals")
@export var flasks := 3                ## heal flasks it carries (like yours)
@export var heal_share := 0.14         ## share of its health one flask gives back
@export var heal_after := 0.2          ## it runs off to drink once it has lost this share of its health since the last time
@export var drink_time := 1.3          ## seconds a drink takes (hit it then: the flask is wasted)

@export_group("Phase 3")
@export var phase3_at := 0.3           ## phase 3 (echoes) starts at this share of its health
@export var echoes := 2                ## echoes of you at once
@export var echo_every := 12.0         ## seconds between new echoes
@export var echo_damage := 8.0         ## damage of each echo shot

@export_group("Fight")
@export var souls_rules_fight := true  ## the fight uses souls rules (no regen, the usual heals)
@export var punish_heals := true       ## drinking a heal where it can see you brings a shot right away
@export var crane := true              ## the crane stacks a container in phase 2 and 3

const EYE := 1.62
const HEAD_Y := 1.7
const HEAD_R := 0.2
const GREY := Color(0.5, 0.55, 0.63)
const PALE := Color(0.88, 0.88, 0.85)
const BLACK := Color(0.07, 0.07, 0.09)
const EYE_COLOR := Color(1.0, 0.35, 0.15)
const RIFLE := 0
const SHOTGUN := 1
const RAIL := 2
const SWORD := 3
const GUN_NAMES := ["rifle", "shotgun", "rail", "sword"]
const ATTACK_GUN := {&"burst": RIFLE, &"blast": SHOTGUN, &"rail": RAIL, &"slash": SWORD}

var aware: StringName = &"search"       ## "lost" (no idea), "search" (going to look), "spotted" (sees you)
var last_known := Vector3.ZERO          ## where it thinks you are
var noticing := 0.0                     ## 0..1 toward spotting you
var weapon := RIFLE                     ## the gun in its hands
var dash_left := 2.0                    ## dashes ready (fractional = recharging)
var flasks_left := 3
var drinking := false
var reloading := false
var open := false                       ## open to a punish (reloading, drinking, after a whiff / drop)
var spotted_count := 0                  ## times it spotted you (tests, recording)
var lost_count := 0                     ## times it lost you
var ambushes := 0                       ## UNSEEN hits
var dodges_done := 0
var drinks := 0                         ## flasks drunk
var wasted := 0                         ## flasks you made it waste
var parried := 0                        ## its cuts you countered
var sees := false                       ## it can see you right now (line of sight, cone, range)
var heard := 0                          ## noises it heard (tests)
var echoes_made := 0
var hints := {}

var _arena: Node
var _lost_t := 0.0
var _search_t := 0.0
var _search_spots: Array[Vector3] = []
var _goal := Vector3.ZERO
var _sight_t := 0.0
var _flash_t := 0.0                     ## your muzzle flash lights you up for a moment
var _ammo := {RIFLE: 5, SHOTGUN: 2, RAIL: 1}
var _reload_t := 0.0
var _swap_t := 0.0
var _swap_to := RIFLE
var _open_t := 0.0
var _flare_cd := 3.0
var _heal_from := 1.0                   ## health share at the last heal (or the start)
var _recover_len := 0.9
var _strafe := 1.0
var _strafe_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _leaping := false
var _leap_land_t := 0.0
var _dash_t := 0.0
var _dash_v := Vector3.ZERO
var _echo_t := 4.0
var _trail: Array[Vector3] = []
var _trail_t := 0.0
var _heat := {}                         ## Vector2i cell (4 m) -> seconds you spent there
var _heat_t := 0.0
var _aim_at := Vector3.ZERO
var _shots_left := 0
var _feint := false
var _hit_done := false
var _state_t := 0.0
var _cover := Vector3.ZERO
var _dead_t := -1.0
var nav := NavPath.new()
var sense: ThreatSense

# looks
var _mats: Array[StandardMaterial3D] = []
var _bones := {}                        ## name -> MeshInstance3D placed between two points each frame
var _head: Node3D
var _head_shape: CollisionShape3D
var _eye_mat: StandardMaterial3D
var _guns: Array[Node3D] = []
var _coil_mat: StandardMaterial3D
var _blade_mat: StandardMaterial3D
var _flask: MeshInstance3D
var _flask_light: OmniLight3D
var _laser: MeshInstance3D
var _laser_mat: StandardMaterial3D
var _muzzle_light: OmniLight3D
var _tail: Array[MeshInstance3D] = []
var _wings: Array[MeshInstance3D] = []
var _mark: Label3D
var _pips: Array[MeshInstance3D] = []
var _pip_on: StandardMaterial3D
var _pip_off: StandardMaterial3D
var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _disc: MeshInstance3D
var _run_ph := 0.0
var _lean := Vector2.ZERO               ## forward lean, bank (radians)
var _crouch := 0.0                      ## 0 stand .. 1 kneel
var _aim_pitch := 0.0
var _arm_pose := 0.0                    ## 0 gun up .. 1 sword raised .. -1 sword cut through
var _tell_k := 0.0
var _feet := [Vector3(-0.11, 0, 0), Vector3(0.11, 0, 0)]


# ---------------------------------------------------------------- setup

func _setup() -> void:
	stun_word = "STAGGERED!"
	stun_message = "STAGGERED — HIT IT!"
	stars_height = 2.15
	pop_height = 2.7
	body_mesh.visible = false
	flasks_left = flasks
	dash_left = float(dash_charges)
	_ammo = {RIFLE: rifle_mag, SHOTGUN: shotgun_shells, RAIL: 1}
	_build_looks()
	_arena = get_tree().get_first_node_in_group("stacks")
	sense = ThreatSense.attach(self, ThreatReader.AIM | ThreatReader.WEAK | ThreatReader.CHARGE | ThreatReader.DASH | ThreatReader.SLAM, _on_attack_seen)
	var p := _player()
	if p != null:
		last_known = p.global_position + Vector3(randf_range(-8.0, 8.0), 0, randf_range(-8.0, 8.0))   # it knows roughly where you came in
		_listen(p)
	_last_pos = global_position


var _listening := {}   ## instance ids of the players (and friends' stand-ins) it hears


func _register_attacks() -> void:
	_add_state(&"burst", _burst_enter, _burst_update)
	_add_state(&"blast", _blast_enter, _blast_update)
	_add_state(&"rail", _rail_enter, _rail_update)
	_add_state(&"slash", _slash_enter, _slash_update)
	_add_state(&"flare", _flare_enter, _flare_update)
	_add_state(&"drop", _drop_enter, _drop_update)
	_add_state(&"heal", _heal_enter, _heal_update)


func _practice_ready(attack: StringName) -> bool:
	return sees or attack in [&"flare", &"heal"]


func _speed() -> float:
	return phase2_speed if phase >= 2 else 1.0


## Its ears: your noises tell it where you are (roughly; less exactly from far). Everyone it
## could hunt, online friends too (their stand-ins come later: it starts listening then).
func _listen(p: Node3D) -> void:
	if _listening.has(p.get_instance_id()):
		return
	_listening[p.get_instance_id()] = true
	if p.gun != null:
		p.gun.fired.connect(func() -> void:
			_flash_t = 0.35
			_noise(p.global_position, hear_shot))
	if p.melee != null:
		p.melee.punched.connect(func() -> void: _noise(p.global_position, hear_melee))
	if p.sword != null:
		p.sword.swung.connect(func(_s: int, _pw: float) -> void: _noise(p.global_position, hear_melee))
	p.dashed.connect(func() -> void: _noise(p.global_position, hear_move))
	p.slammed.connect(func(_v: float) -> void: _noise(p.global_position, hear_move * 1.6))
	p.landed.connect(func(v: float) -> void:
		if v > 11.0:
			_noise(p.global_position, hear_move))


# ---------------------------------------------------------------- the loop

func _tick(delta: float) -> void:
	if health.is_dead:
		_death_anim(delta)
		return
	for t: Node3D in Players.targets():
		_listen(t)
	if _arena == null:
		_arena = get_tree().get_first_node_in_group("stacks")
	_state_t += delta
	if current_attack != &"" and current_attack != &"stunned" and _state_t > 12.0:
		_log("boss_unstuck", {"state": String(current_attack)})
		_go(&"recover")
	_senses(delta)
	_timers(delta)
	if _dash_t > 0.0:   # dashing: its own motion for a moment
		_dash_t -= delta
		velocity.x = _dash_v.x
		velocity.z = _dash_v.z
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_afterimage()
		_hsm.update(0.0)
		_animate(delta)
		return
	super(delta)
	if _leaping and is_on_floor() and _leap_land_t <= 0.0:
		_leaping = false
		Sfx.play("land", global_position, 0.6, 0.9)
	_leap_land_t -= delta
	_animate(delta)


func _on_leave_state() -> void:
	_state_t = 0.0
	_laser.visible = false
	_disc.visible = false
	_tell_k = 0.0
	_arm_pose = 0.0
	if drinking:
		_stop_drink()


func _timers(delta: float) -> void:
	dash_left = minf(dash_left + delta / dash_recharge, float(dash_charges))
	_flare_cd -= delta
	_flash_t -= delta
	if _open_t > 0.0:
		_open_t -= delta
		if _open_t <= 0.0:
			open = drinking or reloading
	if reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			reloading = false
			open = drinking
			_ammo[weapon] = rifle_mag if weapon == RIFLE else (shotgun_shells if weapon == SHOTGUN else 1)
			Sfx.play("reloaded", global_position, 0.6)
	if _swap_t > 0.0:
		_swap_t -= delta
		if _swap_t <= 0.0:
			weapon = _swap_to
			_show_gun()
	# record your path (echoes) and where you spend your time (it learns your spots)
	var p := _player()
	if p != null and active:
		_trail_t -= delta
		if _trail_t <= 0.0:
			_trail_t = 0.1
			_trail.append(p.global_position)
			if _trail.size() > 900:
				_trail.remove_at(0)
		var cell := Vector2i(floori(p.global_position.x / 4.0), floori(p.global_position.z / 4.0))
		_heat[cell] = float(_heat.get(cell, 0.0)) + delta
		_heat_t += delta
		if _heat_t > 5.0:   # slowly forget old spots
			_heat_t = 0.0
			for k: Vector2i in _heat.keys():
				_heat[k] = float(_heat[k]) * 0.9
	if phase >= 3 and active:
		_echo_t -= delta
		if _echo_t <= 0.0:
			_echo_t = echo_every / _speed()
			_spawn_echo()


# ---------------------------------------------------------------- senses

## Can it see you right now? Range by light (lit / dark / crouched), inside its cone (all
## round once it has spotted you and you're close), nothing in between.
func _can_see(p: Node3D) -> bool:
	var eye := global_position + Vector3.UP * EYE
	var at := p.global_position + Vector3.UP * (0.8 if p.crouching else 1.2)
	var d := eye.distance_to(at)
	var lit: bool = _flash_t > 0.0 or (_arena != null and _arena.is_lit(at)) or _arena == null
	var reach := sight_lit if lit else sight_dark
	if p.crouching and p.velocity.length() < 5.0:
		reach *= crouch_sight
	if d > reach:
		return false
	var fwd := -global_basis.z
	var flat := Vector3(at.x - eye.x, 0, at.z - eye.z)
	var wide := sight_cone if aware != &"spotted" else 110.0
	if d > 3.0 and rad_to_deg(fwd.angle_to(flat.normalized())) > wide:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, at)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit["collider"] == p


func _senses(delta: float) -> void:
	var p := _player()
	if p == null or not active:
		sees = false
		_ghost.visible = false
		_mark.text = ""
		return
	_sight_t -= delta
	if _sight_t <= 0.0:
		_sight_t = 0.07
		sees = _can_see(p)
	var d := global_position.distance_to(p.global_position)
	if sees:
		last_known = p.global_position
		_lost_t = 0.0
		if aware != &"spotted":
			noticing += delta / maxf(notice_time * clampf(d / 20.0, 0.25, 1.5), 0.05)
			if noticing >= 1.0 or d < 3.5:
				_spot()
	else:
		noticing = maxf(noticing - delta * 0.5, 0.0)
		if aware == &"spotted":
			_lost_t += delta
			if _lost_t >= forget_time:
				_lose()
	# the mark over its head, the ghost where it thinks you are
	match aware:
		&"spotted":
			_mark.text = "!"
			_mark.modulate = Color(1.0, 0.25, 0.2)
		&"search":
			_mark.text = "?"
			_mark.modulate = Color(1.0, 0.85, 0.3, 0.5 + 0.5 * noticing)
		_:
			_mark.text = "?" if noticing > 0.05 else ""
			_mark.modulate = Color(1.0, 0.85, 0.3, noticing)
	_ghost.visible = show_ghost and aware != &"spotted"
	if _ghost.visible:
		_ghost.global_position = last_known
		_ghost_mat.albedo_color.a = 0.12 + 0.05 * sin(Time.get_ticks_msec() * 0.006)
	_eye_mat.emission_energy_multiplier = 4.0 if aware == &"spotted" else 1.5 + noticing * 2.0


func _spot() -> void:
	if aware == &"spotted":
		return
	aware = &"spotted"
	noticing = 1.0
	spotted_count += 1
	Sfx.play("shrike_alert", global_position)
	_log("shrike_spotted", {"n": spotted_count})
	pop_word("!", Color(1.0, 0.25, 0.2))
	if state_name() == &"recover":
		_recover_len = minf(_recover_len, 0.35 + _t)   # it reacts: a shot comes quick


func _lose() -> void:
	aware = &"search"
	noticing = 0.0
	lost_count += 1
	_search_t = 0.0
	# it guesses where you went: a bit along the way you were heading
	var p := _player()
	if p != null:
		var v: Vector3 = p.velocity
		v.y = 0.0
		last_known += v.limit_length(8.0) * 0.6
	_search_spots.clear()
	Sfx.play("shrike_call", global_position)
	_log("shrike_lost", {"n": lost_count})


## A noise at `at`, heard from up to `reach` metres: it turns to look and goes there.
func _noise(at: Vector3, reach: float) -> void:
	if not active or health.is_dead:
		return
	var d := global_position.distance_to(at)
	if d > reach:
		return
	heard += 1
	var miss := d * 0.12
	if aware != &"spotted":
		last_known = at + Vector3(randf_range(-miss, miss), 0, randf_range(-miss, miss))
		aware = &"search"
		_search_t = 0.0
		_search_spots.clear()
		noticing = maxf(noticing, 0.35)
		if d < 8.0:
			_spot()


## You hit it (from wherever you are): it knows where that came from.
func _alerted_by_hit() -> void:
	var p := _player()
	if p != null:
		last_known = p.global_position
		_lost_t = 0.0
	_spot()


## It saw an attack coming (ThreatSense): dash aside, if it has a dash and has spotted you.
func _on_attack_seen(_kind: int, travel: Vector3) -> void:
	if not dodges or aware != &"spotted" or dash_left < 1.0 or not is_on_floor() or drinking \
			or state_name() not in [&"recover", &"burst", &"heal"] or randf() > dodge_chance:
		return
	var side := Vector3(-travel.z, 0, travel.x) * (1.0 if randf() < 0.5 else -1.0)
	if _wall_in(side, 4.0):
		side = -side
	_dash(side)
	dodges_done += 1
	sense.acted()


func _dash(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01 or dash_left < 1.0:
		return
	dash_left -= 1.0
	_dash_v = dir.normalized() * dash_speed
	_dash_t = 0.16
	Sfx.play("dash", global_position, 0.7, 0.9)


func _wall_in(dir: Vector3, reach: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.UP + dir.normalized() * reach)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- moving

## Run toward `goal` along the navmesh; jump links: it jumps (onto containers, down off
## them). Returns true when it's there (flat distance under `near`).
func _run_to(goal: Vector3, delta: float, speed := -1.0, near := 1.2) -> bool:
	if _leaping:
		return false
	var spd := (run_speed if speed < 0.0 else speed) * _speed()
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	if flat.length() < near and absf(goal.y - global_position.y) < 1.8:
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
		return true
	var way := nav.next(self, goal, delta)
	if nav.leap and is_on_floor() and NavPath._flat(global_position, nav.leap_from) < 1.2:
		_jump_to(nav.leap_to)
		return false
	var to := way - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.05 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, dir.x * spd, 50.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 50.0 * delta)
	# stuck (a ledge the navmesh doesn't know): hop
	if global_position.distance_to(_last_pos) < spd * delta * 0.25 and is_on_floor():
		_stuck_t += delta
		if _stuck_t > 0.8:
			_stuck_t = 0.0
			velocity.y = 9.0
			_leaping = true
			_leap_land_t = 0.2
	else:
		_stuck_t = 0.0
	_last_pos = global_position
	return false


## A jump in an arc to `to` (over `clear` metres above the higher end).
func _jump_to(to: Vector3, clear := 1.3) -> void:
	var from := global_position
	var top := maxf(from.y, to.y) + clear
	var vy := sqrt(2.0 * gravity * (top - from.y))
	var t := vy / gravity + sqrt(2.0 * maxf(top - to.y, 0.1) / gravity)
	velocity = Vector3((to.x - from.x) / t, vy, (to.z - from.z) / t)
	_leaping = true
	_leap_land_t = 0.25
	Sfx.play("jump", global_position, 0.6, 0.8)
	if to.y - from.y > 3.0:   # two high: a double jump puff half way
		get_tree().create_timer(vy / gravity * 0.6, false, true).timeout.connect(func() -> void:
			if is_instance_valid(self) and not health.is_dead:
				Fx.shockwave(global_position, 1.2, Color(0.8, 0.9, 1.0)))


func _face_to(at: Vector3, delta: float, rate := 10.0) -> void:
	var d := at - global_position
	d.y = 0.0
	_face(d, delta, rate)


# ---------------------------------------------------------------- recover: the hunt

func _recover_enter() -> void:
	current_attack = &""
	_recover_len = recover_time * randf_range(0.7, 1.3)


func _recover_update(delta: float) -> void:
	_t += delta
	if not active:
		velocity.x = 0.0
		velocity.z = 0.0
		_go(&"idle")
		return
	var p := _player()
	if p == null:
		return
	# hurt: run off and drink
	if flasks_left > 0 and not drinking and health.health / health.max_health <= _heal_from - heal_after and _t > 0.3:
		_go(&"heal")
		return
	if aware == &"spotted":
		_hunt_spotted(p, delta)
	else:
		_hunt_search(p, delta)


## It has you: keep the range its gun wants, strafing, and fire when it can.
func _hunt_spotted(p: Node3D, delta: float) -> void:
	var to := p.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if not sees:   # spotted, but you broke its line: go to where it saw you (or flare it)
		_face_to(last_known, delta, 6.0)
		if _flare_cd <= 0.0 and _lost_t > 0.8 and dist < 34.0 and _t > 0.4:
			_go(&"flare")
			return
		_run_to(last_known, delta)
		return
	_face_to(p.global_position, delta, 9.0)
	# punish a heal it sees
	if punish_heals and p.is_using_item() and _t > 0.15:
		_log("heal_punished")
		_go(&"rail" if dist > 20.0 else &"burst")
		return
	var want := _gun_for(dist)
	if weapon != want and _swap_t <= 0.0 and not reloading:
		_swap(want)
	if reloading or _ammo.get(weapon, 1) <= 0:
		if not reloading:
			_reload()
		# reloading: back off toward cover
		_keep_range(p, to, dist, 22.0, delta)
		return
	var keep := {RIFLE: 16.0, SHOTGUN: 6.0, RAIL: 30.0, SWORD: 2.5}[want] as float
	_keep_range(p, to, dist, keep, delta)
	if _t >= _recover_len / _speed() and _swap_t <= 0.0:
		_go(_pick_attack(dist))


func _keep_range(p: Node3D, to: Vector3, dist: float, keep: float, delta: float) -> void:
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = -_strafe if randf() < 0.6 else _strafe
		_strafe_t = randf_range(0.7, 1.6)
	var fwd := to / maxf(dist, 0.01)
	var move := fwd.cross(Vector3.UP) * _strafe * 0.7
	if dist > keep + 3.0:
		move += fwd
	elif dist < keep - 3.0:
		move -= fwd
	if _wall_in(move, 1.5):
		_strafe = -_strafe
	var goal := global_position + move.normalized() * 4.0
	if dist > keep + 6.0:
		goal = p.global_position
	_run_to(goal, delta, run_speed * (0.75 if dist < keep + 6.0 else 1.0), 0.3)


## It doesn't have you: go to where it thinks you are, look round there, then the spots
## you like best. Lights a doubtful corner with a flare now and then.
func _hunt_search(p: Node3D, delta: float) -> void:
	_search_t += delta
	var target := last_known
	if _search_t > search_time:   # gave up on that spot: your favourite places
		if _search_spots.is_empty():
			_search_spots = _favourite_spots()
		target = _search_spots[0] if not _search_spots.is_empty() else last_known
	var there := _run_to(target, delta, run_speed * 0.85)
	var look := target if not there else global_position - global_basis.z.rotated(Vector3.UP, sin(_t * 1.3) * 1.2) * 4.0
	if not there:
		var v := Vector3(velocity.x, 0, velocity.z)
		look = global_position + v if v.length() > 0.5 else target
	_face_to(look, delta, 5.0)
	if there:
		if _search_t > search_time and not _search_spots.is_empty():
			_search_spots.remove_at(0)
			if _search_spots.is_empty():
				_search_t = 0.0
				last_known = _favourite_spots()[0] if not _favourite_spots().is_empty() else last_known
		elif _search_t <= search_time and _t > 1.5 and global_position.distance_to(last_known) < 3.0:
			# looked here: peek round the nearest corners
			_search_t = maxf(_search_t, search_time * 0.6)
	if int(_search_t * 0.5) != int((_search_t - delta) * 0.5):
		Sfx.play("shrike_call", global_position, 0.7)
	if _flare_cd <= 0.0 and _search_t > 2.0 and global_position.distance_to(target) < 30.0 and randf() < delta * 0.35:
		_go(&"flare")


## Where you spent the most time lately (4 m cells), most first.
func _favourite_spots() -> Array[Vector3]:
	var cells := _heat.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(_heat[a]) > float(_heat[b]))
	var out: Array[Vector3] = []
	for c: Vector2i in cells.slice(0, 3):
		var at := Vector3(c.x * 4.0 + 2.0, 0.0, c.y * 4.0 + 2.0)
		if _arena != null:
			at.y = _arena.top_at(at)
		out.append(at)
	return out


func _gun_for(dist: float) -> int:
	if dist < 3.2:
		return SWORD
	if dist < 9.0:
		return SHOTGUN
	if dist > 28.0:
		return RAIL
	return RIFLE


func _swap(to: int) -> void:
	_swap_to = to
	_swap_t = swap_time
	_guns[weapon].visible = false
	Sfx.play("guard_up", global_position, 0.6)


func _reload() -> void:
	if weapon == SWORD or reloading:
		return
	reloading = true
	open = true
	_reload_t = reload_time
	Sfx.play("reload", global_position, 0.7)


func _attack_weights(dist: float) -> Dictionary:
	if not sees:
		return {&"flare": 1.0} if _flare_cd <= 0.0 else {}
	var w := {}
	match _gun_for(dist):
		SWORD: w = {&"slash": 1.0, &"blast": 0.3}
		SHOTGUN: w = {&"blast": 1.0, &"slash": 0.35 if dist < 6.0 else 0.0}
		RIFLE: w = {&"burst": 1.0, &"rail": 0.25 if dist > 18.0 else 0.0}
		RAIL: w = {&"rail": 1.0, &"burst": 0.4}
	var p := _player()
	if p != null and global_position.y - p.global_position.y > 2.0 and dist < 14.0:
		w[&"drop"] = 1.2
	for k: StringName in w.keys():
		if w[k] <= 0.0:
			w.erase(k)
	return w


## Change to the attack's gun first (you see it), then the attack's tell.
func _arm(attack: StringName) -> bool:
	var want: int = ATTACK_GUN.get(attack, weapon)
	if weapon != want:
		if _swap_t <= 0.0:
			_swap(want)
		return false
	return _swap_t <= 0.0


# ---------------------------------------------------------------- rifle burst

func _burst_enter() -> void:
	_begin_attack(&"burst")
	_shots_left = rifle_burst


func _burst_update(delta: float) -> void:
	_t += delta
	var p := _player()
	if p == null:
		return
	_face_to(p.global_position, delta, 14.0)
	_slow(delta)
	match _step:
		0:
			if _arm(&"burst"):
				_step = 1
				_t = 0.0
				_glint()
		1:
			_tell_k = minf(_t / (rifle_glint / _speed()), 1.0)
			if _t >= rifle_glint / _speed():
				if not sees:
					_after()
					return
				_step = 2
				_t = 0.0
		2:
			if _t >= 0.09 or _shots_left == rifle_burst:
				_t = 0.0
				_fire_bullet(p, rifle_damage, rifle_speed, 1.2, Color(1.0, 0.75, 0.3), "shot")
				_shots_left -= 1
				if _shots_left <= 0:
					_ammo[RIFLE] = int(_ammo[RIFLE]) - 1
					_step = 3
		3:
			if _t > 0.25:
				_after()


func _glint() -> void:
	Sfx.play("glint", global_position, 0.8)
	_muzzle_light.light_energy = 2.5
	_muzzle_light.light_color = Color(1.0, 0.85, 0.5)


## Fire one bullet (a visible tracer) at you, leading you a little.
func _fire_bullet(p: Node3D, dmg: float, spd: float, spread_deg: float, color: Color, sound: String) -> void:
	var from := _muzzle()
	var at := p.global_position + Vector3.UP * 1.0
	at += p.velocity * (from.distance_to(at) / spd) * 0.5
	var dir := (at - from).normalized()
	dir = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-spread_deg, spread_deg))).rotated(global_basis.x, deg_to_rad(randf_range(-spread_deg, spread_deg) * 0.5))
	_projectile(from, dir * spd, dmg, 0.13, color)
	Sfx.play(sound, from, 0.75, 1.1)
	_muzzle_light.light_energy = 4.0
	_muzzle_light.light_color = color


func _projectile(from: Vector3, vel: Vector3, dmg: float, radius: float, color: Color) -> Projectile:
	var pr := Projectile.new()   # not shoot(): that also cues the generic boss shot (each gun has its own sound)
	pr.velocity = vel
	pr.damage = dmg
	pr.radius = radius
	pr.source = self
	pr.glow_light = false
	pr.label = "shrike %s" % (GUN_NAMES[weapon] if current_attack != &"" else "shot")
	get_tree().current_scene.add_child(pr)
	pr.global_position = from
	var tracer := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius * 0.6
	cm.height = clampf(vel.length() * 0.03, 0.6, 4.0)
	tracer.mesh = cm
	tracer.material_override = Fx.unshaded(color)
	tracer.rotation.x = PI * 0.5
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pr._ball.material_override = Fx.unshaded(color)
	pr._ball.scale = Vector3.ONE * radius * 1.6
	pr.add_child(tracer)
	pr.look_at(from + vel, Vector3.UP if absf(vel.normalized().y) < 0.95 else Vector3.RIGHT)
	return pr


func _slow(delta: float) -> void:
	if is_on_floor() and _dash_t <= 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)


func _after() -> void:
	_tell_k = 0.0
	_go(&"recover")


# ---------------------------------------------------------------- shotgun blast

func _blast_enter() -> void:
	_begin_attack(&"blast")


func _blast_update(delta: float) -> void:
	_t += delta
	var p := _player()
	if p == null:
		return
	_face_to(p.global_position, delta, 14.0)
	match _step:
		0:
			_slow(delta)
			if _arm(&"blast"):
				_step = 1
				_t = 0.0
				var d := global_position.distance_to(p.global_position)
				if d > 6.0 and dash_left >= 1.0:   # dash in
					_dash(p.global_position - global_position)
				Sfx.play("pump", global_position, 0.9)
		1:
			_slow(delta)
			_tell_k = minf(_t / (shotgun_tell / _speed()), 1.0)
			if _t >= shotgun_tell / _speed():
				if sees:
					var from := _muzzle()
					var base := (p.global_position + Vector3.UP * 1.0 - from).normalized()
					for i in shotgun_pellets:
						var dir := base.rotated(Vector3.UP, deg_to_rad(randf_range(-shotgun_spread, shotgun_spread))).rotated(global_basis.x, deg_to_rad(randf_range(-shotgun_spread, shotgun_spread) * 0.6))
						_projectile(from, dir * 48.0, shotgun_damage, 0.12, Color(1.0, 0.45, 0.7))
					Sfx.play("shotgun", from, 0.9)
					_muzzle_light.light_energy = 6.0
					_muzzle_light.light_color = Color(1.0, 0.6, 0.7)
					_ammo[SHOTGUN] = int(_ammo[SHOTGUN]) - 1
				_step = 2
				_t = 0.0
		2:
			_slow(delta)
			if _t > 0.35:
				_after()


# ---------------------------------------------------------------- rail

func _rail_enter() -> void:
	_begin_attack(&"rail")


func _rail_update(delta: float) -> void:
	_t += delta
	var p := _player()
	if p == null:
		return
	_slow(delta)
	match _step:
		0:
			_face_to(p.global_position, delta, 12.0)
			if _arm(&"rail"):
				_step = 1
				_t = 0.0
				Sfx.play("rail_charge", global_position, 0.9, 0.9)
				_hint("rail", "MOVE ON WHITE", Color(1.0, 0.4, 0.4))
		1:   # the laser follows you
			_face_to(p.global_position, delta, 12.0)
			_aim_at = p.global_position + Vector3.UP * 1.1
			_tell_k = minf(_t / (rail_charge / _speed()), 1.0)
			_coil_mat.emission_energy_multiplier = _tell_k * 4.0
			_show_laser(_aim_at, Color(1.0, 0.15, 0.1, 0.35 + 0.4 * _tell_k))
			if _t >= rail_charge / _speed():
				if not sees:
					_after()
					return
				_step = 2
				_t = 0.0
				Sfx.play("rail_ready", global_position, 0.9)
		2:   # locked: it holds still
			var dir := (_aim_at - _muzzle()).normalized()
			_show_laser(_muzzle() + dir * 80.0, Color(1.0, 1.0, 1.0, 0.85))
			if _t >= rail_lock:
				_laser.visible = false
				_projectile(_muzzle(), dir * rail_speed, rail_damage, 0.22, Color(0.6, 1.0, 0.4))
				Sfx.play("rail", global_position, 0.9)
				_muzzle_light.light_energy = 7.0
				_muzzle_light.light_color = Color(0.6, 1.0, 0.5)
				_coil_mat.emission_energy_multiplier = 0.0
				_ammo[RAIL] = 0
				_step = 3
				_t = 0.0
		3:
			if _t > 0.4:
				_after()


func _show_laser(to: Vector3, c: Color) -> void:
	var from := _muzzle()
	var q := PhysicsRayQueryParameters3D.create(from, from + (to - from).normalized() * 90.0)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit["position"] if not hit.is_empty() else from + (to - from).normalized() * 90.0
	_laser.visible = true
	_laser_mat.albedo_color = c
	var len := from.distance_to(end)
	_laser.global_transform = Transform3D(Basis.looking_at(end - from, Vector3.UP if absf((end - from).normalized().y) < 0.95 else Vector3.RIGHT).scaled(Vector3(1, 1, len)), (from + end) * 0.5)


# ---------------------------------------------------------------- sword

func _slash_enter() -> void:
	_begin_attack(&"slash")
	_feint = randf() < feint_chance
	_hit_done = false


func _slash_update(delta: float) -> void:
	_t += delta
	var p := _player()
	if p == null:
		return
	var to := p.global_position - global_position
	to.y = 0.0
	match _step:
		0:
			_slow(delta)
			_face_to(p.global_position, delta, 12.0)
			if _arm(&"slash"):
				_step = 1
				_t = 0.0
				Sfx.play("draw", global_position, 0.8)
		1:   # blade raised; it closes in
			_face_to(p.global_position, delta, 14.0)
			_arm_pose = minf(_t / 0.15, 1.0)
			var tell := sword_tell / _speed() * (0.6 if _feint else 1.0)
			_tell_k = minf(_t / tell, 1.0)
			_blade_mat.emission_energy_multiplier = 0.6 + _tell_k * (1.0 if _feint else 5.0)
			var stop := 2.0 if not _feint else 3.4
			if to.length() > stop:
				var dir := to.normalized() * run_speed * 1.3
				velocity.x = dir.x
				velocity.z = dir.z
			else:
				_slow(delta)
			if _t >= tell:
				if _feint:   # it stops short: the fake. The real cut comes next.
					_feint = false
					_t = 0.0
					_arm_pose = 0.4
					Sfx.play("guard_up", global_position, 0.8, 1.3)
					return
				_step = 2
				_t = 0.0
				var lunge := to.normalized() * 14.0
				velocity.x = lunge.x
				velocity.z = lunge.z
				Sfx.play("slash", global_position)
		2:   # the cut
			_arm_pose = lerpf(1.0, -1.0, minf(_t / 0.12, 1.0))
			_slow(delta)
			if not _hit_done and _t >= 0.06:
				_hit_done = true
				if to.length() < 2.8 and (-global_basis.z).dot(to.normalized()) > 0.3:
					if _player_countering(p):
						_countered()
						return
					p.take_hit(sword_damage, to.normalized(), "shrike sword")
					p.launch(to.normalized() * 8.0 + Vector3.UP * 3.0)
				else:   # missed: open for a moment
					_set_open(0.8)
			if _t > 0.45:
				_blade_mat.emission_energy_multiplier = 0.6
				_after()


## Your punch or slash met its cut: staggered (stunned), open.
func _player_countering(p: Node3D) -> bool:
	var to: Vector3 = (global_position + Vector3.UP - p.camera.global_position).normalized()
	var facing: float = to.dot(-p.camera.global_basis.z)
	if p.melee != null and p.melee.enabled and p.melee.since_punch <= 0.25 and facing >= p.melee.cone * 0.8:
		return true
	var sw = p.sword
	return sw != null and sw.in_hand() and sw.since_swing <= 0.25 and facing >= maxf(sw.arc, 0.3)


func _countered() -> void:
	parried += 1
	Sfx.play("clang", global_position)
	Fx.hitstop(0.1)
	Fx.shake(0.4)
	_log("shrike_countered")
	_go(&"stunned")


# ---------------------------------------------------------------- flare

func _flare_enter() -> void:
	_begin_attack(&"flare")
	_flare_cd = flare_every / _speed()


func _flare_update(delta: float) -> void:
	_t += delta
	_slow(delta)
	var target := last_known
	var favs := _favourite_spots()
	if aware != &"spotted" and not favs.is_empty() and _search_t > search_time:
		target = favs[0]
	_face_to(target, delta, 10.0)
	_arm_pose = 0.6 * minf(_t / 0.3, 1.0)
	if _step == 0 and _t >= 0.35:
		_step = 1
		var fl := ShrikeFlare.new()
		fl.fuse = flare_fuse
		fl.damage = flare_damage
		fl.burn = flare_burn
		get_tree().current_scene.add_child(fl)
		var from := global_position + Vector3.UP * 1.8
		fl.global_position = from
		# an arc that lands at the target, peaking well over the containers
		var top := maxf(from.y, target.y) + 4.5
		var vy := sqrt(2.0 * 22.0 * (top - from.y))
		var t := vy / 22.0 + sqrt(2.0 * maxf(top - target.y, 0.1) / 22.0)
		fl.velocity = Vector3((target.x - from.x) / t, vy, (target.z - from.z) / t)
		Sfx.play("swing", from, 0.8, 0.7)
	if _t > 0.7:
		_after()


# ---------------------------------------------------------------- drop (from up high)

func _drop_enter() -> void:
	_begin_attack(&"drop")
	var p := _player()
	_aim_at = p.global_position if p != null else global_position


func _drop_update(delta: float) -> void:
	_t += delta
	var p := _player()
	match _step:
		0:   # crouch at the edge, a red disc under you
			_slow(delta)
			_face_to(_aim_at, delta, 12.0)
			_crouch = minf(_t / 0.3, 1.0) * 0.6
			if p != null and _t < drop_windup * 0.7 / _speed():
				_aim_at = p.global_position
			_disc.visible = true
			_disc.global_position = _aim_at + Vector3.UP * 0.05
			_tell_k = minf(_t / (drop_windup / _speed()), 1.0)
			if _t >= drop_windup / _speed():
				_step = 1
				_t = 0.0
				_jump_to(_aim_at, 2.5)
				Sfx.play("charge_windup", global_position, 0.6, 1.4)
		1:   # in the air, then the slam
			_crouch = 0.0
			if _t > 0.2 and is_on_floor():
				_disc.visible = false
				_leaping = false
				Fx.shockwave(global_position + Vector3.UP * 0.1, 3.0, Color(1.0, 0.4, 0.3))
				Fx.shake(0.5)
				Sfx.play("slam", global_position, 0.8)
				if p != null and p.global_position.distance_to(global_position) < 3.2:
					var away := p.global_position - global_position
					away.y = 0.0
					p.take_hit(drop_damage, away.normalized(), "shrike drop")
					p.launch(away.normalized() * 10.0 + Vector3.UP * 6.0)
				_set_open(1.0)
				_step = 2
				_t = 0.0
			elif _t > 3.0:
				_disc.visible = false
				_after()
		2:
			_slow(delta)
			_crouch = maxf(0.7 - _t, 0.0)
			if _t > 0.7:
				_after()


func _set_open(t: float) -> void:
	open = true
	_open_t = maxf(_open_t, t)


# ---------------------------------------------------------------- heal: it runs off to drink

func _heal_enter() -> void:
	_begin_attack(&"heal")
	_cover = _hide_spot()
	Sfx.play("shrike_call", global_position, 1.0, 0.8)


## A spot out of your sight, not too close to you, not too far from it.
func _hide_spot() -> Vector3:
	var p := _player()
	if _arena == null or p == null:
		return global_position - global_basis.z * -8.0
	var eye := p.global_position + Vector3.UP * 1.6
	var best := global_position
	var best_score := -INF
	var space := get_world_3d().direct_space_state
	for s: Vector3 in _arena.cover_spots():
		var d_me := s.distance_to(global_position)
		var d_you := s.distance_to(p.global_position)
		if d_me > 30.0 or d_you < 10.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, s + Vector3.UP * 1.0)
		q.collision_mask = 1
		q.exclude = [p.get_rid()]
		var hidden := not space.intersect_ray(q).is_empty()
		var score := d_you * 0.5 - d_me * 0.4 + (20.0 if hidden else 0.0) + (8.0 if not _arena.is_lit(s + Vector3.UP) else 0.0)
		if score > best_score:
			best_score = score
			best = s
	return best


func _heal_update(delta: float) -> void:
	_t += delta
	match _step:
		0:   # run (dash when it can) to the spot
			var there := _run_to(_cover, delta, run_speed * 1.1, 1.0)
			var v := Vector3(velocity.x, 0, velocity.z)
			if v.length() > 0.5:
				_face(v, delta, 10.0)
			if dash_left >= 1.5 and sees and _t > 0.3 and v.length() > 3.0:
				_dash(v)
			if there or _t > 7.0:
				_step = 1
				_t = 0.0
				drinking = true
				open = true
				_flask.visible = true
				_flask_light.visible = true
				Sfx.play("flask", global_position)
		1:   # kneel and drink
			_slow(delta)
			_crouch = minf(_t / 0.25, 1.0)
			_flask_light.light_energy = 1.5 + sin(_t * 12.0) * 0.5
			if _t >= drink_time:
				var gain := heal_share * health.max_health
				health.health = minf(health.health + gain, health.max_health)
				flasks_left -= 1
				drinks += 1
				_heal_from = health.health / health.max_health
				Fx.kill_burst(global_position + Vector3.UP * 1.2, Color(0.4, 1.0, 0.5), [Color(0.4, 1.0, 0.5), Color(0.7, 1.0, 0.75)])
				Fx.damage_number(global_position + Vector3.UP * 2.2, gain, false, 1.0)
				_log("shrike_drank", {"left": flasks_left})
				_stop_drink()
				_step = 2
				_t = 0.0
		2:
			_crouch = maxf(1.0 - _t * 3.0, 0.0)
			if _t > 0.35:
				_after()


func _stop_drink() -> void:
	drinking = false
	open = reloading or _open_t > 0.0
	_flask.visible = false
	_flask_light.visible = false
	_crouch = 0.0


## You hit it while it drank: the flask is wasted.
func _waste_flask() -> void:
	flasks_left -= 1
	wasted += 1
	_heal_from = health.health / health.max_health   # it won't try again at once
	pop_word("WASTED!", Color(0.5, 1.0, 0.5))
	Sfx.play("crack", global_position)
	_log("shrike_wasted", {"left": flasks_left})
	_stop_drink()
	_go(&"recover")


# ---------------------------------------------------------------- echoes (phase 3)

func _spawn_echo() -> void:
	if get_tree().get_nodes_in_group("shrike_echoes").size() >= echoes or _trail.size() < 160:
		return
	# a stretch of your path from 10 to 60 s ago, about 6 s long
	var newest := _trail.size() - 100
	var oldest := maxi(0, _trail.size() - 600)
	var start := randi_range(oldest, maxi(oldest, newest - 60))
	var seg: Array = _trail.slice(start, start + 60)
	if seg.size() < 20:
		return
	var e := ShrikeEcho.new()
	e.path = seg
	e.damage = echo_damage
	e.boss = self
	get_tree().current_scene.add_child(e)
	echoes_made += 1
	Sfx.play("whistle", seg[0], 0.6, 1.6)
	_hint("echo", "ONE HIT BREAKS THEM", Color(0.5, 0.95, 1.0), seg[0] + Vector3.UP * 2.4)   # over the echo, not over SHRIKE (that would give it away through walls)


# ---------------------------------------------------------------- damage

func _hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	var m := 1.0
	if (at - (global_position + Vector3.UP * HEAD_Y)).length() < HEAD_R + 0.15:
		m *= head_mult
		r.crit = true
	if aware != &"spotted" and active:
		m *= ambush_mult
		ambushes += 1
		r.crit = true
		pop_word("UNSEEN!", Color(0.6, 0.9, 1.0))
		_log("shrike_ambush")
	elif open or stunned:
		m *= open_mult
	r.damage = amount * m
	var was_drinking := drinking
	r.killed = health.take_damage(r.damage, at, r.crit)
	if not r.killed:
		_alerted_by_hit()
		if was_drinking:
			_waste_flask()
	_after_hit(r)
	return r


func _punch(amount: float, at: Vector3) -> HitResult:
	return take_hit(amount, at)


func _hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_hit(amount, at)


func _parry_hit(amount: float, at: Vector3, _kind := 1) -> HitResult:
	return take_hit(amount, at)


func _after_hit(r: HitResult) -> void:
	if r.killed:
		return
	var share := health.health / health.max_health
	if phase == 1 and share <= phase2_at:
		_enter_phase2()
	if phase == 2 and share <= phase3_at:
		_enter_phase3()


func _enter_phase2() -> void:
	phase = 2
	Fx.shake(0.6)
	pop_word("LIGHTS OUT", Color(1.0, 0.3, 0.25))
	if _arena != null:
		_arena.power_off()
		if crane:
			_arena.crane_move(0)
	_heal_from = minf(_heal_from, health.health / health.max_health + heal_after * 0.5)
	phase_changed.emit(2)


func _enter_phase3() -> void:
	phase = 3
	Fx.shake(0.6)
	pop_word("ECHOES", Color(0.5, 0.95, 1.0))
	_echo_t = 1.5
	if _arena != null and crane:
		_arena.crane_move(1)
	phase_changed.emit(3)


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.0)
	for m: StandardMaterial3D in _mats:
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 0.7
	var tw := create_tween()
	tw.tween_method(func(e: float) -> void:
		for m: StandardMaterial3D in _mats:
			m.emission_energy_multiplier = e, 0.7, 0.0, 0.12)


func _on_died(_crit: bool) -> void:
	active = false
	_go(&"dead")
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	Fx.hitstop(0.25, 0.05)
	Fx.shake(0.9)
	Sfx.play("boss_death", global_position)
	_dead_t = 0.0
	_ghost.visible = false
	_mark.visible = false
	_laser.visible = false
	for e: Node in get_tree().get_nodes_in_group("shrike_echoes"):
		(e as ShrikeEcho).die()
	defeated.emit()


func _death_anim(delta: float) -> void:
	if _dead_t < 0.0:
		return
	_dead_t += delta
	velocity = Vector3.ZERO
	_crouch = minf(_dead_t / 0.5, 1.0)
	_lean.x = lerpf(_lean.x, 0.0 if _dead_t < 0.9 else 1.3, 1.0 - exp(-6.0 * delta))
	_animate(delta)
	if _dead_t > 1.6 and visual.visible:
		visual.visible = false
		for i in 3:
			Fx.kill_burst(global_position + Vector3(randf_range(-0.4, 0.4), 0.6 + i * 0.4, randf_range(-0.4, 0.4)), [GREY, PALE, BLACK][i], [GREY, PALE, BLACK])   # feathers


# ---------------------------------------------------------------- run UI

func status_text() -> String:
	if drinking:
		return "DRINKING — STOP IT!"
	if state_name() == &"heal":
		return "IT RAN OFF TO DRINK"
	if reloading:
		return "RELOADING — PUSH IN"
	match aware:
		&"spotted":
			return "IT SEES YOU"
		&"search":
			return "IT LOST YOU — UNSEEN HITS x2"
	return "IT DOESN'T SEE YOU — UNSEEN HITS x2"


func shell_state() -> Array:
	return [flasks_left, flasks]


func shell_label() -> String:
	return status_text() + " · FLASKS"


func is_open() -> bool:
	return open or stunned


func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 0.45, base + Vector3.UP * 1.45, 0.42]


func _hint(key: String, text: String, color: Color, at = null) -> void:   # once per fight, short (the status line by the boss bar says the rest)
	if hints.has(key):
		return
	hints[key] = true
	pop_word(text, color)
	if at is Vector3:   # (pop_word puts its label over SHRIKE: move it)
		var l := get_child(get_child_count() - 1) as Label3D
		if l != null:
			l.global_position = at


func _idle_anim(_t2: float) -> void:
	pass


# ---------------------------------------------------------------- looks

func _mat(c: Color, emit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


func _flesh(c: Color) -> StandardMaterial3D:   # body materials: flash white when hit
	var m := _mat(c)
	_mats.append(m)
	return m


func _mesh_part(mesh: Mesh, mat: Material, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _cap(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	m.radial_segments = 12
	m.rings = 4
	return m


func _boxm(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


## A limb segment: its mesh is placed between two points every frame (see _place_bone).
func _bone(key: String, r: float, len: float, mat: Material) -> void:
	_bones[key] = _mesh_part(_cap(r, len + r * 2.0), mat, visual)


func _build_looks() -> void:
	var mantle := _flesh(GREY)
	var pale := _flesh(PALE)
	var black := _flesh(BLACK)
	var cloth := _flesh(Color(0.17, 0.18, 0.22))
	# torso (placed every frame), a pale bib in front, folded black wings on the back
	_bone("torso", 0.23, 0.4, mantle)
	_bone("pelvis", 0.17, 0.08, cloth)
	var bib := _mesh_part(_boxm(Vector3(0.26, 0.36, 0.06)), pale, _bones["torso"], Vector3(0, 0.02, -0.18))
	bib.rotation.x = -0.05
	for s in [-1.0, 1.0]:
		var w := _mesh_part(_boxm(Vector3(0.2, 0.66, 0.07)), black, _bones["torso"], Vector3(s * 0.13, -0.06, 0.24))
		w.rotation = Vector3(0.12, s * 0.35, s * 0.1)
		_mesh_part(_boxm(Vector3(0.16, 0.11, 0.075)), pale, w, Vector3(0, 0.14, 0.004))
		_wings.append(w)
	# tail feathers: two long black blades with white tips, they swing as it runs
	for s in [-1.0, 1.0]:
		var t := _mesh_part(_boxm(Vector3(0.07, 0.035, 0.7)), black, visual)
		_mesh_part(_boxm(Vector3(0.075, 0.04, 0.12)), pale, t, Vector3(0, 0, 0.32))
		t.set_meta("side", s)
		_tail.append(t)
	# limbs
	for s in ["l", "r"]:
		_bone("thigh_" + s, 0.11, 0.44, cloth)
		_bone("shin_" + s, 0.085, 0.46, cloth)
		_bone("foot_" + s, 0.07, 0.17, black)
		_bone("upper_" + s, 0.085, 0.27, mantle)
		_bone("fore_" + s, 0.07, 0.26, mantle)
		_bone("hand_" + s, 0.065, 0.02, black)
	# head: grey, the black bandit mask through the eyes, a hooked beak, a swept crest
	_head = Node3D.new()
	_head.name = "Head"
	visual.add_child(_head)
	var hs := SphereMesh.new()
	hs.radius = HEAD_R
	hs.height = HEAD_R * 2.0
	hs.radial_segments = 16
	hs.rings = 8
	_mesh_part(hs, mantle, _head)
	var throat := SphereMesh.new()
	throat.radius = HEAD_R * 0.85
	throat.height = HEAD_R * 1.5
	_mesh_part(throat, pale, _head, Vector3(0, -0.06, -0.05))
	var mask := _mesh_part(_boxm(Vector3(0.43, 0.075, 0.3)), black, _head, Vector3(0, 0.03, -0.06))
	mask.rotation.x = 0.08
	_eye_mat = _mat(EYE_COLOR, EYE_COLOR, 2.0)
	var es := SphereMesh.new()
	es.radius = 0.028
	es.height = 0.056
	for s in [-1.0, 1.0]:
		_mesh_part(es, _eye_mat, _head, Vector3(s * 0.1, 0.04, -0.19))
	var beak := _mesh_part(_boxm(Vector3(0.06, 0.06, 0.14)), black, _head, Vector3(0, -0.02, -0.24))
	beak.rotation.x = 0.25
	var hook := _mesh_part(_boxm(Vector3(0.045, 0.07, 0.04)), black, _head, Vector3(0, -0.06, -0.3))
	hook.rotation.x = 0.4
	var crest := _mesh_part(_boxm(Vector3(0.04, 0.05, 0.3)), mantle, _head, Vector3(0, 0.17, 0.12))
	crest.rotation.x = 0.45
	var hc := SphereShape3D.new()
	hc.radius = HEAD_R + 0.04
	_head_shape = CollisionShape3D.new()
	_head_shape.name = "HeadShape"
	_head_shape.shape = hc
	_head_shape.position = Vector3(0, HEAD_Y, 0)
	add_child(_head_shape)
	_build_guns()
	# the flask (heals): a green glow at its mouth while it drinks
	var fm := CylinderMesh.new()
	fm.top_radius = 0.04
	fm.bottom_radius = 0.07
	fm.height = 0.18
	_flask = _mesh_part(fm, _mat(Color(0.4, 1.0, 0.5), Color(0.3, 1.0, 0.4), 3.0), visual)
	_flask.visible = false
	_flask_light = OmniLight3D.new()
	_flask_light.light_color = Color(0.4, 1.0, 0.5)
	_flask_light.omni_range = 5.0
	_flask_light.visible = false
	_flask.add_child(_flask_light)
	# the rail's laser (world space)
	_laser_mat = _mat(Color(1.0, 0.1, 0.1, 0.6))
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser = _mesh_part(_boxm(Vector3(0.025, 0.025, 1.0)), _laser_mat, self)
	_laser.top_level = true
	_laser.visible = false
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.omni_range = 6.0
	_muzzle_light.light_energy = 0.0
	add_child(_muzzle_light)
	# "?" / "!" over its head, dash pips under it
	_mark = Label3D.new()
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.font_size = 110
	_mark.outline_size = 24
	_mark.pixel_size = 0.004
	_mark.position = Vector3(0, 2.45, 0)
	add_child(_mark)
	_pip_on = _mat(Color(0.4, 0.95, 1.0), Color(0.4, 0.95, 1.0), 2.5)
	_pip_off = _mat(Color(0.15, 0.17, 0.22))
	var pm := SphereMesh.new()
	pm.radius = 0.035
	pm.height = 0.07
	for i in 3:
		var pip := _mesh_part(pm, _pip_on, self, Vector3((i - 1) * 0.11, 2.12, 0))
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pips.append(pip)
	# the ghost: where it thinks you are (a faint figure, seen through walls)
	_ghost_mat = _mat(Color(0.8, 0.9, 1.0, 0.15))
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.no_depth_test = true
	_ghost = Node3D.new()
	_ghost.top_level = true
	add_child(_ghost)
	_mesh_part(_cap(0.3, 1.2), _ghost_mat, _ghost, Vector3(0, 0.95, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gh := SphereMesh.new()
	gh.radius = 0.2
	gh.height = 0.4
	_mesh_part(gh, _ghost_mat, _ghost, Vector3(0, 1.75, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	# the drop's landing disc
	var dm := CylinderMesh.new()
	dm.top_radius = 3.0
	dm.bottom_radius = 3.0
	dm.height = 0.03
	var dmat := _mat(Color(1.0, 0.15, 0.15, 0.4))
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc = _mesh_part(dm, dmat, self)
	_disc.top_level = true
	_disc.visible = false
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_show_gun()


## Its four weapons, the same shapes and colours as yours (you know what's coming).
func _build_guns() -> void:
	var steel := _mat(Color(0.2, 0.2, 0.26))
	steel.metallic = 0.6
	var cyan := _mat(Color(0.3, 0.9, 1.0), Color(0.3, 0.9, 1.0), 0.6)
	for w in 4:
		var g := Node3D.new()
		g.name = GUN_NAMES[w]
		visual.add_child(g)
		_guns.append(g)
	# rifle: orange body, cyan sight
	_mesh_part(_boxm(Vector3(0.08, 0.12, 0.55)), _mat(Color(1.0, 0.55, 0.15)), _guns[RIFLE], Vector3(0, 0, -0.18))
	_mesh_part(_boxm(Vector3(0.05, 0.05, 0.25)), cyan, _guns[RIFLE], Vector3(0, 0.09, -0.15))
	_mesh_part(_boxm(Vector3(0.035, 0.035, 0.3)), steel, _guns[RIFLE], Vector3(0, 0.01, -0.58))
	# shotgun: pink body, two barrels, cyan pump
	_mesh_part(_boxm(Vector3(0.09, 0.12, 0.45)), _mat(Color(1.0, 0.32, 0.6)), _guns[SHOTGUN], Vector3(0, 0, -0.14))
	for x in [-0.025, 0.025]:
		_mesh_part(_boxm(Vector3(0.045, 0.045, 0.42)), steel, _guns[SHOTGUN], Vector3(x, 0.03, -0.55))
	_mesh_part(_boxm(Vector3(0.11, 0.07, 0.16)), cyan, _guns[SHOTGUN], Vector3(0, -0.04, -0.48))
	# rail: lime body, two prongs, coils that glow as it charges
	_mesh_part(_boxm(Vector3(0.09, 0.12, 0.5)), _mat(Color(0.55, 1.0, 0.3)), _guns[RAIL], Vector3(0, 0, -0.15))
	_coil_mat = _mat(Color(0.3, 0.9, 1.0), Color(0.3, 0.9, 1.0), 0.0)
	for x in [-0.025, 0.025]:
		_mesh_part(_boxm(Vector3(0.022, 0.05, 0.6)), steel, _guns[RAIL], Vector3(x, 0.02, -0.65))
	for z in [-0.5, -0.64, -0.78]:
		_mesh_part(_boxm(Vector3(0.1, 0.09, 0.03)), _coil_mat, _guns[RAIL], Vector3(0, 0.02, z))
	# sword: a long pale blade with a cyan edge
	_blade_mat = _mat(Color(0.86, 0.9, 1.0), Color(0.4, 0.95, 1.0), 0.6)
	_mesh_part(_boxm(Vector3(0.05, 0.05, 0.2)), steel, _guns[SWORD], Vector3(0, 0, 0.02))
	_mesh_part(_boxm(Vector3(0.22, 0.04, 0.05)), steel, _guns[SWORD], Vector3(0, 0, -0.1))
	_mesh_part(_boxm(Vector3(0.025, 0.08, 1.05)), _blade_mat, _guns[SWORD], Vector3(0, 0, -0.64))
	for g: Node3D in _guns:
		for c: Node in g.get_children():
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _show_gun() -> void:
	for w in 4:
		_guns[w].visible = w == weapon and _swap_t <= 0.0


func _muzzle() -> Vector3:
	return _guns[weapon].global_transform * Vector3(0, 0.02, -0.75)


## Puts a limb's mesh between two points (body space).
func _place_bone(key: String, a: Vector3, b: Vector3) -> void:
	var mi: MeshInstance3D = _bones[key]
	var d := b - a
	var len := maxf(d.length(), 0.001)
	var y := d / len
	var ref := Vector3.BACK if absf(y.dot(Vector3.BACK)) < 0.9 else Vector3.UP   # local z = back, x = right (like the body)
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)


## Two-bone reach: from root a toward target t (lengths l1, l2), bending toward `pole`.
## Returns [elbow/knee, the end].
static func _ik(a: Vector3, t: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := t - a
	var dist := clampf(d.length(), 0.01, l1 + l2 - 0.001)
	var dir := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var c := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var ang := acos(c)
	var bend := pole - dir * pole.dot(dir)
	bend = bend.normalized() if bend.length() > 0.001 else Vector3.FORWARD
	var mid := a + (dir * cos(ang) + bend * sin(ang)) * l1
	return [mid, a + dir * dist]


## Every frame: legs run (or tuck in the air, or kneel), the body leans with its speed, the
## arms hold the gun toward what it aims at, the head looks, the tail swings.
func _animate(delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var local_v := global_basis.inverse() * flat
	var spd := flat.length()
	var on_floor := is_on_floor() and not _leaping
	_run_ph += delta * (2.0 + spd * 1.15) * (1.0 if on_floor else 0.0)
	var run_k := clampf(spd / 7.0, 0.0, 1.0)
	if health.is_dead:
		run_k = 0.0
	# lean into the run, bank into turns; a dash leans hard
	var want_lean := Vector2(clampf(-local_v.z * 0.03, -0.3, 0.35) + (0.35 if _dash_t > 0.0 else 0.0), clampf(local_v.x * 0.02, -0.2, 0.2))
	if not health.is_dead:
		_lean = _lean.lerp(want_lean, 1.0 - exp(-8.0 * delta))
	var hips_y := 0.95 - 0.38 * _crouch - 0.04 * run_k * absf(sin(_run_ph * 2.0))
	var hips := Vector3(0, hips_y, 0)
	var spine := Basis.from_euler(Vector3(-_lean.x, 0, -_lean.y))
	var neck := hips + spine * Vector3(0, 0.6, 0)
	_place_bone("pelvis", hips + Vector3(0, -0.04, 0), hips + Vector3(0, 0.06, 0))
	_place_bone("torso", hips + spine * Vector3(0, 0.12, 0), neck - spine * Vector3(0, 0.02, 0))
	# legs: feet step in a cycle while running, tuck in the air, fold when kneeling
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var key := "l" if i == 0 else "r"
		var hip := hips + Vector3(s * 0.11, -0.04, 0)
		var foot: Vector3
		if not on_floor and not health.is_dead:
			foot = hip + Vector3(0, -0.55, -0.15 + s * 0.1)
		elif _crouch > 0.05 and run_k < 0.3:
			foot = Vector3(s * 0.15, 0.07, (0.25 if i == 0 else -0.2) * _crouch)
		else:
			var ph := _run_ph + (PI if i == 1 else 0.0)
			var stride := 0.42 * run_k
			var dir := (local_v / maxf(spd, 0.01)) if spd > 0.3 else Vector3.FORWARD
			var swing := sin(ph) * stride
			var lift := maxf(0.0, cos(ph)) * 0.22 * run_k
			foot = Vector3(s * 0.12, 0.07 + lift, 0) + dir * swing
		var knee_pole := Vector3(0, 0, -1)
		var leg := _ik(hip, foot, 0.44, 0.46, knee_pole)
		_place_bone("thigh_" + key, hip, leg[0])
		_place_bone("shin_" + key, leg[0], leg[1])
		_place_bone("foot_" + key, leg[1], leg[1] + Vector3(0, -0.02, -0.16))
	# aim: where its weapon points (you, the laser's mark, where it looks)
	var p := _player()
	var aim_world := global_position - global_basis.z * 10.0 + Vector3.UP * 1.3
	if p != null and (aware == &"spotted" or current_attack in [&"burst", &"blast", &"rail", &"slash"]):
		aim_world = _aim_at if state_name() == &"rail" and _step >= 1 else p.global_position + Vector3.UP * 1.1
	var aim_local := global_transform.affine_inverse() * aim_world
	var chest := neck - spine * Vector3(0, 0.14, 0)
	var aim_dir := (aim_local - chest).normalized()
	if aim_dir.z > -0.2:   # never aim backwards through itself
		aim_dir = (aim_dir + Vector3(0, 0, -1.2)).normalized()
	# head
	_head.position = neck + spine * Vector3(0, 0.15, 0)
	_head.basis = Basis.looking_at(aim_dir.lerp(Vector3.FORWARD, 0.4), Vector3.UP)
	_head_shape.position = to_local(_head.global_position)
	# weapon + arms
	var gun_t: Transform3D
	var shoulder_r := neck + spine * Vector3(0.21, -0.08, 0)
	var shoulder_l := neck + spine * Vector3(-0.21, -0.08, 0)
	if weapon == SWORD and _swap_t <= 0.0:
		# raised: blade up over the shoulder; cut: swept across and down
		var up := Basis.looking_at(Vector3(0.2, 1.0, -0.4).normalized(), Vector3.BACK)
		var cut := Basis.looking_at(Vector3(-0.6, -0.4, -0.6).normalized(), Vector3.UP)
		var rest := Basis.looking_at(Vector3(0.1, -0.2, -1.0).normalized(), Vector3.UP)
		var b := rest
		var at := shoulder_r + Vector3(0.05, -0.32, -0.25)
		if _arm_pose > 0.0:
			b = rest.slerp(up, _arm_pose)
			at = at.lerp(shoulder_r + Vector3(0.1, 0.2, 0.0), _arm_pose)
		elif _arm_pose < 0.0:
			b = rest.slerp(cut, -_arm_pose)
			at = at.lerp(shoulder_r + Vector3(-0.35, -0.3, -0.45), -_arm_pose)
		gun_t = Transform3D(b, at)
	else:
		var grip := chest + Vector3(0.12, -0.05, 0) + aim_dir * 0.3
		if weapon == RAIL or state_name() == &"rail":
			grip = chest + Vector3(0.1, 0.08, 0) + aim_dir * 0.25   # shouldered
		if reloading:
			grip = chest + Vector3(0.1, -0.15, -0.3)
		if _swap_t > 0.0:
			grip = chest + Vector3(0.2, -0.35, -0.1)
		var low := reloading or drinking
		if drinking:   # the gun down at its side, out of the way of the flask
			grip = chest + Vector3(0.26, -0.38, -0.12)
		var gb := Basis.looking_at(aim_dir if not low else Vector3(0.3, -0.5, -0.8).normalized(), Vector3.UP)
		gun_t = Transform3D(gb, grip)
	if _arm_pose > 0.0 and current_attack == &"flare":   # throwing arm up
		gun_t.origin += Vector3(0, 0.25, 0.1) * _arm_pose
	for w in 4:
		_guns[w].transform = gun_t
	var hand_r := gun_t.origin
	var hand_l := gun_t * Vector3(0, -0.04, -0.35)
	if weapon == SWORD or drinking or _swap_t > 0.0:
		hand_l = chest + Vector3(-0.22, -0.3, -0.12)
	if drinking:   # the flask tipped up in front of its beak, neck to its mouth, held from below
		_flask.position = _head.position + Vector3(-0.02, -0.02, -0.36)
		_flask.basis = Basis(Quaternion(Vector3.UP, Vector3(0, -0.45, 0.89).normalized()))
		hand_l = _flask.position + Vector3(-0.02, 0.06, -0.08)
	for side in [["r", shoulder_r, hand_r, 1.0], ["l", shoulder_l, hand_l, -1.0]]:
		var arm := _ik(side[1], side[2], 0.27, 0.26, Vector3(float(side[3]) * 0.6, -1.0, 0.5))
		_place_bone("upper_" + side[0], side[1], arm[0])
		_place_bone("fore_" + side[0], arm[0], arm[1])
		_place_bone("hand_" + side[0], arm[1], arm[1] + Vector3(0, -0.01, -0.02))
	# wings flare out in a dash or a jump; tail feathers swing and trail
	for i in _wings.size():
		var s := -1.0 if i == 0 else 1.0
		_wings[i].rotation.z = lerpf(_wings[i].rotation.z, s * (0.1 + (0.7 if _dash_t > 0.0 or not on_floor else 0.0)), 1.0 - exp(-10.0 * delta))
	for t: MeshInstance3D in _tail:
		var s: float = t.get_meta("side")
		var base := hips + Vector3(s * 0.05, 0.02, 0.14)
		t.position = base + Vector3(0, -0.05, 0.3)
		t.rotation = Vector3(0.55 - run_k * 0.35 + sin(_run_ph * 2.0) * 0.08 * run_k, s * 0.12 + sin(_run_ph) * 0.15 * run_k, 0)
	# tells: eyes, gun glow, muzzle light fading, dash pips
	_muzzle_light.global_position = _muzzle()
	_muzzle_light.light_energy = maxf(_muzzle_light.light_energy - delta * 30.0, 2.5 * _tell_k if current_attack == &"burst" else 0.0)
	for i in _pips.size():
		_pips[i].visible = i < dash_charges and not health.is_dead
		_pips[i].material_override = _pip_on if dash_left >= i + 1.0 else _pip_off


## Dashing: faint copies of it left behind.
var _after_t := 0.0
func _afterimage() -> void:
	_after_t -= get_physics_process_delta_time()
	if _after_t > 0.0:
		return
	_after_t = 0.04
	var ghost := MeshInstance3D.new()
	ghost.mesh = _cap(0.3, 1.7)
	var m := Fx.fading(Color(0.6, 0.85, 1.0, 0.35))
	ghost.material_override = m
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ghost)
	ghost.global_position = global_position + Vector3.UP * 0.9
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "transparency", 1.0, 0.25)
	tw.tween_callback(ghost.queue_free)
