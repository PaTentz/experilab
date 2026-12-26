class_name Sword
extends WeaponHandler
## The sword: the WeaponHandler of blade weapons (WeaponDef kind BLADE), in the player scene under the camera like the
## gun. Left click slashes: a combo from the right, back across, an overhead finisher. Speed is the weapon: a slash's
## damage follows how fast you were moving, and it pulls you the last metres to what you aim at. Right click guards.
## Slashing in the middle of a move is its own attack: in a dash, in a slide, in the air looking down (a dive), or at an
## enemy you hooked.
##
## This script decides what the blade does, tick by tick. The rest of the sword, each with one job:
##   BladeStats   its settings (your copy of the WeaponDef's: Lab > Weapons > Sword)
##   SwordPoses   every pose, as data (resources/weapons/sword/sword_poses.tres)
##   SwordPath    where the blade is in each cut and hold: pure maths (snap and classic: OldSwings)
##   SwordSwing   the slash in progress, from click to end; DashCut: the part of it that is a dash cut's
##   SwordLunge   the pull toward an enemy, the step forward
##   SwordHits    what a slash cuts, and what each hit does
##   SwordGuard   the guard, its meter, the perfect guard
##   SwordView    how it looks: model, pose, camera, glow, arc, your hand
##   SwordHud, SwordSounds, SwordRecording   its crosshair and meter, its sounds, what a run's recording notes of it

signal swung(step: int, power: float)        ## a slash started (step 0..combo_hits-1)
signal slashed(result: HitResult)            ## a slash connected (once per enemy per slash)
signal clanged                               ## a slash hit a wall and nothing else
signal lunged                                ## a slash pulled you toward a target
signal guard_raised
signal deflected(count: int, perfect: bool)  ## shots sent back by the guard or a slash
signal blocked(perfect: bool)                ## a body hit landed on the guard
signal block_landed(kind: String, meter_left: float)   ## a plain block: what it stopped ("shot", "cut", "heavy") and the guard meter left (0..1)
signal guard_broken                          ## the guard meter ran out: the blade is knocked aside
signal special(kind: String)                 ## a movement attack started: dash / plunge / sweep / grapple

const CAUGHT := 0.3            ## seconds without a slash after an enemy caught your blade
const FLICK_FADE := 0.06       ## seconds: how fast a turn of the view stops counting as a flick
const STRIKE_REACH := 0.5      ## metres past its reach a grapple strike still starts
const NEAR_START := 0.45       ## metres the blade may be from where a cut starts and still need no moment to get there (Far Windup)...
const WINDUP_PACE := 0.08      ## ...and seconds for each metre more

var st: BladeStats             ## the settings it works with: the blade in your hands' (else the first blade's), your own copy
var path := SwordPath.new()
var swing: SwordSwing          ## the slash in progress, or the last one
var lunge := SwordLunge.new(self)
var hits := SwordHits.new(self)
var guard := SwordGuard.new(self)
var view := SwordView.new(self)
var hud := SwordHud.new(self)

var force_guard := false       ## tests / console: hold the guard up without the mouse
var since_swing := 99.0        ## seconds since the last slash started (bosses read it for counters)
var since_end := 99.0          ## seconds since the blade was last free: a slash ended, or a blade action that comes back to rest (a combo goes on for a moment after; the blade arcs back to rest)
var in_reach := false          ## something alive is where a slash would cut it (the edge glints)

var _blade: WeaponDef          ## the blade st is from (its hit tags, its posture push)
var _stats := {}               ## slot -> that blade's BladeStats (your copy)
var _click_left := 0.0         ## seconds a click still waits for its slash (Input Buffer)
var _strike_wait := 0.0        ## a grapple strike waiting for you to arrive
var _caught_left := 0.0
var _peak := 0.0               ## recent top speed (speed memory)...
var _peak_t := 0.0             ## ...and how long ago
var _turned := Vector2.ZERO    ## how the view has turned lately, a flick (degrees: x right, y up)
var _looked := Vector2.INF
var _look_wait := 0.0          ## seconds to the next look at what is in reach


