class_name Grapple
extends Ability
## Your grappling hook (hold Q). It flies out to whatever is under the crosshair (walls, towers, ramps, and enemies: a gap
## closer), then pulls you all the way there: nothing but you ends it early (or being truly stuck, stuck_time, or what it holds
## being gone). Round a ledge's rim it takes you up and over. Hold back (S) and the rope stops shortening: you swing round the
## hook point.
##   let go of Q  -> release, keep all your speed (hold_to_hang off: tap it again)
##   jump         -> release with an upward kick
##   dash         -> a rope dash along the swing (rope_dash; off: cancel)
##   slam         -> let go and dive (rope_slam keeps half the swing)
## This script is the hook itself: your key, the throw, the catch, letting go, friends on the rope (online), and every setting.
## Its helpers: GrappleAim finds what it would catch, RopePull moves you on the rope, HookGear (the chain and claw) and
## HookRope (the plain rope) draw it.

signal fired
signal attached(distance: float)
signal released
signal ended(why: StringName)   ## the rope came off you, and why: arrived / you (your key, a jump, a slam...) / stuck / timeout / gone (what it held is gone) / stopped (staggered, down, the 3-2-1) / respawn
signal parried   ## an enemy knocked the hook away (FighterGuard.parry_hook): it comes back, you keep your speed
signal missed   ## a hook came back with nothing (recording: how often you miss)
signal slingshot_fired(boost: float)   ## let go at the sweet spot: a burst of speed

@export_group("Hook")
@export var enabled := true   ## you have the grappling hook (hold Q)
@export var grapple_range := 42.0   ## how far the hook reaches, in metres
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var min_range := 0.0   ## aiming at something closer than this (metres) and the hook does not shoot at all: no throw, no miss (0 = it always shoots). More = no hooking what is right in front of you
@export var hook_speed := 140.0          ## how fast the hook flies out, in m/s
@export var cooldown := 0.45   ## seconds before you can hook again after letting go
@export var hold_to_hang := true         ## hold the key to stay on the rope (off: tap to hook, tap again to let go)
@export var show_ring := false           ## an amber ring on the crosshair when something is in hook range

@export_group("Aim help")
@export var enemy_first := true          ## an enemy near your crosshair always wins: the hook goes to it, even with a wall, the floor or a ledge right under the crosshair (off: an enemy has to be under the crosshair, or nearer it than the rest)
@export_range(0.0, 25.0, 0.5) var enemy_first_deg := 8.0   ## how near your crosshair (degrees) an enemy has to be to win like that. More = you catch enemies from further off, but a wall next to an enemy is harder to hook; less = you have to aim closer to it
@export_range(0.0, 20.0) var aim_assist_deg := 4.0   ## when your crosshair is just off something, the hook still finds it this many degrees away (0 = only exactly what you aim at). More = more forgiving, less = more exact
@export var ledge_pick := true           ## the hook prefers ledge tops and enemies near your crosshair over plain wall or floor, and catches a ledge you aimed just past even if something far behind it was under the crosshair (off: whatever is nearest the crosshair)
@export_range(0.0, 0.4) var press_buffer := 0.15   ## press the hook while nothing is in reach and it waits this many seconds, firing the moment something is (0 = a press with nothing in reach is a miss). Pressed before it's ready (the last one still flying back, or cooling down), it always waits until it is
@export_range(0.0, 1.2) var snag_distance := 0.6   ## a hook that missed still catches any edge or wall it flies within this many metres of (0 = a miss always comes back)

## How much the hook prefers ledge tops and enemies over plain wall near your crosshair. They count
## as this share of their real distance from it (0.5 = as if half as far). Less = it grabs ledges
## and enemies from further off; 1 = no preference.
@export_range(0.1, 1.0) var ledge_weight := 0.5
## How far below a walkable top (metres) a wall hit still counts as that ledge, so aiming a bit
## low on a wall still hooks the top. More = it pulls you up onto ledges from lower aims.
@export var ledge_up := 1.2
## How far in from the rim (metres) the hook catches a ledge top. More = you land further onto it.
@export var ledge_in := 0.3
## A ledge wins over what's right under your crosshair when the ledge is nearer than this share
## of that thing's distance. More = ledges win more often; 0 = never over what you aim at.
@export_range(0.0, 1.0) var near_ledge := 0.5

@export_group("Reel")
@export var yank := 11.0                 ## the instant the hook catches, it pulls you toward it at this speed (m/s) (0 = only the gradual pull)
@export var pull_accel := 60.0           ## how quickly the pull gets you up to Max Pull Speed (m/s more, each second). More = you shoot off at once; less = a heavier start
@export var max_speed := 50.0   ## the fastest the pull makes you go, in m/s. Going faster than this already when you hook: you keep that speed
@export_range(0.0, 1.0) var gravity_scale := 0.55   ## how much gravity pulls on you while reeling in (0.55 = 55%)
@export var pull_steer := 10.0           ## how much your movement keys can nudge you while the hook pulls you in. 0 = straight to the hook. Swinging has its own: Swing Steering
@export var release_distance := 2.2      ## you have arrived when you get this close (metres) to the hook point: the rope lets go. (A ledge top you come up to from below: the moment you are over its rim)
@export var release_on_touch := true     ## touching what you hooked, near the hook point, counts as arriving too: hooking the underside of something above you, your head hits it before you get that close (off: you stay pressed against it until Let Go When Stuck lets go)
@export_range(0.0, 3.0, 0.05, "suffix:s") var stuck_time := 0.5   ## something in the way and the pull gets you no nearer for this many seconds: the rope lets go. More = it keeps trying longer; 0 = it never lets go by itself
@export var jump_release_up := 7.0       ## jumping off the rope gives you at least this much upward speed (m/s)

