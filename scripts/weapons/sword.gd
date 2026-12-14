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


@export_group("Sword")
@export var enabled := true:            ## the sword is in your loadout (its number key: the weapon roster's key order, 1 now) (off: no sword)
	set(v):
		enabled = v
		_loadout_changed()
@export var sword_only := false:        ## you get only the sword, no guns: a pure melee test
	set(v):
		sword_only = v
		_loadout_changed()

@export_group("Swing")
@export var damage := 28.0              ## damage of one slash at normal running speed (moving faster or slower changes it, see Momentum)
@export_range(1, 5) var combo_hits := 3 ## how many slashes make one combo; the last one is the big overhead finisher
@export var swing_time := 0.3           ## seconds each slash takes before the next one can start (lower = faster swings)
@export var hit_start := 0.05           ## seconds into a slash before the blade starts hitting things
@export var hit_end := 0.15             ## seconds into a slash when the blade stops hitting things
@export var combo_window := 0.45        ## seconds you have after a slash to click again and continue the combo
@export var finisher_mult := 1.6        ## the finisher's damage compared with a normal slash (1.6 = 60% more)
@export var finisher_time_mult := 1.35  ## how much slower the finisher swings than a normal slash (1.35 = 35% slower)
@export var reach := 3.0                ## how far a slash reaches, in metres from your eyes (starts from the sword's file, sword_def.tres reach)
@export_range(-1.0, 1.0) var arc := 0.3 ## how wide a slash cuts: lower = wider (0.3 is about 145 degrees across)
@export var input_buffer := 0.2         ## a click this many seconds before the current slash ends still counts as the next slash
@export var hitstop := 0.045            ## the game freezes for this many seconds when a slash connects, to make it feel heavy
@export var finisher_hitstop := 0.09   ## the freeze, in seconds, when the finisher connects
@export var cuts_shots := true          ## a slash also knocks enemy shots out of the air
@export var finisher_width := 1.2       ## the finisher only hits this many metres either side of your crosshair, so you have to aim it (0 = as wide as a normal slash)

@export_group("Momentum")
@export var momentum := true            ## the faster you move, the harder you hit (off: always normal damage)
@export var still_mult := 0.6           ## damage when standing still, compared with running (0.6 = 40% less)
@export var max_mult := 2.0             ## damage at dash speed (max_mult_speed), compared with running (2 = double)
@export var max_mult_speed := 24.0      ## the speed (m/s) that gives max_mult; running is 9.5, a dash about 26
@export var top_mult := 3.0             ## damage at top speed (top_mult_speed): past dash speed it keeps climbing, more slowly (set it to max_mult to stop at dash speed)
@export var top_mult_speed := 40.0      ## the speed (m/s) that gives top_mult; grapple swings, dashes off the rope and slam dives get there
@export var count_speed_once := true    ## moves that ARE speed (dash cut, slide sweep, plunge) get only the speed bonus, nothing extra on top (off: the old stacking: dash x1.25, sweep x1.2, plunge x2.5 growing with fall speed)
@export var max_total := 4.0            ## no single cut does more than this many times the slash damage, however speed, moves and ripostes stack (0 = no limit)
@export var momentum_memory := 0.35     ## seconds your fastest recent speed still counts after you slow down, so you can dash and then slash

@export_group("Lunge")
@export var lunge := true               ## a slash pulls you toward the enemy you're aiming at
@export var lunge_range := 6.0          ## how far away (metres) an enemy can be for the slash to pull you to it
@export_range(0.0, 1.0) var lunge_cone := 0.85   ## how directly you must aim at an enemy for the pull (1 = dead centre only, lower = more forgiving)
@export var lunge_speed := 20.0         ## how fast the pull moves you, in m/s (it doesn't count toward momentum damage)
@export var lunge_time := 0.14          ## the longest a pull lasts, in seconds

@export_group("Guard")
@export var guard_enabled := true       ## hold right mouse to block hits and bounce shots back
@export var guard_perfect_window := 0.2 ## seconds right after you raise the guard that count as a PERFECT guard
@export var guard_rearm := 0.35         ## seconds the guard must be down before a new perfect guard is possible (stops mashing)
@export_range(-1.0, 1.0) var guard_cone := 0.2   ## how wide the guard protects in front of you: lower = wider
@export var guard_block := 0.75         ## how much of a hit the guard stops (0.75 = 75%; a perfect guard stops all of it)
@export var guard_reach := 3.0          ## shots within this many metres in front of you get bounced back
@export var deflect_speed_mult := 2.0   ## how much faster a bounced shot flies than it came in
@export var deflect_damage_mult := 1.0  ## damage of a normally bounced shot (it flies straight back, weak)
@export var perfect_damage_mult := 2.0  ## damage of a shot bounced by a perfect guard (it aims itself at the nearest enemy)
@export var perfect_heal := 8.0         ## health you get back for each perfect guard
@export var riposte_window := 0.9       ## seconds after a perfect guard in which your next slash is a riposte
@export var riposte_mult := 2.0   ## riposte damage compared with a normal slash (2 = double)
@export var guard_move_mult := 0.7      ## how fast you move while guarding (0.7 = 70% of normal)

@export_group("Guard meter")
@export var guard_meter := 100.0        ## how much damage the guard can stop before it breaks (each block uses up what it stopped). More = you can hold it longer under fire
@export var guard_refill := 50.0        ## how much of the meter comes back per second while the guard is down
@export var guard_refill_delay := 0.6   ## seconds after lowering the guard before the meter starts coming back
@export var guard_break_time := 0.8    ## seconds the blade is knocked aside when the guard breaks: no guard, no slashes. More = a break costs more
@export var perfect_refill := 25.0     ## a perfect guard uses none of the meter and gives this much back
@export var guard_heavy := 25.0        ## a hit this big or bigger sounds and kicks like a heavy one

@export_group("Look")
@export var blade_color := SwordModel.BLADE_COLOR   ## the colour of the blade
@export var edge_color := SwordModel.EDGE_COLOR      ## the colour of the glowing edge when you're slow
@export var hot_color := Color(1.0, 0.45, 0.25)      ## the colour the edge glows at dash speed
@export var top_color := Color(1.0, 0.8, 0.18)      ## the colour the edge glows at top speed (bright gold): past dash speed the hits also land heavier (a longer freeze, a deeper sound)
@export var trail := true               ## a slash leaves a glowing arc behind it
@export var trail_time := 0.13          ## seconds the glowing arc stays visible
@export var sparks := true              ## sparks fly where the blade hits
@export var cut_marks := true           ## a bright line flashes across whatever the blade cuts

@export_group("Moves")
@export var dash_slash := true          ## slash during a dash (or just after) to cut everything along your dash's path
@export var dash_slash_grace := 0.12    ## a slash this many seconds after a dash ends still counts as a dash cut
@export var dash_slash_width := 1.6     ## how many metres either side of your path a dash cut reaches
@export var dash_slash_mult := 1.25   ## dash cut damage compared with a normal slash (only with count_speed_once off: the dash speed already counts)
@export var plunge := true              ## slash in the air while looking down to dive blade-first (like a slam, with the sword)
@export_range(10.0, 80.0) var plunge_pitch := 35.0   ## how far down you must look to plunge, in degrees
@export var plunge_radius := 2.6        ## a plunge hits everything within this many metres of where you land
@export var plunge_mult := 2.5          ## plunge damage compared with a normal slash, growing with fall speed (only with count_speed_once off; on, the dive's fall speed is the speed bonus; the slam's shockwave hits too either way)
@export var slide_sweep := true         ## slash while sliding for a low, wide cut around your feet
@export_range(-1.0, 1.0) var sweep_arc := -0.3   ## how wide the slide sweep cuts: lower = wider (-0.3 is about 215 degrees, reaching a little behind you)
@export var sweep_reach_bonus := 0.8    ## how many metres further the slide sweep reaches than a normal slash
@export var sweep_mult := 1.2   ## slide sweep damage compared with a normal slash (only with count_speed_once off: the slide speed already counts)
@export var grapple_strike := true      ## slash an enemy you've hooked (on the rope or just arrived) for a huge hit
@export var grapple_strike_mult := 1.5   ## grapple strike damage compared with a normal slash, on top of the speed the rope gave you (the rope speed counts as speed)
@export var grapple_strike_wait := 0.7  ## if you slash while still flying in on the rope, the strike waits up to this many seconds for you to arrive

@export_group("Cuts")
@export_range(-90.0, 90.0) var cut1_angle := 15.0    ## the first slash's angle in degrees: 0 = flat across, 90 = straight down
@export_range(-90.0, 90.0) var cut2_angle := -35.0   ## the second slash's angle in degrees; negative = it rises from low left to high right
@export_range(-90.0, 90.0) var finisher_angle := 90.0 ## the finisher's angle in degrees: 90 = a straight overhead chop
@export_range(60.0, 240.0) var cut_arc := 150.0     ## how many degrees the blade sweeps through in a slash (looks only)
@export_range(60.0, 240.0) var finisher_arc := 140.0   ## how many degrees the blade sweeps through in the finisher (looks only)
@export_range(-0.4, 0.4) var cut_height := 0.0      ## moves where the slashes cross, in metres above or below your crosshair (negative = lower)

@export_group("Motion")
@export var swing_camera := 1.0         ## how much the view rolls and turns with each slash (0 = only the blade moves)
@export var recover_time := 0.22        ## seconds the blade takes to come back to rest after a slash
@export var carry_pose := true          ## when you move fast, the blade trails low at your side
@export var speed_tempo := 0.15         ## how much faster swings get at top speed (0.15 = 15% faster)
@export var speed_trail := 0.8          ## how much longer and wider the glowing arc gets at top speed

