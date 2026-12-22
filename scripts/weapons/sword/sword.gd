class_name Sword
extends WeaponHandler
## The sword: a weapon (key 1, or the wheel), or the only one (Lab "sword only").
## Left click slashes: a 3-hit combo (right-to-left, back across, an overhead finisher).
## Speed is the weapon: a slash's damage follows how fast you were moving (standing is weak,
## a sprint / dash / slide / swing / fall hits hard). A small lunge carries you the last
## metres to whatever you aim at. Right click guards: shots in front bounce off, body hits
## in front are mostly blocked; guarding just as it lands is PERFECT (no damage, the shot
## flies back at the boss, a little health back, and the next slash is a riposte).
## Movement attacks: slash during a dash (cuts along the path), in the air looking down
## (plunge), while sliding (a wide low sweep), or at an enemy you hooked (grapple strike).
## Lives under the camera like the gun. It is the WeaponHandler of blade weapons (WeaponDef kind
## BLADE); the Gun holds the slots and the swap, and stands down while this is in your hands.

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



## The numbers it works with: the blade in your hands (else the first blade), your own copy of its
## WeaponDef's BladeStats (the Lab tunes it: its section is the WeaponDef's lab_section).
var st: BladeStats
var _stats := {}   # slot -> that blade's BladeStats (your copy)
var _st_slot := -1   # (the slot st is from)

## Every pose and arc the blade uses (hands, blade directions, guard poses, cut tables): data,
## edit it in the Inspector (SwordPoses). (A var, not a const: a const's fields get baked into
## the compiled script, and changes to the file in a running game would never show.)
static var POSES: SwordPoses = preload("res://resources/weapons/sword_poses.tres")

var step := 0                  ## the slash in progress / last one (0 = combo start)
var since_swing := 99.0        ## seconds since the last slash started (bosses read it for counters)
var guarding := false
var force_guard := false       ## tests / console: hold the guard up without the mouse
var riposte_ready := false
var lunge_target: Node = null  ## what the next slash would lunge at (the HUD brackets it)
var _swing_t := -1.0           ## time into the current slash (-1 = not slashing)
var _swing_len := 0.3
var _windup := 0.0             ## extra seconds to reach a far cut start (quick cut)
var _dip := 0.0                ## body dip into the cut (camera drop, metres)
var _since_end := 99.0
var _buffer_t := 0.0
var _hit_list: Array = []
var _hits_this := 0
var _power := 1.0              ## momentum multiplier locked in when the slash started
var _riposte_this := false
var _riposte_told := false   ## this riposte swing has told the style meter it landed (once per swing)
var _lunge_to: Node = null
var _lunge_t := 0.0
var _step_left := 0.0   ## metres of this slash's forward step still to go (Slash Step)
var _clang_checked := false
var _peak := 0.0               ## recent top speed (momentum memory)
var _peak_t := 0.0
var _guard_t := 0.0            ## seconds the guard has been up
var _lowered_t := 99.0         ## seconds since it came down
var _perfect_ok := false
var _riposte_t := 0.0
var _flash := 0.0              ## edge flash (perfect guard, riposte)
var meter := 100.0             ## what the guard can still stop (guard_meter when full)
var _broken_t := 0.0           ## seconds left of a broken guard
var _pose_i := 0               ## which guard pose the blade is in (POSES.guard_hand / guard_dir): it changes with every block
var _strain_t := 0.0           ## clock for the blade's tremble when the meter is low
var _last_stop := 0.0          ## the biggest shot the guard stopped this frame (how hard the blade kicks)

# Model
var _pivot: Node3D
var _edge_mat: StandardMaterial3D
var _blade_mat: StandardMaterial3D   ## (null: the model's metal keeps its own look)
var _fires: Array[GeometryInstance3D] = []   ## what burns in the blade (it burns up with your speed)
var _iron: Array[GeometryInstance3D] = []    ## the metal that fire lights
var _cells: GeometryInstance3D               ## the guard's glass cells: the guard meter (or null)
const GUARD_CELLS := 5
var _blade_len := SwordModel.LENGTH
var _trail_mesh: ImmediateMesh
var _trail_node: MeshInstance3D
var _trail_pts: Array = []     ## [inner, tip, age] in camera space
var _pose_xf := Transform3D()
var _line_w := 0.0   ## 0..1: how far into a slash on its screen line (Swing Style lines): the hold's turns and the sway fade out so the tip stays on the line
var _roll := 0.0   ## how far a tilted blade is turned on its length right now, so its edge leads (_edge_roll)
var _shown_xf := Transform3D()   ## the pose as it's drawn: In your hands (grip, place, size) on top
var _from_hand := Vector3.ZERO  ## where the blade was when this slash began (a chained cut starts there)
var _from_dir := Vector3.UP
var _end_hand := Vector3.ZERO   ## where the last cut finished (the recovery arcs back from there)
var _end_dir := Vector3.UP
var _view := Vector3.ZERO       ## the camera offset the swing is easing toward / at
var move := ""                  ## the slash in progress: "" (combo), "dash", "sweep", "grapple" ("plunge" while diving)
var marks_made := 0             ## cut marks drawn (tests)
var _plunging := false          ## diving blade-first; the hit lands with the slam
var _strike_wait := 0.0         ## a grapple strike waiting for you to arrive
var _dash_from := Vector3.ZERO  ## where the dash-slash's path starts
var _hold_draw := false         ## dash cut: the blade stays drawn back till the dash ends, then it all lands at once
# The dash cut with the blade going through with you (Dash Slash Style).
var _through := false           ## this slash is one
var _dash_q := 0.0              ## how far across the blade is: 0..1 the sweep, 1..2 the flick
var _dash_len := 0.15           ## game seconds the dash still had when you clicked
var _bite_t := 0.0              ## the blade catching in a body: it lags, then tears free
var _froze := false             ## its one freeze is done
var _dash_back := false         ## this dash slash already gave its dash back (Dash Back On Kill)
var _blade_blood: Array = []    ## the colours of what it cut (the flick throws them off)
var _slow_on := false           ## its slow motion is on
var _last_cut := 0.0            ## real time it last cut something
var _together: BladeCut.Together   ## what it killed in slow motion, waiting to come apart
const SLOW_AHEAD := 3.5         ## metres before the first one that time slows
const SLOW_AFTER := 0.18        ## real seconds it stays slow after the last one
const FLICK_TIME := 0.07        ## game seconds the flick takes
# The sword's own freezes (Clear Freezes): one for a cut, a longer one for a kill, each once a slash.
var _cut_froze := false
var _kill_froze := false
var _trail_clock := 0.0            ## real time the trail was last drawn
var _standing: BladeCut.Together   ## what this slash killed stands, shaking, until its freeze ends
var _recover_ok := false        ## something ended that the blade should arc back to rest from
# A one-off blade action (parry flick, guard knock, plunge raise / landing, wall bounce):
# keyframes [seconds, hand, blade direction, the way the edge faces (left out: however it comes)], played once in _process.
var _act_keys: Array = []
var _act_turns: Array[Basis] = []   ## how the blade is turned at each key: carried from one to the next without rolling in the fist (_act)
var _act_t := -1.0
var _act_kick := Vector3.ZERO   ## view kick at its start (fades over the action)
var _act_trail := false
var _act_recover := false       ## arc back to rest after it (else: back to the guard / rest by smoothing)
var _flick := Vector2.ZERO      ## recent view turn (degrees: x right, y up), fading over ~0.1 s
var _last_look := Vector2.INF
var _steer := false             ## this cut follows a mouse flick
var _steer_u := Vector3.RIGHT   ## ...its start side (camera space); the blade moves the other way
var _swing_heat := 0.0          ## heat() locked in when the slash started (shapes the cut)
var _drag_t := 0.0              ## blade biting through a body: slowed
var _hit_kick := Vector3.ZERO   ## view jolt along the cut (degrees: pitch, yaw, roll), fading
var _glint := 0.0
var _glint_check := 0.0
var _in_reach := false
var _sway_p := Vector3.ZERO       ## sway: offset of the blade (camera space, metres)...
var _sway_r := Vector3.ZERO       ## ...and its turn round the hand (radians: pitch, yaw, roll)
var _motion := HeldMotion.new()   ## the shared motion (the guns have their own copy)
var _spin := GuardSpin.new()      ## Guard Animation: spin
var _hand_home := Transform3D()   ## where the hand sits on the handle (its marker moves when the hand lets go)


func _init() -> void:
	event_id = &"sword"
	st = stats_of(Weapons.LIST.find(_blade_def()))
	if st == null:   # (no blade in the roster: its defaults, so nothing reads a missing number)
		st = BladeStats.new()


## A blade's numbers, your copy (made the first time: its WeaponDef's BladeStats, its reach from
## the WeaponDef's). Null: not a blade.
func stats_of(slot: int) -> BladeStats:
	if not _stats.has(slot):
		var d := Weapons.def(slot)
		if not works(d):
			return null
		var s: BladeStats = d.blade.duplicate() if d.blade != null else BladeStats.new()
		if d.reach > 0.0:
			s.reach = d.reach
		s.changed.connect(_loadout_changed)
		_stats[slot] = s
	return _stats[slot]


## A pose as it's drawn: the grip turns the blade in your fist (flipped, tilt), then the whole
## sword moves, turns round the middle of the screen and grows (In your hands). Camera space.
## roll: how far the blade is turned on its own length (so a tilted blade's edge still leads: _edge_roll).
## on_line: 0..1, how far into a slash on its screen line: there the grip's turns and View Roll fade out
## (Blade Turn stays: it spins the blade on its length and moves no tip); the handle still moves.
func shown(xf: Transform3D, roll := 0.0, on_line := 0.0) -> Transform3D:
	var grip := _grip(false)
	if on_line > 0.0:
		grip = Basis().slerp(grip, 1.0 - on_line)
	var b := xf.basis * grip * _turn()
	if roll != 0.0:
		b = Basis(b.y.normalized(), roll) * b
	var out := Transform3D(b, xf.origin + Vector3(st.view_right, -st.view_down, -st.view_forward))
	if st.view_roll != 0.0 and on_line < 1.0:
		out = Transform3D(Basis(Vector3.BACK, -deg_to_rad(st.view_roll) * (1.0 - on_line)), Vector3.ZERO) * out
	if st.view_size != 1.0:
		out.basis = out.basis.scaled_local(Vector3.ONE * st.view_size)
	return out


## How the blade sits in your fist (Flip The Sword, Grip Tilt), in the pose's own space.
func _grip(with_turn := true) -> Basis:
	var grip := Basis()
	if st.reverse_grip:   # the blade out of the bottom of the fist: flipped round the edge's line, so the edge still leads
		grip = Basis(Vector3.RIGHT, PI)
	if st.grip_tilt != 0.0:
		grip = grip * Basis(Vector3.BACK, -deg_to_rad(st.grip_tilt))
	if st.grip_lean != 0.0:   # toward you / away, round the edge's line
		grip = grip * Basis(Vector3.RIGHT, deg_to_rad(st.grip_lean))
	return grip * _turn() if with_turn else grip


## Blade Turn: the blade spun on its own length.
func _turn() -> Basis:
	return Basis(Vector3.UP, deg_to_rad(st.blade_turn)) if st.blade_turn != 0.0 else Basis()


## A tilted blade (Grip Tilt) sweeps at a slant to the pose its cut was made for, so its edge could
## trail: while it moves fast, it turns on its own length until the edge faces the way it goes.
func _edge_roll(prev: Transform3D, now: Transform3D, delta: float) -> float:
	if st.grip_tilt == 0.0 or _line_w > 0.5 or delta <= 0.0 or prev == Transform3D():   # (on a slash's line the tilt is faded out: nothing to turn)
		_roll = lerp_angle(_roll, 0.0, 1.0 - exp(-20.0 * delta)) if delta > 0.0 else _roll
		return _roll
	var g := _grip()
	var r := g * Vector3(0.0, _blade_len * 0.7, 0.0)
	var v := (now * r - prev * r) / delta
	var b := now.basis * g
	var y := b.y.normalized()
	var vp := v - y * v.dot(y)
	var want := 0.0
	if vp.length() > 1.5:
		var x := (Basis(y, _roll) * b).x.normalized()
		want = _roll + x.signed_angle_to(vp.normalized(), y)
	_roll = lerp_angle(_roll, want, 1.0 - exp(-45.0 * delta))
	return _roll


## (Your arm: PlayerBody) where the hand is on the handle.
func hand_hold() -> HandHold:
	var hold := _pivot.get_node_or_null("Hand") as HandHold if _pivot != null else null
	if hold != null:
		hold.reverse = st.hand_grip == 1
		if st.guard_look == 1:
			hold.reverse = false
			hold.transform = _spin.hand(_hand_home, _pivot.transform, st.hand_grip == 1)
			hold.pose = &"open" if _spin.loose() else &"round"
		elif hold.transform != _hand_home:   # (switched back)
			hold.transform = _hand_home
			hold.pose = &"round"
	return hold


## (Player) Paused (the Lab open), it still draws its pose, so a pose or hold knob shows at once;
## nothing else moves on (_physics_process waits, _process runs with no time passing).
func draws_when_paused() -> bool:
	return true


func lab_target(d: WeaponDef) -> Object:
	return stats_of(Weapons.LIST.find(d))


func _ready() -> void:
	# (Online: what friends see of it; show_remote plays it on their copy of you.)
	swung.connect(func(step: int, power: float) -> void: net_event.emit("swing", [step, power]))
	block_landed.connect(func(kind: String, _left: float) -> void: net_event.emit("block", [kind]))   # (the shooter hears they hit a guard)
	blocked.connect(func(perfect: bool) -> void:
		if perfect:
			net_event.emit("block", ["perfect"]))
	guard_broken.connect(func() -> void: net_event.emit("guard_break", []))
	_bind_sounds()
	if player != null:
		blocked.connect(func(perfect: bool) -> void:
			if perfect:
				player.did.emit(&"perfect_guard"))
		deflected.connect(func(_n: int, perfect: bool) -> void:
			if perfect:
				player.did.emit(&"perfect_guard"))
		slashed.connect(func(_r: HitResult) -> void: player.did.emit(&"cut"))   # (a slash of yours landed)
	_build_model()
	set_physics_process(player != null)
	set_process(player != null)
	process_mode = Node.PROCESS_MODE_ALWAYS   # (draws_when_paused)
	if player != null:
		player.slammed.connect(_on_slammed)
		_motion.attach(player)


