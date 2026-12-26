class_name Fist
extends Ability
## Your punch (F). For a short window after pressing, it hits targets in a cone in front of your view and PARRIES enemy
## shots in reach: they fly back toward whatever is closest to the crosshair, faster and stronger. It parries an
## enemy's own blow too (a leap, a kick: whatever the sword's perfect guard can): punch it as it
## comes and it costs you nothing, throws it back and leaves it down (MoveDef.parry_down). An enemy your parry opened, you rip.
## Its settings are the Lab's Melee section (Weapons > Punch and parry): saved tuning knows it by that name.

signal punched
signal parried(count: int)
signal punch_landed         ## a punch hit something
signal hook_punched   ## punched an enemy you just hooked
signal ripped         ## your hand ripped into an enemy your parry opened

@export_group("Punch")
@export var enabled := true:   ## you can punch (F)
	set(v):
		enabled = v
		_time_glints()
@export var damage := 10.0   ## damage of a punch (10 = a pistol shot)
@export var reach := 2.6   ## how far a punch reaches, in metres
@export_range(0.0, 360.0, 1.0) var punch_width := 113.0   ## how wide a punch hits in front of you, in degrees across: more = wider (180 = everything in front of you)
@export var active_time := 0.14         ## how long a punch can hit and parry, in seconds
@export var cooldown := 0.45   ## seconds before you can punch again

@export_range(0.0, 30.0, 0.5) var punch_push := 7.0   ## how hard a punch shoves what it hits (m/s), less the heavier it is. 0 = it stays where it was

@export_group("Parry")
@export var can_parry := true:   ## your punch can parry at all: blows, cuts and shots. Off: it never parries anything, it only hits. Your sword's guard stays as it is, and the white glint goes by its Perfect Guard Time
	set(v):
		can_parry = v
		_time_glints()
@export var parry_attacks := true:   ## punching an enemy as it strikes (a leap, a kick) parries it: no damage, it's thrown back and lies open. Off: only its shots can be parried
	set(v):
		parry_attacks = v
		_time_glints()
@export_range(0.0, 0.6, 0.01) var parry_window := 0.2:   ## how long after you press a blow that reaches you still counts as parried, in seconds; also how long before an enemy's blow falls your punch already meets it. More = easier. Enemies glint white this long before a blow you can parry (your sword's Perfect Guard Time before it, if that is longer)
	set(v):
		parry_window = v
		_time_glints()
@export_range(0.0, 0.3, 0.01) var parry_late := 0.1   ## press this many seconds too late (it just hit you) and it still counts: you get the health back. 0 = too late is too late
@export_range(0.0, 40.0, 0.5) var parry_push := 16.0   ## how hard a parried enemy is thrown back (m/s), less the heavier it is
@export var parry_reach := 3.2          ## enemy shots within this many metres in front of you can be parried
@export var parry_speed_mult := 2.2   ## how much faster a parried shot flies back (2.2 = a bit over twice as fast)
@export var parry_damage_mult := 2.0   ## how much harder a parried shot hits (2 = twice as hard); parrying a blow does this many times a punch's damage
@export var parry_aim_assist := 0.96    ## how close to your crosshair an enemy must be for a parried shot to aim itself at it (closer to 1 = stricter); otherwise it flies straight ahead
@export var parry_heal := 10.0          ## health you get back for each parry
@export var parry_opens := true   ## a parried blow leaves the enemy alive and down (open for your rip, below) instead of killing it: its damage stops just short. Off: a parry's damage can kill, as before
@export var glint := true:   ## a blow you can parry glints on the limb that will hit, the moment you can parry it: that's when to punch or guard. How long before it lands: Parry Time or the sword's Perfect Guard Time, the longer one you can use. Off: no glint
	set(v):
		glint = v
		_time_glints()
@export_range(0.02, 0.5, 0.005) var glint_size := 0.22   ## how big the glint is on screen (the same near or far). More = easier to see, too much = it hides the enemy