@export_group("Feel")
## snap: a quick coil back past the start, the blade fastest as it crosses the crosshair, the
## hand carried across your body. classic: the old swing (fastest at the start, turning in place).
@export_enum("classic", "snap") var swing_style := 1   ## how a slash moves. snap: pulls back a little, then is fastest as it crosses your crosshair. classic: the original swing, fastest at the start
## trailing: the fist forward, the blade streaming back off the bottom-right corner; a cut is led by
## the fist and the blade whips through after it. raised: held up in front, swung from the shoulder.
## (The overhead finisher, slide sweep, grapple strike and plunge keep their own moves.)
@export_enum("raised", "trailing") var hold := 1   ## how the sword is held. trailing: fist forward, blade streaming back, and the blade whips through after the fist. raised: held up in front, swung from the shoulder
## near: the hilt low in the bottom-right corner where a gun's grip sits, cut off by the screen edge;
## cuts sweep the hands through close and low. far: held out in front at arm's length.
## (hold still picks the pose: trailing = the fist low in the corner, the blade streaming back;
## raised = the blade rising up the right side.)
@export_enum("far", "near") var grip := 1   ## where the hands are. near: low in the bottom-right corner where a gun's grip would be. far: out in front at arm's length
@export_range(0.0, 1.0) var whip := 1.0           ## with the trailing hold: how far the blade lags behind your fist before it snaps through (0 = no lag)
@export_range(0.0, 60.0) var cross_lead := 30.0   ## with the snap style: tilts the blade so it lies across the screen as it passes the crosshair, in degrees (0 = pointing straight ahead)
## through: the hands carry the handle across the screen, passing the middle as the blade crosses
## the crosshair (a real cut), whichever way it goes: across, down, up, diagonal, the low slide
## sweep. pivot: the blade swings round a point by your right shoulder.
@export_enum("pivot", "through") var cut_path := 1   ## how the hands move. through: they carry the handle across the screen, like a real cut. pivot: the blade swings around a point by your right shoulder
@export_range(0.1, 0.6) var hand_sweep := 0.46    ## with the "through" path: how many metres the hands travel either side of the middle
@export_range(0.0, 1.0) var tip_lead := 0.5      ## with the "through" path: how far ahead the tip points along the cut, in metres, so the blade lies across the view
@export var recover_under := true  ## after a slash the blade drops out of view and rises back into place (off: it sweeps back across the screen)
@export_range(0.0, 0.1) var far_windup := 0.05   ## if a slash starts far from where the blade is, it takes up to this many seconds to get there, with a blur (0 = it jumps there)
@export_range(0.0, 0.1) var body_dip := 0.035    ## how many metres the view dips into each slash, as if your body leans in (0 = no dip)
@export_range(0.0, 0.4) var coil := 0.14       ## with the snap style: how far the blade pulls back before the slash
@export_range(0.0, 0.4) var hand_travel := 0.2    ## with the snap style: how many metres your hand moves across your body during a slash
@export_range(0.0, 1.0) var speed_swing := 1.0    ## how much your speed changes the look of a slash: wider, longer, more view roll at top speed (0 = the same at any speed)
@export var blade_drag := 0.04       ## seconds the blade slows down while going through a body, so it feels like it bites before tearing free
@export_range(0.05, 1.0) var drag_speed := 0.2    ## how fast the blade moves while it's going through a body (0.2 = 20% speed)
@export var hit_kick := 1.0          ## the view jolts along the slash's direction when you hit (0 = a random shake instead)
@export var steer_cuts := true       ## flick the mouse as you click and the slash follows the flick's direction (not the finisher)
@export var steer_flick := 8.0       ## how big a mouse flick (in degrees) is needed to steer a slash; smaller = easier to steer by accident
@export var one_cut_kills := true    ## a slash while moving kills regular enemies in one hit (never bosses)
@export var one_cut_health := 80.0   ## ...only enemies with this much max health or less
@export var one_cut_power := 0.9     ## ...only if you're moving at least this fast (1 = running speed)
@export var dash_cuts_each := true   ## a dash cut hits each enemy as you pass it, then one big hit at the end (off: all hits land at the end)
@export var reach_glint := true      ## the blade's edge flares when an enemy is within reach
## quick: the cut lands the instant you click: no coil, the blade leaves at full speed and crosses
## the crosshair ~2 frames in (snap/classic timing: ~6 frames). Overrides hit_start/hit_end/coil.
@export var quick_cut := true   ## the slash hits the instant you click, with no pull-back (about 2 frames instead of about 6)

@export_group("Sway")
## The blade lives in your motion (the same HeldMotion every gun uses): it lags behind your look,
## leans and drifts with your speed, steps with you, breathes when still, drops behind on a jump,
## floats up as you fall, jolts on landings, dashes, hits and the hook, springing back.
@export var sway := true   ## the blade moves with you: it lags behind when you turn, leans when you run, drops when you jump, and springs back into place
@export_range(0.0, 3.0) var look_lag := 1.0      ## how far the blade trails behind when you turn the view
@export_range(0.0, 3.0) var move_lean := 1.0     ## how much running, strafing, dashing and jumping move the blade
@export_range(4.0, 40.0) var sway_spring := 16.0 ## how fast the blade springs back into place (lower = looser and floatier)
@export_range(0.0, 1.0) var sway_bounce := 0.35  ## how much the blade overshoots before settling (0 = no overshoot)
@export_range(0.0, 1.0) var sway_in_cut := 0.3   ## how much of that movement stays during a slash (low keeps slashes crisp)
@export_range(0.0, 3.0) var step_bob := 1.0     ## how much each step shows on the blade (a figure-eight with a dip per footfall)
@export_range(0.0, 3.0) var breathing := 1.0    ## how much the blade drifts when you stand still (0 = frozen)
@export_range(0.0, 3.0) var jolts := 1.0        ## how hard jumps, landings, dashes, hits and the hook jolt the blade

const STEP_NAMES := ["right", "left", "overhead"]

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
var _lunge_to: Node = null
var _lunge_t := 0.0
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
var _pose_i := 0               ## which guard pose the blade is in (GUARD_POSES): it changes with every block
var _strain_t := 0.0           ## clock for the blade's tremble when the meter is low
var _last_stop := 0.0          ## the biggest shot the guard stopped this frame (how hard the blade kicks)

# Model
var _pivot: Node3D
var _edge_mat: StandardMaterial3D
var _blade_mat: StandardMaterial3D
var _blade_len := SwordModel.LENGTH
var _trail_mesh: ImmediateMesh
var _trail_node: MeshInstance3D
var _trail_pts: Array = []     ## [inner, tip, age] in camera space
var _pose_xf := Transform3D()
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
var _recover_ok := false        ## something ended that the blade should arc back to rest from
# A one-off blade action (parry flick, guard knock, plunge raise / landing, wall bounce):
# keyframes [seconds, hand, blade direction], played once in _process.
var _act_keys: Array = []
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


func _init() -> void:
	event_id = &"sword"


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
	var bd := _blade_def()   # (its reach starts from the weapon's file; the Lab tunes it from there)
	if bd != null and bd.reach > 0.0:
		reach = bd.reach
	_build_model()
	set_physics_process(player != null)
	set_process(player != null)
	if player != null:
		player.slammed.connect(_on_slammed)
		_motion.attach(player)


# ---------------------------------------------------------------- state

## Blade weapons are the Sword's (WeaponDef kind BLADE). (in_hand(): one of them is in your hands.)
func works(d: WeaponDef) -> bool:
	return d != null and d.kind == WeaponDef.Kind.BLADE


## In your loadout while the Sword is on (its Lab section).
func carries(d: WeaponDef, _slot: int) -> bool:
	return works(d) and enabled


## The HUD's weapon part (WeaponHandler.readout): the damage your speed gives right now
## ("x1.4", in the blade's heat colour once it's past running) and, with momentum on, a bar
## from standing still to top speed with ticks at running and dash speed. Shown while it's
## above the standing-still damage.
func readout(_d: WeaponDef, _hud: Node) -> Dictionary:
	var pw := power()
	var col := Color.WHITE.lerp(hot_color, heat()).lerp(top_color, top_heat()) if pw >= 0.99 else Color(0.8, 0.85, 0.95, 0.9)
	var r := {show = pw > still_mult + 0.05, big = "x%.1f" % pw, big_color = col}
	if momentum:
		var top_m := maxf(top_mult, max_mult)
		r.bar = clampf(inverse_lerp(still_mult, top_m, pw), 0.0, 1.0)
		r.bar_color = Color(col, 0.9)
		r.ticks = [clampf(inverse_lerp(still_mult, top_m, 1.0), 0.0, 1.0), clampf(inverse_lerp(still_mult, top_m, max_mult), 0.0, 1.0)]
	return r


func _can_act() -> bool:
	return in_hand() and not player.arsenal.swapping and not player.is_using_item() and player.health > 0.0 \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func swinging() -> bool:
	return _swing_t >= 0.0 and _swing_t < _swing_len


## Bodies the slash in progress has cut so far (its sounds climb with each one).
func cut_count() -> int:
	return _hits_this


## The slash in progress (or the last one) is the combo's big last hit.
func is_finisher() -> bool:
	return move == "" and combo_hits > 1 and step == combo_hits - 1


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
	if grapple_strike:
		var h := _hooked_enemy()
		if h != null and Combat.is_alive(h):
			return "grapple" if Combat.surface_distance(h, player.camera.global_position) <= reach + 0.5 else "grapple_wait"
	if plunge and not player.is_on_floor() and player.head.rotation.x <= -deg_to_rad(plunge_pitch) and player.slam.can_slam():
		return "plunge"
	if dash_slash and (player.is_dashing() or player.dash.since_start() <= player.dash.dash_time + dash_slash_grace):
		return "dash"
	if slide_sweep and player.sliding:
		return "sweep"
	return ""


## Damage multiplier for this speed (m/s).
func power_at(speed: float) -> float:
	if not momentum or player == null:
		return 1.0
	var run := maxf(player.run_speed, 0.1)
	if speed <= run:
		return lerpf(still_mult, 1.0, speed / run)
	if speed <= max_mult_speed:
		return lerpf(1.0, max_mult, clampf((speed - run) / maxf(max_mult_speed - run, 0.1), 0.0, 1.0))
	return lerpf(max_mult, maxf(top_mult, max_mult), clampf((speed - max_mult_speed) / maxf(top_mult_speed - max_mult_speed, 0.1), 0.0, 1.0))