# ---------------------------------------------------------------- state

## Blade weapons are the Sword's (WeaponDef kind BLADE). (in_hand(): one of them is in your hands.)
func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.BLADE


## It exists while its blade is on (`enabled`: Lab > Weapons > Which weapons exist).
func carries(d: WeaponDef, slot: int) -> bool:
	return works(d) and stats_of(slot).enabled


## The HUD's weapon part (WeaponHandler.readout): the damage your speed gives right now
## ("x1.4", from white to gold as it climbs: speed_tint) and, with momentum on, a bar
## from standing still to top speed with a tick at each step (x1, x2...). Shown while it's
## above the standing-still damage.
func readout(_d: WeaponDef, _hud: Node) -> Dictionary:
	var pw := power()
	var col := speed_tint() if pw >= 0.99 else Color(0.8, 0.85, 0.95, 0.9)
	var r := {show = pw > st.still_mult + 0.05, big = "x%.1f" % pw, big_color = col}
	if player.momentum.speed_damage and player.momentum.top() > 1.0:
		var still := st.still_mult
		var top_m := player.momentum.top()
		r.bar = clampf(inverse_lerp(still, top_m, pw), 0.0, 1.0)
		r.bar_color = Color(col, 0.9)
		r.ticks = range(1, int(top_m)).map(func(x: int) -> float: return clampf(inverse_lerp(still, top_m, x), 0.0, 1.0))
	return r


func _can_act() -> bool:
	return in_hand() and not player.arsenal.swapping and not player.is_using_item() and player.health > 0.0 \
		and player.buttons.live()


## Swing Style lines: each cut one clean arc along its angle (_line_pose).
## A slash that follows its line on the screen (Swing Style lines: the combo cuts, the finisher, a flick-steered cut).
func _screen_cut(i: int) -> bool:
	return lines() and i in [0, 1, 2, 6]


## The screen line of slash i (camera space, z = 0): from the middle toward the end it starts at. Clock
## positions (First / Second Slash Line, Finisher Line); a flick snaps to the nearest half hour.
func _line_dir(i: int) -> Vector3:
	var a: float
	if i == 6:
		a = snappedf(atan2(_steer_u.x, _steer_u.y), PI / 12.0)
	else:
		a = [st.cut1_line, st.cut2_line, st.finisher_line][clampi(i, 0, 2)] * PI / 12.0
	return Vector3(sin(a), cos(a), 0.0)


func lines() -> bool:
	return st.swing_style == 2


func swinging() -> bool:
	return _swing_t >= 0.0 and _swing_t < _swing_len


## Bodies the slash in progress has cut so far (its sounds climb with each one).
func cut_count() -> int:
	return _hits_this


## The slash in progress (or the last one) is the combo's big last hit.
func is_finisher() -> bool:
	return move == "" and st.combo_hits > 1 and step == st.combo_hits - 1


## A big swing: the finisher or a movement attack (sounds, hit-stop).
func is_big() -> bool:
	return is_finisher() or move != ""


## Which cut the blade draws: 0 / 1 combo, 2 overhead finisher, 3 sweep, 4 dash, 5 grapple strike,
## 6 a combo cut steered by a mouse flick.
func _cut() -> int:
	match move:
		"sweep":
			return 3
		"dash":
			return 4
		"grapple":
			return 5
	if _steer:
		return 6
	return 2 if is_finisher() else step % 2


## The enemy on the end of your grapple (or just reached through it), if any.
func _hooked_enemy() -> Node3D:
	var hook: Grapple = player.grapple if player != null else null
	return hook.hooked_enemy() if hook != null else null


## The movement attack a slash right now would be ("" = a combo cut).
func _pick_move() -> String:
	if st.grapple_strike:
		var h := _hooked_enemy()
		if h != null and Combat.is_alive(h):
			return "grapple" if Combat.surface_distance(h, player.camera.global_position) <= st.reach + 0.5 else "grapple_wait"
	if st.plunge and not player.is_on_floor() and player.head.rotation.x <= -deg_to_rad(st.plunge_pitch) and player.slam.can_slam():
		return "plunge"
	if st.dash_slash and player.dash.lets_hit() and (player.is_dashing() or player.dash.since_start() <= player.dash.dash_time + st.dash_slash_grace):
		return "dash"
	if st.slide_sweep and player.sliding:
		return "sweep"
	return ""


## Damage multiplier for this speed (m/s).
func power_at(speed: float) -> float:
	return player.momentum.mult(speed, st.still_mult) if player != null else 1.0


## Your recent top speed, in m/s (what momentum reads).
func recent_speed() -> float:
	return maxf(_peak, player.velocity.length() if player != null else 0.0)


## The speed multiplier locked in by the slash in progress (or the last one).
func swing_power() -> float:
	return _power


## The multiplier a slash would get right now (your recent top speed).
func power() -> float:
	return power_at(recent_speed())


## 0..1 of the way from running to x2 damage (the HUD and the blade glow read it).
func heat(p := -1.0) -> float:
	return player.momentum.heat(power() if p < 0.0 else p) if player != null else 0.0


## 0..1 of the way from x2 to the most damage speed gives: the gold tier.
func top_heat(p := -1.0) -> float:
	return player.momentum.top_heat(power() if p < 0.0 else p) if player != null else 0.0


## The edge colour for a damage multiplier (default: right now): cyan, orange at x2, gold at the most speed gives.
func glow_color(p := -1.0) -> Color:
	return st.edge_color.lerp(st.hot_color, heat(p)).lerp(st.top_color, top_heat(p))


## A move's own bonus on top of the speed bonus. With count_speed_once, moves that are
## speed themselves (dash cut, sweep, plunge) get none: their speed is already counted.
func move_bonus(mv: String, finisher := false, strike := false) -> float:
	match mv:
		"dash":
			return 1.0 if st.count_speed_once else st.dash_slash_mult
		"sweep":
			return 1.0 if st.count_speed_once else st.sweep_mult
		"plunge":
			return 1.0 if st.count_speed_once else st.plunge_mult
		"grapple":
			return st.grapple_strike_mult if strike else 1.0
	return st.finisher_mult if finisher else 1.0


## Damage of one cut: slash damage x speed bonus x the move's bonus (x riposte), never more
## than max_total times the slash damage.
func cut_damage(speed_mult: float, bonus: float, riposte := false) -> float:
	return st.cut_damage(speed_mult, bonus, riposte)


func _loadout_changed() -> void:
	if not is_node_ready() or player == null or player.arsenal == null:
		return
	var a: Arsenal = player.arsenal
	var mine := Weapons.LIST.find(_blade_def())
	if st.sword_only and st.enabled:
		a.swapping = false   # (a switch to a gun on its way: called off)
		a.set_weapon(mine)
	a.loadout_changed()   # (turned off while in your hands: back to the first weapon you carry)


# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if player != null and player.arsenal != null and player.arsenal.weapon != _st_slot and works(Weapons.def(player.arsenal.weapon)):   # (another blade in your hands: its numbers)
		_st_slot = player.arsenal.weapon
		st = stats_of(_st_slot)
	since_swing += delta
	_since_end += delta
	if player != null and player.arsenal != null and player.arsenal.swapping:   # (clicked while it comes up: it cuts as soon as it's up, however early you clicked)
		if player.buttons.pressed_early(self, &"slash"):
			_buffer_t = st.input_buffer
	elif not (player != null and player.dash.stops_hits()):   # (a click in a dash you can't hit in waits for its end)
		_buffer_t -= delta
	_riposte_t -= delta
	_caught_t -= delta
	_lowered_t += delta
	_track_speed(delta)
	_track_flick(delta)
	_tick_meter(delta)
	if _riposte_t <= 0.0:
		riposte_ready = false
	if _plunging and not player.slam.active():   # the dive was cut short (a dash, a hook): no landing hit
		_plunging = false
	if not in_hand():
		_end_slow_cut()
		_drop_guard()
		_swing_t = -1.0
		_hold_draw = false
		_plunging = false
		_strike_wait = 0.0
		lunge_target = null
		_in_reach = false
		return
	var act := _can_act() and _broken_t <= 0.0   # (a broken guard: the blade is knocked aside for a moment)
	_glint_check -= delta
	if _glint_check <= 0.0:
		_glint_check = 0.1
		_in_reach = st.reach_glint and not swinging() and _reach_target()
	if swinging() or not (st.lunge and act):
		lunge_target = _lunge_to if swinging() else null
	elif Engine.get_physics_frames() % 3 == 0:   # (what the HUD brackets: every 3rd tick is plenty; the slash looks again itself)
		lunge_target = _find_lunge_target()
	if act and player.buttons.pressed(self, &"slash"):
		_buffer_t = maxf(st.input_buffer, 0.001)   # (0: no early clicks, but a click always counts right away)
	if _strike_wait > 0.0:   # a grapple strike, waiting till you're there
		_strike_wait -= delta
		var h := _hooked_enemy()
		if h == null or not Combat.is_alive(h):
			_strike_wait = 0.0
		elif Combat.surface_distance(h, player.camera.global_position) <= st.reach + 0.5:
			_strike_wait = 0.0
			slash()
	if act and _buffer_t > 0.0 and _caught_t <= 0.0 and not swinging() and not _plunging and _strike_wait <= 0.0 and not player.dash.stops_hits():
		_buffer_t = 0.0
		slash()
	_tick_swing(delta)
	var want_guard := _broken_t <= 0.0 and ((force_guard and st.guard_enabled) or act and st.guard_enabled and not swinging() and player.buttons.held(self, &"guard"))
	if want_guard and not guarding:
		_raise_guard()
	elif not want_guard and guarding:
		_drop_guard()
	if guarding:
		_guard_t += delta
		_guard_shots()


## The slash stops where it is and the blade goes back to rest from there.
func break_off() -> void:
	_strike_wait = 0.0
	if not swinging():
		return
	_end_slow_cut()
	_swing_t = -1.0
	_since_end = 0.0
	_recover_ok = true
	_end_hand = _cur_hand()
	_end_dir = _cur_dir()
	_hold_draw = false
	_lunge_t = 0.0
	_step_left = 0.0


## (Arsenal) A switch started: a click still waiting was for the one going away.
func putting_away(_slot: int) -> void:
	_buffer_t = 0.0


## How the view has turned lately (a flick): degrees, x = right, y = up; fades over ~0.1 s.
func _track_flick(delta: float) -> void:
	if player == null:
		return
	var look := Vector2(player.rotation.y, player.head.rotation.x)
	if _last_look != Vector2.INF:
		var d := Vector2(-angle_difference(_last_look.x, look.x), look.y - _last_look.y)
		_flick = _flick * exp(-delta / 0.06) + d * (180.0 / PI)
	_last_look = look


## Something alive in front, inside cutting reach (the edge glints).
func _reach_target() -> bool:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var at := Combat.closest_point(t, eye)
		var dist := Combat.surface_distance(t, eye)
		if dist <= st.reach and (dist <= 0.4 or (at - eye).normalized().dot(fwd) >= st.arc) and Combat.reaches(eye, t):
			return true
	return false


func _track_speed(delta: float) -> void:
	if player == null:
		return
	var p := Momentum.remember(Vector2(_peak, _peak_t), player.velocity.length(), delta, player.momentum.speed_memory)
	_peak = p.x
	_peak_t = p.y


## Start a slash (also callable from tests / the console).
func slash() -> void:
	if player == null or _broken_t > 0.0 or player.dash.stops_hits():   # (knocked aside: wait)
		return
	_drop_guard()
	var mv := _pick_move()
	if mv == "grapple_wait":   # still flying in on the rope: strike when you get there
		_strike_wait = st.grapple_strike_wait
		return
	_act_t = -1.0   # a slash cuts any blade action short
	_recover_ok = true
	if mv == "plunge":
		_start_plunge()
		return
	move = mv
	_hold_draw = move == "dash" and player.is_dashing()
	_end_slow_cut()
	_through = move == "dash" and st.dash_style == 1
	_dash_q = 0.0
	_dash_len = maxf(player.dash.time_left(), 0.02)
	_bite_t = 0.0
	_froze = false
	_dash_back = false
	_blade_blood = []
	if move == "":   # movement attacks don't count toward the combo
		var carry := _since_end <= st.combo_window or swinging()
		step = (step + 1) % maxi(st.combo_hits, 1) if carry and since_swing < 90.0 else 0
	# A mouse flick as you click steers a combo cut along it (the finisher stays an overhead chop).
	_steer = move == "" and st.steer_cuts and not is_finisher() and _flick.length() >= (Pad.steer_flick_pad if Pad.using_pad else st.steer_flick)   # a stick turns steadily fast: needs a bigger flick
	if _steer:
		var m := _flick.normalized()
		_steer_u = Vector3(-m.x, -m.y, 0.0)   # it starts on the far side and runs the way you flicked
	var finisher := is_big()
	var slow := is_finisher() or move == "grapple"   # the overhead cuts take longer
	_swing_len = st.swing_time * (st.finisher_time_mult if slow else 1.0) * (1.0 - clampf(st.speed_tempo, 0.0, 0.9) * heat())
	if move == "dash":   # the draw cut is a flash
		_swing_len *= 0.8
	_dash_from = player.camera.global_position
	_from_hand = _pose_xf.origin if _pose_xf != Transform3D() else POSES.rest_pos
	_from_dir = _pose_xf.basis.y if _pose_xf != Transform3D() else POSES.rest_dir
	_swing_t = 0.0
	since_swing = 0.0
	_hit_list.clear()
	_hits_this = 0
	_fresh_freezes()
	_clang_checked = false
	_power = power()
	if move == "dash":   # slashing as the dash starts: it's the dash's speed you hit with
		_power = maxf(_power, power_at(player.dash.dash_speed))
	_swing_heat = heat(_power)
	# A cut that starts far from where the blade is (the other side, above...) gets a moment to
	# get there, smeared, instead of jumping; one that starts near it (the cocked rest) is instant.
	_windup = 0.0
	if st.quick_cut and st.far_windup > 0.0 and not _hold_draw:
		var go := _arc_pose(_cut(), _coil_k())
		var far := (_from_hand + _from_dir.normalized() * _blade_len * 0.7).distance_to(go[0] + go[1] * _blade_len * 0.7)
		_windup = clampf((far - 0.45) * 0.08, 0.0, st.far_windup)
	_drag_t = 0.0
	_riposte_this = riposte_ready
	_riposte_told = false
	riposte_ready = false
	# Lunge: a combo cut pulls you to what you aim at, a grapple strike to what you hooked;
	# a dash or a slide already carries you.
	_lunge_to = null
	if move == "grapple":
		_lunge_to = _hooked_enemy()
	elif move == "" and st.lunge:
		_lunge_to = _find_lunge_target()
	_lunge_t = st.lunge_time if _lunge_to != null else 0.0
	if _lunge_to != null:
		lunged.emit()
	_step_left = st.slash_step if move == "" and _lunge_to == null else 0.0   # (no one to pull you to: a step forward instead)
	_trail_pts.clear()
	var cam: CameraRig = player.camera
	cam.add_trauma(0.06 if finisher else 0.03)
	if move != "":
		special.emit(move)
	swung.emit(step, _power)
	tell_used(_blade_def(), StringName(move) if move != "" else &"slash")   # (a movement attack: its own action)