@export_group("Swing")
@export var swing_mode := true           ## hold back (S) on the rope and it stops shortening: you swing. Let go of S and it pulls you in again (off: it always pulls)
@export var swing_gravity := 1.0         ## how strongly gravity drives the swing (1 = normal)
@export_range(0.0, 100.0, 1.0, "or_greater") var swing_steer := 10.0   ## how much your movement keys push you while you swing. More = you build up and bend the swing yourself, 0 = the keys do nothing and you only hang and swing
@export var swing_timeout := false       ## swinging, the rope lets go by itself after a while (off: it holds until you let go)
@export var max_swing_time := 6.0        ## with the timeout on: seconds of swinging before it lets go

@export_group("Arrival")
@export_range(0.0, 1.0, 0.01, "or_greater") var arrive_keep := 1.0   ## reaching the hook point (a wall, a ledge, a ceiling), you keep this much of your speed: 1 = all of it, 0.5 = half, 0 = you stop there. At a wall or a ledge you still get the little hop up of Ledge Hop Speed, at 0 too. Enemies have their own: Speed Kept At Enemy
@export var ledge_pop := 7.0             ## reaching the hook point on any wall (halfway up a tall one too) or at a ledge kicks you up at least this fast (m/s), so you clear an edge and don't stop dead (kept so, 2026-12-23). Not at a ceiling, an enemy or a point well below you. 0 = no hop
@export_range(0.0, 1.0) var enemy_arrive_keep := 0.25   ## reaching a hooked enemy, you keep this much of your speed (0.25 = 25%) so you stop in punch range instead of flying past
@export var enemy_release_distance := 1.3   ## when you hook an enemy, the rope brings you this close (metres): punch range. It lets go about 1.2 m from its body in any case, so lower than that changes almost nothing

@export_group("Look")
@export var chain_hook := true           ## on: a launcher comes up at the bottom left and shoots a steel claw on an iron chain. Off: the old yellow rope and orange ball. Only the look
@export_range(0.2, 3.0, 0.05) var chain_size := 1.0      ## how thick the chain is. 1 = normal, 2 = twice as thick
@export_range(0.2, 3.0, 0.05) var claw_size := 0.5       ## how big the claw is. 0.5 = about 1 metre long, 1 = nearly 2 metres. More = easier to see from far, and more in your face when you arrive
@export_range(0.0, 2.0, 0.05) var launcher_size := 1.0   ## how big the launcher in your left hand is. 0 = no launcher on screen, the chain starts there anyway
@export_range(0.0, 1.0, 0.05) var launcher_smoke := 1.0  ## how much smoke and sparks come off the launcher while it pulls you. 0 = none

@export_group("Feel")
@export var living_rope := true          ## the rope or chain flies out in a wave, snaps tight with a twang, shivers when pulled and sags when slack (off: a straight line)
@export var rope_color := Color(1.0, 0.85, 0.3):   ## the colour of the rope and the hook
	set(v):
		rope_color = v
		HookRope.MATERIAL.set(&"albedo_color", v)   # (the one shared file)
@export var hook_ring_color := Color(1.0, 0.75, 0.25)   ## the colour of the ring round the crosshair when the hook can catch something (Show Range Ring), and of the dot where it would catch (Show Catch Dot)
@export var slingshot := true            ## let go at the sweet spot (the bottom of a swing, or just before you arrive) for a burst of speed; the closer you are, the bigger the burst
@export_range(0.0, 1.0) var slingshot_boost := 0.3   ## the most extra speed the slingshot adds (0.3 = 30% more)
@export var slingshot_up := 2.5          ## the most upward speed the slingshot adds, in m/s
@export var catch_cue := true            ## a very faint dot shows where the hook would catch (only when something is in range)

@export_group("Flow")
@export var refund_on_release := true    ## coming off the rope (after a moment on it) gives back your air jump, double jump and one dash, so you're never stranded
@export var kill_resets := true          ## a kill makes the hook ready again right away
@export var rope_dash := true            ## dash while on the rope for a burst along the swing (toward where you look); the rope stays on
@export var rope_dash_speed := 14.0   ## how fast the rope dash pushes you, in m/s
@export var slide_hook := 1.2            ## hooking out of a slide multiplies your speed by this (1.2 = 20% faster; 1 = no bonus)
@export var rope_slam := true            ## slam off the rope to keep half your swing speed and dive down harder (bigger shockwave)
@export var rope_to_wall := true         ## letting go of the rope gives you a fresh wall-run