func _init() -> void:
	event_id = &"sword"
	for i in Weapons.LIST.size():
		if works(Weapons.LIST[i]):
			_use(i)
			break
	if st == null:   # (no blade in the roster: its defaults, so nothing reads a missing number)
		st = BladeStats.new()
		path.st = st
	swing = SwordSwing.new(path)


func _ready() -> void:
	# (Online: what friends see of it; show_remote plays it on their copy of you.)
	swung.connect(func(step: int, power_now: float) -> void: net_event.emit("swing", [step, power_now, swing.move, swing.steer if swing.steered else Vector3.ZERO]))   # (friends see the same cut)
	block_landed.connect(func(kind: String, _left: float) -> void: net_event.emit("block", [kind]))   # (the shooter hears they hit a guard)
	blocked.connect(func(perfect: bool) -> void:
		if perfect:
			net_event.emit("block", ["perfect"]))
	guard_broken.connect(func() -> void: net_event.emit("guard_break", [guard.broken_left()]))
	SwordSounds.bind(self)
	if player != null:
		blocked.connect(func(perfect: bool) -> void:
			if perfect:
				player.did.emit(&"perfect_guard"))
		deflected.connect(func(_n: int, perfect: bool) -> void:
			if perfect:
				player.did.emit(&"perfect_guard"))
		slashed.connect(func(_r: HitResult) -> void: player.did.emit(&"cut"))   # (a slash of yours landed)
	view.build()
	set_physics_process(player != null)
	set_process(player != null)
	if player != null:
		player.slammed.connect(_on_slammed)


# ---------------------------------------------------------------- which blade it works

## Blade weapons are the Sword's (WeaponDef kind BLADE). (in_hand(): one of them is in your hands.)
func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.BLADE


## It exists while its blade is on (`enabled`: Lab > Weapons > Which weapons exist).
func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot).enabled


## It's in your left hand, as you see it: the way a cut goes is the way it goes on the screen. (From behind only Keres has two weapons in her hands, the hunter
## always has it in his right one.)
func in_left() -> bool:
	return super() and (player.screen_camera() == player.camera or player.looks.who == PlayerBody.KERES)


## The flat the slash cuts in, as it goes across your view (SwordPath draws it for the right hand).
func cut_plane() -> SwordPath.CutPlane:
	var p := path.plane(swing)
	return SwordPath.CutPlane.new(sided(p.ahead), sided(p.side))


## The blade it works now: its hit tags and posture push (null: none in the roster).
func def() -> WeaponDef:
	return _blade


## A blade's numbers, your copy (made the first time from its WeaponDef's BladeStats). Null: not a blade.
func stats_of(slot: int) -> BladeStats:
	if not _stats.has(slot):
		var d := Weapons.def(slot)
		if not works(d):
			return null
		var s: BladeStats = d.blade.duplicate() if d.blade != null else BladeStats.new()
		s.changed.connect(_loadout_changed)
		_stats[slot] = s
	return _stats[slot]


func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


func hands_changed(_old: int, now: int) -> void:
	if works(Weapons.def(now)):
		_use(now)


## It comes up in your other hand: whatever it was doing is over.
func changed_sides(_slot: int) -> void:
	_put_down()
	view.changed_sides()


func _use(slot: int) -> void:
	_blade = Weapons.def(slot)
	st = stats_of(slot)
	path.st = st
	if view.pivot != null:
		view.hold_model()


func _loadout_changed() -> void:
	if not is_node_ready() or player == null or player.arsenal == null:
		return
	var a: Arsenal = player.arsenal
	if st.sword_only and st.enabled:
		a.swapping = false   # (a switch to a gun on its way: called off)
		a.set_weapon(Weapons.LIST.find(_blade))
	a.loadout_changed()   # (turned off while in your hands: back to the first weapon you carry)


# ---------------------------------------------------------------- what others read

func swinging() -> bool:
	return swing.on()


## A grapple strike is waiting for you to arrive on the rope.
func waiting_to_strike() -> bool:
	return _strike_wait > 0.0