const EDGE_DIVE := Vector3(0.0, -0.4, -1.0)   ## the edge faces ahead of you

## Dive blade-first: the slam, with the blade leading; the hit lands with it (_on_slammed).
func _start_plunge() -> void:
	move = "plunge"
	_steer = false
	_plunging = true
	_swing_t = -1.0
	_hit_list.clear()
	_hits_this = 0
	_fresh_freezes()
	_power = power()
	_trail_pts.clear()
	player.slam.start(st.plunge_keep)
	player.camera.add_trauma(0.08)
	# Raise it overhead, then drive it point-down for the dive.
	_act([[0.0, _cur_hand(), _cur_dir()], [0.08, POSES.plunge_raise_pos, POSES.plunge_raise_back if st.hand_grip == 1 else POSES.plunge_raise_dir], [0.17, POSES.plunge_pos, POSES.plunge_dir, EDGE_DIVE]],
		Vector3(1.6, 0.0, 0.0), true, false)
	special.emit("plunge")
	swung.emit(step, _power)
	tell_used(_blade_def(), &"plunge")


## The slam landed: if you were plunging, the blade hits everything round where you came down.
func _on_slammed(fall: float) -> void:
	if not _plunging:
		return
	_plunging = false
	since_swing = 0.0
	# The landing: the blade drives down into the ground, holds, then comes back up.
	var drive := POSES.plunge_pos + Vector3(0.0, -0.11, -0.12)
	_act([[0.0, POSES.plunge_pos, POSES.plunge_dir, EDGE_DIVE], [0.05, drive, POSES.plunge_dir], [0.26, drive + Vector3(0.0, 0.02, 0.01), POSES.plunge_dir]],
		Vector3(-5.0, 0.0, 0.0), false, true)
	var at := player.global_position
	# Count once: the dive's fall speed is its speed bonus. Off: the old x2.5 growing with the fall.
	_power = power_at(fall) if st.count_speed_once else clampf(fall / maxf(player.slam.slam_speed, 1.0), 0.5, 1.5)
	for t: Node in Combat.hittables(get_tree()):
		if not Combat.can_hurt(t) or Combat.surface_distance(t, at) > st.plunge_radius or not Combat.reaches(at + Vector3.UP * 0.5, t):
			continue
		var hit_at := Combat.closest_point(t, at + Vector3.UP * 0.8)
		var dmg := cut_damage(_power, move_bonus("plunge"))
		var blow := Strike.of(_blade_def())
		blow.cut = BladeCut.make(hit_at, player.camera.global_basis.x, Vector3.DOWN, glow_color(_power))   # (point first, straight down)
		blow.cut.together = _stands_till_thaw()
		Fx.own_freeze = st.clear_freezes
		var result := Combat.strike(t, &"punch", dmg, hit_at, 1, blow)   # (what its cuts are: tags + posture)
		Fx.own_freeze = false
		if result == null:
			continue
		_hits_this += 1
		if result.damage > 0.0:
			player.hit_confirmed.emit(result)
		slashed.emit(result)
		tell_landed(_blade_def(), StringName(move) if move != "" else &"slash", result)
		_log_hit(result)
		_freeze_on(t, result, true)
		_hit_fx(hit_at, true)
		_cut_mark(hit_at, player.camera.global_basis.x, true)   # across your view (you look down on it)
	Shot.ignite_where(get_tree(), at + Vector3.UP * 0.5, func(p: Vector3, size: float) -> bool: return p.distance_to(at) <= st.plunge_radius + size)
	Fx.shockwave(at + Vector3.UP * 0.05, st.plunge_radius, glow_color(_power), Fx.sword_plunge_ring)


func _tick_swing(delta: float) -> void:
	if _swing_t < 0.0:
		return
	if _hold_draw and _through:   # dash cut, the blade going through with you; then the flick
		_bite_t -= delta
		_dash_q = move_toward(_dash_q, clampf(since_swing / _dash_len, 0.0, 1.0), delta / _dash_len * (0.25 if _bite_t > 0.0 else 3.0))
		if player.is_dashing() and since_swing < 0.3 and not _slow_cut():
			_sweep(false)
			return
		_hold_draw = false
		if _hits_this > 0:
			player.camera.add_trauma(minf(0.15 + 0.08 * _hits_this, 0.5))
			_hit_kick += Vector3(0.0, -1.8, -3.0) * st.hit_kick
		_end_slow_cut()
		_dash_freeze()
	if _hold_draw:   # dash cut: blade drawn back while you dash through; released as it ends
		if player.is_dashing() and since_swing < 0.3:
			if st.dash_cuts_each:
				_sweep(false)   # cuts each body as your path passes it
			return
		_hold_draw = false
		_from_hand = _draw_pos()
		_from_dir = _draw_dir()
		if _hits_this > 0:   # the release: one big hit for everything you went through
			Fx.hitstop(minf(0.05 + 0.025 * _hits_this, 0.16))
			player.camera.add_trauma(minf(0.15 + 0.08 * _hits_this, 0.5))
			_hit_kick += Vector3(0.0, -1.8, -3.0) * st.hit_kick
	var was := _swing_t
	if _drag_t > 0.0:   # biting through a body: slowed, then it tears free
		_drag_t -= delta
		_swing_t += delta * st.drag_speed
	else:
		_swing_t += delta
	if _lunge_t > 0.0:
		_lunge_t -= delta
		_lunge_step(delta)
		if st.quick_cut and _lunge_t > 0.0:   # quick: the blade waits cocked until you arrive, then cuts at once
			_swing_t = minf(_swing_t, _hit_s())
	if _step_left > 0.0:
		_slash_step(delta)
	var s := _hit_s()
	var e := _hit_e()
	if _swing_t >= s and was <= (_swing_len if move == "dash" else e):   # a dash cuts all along its path
		var pending := _sweep(_swing_t >= e)
		_dash_freeze()
		if _through and was < e and _swing_t >= e:
			_throw_blood()
		# The blade reached the crosshair having cut nothing, with nothing left ahead: a wall?
		if not _clang_checked and move != "dash" and _cut_k() >= _arc_start(_cut()):
			_clang_checked = true
			if _hits_this == 0 and pending == 0 and _clang_check():
				return   # it bounced off: the swing is over
	if _swing_t >= _swing_len:
		_swing_t = -1.0
		_since_end = 0.0


## The slow motion of a dash cut through a group: on just before the first one if enough of them are in your way,
## over a moment after the last. True: it just ended (the flick comes now).
func _slow_cut() -> bool:
	if not st.dash_slow:
		return false
	var eye := player.camera.global_position
	var end := eye + player.dash.way_left()
	var ahead := 0
	var nearest := INF
	for t: Node in Combat.enemies(get_tree()):
		if _hit_list.has(t) or not Combat.can_hurt(t):
			continue
		var p := Geometry3D.get_closest_point_to_segment(Combat.center(t), eye, end)
		if Combat.surface_distance(t, p) <= st.dash_slash_width and Combat.reaches(eye, t):
			ahead += 1
			nearest = minf(nearest, Combat.surface_distance(t, eye))
	if not _slow_on:
		if ahead + _hits_this >= st.dash_slow_from and (_hits_this > 0 or nearest <= SLOW_AHEAD):
			_slow_on = true
			_last_cut = Fx.now()
			_together = BladeCut.Together.new() if st.dash_together else null
			Fx.hold_slow(st.dash_slow_speed, st.dash_slow_time)
		return false
	return not Fx.slow_held() or (ahead == 0 and Fx.now() - _last_cut >= SLOW_AFTER)


## Time back to full speed, and everything it killed comes apart (nothing slowed: nothing happens).
func _end_slow_cut() -> void:
	if not _slow_on:
		return
	_slow_on = false
	Fx.end_slow()
	if _together != null:
		_together.now()
	_together = null


## The one freeze of a dash cut that goes through with you, as it ends.
func _dash_freeze() -> void:
	if _through and not _froze and _hits_this > 0:
		_froze = true
		Fx.hitstop(st.dash_end_freeze)


## The flick at its end throws off what's on the blade.
func _throw_blood() -> void:
	if not st.dash_blood or _hits_this == 0:
		return
	var cam := player.camera.global_transform
	var tip := cam * (_shown_xf.origin + _shown_xf.basis.y * _blade_len * 0.8)
	var side := signf(_cut_frame(4)[1].x)
	Fx.hit_bits(tip, (cam.basis * Vector3(-side, -0.35, -0.5)).normalized(), 10 + 8 * mini(_hits_this, 5), 9.0, _blood())


func _blood() -> Array:
	return _blade_blood if not _blade_blood.is_empty() else [Color(0.5, 0.01, 0.03), Color(0.25, 0.0, 0.02)]


## The dash cut going through with you at q: [hand, blade direction, the way the edge goes]. 0..1: flat and low across
## your view; 1..2: the flick.
func _dash_pose(q: float) -> Array:
	var m := Vector3(signf(_cut_frame(4)[1].x), 1.0, 1.0)   # (it starts on the side the blade is held)
	var k := clampf(q, 0.0, 1.0)
	var a := deg_to_rad(lerpf(POSES.dash_turn.x, POSES.dash_turn.y, k))
	var hand: Vector3 = POSES.dash_hand_from.lerp(POSES.dash_hand_to, k) + Vector3(0.0, 0.0, -0.1 * sin(PI * k))
	var dir := Vector3(sin(a), POSES.dash_rise, -cos(a)).normalized()
	var edge := Vector3(-cos(a), 0.0, -sin(a))
	if q > 1.0:
		var f := 1.0 - pow(2.0 - minf(q, 2.0), 3.0)   # (hard out, then it stands)
		hand = hand.lerp(POSES.dash_flick_pos, f)
		dir = dir.slerp(POSES.dash_flick_dir.normalized(), f).normalized()
		edge = edge.lerp(Vector3(-0.5, -0.85, 0.0), f)
	return [hand * m, dir * m, edge * m]


## Where in that it is now, drawn.
func _dash_now() -> float:
	if _hold_draw:
		return _dash_q
	var e := _hit_e()
	if _swing_t < e:
		return lerpf(_dash_q, 1.0, _swing_t / maxf(e, 0.001))
	return 1.0 + clampf((_swing_t - e) / FLICK_TIME, 0.0, 1.0)


## The best thing to lunge at: alive, in front, within range, closest to your aim.
func _find_lunge_target() -> Node:
	if player == null:
		return null
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var best: Node = null
	var best_dot := st.lunge_cone
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var d := Combat.surface_distance(t, eye)
		if d > st.lunge_range:
			continue
		var dir := (Combat.center(t) - eye).normalized()
		var dot := dir.dot(fwd)
		if dot > best_dot and Combat.reaches(eye, t):   # (behind a wall: no lunge at it. The ray last: only for a better one)
			best_dot = dot
			best = t
	return best


## Carry the player toward the lunge target (a nudge through physics: walls stop it).
func _lunge_step(delta: float) -> void:
	if not player.can_process() or _lunge_to == null or not is_instance_valid(_lunge_to) or not Combat.is_alive(_lunge_to):   # (you died: your body is off, out of the physics)
		_lunge_t = 0.0
		return
	var eye: Vector3 = player.camera.global_position
	if Combat.surface_distance(_lunge_to, eye) <= st.reach * 0.55:
		_lunge_t = 0.0
		return
	var dir := Combat.closest_point(_lunge_to, eye) - eye
	if player.is_on_floor():
		dir.y = maxf(dir.y, 0.0) * 0.3
	player.move_and_collide(dir.normalized() * st.lunge_speed * delta)


## Slash Step: carry the player a little forward, flat along the look (a nudge through physics: walls
## stop it, and on the ground a ledge ahead does). Velocity is left as it is.
func _slash_step(delta: float) -> void:
	if not player.can_process():   # (you died: as in _lunge_step)
		_step_left = 0.0
		return
	var fwd := -player.camera.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		_step_left = 0.0
		return
	fwd = fwd.normalized()
	var d := minf(_step_left, st.slash_step / maxf(st.slash_step_time, 0.01) * delta)
	_step_left -= d
	if player.is_on_floor():
		var ahead := player.global_position + fwd * (d + 0.45) + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.4, player.collision_mask, [player.get_rid()])
		if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_step_left = 0.0   # (a ledge: no step off it)
			return
	player.move_and_collide(fwd * d)