@export_group("Hook punch")
@export var hook_punch := true           ## punch an enemy you've hooked (on the rope or just arrived) for a big hit
@export var hook_punch_mult := 3.0       ## hook punch damage compared with a normal punch (3 = triple)
@export var hook_punch_window := 0.6     ## seconds after you arrive during which a punch still counts as a hook punch, and a sword slash as a grapple strike
@export var hook_stagger_player := 0.6   ## online: a hook punch on another player staggers them this many seconds (they can't move, shoot or use moves; looking still works). 0 = no stagger

@export_group("Friends")
# Online, your hook catches friends too. What happens depends on what they're doing: in the
# air = you catch them (they fly to you); down in a fight = you drag them to you; standing
# while you stand = you yank them off their feet to you; standing while you're in the air =
# they're your anchor (swing or zip to them); running fast = they tow you. Dash while one
# hangs on your rope to fling them. They can always jump or dash to break free.
@export var friend_hook := true          ## online: your hook catches friends (off: it goes through them)
@export var friend_pull_speed := 16.0    ## how fast a friend you catch or yank flies to you (m/s). More = snappier, less = floatier
@export var friend_yank_hop := 5.0       ## yanking a friend off the ground lifts them this fast (m/s) so they come off their feet
@export var friend_drag_speed := 6.0     ## how fast a friend who's down is dragged to you along the ground (m/s)
@export var friend_arrive := 1.8         ## a friend you pull in stops this far from you (metres) and the rope lets go
@export var friend_haul_time := 3.0      ## the rope lets go of a friend you're pulling after this many seconds, wherever they are
@export var friend_tow_speed := 7.0      ## a friend running faster than this (m/s, you run 9.5) tows you instead of being your anchor
@export var friend_tow_grip := 3.0       ## how quickly a friend's tow brings you up to their speed. More = a hard tug, less = a stretchy rope
@export var friend_tow_build := 1.2      ## seconds on a tow before letting go gives the full boost
@export_range(0.0, 1.0) var friend_tow_boost := 0.35   ## letting go of a built-up tow sends you off this much faster than you were going (0.35 = 35%)
@export var fling_speed := 20.0          ## dash while a friend hangs on your rope: they're thrown where you look at this speed (m/s)
@export var fling_up := 6.0              ## ...and at least this fast upward (m/s)

enum { IDLE, FLYING, HOOKED, RETRACTING }

const FRIEND_COMES := ["catch", "yank", "drag"]   ## friend_mode: your rope moves them, not you
const FRIEND_STAYS := ["anchor", "tow"]   ## friend_mode: your rope moves you

# The hook now
var state := IDLE
var anchor := Vector3.ZERO   ## where it's headed, or holds
var normal := Vector3.UP   ## the way off the surface there
var rim_out := Vector3.ZERO   ## a ledge top caught over its wall: the way out from that wall (flat); ZERO = nothing to get over
var target: Node3D   ## the moving thing it holds or flies at (an enemy, a friend, a platform): the anchor rides along
var caught: Node3D   ## what it flies at or holds, moving or not (the look: what the claw bites)
var friend_mode := ""   ## on the rope to a friend: one of FRIEND_STAYS or FRIEND_COMES; "" = not a friend

# For the HUD
var aim_hit := false   ## something hookable under the crosshair
var aim_point := Vector3.ZERO   ## where the hook would catch, valid while aim_hit

# What has happened so far (recordings, tests)
var shots := 0   ## hooks thrown (shots against catches = how often you miss)
var misses := 0   ## hooks that came back with nothing
var slingshots := 0   ## releases at the sweet spot
var rope_dashes := 0
var flings := 0   ## friends thrown off your rope
var last_catch := ""   ## how the last hook caught: aim (dead on), enemy (near the crosshair: enemy_first), assist (near the crosshair), ledge (a ledge top), snag (a miss caught an edge), buffer (a press that waited), parried
var last_end := &""   ## why the last rope came off (see ended)

# Its helpers
var aiming: GrappleAim
var pull: RopePull
var gear: HookGear   ## how it looks with Chain Hook on
var old_rope: HookRope   ## how it looks with it off

var _on_body := false   ## it flies at or holds a body (caught). A switch of its own, because a freed body looks just like null
var _aim := {}   ## the last look for what's in reach
var _local := Vector3.ZERO   ## the anchor in target's space
var _missed := false   ## this throw had nothing to go for: it flies out and comes back
var _head := Vector3.ZERO   ## the hook itself, flying or coming back
var _head_was := Vector3.ZERO   ## ...and a step ago (drawn in between: seen_end)
var _cd := 0.0
var _roped := false   ## on your own rope this step (pulling a friend in moves them, not you): it moves you (drive)

# The key
var _after_dash := false   ## pressed in a dash that lets you do nothing else: it goes as the dash ends
var _buffer_t := -1.0   ## a press is waiting (seconds left), -1 = none
var _buffered := false   ## this throw came from a waiting press

# The hook punch
var _punch_target: Node3D   ## the enemy you hooked: a punch on it is a hook punch
var _punch_pal: RemotePlayer   ## online: the player your rope is on (or just was, up close): a punch on them is one too
var _punch_t := 0.0   ## seconds left for it after arriving

# A friend on the rope (online)
var _haul_t := 0.0   ## seconds pulling them in
var _tow_t := 0.0   ## seconds being towed
var _pal_id := 0   ## their peer id, kept to tell their game when it lets go