## The enemy on the end of your grapple (or just reached through it), if any.
func hooked_enemy() -> Node3D:
	return player.grapple.hooked_enemy() if player != null and player.grapple != null else null


# ---------------------------------------------------------------- speed and damage

## Your recent top speed, in m/s (what your speed's damage reads).
func recent_speed() -> float:
	return maxf(_peak, player.velocity.length() if player != null else 0.0)


## Damage multiplier for this speed (m/s).
func power_at(speed: float) -> float:
	return player.momentum.mult(speed, st.still_mult) if player != null else 1.0


## The multiplier a slash would get right now (your recent top speed).
func power() -> float:
	return power_at(recent_speed())


## 0..1 of the way from running to x2 damage (the blade's glow reads it). p: a damage multiplier (default: right now).
func heat(p := -1.0) -> float:
	return player.momentum.heat(power() if p < 0.0 else p) if player != null else 0.0


## 0..1 of the way from x2 to the most damage speed gives: the gold tier.
func top_heat(p := -1.0) -> float:
	return player.momentum.top_heat(power() if p < 0.0 else p) if player != null else 0.0


## The edge colour for a damage multiplier (default: right now): cyan, orange at x2, gold at the most speed gives.
func glow_color(p := -1.0) -> Color:
	return st.edge_color.lerp(st.hot_color, heat(p)).lerp(st.top_color, top_heat(p))


## What your speed's damage looks like on the screen (speed lines, number, bar, curves): straight from `base` when
## running to gold at top-speed damage. One way only, so more gold is always more damage, and no red: red means "only
## dodge". (The blade's own glow has its steps: glow_color.)
func speed_tint(base := Color.WHITE) -> Color:
	return base.lerp(st.top_color, player.momentum.share(power()) if player != null else 0.0)


## A move's own bonus on top of the speed bonus. With count_speed_once, moves that are speed themselves (dash cut, sweep,
## plunge) get none: their speed is already counted.
func move_bonus(move: String, finisher := false, strike := false) -> float:
	match move:
		"dash":
			return 1.0 if st.count_speed_once else st.dash_slash_mult
		"sweep":
			return 1.0 if st.count_speed_once else st.sweep_mult
		"plunge":
			return 1.0 if st.count_speed_once else st.plunge_mult
		"grapple":
			return st.grapple_strike_mult if strike else 1.0
	return st.finisher_mult if finisher else 1.0


# ---------------------------------------------------------------- every tick

func _process(delta: float) -> void:
	view.draw(delta)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	since_swing += delta
	since_end += delta
	_keep_click(delta)
	_caught_left -= delta
	_remember_speed(delta)
	_remember_turn(delta)
	guard.tick(delta)
	if swing.diving and not player.slam.active():   # the dive was cut short (a dash, a hook): no landing hit
		swing.diving = false
	if not in_hand():
		_put_down()
		return
	var act := _can_act() and not guard.broken()
	_look_ahead(act, delta)
	if act and player.buttons.pressed(self, &"slash"):
		_click_left = maxf(st.input_buffer, 0.001)   # (0: no early clicks, but a click always counts right away)
	_wait_for_strike(delta)
	if act and _click_left > 0.0 and _caught_left <= 0.0 and not swinging() and not swing.diving and not waiting_to_strike() and not player.dash.stops_hits() \
			and not player.malfunction.leads():   # (XXX: she cuts when she's there)
		_click_left = 0.0
		slash()
	_tick_swing(delta)
	guard.hold(st.guard_enabled and not guard.broken() and (force_guard or act and not swinging() and player.buttons.held(self, &"guard")), delta)


func _can_act() -> bool:
	return in_hand() and not player.arsenal.changing(self) and not player.is_using_item() and player.health > 0.0 \
		and player.buttons.live()


## How long an early click still counts. Clicked while the sword comes up: it cuts as soon as it's up, however early you
## clicked. In a dash you can't hit in: it waits for its end.
func _keep_click(delta: float) -> void:
	if player.arsenal.changing(self):
		if player.buttons.pressed_early(self, &"slash"):
			_click_left = st.input_buffer
	elif not player.dash.stops_hits():
		_click_left -= delta