## The cut: every enemy in the arc and in reach, once per slash; shots in the arc bounce off.
func _sweep(final := false) -> int:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var right := cam.global_basis.x
	var finisher := is_finisher()
	var r := st.reach + (st.sweep_reach_bonus if move == "sweep" else 0.0)
	var cone := st.arc
	var look := fwd
	if move == "sweep":   # round your feet, by where you're heading, not where you look
		cone = st.sweep_arc
		look = Vector3(fwd.x, 0.0, fwd.z).normalized() if absf(fwd.y) < 0.99 else -player.global_basis.z
	var hooked := _hooked_enemy() if move == "grapple" else null
	var axis := cam.global_basis * _cut_axis(_cut())
	# The blade's angle right now in its cut plane: a target is cut as the blade reaches it
	# (the last call of the hit window takes whatever's left in the arc).
	var fr := _cut_frame(_cut())
	var phi_now := _tip_angle(_cut(), _cut_k()) if _screen_cut(_cut()) else _cut_phi(_cut(), _cut_k())
	if _through:
		phi_now = 0.5 - _dash_now()
	var to_cam := cam.global_basis.inverse()
	var pending := 0   ## in the arc, but the blade hasn't reached them yet
	var passing := _hold_draw   # mid-dash, blade drawn: only what your path goes through
	if move == "dash" and not final and phi_now > 0.0 and not passing:
		return 1   # the draw cut: what's left is cut as the blade crosses the middle
	for t: Node in Combat.hittables(get_tree()):
		if _hit_list.has(t) or not Combat.can_hurt(t):
			continue
		var at := Combat.closest_point(t, eye)
		var dist := Combat.surface_distance(t, eye)
		var to := at - eye
		var in_arc := not passing and dist <= r and (dist <= 0.4 or to.normalized().dot(look) >= cone)
		if in_arc and finisher and st.finisher_width > 0.0 and absf(to.dot(right)) > st.finisher_width:
			in_arc = false   # the overhead chop only cuts a strip down the middle
		if in_arc and not Combat.reaches(eye, t):
			in_arc = false   # a wall between: the blade doesn't cut through it
		if in_arc and not final and move != "dash":
			var d: Vector3 = to_cam * (Combat.center(t) - eye)
			if phi_now > atan2(d.dot(fr[1]), d.dot(fr[0])):
				pending += 1
				continue   # the blade hasn't got there yet
		var on_path := false
		if move == "dash":   # everything along the dash's path, either side
			var p := Geometry3D.get_closest_point_to_segment(Combat.center(t), _dash_from, eye)
			on_path = Combat.surface_distance(t, p) <= st.dash_slash_width
			if on_path:
				at = Combat.closest_point(t, p)
		if not in_arc and not on_path:
			continue
		_hit_list.append(t)
		var is_strike := hooked != null and t == hooked
		var dmg := cut_damage(_power, move_bonus(move, finisher, is_strike), _riposte_this)
		# On the move, a slash goes straight through a regular enemy: one cut, one kill.
		if st.one_cut_kills and _power >= st.one_cut_power and not (t is Fighter and (t as Fighter).def != null and (t as Fighter).def.tier >= FighterDef.Tier.MINI_BOSS):
			var hv: Variant = t.get("health")
			if hv is HealthComponent and (hv as HealthComponent).max_health <= st.one_cut_health:
				dmg = maxf(dmg, (hv as HealthComponent).health)
		# A slash lands as a punch (things that answer punches tell it from a bullet).
		var blow := Strike.of(_blade_def())
		blow.cut = _blade_cut(cam, at)
		blow.cut.together = _together if move == "dash" else _stands_till_thaw()
		Fx.no_freeze = _through   # (no body stops you: its one freeze comes at the end)
		Fx.own_freeze = st.clear_freezes and move != "dash"
		var result := Combat.strike(t, &"hook" if is_strike else &"punch", dmg, at, 1, blow)
		Fx.no_freeze = false
		Fx.own_freeze = false
		if is_strike:
			player.grapple.consume_hook_punch()
		if result == null:
			continue
		if result.warded:   # (it caught your blade on its own)
			_hits_this += 1
			_caught(at)
			return 0
		if st.dash_kill_refund and move == "dash" and result.killed and not _dash_back:
			_dash_back = true
			player.dash.give_back()
		_hits_this += 1
		if result.damage > 0.0:
			player.hit_confirmed.emit(result)
			if _riposte_this and not _riposte_told:   # (the style meter's RIPOSTE: once, however many it cuts)
				_riposte_told = true
				player.did.emit(&"riposte")
		slashed.emit(result)
		tell_landed(_blade_def(), StringName(move) if move != "" else &"slash", result)
		_log_hit(result)
		if _through:
			_last_cut = Fx.now()
			_bite_t = st.blade_drag * 0.5
			if t is Fighter and (t as Fighter).feel != null and not (t as Fighter).feel.death_bits.is_empty():
				_blade_blood = (t as Fighter).feel.death_bits
			if st.dash_blood:
				# (in slow motion it spurts up hard, or you'd be past it before it left the body)
				Fx.hit_bits(at, (_dash_from - eye).normalized() * (0.5 if _slow_on else 1.0) + Vector3.UP * (0.9 if _slow_on else 0.35), 30, 45.0 if _slow_on else 16.0, _blood())
			player.camera.add_trauma(0.08)
			Fx.impact(at, glow_color(_power).lightened(0.3), 0.5)
		elif passing:   # a quick bite per body as you go through; the big hit lands on the release
			Fx.hitstop(0.025)
			player.camera.add_trauma(0.08)
			Fx.impact(at, glow_color(_power).lightened(0.3), 1.2)
		else:
			_freeze_on(t, result, finisher or move != "")
			_hit_fx(at, finisher or move != "")
			_drag_t = st.blade_drag
		_cut_mark(at, axis, finisher or move != "")
	Shot.ignite_where(get_tree(), eye, func(p: Vector3, size: float) -> bool:   # (your tossed bullet in the air)
		var to_it := p - eye
		if move == "dash" and Geometry3D.get_closest_point_to_segment(p, _dash_from, eye).distance_to(p) <= st.dash_slash_width + size:
			return true
		return not passing and to_it.length() <= r + size and (to_it.length() <= 0.4 + size or to_it.normalized().dot(look) >= cone))
	if st.cuts_shots:
		var n := 0
		for proj in Projectile.hostile(get_tree(), eye, st.reach + 0.5):
			if not proj.parryable():
				continue
			var to := proj.nearest(eye) - eye
			if (to.length() < 0.8 or to.normalized().dot(fwd) >= st.arc):
				proj.parry(_aim_dir(proj.global_position, fwd), st.deflect_speed_mult, maxf(st.deflect_damage_mult, 2.0), player)
				n += 1
		if n > 0:
			Fx.hitstop(st.cut_freeze if st.clear_freezes else st.hitstop)
			deflected.emit(n, false)
			tell_blocked(_blade_def(), &"slash", false)
	return pending


## The cut this slash makes in what it hits at `at`: along the bright line it draws there (_cut_mark), the
## flat its blade swings in, and which way it goes.
func _blade_cut(cam: Node3D, at: Vector3) -> BladeCut:
	var fr := _cut_frame(_cut())
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	return BladeCut.make(at, cam.global_basis * f.cross(u), cam.global_basis * -u, glow_color(_power))   # (it starts on the u side and leaves on the other)


## What the recording calls the slash in progress (or the last one).
func cut_name() -> String:
	if move != "":
		return move
	return "overhead" if is_finisher() else ("right" if step % 2 == 0 else "left")


## A sword hit in the recording (what cut, how hard, did it kill).
func _log_hit(r: HitResult) -> void:
	Telemetry.log_event("sword_hit", {"move": cut_name(), "step": step, "steer": _steer,
		"dmg": snappedf(r.damage, 0.01), "kill": r.killed, "power": snappedf(_power, 0.01), "n": _hits_this})


## A new slash: its cut and its kill each have their freeze to give.
func _fresh_freezes() -> void:
	if _standing != null:
		_standing.now()   # (a slash right on the last one's heels: what that killed falls now)
	_standing = null
	_cut_froze = false
	_kill_froze = false


## What this slash kills now waits on this, until the freeze it's about to get ends (it got it already: it falls at once).
func _stands_till_thaw() -> BladeCut.Together:
	if not st.clear_freezes:
		return null
	if _standing == null or (_standing.open and not _kill_froze):
		_standing = BladeCut.Together.new()
		Fx.thawed.connect(_standing.now)
	return _standing


## The freeze for cutting `t`. Clear Freezes: always the same for a cut, always the same longer one for a kill,
## each once a slash, with `t` shaking in it. Off: longer for a big cut and the faster you go.
func _freeze_on(t: Node, r: HitResult, big: bool) -> void:
	if not st.clear_freezes or move == "dash":
		Fx.hitstop((st.finisher_hitstop if big or (_riposte_this and st.riposte_mult > 1.0) else st.hitstop) * (1.0 + 0.6 * top_heat(_power)))   # top speed lands heavier
		return
	var f := t as Fighter
	var killed := r.killed and not (f != null and f.def != null and f.def.tier >= FighterDef.Tier.MINI_BOSS)   # (a boss's death is its own moment)
	if killed and not _kill_froze:
		Fx.hitstop(st.kill_freeze)
	elif not killed and not _cut_froze and not _kill_froze:
		Fx.hitstop(st.cut_freeze)
	_kill_froze = _kill_froze or killed
	_cut_froze = true
	if Fx.freeze_left() <= 0.0:
		if _standing != null:
			_standing.now()   # (nothing to wait for)
	elif f != null and f.feel != null and not (r.killed and not killed):
		f.feel.shake_frozen(st.kill_shake if killed else st.cut_shake)


func _hit_fx(at: Vector3, big: bool) -> void:
	var cam: CameraRig = player.camera
	if st.hit_kick > 0.0:   # the view jolts along the cut, a touch of shake on top
		var u: Vector3 = _cut_frame(_cut())[1] if move != "plunge" else Vector3.UP
		_hit_kick += Vector3(-u.y * 2.0, u.x * 1.6, u.x * 1.4) * st.hit_kick * (1.5 if big else 1.0)
		cam.add_trauma(0.1 if big else 0.05)
	else:
		cam.add_trauma(0.22 if big else 0.12)
	if big or _power >= 1.5:
		cam.punch_fov(2.0 if big else 1.2)
	var col := glow_color(_power)
	Fx.impact(at, col.lightened(0.3), (1.6 if big else 1.1) * (1.0 + 0.4 * top_heat(_power)))
	if st.sparks:
		var side := cam.global_basis.x * (1.0 if step % 2 == 0 else -1.0)
		for i in 7:
			var d := (-side * 0.8 + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.9), randf_range(-0.6, 0.6))).normalized()
			Fx.tracer(at, at + d * randf_range(0.35, 0.8) * (1.4 if big else 1.0), Color(1.0, 0.85, 0.45).lerp(col, randf() * 0.6), 0.45, randf_range(0.08, 0.16))


## Nothing was cut: if the blade met a wall, it rings off it.
## An enemy caught your blade on its own (HitResult.warded): the cut stops dead and is thrown back. No slash for a moment, but your guard can
## come up at once: it's about to swing back.
func _caught(at: Vector3) -> void:
	var p := _draw_pos()
	var d := _draw_dir()
	_end_slow_cut()
	_swing_t = -1.0
	_since_end = 0.0
	_hold_draw = false
	_lunge_t = 0.0
	_step_left = 0.0
	_buffer_t = 0.0
	_caught_t = CAUGHT
	_act([[0.0, _cur_hand(), _cur_dir()], [0.05, p + Vector3(0.10, 0.10, 0.16), (d + Vector3(0.5, 0.7, 0.5)).normalized()], [CAUGHT, p + Vector3(0.06, 0.04, 0.10), (d + Vector3(0.3, 0.5, 0.3)).normalized()]],
		Vector3(2.4, 1.6, 3.0), false, true)
	Fx.hitstop(0.06)
	player.camera.add_trauma(0.3)
	Fx.impact(at, Color(1.0, 0.95, 0.8), 1.4)


const CAUGHT := 0.3     ## seconds without a slash after an enemy caught your blade
var _caught_t := 0.0


func _clang_check() -> bool:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * st.reach * 0.85)
	q.collision_mask = Layers.SOLID
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	# The blade bounces back the way it came: the rest of the cut never happens.
	var cut := _cut()
	var k := _cut_k()
	var a := _arc_pose(cut, k)
	var b := _arc_pose(cut, maxf(k - 0.3, 0.0))
	_swing_t = -1.0
	_since_end = 0.0
	_act([[0.0, a[0], a[1]], [0.06, b[0], b[1]], [0.17, b[0], b[1]]], -_view_kick(cut) * 0.7, false, true)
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


## Toward the enemy nearest the crosshair (within the punch's aim assist), else straight ahead.
func _aim_dir(from: Vector3, fwd: Vector3) -> Vector3:
	var best_dot := 0.96
	var best := Vector3.ZERO
	var fist: Fist = player.fist
	if fist != null:
		best_dot = fist.parry_aim_assist
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var c := Combat.center(t)
		var d := (c - player.camera.global_position).normalized().dot(fwd)
		if d > best_dot:
			best_dot = d
			best = c
	return (best - from).normalized() if best != Vector3.ZERO else fwd


# ---------------------------------------------------------------- guard

func _raise_guard() -> void:
	guarding = true
	_guard_t = 0.0
	_pose_i = 0   # (a fresh guard comes up the usual way; each block then moves it)
	_perfect_ok = _lowered_t >= st.guard_rearm
	guard_raised.emit()


func _drop_guard() -> void:
	if guarding:
		guarding = false
		_lowered_t = 0.0


## True in the first moments of a fresh guard.
func guard_perfect() -> bool:
	return guarding and _perfect_ok and _guard_t <= st.guard_perfect_window


func _in_front(dir_to_it: Vector3) -> bool:
	var fwd := -player.camera.global_basis.z
	var a := Vector3(dir_to_it.x, 0.0, dir_to_it.z)
	var b := Vector3(fwd.x, 0.0, fwd.z)
	if a.length() < 0.01 or b.length() < 0.01:
		return true   # straight above / below: the blade covers it
	return a.normalized().dot(b.normalized()) >= st.guard_cone