func _init() -> void:
	id = &"grapple"
	lab_section = "Grapple"
	lab_tab = "Movement"
	phase = Phase.LATE   # (last of the LATE moves: after a dash decided what it does with the rope)


func setup() -> void:
	aiming = GrappleAim.new(self)
	pull = RopePull.new(self)
	old_rope = HookRope.make(self)
	add_child(old_rope)
	gear = HookGear.make(self)
	player.camera.add_child(gear)   # (the launcher hangs under your camera)
	fired.connect(func() -> void: net_event.emit("hook_fire", []))
	attached.connect(func(_d: float) -> void: net_event.emit("hook_hit", []))
	_bind_sounds()
	fired.connect(func() -> void: player.did.emit(&"hook_fired"))
	attached.connect(func(_d: float) -> void: player.did.emit(&"hooked"))
	slingshot_fired.connect(func(_b: float) -> void: player.did.emit(&"slingshot"))
	player.hit_confirmed.connect(func(r: HitResult) -> void:
		if kill_resets and r.killed:
			_cd = 0.0)


#region As one of your moves (Ability)

## Out, on or coming back.
func active() -> bool:
	return is_busy()


## The rope never stops other moves: a dash on it is a rope dash, a slam lets go and dives.
func blocks_others() -> bool:
	return false


## Last of the LATE moves (a dash has had its say: a rope dash, a fling, or letting go): are
## you on your rope this step, and does a jump let go of it with a kick.
func try_start(_on_floor: bool, _hvel: Vector3, _wish: Vector3) -> void:
	_roped = carries_you()   # (it holds for the rest of the step: the step a jump lets go, the rope still has its last say on your speed)
	if _roped and Input.is_action_just_pressed("jump"):
		jump_release()
		player.use_jump_press()   # that press was the rope jump, not your saved one


func drives() -> bool:
	return _roped


## On the rope it moves you instead of running and air control: the pull, the swing.
func drive(delta: float, _hvel: Vector3, wish: Vector3) -> Vector3:
	player.stay_airborne(0.05)   # being reeled in counts as airborne (no ground friction)
	var over := pull.step(delta, wish)
	if over != &"":
		if over == &"arrived" and pulled_to_enemy():
			_punch_t = hook_punch_window
		release(false, over)
	return Vector3(player.velocity.x, 0.0, player.velocity.z)


## A launch (a jump pad, a knockback) or another move taking over doesn't cut the rope (the
## moves that let go say so: a dash, a slam, a climb).
func give_way() -> void:
	_roped = false


## Your hands are off now, so it couldn't fly back: you let go, and it's away at once.
func stop() -> void:
	release(false, &"stopped")
	_put_away()


## A respawn: no rope from before you died, no claw flying in from there, and the hook is ready.
func reset() -> void:
	var was_on := state == HOOKED
	if hauling():
		Net.rope.stop_haul(_pal_id)
	elif was_on:
		_refund()
	_put_away()
	_cd = 0.0
	if was_on:
		last_end = &"respawn"
		ended.emit(last_end)


## Nothing of it is left: no claw in the air, no press still waiting to be thrown, no hook punch.
func _put_away() -> void:
	_roped = false
	_after_dash = false
	_buffer_t = -1.0
	state = IDLE
	target = null
	caught = null
	_on_body = false
	friend_mode = ""
	consume_hook_punch()
	gear.vanish()
	old_rope.vanish()


## After your step, right after you moved: your key, the hook flying out, catching, holding or coming back, the rope's look.
func after_step(delta: float) -> void:
	_head_was = _head
	_cd = maxf(_cd - delta, 0.0)
	_punch_t = maxf(_punch_t - delta, 0.0)
	var pressed := _key_pressed()
	_look(pressed or _buffer_t >= 0.0)
	if enabled:
		_use_key(pressed)
	_tick_buffer(delta)
	match state:
		FLYING:
			_fly(delta)
		RETRACTING:
			_come_back(delta)
		HOOKED:
			_hold_on(delta)
	old_rope.draw(delta)


func state_flags() -> int:
	return PlayerState.ON_ROPE if is_pulling() else 0

#endregion


#region Your key

## The key went down (with Nothing Else While Dashing: as the dash ends, unless you let go before, when you hang by holding).
func _key_pressed() -> bool:
	var pressed := Input.is_action_just_pressed("grapple")
	if player.dash.stops_all():
		_after_dash = _after_dash or pressed
		return false
	if _after_dash:
		_after_dash = false
		return pressed or not hold_to_hang or Input.is_action_pressed("grapple")
	return pressed


## What's in reach now (~70 us of rays). For the HUD's ring and dot every 2nd tick is enough; a press, or one waiting to be
## thrown, always looks again.
func _look(pressing: bool) -> void:
	if state != IDLE or not enabled or not (pressing or show_ring or catch_cue):
		_aim = {}
		aiming.too_close = false
	elif pressing or Engine.get_physics_frames() % 2 == 0:
		_aim = aiming.find()
	aim_hit = not _aim.is_empty() and not aiming.would_parry(_aim["collider"])
	if aim_hit:
		aim_point = _aim["position"]