## A click still waiting counts no more.
func forget_click() -> void:
	_click_left = 0.0


func _remember_speed(delta: float) -> void:
	var p := Momentum.remember(Vector2(_peak, _peak_t), player.velocity.length(), delta, player.momentum.speed_memory)
	_peak = p.x
	_peak_t = p.y


func _remember_turn(delta: float) -> void:
	var look := Vector2(player.rotation.y, player.head.rotation.x)
	if _looked != Vector2.INF:
		var d := Vector2(-angle_difference(_looked.x, look.x), look.y - _looked.y)
		_turned = _turned * exp(-delta / FLICK_FADE) + d * (180.0 / PI)
	_looked = look


## It isn't in your hands (any more): whatever it was doing is over.
func _put_down() -> void:
	swing.stop()
	guard.lower()
	_strike_wait = 0.0
	lunge.target = null
	in_reach = false


## What a slash would meet now: something in reach (ten times a second is plenty), something to lunge at.
func _look_ahead(act: bool, delta: float) -> void:
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.1
		in_reach = st.reach_glint and not swinging() and _something_in_reach()
	lunge.look(act)


func _something_in_reach() -> bool:
	var eye := player.camera.global_position
	var fwd := -player.camera.global_basis.z
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var dist := Combat.surface_distance(t, eye)
		if dist <= st.reach and (dist <= SwordHits.CLOSE or (Combat.closest_point(t, eye) - eye).normalized().dot(fwd) >= Combat.cone(st.slash_width)) and Combat.reaches(eye, t):
			return true
	return false


## Toward the enemy nearest the crosshair (within Sent Back Aim Assist), else straight ahead: where shots are sent back.
func aimed(from: Vector3, fwd: Vector3) -> Vector3:
	return Combat.aimed_way(get_tree(), from, player.camera.global_position, fwd, st.send_back_aim)


# ---------------------------------------------------------------- starting a slash

## The movement attack a slash right now would be ("" = a combo slash; "grapple_wait": still flying in on the rope).
func _pick_move() -> String:
	if st.grapple_strike:
		var h := hooked_enemy()
		if h != null and Combat.is_alive(h):
			return "grapple" if _strike_reaches(h) else "grapple_wait"
	if st.plunge and not player.is_on_floor() and player.head.rotation.x <= -deg_to_rad(st.plunge_pitch) and player.slam.can_slam():
		return "plunge"
	if st.dash_slash and player.dash.lets_hit() and (player.is_dashing() or player.dash.since_start() <= player.dash.dash_time + st.dash_slash_grace):
		return "dash"
	if st.slide_sweep and player.sliding:
		return "sweep"
	return ""


func _strike_reaches(h: Node3D) -> bool:
	return Combat.surface_distance(h, player.camera.global_position) <= st.reach + STRIKE_REACH


## Start a slash (also callable from tests / the console).
func slash() -> void:
	if player == null or guard.broken() or player.dash.stops_hits():
		return
	guard.lower()
	var move := _pick_move()
	if move == "grapple_wait":   # strike when you get there
		_strike_wait = st.grapple_strike_wait
		return
	view.stop_action()   # (a slash cuts any blade action short)
	if move == "plunge":
		_start_dive()
		return
	var next := SwordSwing.new(path, move, _next_step(move))
	if move == "dash":
		next.dash = DashCut.new(self)
	# A mouse flick as you click steers a combo slash along it (the finisher stays an overhead chop).
	next.steered = move == "" and st.steer_cuts and not next.is_finisher() \
		and _turned.length() >= (Pad.steer_flick_pad if Pad.using_pad else st.steer_flick)   # (a stick turns steadily fast: needs a bigger flick)
	if next.steered:
		var way := _turned.normalized()
		next.steer = sided(Vector3(-way.x, -way.y, 0.0))   # (it starts on the far side and runs the way you flicked)
	next.length = _slash_time(next)
	next.from = view.held()
	next.power = power()
	if move == "dash":   # (slashing as the dash starts: it's the dash's speed you hit with)
		next.power = maxf(next.power, power_at(player.dash.dash_speed))
	next.heat = heat(next.power)
	next.windup = _windup(next)
	next.riposte = guard.take_riposte()
	next.time = 0.0
	swing.finish()
	swing = next
	since_swing = 0.0
	lunge.start(swing)
	view.trail.start(swing.goes_through())
	player.camera.add_trauma(0.06 if swing.is_big() else 0.03)
	if move != "":
		special.emit(move)
	swung.emit(swing.step, swing.power)
	tell_used(_blade, swing.action())   # (a movement attack: its own action)