func _guard_shots() -> void:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var n := 0
	var perfect := guard_perfect()
	var proj_from := Vector3.INF   # (where the last bounced shot came from: the blade turns to it)
	var sent := 0   # (sent back by a perfect guard: a shot that can't be parried is blocked instead)
	var broke := false
	for proj in Projectile.hostile(get_tree(), eye, st.guard_reach):
		if not proj.blockable():
			continue
		var to := proj.nearest(eye) - eye
		if not (to.length() < 0.8 or _in_front(to)):
			continue
		proj_from = proj.global_position
		if perfect and proj.parryable():
			proj.parry(_aim_dir(proj.global_position, fwd), st.deflect_speed_mult, st.perfect_damage_mult, player)
			proj.sent_well = true
			if st.perfect_shot_slash:
				proj.slash_damage = cut_damage(power(), 1.0)
			sent += 1
		else:   # (a shot that can't be parried is only ever blocked: it stops on the blade)
			var stop := proj.damage * clampf(st.guard_block, 0.0, 1.0)
			if stop >= meter:   # this one breaks the guard: it (and the rest) get through
				_break_guard()
				broke = true
				break
			meter -= stop
			_last_stop = maxf(_last_stop, stop)
			if proj.parryable():
				proj.parry(fwd, st.deflect_speed_mult * 0.7, st.deflect_damage_mult, player)
			else:
				proj.absorb()
		n += 1
	if n > 0:
		if perfect and sent > 0:
			_perfect_guard()
		elif not broke:   # (a break plays its own knock-away)
			player.camera.add_trauma(0.12)
			_guard_knock(_last_stop, (proj_from - eye) if proj_from != Vector3.INF else Vector3.ZERO)
			block_landed.emit("heavy" if _last_stop >= st.guard_heavy * st.guard_block else "shot", meter_left())
		deflected.emit(n, perfect and sent > 0)
		tell_blocked(_blade_def(), &"guard", perfect and sent > 0)
	_last_stop = 0.0


## A body hit is about to land (Player.receive_hit asks): returns the damage left after the
## guard. It reads the hit's flags: an unblockable one (a grab, the floor) goes straight through,
## an unparryable one is only ever blocked, never perfect-guarded.
func guard_hit(hit: HitInfo) -> float:
	var amount := hit.amount
	var from_dir := hit.from_dir
	if not guarding or not hit.can_block():
		return amount
	if from_dir.length() > 0.01 and not _in_front(-from_dir):
		return amount   # from behind / the side: the guard faces the other way
	if guard_perfect() and hit.can_parry():
		hit.parried = true
		if st.perfect_shot_slash:   # (a shot that got all the way to you: it goes back with this)
			hit.slash_damage = cut_damage(power(), 1.0)
		if st.perfect_blow_slash and hit.has("melee") and hit.by is Fighter:
			_hit_back.call_deferred(hit.by, cut_damage(power(), 1.0))   # (not from inside its own swing)
		_perfect_guard()
		blocked.emit(true)
		tell_blocked(_blade_def(), &"guard", true)
		return 0.0
	var stop := amount * clampf(st.guard_block, 0.0, 1.0)
	if stop >= meter:   # it breaks: the guard stops what it had left, the rest gets through
		var left := amount - meter
		blocked.emit(false)
		tell_blocked(_blade_def(), &"guard", false)
		_break_guard()
		return left
	meter -= stop
	player.camera.add_trauma(0.2 if amount < st.guard_heavy else 0.35)
	_guard_knock(stop, -from_dir)
	blocked.emit(false)
	tell_blocked(_blade_def(), &"guard", false)
	block_landed.emit(_block_kind(hit), meter_left())
	return amount - stop


## Your perfect guard met a blow of `f`: it takes one normal slash of yours.
## Once your parry has opened it: a hit in the middle of its leap would knock it down its own, shorter way.
func _hit_back(f: Fighter, dmg: float) -> void:
	for i in 3:
		if not is_inside_tree() or not is_instance_valid(f) or f.is_down():
			break
		await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(f) or not Combat.can_hurt(f) or dmg <= 0.0:
		return
	var at := Combat.closest_point(f, player.camera.global_position)
	var blow := Strike.of(_blade_def())
	blow.cut = _blade_cut(player.camera, at)
	blow.tag("guard hit")
	var r := Combat.strike(f, &"parry", dmg, at, 1, blow)
	if r != null and r.damage > 0.0:
		player.hit_confirmed.emit(r)
		Telemetry.log_event("guard_hit", {"dmg": snappedf(r.damage, 0.01), "kill": r.killed})


## What a block sounds and kicks like: a blade or fist ("cut"), something big ("heavy"), else a shot.
func _block_kind(hit: HitInfo) -> String:
	if hit.has("melee"):
		return "cut"
	return "heavy" if hit.amount >= st.guard_heavy else "shot"


## How full the guard meter is (0..1).
func meter_left() -> float:
	return clampf(meter / maxf(st.guard_meter, 0.01), 0.0, 1.0)


func on_respawn() -> void:
	break_off()   # (a lunge still on its way would pull you off the spawn point)
	_end_slow_cut()
	_act_t = -1.0
	_buffer_t = 0.0
	_riposte_t = 0.0
	riposte_ready = false
	reset_guard()   # (a guard broken before you died is whole again)


func hide_in_hands() -> void:
	if _pivot != null:
		_pivot.visible = false


## Back to a full, unbroken guard (you came back: respawn).
func reset_guard() -> void:
	meter = st.guard_meter
	_broken_t = 0.0
	_pose_i = 0


## A broken guard: knocked aside (true for a moment: guard_break_time).
func guard_broken_now() -> bool:
	return _broken_t > 0.0


## The meter comes back while the guard is down; a broken guard counts down.
func _tick_meter(delta: float) -> void:
	_strain_t += delta
	if _broken_t > 0.0:
		_broken_t -= delta
		return
	meter = minf(meter, st.guard_meter)
	if not guarding and _lowered_t >= st.guard_refill_delay:
		meter = minf(meter + st.guard_refill * delta, st.guard_meter)


## The meter ran out: the blade is knocked out wide and low, no guard or slash for a moment.
func _break_guard() -> void:
	meter = 0.0
	guarding = false
	_lowered_t = 0.0
	_broken_t = st.guard_break_time
	_buffer_t = 0.0
	Fx.hitstop(0.06)
	Fx.shake(0.45)
	player.camera.add_trauma(0.5)
	var p := _guard_pose()
	var out := Vector3(0.62, -0.5, -0.3)
	var rest := rest_pose(0.0)   # (he brings it back up the way he holds it)
	_act([[0.0, p[0], p[1], EDGE_AHEAD], [0.07, out, Vector3(0.45, -0.85, 0.25)], [st.guard_break_time * 0.75, out + Vector3(0.0, -0.06, 0.04), Vector3(0.5, -0.8, 0.3)], [st.guard_break_time, rest[0], rest[1], rest[2]]],
		Vector3(3.0, -1.6, -2.4), false, false)
	_pose_i = 0
	guard_broken.emit()


func _perfect_guard() -> void:
	_perfect_ok = false   # one perfect per raise
	riposte_ready = true
	_riposte_t = st.riposte_window
	_flash = 1.0
	player.healing.give(st.perfect_heal, "parry")
	meter = minf(meter + st.perfect_refill, st.guard_meter)
	var ahead := -player.camera.global_basis.z
	player.fight_feel.parried(player.camera.global_position + ahead * 1.5, ahead)
	# The flick: the fist drives into the hit, the tip kicks up (sending it back), then it settles into the guard. The edge faces the hit all along.
	var p := _guard_pose()
	var keys: Array = [[0.0, p[0], p[1], EDGE_AHEAD], [0.05, POSES.flick_pos, POSES.flick_dir], [0.13, POSES.flick_pos, POSES.flick_dir], [0.27, p[0], p[1], EDGE_AHEAD]]
	if st.guard_look == 1 and _pose_xf != Transform3D():   # (still on its way round: it goes on from where it is, clockwise)
		keys[0] = [0.0, _cur_hand(), _cur_dir()]
		var left := GuardSpin.way_round(_cur_dir(), POSES.flick_dir)
		if left > 1.6 and left < TAU - 0.6:
			keys.insert(1, [0.025, _cur_hand().lerp(POSES.flick_pos, 0.5), _cur_dir().rotated(Vector3.BACK, -left * 0.5)])
	_act(keys,
		Vector3(0.6, -1.3, -3.2), true, false)


## A plain block: the hit knocks the blade back toward you (harder for a bigger hit, away from
## where it came from), and it comes back up in a new guard pose, turned to meet that side.
## `stopped`: the damage the guard took; `toward`: from you toward the hit (zero: straight ahead).
func _guard_knock(stopped := 10.0, toward := Vector3.ZERO) -> void:
	var was := _guard_pose()
	_pose_i = _next_pose(toward)
	var now := _guard_pose()
	var force := clampf(stopped / 20.0, 0.35, 1.6)
	var side := 0.0
	if toward.length() > 0.01:
		side = clampf((player.camera.global_basis.inverse() * toward.normalized()).x, -1.0, 1.0)
	var knocked: Vector3 = (was[0] as Vector3) + Vector3(-side * 0.04, 0.04, 0.07) * force
	var tilt: Vector3 = ((was[1] as Vector3) + Vector3(0.0, 0.3, 0.2) * force).normalized()
	_act([[0.0, was[0], was[1], EDGE_AHEAD], [0.04, knocked, tilt], [0.1 + 0.06 * force, now[0], now[1], EDGE_AHEAD]],
		Vector3(1.4, side * 0.6, 0.9) * force, false, false)




## A new pose for the next block: one that faces the hit, never the one the blade is in.
func _next_pose(toward: Vector3) -> int:
	var pick: Array = range(POSES.guard_dir.size())
	if toward.length() > 0.01:
		var v := player.camera.global_basis.inverse() * toward.normalized()
		if v.y > 0.35:
			pick = POSES.poses_above
		elif v.y < -0.3:
			pick = POSES.poses_below
		elif v.x > 0.3:
			pick = POSES.poses_right
		elif v.x < -0.3:
			pick = POSES.poses_left
	pick = pick.filter(func(i: int) -> bool: return i != _pose_i)
	if pick.is_empty():
		pick = range(POSES.guard_dir.size()).filter(func(i: int) -> bool: return i != _pose_i)
	return pick.pick_random()


## Where the blade is held in its current guard pose: [hand, blade direction]. Low on the
## meter it trembles (more the emptier it is).
const EDGE_AHEAD := Vector3(0.0, 0.25, -1.0)   ## the edge faces what you block

func _guard_pose() -> Array:
	var pose: Array = [POSES.guard_hand[_pose_i], POSES.guard_dir[_pose_i]]
	var hand: Vector3 = _guard_pos() + (pose[0] as Vector3)
	var strain := clampf(1.0 - meter_left() / 0.35, 0.0, 1.0)
	if strain > 0.0:
		hand += Vector3(sin(_strain_t * 53.0), cos(_strain_t * 47.0), 0.0) * 0.005 * strain
	return [hand, (pose[1] as Vector3).normalized()]


# ---------------------------------------------------------------- blade actions

## Play a one-off blade action: keys [[seconds, hand, blade direction, (edge)], ...] (first at 0). The blade doesn't roll in
## the fist on the way (only a cut turns its edge to where it goes): a key that has to end edge-on somewhere says so.
func _act(keys: Array, kick: Vector3, trail_on: bool, recover: bool) -> void:
	_act_keys = keys
	_act_turns.clear()
	var b := _pose_xf.basis if _pose_xf != Transform3D() else _blade_basis(keys[0][2], EDGE_AHEAD)
	for k: Array in keys:
		b = _blade_basis(k[2], k[3]) if k.size() > 3 else _turned(b, k[2])
		_act_turns.append(b)
	_act_t = 0.0
	_act_kick = kick
	_act_trail = trail_on
	_act_recover = recover
	_trail_pts.clear()


## A blade held as `b`, pointed along `dir` the short way, not rolled on its own length.
func _turned(b: Basis, dir: Vector3) -> Basis:
	var y := b.y.normalized()
	var d := dir.normalized()
	if y.dot(d) < -0.999:
		return Basis(b.x.normalized(), PI) * b
	return (Basis(Quaternion(y, d)) * b).orthonormalized()


## Hand and how the blade is turned, t seconds into the action (eased between keys).
func _act_pose(t: float) -> Array:
	for i in range(1, _act_keys.size()):
		var b: Array = _act_keys[i]
		if t <= float(b[0]) or i == _act_keys.size() - 1:
			var a: Array = _act_keys[i - 1]
			var u := smoothstep(0.0, 1.0, clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0))
			return [(a[1] as Vector3).lerp(b[1], u), _act_turns[i - 1].slerp(_act_turns[i], u)]
	return [_act_keys[0][1], _act_turns[0]]


func _cur_hand() -> Vector3:
	return _pose_xf.origin if _pose_xf != Transform3D() else POSES.rest_pos


func _cur_dir() -> Vector3:
	return _pose_xf.basis.y if _pose_xf != Transform3D() else POSES.rest_dir


# ---------------------------------------------------------------- model + animation

## A katana-ish blade from boxes: wrapped grip, gold guard, slightly curved steel with a
## glowing edge that heats from cyan to orange with your speed.
func _build_model() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_pivot.visible = false
	add_child(_pivot)
	var parts := SwordModel.build(_pivot, st.blade_color, st.edge_color, false, false, st.model)   # (its look: the same one friends see)
	WeaponModel.mark_view(_pivot)
	_blade_mat = parts["blade"]
	_edge_mat = parts["edge"]
	_blade_len = parts["length"]
	_fires = parts["fires"]
	_iron = parts["iron"]
	_cells = parts["cells"]
	var hold := _pivot.get_node_or_null("Hand") as Node3D
	_hand_home = hold.transform if hold != null else Transform3D()
	# The slash trail: a ribbon in camera space, rebuilt every frame while it fades.
	_trail_mesh = ImmediateMesh.new()
	_trail_node = MeshInstance3D.new()
	_trail_node.name = "Trail"
	_trail_node.mesh = _trail_mesh
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_node.material_override = SwordModel.trail_material()
	WeaponModel.draw_in_front(_trail_node)   # (with the blade)
	add_child(_trail_node)