func _use_key(pressed: bool) -> void:
	if pressed and Screens.game_has_mouse():   # (not while a page has the mouse: the Codex)
		if state == IDLE or state == RETRACTING:
			press(_aim)
		elif not hold_to_hang:
			release(true)
	elif hold_to_hang and not Input.is_action_pressed("grapple"):
		if state == FLYING or state == HOOKED:
			release(true)
		elif _buffer_t >= 0.0:   # let go while it waited: a quick tap with nothing in reach is a plain miss
			_buffer_t = -1.0
			if _ready_to_fire() and not aiming.too_close:
				_throw({})


## The hook key went down. Something in reach: thrown at once. Nothing yet: the press waits press_buffer seconds and throws
## the moment there is, so a press a hair early (flying toward an edge) still catches. The last one still on its way back, or
## cooling down: the press waits for that first.
## `aim` = what's in reach (GrappleAim.find).
func press(aim: Dictionary = {}) -> bool:
	if not enabled or state == FLYING or state == HOOKED or aiming.too_close:
		return false
	var can_throw := _ready_to_fire()
	if can_throw and not aim.is_empty():
		_throw(aim)
		return true
	if can_throw and press_buffer <= 0.0:
		_throw({})
		return true
	_buffer_t = press_buffer
	return false


## A waiting press: throw at the first thing in reach, or (time up) throw the miss after all. Its time only runs once the last
## hook is back and cooled down.
func _tick_buffer(delta: float) -> void:
	if _buffer_t < 0.0:
		return
	if state == FLYING or state == HOOKED or not enabled:
		_buffer_t = -1.0
		return
	if state == RETRACTING or _cd > 0.0:
		return
	if _ready_to_fire() and not _aim.is_empty():
		_buffer_t = -1.0
		_buffered = true
		_throw(_aim)
		return
	_buffer_t -= delta
	if _buffer_t < 0.0 and _ready_to_fire() and not aiming.too_close:
		_throw({})


func _ready_to_fire() -> bool:
	return enabled and state == IDLE and _cd <= 0.0 and not player.mantle.active() and not player.dash.stops_all()

#endregion


#region The throw and the catch

## Shoot the hook right now at what's under (or near) the crosshair, or a miss that flies out
## (and may still snag an edge on the way). False if it can't be thrown yet.
func fire() -> bool:
	if not _ready_to_fire():
		return false
	var hit := aiming.find()
	if aiming.too_close:
		return false
	_throw(hit)
	return true


## Throw the hook at `hit` (what GrappleAim.find() found), or with {} a miss straight ahead.
func _throw(hit: Dictionary) -> void:
	_head = hand()
	_head_was = _head
	caught = null
	_on_body = false
	target = null
	shots += 1
	last_catch = ""
	_missed = hit.is_empty()
	if _missed:
		var cam := player.camera.global_transform
		anchor = cam.origin - cam.basis.z * grapple_range
		normal = Vector3.BACK
		state = FLYING
	else:
		_aim_at(hit)
		last_catch = "buffer" if _buffered else str(hit.get("how", "aim"))
	_buffered = false
	old_rope.thrown(_head.distance_to(anchor))
	fired.emit()


## Head for this catch point (the hook is out and flying).
func _aim_at(hit: Dictionary) -> void:
	anchor = hit["position"]
	normal = hit["normal"]
	rim_out = hit.get("out", Vector3.ZERO)
	var col := hit["collider"] as Node3D
	caught = col
	_on_body = col != null
	if col is CharacterBody3D or col is RigidBody3D or col is AnimatableBody3D:
		target = col
		_local = col.global_transform.affine_inverse() * anchor
	state = FLYING
	_missed = false
	pull.length = 0.0   # (nothing holds yet)


func _fly(delta: float) -> void:
	if _body_gone():
		release(false, &"gone")
		return
	var to := anchor - _head
	var reach := hook_speed * delta
	if to.length() <= reach:
		if not _knocked_away():
			_attach()
		return
	var from := _head
	_head += to.normalized() * reach
	if _missed:   # does it brush an edge?
		var hit := aiming.snag(from, _head, anchor)
		if not hit.is_empty():
			_aim_at(hit)
			_head = from + (_head - from) * float(hit["frac"])
			old_rope.thrown(_head.distance_to(anchor))
			last_catch = "snag"


func _come_back(delta: float) -> void:
	var back := hand() - _head
	var reach := hook_speed * 1.5 * delta
	if back.length() <= reach:
		state = IDLE
	else:
		_head += back.normalized() * reach


# It got to an enemy that knocks it away: it comes straight back, and you can throw it again.
func _knocked_away() -> bool:
	if _missed or not is_instance_valid(caught):
		return false
	var f := GrappleAim.fighter_of(caught)
	if f == null or not f.guard.parry_hook(anchor):
		return false
	_head = anchor
	target = null
	_punch_target = null
	caught = null
	_on_body = false
	state = RETRACTING
	_cd = cooldown * 0.5
	last_catch = "parried"
	player.camera.add_trauma(0.12)
	parried.emit()
	return true