## Your recent top speed, in m/s (what momentum reads).
func recent_speed() -> float:
	return maxf(_peak, player.velocity.length() if player != null else 0.0)


## The speed multiplier locked in by the slash in progress (or the last one).
func swing_power() -> float:
	return _power


## The multiplier a slash would get right now (your recent top speed).
func power() -> float:
	return power_at(recent_speed())


## 0..1 of the way from running to dash-speed damage (the HUD and the blade glow read it).
func heat(p := -1.0) -> float:
	return clampf(((power() if p < 0.0 else p) - 1.0) / maxf(max_mult - 1.0, 0.01), 0.0, 1.0)


## 0..1 of the way from dash-speed to top-speed damage: the gold tier.
func top_heat(p := -1.0) -> float:
	if top_mult <= max_mult:
		return 0.0
	return clampf(((power() if p < 0.0 else p) - max_mult) / (top_mult - max_mult), 0.0, 1.0)


## The edge colour for a damage multiplier (default: right now): cyan, orange at dash speed, gold at top speed.
func glow_color(p := -1.0) -> Color:
	return edge_color.lerp(hot_color, heat(p)).lerp(top_color, top_heat(p))


## A move's own bonus on top of the speed bonus. With count_speed_once, moves that are
## speed themselves (dash cut, sweep, plunge) get none: their speed is already counted.
func move_bonus(mv: String, finisher := false, strike := false) -> float:
	match mv:
		"dash":
			return 1.0 if count_speed_once else dash_slash_mult
		"sweep":
			return 1.0 if count_speed_once else sweep_mult
		"plunge":
			return 1.0 if count_speed_once else plunge_mult
		"grapple":
			return grapple_strike_mult if strike else 1.0
	return finisher_mult if finisher else 1.0


## Damage of one cut: slash damage x speed bonus x the move's bonus (x riposte), never more
## than max_total times the slash damage.
func cut_damage(speed_mult: float, bonus: float, riposte := false) -> float:
	var m := speed_mult * bonus * (riposte_mult if riposte else 1.0)
	if max_total > 0.0:
		m = minf(m, max_total)
	return damage * m


func _loadout_changed() -> void:
	if not is_node_ready() or player == null or player.arsenal == null:
		return
	var a: Arsenal = player.arsenal
	var mine := Weapons.LIST.find(_blade_def())
	if sword_only and enabled:
		a.swapping = false   # (a switch to a gun on its way: called off)
		a.set_weapon(mine)
	else:
		a.loadout_changed()   # (turned off while in your hands: back to the first weapon you carry)


# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	since_swing += delta
	_since_end += delta
	_buffer_t -= delta
	_riposte_t -= delta
	_lowered_t += delta
	_track_speed(delta)
	_track_flick(delta)
	_tick_meter(delta)
	if _riposte_t <= 0.0:
		riposte_ready = false
	if _plunging and not player.slam.active():   # the dive was cut short (a dash, a hook): no landing hit
		_plunging = false
	if not in_hand():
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
		_in_reach = reach_glint and not swinging() and _reach_target()
	if swinging() or not (lunge and act):
		lunge_target = _lunge_to if swinging() else null
	elif Engine.get_physics_frames() % 3 == 0:   # (what the HUD brackets: every 3rd tick is plenty; the slash looks again itself)
		lunge_target = _find_lunge_target()
	if act and player.buttons.pressed(self, &"slash"):
		_buffer_t = input_buffer
	if _strike_wait > 0.0:   # a grapple strike, waiting till you're there
		_strike_wait -= delta
		var h := _hooked_enemy()
		if h == null or not Combat.is_alive(h):
			_strike_wait = 0.0
		elif Combat.surface_distance(h, player.camera.global_position) <= reach + 0.5:
			_strike_wait = 0.0
			slash()
	if act and _buffer_t > 0.0 and not swinging() and not _plunging and _strike_wait <= 0.0:
		_buffer_t = 0.0
		slash()
	_tick_swing(delta)
	var want_guard := _broken_t <= 0.0 and ((force_guard and guard_enabled) or act and guard_enabled and not swinging() and player.buttons.held(self, &"guard"))
	if want_guard and not guarding:
		_raise_guard()
	elif not want_guard and guarding:
		_drop_guard()
	if guarding:
		_guard_t += delta
		_guard_shots()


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
		if dist <= reach and (dist <= 0.4 or (at - eye).normalized().dot(fwd) >= arc) and Combat.reaches(eye, t):
			return true
	return false


func _track_speed(delta: float) -> void:
	if player == null:
		return
	var s := player.velocity.length()
	if s >= _peak:
		_peak = s
		_peak_t = 0.0
	else:
		_peak_t += delta
		if _peak_t > momentum_memory:
			_peak = move_toward(_peak, s, 60.0 * delta)


## Start a slash (also callable from tests / the console).
func slash() -> void:
	if player == null or _broken_t > 0.0:   # (knocked aside: wait)
		return
	_drop_guard()
	var mv := _pick_move()
	if mv == "grapple_wait":   # still flying in on the rope: strike when you get there
		_strike_wait = grapple_strike_wait
		return
	_act_t = -1.0   # a slash cuts any blade action short
	_recover_ok = true
	if mv == "plunge":
		_start_plunge()
		return
	move = mv
	_hold_draw = move == "dash" and player.is_dashing()
	if move == "":   # movement attacks don't count toward the combo
		var carry := _since_end <= combo_window or swinging()
		step = (step + 1) % maxi(combo_hits, 1) if carry and since_swing < 90.0 else 0
	# A mouse flick as you click steers a combo cut along it (the finisher stays an overhead chop).
	_steer = move == "" and steer_cuts and not is_finisher() and _flick.length() >= (Pad.steer_flick_pad if Pad.using_pad else steer_flick)   # a stick turns steadily fast: needs a bigger flick
	if _steer:
		var m := _flick.normalized()
		_steer_u = Vector3(-m.x, -m.y, 0.0)   # it starts on the far side and runs the way you flicked
	var finisher := is_big()
	var slow := is_finisher() or move == "grapple"   # the overhead cuts take longer
	_swing_len = swing_time * (finisher_time_mult if slow else 1.0) * (1.0 - clampf(speed_tempo, 0.0, 0.9) * heat())
	if move == "dash":   # the draw cut is a flash
		_swing_len *= 0.8
	_dash_from = player.camera.global_position
	_from_hand = _pose_xf.origin if _pose_xf != Transform3D() else REST_POS
	_from_dir = _pose_xf.basis.y if _pose_xf != Transform3D() else REST_DIR
	_swing_t = 0.0
	since_swing = 0.0
	_hit_list.clear()
	_hits_this = 0
	_clang_checked = false
	_power = power()
	if move == "dash":   # slashing as the dash starts: it's the dash's speed you hit with
		_power = maxf(_power, power_at(player.dash.dash_speed))
	_swing_heat = clampf((_power - 1.0) / maxf(max_mult - 1.0, 0.01), 0.0, 1.0)
	# A cut that starts far from where the blade is (the other side, above...) gets a moment to
	# get there, smeared, instead of jumping; one that starts near it (the cocked rest) is instant.
	_windup = 0.0
	if quick_cut and far_windup > 0.0 and not _hold_draw:
		var go := _arc_pose(_cut(), _coil_k())
		var far := (_from_hand + _from_dir.normalized() * _blade_len * 0.7).distance_to(go[0] + go[1] * _blade_len * 0.7)
		_windup = clampf((far - 0.45) * 0.08, 0.0, far_windup)
	_drag_t = 0.0
	_riposte_this = riposte_ready
	riposte_ready = false
	# Lunge: a combo cut pulls you to what you aim at, a grapple strike to what you hooked;
	# a dash or a slide already carries you.
	_lunge_to = null
	if move == "grapple":
		_lunge_to = _hooked_enemy()
	elif move == "" and lunge:
		_lunge_to = _find_lunge_target()
	_lunge_t = lunge_time if _lunge_to != null else 0.0
	if _lunge_to != null:
		lunged.emit()
	_trail_pts.clear()
	var cam: CameraRig = player.camera
	cam.add_trauma(0.06 if finisher else 0.03)
	if move != "":
		special.emit(move)
	swung.emit(step, _power)
	tell_used(_blade_def(), StringName(move) if move != "" else &"slash")   # (a movement attack: its own action)