## Each cut is the blade swinging flat through one plane around a point in front of your
## right shoulder (camera space: -Z forward, +X right, +Y up). The plane passes through
## the crosshair, so every cut crosses what you aim at; its tilt is the cut's angle. Where the pivot is,
## every hold, the moves' poses and the guard poses: POSES (resources/weapons/sword_poses.tres).


## Where the dash cut holds the blade while you dash (left hip raised, right side trailing).
func _draw_pos() -> Vector3:
	if st.grip == 1:
		return POSES.near_draw_pos
	return POSES.trail_draw_pos if st.hold == 1 else POSES.draw_pos


## Where the guard holds the blade up across your view.
func _guard_pos() -> Vector3:
	return POSES.near_guard_pos if st.grip == 1 else POSES.guard_pos


func _draw_dir() -> Vector3:
	return POSES.trail_draw_dir if st.hold == 1 else POSES.draw_dir


func _bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u + b * 2.0 * u * t + c * t * t


## Blade along `dir`, edge leading along `motion`.
func _blade_basis(dir: Vector3, motion: Vector3) -> Basis:
	var yv := dir.normalized()
	var xv := motion - yv * motion.dot(yv)
	if xv.length() < 0.001:
		xv = Vector3.RIGHT - yv * yv.x
	xv = xv.normalized()
	return Basis(xv, yv, xv.cross(yv))



## The cut's plane, set by the cut's forward line f (pivot -> the crosshair, or lower for the
## sweep) and the sideways axis u (the way the blade starts), both in camera space.
func _cut_frame(i: int) -> Array:
	if _screen_cut(i):   # the plane through your eye along the screen line: what the tip sweeps through
		return [Vector3.FORWARD, _line_dir(i)]
	if i == 6:   # steered by a flick: starts opposite the flick, runs along it
		var fs := (Vector3(0.0, st.cut_height, -(st.cut_distance if lines() else 1.4)) - POSES.arc_pivot).normalized()
		var us := _steer_u - fs * _steer_u.dot(fs)
		return [fs, us.normalized() if us.length() > 0.001 else Vector3.RIGHT]
	i = clampi(i, 0, 5)
	var ang := deg_to_rad([st.cut1_angle, st.cut2_angle, st.finisher_angle, POSES.sweep_angle, 0.0, POSES.grapple_angle][i])
	var side: float = POSES.cut_side[i]
	if i == 4 and st.hold == 1:   # trailing: the dash cut is drawn from your right side
		side = 1.0
	var height := st.cut_height + (POSES.sweep_drop if i == 3 else 0.0)
	var f := (Vector3(0.0, height, -(st.cut_distance if lines() else 1.4)) - POSES.arc_pivot).normalized()
	var u := Vector3(cos(ang) * side, sin(ang), 0.0)
	u = (u - f * u.dot(f)).normalized()
	return [f, u]


## The line a cut draws across the screen (camera space): the cut mark lies along it.
func _cut_axis(i: int) -> Vector3:
	return _cut_frame(i)[1]


func _arc_start(i: int) -> float:
	return POSES.cut_start[clampi(i, 0, 6)]


## The blade's angle in cut `i`'s plane at progress k (0 = pointing at the crosshair line;
## it starts positive, on the u side, and falls). Faster = a wider cut.
func _cut_phi(i: int, k: float) -> float:
	i = clampi(i, 0, 6)
	var sweep := deg_to_rad([st.cut_arc, st.cut_arc, st.finisher_arc, 220.0, 170.0, 170.0, st.cut_arc][i])
	if st.swing_style >= 1:   # (snap, lines)
		sweep *= 1.0 + 0.25 * st.speed_swing * _swing_heat
	var start := _arc_start(i)
	return lerpf(sweep * start, -sweep * (1.0 - start), k)


## When the blade starts and stops cutting in this slash (seconds in; quick: at once).
func _hit_s() -> float:
	return st.first_hit() * (_swing_len / st.swing_time) + (_windup if st.quick_cut else 0.0)


func _hit_e() -> float:
	if lines():   # the blade cuts for as long as it sweeps (Cut Time), never past the slash
		return _hit_s() + minf(st.cut_time, st.swing_time * 0.9) * (_swing_len / st.swing_time)
	return (minf(st.hit_end, 0.11) if st.quick_cut else st.hit_end) * (_swing_len / st.swing_time) + (_windup if st.quick_cut else 0.0)


## How far through its cut the blade is. classic: 0..1, fastest at the start, easing out.
## snap: from -coil (pulled back past the start) to 1, fastest in the middle, as it crosses the crosshair.
func _cut_k() -> float:
	var s := _hit_s()
	var e := _hit_e()
	var k := clampf((_swing_t - s) / maxf(e - s, 0.001), 0.0, 1.0)
	if lines():   # even, or slow-fast-slow (Speed Curve): fastest as it crosses the crosshair
		return lerpf(k, k * k * (3.0 - 2.0 * k), st.speed_curve)
	if st.swing_style == 1 and not st.quick_cut:   # quick: leaves at full speed, easing out (crosses the crosshair at once)
		return lerpf(-st.coil, 1.0, k * k * k * (k * (k * 6.0 - 15.0) + 10.0))
	return 1.0 - pow(1.0 - k, 2.2)


## Where the sway wants the blade this frame (camera space): [offset, turn] (HeldMotion's,
## with the sword's knobs). look_rate: rad/s (x = yaw, + turning left; y = pitch, + looking up).
## vel: your velocity in camera space.
func sway_target(look_rate: Vector2, vel: Vector3) -> Array:
	return HeldMotion.sway_target(look_rate, vel, st.look_lag, st.move_lean)


## The shared motion with the sword's knobs (the blade's own weight: medium).
func _tick_sway(delta: float) -> void:
	_motion.enabled = st.sway
	_motion.look_lag = st.look_lag
	_motion.move_lean = st.move_lean
	_motion.spring = st.sway_spring
	_motion.bounce = st.sway_bounce
	_motion.steps = st.step_bob
	_motion.breathing = st.breathing
	_motion.jolts = st.jolts
	_motion.tick(delta)
	_sway_p = _motion.offset
	_sway_r = _motion.turn


## Where the wind-up ends (the cut starts there): snap pulls back past the start.
func _coil_k() -> float:
	return -st.coil if st.swing_style == 1 and not st.quick_cut else 0.0


## How the view follows a cut: [pitch, yaw, roll] degrees (a steered cut: from its direction).
func _view_kick(cut: int) -> Vector3:
	if cut == 6:
		var u := _steer_u
		return Vector3(-u.y * 2.2, u.x * 1.2, u.x * 2.6)
	var kick: Vector3 = POSES.view_kick[clampi(cut, 0, 5)]
	if cut == 4 and st.hold == 1:   # the dash cut runs the other way
		kick = Vector3(kick.x, -kick.y, -kick.z)
	return kick


## Hand, blade direction and the way the edge moves, k (0..1, a little past 1 = follow-through)
## along cut `i` (0 / 1 combo, 2 overhead, 3 slide sweep, 4 dash cut).
func _arc_pose(i: int, k: float) -> Array:
	if lines():
		return _screen_pose(i, k) if _screen_cut(i) else _line_pose(i, k)
	if st.cut_path == 1 and i in POSES.through_cuts:
		return _through_pose(i, k)
	var fr := _cut_frame(i)
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	var phi := _cut_phi(i, k)
	if st.swing_style == 1:   # lie across the view as it crosses the crosshair, not end-on into the screen
		phi -= deg_to_rad(st.cross_lead)
	var dir := f * cos(phi) + u * sin(phi)
	var motion := f * sin(phi) - u * cos(phi)   # phi falls over the cut
	var pivot := POSES.arc_pivot
	if st.swing_style == 1:   # the hand is carried across the body and pushed out as it cuts
		var travel := st.hand_travel * (1.0 + 0.6 * st.speed_swing * _swing_heat)
		pivot += u * travel * (0.5 - clampf(k, -0.2, 1.2)) + f * 0.07 * sin(PI * clampf(k, 0.0, 1.0))
	var hand := pivot + dir * POSES.arc_hand   # the fist follows the arc...
	if st.hold == 1 and st.whip > 0.0 and i in POSES.trail_cuts:
		# ...but the blade trails behind it (back, and behind the way it's going), then whips
		# round to point along the arc just as it reaches the crosshair.
		var trail := (u * 0.85 + Vector3(0.0, -0.35, 0.45)).normalized()   # out low and back, on the side it starts from
		var w := smoothstep(_coil_k(), _arc_start(i) * 0.85, k)
		dir = trail.slerp(dir, 1.0 - st.whip * (1.0 - w))
	return [hand, dir, motion]




## Swing Style lines, a slash: the tip runs along its line on the screen, through the crosshair, edge
## first. It turns round the fist on the circle where the blade's reach meets the plane through your
## eye and that line, so on screen it never leaves the line, however the sword is held: In your hands
## moves the handle (worked in here: shown() adds it back), not the path. The fist slides along the
## line (Hand Move). Returns [hand, blade direction, the way the edge goes], as _arc_pose.
func _screen_pose(i: int, k: float) -> Array:
	var e := _line_dir(i)
	var f := Vector3.FORWARD
	var n := e.cross(f)
	var off := Vector3(st.view_right, -st.view_down, -st.view_forward)
	var hand := POSES.arc_pivot + e * st.hand_move * (_arc_start(i) - clampf(k, -0.2, 1.5))
	var at := Basis(Vector3.BACK, -deg_to_rad(st.view_roll)) * (hand + off)   # (where the handle is drawn)
	var reach := _blade_len * st.view_size
	var side := clampf(at.dot(n), -reach * 0.95, reach * 0.95)
	var c := at - n * at.dot(n)
	var r := sqrt(reach * reach - side * side)
	var th := asin(clampf(-c.dot(e) / r, -1.0, 1.0)) + _cut_phi(i, k)   # (0 past the asin: over the crosshair)
	var tip := c + (f * cos(th) + e * sin(th)) * r
	return [at - off, (tip - at).normalized(), f * sin(th) - e * cos(th)]


## The tip's angle from your eye in the slash's plane at progress k (what reaching a target means).
func _tip_angle(i: int, k: float) -> float:
	var p := _screen_pose(i, k)
	var tip: Vector3 = (p[0] as Vector3) + Vector3(st.view_right, -st.view_down, -st.view_forward) + (p[1] as Vector3) * _blade_len * st.view_size
	return atan2(tip.dot(_line_dir(i)), tip.dot(Vector3.FORWARD))


## Swing Style lines, the moves: the blade turns round your fist in one plane, through the cut's line on the
## screen (its angle), edge first all the way; the fist moves along the line (Hand Move).
func _line_pose(i: int, k: float) -> Array:
	var fr := _cut_frame(i)
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	var phi := _cut_phi(i, k)
	var dir := f * cos(phi) + u * sin(phi)
	var motion := f * sin(phi) - u * cos(phi)   # (phi falls over the cut: this is the way the edge goes)
	var pivot := POSES.arc_pivot + u * st.hand_move * (_arc_start(i) - clampf(k, -0.2, 1.5))
	return [pivot + dir * POSES.arc_hand, dir, motion]


## A cut carried by the hands: the handle travels along the cut from the side it starts on,
## through the middle (as the blade crosses the crosshair), out the far side; the hands bow
## out in the middle. The blade aims from the hands at a point running along the cut line
## further out (and a little ahead), so it fans through wider than the hands go.
func _through_pose(i: int, k: float) -> Array:
	var fr := _cut_frame(i)
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	var start := _arc_start(i)
	var span := st.hand_sweep * (1.0 + 0.3 * st.speed_swing * _swing_heat)
	var s := (start - k) * 2.0   # +0.9 at the start, 0 at the crosshair, about -1.1 at the end
	var bow := sin(PI * clampf(k, 0.0, 1.0))
	# An up-down cut comes down a little right of the crosshair, so the blade reads as a diagonal
	# instead of pointing straight into the screen.
	var side := Vector3(0.13, 0.0, 0.0) * absf(u.y)
	var low := st.cut_height + (POSES.sweep_drop if i == 3 else 0.0)   # the slide sweep runs low, round your feet
	# (the hands stay higher than the blade on the sweep, or they'd be off the bottom of the screen)
	var hand := (POSES.near_mid if st.grip == 1 else POSES.through_mid) + side + Vector3(0.0, low - (POSES.sweep_drop * (0.8 if st.grip == 1 else 0.5) if i == 3 else 0.0), 0.0) + u * span * s + f * (0.12 * bow - 0.05)
	# Up-down cuts lead less: with the hands right of the crosshair, a tip far ahead below it
	# would turn the blade flat; leading less keeps it a diagonal crossing the crosshair.
	var lead := st.tip_lead * (1.0 - 0.8 * absf(u.y))
	var dir := (_through_tip(u, s, span, lead, low, hand) - hand).normalized()
	if st.hold == 1 and st.whip > 0.0:   # the blade trails the hands, then whips round to the cut
		var trail := (u * 0.85 + Vector3(0.0, -0.35, 0.45)).normalized()
		var w := smoothstep(_coil_k(), start * 0.85, k)
		dir = trail.slerp(dir, 1.0 - st.whip * (1.0 - w))
	return [hand, dir, -u]


## Where a through cut's blade points at cut position s (+ the start side, 0 the crosshair, - past it).
func _through_tip(u: Vector3, s: float, span: float, lead: float, low: float, hand: Vector3) -> Vector3:
	# The tip runs along the cut line further out. Away from the crosshair it drops to where it
	# sits level with the hands on screen: a tip twice as far out at the same height looks
	# higher (it points up at the horizon), so the blade would stand up instead of lying across.
	var tip := Vector3(0.0, low, POSES.through_tip_depth) + u * (span * 2.2 * s - lead)
	# ...and comes in toward the hands' depth: the blade swings out to the side (a tip still
	# far out lines up with your line of sight and the blade vanishes end-on).
	tip.z = lerpf(tip.z, hand.z - 0.1, minf(absf(s), 1.0) * 0.75)
	var level_y := hand.y * tip.z / minf(hand.z, -0.05)
	tip.y = lerpf(tip.y, minf(tip.y, level_y), minf(absf(s), 1.0) * (1.0 - absf(u.y)))
	return tip