## Which slash of the combo comes now. Movement attacks don't count toward it.
func _next_step(move: String) -> int:
	if move != "":
		return swing.step
	var goes_on := since_end <= st.combo_window or swinging()
	return (swing.step + 1) % maxi(st.combo_hits, 1) if goes_on and since_swing < 90.0 else 0


func _slash_time(of: SwordSwing) -> float:
	var slow := of.is_finisher() or of.move == "grapple"   # (the overhead cuts take longer)
	var time := st.swing_time * (st.finisher_time_mult if slow else 1.0) * (1.0 - clampf(st.speed_tempo, 0.0, 0.9) * heat())
	return time * 0.8 if of.move == "dash" else time   # (the draw cut is a flash)


## Quick Cut: a cut that starts far from where the blade is (the other side, above...) gets a moment to get there, smeared,
## instead of jumping; one that starts near it (the cocked rest) is instant.
func _windup(of: SwordSwing) -> float:
	if not st.quick_cut or st.far_windup <= 0.0 or of.held_back():
		return 0.0
	var reach := path.blade_len * 0.7
	var start := path.pose(of, path.wound_up())
	var now := view.held_plain()
	var far := (now.hand + now.dir.normalized() * reach).distance_to(start.point(reach))
	return clampf((far - NEAR_START) * WINDUP_PACE, 0.0, st.far_windup)


## A grapple strike, waiting till you're there.
func _wait_for_strike(delta: float) -> void:
	if not waiting_to_strike():
		return
	_strike_wait -= delta
	var h := hooked_enemy()
	if h == null or not Combat.is_alive(h):
		_strike_wait = 0.0
	elif _strike_reaches(h):
		_strike_wait = 0.0
		slash()


# ---------------------------------------------------------------- the slash, tick by tick

func _tick_swing(delta: float) -> void:
	if swing.time < 0.0 or (swing.dash != null and swing.dash.wait(delta)):   # (over; or a dash cut whose blade is still waiting for the dash to end)
		return
	var was := swing.time
	if swing.biting > 0.0:   # biting through a body: slowed, then it tears free
		swing.biting -= delta
		swing.time += delta * st.drag_speed
	else:
		swing.time += delta
	lunge.carry(swing, delta)
	var till := swing.cuts_till()
	if swing.time >= swing.cuts_from() and was <= (swing.length if swing.dash != null else till):   # (a dash cuts all along its path)
		var pending := hits.sweep(swing.time >= till)
		if swing.goes_through():
			swing.dash.freeze()
			if was < till and swing.time >= till:
				swing.dash.throw_blood()
		# The blade reached the crosshair having cut nothing, with nothing left ahead: a wall?
		if not swing.wall_checked and swing.dash == null and swing.along() >= path.before_crosshair(swing.cut()):
			swing.wall_checked = true
			if swing.hits == 0 and pending == 0 and not swing.cut_dead and _bounce_off_wall():
				return
	if swing.time >= swing.length:
		swing.time = -1.0
		since_end = 0.0


# ---------------------------------------------------------------- a slash that ends early

## The slash stops where it is and the blade goes back to rest from there.
func break_off() -> void:
	_strike_wait = 0.0
	if not swinging():
		return
	swing.stop()
	since_end = 0.0
	view.leave_from_here()


## (SwordView) A blade action that comes back to rest is over: the way back starts now, and the combo's moment counts
## from here.
func action_over() -> void:
	since_end = 0.0