## The hook got to its end: it holds, or a miss has nothing to hold and comes back.
func _attach() -> void:
	_head = anchor
	if _missed:
		state = RETRACTING
		_cd = cooldown * 0.5
		misses += 1
		missed.emit()
		return
	state = HOOKED
	pull.start()
	_punch_target = target if target != null and target.is_in_group("enemies") else null
	_punch_t = 0.0
	_take_friend(hooked_friend())
	old_rope.twang()
	if hauling():   # a friend comes to you: their game pulls them (NetRope), you stay as you were
		Net.rope.start_haul(_pal_id, friend_mode)
		player.camera.add_trauma(0.1)
		attached.emit(pull.length)
		return
	player.slam.stop()
	if player.sliding and slide_hook > 1.0:   # out of a slide: the ground speed carries into the swing
		player.velocity.x *= slide_hook
		player.velocity.z *= slide_hook
	player.slide.stop()
	player.move_feel.play(&"hook")
	if yank > 0.0:   # the catch yanks you: a burst toward the hook, on top of your momentum
		player.velocity += (anchor - body_point()).normalized() * yank
	attached.emit(pull.length)


## What it flies at or holds isn't there any more: an enemy whose body is cleared away, cover that broke.
func _body_gone() -> bool:
	if not _on_body:
		return false
	return not is_instance_valid(caught) or not caught.is_inside_tree() or (caught is ArenaPiece and not caught.visible)


## Holding: the hook point goes where the thing it holds goes. Nothing left to hold: it lets go.
func _hold_on(delta: float) -> void:
	if _body_gone():
		release(false, &"gone")
		return
	if target != null:
		if friend_mode == "" or (hooked_friend() != null and hooked_friend().visible):
			anchor = target.global_transform * _local
			if friend_mode != "":
				_tick_friend(delta)
		else:
			release(false, &"gone")

#endregion


#region On the rope

## The hook holds something: also while you swing, and (online) while you pull a friend in.
func is_pulling() -> bool:
	return state == HOOKED


## The rope moves you: it holds, and not a friend you're pulling in.
func carries_you() -> bool:
	return state == HOOKED and not hauling()


func is_busy() -> bool:
	return state != IDLE


func cooldown_left() -> float:
	return _cd


## Pulling you in right now (not swinging, not trailing on a tow).
func is_reeling() -> bool:
	if towing():   # on a tow: no zip in, you trail on the rope (hold forward to reel in for a hit)
		return Input.is_action_pressed("move_forward")
	return not swinging()


## Holding back (S): the rope keeps its length and you swing on it.
func swinging() -> bool:
	return state == HOOKED and swing_mode and Input.is_action_pressed("move_back")


## On the rope to an enemy: it reels you in to punch range.
func pulled_to_enemy() -> bool:
	return _punch_target != null and target == _punch_target and is_instance_valid(target)


## What you're on the rope to is somebody to stop beside: an enemy, or a friend you zip to.
func stops_beside() -> bool:
	return pulled_to_enemy() or friend_mode == "anchor"


## Dash on the rope: a burst along the swing, toward where you look (the rope stays on).
func do_rope_dash() -> void:
	pull.dash()
	old_rope.twang()
	rope_dashes += 1
	player.move_feel.play(&"rope_dash")
	Telemetry.log_event("rope_dash", {"speed": snappedf(player.velocity.length(), 0.1)})

#endregion


#region Letting go

## Let go. by_player: you let go yourself (key up, a jump): a sweet-spot release slingshots you.
## why: what `ended` says.
func release(by_player := false, why := &"you") -> void:
	if state != HOOKED and state != FLYING:
		return
	var pal := hooked_friend()
	var was_hooked := state == HOOKED
	var was_haul := hauling()
	if by_player and was_hooked and not was_haul:
		_try_slingshot()
	state = RETRACTING
	_keep_hook_punch(pal)
	target = null
	_cd = cooldown
	friend_mode = ""
	if was_haul:   # (pulling a friend in: tell their game to stop)
		Net.rope.stop_haul(_pal_id)
	if not was_hooked:
		return
	if not was_haul:   # (pulling a friend didn't move you: nothing to give back)
		_refund()
	last_end = why
	released.emit()
	ended.emit(why)


## Jumping off the rope: let go with an upward kick.
func jump_release() -> void:
	if state != HOOKED:
		return
	_try_slingshot()   # judged on how you were moving before the kick
	player.velocity.y = maxf(player.velocity.y, jump_release_up)
	release()


## Off the rope: never stranded. After a moment on it, your air jumps and a dash come back,
## and a wall right after is a fresh wallrun.
func _refund() -> void:
	if refund_on_release and pull.on_for > 0.15:
		player.refresh_air()
		player.dash.add_charge()
	if rope_to_wall:
		player.wallrun.fresh()


## Letting go near the sweet spot (RopePull.sweet_quality) sends you off faster.
func _try_slingshot() -> void:
	var quality := pull.sweet_quality()
	if quality < 0.15:
		return
	var boost := pull.slingshot(quality)
	slingshots += 1
	player.move_feel.play(&"slingshot", (1.0 + 2.0 * quality) / 3.0)
	Telemetry.log_event("slingshot", {"speed": snappedf(player.velocity.length(), 0.1), "q": snappedf(quality, 0.01)})
	slingshot_fired.emit(boost)

#endregion


#region The hook punch