@export_group("Rip")
@export var rip := true   ## punch (or hook-punch) an enemy your parry knocked down: your hand rips into it. It dies and everything it held flies to you as health. Off: it's a normal punch
@export_range(0.0, 2000.0, 5.0, "or_greater") var rip_damage := 990.0   ## damage of the rip (10 = a pistol shot; 990 kills anything today). Less = big ones can live through it
@export_range(0.0, 0.5, 0.005) var rip_freeze := 0.14   ## the game freezes this many seconds as your hand goes in. 0 = no freeze
@export_range(0.0, 1.0, 0.01) var rip_shake := 0.5   ## how much a rip shakes the view. 0 = none
@export_range(0.0, 0.5, 0.01) var rip_hold := 0.12   ## how long your hand stays inside before it pulls out, in seconds. You keep moving all the while
@export var rip_blood := true   ## blood bursts out of it toward you
@export var rip_heart := true   ## your fist comes back out holding what it tore out
@export var rip_heart_color := Color(0.32, 0.02, 0.04):   ## the colour of what it tore out
	set(v):
		rip_heart_color = v
		if _heart != null:
			_dye_torn()

const TORN := preload("res://scenes/abilities/torn_out.tscn")   ## what a rip tears out
const REST := Vector3(-0.32, -0.55, -0.35)
const OUT := Vector3(-0.06, -0.15, -0.95)
const THROUGH := Vector3(0.17, -0.20, -1.08)   ## it doesn't stop where it lands: on through them, across your view
const DOWN := Vector3(-0.02, -0.62, -0.80)     ## ... and it comes back low, not the way it went
const ELBOW := Vector3(-0.62, -0.62, -0.1)   ## where the arm comes from, off the screen's corner
const ARM_OUT := 0.04    ## seconds the arm takes out (one that lands is there at once)
const ARM_HOLD := 0.11   ## it goes on through
const ARM_BACK := 0.22   ## and comes back
const SHAKES := 0.014    ## metres it shakes in them while the game is frozen on it

var since_punch := 99.0   ## seconds since the last punch started
var plain_arm := false:   ## the plain block arm is what you see (PlayerBody: its Arms off)
	set(v):
		if v == plain_arm:
			return
		plain_arm = v
		_dress()

# The punch now
var _active := 0.0
var _cd := 0.0
var _hit_this_punch: Array = []
var _look_at_times := 0.0   ## seconds to the next look at how long you have to parry (your sword's settings and what you carry change too)

# A blow you could have parried just hit you: who, the health it took, how long a parry leaves it down, and when (Fx.now)
var _late_by: Fighter
var _late_lost := 0.0
var _late_down := 0.0
var _late_at := -100.0

# The arm
var _arm_t := 99.0   ## seconds since it started out
var _landed := false     ## ... and it hit somebody
var _hold_more := 0.0   ## a rip: it stays in this much longer
var _fist: MeshInstance3D
var _arm: MeshInstance3D   ## the plain block arm behind it
var _heart: MeshInstance3D   ## what a rip tears out, in your fist
var _block: BoxMesh


func _init() -> void:
	id = &"fist"
	lab_section = "Melee"
	lab_tab = "Weapons"


func setup() -> void:
	punched.connect(func() -> void: net_event.emit("punch", []))
	_bind_sounds()
	punched.connect(func() -> void: player.did.emit(&"punched"))
	parried.connect(func(_n: int) -> void: player.did.emit(&"punch_parry"))
	ripped.connect(func() -> void: player.did.emit(&"parry_rip"))
	_build_arm()
	_time_glints()   # (they outlive you: a player before you may have left other numbers there)
	Fighters.events.glint.connect(_on_glint)


func _exit_tree() -> void:
	if Fighters.events.glint.is_connected(_on_glint):
		Fighters.events.glint.disconnect(_on_glint)