## (SwordHits) An enemy caught your blade on its own (HitResult.warded): the cut stops dead and is thrown back. No slash
## for a moment, but your guard can come up at once: it's about to swing back.
func caught(at: Vector3) -> void:
	swing.stop()
	since_end = 0.0
	forget_click()
	_caught_left = CAUGHT
	var poses := SwordPath.POSES
	var p := path.drawn_back()
	var a := BladeAction.new(poses.caught_kick, false, true)
	a.key_pose(0.0, view.held())
	a.key(poses.caught_time, p.hand + poses.caught_back, (p.dir + poses.caught_turn).normalized())
	a.key(CAUGHT, p.hand + poses.caught_back_after, (p.dir + poses.caught_turn_after).normalized())
	view.play(a)
	Fx.hitstop(0.06)
	player.camera.add_trauma(0.3)
	Fx.impact(at, Color(1.0, 0.95, 0.8), 1.4)


## Nothing was cut: if the blade met a wall, it bounces back the way it came and the rest of the cut never happens.
func _bounce_off_wall() -> bool:
	var cam := player.camera
	var eye := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * st.reach * 0.85, Layers.SOLID, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return false
	var k := swing.along()
	var back := path.pose(swing, maxf(k - 0.3, 0.0))
	var here := path.pose(swing, k)
	swing.stop()
	since_end = 0.0
	var a := BladeAction.new(-path.view_kick(swing) * 0.7, false, true)
	view.play(a.key(0.0, here.hand, here.dir).key(0.06, back.hand, back.dir).key(0.17, back.hand, back.dir))
	var at: Vector3 = hit["position"]
	Fx.impact(at, Color(1.0, 0.9, 0.6), 0.7)
	if st.sparks:
		var n: Vector3 = hit["normal"]
		for i in 5:
			var d := (n + Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.8), randf_range(-0.8, 0.8))).normalized()
			Fx.tracer(at, at + d * randf_range(0.25, 0.5), Color(1.0, 0.85, 0.4), 0.4, 0.1)
	cam.add_trauma(0.1)
	clanged.emit()
	return true


# ---------------------------------------------------------------- the dive (plunge)

## Dive blade-first: the slam, with the blade leading; the hit lands with it (_on_slammed).
func _start_dive() -> void:
	var next := SwordSwing.new(path, "plunge", swing.step)
	next.power = power()
	next.heat = swing.heat   # (how far the view goes along with a dive follows the slash before it, as with a guard's flick or knock)
	next.diving = true
	swing.finish()
	swing = next
	player.slam.start(st.plunge_keep)
	player.camera.add_trauma(0.08)
	# Raise it overhead, then drive it point-down for the dive.
	var poses := SwordPath.POSES
	var a := BladeAction.new(poses.plunge_kick, true)
	a.key_pose(0.0, view.held())
	a.key(poses.plunge_times.x, poses.plunge_raise_pos, poses.plunge_raise_back if st.hand_grip == BladeStats.HandGrip.REVERSE else poses.plunge_raise_dir)
	a.key_pose(poses.plunge_times.y, path.dive())
	view.play(a)
	special.emit("plunge")
	swung.emit(swing.step, swing.power)
	tell_used(_blade, &"plunge")


## He comes down blade first, or just did: the blade's moves then are the dive's, nothing knocks it about.
func dives() -> bool:
	return swing.diving or (swing.move == "plunge" and since_swing < 0.5)


## The slam landed: if you were diving, the blade drives into the ground, holds, then comes back up, and hits everything
## round where you came down.
func _on_slammed(fall: float) -> void:
	if not swing.diving:
		return
	swing.diving = false
	since_swing = 0.0
	var poses := SwordPath.POSES
	var a := BladeAction.new(poses.land_kick, false, true)
	a.key_pose(0.0, path.dive())
	a.key(poses.land_times.x, poses.plunge_pos + poses.land_drive, poses.plunge_dir)
	a.key(poses.land_times.y, poses.plunge_pos + poses.land_drive + poses.land_settle, poses.plunge_dir)
	view.play(a)
	# Count once: the dive's fall speed is its speed bonus. Off: the old x2.5 growing with the fall.
	swing.power = power_at(fall) if st.count_speed_once else clampf(fall / maxf(player.slam.slam_speed, 1.0), 0.5, 1.5)
	hits.land_dive(player.global_position)