## Dive blade-first: the slam, with the blade leading; the hit lands with it (_on_slammed).
func _start_plunge() -> void:
	move = "plunge"
	_steer = false
	_plunging = true
	_swing_t = -1.0
	_hit_list.clear()
	_hits_this = 0
	_power = power()
	_trail_pts.clear()
	player.slam.start()
	player.camera.add_trauma(0.08)
	# Raise it overhead, then drive it point-down for the dive.
	_act([[0.0, _cur_hand(), _cur_dir()], [0.08, PLUNGE_RAISE_POS, PLUNGE_RAISE_DIR], [0.17, PLUNGE_POS, PLUNGE_DIR]],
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
	var drive := PLUNGE_POS + Vector3(0.0, -0.11, -0.12)
	_act([[0.0, PLUNGE_POS, PLUNGE_DIR], [0.05, drive, PLUNGE_DIR], [0.26, drive + Vector3(0.0, 0.02, 0.01), PLUNGE_DIR]],
		Vector3(-5.0, 0.0, 0.0), false, true)
	var at := player.global_position
	# Count once: the dive's fall speed is its speed bonus. Off: the old x2.5 growing with the fall.
	_power = power_at(fall) if count_speed_once else clampf(fall / maxf(player.slam.slam_speed, 1.0), 0.5, 1.5)
	for t: Node in Combat.hittables(get_tree()):
		if not Combat.can_hurt(t) or Combat.surface_distance(t, at) > plunge_radius or not Combat.reaches(at + Vector3.UP * 0.5, t):
			continue
		var hit_at := Combat.closest_point(t, at + Vector3.UP * 0.8)
		var dmg := cut_damage(_power, move_bonus("plunge"))
		Combat.arm(_blade_def())   # (what its cuts are: tags + posture, for enemies on the fight kit)
		var result := Combat.strike(t, &"punch", dmg, hit_at)
		Combat.disarm()
		if result == null:
			continue
		_hits_this += 1
		if result.damage > 0.0:
			player.hit_confirmed.emit(result)
		slashed.emit(result)
		tell_landed(_blade_def(), StringName(move) if move != "" else &"slash", result)
		_log_hit(result)
		_hit_fx(hit_at, true)
		_cut_mark(hit_at, player.camera.global_basis.x, true)   # across your view (you look down on it)
	Fx.shockwave(at + Vector3.UP * 0.05, plunge_radius, glow_color(_power))


func _tick_swing(delta: float) -> void:
	if _swing_t < 0.0:
		return
	if _hold_draw:   # dash cut: blade drawn back while you dash through; released as it ends
		if player.is_dashing() and since_swing < 0.3:
			if dash_cuts_each:
				_sweep(false)   # cuts each body as your path passes it
			return
		_hold_draw = false
		_from_hand = _draw_pos()
		_from_dir = _draw_dir()
		if _hits_this > 0:   # the release: one big hit for everything you went through
			Fx.hitstop(minf(0.05 + 0.025 * _hits_this, 0.16))
			player.camera.add_trauma(minf(0.15 + 0.08 * _hits_this, 0.5))
			_hit_kick += Vector3(0.0, -1.8, -3.0) * hit_kick
	var was := _swing_t
	if _drag_t > 0.0:   # biting through a body: slowed, then it tears free
		_drag_t -= delta
		_swing_t += delta * drag_speed
	else:
		_swing_t += delta
	if _lunge_t > 0.0:
		_lunge_t -= delta
		_lunge_step(delta)
		if quick_cut and _lunge_t > 0.0:   # quick: the blade waits cocked until you arrive, then cuts at once
			_swing_t = minf(_swing_t, _hit_s())
	var s := _hit_s()
	var e := _hit_e()
	if _swing_t >= s and was <= (_swing_len if move == "dash" else e):   # a dash cuts all along its path
		var pending := _sweep(_swing_t >= e)
		# The blade reached the crosshair having cut nothing, with nothing left ahead: a wall?
		if not _clang_checked and move != "dash" and _cut_k() >= _arc_start(_cut()):
			_clang_checked = true
			if _hits_this == 0 and pending == 0 and _clang_check():
				return   # it bounced off: the swing is over
	if _swing_t >= _swing_len:
		_swing_t = -1.0
		_since_end = 0.0


## The best thing to lunge at: alive, in front, within range, closest to your aim.
func _find_lunge_target() -> Node:
	if player == null:
		return null
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var best: Node = null
	var best_dot := lunge_cone
	for t: Node in Combat.enemies(get_tree()):
		if not Combat.is_alive(t):
			continue
		var d := Combat.surface_distance(t, eye)
		if d > lunge_range:
			continue
		var dir := (Combat.center(t) - eye).normalized()
		var dot := dir.dot(fwd)
		if dot > best_dot and Combat.reaches(eye, t):   # (behind a wall: no lunge at it. The ray last: only for a better one)
			best_dot = dot
			best = t
	return best


## Carry the player toward the lunge target (a nudge through physics: walls stop it).
func _lunge_step(delta: float) -> void:
	if _lunge_to == null or not is_instance_valid(_lunge_to) or not Combat.is_alive(_lunge_to):
		_lunge_t = 0.0
		return
	var eye: Vector3 = player.camera.global_position
	if Combat.surface_distance(_lunge_to, eye) <= reach * 0.55:
		_lunge_t = 0.0
		return
	var dir := Combat.closest_point(_lunge_to, eye) - eye
	if player.is_on_floor():
		dir.y = maxf(dir.y, 0.0) * 0.3
	player.move_and_collide(dir.normalized() * lunge_speed * delta)


## The cut: every enemy in the arc and in reach, once per slash; shots in the arc bounce off.
func _sweep(final := false) -> int:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var right := cam.global_basis.x
	var finisher := is_finisher()
	var r := reach + (sweep_reach_bonus if move == "sweep" else 0.0)
	var cone := arc
	var look := fwd
	if move == "sweep":   # round your feet, by where you're heading, not where you look
		cone = sweep_arc
		look = Vector3(fwd.x, 0.0, fwd.z).normalized() if absf(fwd.y) < 0.99 else -player.global_basis.z
	var hooked := _hooked_enemy() if move == "grapple" else null
	var axis := cam.global_basis * _cut_axis(_cut())
	# The blade's angle right now in its cut plane: a target is cut as the blade reaches it
	# (the last call of the hit window takes whatever's left in the arc).
	var fr := _cut_frame(_cut())
	var phi_now := _cut_phi(_cut(), _cut_k())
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
		if in_arc and finisher and finisher_width > 0.0 and absf(to.dot(right)) > finisher_width:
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
			on_path = Combat.surface_distance(t, p) <= dash_slash_width
			if on_path:
				at = Combat.closest_point(t, p)
		if not in_arc and not on_path:
			continue
		_hit_list.append(t)
		var is_strike := hooked != null and t == hooked
		var dmg := cut_damage(_power, move_bonus(move, finisher, is_strike), _riposte_this)
		# On the move, a slash goes straight through a regular enemy: one cut, one kill.
		if one_cut_kills and _power >= one_cut_power and not (t is Fighter and (t as Fighter).def != null and (t as Fighter).def.tier >= FighterDef.Tier.MINI_BOSS):
			var hv: Variant = t.get("health")
			if hv is HealthComponent and (hv as HealthComponent).max_health <= one_cut_health:
				dmg = maxf(dmg, (hv as HealthComponent).health)
		# A slash lands as a punch (things that answer punches tell it from a bullet).
		Combat.arm(_blade_def())
		var result := Combat.strike(t, &"hook" if is_strike else &"punch", dmg, at)
		Combat.disarm()
		if is_strike:
			player.grapple.consume_hook_punch()
		if result == null:
			continue
		_hits_this += 1
		if result.damage > 0.0:
			player.hit_confirmed.emit(result)
		slashed.emit(result)
		tell_landed(_blade_def(), StringName(move) if move != "" else &"slash", result)
		_log_hit(result)
		if passing:   # a quick bite per body as you go through; the big hit lands on the release
			Fx.hitstop(0.025)
			player.camera.add_trauma(0.08)
			Fx.impact(at, glow_color(_power).lightened(0.3), 1.2)
		else:
			_hit_fx(at, finisher or move != "")
			_drag_t = blade_drag
		_cut_mark(at, axis, finisher or move != "")
	if cuts_shots:
		var n := 0
		for proj in Projectile.hostile(get_tree(), eye, reach + 0.5):
			if not proj.parryable():
				continue
			var to := proj.global_position - eye
			if (to.length() < 0.8 or to.normalized().dot(fwd) >= arc):
				proj.parry(_aim_dir(proj.global_position, fwd), deflect_speed_mult, maxf(deflect_damage_mult, 2.0), player)
				n += 1
		if n > 0:
			Fx.hitstop(hitstop)
			deflected.emit(n, false)
			tell_blocked(_blade_def(), &"slash", false)
	return pending


## A sword hit in the recording (what cut, how hard, did it kill).
func _log_hit(r: HitResult) -> void:
	Telemetry.log_event("sword_hit", {"move": move if move != "" else STEP_NAMES[clampi(step, 0, 2)], "steer": _steer,
		"dmg": roundi(r.damage), "kill": r.killed, "power": snappedf(_power, 0.01), "n": _hits_this})


func _hit_fx(at: Vector3, big: bool) -> void:
	var cam: CameraRig = player.camera
	Fx.hitstop((finisher_hitstop if big or _riposte_this else hitstop) * (1.0 + 0.6 * top_heat(_power)))   # top speed lands heavier
	if hit_kick > 0.0:   # the view jolts along the cut, a touch of shake on top
		var u: Vector3 = _cut_frame(_cut())[1] if move != "plunge" else Vector3.UP
		_hit_kick += Vector3(-u.y * 2.0, u.x * 1.6, u.x * 1.4) * hit_kick * (1.5 if big else 1.0)
		cam.add_trauma(0.1 if big else 0.05)
	else:
		cam.add_trauma(0.22 if big else 0.12)
	if big or _power >= 1.5:
		cam.punch_fov(2.0 if big else 1.2)
	var col := glow_color(_power)
	Fx.impact(at, col.lightened(0.3), (1.6 if big else 1.1) * (1.0 + 0.4 * top_heat(_power)))
	if sparks:
		var side := cam.global_basis.x * (1.0 if step % 2 == 0 else -1.0)
		for i in 7:
			var d := (-side * 0.8 + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.9), randf_range(-0.6, 0.6))).normalized()
			Fx.tracer(at, at + d * randf_range(0.35, 0.8) * (1.4 if big else 1.0), Color(1.0, 0.85, 0.45).lerp(col, randf() * 0.6), 0.45, randf_range(0.08, 0.16))


## Nothing was cut: if the blade met a wall, it rings off it.
func _clang_check() -> bool:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * reach * 0.85)
	q.collision_mask = 1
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
	if sparks:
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
	var melee: Melee = player.melee
	if melee != null:
		best_dot = melee.parry_aim_assist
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
	_perfect_ok = _lowered_t >= guard_rearm
	guard_raised.emit()


func _drop_guard() -> void:
	if guarding:
		guarding = false
		_lowered_t = 0.0


## True in the first moments of a fresh guard.
func guard_perfect() -> bool:
	return guarding and _perfect_ok and _guard_t <= guard_perfect_window


func _in_front(dir_to_it: Vector3) -> bool:
	var fwd := -player.camera.global_basis.z
	var a := Vector3(dir_to_it.x, 0.0, dir_to_it.z)
	var b := Vector3(fwd.x, 0.0, fwd.z)
	if a.length() < 0.01 or b.length() < 0.01:
		return true   # straight above / below: the blade covers it
	return a.normalized().dot(b.normalized()) >= guard_cone