## Is a punch on `enemy` right now a hook punch? (on the rope to it, or just arrived. Online,
## another player counts too: your rope on them, you zipping to them or pulling them in.)
func hook_punch_ready(enemy: Node) -> bool:
	if not hook_punch or enemy == null:
		return false
	if enemy is RemotePlayer:
		return enemy == _punch_pal and (hooked_friend() == enemy or _punch_t > 0.0)
	return enemy == hooked_enemy()


## The enemy you're on the rope to (or just reached through it): the sword's grapple strike.
## Not gated by hook_punch (that's the fist's switch).
func hooked_enemy() -> Node3D:
	if _punch_target == null or not is_instance_valid(_punch_target):
		return null
	return _punch_target if (state == HOOKED and target == _punch_target) or _punch_t > 0.0 else null


## The punch landed: one hook punch per hook.
func consume_hook_punch() -> void:
	_punch_target = null
	_punch_pal = null
	_punch_t = 0.0


## You let go of the rope: close to who it was on, a punch still counts as a hook punch for a moment. `pal`: the friend it
## was on (null: none).
func _keep_hook_punch(pal: RemotePlayer) -> void:
	if target != _punch_target:
		_punch_target = null
	elif _punch_t <= 0.0 and anchor.distance_to(body_point()) < 6.0:   # (let go just before arriving)
		_punch_t = hook_punch_window
	if pal == null:
		return
	if pal == _punch_pal and pal.global_position.distance_to(player.global_position) < 6.0:   # (a player you zipped to or pulled in)
		_punch_t = hook_punch_window
	else:
		_punch_pal = null

#endregion


#region Friends on the rope (online)

## The friend your rope is on, or null.
func hooked_friend() -> RemotePlayer:
	var b: FriendRopeBody = target as FriendRopeBody if is_instance_valid(target) else null   # (gone: a friend who left the game)
	return b.friend if state == HOOKED and b != null and is_instance_valid(b.friend) else null


## Pulling a friend in on your rope: it moves them, not you, your own moves stay yours, and a dash flings them.
func hauling() -> bool:
	return state == HOOKED and friend_mode in FRIEND_COMES


## A friend running fast drags you along.
func towing() -> bool:
	return friend_mode == "tow" and hooked_friend() != null


## 0..1: how built-up letting go of a friend's tow is.
func tow_quality() -> float:
	return clampf(_tow_t / maxf(friend_tow_build, 0.01), 0.0, 1.0) if friend_mode == "tow" else 0.0


## What the rope on friend `f` does now. Decided when it catches, from what they and you are
## doing; after that it only changes within its kind: a pull stays a pull (a yanked friend in
## the air is still coming to you), and they're your anchor or your tow by how fast they run.
func friend_mode_for(f: RemotePlayer, now: String) -> String:
	var fast := f.on_floor() and (f.ground_speed() > friend_tow_speed or f.sliding())
	if now in FRIEND_COMES:
		return "drag" if f.is_down() else now
	if now in FRIEND_STAYS:
		return "tow" if fast else "anchor"
	if f.is_down():
		return "drag"
	if not f.on_floor():
		return "catch"
	if fast:
		return "tow"
	return "yank" if player.is_on_floor() else "anchor"


## The hook just caught: this friend (null: something else).
func _take_friend(f: RemotePlayer) -> void:
	_punch_pal = f
	friend_mode = friend_mode_for(f, "") if f != null else ""
	_pal_id = f.peer_id if f != null else 0
	_haul_t = 0.0
	_tow_t = 0.0


## Each step on a friend: keep the mode right; a pull lets go once they've arrived (or after
## friend_haul_time). The friend's game does the pulling itself (NetRope): Net tells it.
func _tick_friend(delta: float) -> void:
	var f := hooked_friend()
	friend_mode = friend_mode_for(f, friend_mode)
	_tow_t = _tow_t + delta if friend_mode == "tow" else 0.0
	if friend_mode == "tow":   # they drag you along at their speed
		var want := f.ground_velocity()
		var k := 1.0 - exp(-friend_tow_grip * delta)
		player.velocity.x = lerpf(player.velocity.x, want.x, k)
		player.velocity.z = lerpf(player.velocity.z, want.z, k)
	if hauling():
		_haul_t += delta
		var gap := f.global_position.distance_to(player.global_position)
		if gap <= friend_arrive or _haul_t >= friend_haul_time:
			release()


## Dash while a friend hangs on your rope: throw them where you look (and let go).
func fling() -> void:
	var f := hooked_friend()
	if f == null or not hauling() or friend_mode == "drag":
		return
	var fwd := -player.camera.global_basis.z
	var v := fwd * fling_speed
	v.y = maxf(v.y, fling_up)
	flings += 1
	Net.rope.fling(f.peer_id, v)
	release()


## A friend's hook: its sounds where they are (the rope between friends is NetRope's).
func show_remote(kind: String, _args: Array, _r: Node3D, at: Vector3) -> void:
	match kind:
		"hook_fire":
			Sfx.play("hook_fire", at)
		"hook_hit":
			Sfx.play("hook_hit", at)

#endregion


#region Where things are (for the pull and the look)

## The middle of your body: what the rope pulls.
func body_point() -> Vector3:
	return player.global_position + Vector3.UP * 1.0