# ---------------------------------------------------------------- what the player asks its weapon (WeaponHandler)

## (Only the drawing goes on: _physics_process waits, the view draws with no time passing.)
func draws_when_paused() -> bool:
	return true


func hand_hold() -> HandHold:
	return view.hand()


func hide_in_hands() -> void:
	if view.pivot != null:
		view.pivot.visible = false


## A switch started: a click still waiting was for the one going away.
func putting_away(_slot: int) -> void:
	forget_click()


func on_respawn() -> void:
	break_off()   # (a lunge still on its way would pull you off the spawn point)
	view.stop_action()
	forget_click()
	guard.reset()   # (a guard broken before you died is whole again)


func guard_hit(hit: HitInfo) -> float:
	return guard.guard_hit(hit)


func guarding_now() -> bool:
	return guard.up


## A raised guard slows you (Guard Move Speed).
func move_mult() -> float:
	return st.guard_move_mult if guard.up else 1.0


## How far a slash reaches (enemies reading you see a swing coming from this far).
func reach_of(_d: WeaponDef) -> float:
	return st.reach


func exclusive() -> bool:
	return st.enabled and st.sword_only


func readout(_d: WeaponDef, _hud: Hud) -> Dictionary:
	return hud.readout()


func draw_crosshair(on: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> bool:
	hud.draw_crosshair(on, cv, c, outline)
	return true


func draw_meter(_on: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	hud.draw_meter(cv, c, outline)


# ---------------------------------------------------------------- online, recordings

## A friend's sword (their copy `r`): the swing, a block on their guard (its sound and a spark on the blade), the guard
## breaking.
func show_remote(kind: String, args: Array, r: Node3D, at: Vector3) -> void:
	var rp := r as RemotePlayer
	if rp == null:
		return
	var blade_at := rp.eye() + rp.look() * 0.6 + Vector3.DOWN * 0.35
	match kind:
		"swing":
			var their_power := float(args[1]) if args.size() >= 2 and (args[1] is float or args[1] is int) else 1.0
			var steer: Vector3 = args[3] if args.size() >= 4 and args[3] is Vector3 and (args[3] as Vector3).is_finite() else Vector3.ZERO
			rp.act("swing", their_power, clampi(int(args[0]), 0, 9) if args.size() >= 1 and args[0] is int else 0, args[2] if args.size() >= 3 and args[2] is String else "", steer)
			Sfx.play("swing", at, clampf(0.7 + their_power * 0.25, 0.6, 1.3))
		"block":   # [shot / cut / heavy / perfect]
			var what := String(args[0]) if args.size() >= 1 and args[0] is String else ""
			if what in ["shot", "cut", "heavy", "perfect"]:
				Sfx.play("parry" if what == "perfect" else "block_" + what, at)
				Fx.impact(blade_at, Color(1.0, 0.95, 0.6) if what == "perfect" else Color(0.6, 0.9, 1.0), 1.2 if what == "perfect" else 0.7)
				Net.blocks_seen += 1
		"knock":   # [BladeAction.told()..., the guard is up]: something knocks their blade about
			var knock := BladeAction.heard(args)
			if knock != null:
				rp.knocked(knock, args.size() >= 5 and args[4] is bool and args[4])
		"guard_break":   # [seconds]
			if args.size() >= 1 and args[0] is float and is_finite(args[0]):
				rp.guard_broken(clampf(args[0], 0.0, 5.0))
			Sfx.play("guard_break", at)
			Fx.impact(blade_at, Color(1.0, 0.35, 0.2), 1.8)
			Net.blocks_seen += 1


## (Telemetry calls this, on your own player only.)
func bind_telemetry() -> void:
	SwordRecording.bind(self)