func _guard_shots() -> void:
	var cam: CameraRig = player.camera
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var n := 0
	var perfect := guard_perfect()
	var proj_from := Vector3.INF   # (where the last bounced shot came from: the blade turns to it)
	var sent := 0   # (sent back by a perfect guard: a shot that can't be parried is blocked instead)
	var broke := false
	for proj in Projectile.hostile(get_tree(), eye, guard_reach):
		if not proj.blockable():
			continue
		var to := proj.global_position - eye
		if not (to.length() < 0.8 or _in_front(to)):
			continue
		proj_from = proj.global_position
		if perfect and proj.parryable():
			proj.parry(_aim_dir(proj.global_position, fwd), deflect_speed_mult, perfect_damage_mult, player)
			sent += 1
		else:   # (a shot that can't be parried is only ever blocked: it stops on the blade)
			var stop := proj.damage * clampf(guard_block, 0.0, 1.0)
			if stop >= meter:   # this one breaks the guard: it (and the rest) get through
				_break_guard()
				broke = true
				break
			meter -= stop
			_last_stop = maxf(_last_stop, stop)
			if proj.parryable():
				proj.parry(fwd, deflect_speed_mult * 0.7, deflect_damage_mult, player)
			else:
				proj.absorb()
		n += 1
	if n > 0:
		if perfect and sent > 0:
			_perfect_guard()
		elif not broke:   # (a break plays its own knock-away)
			player.camera.add_trauma(0.12)
			_guard_knock(_last_stop, (proj_from - eye) if proj_from != Vector3.INF else Vector3.ZERO)
			block_landed.emit("heavy" if _last_stop >= guard_heavy * guard_block else "shot", meter_left())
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
		_perfect_guard()
		blocked.emit(true)
		tell_blocked(_blade_def(), &"guard", true)
		return 0.0
	var stop := amount * clampf(guard_block, 0.0, 1.0)
	if stop >= meter:   # it breaks: the guard stops what it had left, the rest gets through
		var left := amount - meter
		blocked.emit(false)
		tell_blocked(_blade_def(), &"guard", false)
		_break_guard()
		return left
	meter -= stop
	player.camera.add_trauma(0.2 if amount < guard_heavy else 0.35)
	_guard_knock(stop, -from_dir)
	blocked.emit(false)
	tell_blocked(_blade_def(), &"guard", false)
	block_landed.emit(_block_kind(hit), meter_left())
	return amount - stop


## What a block sounds and kicks like: a blade or fist ("cut"), something big ("heavy"), else a shot.
func _block_kind(hit: HitInfo) -> String:
	if hit.has("melee"):
		return "cut"
	return "heavy" if hit.amount >= guard_heavy else "shot"


## How full the guard meter is (0..1).
func meter_left() -> float:
	return clampf(meter / maxf(guard_meter, 0.01), 0.0, 1.0)


## Back to a full, unbroken guard (you came back: respawn).
func reset_guard() -> void:
	meter = guard_meter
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
	meter = minf(meter, guard_meter)
	if not guarding and _lowered_t >= guard_refill_delay:
		meter = minf(meter + guard_refill * delta, guard_meter)


## The meter ran out: the blade is knocked out wide and low, no guard or slash for a moment.
func _break_guard() -> void:
	meter = 0.0
	guarding = false
	_lowered_t = 0.0
	_broken_t = guard_break_time
	_buffer_t = 0.0
	Fx.hitstop(0.06)
	Fx.shake(0.45)
	player.camera.add_trauma(0.5)
	var p := _guard_pose()
	var out := Vector3(0.62, -0.5, -0.3)
	_act([[0.0, p[0], p[1]], [0.07, out, Vector3(0.45, -0.85, 0.25)], [guard_break_time * 0.75, out + Vector3(0.0, -0.06, 0.04), Vector3(0.5, -0.8, 0.3)], [guard_break_time, _guard_pos() + Vector3(0.05, -0.12, 0.08), REST_DIR]],
		Vector3(3.0, -1.6, -2.4), false, true)
	_pose_i = 0
	guard_broken.emit()


func _perfect_guard() -> void:
	_perfect_ok = false   # one perfect per raise
	riposte_ready = true
	_riposte_t = riposte_window
	_flash = 1.0
	player.healing.give(perfect_heal, "parry")
	meter = minf(meter + perfect_refill, guard_meter)
	Fx.hitstop(0.08)
	Fx.shake(0.3)
	player.camera.punch_fov(-3.0)
	# The flick: the blade snaps out across and up (sending it back), then settles into the guard.
	var p := _guard_pose()
	_act([[0.0, p[0], p[1]], [0.05, FLICK_POS, FLICK_DIR], [0.13, FLICK_POS, FLICK_DIR], [0.27, p[0], p[1]]],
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
	_act([[0.0, was[0], was[1]], [0.04, knocked, tilt], [0.1 + 0.06 * force, now[0], now[1]]],
		Vector3(1.4, side * 0.6, 0.9) * force, false, false)


## Guard poses: [hand offset from the guard spot, blade direction]. Every block moves the blade
## to another one (a hit from above raises it, from low drops it, from a side turns it there).
const GUARD_POSES := [
	[Vector3.ZERO, Vector3(-1.0, 0.22, -0.12)],                # across, a little up (the first one)
	[Vector3(-0.02, 0.05, 0.02), Vector3(-1.0, 0.04, -0.25)],  # higher and flat, tip forward (from above)
	[Vector3(0.02, -0.05, 0.0), Vector3(-1.0, 0.42, -0.05)],   # lower and steeper (from below)
	[Vector3(0.05, -0.02, 0.0), Vector3(-0.85, 0.5, -0.25)],   # hand to the right, blade rising (from the right)
	[Vector3(-0.03, 0.02, 0.0), Vector3(-1.0, -0.08, -0.1)],   # hand in, tip dipping left (from the left)
	[Vector3(0.04, 0.03, 0.01), Vector3(-0.95, 0.32, -0.38)],  # angled, tip pushed out ahead
]
const POSES_ABOVE := [1, 5]
const POSES_BELOW := [2, 4]
const POSES_RIGHT := [3, 5]
const POSES_LEFT := [4, 0]


## A new pose for the next block: one that faces the hit, never the one the blade is in.
func _next_pose(toward: Vector3) -> int:
	var pick: Array = range(GUARD_POSES.size())
	if toward.length() > 0.01:
		var v := player.camera.global_basis.inverse() * toward.normalized()
		if v.y > 0.35:
			pick = POSES_ABOVE
		elif v.y < -0.3:
			pick = POSES_BELOW
		elif v.x > 0.3:
			pick = POSES_RIGHT
		elif v.x < -0.3:
			pick = POSES_LEFT
	pick = pick.filter(func(i: int) -> bool: return i != _pose_i)
	if pick.is_empty():
		pick = range(GUARD_POSES.size()).filter(func(i: int) -> bool: return i != _pose_i)
	return pick.pick_random()


## Where the blade is held in its current guard pose: [hand, blade direction]. Low on the
## meter it trembles (more the emptier it is).
func _guard_pose() -> Array:
	var pose: Array = GUARD_POSES[_pose_i]
	var hand: Vector3 = _guard_pos() + (pose[0] as Vector3)
	var strain := clampf(1.0 - meter_left() / 0.35, 0.0, 1.0)
	if strain > 0.0:
		hand += Vector3(sin(_strain_t * 53.0), cos(_strain_t * 47.0), 0.0) * 0.005 * strain
	return [hand, (pose[1] as Vector3).normalized()]


# ---------------------------------------------------------------- blade actions

## Play a one-off blade action: keys [[seconds, hand, blade direction], ...] (first at 0).
func _act(keys: Array, kick: Vector3, trail_on: bool, recover: bool) -> void:
	_act_keys = keys
	_act_t = 0.0
	_act_kick = kick
	_act_trail = trail_on
	_act_recover = recover
	_trail_pts.clear()


## Hand and blade direction t seconds into the action (eased between keys).
func _act_pose(t: float) -> Array:
	for i in range(1, _act_keys.size()):
		var b: Array = _act_keys[i]
		if t <= float(b[0]) or i == _act_keys.size() - 1:
			var a: Array = _act_keys[i - 1]
			var u := smoothstep(0.0, 1.0, clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0))
			return [(a[1] as Vector3).lerp(b[1], u), (a[2] as Vector3).normalized().lerp((b[2] as Vector3).normalized(), u).normalized()]
	return [_act_keys[0][1], _act_keys[0][2]]


func _cur_hand() -> Vector3:
	return _pose_xf.origin if _pose_xf != Transform3D() else REST_POS


func _cur_dir() -> Vector3:
	return _pose_xf.basis.y if _pose_xf != Transform3D() else REST_DIR


# ---------------------------------------------------------------- model + animation

## A katana-ish blade from boxes: wrapped grip, gold guard, slightly curved steel with a
## glowing edge that heats from cyan to orange with your speed.
func _build_model() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_pivot.visible = false
	add_child(_pivot)
	var parts := SwordModel.build(_pivot, blade_color, edge_color, _blade_len)   # (its look: the same one friends see)
	WeaponModel.mark_view(_pivot)
	_blade_mat = parts["blade"]
	_edge_mat = parts["edge"]
	_blade_len = parts["length"]
	# The slash trail: a ribbon in camera space, rebuilt every frame while it fades.
	_trail_mesh = ImmediateMesh.new()
	_trail_node = MeshInstance3D.new()
	_trail_node.name = "Trail"
	_trail_node.mesh = _trail_mesh
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_node.material_override = SwordModel.trail_material()
	add_child(_trail_node)