## Left hand, a little below the view: where the rope starts.
func hand() -> Vector3:
	return player.camera.global_transform * Vector3(-0.3, -0.25, -0.7)


## Where the rope ends right now: the hook flying out or coming back, or where it holds.
## (Online: friends draw your rope to here.)
func rope_end() -> Vector3:
	return anchor if state == HOOKED else _head


## Where the rope's far end is this very frame (the hook moves once a physics step: this is in between).
func seen_end() -> Vector3:
	if state == HOOKED:
		if target != null and is_instance_valid(target) and target.is_inside_tree():
			return target.get_global_transform_interpolated() * _local
		return bite_point()
	return _head_was.lerp(_head, Engine.get_physics_interpolation_fraction())


## Where the claw bites: the hook point, or the rim of a ledge top you came at from below (on top of it you wouldn't see it).
func bite_point() -> Vector3:
	return anchor + rim_out * ledge_in if rim_out != Vector3.ZERO else anchor


## The way off what it bit (sparks and pieces fly there).
func bite_out() -> Vector3:
	return (rim_out + Vector3.UP * 0.6).normalized() if rim_out != Vector3.ZERO else normal


## The way the claw points, holding on: into what it bit, and a little along the chain. On a rim: over the edge.
func bite_way() -> Vector3:
	if rim_out != Vector3.ZERO:
		return (-rim_out + Vector3.DOWN * 0.35).normalized()
	var along := (anchor - body_point()).normalized()
	var way := along - normal * 0.8
	return way.normalized() if way.length() > 0.1 else along


## How far the rope hangs through, in metres (you swing nearer than it is long).
func rope_slack() -> float:
	if state != HOOKED or is_reeling() or pull.length <= 0.0:
		return 0.0
	return clampf((pull.length - body_point().distance_to(anchor)) * 0.5, 0.0, 1.5)

#endregion


#region HUD, sounds, recordings, the Lab

func has_meter() -> bool:
	return true


## An amber ring on the crosshair when something is in hook range (show_ring), and an extremely faint amber speck
## where the hook would catch (catch_cue).
func draw_meter(_hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	if not enabled:
		return
	var in_reach := aim_hit and cooldown_left() <= 0.0
	if show_ring:
		var amber := hook_ring_color
		if in_reach:
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, outline, 4.0)
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.9), 2.0)
		elif is_pulling():
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.5), 2.0)
	if catch_cue and in_reach:
		var cam := player.screen_camera()
		if not cam.is_position_behind(aim_point):
			UiStyle.dot(cv, (cv as Control).get_transform().affine_inverse() * cam.unproject_position(aim_point), 1.6, Color(hook_ring_color.lightened(0.1), 0.4))


func _bind_sounds() -> void:
	fired.connect(func() -> void: Sfx.play("hook_fire"))
	attached.connect(func(_d: float) -> void: Sfx.play("hook_hit"))
	released.connect(func() -> void: Sfx.play("hook_release"))
	slingshot_fired.connect(func(_b: float) -> void: Sfx.play("hook_release", null, 1.4, 1.7))


## Its own counters in the run recording (Telemetry calls this on your own player only).
func bind_telemetry() -> void:
	attached.connect(func(d: float) -> void:   # how = aim / assist / ledge / snag / buffer (the aim help that caught it)
		Telemetry.count("grapples")
		Telemetry.count("grapple_" + last_catch)
		if friend_mode != "":   # (a friend: what the rope did - anchor, tow, catch, yank, drag)
			Telemetry.count("rope_friend_" + friend_mode)
		Telemetry.log_event("grapple", {"dist": snappedf(d, 0.1), "how": last_catch, "friend": friend_mode}))
	ended.connect(func(why: StringName) -> void:
		Telemetry.log_event("grapple_end", {"why": why, "left": snappedf(anchor.distance_to(body_point()), 0.1), "speed": snappedf(player.velocity.length(), 0.1), "t_on": snappedf(pull.on_for, 0.01)}))
	fired.connect(func() -> void: Telemetry.count("grapple_shots"))
	missed.connect(func() -> void: Telemetry.count("grapple_misses"); Telemetry.log_event("grapple_miss"))


## The settings that only do something with a switch set: the Lab shows each only then.
## (hook_punch_window isn't one: the sword's grapple strike counts with it too.)
func lab_needs() -> Dictionary:
	var swing := {swing_mode = [true]}
	var sling := {slingshot = [true]}
	var gears := {chain_hook = [true]}
	return {
		chain_size = gears, claw_size = gears, launcher_size = gears, launcher_smoke = gears,
		rope_color = {chain_hook = [false]},
		enemy_first_deg = {enemy_first = [true]},
		ledge_weight = {ledge_pick = [true]}, near_ledge = {ledge_pick = [true]},
		swing_gravity = swing, swing_steer = swing, swing_timeout = swing,
		max_swing_time = {swing_mode = [true], swing_timeout = [true]},
		slingshot_boost = sling, slingshot_up = sling,
		rope_dash_speed = {rope_dash = [true]},
		hook_punch_mult = {hook_punch = [true]},
		hook_ring_color = {LabKnobs.ANY: [{"show_ring": [true]}, {"catch_cue": [true]}]},
	}

#endregion