## A bright slash line across what the blade cut, along the cut (world-space axis).
func _cut_mark(at: Vector3, axis: Vector3, big: bool) -> void:
	if not st.cut_marks or axis.length() < 0.01:
		return
	marks_made += 1
	var eye := player.camera.global_position
	var dist := at.distance_to(eye)
	# Just in front of the body; smaller when it's in your face, so it never fills the screen.
	var c := at + (eye - at).normalized() * minf(0.3, maxf(dist - 0.9, 0.0))
	var near := clampf((dist - 0.4) / 1.6, 0.25, 1.0)
	var half := axis.normalized() * (0.95 if big else 0.75) * near
	var col := Color(glow_color(), Fx.slash_opacity)
	if st.clear_freezes and move != "dash":   # a thin burning line across the body (frozen, you have to see what you cut)
		Fx.tracer(c - half, c + half, Color(st.hot_color, Fx.slash_opacity), 1.3 * near, 0.12)
		return
	if _through:   # a thin burning line in the body (you fly right past it)
		c = at + (eye - at).normalized() * 0.06
		Fx.tracer(c - half * 0.8, c + half * 0.8, Color(st.hot_color, Fx.slash_opacity), 0.5 * near, 0.3)
		Fx.tracer(c - half * 0.78, c + half * 0.78, Color(1.0, 0.95, 0.85, Fx.slash_opacity), 0.55 * near, 0.06)
		return
	Fx.tracer(c - half, c + half, col, (5.0 if big else 4.0) * near, 0.32)
	Fx.tracer(c - half * 0.85, c + half * 0.85, Color(1.0, 1.0, 1.0, Fx.slash_opacity), 1.5 * near, 0.24)


## The blade's resting pose (camera space), carry = 0 standing .. 1 at speed: [hand, dir, edge way].
## near: from the corner (trailing: streaming back; raised: rising up the right side). far: out in front.
func rest_pose(carry: float) -> Array:
	if st.grip == 1 and st.hold == 1:   # near + trailing: the fist low in the corner, the blade streaming back from it
		return [POSES.near_trail_pos.lerp(POSES.near_carry_pos, carry), POSES.near_trail_dir.normalized().lerp(POSES.near_carry_dir.normalized(), carry).normalized(),
			Vector3(0.0, 0.1, -1.0)]
	if st.grip == 1:
		return [POSES.near_rest_pos.lerp(POSES.near_carry_pos, carry), POSES.near_rest_dir.normalized().lerp(POSES.near_carry_dir.normalized(), carry).normalized(),
			Vector3(-1.0, 0.2, 0.0).lerp(Vector3(0.0, 0.1, -1.0), carry)]
	if st.hold == 1:
		return [POSES.trail_rest_pos.lerp(POSES.trail_carry_pos, carry), POSES.trail_rest_dir.normalized().lerp(POSES.trail_carry_dir.normalized(), carry).normalized(),
			Vector3(0.0, 0.1, -1.0)]
	return [POSES.rest_pos.lerp(POSES.carry_pos, carry), POSES.rest_dir.normalized().lerp(POSES.carry_dir.normalized(), carry).normalized(),
		Vector3(-1.0, 0.2, 0.0).lerp(Vector3(0.0, 0.1, -1.0), carry)]


func _process(delta: float) -> void:
	var frozen := get_tree().paused   # (the Lab open: the pose is drawn as it is now, no time passes)
	if frozen:
		delta = 0.0
	var show := in_hand()
	_pivot.visible = show
	_flash = maxf(_flash - delta * 3.0, 0.0)
	if not show:
		_trail_pts.clear()
		_trail_mesh.clear_surfaces()
		_view = Vector3.ZERO
		_hit_kick = Vector3.ZERO
		_glint = 0.0
		_act_t = -1.0
		_spin.stop(false)
		_motion.reset()
		_sway_p = Vector3.ZERO
		_sway_r = Vector3.ZERO
		if player != null and player.camera != null:
			player.camera.melee_view = Vector3.ZERO
			player.camera.melee_dip = 0.0
		_dip = 0.0
		return
	var hs := player.get_horizontal_speed()
	# Base pose: rest, blending into the low carry as you pick up speed.
	var carry := smoothstep(player.run_speed * 0.95, player.run_speed * 1.7, hs) if st.carry_pose else 0.0
	var trailing := st.hold == 1
	var base := rest_pose(carry)
	var base_hand: Vector3 = base[0]
	var base_dir: Vector3 = base[1]
	var edge_way: Vector3 = base[2]
	var xf := Transform3D(_blade_basis(base_dir, edge_way), base_hand)
	var cutting := false
	var view_want := Vector3.ZERO
	var recovering := false
	var snappy := false   ## follow the pose tightly (a cut, a blade action, the guard going up)
	if swinging():
		snappy = true
		var cut := _cut()
		var kick := _view_kick(cut)
		var s := _hit_s()
		var e := _hit_e()
		if _through:   # dash cut: the blade goes through with you, then flicks
			var q := _dash_now()
			var b := _dash_pose(q)
			xf = Transform3D(_blade_basis(b[1], b[2]), b[0])
			_end_hand = b[0]
			_end_dir = b[1]
			cutting = q < 1.95 and (q > 0.0 or not _hold_draw)
			view_want = kick * (lerpf(-0.35, 0.6, q) if q <= 1.0 else 1.0)
		elif _hold_draw:   # dash cut: drawn back at the hip while you dash through
			xf = Transform3D(_blade_basis(_draw_dir(), Vector3(0.0, 0.2, -1.0)), _draw_pos())
			view_want = -kick * 0.35
		elif _swing_t < s:   # wind up from wherever the blade is (rest, or the end of the last cut)
			var k := smoothstep(0.0, 1.0, clampf(_swing_t / maxf(s, 0.001), 0.0, 1.0))
			var go := _arc_pose(cut, _coil_k())
			var tip_now := _from_hand + _from_dir.normalized() * _blade_len
			var tip_go: Vector3 = go[0] + go[1] * _blade_len
			xf = Transform3D(_blade_basis(_from_dir.normalized().lerp(go[1], k), tip_go - tip_now), _from_hand.lerp(go[0], k))
			view_want = -kick * 0.25   # a hint of the wind-up the other way
			cutting = _windup > 0.015 and not lines()   # travelling far and fast to the start: smeared (lines: no streak the wrong way before the cut)
		else:   # the cut (fast, easing out), then a little follow-through
			var k := _cut_k()
			if _swing_t > e:
				k = 1.0 + (st.follow_through if lines() else 0.12 if st.swing_style == 1 else 0.07) * sin(clampf((_swing_t - e) / maxf(_swing_len - e, 0.001), 0.0, 1.0) * PI * 0.5)   # follow-through drift
			var b := _arc_pose(cut, k)
			xf = Transform3D(_blade_basis(b[1], b[2]), b[0])
			_end_hand = b[0]
			_end_dir = b[1]
			cutting = _swing_t <= e + 0.03
			if _swing_t <= e + 0.04:
				view_want = kick
	elif _act_t >= 0.0:   # a one-off blade action (flick, knock, plunge, bounce)
		snappy = true
		_act_t += delta
		var a := _act_pose(_act_t)
		var a2 := _act_pose(_act_t + 0.02)
		var held: Basis = a[1]
		var motion: Vector3 = (a2[0] + (a2[1] as Basis).y * _blade_len) - (a[0] + held.y * _blade_len)
		xf = Transform3D(held, a[0])
		var act_len: float = float(_act_keys.back()[0])
		view_want = _act_kick * clampf(1.0 - _act_t / maxf(act_len, 0.01), 0.0, 1.0)
		cutting = _act_trail and motion.length() > 0.02
		if _act_t >= act_len:
			_act_t = -1.0
			if _act_recover:
				_end_hand = a[0]
				_end_dir = held.y
				_since_end = 0.0
				_recover_ok = true
	elif _plunging:   # diving blade-first
		xf = Transform3D(_blade_basis(POSES.plunge_dir, EDGE_DIVE), POSES.plunge_pos)
		view_want = Vector3(-1.5, 0.0, 0.0)
	elif _strike_wait > 0.0:   # riding the rope in, blade cocked over your shoulder for the strike
		xf = Transform3D(_blade_basis(POSES.grapple_dir, Vector3(-0.3, 0.6, -0.7)), POSES.grapple_pos)
		view_want = Vector3(0.8, 0.4, -1.2)
	elif guarding:
		var gp := _guard_pose()
		xf = Transform3D(_blade_basis(gp[1], EDGE_AHEAD), gp[0])
		snappy = _guard_t < 0.12   # snaps up to meet it
	elif _since_end < st.recover_time and _recover_ok:
		# Back to rest along a bowed arc, the blade turning up through vertical: not a straight slide.
		recovering = true
		var t := smoothstep(0.0, 1.0, _since_end / maxf(st.recover_time, 0.001))
		var mid := (_end_hand + base_hand) * 0.5 + (POSES.trail_recover_lift if trailing else POSES.recover_lift)
		var up := POSES.trail_recover_dir if trailing else Vector3(0.1, 1.0, -0.3)
		if st.recover_under:   # down out of view, blade hanging, then back up into rest: no reverse sweep across the screen
			mid = Vector3((_end_hand.x + base_hand.x) * 0.5, -0.95, -0.12)
			up = Vector3(0.2, -0.9, 0.3)
		var dir := _bezier(_end_dir, up, base_dir, t).normalized()
		var hand := _bezier(_end_hand, mid, base_hand, t)
		# (it stays as it is in the fist; what its edge still has to turn, it turns evenly on the way up)
		var held := _turned(_pose_xf.basis, dir)
		if t > 0.35:
			var off := held.x.signed_angle_to(_turned(xf.basis, dir).x, dir)
			held = Basis(dir, off * clampf(delta / maxf(st.recover_time - _since_end, delta + 0.0001), 0.0, 1.0)) * held
		xf = Transform3D(held, hand)
	if st.guard_look == 1:
		var free := not swinging() and _act_t < 0.0 and not _plunging and _strike_wait <= 0.0
		xf = _spin_guard(xf, delta, free, recovering)
		snappy = snappy or _spin.turning()
	var line_cut := swinging() and not _hold_draw and _screen_cut(_cut())
	# The view follows the cut a little (eases in fast, settles slower).
	var view_amt := deg_to_rad(1.0) * st.swing_camera * (0.8 + 0.5 * heat() + (0.6 * st.speed_swing * _swing_heat if st.swing_style >= 1 else 0.0))
	view_want *= view_amt
	_view = _view.lerp(view_want, 1.0 - exp(-(35.0 if view_want != Vector3.ZERO else 9.0) * delta))
	# A hit jolts the view along the cut: in hard, out fast (it holds through the hit-stop).
	_hit_kick *= exp(-14.0 * delta)
	if _hit_kick.length() < 0.01:
		_hit_kick = Vector3.ZERO
	player.camera.melee_view = _view + _hit_kick * deg_to_rad(1.0)
	# The body sinks into the cut (in fast as the blade comes through, back up slower).
	var dip_want := st.body_dip * (1.0 + 0.5 * _swing_heat) if swinging() and not _hold_draw and _swing_t <= _hit_e() + 0.05 else 0.0
	_dip = lerpf(_dip, dip_want, 1.0 - exp(-(28.0 if dip_want > _dip else 7.0) * delta))
	player.camera.melee_dip = _dip
	# The shared motion (look, steps, breathing, jolts); drop away during a weapon swap.
	_tick_sway(delta)
	if st.sway:
		var m := (0.0 if line_cut else st.sway_in_cut) if snappy else 1.0   # (a slash on its line: no sway, it stays on the line)
		xf.basis = Basis.from_euler(_sway_r * m) * xf.basis
		xf.origin += _sway_p * m
	xf.origin += Vector3(0.0, -0.45, 0.1) * (player.arsenal.swap_pose() if player.arsenal != null else 0.0)   # (switching: it drops out of view and the next comes up, like a gun)
	var k_follow := 1.0 if frozen else 1.0 - exp(-((130.0 if st.swing_style >= 1 else 70.0) if snappy else (40.0 if recovering else 16.0)) * delta)
	if line_cut and _swing_t >= _hit_s():   # on its line: exactly on its path, no easing behind it
		k_follow = 1.0
	var was := _pose_xf
	_pose_xf = Transform3D(_pose_xf.basis.slerp(xf.basis.orthonormalized(), k_follow).orthonormalized(), _pose_xf.origin.lerp(xf.origin, k_follow)) if _pose_xf != Transform3D() else xf
	_line_w = lerpf(_line_w, 1.0 if line_cut else 0.0, k_follow)
	_shown_xf = shown(_pose_xf, _edge_roll(was, _pose_xf, delta), _line_w)
	_pivot.transform = _shown_xf
	# Edge glow: cyan at running speed, heating to orange as your speed climbs; flashes white.
	var heat_v := heat()
	# Something in cutting reach: the edge glints (bright, a touch whiter), so you know a slash lands.
	_glint = move_toward(_glint, 1.0 if _in_reach else 0.0, delta * (14.0 if _in_reach else 6.0))
	var col := glow_color().lerp(Color.WHITE, maxf(_flash, _glint * 0.35))
	_edge_mat.albedo_color = col
	_edge_mat.emission = col
	_edge_mat.emission_energy_multiplier = 0.8 + heat_v * 2.5 + top_heat() * 2.0 + _flash * 3.0 + _glint * 2.0 + (1.0 if guard_perfect() else 0.0)
	_show_fire(heat_v)
	_update_trail(delta, cutting and not frozen, col)   # (paused in the middle of a cut: no more points in the same place)


## Guard Animation, spin: the blade on its way round to the guard and back (GuardSpin). free: no slash or other move has it.
func _spin_guard(xf: Transform3D, delta: float, free: bool, recovering: bool) -> Transform3D:
	if not free:   # a hit on the guard, a slash: whoever has the blade now has it at once
		if _spin.turning():
			_spin.stop(guarding or swinging() or _spin.to_normal)
		if _broken_t > 0.0 and _spin.normal and _act_t > 0.1:   # (knocked aside, out of view: he takes it back the usual way)
			_spin.stop(false)
		return xf
	if recovering:   # after a slash out of the guard: he takes it back the usual way while it's down out of view
		if _spin.normal and _since_end > st.recover_time * 0.5:
			_spin.stop(false)
		return xf
	if guarding != _spin.to_normal:
		_spin.start(_pose_xf if _pose_xf != Transform3D() else xf, xf, guarding, st.guard_spin_time)
	return _spin.pose(xf, delta)