## Each cut is the blade swinging flat through one plane around a point in front of your
## right shoulder (camera space: -Z forward, +X right, +Y up). The plane passes through
## the crosshair, so every cut crosses what you aim at; its tilt is the cut's angle.
const ARC_PIVOT := Vector3(0.2, -0.25, -0.35)
const ARC_HAND := 0.25          ## hand this far out from the pivot along the blade
# At rest the blade leans forward up the bottom-right diagonal, clear of the crosshair.
const REST_DIR := Vector3(0.3, 0.6, -0.74)
const REST_POS := Vector3(0.32, -0.38, -0.48)
# At speed it trails low at your side, edge forward, running off the right of the screen.
const CARRY_DIR := Vector3(0.8, 0.12, 0.05)
const CARRY_POS := Vector3(0.26, -0.22, -0.5)
const RECOVER_LIFT := Vector3(0.04, 0.16, 0.06)   ## the way back to rest bows up and in
# Trailing hold: the fist forward at the bottom right, the blade streaming back off the corner
# of the screen, tip behind you. Cuts are led by the fist; the blade trails, then whips through.
const TRAIL_REST_POS := Vector3(0.26, -0.24, -0.5)
const TRAIL_REST_DIR := Vector3(0.85, -0.35, 0.4)
const TRAIL_CARRY_POS := Vector3(0.24, -0.21, -0.47)   # at speed it streams further back
const TRAIL_CARRY_DIR := Vector3(0.7, -0.4, 0.6)
const TRAIL_DRAW_POS := Vector3(0.34, -0.26, -0.38)    # dash cut: cocked back at your right side
const TRAIL_DRAW_DIR := Vector3(0.6, -0.25, 0.76)
const TRAIL_RECOVER_LIFT := Vector3(0.04, -0.06, 0.06) # the way back dips low (the blade turns under)
const TRAIL_RECOVER_DIR := Vector3(0.1, -0.9, -0.3)
# Near grip: the hilt low in the bottom-right corner (where a gun's grip sits), cut off by the edge.
const NEAR_REST_POS := Vector3(0.3, -0.4, -0.36)
const NEAR_REST_DIR := Vector3(0.33, 0.79, -0.51)     # rising up the right side of the view from the corner (clear of the crosshair)
const NEAR_TRAIL_POS := Vector3(0.22, -0.33, -0.4)      # trailing: the fist a little up and in from the corner...
const NEAR_TRAIL_DIR := Vector3(0.92, -0.12, 0.3)       # ...the blade streaming back off the right edge
const NEAR_CARRY_POS := Vector3(0.3, -0.38, -0.32)
const NEAR_CARRY_DIR := Vector3(0.75, -0.15, 0.5)     # at speed: low, streaming back past you
const NEAR_DRAW_POS := Vector3(0.34, -0.34, -0.28)    # dash cut: cocked back at your right side, close
const NEAR_GUARD_POS := Vector3(0.24, -0.2, -0.4)
const NEAR_MID := Vector3(0.05, -0.3, -0.34)          # where the hands pass in a cut (close, low)
const TRAIL_CUTS := [0, 1, 4, 6]   ## the cuts the trailing hold leads with the fist (not the chop, sweep, strike)
# How the view follows each cut: [pitch, yaw, roll] in degrees.
const VIEW_KICK := [Vector3(-0.4, 1.2, 2.6), Vector3(-0.4, -1.2, -2.6), Vector3(-2.2, 0.0, 0.6), Vector3(-1.5, 1.2, 3.5), Vector3(0.0, -1.8, -3.6), Vector3(-1.8, 1.4, 4.0)]
const SWEEP_ANGLE := -4.0   ## the slide sweep: flat...
const SWEEP_DROP := -0.35   ## ...and low, round your feet
# Diving: the blade points down ahead of you.
const PLUNGE_DIR := Vector3(-0.1, -0.85, -0.5)
const PLUNGE_POS := Vector3(0.14, -0.02, -0.5)
# Diving starts with the blade raised overhead...
const PLUNGE_RAISE_POS := Vector3(0.12, 0.12, -0.4)
const PLUNGE_RAISE_DIR := Vector3(0.05, 0.95, 0.3)
# Dash cut: drawn back low at your left hip while you dash, released left to right.
const DRAW_POS := Vector3(-0.1, -0.4, -0.32)
const DRAW_DIR := Vector3(-0.6, -0.2, 0.77)
# Grapple strike: riding the rope in, the blade cocked back over your right shoulder.
const GRAPPLE_POS := Vector3(0.3, 0.06, -0.3)
const GRAPPLE_DIR := Vector3(0.4, 0.6, 0.7)
# Perfect guard flick: the blade snaps out across and up.
const FLICK_POS := Vector3(0.34, -0.08, -0.52)
const FLICK_DIR := Vector3(0.75, 0.45, -0.5)
const GUARD_DIR := Vector3(-1.0, 0.22, -0.12)
const GUARD_POS := Vector3(0.3, -0.17, -0.5)


## Where the dash cut holds the blade while you dash (left hip raised, right side trailing).
func _draw_pos() -> Vector3:
	if grip == 1:
		return NEAR_DRAW_POS
	return TRAIL_DRAW_POS if hold == 1 else DRAW_POS


## Where the guard holds the blade up across your view.
func _guard_pos() -> Vector3:
	return NEAR_GUARD_POS if grip == 1 else GUARD_POS


func _draw_dir() -> Vector3:
	return TRAIL_DRAW_DIR if hold == 1 else DRAW_DIR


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


## Per cut (0 / 1 combo, 2 overhead, 3 slide sweep, 4 dash cut, 5 grapple strike).
const CUT_SIDE := [1.0, -1.0, 1.0, 1.0, -1.0, 1.0]       ## +1 starts on the right, -1 on the left
const CUT_START := [0.45, 0.45, 0.45, 0.55, 0.45, 0.45, 0.45]  ## share of the sweep before the crosshair (+ 6: steered)
const GRAPPLE_ANGLE := 50.0   ## the grapple strike: a heavy diagonal from up on the right


## The cut's plane, set by the cut's forward line f (pivot -> the crosshair, or lower for the
## sweep) and the sideways axis u (the way the blade starts), both in camera space.
func _cut_frame(i: int) -> Array:
	if i == 6:   # steered by a flick: starts opposite the flick, runs along it
		var fs := (Vector3(0.0, cut_height, -1.4) - ARC_PIVOT).normalized()
		var us := _steer_u - fs * _steer_u.dot(fs)
		return [fs, us.normalized() if us.length() > 0.001 else Vector3.RIGHT]
	i = clampi(i, 0, 5)
	var ang := deg_to_rad([cut1_angle, cut2_angle, finisher_angle, SWEEP_ANGLE, 0.0, GRAPPLE_ANGLE][i])
	var side: float = CUT_SIDE[i]
	if i == 4 and hold == 1:   # trailing: the dash cut is drawn from your right side
		side = 1.0
	var height := cut_height + (SWEEP_DROP if i == 3 else 0.0)
	var f := (Vector3(0.0, height, -1.4) - ARC_PIVOT).normalized()
	var u := Vector3(cos(ang) * side, sin(ang), 0.0)
	u = (u - f * u.dot(f)).normalized()
	return [f, u]


## The line a cut draws across the screen (camera space): the cut mark lies along it.
func _cut_axis(i: int) -> Vector3:
	return _cut_frame(i)[1]


func _arc_start(i: int) -> float:
	return CUT_START[clampi(i, 0, 6)]


## The blade's angle in cut `i`'s plane at progress k (0 = pointing at the crosshair line;
## it starts positive, on the u side, and falls). Faster = a wider cut.
func _cut_phi(i: int, k: float) -> float:
	i = clampi(i, 0, 6)
	var sweep := deg_to_rad([cut_arc, cut_arc, finisher_arc, 220.0, 170.0, 170.0, cut_arc][i])
	if swing_style == 1:
		sweep *= 1.0 + 0.25 * speed_swing * _swing_heat
	var start := _arc_start(i)
	return lerpf(sweep * start, -sweep * (1.0 - start), k)


## When the blade starts and stops cutting in this slash (seconds in; quick: at once).
func _hit_s() -> float:
	return (0.012 if quick_cut else hit_start) * (_swing_len / swing_time) + (_windup if quick_cut else 0.0)


func _hit_e() -> float:
	return (minf(hit_end, 0.11) if quick_cut else hit_end) * (_swing_len / swing_time) + (_windup if quick_cut else 0.0)


## How far through its cut the blade is. classic: 0..1, fastest at the start, easing out.
## snap: from -coil (pulled back past the start) to 1, fastest in the middle, as it crosses the crosshair.
func _cut_k() -> float:
	var s := _hit_s()
	var e := _hit_e()
	var k := clampf((_swing_t - s) / maxf(e - s, 0.001), 0.0, 1.0)
	if swing_style == 1 and not quick_cut:   # quick: leaves at full speed, easing out (crosses the crosshair at once)
		return lerpf(-coil, 1.0, k * k * k * (k * (k * 6.0 - 15.0) + 10.0))
	return 1.0 - pow(1.0 - k, 2.2)


## Where the sway wants the blade this frame (camera space): [offset, turn] (HeldMotion's,
## with the sword's knobs). look_rate: rad/s (x = yaw, + turning left; y = pitch, + looking up).
## vel: your velocity in camera space.
func sway_target(look_rate: Vector2, vel: Vector3) -> Array:
	return HeldMotion.sway_target(look_rate, vel, look_lag, move_lean)


## The shared motion with the sword's knobs (the blade's own weight: medium).
func _tick_sway(delta: float) -> void:
	_motion.enabled = sway
	_motion.look_lag = look_lag
	_motion.move_lean = move_lean
	_motion.spring = sway_spring
	_motion.bounce = sway_bounce
	_motion.steps = step_bob
	_motion.breathing = breathing
	_motion.jolts = jolts
	_motion.tick(delta)
	_sway_p = _motion.offset
	_sway_r = _motion.turn


## Where the wind-up ends (the cut starts there): snap pulls back past the start.
func _coil_k() -> float:
	return -coil if swing_style == 1 and not quick_cut else 0.0


## How the view follows a cut: [pitch, yaw, roll] degrees (a steered cut: from its direction).
func _view_kick(cut: int) -> Vector3:
	if cut == 6:
		var u := _steer_u
		return Vector3(-u.y * 2.2, u.x * 1.2, u.x * 2.6)
	var kick: Vector3 = VIEW_KICK[clampi(cut, 0, 5)]
	if cut == 4 and hold == 1:   # the dash cut runs the other way
		kick = Vector3(kick.x, -kick.y, -kick.z)
	return kick