## The arm of a punch rides on the camera, in front of your view: a plain block fist and arm (seen only without your own arms:
## PlayerBody), and what a rip tears out.
func _build_arm() -> void:
	_block = BoxMesh.new()
	_block.size = Vector3(0.14, 0.14, 0.22)
	_block.material = _painted(Color(1.0, 0.78, 0.55))
	_fist = _block_piece("FistArm", null)
	_fist.position = REST
	player.camera.add_child(_fist)
	var sleeve := BoxMesh.new()
	sleeve.size = Vector3(0.12, 0.12, 1.0)   # (a metre long: scaled to reach)
	sleeve.material = _painted(Color(0.2, 0.2, 0.3))
	_arm = _block_piece("Arm", sleeve)
	player.camera.add_child(_arm)
	_heart = TORN.instantiate()
	WeaponModel.mark_view(_heart)
	_heart.visible = false
	_dye_torn()
	_fist.add_child(_heart)
	_dress()


func _dye_torn() -> void:
	(_heart.get_active_material(0) as BaseMaterial3D).albedo_color = rip_heart_color


static func _painted(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m


static func _block_piece(called: String, mesh: Mesh) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.name = called
	g.mesh = mesh
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WeaponModel.mark_view(g)   # (the hand light reaches it)
	g.visible = false
	return g


const NO_PARRY_LEAD := 0.15   ## how long before a blow enemies glint while nothing of yours can parry


## When enemies glint before a blow you can parry, and if they do at all: as soon as a parry of yours would work, so the longest
## time you have, your punch's or the perfect guard's of a blade you carry. With neither: NO_PARRY_LEAD.
func _time_glints() -> void:
	var times: Array[float] = []
	if enabled and can_parry and parry_attacks and not (player != null and player.is_node_ready() and player.arsenal.paired()):
		times.append(parry_window)
	if player != null and player.is_node_ready():   # (before that you carry nothing yet)
		for slot in player.arsenal.loadout():
			var blade := player.sword.stats_of(slot)
			if blade != null and blade.guard_enabled:
				times.append(blade.guard_perfect_window)
	Fighter.parry_lead = times.max() if not times.is_empty() else NO_PARRY_LEAD
	Fighter.punch_lead = parry_window
	Fighter.glint_on = glint


## A blow you can parry is coming: its limb glints.
func _on_glint(f: Fighter, at: Node3D, left: float) -> void:
	if not glint or f.target != player:
		return
	var g := ParryGlint.new()
	g.follow = at
	g.lead = left
	g.size = glint_size
	g.color = AttackColors.LOOK.parry
	var world: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	world.add_child(g)


## After your step, where you ended up: your key, the punch's sweep.
func after_step(delta: float) -> void:
	_cd -= delta
	since_punch += delta
	_look_at_times -= delta
	if _look_at_times <= 0.0:
		_look_at_times = 0.1
		_time_glints()
	if enabled and _cd <= 0.0 and Input.is_action_just_pressed("melee") and Screens.has_mouse() and not player.arsenal.paired():   # (holding two weapons: no hand is free)
		punch()
	if _active > 0.0:
		_active -= delta
		_sweep()


## Every drawn frame: the arm jabs out and back (still while your hands are off: staggered, crawling).
func frame(delta: float) -> void:
	if not can_process():
		return
	_arm_t += delta
	_pose_arm()


## The arm where it is now: out fast, on through what it hits, slower back in a curve under your view.
func _pose_arm() -> void:
	var out := minf(_arm_t / ARM_OUT, 1.0)
	var t := 1.0 - (1.0 - out) * (1.0 - out)
	var hold := ARM_HOLD + _hold_more
	var on := 0.0 if ripping() else 1.0 - pow(1.0 - clampf((_arm_t - ARM_OUT) / ARM_HOLD, 0.0, 1.0), 2.0)   # (a rip: your hand stays in)
	var back := 0.0
	if _arm_t > ARM_OUT + hold:
		back = smoothstep(0.0, 1.0, (_arm_t - ARM_OUT - hold) / ARM_BACK)
		t = 1.0 - back
	_fist.visible = t > 0.0
	_heart.visible = _fist.visible and _hold_more > 0.0 and rip_heart and _arm_t > ARM_OUT + hold
	var far := OUT.lerp(THROUGH, on)
	_fist.position = REST.lerp(OUT, t).lerp(far, on) if back <= 0.0 else far.lerp(DOWN, back).lerp(DOWN.lerp(REST, back), back)
	if _landed and Fx.freeze_left() > 0.0:
		var now := Fx.now()
		_fist.position += Vector3(sin(now * 171.0), cos(now * 213.0), 0.0) * SHAKES
	var along := _fist.position - ELBOW
	var turn := Basis.looking_at(along.normalized())
	_fist.basis = turn.scaled(Vector3.ONE * (lerpf(1.0, 1.4, t) + 0.12 * on * (1.0 - back)))
	_arm.visible = _fist.visible and plain_arm
	_arm.transform = Transform3D(turn * Basis.from_scale(Vector3(1.0, 1.0, along.length())), ELBOW + along * 0.5)


## Your own arm or the plain block one: what a rip tears out sits in the hand that shows.
func _dress() -> void:
	if _fist == null:
		return
	var shape: Mesh = _block if plain_arm else null
	if _fist.mesh != shape:
		_fist.mesh = shape
		WeaponModel.draw_in_front(_fist)   # (it had nothing to draw that on before)
	_heart.position = Vector3(0.0, 0.0, -0.17) if plain_arm else Vector3.ZERO
	_heart.scale = Vector3.ONE * (1.0 if plain_arm else 0.5)


## (Your arm: PlayerBody) the fist is on the screen, where it is (camera space; it grows from 1 to 1.4 on the way out, and a little more as it goes on through),
## and whether it's in an enemy or pulling out of one.
func arm_out() -> bool:
	return _fist != null and _fist.visible


func fist_at() -> Transform3D:
	return _fist.transform


func ripping() -> bool:
	return _hold_more > 0.0


## It landed: the arm is all the way out this instant (the freeze shows it there).
func _arm_lands() -> void:
	_landed = true
	_arm_t = maxf(_arm_t, ARM_OUT) if _arm_t <= ARM_OUT + ARM_HOLD else ARM_OUT
	_pose_arm()


## Start a punch (also callable from tests / console).
func punch() -> void:
	if player.dash.stops_hits():
		return
	_cd = cooldown
	_active = active_time
	since_punch = 0.0
	_arm_t = 0.0
	_landed = false
	_hold_more = 0.0
	_hit_this_punch.clear()
	player.fight_feel.threw_punch()
	punched.emit()
	if _late_by != null and is_instance_valid(_late_by) and Fx.now() - _late_at <= parry_late and can_parry and parry_attacks and _faces(_late_by):
		player.healing.undo(_late_lost)   # (a moment late: what it took comes back)
		_hit_this_punch.append(_late_by)
		_late_by.rally.goes_on(_late_by)
		_parry_blow(_late_by, _late_down, "late")
	_late_by = null
	_sweep()


func break_off() -> void:
	_active = 0.0


## Your hands are off now: the punch is over, its arm out of view, and it parries nothing any more.
func stop() -> void:
	break_off()
	since_punch = 99.0
	_arm_t = 99.0
	_pose_arm()


## A blow (`hit`) is about to land on you: your punch parries it? Then it does nothing to you.
func parries(hit: HitInfo) -> bool:
	if not enabled or not can_parry or not parry_attacks or since_punch > parry_window or not _parryable(hit) or not _faces(hit.by as Fighter):
		return false
	var f := hit.by as Fighter
	_hit_this_punch.append(f)
	hit.met = true
	_parry_blow.call_deferred(f, f.opens_after(f.move) if f.move != null else 0.0, "blow")   # (not from inside its own swing)
	return true


## A blow landed on you for `lost`: press within parry_late and it's parried after all.
func took(hit: HitInfo, lost: float) -> void:
	if _parryable(hit) and lost > 0.0:
		_late_by = hit.by as Fighter
		_late_lost = lost
		_late_down = _late_by.opens_after(_late_by.move) if _late_by.move != null else 0.0
		_late_at = Fx.now()


## An enemy's own body hitting you, that a perfect guard could send back.
func _parryable(hit: HitInfo) -> bool:
	return not hit.soft and hit.can_parry() and (hit.has("melee") or hit.has("off the blade")) and hit.by is Fighter


## A cut off an enemy's blade from further away reaches you: a punch thrown within parry_window sends it back (Shot asks).
func sends_back(shot: Shot) -> bool:
	if not enabled or not can_parry or not parry_attacks or since_punch > parry_window or not shot.parryable() or not shot.shooter is Fighter or not _faces(shot.shooter as Fighter):
		return false
	since_punch = 99.0   # (one punch, one parry)
	var fwd := -player.camera.global_basis.z
	shot.parry(_parry_direction(shot.global_position, fwd), parry_speed_mult, parry_damage_mult, player)
	shot.sent_well = true
	player.healing.give(parry_heal, "parry")
	_arm_lands()
	player.fight_feel.parried(player.camera.global_position + fwd * 1.5, fwd)
	parried.emit(1)
	return true


## You're looking its way (up and down don't matter: a leap comes from above).
func _faces(f: Fighter) -> bool:
	var to := f.global_position - player.global_position
	var fwd := -player.global_basis.z
	var flat := Vector2(to.x, to.z)
	return flat.length() < 0.3 or flat.normalized().dot(Vector2(fwd.x, fwd.z).normalized()) >= 0.3


## `f` is parried: thrown back, hurt, down for `down` seconds.
func _parry_blow(f: Fighter, down: float, how: String) -> void:
	if not is_instance_valid(f) or f.health.is_dead:
		return
	_arm_lands()
	since_punch = 99.0   # (one punch, one parry)
	f.parried_by_you()
	var opened := f.parry_lands(down)
	var way := f.global_position - player.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else -player.global_basis.z
	if opened:   # (else it caught your fist on its blade and answers: Rally)
		_throws_back(f, down, way)
	player.healing.give(parry_heal, "parry")
	player.fight_feel.parried(Combat.center(f), way)
	Telemetry.log_event("parry_blow", {"how": how, "who": f.title.to_lower(), "down": down if opened else 0.0})
	parried.emit(1)


# Your parry threw it back: hurt, shoved, open for your rip.
func _throws_back(f: Fighter, down: float, way: Vector3) -> void:
	var s := Strike.new()
	s.source = &"parry"
	s.push = parry_push
	s.lift = parry_push * 0.3
	s.travel = way
	s.throws = way
	s.hit_sparks = Fx.punch_hits
	if parry_opens:
		s.tag("spare")   # (it lives: open for your rip)
		if rip:
			f.rip_until = Fx.now() + down
	var r := Combat.strike_bare(f, &"punch", damage * parry_damage_mult, Combat.center(f), s)
	if r != null and r.damage > 0.0:
		player.hit_confirmed.emit(r)


## What the punch reaches this step: enemy shots, your tossed bullet, then whoever is in front of you (once each per punch).
func _sweep() -> void:
	var cam := player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	if can_parry:
		_parry_shots(eye, fwd)
	if Shot.ignite_where(get_tree(), eye, func(p: Vector3, size: float) -> bool:   # (your fist sets it off too)
			return (p - eye).length() <= reach + size and ((p - eye).length() <= 0.4 + size or (p - eye).normalized().dot(fwd) >= Combat.cone(punch_width))):
		_arm_lands()
	for t: Node in Combat.hittables(get_tree()):
		if _hit_this_punch.has(t) or not Combat.can_hurt(t):
			continue
		var at := Combat.closest_point(t, eye)
		if Combat.surface_distance(t, eye) <= reach - Combat.DEFAULT_RADIUS and (at - eye).normalized().dot(fwd) >= Combat.cone(punch_width) and Combat.reaches(eye, t):
			_hit_this_punch.append(t)
			_meet(t, at, fwd)
	if DeadBodies.any() and _hit_this_punch.is_empty():   # (the living first)
		_punch_dead(eye, fwd)


## Nobody alive was in your punch's way: it lands on the dead body in reach that you look at most, and sends it flying.
func _punch_dead(eye: Vector3, fwd: Vector3) -> void:
	var best: Array = []
	for b: DeadBody in DeadBodies.all:
		var got := DeadBodies.in_reach(b, eye, fwd, reach)
		if got[0] == null or (not best.is_empty() and float(got[2]) <= float(best[2])) or ((got[1] as Vector3) - eye).normalized().dot(fwd) < Combat.cone(punch_width) \
				or Combat.level_between(player.get_world_3d().direct_space_state, eye, got[1]):
			continue
		best = got
	if best.is_empty():
		return
	var piece: DeadPiece = best[0]
	_hit_this_punch.append(piece.whole)
	var hit := HitInfo.make(damage, fwd, "punch", 0, PackedStringArray(["melee"]))
	hit.at = best[1]
	hit.throws = _throw_way(fwd)
	DeadBodies.land(piece, hit, player)
	_arm_lands()
	player.fight_feel.punched_dead()
	punch_landed.emit()


## Every enemy shot in reach flies back.
func _parry_shots(eye: Vector3, fwd: Vector3) -> void:
	var count := 0
	for proj in Projectile.hostile(get_tree(), eye, parry_reach):
		if not proj.parryable():
			continue
		var to := proj.nearest(eye) - eye
		if to.length() < 0.8 or to.normalized().dot(fwd) >= Combat.cone(punch_width) * 0.5:
			proj.parry(_parry_direction(proj.global_position, fwd), parry_speed_mult, parry_damage_mult, player)
			proj.sent_well = true
			count += 1
	if count > 0:
		player.healing.give(parry_heal * count, "parry")
		_arm_lands()
		player.fight_feel.parried(eye + fwd * 1.5, fwd)
		parried.emit(count)


## The punch is at `t` (it touches it `at`): a rip if your parry opened it, a parry if it's striking right now, else a plain blow.
func _meet(t: Node, at: Vector3, fwd: Vector3) -> void:
	var f := t as Fighter
	if f != null and rip and Fx.now() <= f.rip_until and not f.health.is_dead:
		_rip(f)
	elif f != null and can_parry and parry_attacks and f.parry_now() > 0.0:
		_parry_blow(f, f.parry_now(), "met")
	else:
		_strike(t, at, fwd)


func _strike(t: Node, at: Vector3, fwd: Vector3) -> void:
	var dmg := damage
	var hook := player.grapple
	var hooked := hook.hook_punch_ready(t)
	if hooked:   # (hooked it and punched on arrival: the big one)
		dmg *= hook.hook_punch_mult
		hook.consume_hook_punch()
	var blow := Strike.new()
	blow.push = punch_push
	blow.throws = _throw_way(fwd)
	blow.hit_sparks = Fx.punch_hits
	blow.source = &"hook punch" if hooked else &"punch"   # (a player it lands on is told: a punch, whatever is in your hand)
	var result := Combat.strike_bare(t, &"hook" if hooked else &"punch", dmg, Combat.center(t), blow)   # (the weapon in your hands adds its punch effects)
	if hooked:
		player.fight_feel.hook_punched()
		hook_punched.emit()
		Telemetry.log_event("hook_punch", {"dmg": snappedf(result.damage, 0.1)})
	if result.damage > 0.0:
		_arm_lands()
		player.fight_feel.punched(t)
		punch_landed.emit()
		player.hit_confirmed.emit(result)
		Fx.impact(Combat.looked_at(t as Node3D, player.camera.global_transform) if t is Fighter else at, Color(1.0, 0.9, 0.7), 1.2)


## Your hand rips into `f` (your parry opened it): what it holds flies to you, it dies where it stands.
func _rip(f: Fighter) -> void:
	f.rip_until = -100.0
	if player.grapple.hook_punch_ready(f):   # (hooked in for it: that hook punch is this)
		player.grapple.consume_hook_punch()
	_arm_lands()
	_hold_more = rip_hold
	var at := Combat.center(f)
	var got := player.rip.tear_all(f, &"parry_rip")
	var s := Strike.new()
	s.source = &"rip"
	s.hit_sparks = Fx.punch_hits
	s.tag("rip")
	var r := Combat.strike_bare(f, &"punch", rip_damage, at, s)
	if r != null and r.damage > 0.0:
		player.hit_confirmed.emit(r)
	if rip_blood:
		Fx.throw_bits(at, (player.camera.global_position - at).normalized(), 28, 7.0, [rip_heart_color, Color(0.55, 0.02, 0.05), Color(0.2, 0.0, 0.02)])
	if rip_freeze > 0.0:
		Fx.hitstop(rip_freeze)
	if rip_shake > 0.0:
		Fx.shake(rip_shake)
	punch_landed.emit()
	ripped.emit()
	Telemetry.log_event("parry_rip", {"who": f.title.to_lower(), "health": snappedf(got, 0.1), "killed": r != null and r.killed})


## The way a body you kill with a punch flies: where you look; from the ground never into the ground at your feet.
func _throw_way(fwd: Vector3) -> Vector3:
	if not player.is_on_floor():
		return fwd
	var flat := Vector3(fwd.x, maxf(fwd.y, 0.0), fwd.z)
	return flat.normalized() if flat.length() > 0.1 else -player.global_basis.z


## Toward the enemy nearest the crosshair (within Parry Aim Assist), else straight ahead.
func _parry_direction(from: Vector3, fwd: Vector3) -> Vector3:
	return Combat.aimed_way(get_tree(), from, player.camera.global_position, fwd, parry_aim_assist)


## The Lab's line over the punch knobs.
func lab_readout() -> String:
	var hook := damage * player.grapple.hook_punch_mult
	return "Takes out %s:  %s  ·  %s" % [TimeToKill.whom(),
		TimeToKill.say("punch", damage, cooldown), TimeToKill.say("hook punch", hook, 1.0)]


## A friend's punch: their copy jabs, with the sound.
func show_remote(kind: String, _args: Array, r: Node3D, at: Vector3) -> void:
	if kind == "punch" and r is RemotePlayer:
		(r as RemotePlayer).act("punch")
		Sfx.play("punch", at)


func _bind_sounds() -> void:
	punched.connect(func() -> void: Sfx.play("punch"))
	punch_landed.connect(func() -> void: Sfx.play("punch_hit"))
	parried.connect(func(_n: int) -> void: Sfx.play("parry"))
	hook_punched.connect(func() -> void: Sfx.play("slam"))


## The punch's own parry settings: shown while Punch Can Parry is on, the ones for blows with Parry Enemy Attacks too. The rip's: only
## a parried blow opens an enemy for it. (The glint stays: it's for the sword's guard too.)
func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["parry_attacks", "parry_reach", "parry_speed_mult", "parry_damage_mult", "parry_aim_assist", "parry_heal"]:
		out[p] = {can_parry = [true]}
	for p: String in ["parry_window", "parry_late", "parry_push", "parry_opens"]:
		out[p] = {can_parry = [true], parry_attacks = [true]}
	out["rip"] = {can_parry = [true], parry_attacks = [true], parry_opens = [true]}
	for p: String in ["rip_damage", "rip_freeze", "rip_shake", "rip_hold", "rip_blood", "rip_heart", "rip_heart_color"]:
		out[p] = {can_parry = [true], parry_attacks = [true], parry_opens = [true], rip = [true]}
	out["glint_size"] = {glint = [true]}
	return out


## Its own counters in the run recording (Telemetry calls this on your own player only).
func bind_telemetry() -> void:
	punched.connect(func() -> void: Telemetry.count("punches"))
	parried.connect(func(n: int) -> void: Telemetry.count("parries", n); Telemetry.log_event("parry", {"n": n}))
	ripped.connect(func() -> void: Telemetry.count("parry_rips"))