## The fire in the blade: smoulders while you're slow (fire_rest), burns full at dash speed and flares at top speed
## and on a hit; the guard's cells go dark as the guard meter empties.
func _show_fire(heat_v: float) -> void:
	var life := lerpf(st.fire_rest, 1.0, heat_v)
	var flare := maxf(top_heat(), maxf(_flash, _glint * 0.4))
	for f in _fires:
		f.set_instance_shader_parameter(&"life", life)
		f.set_instance_shader_parameter(&"heat", flare)
	for m in _iron:
		m.set_instance_shader_parameter(&"inner_light", st.fire_light * (life + flare * 1.5))
	if _cells != null:
		_cells.set_instance_shader_parameter(&"dark_count", float(GUARD_CELLS - ceili(meter_left() * GUARD_CELLS - 0.001)))
		_cells.set_instance_shader_parameter(&"heat", 1.0 if guard_perfect() else 0.0)


## The trail ribbon: blade samples from 35% to the tip, newest bright, fading with age.
func _update_trail(delta: float, cutting: bool, col: Color) -> void:
	var real := clampf(Fx.now() - _trail_clock, 0.0, 0.1)
	_trail_clock = Fx.now()
	if _cut_froze and Fx.freeze_left() > 0.0:   # (frozen on a cut: out of the way at once, what you cut is behind it)
		delta = maxf(delta, real * 4.0)
	for p: Array in _trail_pts:
		p[2] = float(p[2]) + delta
	var life_t := st.trail_time * (1.0 + st.speed_trail * heat())
	_trail_pts = _trail_pts.filter(func(p: Array) -> bool: return float(p[2]) < life_t)
	if st.trail and cutting:
		var b := _shown_xf.basis
		var from := 0.8 if _through else lerpf(0.3, 0.12, clampf(st.speed_trail * heat(), 0.0, 1.0))   # (the dash cut: a thin line, you have to see past it)
		_trail_pts.append([_shown_xf.origin + b.y * _blade_len * from, _shown_xf.origin + b.y * _blade_len * 1.02, 0.0])
	_trail_node.transparency = 1.0 - Fx.slash_opacity * Fx.effects_opacity
	SwordModel.draw_trail(_trail_mesh, _trail_pts, life_t, st.hot_color if _through else col, 0.75 if _power < 1.5 else 0.9, 0.2 if _through else 0.55)   # (the same arc friends see)


## The blade's WeaponDef (its hit tags and posture push): the first one it works, or null.
func _blade_def() -> WeaponDef:
	for d in Weapons.LIST:
		if works(d):
			return d
	return null


## How far a slash reaches (enemies reading you see a swing coming from this far).
func reach_of(_d: WeaponDef) -> float:
	return st.reach


## A raised guard slows you (guard_move_mult).
func move_mult() -> float:
	return st.guard_move_mult if guarding else 1.0


# ---------------------------------------------------------------- online

## A friend's sword (their copy `r`): the swing, a block on their guard (its sound and a spark on
## the blade), the guard breaking.
func show_remote(kind: String, args: Array, r: Node3D, at: Vector3) -> void:
	var rp := r as RemotePlayer
	if rp == null:
		return
	match kind:
		"swing":
			var power := float(args[1]) if args.size() >= 2 and (args[1] is float or args[1] is int) else 1.0
			rp.act("swing", power, int(args[0]) if args.size() >= 1 and args[0] is int else 0)
			Sfx.play("swing", at, clampf(0.7 + power * 0.25, 0.6, 1.3))
		"block":   # [shot / cut / heavy / perfect]
			var what := String(args[0]) if args.size() >= 1 and args[0] is String else ""
			if what in ["shot", "cut", "heavy", "perfect"]:
				Sfx.play("parry" if what == "perfect" else "block_" + what, at)
				Fx.impact(rp.eye() + rp.look() * 0.6 + Vector3.DOWN * 0.35, Color(1.0, 0.95, 0.6) if what == "perfect" else Color(0.6, 0.9, 1.0), 1.2 if what == "perfect" else 0.7)
				Net.blocks_seen += 1
		"guard_break":
			Sfx.play("guard_break", at)
			Fx.impact(rp.eye() + rp.look() * 0.6 + Vector3.DOWN * 0.35, Color(1.0, 0.35, 0.2), 1.8)
			Net.blocks_seen += 1


## Its own sounds (from _ready): the whoosh pitched by your speed (faster = lower, heavier), a
## meaty hit (a kill rings out; each extra body in one slash pitches up), metal on walls, the
## guard: up, each block its own sound, a low meter straining, the break.
func _bind_sounds() -> void:
	swung.connect(func(_step: int, power: float) -> void:
		Sfx.play("swing_big" if is_big() else "swing", null, clampf(0.7 + power * 0.25, 0.6, 1.3), lerpf(1.15, 0.85, clampf((power - 0.6) / 1.4, 0.0, 1.0))))
	slashed.connect(func(r: HitResult) -> void:
		var top := top_heat(swing_power())   # top speed: louder, deeper
		Sfx.play("sword_kill" if r.killed else "sword_hit", null, 1.0 + 0.3 * top, (1.0 + 0.1 * clampi(cut_count() - 1, 0, 5)) * lerpf(1.0, 0.8, top)))
	clanged.connect(func() -> void: Sfx.play("sword_clang"))
	guard_raised.connect(func() -> void: Sfx.play("guard_up"))
	deflected.connect(func(_n: int, perfect: bool) -> void:
		if perfect:
			Sfx.play("parry"))
	blocked.connect(func(perfect: bool) -> void:
		if perfect:
			Sfx.play("parry"))
	block_landed.connect(func(kind: String, meter_left: float) -> void:
		Sfx.play("block_" + kind, null, 1.0, randf_range(0.94, 1.06))
		if meter_left < 0.35:
			Sfx.play("guard_strain", null, 1.0, lerpf(1.0, 1.4, 1.0 - meter_left / 0.35)))
	guard_broken.connect(func() -> void: Sfx.play("guard_break"))


# ---------------------------------------------------------------- on the HUD

## The two curves round its crosshair at the damage your speed gives now: how far out and how thick
## (pixels), half their length and which way round (radians), how full (0..1). Most of the opening up comes by x2.
func curves_now() -> Dictionary:
	return curves_for(power())


## The same for any weapon's damage `m` from your speed (the guns' curves too).
func curves_for(m: float) -> Dictionary:
	return curves_at(heat(m), top_heat(m) if player.momentum.top() > 2.0 else heat(m), player.momentum.share(m))


## The curves' shape for any weapon's speed damage: `hv` 0..1 from running to x2 damage,
## `top` 0..1 from there to the most, `full` 0..1 from running to the most.
func curves_at(hv: float, top: float, full: float) -> Dictionary:
	return {
		radius = st.curves_distance + st.curves_spread * (hv * 7.0 + top * 4.0) / 11.0,
		width = st.curves_thickness + st.curves_thicker * (hv * 1.5 + top) / 2.5,
		span = deg_to_rad(st.curves_length * 0.5),
		turn = deg_to_rad(st.curves_turn),
		full = full if st.curves_fill else 1.0,
	}


## Draws the two curves on `cv` round `c`, shaped `k` (curves_at), `see` (0..1) visible: in `col`
## (the speed's colour) or `white` with Curves Yellow off. The sword's crosshair and the guns' use it.
func draw_curves(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, white: Color, col: Color, k: Dictionary, see: float) -> void:
	var cc := col if st.curves_yellow else white
	see *= st.curves_opacity
	cc.a *= see
	var empty := st.curves_empty_color
	empty.a *= see * hud.crosshair_opacity
	for side: float in ([1.0, -1.0] if see > 0.0 else []):   # (the right one, the left one: each from its lower end up)
		var mid: float = k.turn + (0.0 if side > 0.0 else PI)
		var low: float = mid + k.span * side
		var high: float = mid - k.span * side
		if st.curves_edge > 0.0:
			cv.draw_arc(c, k.radius, low, high, 32, Color(outline, outline.a * see), k.width + 2.0 * st.curves_edge)
		if k.full < 1.0:
			cv.draw_arc(c, k.radius, low, high, 32, empty, k.width)
		if k.full > 0.0:
			cv.draw_arc(c, k.radius, low, lerpf(low, high, k.full), 32, cc, k.width)


## The combo's dots under the crosshair: switched on, and a slash is on or only just over.
func combo_dots_show() -> bool:
	return st.combo_dots and st.combo_hits > 1 and since_swing < st.swing_time * st.finisher_time_mult + st.combo_window


## How visible the curves are now: always, or for a moment when your speed's damage goes up (as the number shows it, "x1.4").
## `m`: a gun's speed damage (default: this sword's).
func curves_seen(hud: Hud, m := -1.0) -> float:
	hud.note_rise("curves", snappedf(maxf(power() if m < 0.0 else m, 1.0), 0.1))
	return 1.0 if st.curves_always else hud.shown("curves", st.curves_fade_after, st.curves_fade_in, st.curves_fade_out)


## Its crosshair: the small cross (or the dot) and, switched on (st.curves), two curves that open out
## as your speed climbs (curves_now); combo pips under it; a bar across while guarding (bright in
## the perfect window); corner brackets on what a slash would lunge at.
func draw_crosshair(hud: Hud, c: Vector2, outline: Color) -> bool:
	var white := hud.crosshair_color
	var col := speed_tint(white)
	white.a *= hud.crosshair_opacity
	col.a *= hud.crosshair_opacity
	hud.draw_mark(c, st.crosshair, outline, white)
	var r := 13.0   # (the room kept free in the middle: the pips and the guard's bar sit outside it)
	if st.curves:
		var k := curves_now()
		r = maxf(r, k.radius)
		draw_curves(hud, hud, c, outline, white, col, k, curves_seen(hud))
	if combo_dots_show():
		for i in st.combo_hits:
			var p := c + Vector2((float(i) - float(st.combo_hits - 1) * 0.5) * 9.0, r + 10.0)
			UiStyle.dot(hud, p, 3.2, outline)
			UiStyle.dot(hud, p, 2.0, col if i <= step else Color(1, 1, 1, 0.25))
	if guarding:
		var perfect := guard_perfect()
		var gy := c.y - r - 8.0
		var gc := Color(0.6, 1.0, 1.0) if perfect else Color(1, 1, 1, 0.75)
		hud.draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), outline, 6.5 if perfect else 4.5)
		hud.draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), gc, 3.5 if perfect else 2.0)
	var t: Node = lunge_target
	if t != null and is_instance_valid(t) and not swinging():
		var cam: Camera3D = player.camera
		var at3 := Combat.center(t)
		if not cam.is_position_behind(at3):
			var sp := cam.unproject_position(at3)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var corner := sp + d * 18.0
				var pts := PackedVector2Array([corner - Vector2(d.x * 8.0, 0.0), corner, corner - Vector2(0.0, d.y * 8.0)])
				hud.draw_polyline(pts, outline, 4.5)
				hud.draw_polyline(pts, Color(col, 0.9), 2.0)
	return true


## Its guard meter: an arc under the crosshair while you guard or it fills back up (amber, then
## red as it runs low; a broken guard flashes red).
func draw_meter(_hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	var left := meter_left()
	if not (guarding or left < 0.999 or guard_broken_now()):
		return
	var span := deg_to_rad(110.0)
	var from := PI * 0.5 + span * 0.5   # (centred under the crosshair, filling from the left)
	var gc := Color(0.45, 0.9, 1.0).lerp(Color(1.0, 0.75, 0.3), clampf(1.0 - left / 0.6, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), clampf(1.0 - left / 0.3, 0.0, 1.0))
	var a := 0.9 if guarding else 0.5
	cv.draw_arc(c, 30.0, from, from - span, 32, Color(outline, 0.6), 6.0)
	if guard_broken_now():
		cv.draw_arc(c, 30.0, from, from - span, 32, Color(1.0, 0.2, 0.15, 0.5 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))), 3.5)
	elif left > 0.0:
		cv.draw_arc(c, 30.0, from, from - span * left, 32, Color(gc, a), 3.5)


## What your speed's damage looks like on the screen (speed lines, number, bar, curves): straight
## from `base` when running to gold at top-speed damage. One way only, so more gold is always more
## damage, and no red: red means "only dodge". (The blade's own glow has its steps: glow_color.)
func speed_tint(base := Color.WHITE) -> Color:
	return base.lerp(st.top_color, speed_share())


## 0..1 of the way from running damage to top-speed damage.
func speed_share() -> float:
	return player.momentum.share(power()) if player != null else 0.0


## Its own counters in the run recording (Telemetry calls this on your own player only).
func bind_telemetry() -> void:
	swung.connect(func(_step: int, _power: float) -> void: Telemetry.count("sword_swings"))
	slashed.connect(func(r: HitResult) -> void:
		Telemetry.count("sword_hits")
		Telemetry.count("sword_dmg", r.damage))
	lunged.connect(func() -> void: Telemetry.count("lunges"))
	special.connect(func(kind: String) -> void:
		Telemetry.count("sword_" + kind)
		Telemetry.log_event("sword_move", {"kind": kind}))
	deflected.connect(func(n: int, perfect: bool) -> void:
		Telemetry.count("deflects", n)
		if perfect:
			Telemetry.count("perfect_guards")
			Telemetry.log_event("perfect_guard", {"shots": n}))
	blocked.connect(func(perfect: bool) -> void:
		Telemetry.count("perfect_guards" if perfect else "blocks")
		if perfect:
			Telemetry.log_event("perfect_guard", {"shots": 0}))
	guard_broken.connect(func() -> void:
		Telemetry.count("guard_breaks")
		Telemetry.log_event("guard_break", {}))


func guarding_now() -> bool:
	return guarding


func exclusive() -> bool:
	return st.enabled and st.sword_only