## Hand, blade direction and the way the edge moves, k (0..1, a little past 1 = follow-through)
## along cut `i` (0 / 1 combo, 2 overhead, 3 slide sweep, 4 dash cut).
func _arc_pose(i: int, k: float) -> Array:
	if cut_path == 1 and i in THROUGH_CUTS:
		return _through_pose(i, k)
	var fr := _cut_frame(i)
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	var phi := _cut_phi(i, k)
	if swing_style == 1:   # lie across the view as it crosses the crosshair, not end-on into the screen
		phi -= deg_to_rad(cross_lead)
	var dir := f * cos(phi) + u * sin(phi)
	var motion := f * sin(phi) - u * cos(phi)   # phi falls over the cut
	var pivot := ARC_PIVOT
	if swing_style == 1:   # the hand is carried across the body and pushed out as it cuts
		var travel := hand_travel * (1.0 + 0.6 * speed_swing * _swing_heat)
		pivot += u * travel * (0.5 - clampf(k, -0.2, 1.2)) + f * 0.07 * sin(PI * clampf(k, 0.0, 1.0))
	var hand := pivot + dir * ARC_HAND   # the fist follows the arc...
	if hold == 1 and whip > 0.0 and i in TRAIL_CUTS:
		# ...but the blade trails behind it (back, and behind the way it's going), then whips
		# round to point along the arc just as it reaches the crosshair.
		var trail := (u * 0.85 + Vector3(0.0, -0.35, 0.45)).normalized()   # out low and back, on the side it starts from
		var w := smoothstep(_coil_k(), _arc_start(i) * 0.85, k)
		dir = trail.slerp(dir, 1.0 - whip * (1.0 - w))
	return [hand, dir, motion]


const THROUGH_CUTS := [0, 1, 2, 3, 4, 5, 6]   ## the cuts the hands carry across (all of them)
const THROUGH_MID := Vector3(0.05, -0.2, -0.42)   ## where the hands pass as the blade crosses the crosshair (below it)
const THROUGH_TIP_DEPTH := -0.9                    ## the tip aims along the cut line this far out


## A cut carried by the hands: the handle travels along the cut from the side it starts on,
## through the middle (as the blade crosses the crosshair), out the far side; the hands bow
## out in the middle. The blade aims from the hands at a point running along the cut line
## further out (and a little ahead), so it fans through wider than the hands go.
func _through_pose(i: int, k: float) -> Array:
	var fr := _cut_frame(i)
	var f: Vector3 = fr[0]
	var u: Vector3 = fr[1]
	var start := _arc_start(i)
	var span := hand_sweep * (1.0 + 0.3 * speed_swing * _swing_heat)
	var s := (start - k) * 2.0   # +0.9 at the start, 0 at the crosshair, about -1.1 at the end
	var bow := sin(PI * clampf(k, 0.0, 1.0))
	# An up-down cut comes down a little right of the crosshair, so the blade reads as a diagonal
	# instead of pointing straight into the screen.
	var side := Vector3(0.13, 0.0, 0.0) * absf(u.y)
	var low := cut_height + (SWEEP_DROP if i == 3 else 0.0)   # the slide sweep runs low, round your feet
	# (the hands stay higher than the blade on the sweep, or they'd be off the bottom of the screen)
	var hand := (NEAR_MID if grip == 1 else THROUGH_MID) + side + Vector3(0.0, low - (SWEEP_DROP * (0.8 if grip == 1 else 0.5) if i == 3 else 0.0), 0.0) + u * span * s + f * (0.12 * bow - 0.05)
	# Up-down cuts lead less: with the hands right of the crosshair, a tip far ahead below it
	# would turn the blade flat; leading less keeps it a diagonal crossing the crosshair.
	var lead := tip_lead * (1.0 - 0.8 * absf(u.y))
	var dir := (_through_tip(u, s, span, lead, low, hand) - hand).normalized()
	if hold == 1 and whip > 0.0:   # the blade trails the hands, then whips round to the cut
		var trail := (u * 0.85 + Vector3(0.0, -0.35, 0.45)).normalized()
		var w := smoothstep(_coil_k(), start * 0.85, k)
		dir = trail.slerp(dir, 1.0 - whip * (1.0 - w))
	return [hand, dir, -u]


## Where a through cut's blade points at cut position s (+ the start side, 0 the crosshair, - past it).
func _through_tip(u: Vector3, s: float, span: float, lead: float, low: float, hand: Vector3) -> Vector3:
	# The tip runs along the cut line further out. Away from the crosshair it drops to where it
	# sits level with the hands on screen: a tip twice as far out at the same height looks
	# higher (it points up at the horizon), so the blade would stand up instead of lying across.
	var tip := Vector3(0.0, low, THROUGH_TIP_DEPTH) + u * (span * 2.2 * s - lead)
	# ...and comes in toward the hands' depth: the blade swings out to the side (a tip still
	# far out lines up with your line of sight and the blade vanishes end-on).
	tip.z = lerpf(tip.z, hand.z - 0.1, minf(absf(s), 1.0) * 0.75)
	var level_y := hand.y * tip.z / minf(hand.z, -0.05)
	tip.y = lerpf(tip.y, minf(tip.y, level_y), minf(absf(s), 1.0) * (1.0 - absf(u.y)))
	return tip


## A bright slash line across what the blade cut, along the cut (world-space axis).
func _cut_mark(at: Vector3, axis: Vector3, big: bool) -> void:
	if not cut_marks or axis.length() < 0.01:
		return
	marks_made += 1
	var eye := player.camera.global_position
	var dist := at.distance_to(eye)
	# Just in front of the body; smaller when it's in your face, so it never fills the screen.
	var c := at + (eye - at).normalized() * minf(0.3, maxf(dist - 0.9, 0.0))
	var near := clampf((dist - 0.4) / 1.6, 0.25, 1.0)
	var half := axis.normalized() * (0.95 if big else 0.75) * near
	var col := glow_color()
	Fx.tracer(c - half, c + half, col, (5.0 if big else 4.0) * near, 0.32)
	Fx.tracer(c - half * 0.85, c + half * 0.85, Color(1.0, 1.0, 1.0), 1.5 * near, 0.24)


## The blade's resting pose (camera space), carry = 0 standing .. 1 at speed: [hand, dir, edge way].
## near: from the corner (trailing: streaming back; raised: rising up the right side). far: out in front.
func rest_pose(carry: float) -> Array:
	if grip == 1 and hold == 1:   # near + trailing: the fist low in the corner, the blade streaming back from it
		return [NEAR_TRAIL_POS.lerp(NEAR_CARRY_POS, carry), NEAR_TRAIL_DIR.normalized().lerp(NEAR_CARRY_DIR.normalized(), carry).normalized(),
			Vector3(0.0, 0.1, -1.0)]
	if grip == 1:
		return [NEAR_REST_POS.lerp(NEAR_CARRY_POS, carry), NEAR_REST_DIR.normalized().lerp(NEAR_CARRY_DIR.normalized(), carry).normalized(),
			Vector3(-1.0, 0.2, 0.0).lerp(Vector3(0.0, 0.1, -1.0), carry)]
	if hold == 1:
		return [TRAIL_REST_POS.lerp(TRAIL_CARRY_POS, carry), TRAIL_REST_DIR.normalized().lerp(TRAIL_CARRY_DIR.normalized(), carry).normalized(),
			Vector3(0.0, 0.1, -1.0)]
	return [REST_POS.lerp(CARRY_POS, carry), REST_DIR.normalized().lerp(CARRY_DIR.normalized(), carry).normalized(),
		Vector3(-1.0, 0.2, 0.0).lerp(Vector3(0.0, 0.1, -1.0), carry)]


func _process(delta: float) -> void:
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
	var carry := smoothstep(player.run_speed * 0.95, player.run_speed * 1.7, hs) if carry_pose else 0.0
	var trailing := hold == 1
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
		if _hold_draw:   # dash cut: drawn back at the hip while you dash through
			xf = Transform3D(_blade_basis(_draw_dir(), Vector3(0.0, 0.2, -1.0)), _draw_pos())
			view_want = -kick * 0.35
		elif _swing_t < s:   # wind up from wherever the blade is (rest, or the end of the last cut)
			var k := smoothstep(0.0, 1.0, clampf(_swing_t / maxf(s, 0.001), 0.0, 1.0))
			var go := _arc_pose(cut, _coil_k())
			var tip_now := _from_hand + _from_dir.normalized() * _blade_len
			var tip_go: Vector3 = go[0] + go[1] * _blade_len
			xf = Transform3D(_blade_basis(_from_dir.normalized().lerp(go[1], k), tip_go - tip_now), _from_hand.lerp(go[0], k))
			view_want = -kick * 0.25   # a hint of the wind-up the other way
			cutting = _windup > 0.015   # travelling far and fast to the start: smeared
		else:   # the cut (fast, easing out), then a little follow-through
			var k := _cut_k()
			if _swing_t > e:
				k = 1.0 + (0.12 if swing_style == 1 else 0.07) * sin(clampf((_swing_t - e) / maxf(_swing_len - e, 0.001), 0.0, 1.0) * PI * 0.5)   # follow-through drift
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
		var motion: Vector3 = (a2[0] + a2[1] * _blade_len) - (a[0] + a[1] * _blade_len)
		xf = Transform3D(_blade_basis(a[1], motion if motion.length() > 0.001 else Vector3(-1.0, 0.2, 0.0)), a[0])
		var act_len: float = float(_act_keys.back()[0])
		view_want = _act_kick * clampf(1.0 - _act_t / maxf(act_len, 0.01), 0.0, 1.0)
		cutting = _act_trail and motion.length() > 0.02
		if _act_t >= act_len:
			_act_t = -1.0
			if _act_recover:
				_end_hand = a[0]
				_end_dir = a[1]
				_since_end = 0.0
				_recover_ok = true
	elif _plunging:   # diving blade-first
		xf = Transform3D(_blade_basis(PLUNGE_DIR, Vector3(0.0, -0.4, -1.0)), PLUNGE_POS)
		view_want = Vector3(-1.5, 0.0, 0.0)
	elif _strike_wait > 0.0:   # riding the rope in, blade cocked over your shoulder for the strike
		xf = Transform3D(_blade_basis(GRAPPLE_DIR, Vector3(-0.3, 0.6, -0.7)), GRAPPLE_POS)
		view_want = Vector3(0.8, 0.4, -1.2)
	elif guarding:
		var gp := _guard_pose()
		xf = Transform3D(_blade_basis(gp[1], Vector3(0.0, 0.25, -1.0)), gp[0])
		snappy = _guard_t < 0.12   # snaps up to meet it
	elif _since_end < recover_time and _recover_ok:
		# Back to rest along a bowed arc, the blade turning up through vertical: not a straight slide.
		recovering = true
		var t := smoothstep(0.0, 1.0, _since_end / maxf(recover_time, 0.001))
		var mid := (_end_hand + base_hand) * 0.5 + (TRAIL_RECOVER_LIFT if trailing else RECOVER_LIFT)
		var up := TRAIL_RECOVER_DIR if trailing else Vector3(0.1, 1.0, -0.3)
		if recover_under:   # down out of view, blade hanging, then back up into rest: no reverse sweep across the screen
			mid = Vector3((_end_hand.x + base_hand.x) * 0.5, -0.95, -0.12)
			up = Vector3(0.2, -0.9, 0.3)
		var t2 := minf(t + 0.05, 1.0)
		var dir := _bezier(_end_dir, up, base_dir, t).normalized()
		var dir2 := _bezier(_end_dir, up, base_dir, t2).normalized()
		var hand := _bezier(_end_hand, mid, base_hand, t)
		var motion := (_bezier(_end_hand, mid, base_hand, t2) + dir2 * _blade_len) - (hand + dir * _blade_len)
		xf = Transform3D(_blade_basis(dir, motion if motion.length() > 0.001 else Vector3(-1.0, 0.2, 0.0)), hand)
	# The view follows the cut a little (eases in fast, settles slower).
	var view_amt := deg_to_rad(1.0) * swing_camera * (0.8 + 0.5 * heat() + (0.6 * speed_swing * _swing_heat if swing_style == 1 else 0.0))
	view_want *= view_amt
	_view = _view.lerp(view_want, 1.0 - exp(-(35.0 if view_want != Vector3.ZERO else 9.0) * delta))
	# A hit jolts the view along the cut: in hard, out fast (it holds through the hit-stop).
	_hit_kick *= exp(-14.0 * delta)
	if _hit_kick.length() < 0.01:
		_hit_kick = Vector3.ZERO
	player.camera.melee_view = _view + _hit_kick * deg_to_rad(1.0)
	# The body sinks into the cut (in fast as the blade comes through, back up slower).
	var dip_want := body_dip * (1.0 + 0.5 * _swing_heat) if swinging() and not _hold_draw and _swing_t <= _hit_e() + 0.05 else 0.0
	_dip = lerpf(_dip, dip_want, 1.0 - exp(-(28.0 if dip_want > _dip else 7.0) * delta))
	player.camera.melee_dip = _dip
	# The shared motion (look, steps, breathing, jolts); drop away during a weapon swap.
	_tick_sway(delta)
	if sway:
		var m := sway_in_cut if snappy else 1.0
		xf.basis = Basis.from_euler(_sway_r * m) * xf.basis
		xf.origin += _sway_p * m
	xf.origin += Vector3(0.0, -0.45, 0.1) * (player.arsenal.swap_pose() if player.arsenal != null else 0.0)   # (switching: it drops out of view and the next comes up, like a gun)
	var k_follow := 1.0 - exp(-((130.0 if swing_style == 1 else 70.0) if snappy else (40.0 if recovering else 16.0)) * delta)
	_pose_xf = Transform3D(_pose_xf.basis.slerp(xf.basis, k_follow).orthonormalized(), _pose_xf.origin.lerp(xf.origin, k_follow)) if _pose_xf != Transform3D() else xf
	_pivot.transform = _pose_xf
	# Edge glow: cyan at running speed, heating to orange as your speed climbs; flashes white.
	var heat_v := heat()
	# Something in cutting reach: the edge glints (bright, a touch whiter), so you know a slash lands.
	_glint = move_toward(_glint, 1.0 if _in_reach else 0.0, delta * (14.0 if _in_reach else 6.0))
	var col := glow_color().lerp(Color.WHITE, maxf(_flash, _glint * 0.35))
	_edge_mat.albedo_color = col
	_edge_mat.emission = col
	_edge_mat.emission_energy_multiplier = 0.8 + heat_v * 2.5 + top_heat() * 2.0 + _flash * 3.0 + _glint * 2.0 + (1.0 if guard_perfect() else 0.0)
	_update_trail(delta, cutting, col)


## The trail ribbon: blade samples from 35% to the tip, newest bright, fading with age.
func _update_trail(delta: float, cutting: bool, col: Color) -> void:
	for p: Array in _trail_pts:
		p[2] = float(p[2]) + delta
	var life_t := trail_time * (1.0 + speed_trail * heat())
	_trail_pts = _trail_pts.filter(func(p: Array) -> bool: return float(p[2]) < life_t)
	if trail and cutting:
		var b := _pose_xf.basis
		_trail_pts.append([_pose_xf.origin + b.y * _blade_len * lerpf(0.3, 0.12, clampf(speed_trail * heat(), 0.0, 1.0)), _pose_xf.origin + b.y * _blade_len * 1.02, 0.0])
	SwordModel.draw_trail(_trail_mesh, _trail_pts, life_t, col, 0.75 if _power < 1.5 else 0.9)   # (the same arc friends see)


## The Lab's line over the sword's knobs: slashes (a combo, the last the finisher) to take out a player.
func lab_readout() -> String:
	var parts: Array[String] = []
	for speed: Array in [["standing", still_mult], ["running", 1.0], ["dash speed", max_mult]]:
		var hp := TimeToKill.health()
		var dealt := 0.0
		var t := 0.0
		var n := 0
		while dealt < hp and n < 50:
			var fin := (n % combo_hits) == combo_hits - 1
			dealt += cut_damage(float(speed[1]), finisher_mult if fin else 1.0)
			n += 1
			if dealt < hp:
				t += swing_time * (finisher_time_mult if fin else 1.0)
		parts.append("%s %d: %d slashes, %.2f s" % [speed[0], roundi(cut_damage(float(speed[1]), 1.0)), n, t + hit_start])
	return "Takes out a %d-health player:  %s" % [roundi(TimeToKill.health()), "  ·  ".join(parts)]


## The blade's WeaponDef (its hit tags and posture push): the first one it works, or null.
func _blade_def() -> WeaponDef:
	for d in Weapons.LIST:
		if works(d):
			return d
	return null


## How far a slash reaches (enemies reading you see a swing coming from this far).
func reach_of(_d: WeaponDef) -> float:
	return reach


## A raised guard slows you (guard_move_mult).
func move_mult() -> float:
	return guard_move_mult if guarding else 1.0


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

## Its crosshair: a dot and two arcs (the cut) that open out and heat from white to the blade's
## hot colour as your speed climbs; combo pips under it; a bar across while guarding (bright in
## the perfect window); "riposte" when one is ready; corner brackets on what a slash would lunge at.
func draw_crosshair(hud: Hud, c: Vector2, outline: Color) -> bool:
	var hv := heat()
	var col := glow_color()
	var white := Color(1, 1, 1, 0.95)
	UiStyle.dot(hud, c, 3.0, outline)
	UiStyle.dot(hud, c, 1.8, white)
	var r := 13.0 + hv * 7.0 + top_heat() * 4.0
	var w := 2.0 + hv * 1.5 + top_heat()
	var span := deg_to_rad(38.0)
	var arc_col := white.lerp(col, 0.35 + hv * 0.65)
	for side: float in [0.0, PI]:
		hud.draw_arc(c, r, side - span, side + span, 16, outline, w + 2.5)
		hud.draw_arc(c, r, side - span, side + span, 16, arc_col, w)
	if combo_hits > 1 and since_swing < swing_time * finisher_time_mult + combo_window:
		for i in combo_hits:
			var p := c + Vector2((float(i) - float(combo_hits - 1) * 0.5) * 9.0, r + 10.0)
			UiStyle.dot(hud, p, 3.2, outline)
			UiStyle.dot(hud, p, 2.0, col if i <= step else Color(1, 1, 1, 0.25))
	if guarding:
		var perfect := guard_perfect()
		var gy := c.y - r - 8.0
		var gc := Color(0.6, 1.0, 1.0) if perfect else Color(1, 1, 1, 0.75)
		hud.draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), outline, 6.5 if perfect else 4.5)
		hud.draw_line(Vector2(c.x - 26.0, gy), Vector2(c.x + 26.0, gy), gc, 3.5 if perfect else 2.0)
	if riposte_ready:
		var font := hud.get_theme_default_font()
		var word := "riposte"
		var ww := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at := c + Vector2(-ww * 0.5, r + 34.0)
		hud.draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, outline)
		hud.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 1.0, 1.0))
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
func draw_meter(hud: Hud, c: Vector2, outline: Color) -> void:
	var left := meter_left()
	if not (guarding or left < 0.999 or guard_broken_now()):
		return
	var span := deg_to_rad(110.0)
	var from := PI * 0.5 + span * 0.5   # (centred under the crosshair, filling from the left)
	var gc := Color(0.45, 0.9, 1.0).lerp(Color(1.0, 0.75, 0.3), clampf(1.0 - left / 0.6, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), clampf(1.0 - left / 0.3, 0.0, 1.0))
	var a := 0.9 if guarding else 0.5
	hud.draw_arc(c, 30.0, from, from - span, 32, Color(outline, 0.6), 6.0)
	if guard_broken_now():
		hud.draw_arc(c, 30.0, from, from - span, 32, Color(1.0, 0.2, 0.15, 0.5 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))), 3.5)
	elif left > 0.0:
		hud.draw_arc(c, 30.0, from, from - span * left, 32, Color(gc, a), 3.5)


## The speed lines in the blade's colour for the damage your speed gives right now (orange =
## double, gold = top).
func speed_tint() -> Color:
	return Color.WHITE.lerp(hot_color, heat()).lerp(top_color, top_heat())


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
	return enabled and sword_only
