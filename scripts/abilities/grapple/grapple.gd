class_name Grapple
extends Ability
## Grappling hook (hold Q). The hook flies out to whatever is under the crosshair
## (walls, towers, ramps - and bosses: a gap closer), then pulls you all the way there: nothing
## but you ends it early (or being truly stuck, stuck_time). Round a ledge's rim it takes you
## up and over. Hold back (S) and the rope stops shortening: you swing around the anchor.
##   let go of Q  -> release, keep all your speed (hold_to_hang off: tap it again)
##   jump         -> release with an upward kick
##   dash         -> a rope dash along the swing (rope_dash; off: cancel)
##   slam         -> let go and dive (rope_slam keeps half the swing)
## A small aim assist checks a narrow cone around the crosshair; the HUD can show a
## ring on the crosshair when something is in range (show_ring). Every number is in the Lab.

signal fired
signal attached(distance: float)
signal released
signal ended(why: StringName)   ## the rope came off you, and why: arrived / you (your key, a jump, a slam...) / stuck / timeout / gone (what it held is gone)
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
@export_range(0.0, 0.4) var press_buffer := 0.15   ## press the hook while nothing is in reach (or it's still cooling down) and it waits this many seconds, firing the moment something is (0 = a press with nothing in reach is a miss)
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
@export var pull_accel := 60.0           ## how quickly the pull gets you up to Max Pull Speed (m/s more, each second). More = you shoot off at once; less = a heavier start
@export var max_speed := 50.0   ## the fastest the pull makes you go, in m/s. Going faster than this already when you hook: you keep that speed
@export_range(0.0, 1.0) var gravity_scale := 0.55   ## how much gravity pulls on you while reeling in (0.55 = 55%)
@export var steer_accel := 10.0          ## how much your movement keys can nudge you while hooked
@export var release_distance := 2.2      ## you have arrived when you get this close (metres) to the hook point: the rope lets go. (A ledge top you come up to from below: the moment you are over its rim)
@export var release_on_touch := true     ## touching what you hooked, near the hook point, counts as arriving too: hooking the underside of something above you, your head hits it before you get that close (off: you stay pressed against it until Let Go When Stuck lets go)
@export_range(0.0, 3.0, 0.05, "suffix:s") var stuck_time := 0.5   ## something in the way and the pull gets you no nearer for this many seconds: the rope lets go. More = it keeps trying longer; 0 = it never lets go by itself
@export var jump_release_up := 7.0       ## jumping off the rope gives you at least this much upward speed (m/s)

@export_group("Swing")
@export var swing_mode := true           ## hold back (S) on the rope and it stops shortening: you swing. Let go of S and it pulls you in again (off: it always pulls)
@export var swing_gravity := 1.0         ## how strongly gravity drives the swing (1 = normal)
@export var swing_timeout := false       ## swinging, the rope lets go by itself after a while (off: it holds until you let go)
@export var max_swing_time := 6.0        ## with the timeout on: seconds of swinging before it lets go

@export_group("Arrival")
@export_range(0.0, 1.0, 0.01, "or_greater") var arrive_keep := 1.0   ## reaching the hook point (a wall, a ledge, a ceiling), you keep this much of your speed: 1 = all of it, 0.5 = half, 0 = you stop there. The little hop at the top is Ledge Hop Speed. Enemies have their own: Speed Kept At Enemy
@export var ledge_pop := 7.0             ## reaching a hook point at the top of a wall kicks you up this fast (m/s) so you clear the ledge
@export_range(0.0, 1.0) var enemy_arrive_keep := 0.25   ## reaching a hooked enemy, you keep this much of your speed (0.25 = 25%) so you stop in punch range instead of flying past
@export var enemy_release_distance := 1.3   ## when you hook an enemy, the rope brings you this close (metres): punch range

@export_group("Look")
@export var chain_hook := true           ## on: a launcher comes up at the bottom left and shoots a steel claw on an iron chain. Off: the old yellow rope and orange ball. Only the look
@export_range(0.2, 3.0, 0.05) var chain_size := 1.0      ## how thick the chain is. 1 = normal, 2 = twice as thick
@export_range(0.2, 3.0, 0.05) var claw_size := 0.5       ## how big the claw is. 0.5 = about 1 metre long, 1 = nearly 2 metres. More = easier to see from far, and more in your face when you arrive
@export_range(0.0, 2.0, 0.05) var launcher_size := 1.0   ## how big the launcher in your left hand is. 0 = no launcher on screen, the chain starts there anyway
@export_range(0.0, 1.0, 0.05) var launcher_smoke := 1.0  ## how much smoke and sparks come off the launcher while it pulls you. 0 = none

@export_group("Feel")
@export var yank := 11.0                 ## the instant the hook catches, it pulls you toward it at this speed (m/s) (0 = only the gradual pull)
@export var living_rope := true          ## the rope or chain flies out in a wave, snaps tight with a twang, shivers when pulled and sags when slack (off: a straight line)
@export var rope_color := Color(1.0, 0.85, 0.3):   ## the colour of the rope and the hook
	set(v):
		rope_color = v
		ROPE_MATERIAL.set(&"albedo_color", v)   # (the one shared file)
@export var hook_ring_color := Color(1.0, 0.75, 0.25)   ## the colour of the ring round the crosshair when the hook can catch something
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
@export var hook_punch_window := 0.6     ## seconds after you arrive during which a punch still counts as a hook punch
@export var hook_stagger := 1.2          ## a hook punch staggers a regular enemy this many seconds: what it was winding up is called off, it reels and can't move or attack (bosses keep their own rules). More: longer to follow up; 0 = no stagger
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

## The rope's and the hook's look, the same for everyone (friends' ropes too): edit the files.
const ROPE_MATERIAL := preload("res://assets/materials/fx/rope.tres")
const HOOK := preload("res://scenes/abilities/old_hook_ball.tscn")

var state := IDLE
var anchor := Vector3.ZERO
var aim_hit := false          ## something hookable under the crosshair (HUD)
var too_close := false        ## what you aim at is nearer than Minimum Range: the hook will not shoot
var _target: Node3D           ## anchor follows this (moving bodies, e.g. a boss)
var _aim := {}   ## the last look for what's in reach (_find_target, every 2nd tick while idle)
var _local := Vector3.ZERO    ## anchor in _target's space
var _punch_pal: RemotePlayer     ## online: the player your rope is on (or just was, up close): a punch on them is a hook punch
var _head := Vector3.ZERO     ## hook head position (flying / retracting)
var _head_was := Vector3.ZERO ## ...and a step ago (drawn in between: seen_end)
var caught: Node3D            ## what the hook flies at or holds, moving or not (the look: what the claw bites)
var gear: HookGear            ## how it looks with Chain Hook on
var _rope_len := 0.0
var _rope_up := 0.0            ## how far the rope has faded in, 0..1
var _rope_end := Vector3.ZERO   ## where its far end is drawn (the last place, while it fades out)
var _hooked_t := 0.0
var _cd := 0.0
var _swing_t := 0.0            ## seconds swung on this rope
var _stuck_t := 0.0            ## pulled, but no nearer for this long
var _nearest := INF            ## the least way left so far on this pull (what "no nearer" is measured by)
var _rim_out := Vector3.ZERO   ## a ledge top caught over its wall: the way out from that wall (flat); ZERO = nothing to get over
var last_end := &""            ## why the last rope came off (see ended)
var _punch_target: Node3D     ## the enemy you hooked: a punch on it is a hook punch
var _punch_t := 0.0           ## hook-punch window left after arriving
var _normal := Vector3.UP       ## surface normal at the hook point
var _rope: MeshInstance3D
var _hook: MeshInstance3D
var _rope_mesh: ImmediateMesh
var _snap_t := 9.0             ## seconds since the rope went taut (the twang)
var _fly_from := 0.0          ## how far the hook had to fly (the wave settles as it gets there)
var _time := 0.0
var aim_point := Vector3.ZERO ## where the hook would catch (HUD cue), valid while aim_hit
var slingshots := 0           ## sweet-spot releases so far (tests, recording)
var rope_dashes := 0
var last_catch := ""          ## how the last hook caught: aim (dead on), enemy (near the crosshair: enemy_first), assist (near the crosshair), ledge (a ledge top), snag (a miss caught an edge), buffer (a press that waited)
var friend_mode := ""         ## on the rope to a friend: anchor / tow (it moves you) or catch / yank / drag (it moves them); "" = not a friend
var flings := 0               ## (tests, recording) friends thrown off your rope
var _haul_t := 0.0            ## seconds pulling a friend in
var _tow_t := 0.0             ## seconds being towed by a friend
var _pal_id := 0              ## the friend your rope caught (their peer id), kept to tell their game when it lets go
var shots := 0                ## hooks thrown (recording: shots vs catches = how often you miss)
var misses := 0               ## hooks that came back with nothing

var _after_dash := false      ## pressed in a dash that lets you do nothing else: it goes as the dash ends
var _buffer_t := -1.0         ## a press is waiting (seconds left), -1 = none
var _buffered := false        ## this throw came from a waiting press
var _snag_from := Vector3.ZERO


func _ready() -> void:
	fired.connect(func() -> void: net_event.emit("hook_fire", []))
	attached.connect(func(_d: float) -> void: net_event.emit("hook_hit", []))
	_bind_sounds()
	fired.connect(func() -> void: player.did.emit(&"hook_fired"))
	attached.connect(func(_d: float) -> void: player.did.emit(&"hooked"))
	slingshot_fired.connect(func(_b: float) -> void: player.did.emit(&"slingshot"))
	player.hit_confirmed.connect(func(r: HitResult) -> void:
		if kill_resets and r.killed:
			_cd = 0.0)
	_rope_mesh = ImmediateMesh.new()   # a ribbon facing the camera, rebuilt every frame (it bends)
	_rope = MeshInstance3D.new()
	_rope.mesh = _rope_mesh
	_rope.material_override = ROPE_MATERIAL
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.top_level = true
	_rope.visible = false
	add_child(_rope)
	_hook = HOOK.instantiate() as MeshInstance3D
	_hook.top_level = true
	_hook.visible = false
	add_child(_hook)
	gear = HookGear.make(self)
	_give_gear.call_deferred()


## The launcher hangs under your camera (which isn't there yet while the moves are made).
func _give_gear() -> void:
	if player != null and player.camera != null and gear.get_parent() == null:
		player.camera.add_child(gear)


func _exit_tree() -> void:
	if is_instance_valid(gear) and gear.get_parent() == null:
		gear.free()


func state_flags() -> int:
	return PlayerState.ON_ROPE if is_pulling() else 0


func is_pulling() -> bool:
	return state == HOOKED


func is_busy() -> bool:
	return state != IDLE


func cooldown_left() -> float:
	return _cd


# ---------------------------------------------------------------- as one of your moves (Ability)

var _roped := false   ## on your own rope this step (pulling a friend in moves them, not you): it moves you (drive)


## Out, on or coming back.
func active() -> bool:
	return is_busy()


## The rope never stops other moves: a dash on it is a rope dash, a slam lets go and dives.
func blocks_others() -> bool:
	return false


## Last of the LATE moves (a dash has had its say: a rope dash, a fling, or letting go): are
## you on your rope this step, and does a jump let go of it with a kick.
func try_start(_on_floor: bool, _hvel: Vector3, _wish: Vector3) -> void:
	_roped = is_pulling() and not hauling()
	if _roped and Input.is_action_just_pressed("jump"):
		jump_release()
		player._jump_buffer = 0.0   # that press was the rope jump, not your saved one
	# (_roped holds for the rest of the step, as it always did: the step a jump lets go, the
	# rope still has its last say on your speed)


func drives() -> bool:
	return _roped


## On the rope it moves you instead of running and air control: the pull, the swing.
func drive(delta: float, _hvel: Vector3, wish: Vector3) -> Vector3:
	player._launch_t = maxf(player._launch_t, 0.05)   # being reeled in counts as airborne (no ground friction)
	return pull(delta, wish)


## A launch (a jump pad, a knockback) or another move taking over doesn't cut the rope (the
## moves that let go say so: a dash, a slam, a climb; a stagger cuts it).
func cancel() -> void:
	_roped = false


## A respawn: no rope from before you died pulls you back there.
func reset() -> void:
	_roped = false
	_after_dash = false
	release()


## Where the rope ends right now: the hook flying out or coming back, or where it holds.
## (Online: friends draw your rope to here.)
func rope_end() -> Vector3:
	return anchor if state == HOOKED else _head


## Is a punch on `enemy` right now a hook punch? (on the rope to it, or just arrived. Online,
## another player counts too: your rope on them, you zipping to them or pulling them in.)
func hook_punch_ready(enemy: Node) -> bool:
	if hook_punch and enemy != null and enemy is RemotePlayer:
		return enemy == _punch_pal and is_instance_valid(_punch_pal) and (hooked_friend() == enemy or _punch_t > 0.0)
	if not hook_punch or enemy == null or enemy != _punch_target:
		return false
	return (state == HOOKED and _target == enemy) or _punch_t > 0.0


## The enemy you're on the rope to (or just reached through it): the sword's grapple strike.
## Not gated by hook_punch (that's the fist's switch).
func hooked_enemy() -> Node3D:
	if _punch_target == null or not is_instance_valid(_punch_target):
		return null
	return _punch_target if (state == HOOKED and _target == _punch_target) or _punch_t > 0.0 else null


## The punch landed: one hook punch per hook.
func consume_hook_punch() -> void:
	_punch_target = null
	_punch_pal = null
	_punch_t = 0.0


## After your step (Abilities.after_step, the moment it always ran: right after you moved):
## what's in reach, your key, the hook flying out, catching, coming back, the rope's look.
func after_step(delta: float) -> void:
	if player == null:
		return
	_head_was = _head
	_cd = maxf(_cd - delta, 0.0)
	_punch_t = maxf(_punch_t - delta, 0.0)
	# What's in reach (~70 us of rays): every 2nd tick is enough for the HUD's ring and speck;
	# a press, or one waiting to be thrown, always looks again.
	var pressed_now := InputMap.has_action("grapple") and Input.is_action_just_pressed("grapple")
	if player.dash.stops_all():   # (Nothing Else While Dashing: thrown as the dash ends; not if you let go before, when you hang by holding)
		_after_dash = _after_dash or pressed_now
		pressed_now = false
	elif _after_dash:
		_after_dash = false
		pressed_now = pressed_now or not hold_to_hang or Input.is_action_pressed("grapple")
	var pressing: bool = _buffer_t >= 0.0 or pressed_now
	if not (enabled and state == IDLE):
		_aim = {}
		too_close = false
	elif pressing or Engine.get_physics_frames() % 2 == 0:
		_aim = _find_target()
	var aim := _aim
	aim_hit = not aim.is_empty() and not _would_parry(aim["collider"])
	if aim_hit:
		aim_point = aim["position"]
	if enabled and InputMap.has_action("grapple"):
		if pressed_now and (Screens.has_mouse() or DisplayServer.get_name() == "headless"):   # (not while a page has the mouse: the Codex)
			if state == IDLE:
				press(aim)
			elif not hold_to_hang:
				release(true)
		elif hold_to_hang and not Input.is_action_pressed("grapple") and (state == FLYING or state == HOOKED):
			release(true)
		elif hold_to_hang and not Input.is_action_pressed("grapple") and _buffer_t >= 0.0:
			_buffer_t = -1.0   # let go while it waited: a quick tap with nothing in reach is a plain miss
			if state == IDLE and _ready_to_fire() and not too_close:
				_throw({})
	_tick_buffer(delta, aim)
	match state:
		FLYING:
			var to := anchor - _head
			var step := hook_speed * delta
			if to.length() <= step:
				if not _knocked_away():
					_attach()
			else:
				_snag_from = _head
				_head += to.normalized() * step
				if _rope_len < 0.0:   # a miss on its way out: does it brush an edge?
					_try_snag()
		RETRACTING:
			var back := _hand() - _head
			var step2 := hook_speed * 1.5 * delta
			if back.length() <= step2:
				state = IDLE
			else:
				_head += back.normalized() * step2
		HOOKED:
			if _target != null:
				if is_instance_valid(_target) and _target.is_inside_tree() and (friend_mode == "" or (hooked_friend() != null and hooked_friend().visible)):
					anchor = _target.global_transform * _local
					if friend_mode != "":
						_tick_friend(delta)
				else:
					release(false, &"gone")
			elif is_instance_valid(caught) and caught is RisingWall:   # (a wall that goes up past you: the hook goes with it)
				anchor.y += (caught as RisingWall).lift_at(anchor.y) * delta
	_update_visuals(delta)


## Is this your rope, and what's it on, right now (HOOKED), else null.
func hooked_thing() -> Node3D:
	return _target if state == HOOKED else null


## The friend your rope is on (online), or null.
func hooked_friend() -> RemotePlayer:
	var b: FriendRopeBody = _target as FriendRopeBody if is_instance_valid(_target) else null   # (gone: a friend who left the game)
	return b.friend if state == HOOKED and b != null and is_instance_valid(b.friend) else null


## Pulling a friend in on your rope (catch / yank / drag): it moves them, not you - your own
## moves stay yours (Player skips the rope's pull), and a dash flings them.
func hauling() -> bool:
	return state == HOOKED and friend_mode in ["catch", "yank", "drag"]


## 0..1: how built-up letting go of a friend's tow is (FriendRopeBody.tow_quality).
func tow_quality() -> float:
	return clampf(_tow_t / maxf(friend_tow_build, 0.01), 0.0, 1.0) if friend_mode == "tow" else 0.0


## What the rope on friend `f` does now. Decided when it catches, from what they and you are
## doing; after that it only changes within its kind: a pull stays a pull (a yanked friend in
## the air is still coming to you), and they're your anchor or your tow by how fast they run.
func friend_mode_for(f: RemotePlayer, now: String) -> String:
	var fast := f.on_floor() and (f.ground_speed() > friend_tow_speed or f.sliding())
	if now in ["catch", "yank", "drag"]:
		return "drag" if f.is_down() else now
	if now in ["anchor", "tow"]:
		return "tow" if fast else "anchor"
	if f.is_down():
		return "drag"
	if not f.on_floor():
		return "catch"
	if fast:
		return "tow"
	return "yank" if player.is_on_floor() else "anchor"


## Each frame on a friend: keep the mode right; a pull lets go once they've arrived (or after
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


## Shoot the hook right now at what's under (or near) the crosshair, or a miss that flies out
## (and may still snag an edge on the way). False if it can't be thrown yet.
func fire() -> bool:
	if not _ready_to_fire():
		return false
	var hit := _find_target()
	if too_close:
		return false
	_throw(hit)
	return true


## The hook key went down. Something in reach: thrown at once. Nothing yet (or still cooling
## down for a moment): the press waits press_buffer seconds and throws the moment it can, so a
## press a hair early (flying toward an edge, coming off the last rope) still catches.
## `aim` = this frame's _find_target() (already worked out for the HUD).
func press(aim: Dictionary = {}) -> bool:
	if not enabled or state != IDLE or too_close:
		return false
	var ready := _ready_to_fire()
	if ready and not aim.is_empty():
		_throw(aim)
		return true
	if press_buffer > 0.0 and _cd <= press_buffer:
		_buffer_t = press_buffer
		return false
	if ready:
		_throw({})
		return true
	return false


## A waiting press: throw at the first thing in reach, or (time up) throw the miss after all.
func _tick_buffer(delta: float, aim: Dictionary) -> void:
	if _buffer_t < 0.0:
		return
	if state != IDLE or not enabled:
		_buffer_t = -1.0
		return
	if _ready_to_fire() and not aim.is_empty():
		_buffer_t = -1.0
		_buffered = true
		_throw(aim)
		return
	_buffer_t -= delta
	if _buffer_t < 0.0 and _ready_to_fire() and not too_close:
		_throw({})


func _ready_to_fire() -> bool:
	return enabled and state == IDLE and _cd <= 0.0 and not player.mantle.active() and not player.dash.stops_all()


## Throw the hook at `hit` (a _find_target() result), or with {} a miss straight ahead.
func _throw(hit: Dictionary) -> void:
	var cam := player.camera.global_transform
	_head = _hand()
	_head_was = _head
	caught = null
	_target = null
	_snap_t = 9.0
	shots += 1
	last_catch = ""
	if hit.is_empty():
		anchor = cam.origin - cam.basis.z * grapple_range
		_normal = Vector3.BACK
		state = FLYING
		_rope_len = -1.0   # a miss: flies out, comes back (unless it snags something on the way)
	else:
		_aim_at(hit)
		last_catch = "buffer" if _buffered else str(hit.get("how", "aim"))
	_buffered = false
	_fly_from = maxf(_head.distance_to(anchor), 0.1)
	fired.emit()


## Head for this catch point (the hook is out and flying).
func _aim_at(hit: Dictionary) -> void:
	anchor = hit["position"]
	_normal = hit["normal"]
	_rim_out = hit.get("out", Vector3.ZERO)
	var col := hit["collider"] as Node3D
	caught = col
	if col is CharacterBody3D or col is RigidBody3D or col is AnimatableBody3D:
		_target = col   # moving thing: the anchor rides along
		_local = col.global_transform.affine_inverse() * anchor
	state = FLYING
	_rope_len = 0.0


## Let go. by_player: you let go yourself (key up, a jump): a sweet-spot release slingshots you.
## why: what `ended` says.
func release(by_player := false, why := &"you") -> void:
	if state == HOOKED or state == FLYING:
		var pal_was := hooked_friend()
		var was_hooked := state == HOOKED
		var was_haul := hauling()
		if by_player and was_hooked and not was_haul:
			_try_slingshot()
		state = RETRACTING
		if _target != _punch_target:
			_punch_target = null
		elif _punch_t <= 0.0 and anchor.distance_to(_body_point()) < 6.0:
			_punch_t = hook_punch_window   # let go of E just before arriving: still counts
		if pal_was != null and pal_was == _punch_pal and pal_was.global_position.distance_to(player.global_position) < 6.0:
			_punch_t = hook_punch_window   # (a player you zipped to or pulled in: a punch now still counts)
		elif pal_was != null:
			_punch_pal = null
		_target = null
		_cd = cooldown
		friend_mode = ""
		if was_haul:   # (pulling a friend in: tell their game to stop)
			Net.rope.stop_haul(_pal_id)
		if was_hooked:
			if not was_haul:   # (pulling a friend didn't move you: nothing to give back)
				_refund()
			last_end = why
			released.emit()
			ended.emit(why)


## Off the rope: never stranded. After a moment on it, your air jumps and a dash come back,
## and a wall right after is a fresh wallrun.
func _refund() -> void:
	if refund_on_release and _hooked_t > 0.15:
		player.refresh_air()
		player.dash.charges = minf(player.dash.charges + 1.0, float(player.dash.max_charges()))
	if rope_to_wall:
		player.wallrun.fresh()


## Dash on the rope: a burst along the swing, toward where you look (the rope stays on).
func do_rope_dash() -> void:
	var dir := (anchor - _body_point()).normalized()
	var fwd := -player.camera.global_transform.basis.z
	var t := fwd - dir * fwd.dot(dir)
	if t.length() < 0.2:   # looking straight along the rope: keep going the way you swing
		t = player.velocity - dir * player.velocity.dot(dir)
	if t.length_squared() < 0.0001:
		t = fwd
	t = t.normalized()
	var v := player.velocity
	var before := v.length()
	v += t * (maxf(v.dot(t), 0.0) + rope_dash_speed - v.dot(t))
	player.velocity = v.limit_length(maxf(max_speed * 1.5, before))
	_snap_t = 0.0   # the rope twangs with it
	rope_dashes += 1
	player.move_feel.play(&"rope_dash")
	Telemetry.log_event("rope_dash", {"speed": snappedf(player.velocity.length(), 0.1)})


## Jumping off the rope: let go with an upward kick.
func jump_release() -> void:
	if state != HOOKED:
		return
	_try_slingshot()   # judged on how you were moving before the kick
	player.velocity.y = maxf(player.velocity.y, jump_release_up)
	release()


## How close letting go right now is to the sweet spot, 0..1: the bottom of a swing (below the
## hook, moving across the rope), or the end of a zip (rushing at the hook, nearly there).
## Needs speed; not on an enemy.
func sweet_quality() -> float:
	if hauling():
		return 0.0
	if state == HOOKED and towing():   # on a tow: the target says how built-up the release is
		return clampf(float(_target.call("tow_quality")), 0.0, 1.0)
	if not slingshot or state != HOOKED or _pulled_to_enemy():
		return 0.0
	var v := player.velocity
	var speed := v.length()
	var to := anchor - _body_point()
	var dist := to.length()
	if speed < 5.0 or dist < 0.01:
		return 0.0
	var dir := to / dist
	var along := v.dot(dir) / speed   # 1 = straight at the hook, 0 = across the rope
	var bottom := clampf((dir.y - 0.3) / 0.5, 0.0, 1.0) * clampf(1.0 - absf(along) / 0.6, 0.0, 1.0)
	var zip_end := clampf((along - 0.6) / 0.35, 0.0, 1.0) * clampf((8.0 - dist) / 4.0, 0.0, 1.0)
	return maxf(bottom, zip_end) * smoothstep(5.0, 10.0, speed)


func sweet_spot() -> bool:
	return sweet_quality() >= 0.5


func _try_slingshot() -> bool:
	var q := sweet_quality()
	if q < 0.15:
		return false
	var v := player.velocity
	var frac := float(_target.call("tow_bonus")) if towing() else slingshot_boost   # a tow sends you off faster than what towed you
	var boost := v.length() * frac * q
	v += v.normalized() * boost
	v.y += slingshot_up * q
	player.velocity = v.limit_length(maxf(max_speed * 1.5, player.velocity.length()))
	slingshots += 1
	player.move_feel.play(&"slingshot", (1.0 + 2.0 * q) / 3.0)
	Telemetry.log_event("slingshot", {"speed": snappedf(player.velocity.length(), 0.1), "q": snappedf(q, 0.01)})
	slingshot_fired.emit(boost)
	return true


# It got to an enemy that knocks it away: it comes straight back, and you can throw it again.
func _knocked_away() -> bool:
	if _rope_len < 0.0 or not is_instance_valid(caught):
		return false
	var f := _fighter_of(caught)
	if f == null or not f.guard.parry_hook(anchor):
		return false
	_head = anchor
	_target = null
	_punch_target = null
	caught = null
	state = RETRACTING
	_cd = cooldown * 0.5
	last_catch = "parried"
	player.camera.add_trauma(0.12)
	parried.emit()
	return true


func _fighter_of(n: Object) -> Fighter:
	var node := n as Node
	for i in 4:
		if node == null or node is Fighter:
			break
		node = node.get_parent()
	return node as Fighter


## An enemy that would knock the hook away now: the aim help doesn't go for it (what you aim past it at is what you want).
func _would_parry(n: Variant) -> bool:   # (Variant: what was in reach a tick ago may be gone)
	if not is_instance_valid(n):
		return false
	var f := _fighter_of(n)
	return f != null and f.guard.would_parry_hook()


func _attach() -> void:
	_head = anchor
	if _rope_len < 0.0:   # missed: nothing to hold
		state = RETRACTING
		_cd = cooldown * 0.5
		misses += 1
		missed.emit()
		return
	state = HOOKED
	_hooked_t = 0.0
	_swing_t = 0.0
	_stuck_t = 0.0
	_nearest = INF
	_rope_len = (anchor - _body_point()).length()
	_punch_target = _target if _target != null and _target.is_in_group("enemies") else null
	_punch_t = 0.0
	var pal := hooked_friend()
	_punch_pal = pal
	friend_mode = friend_mode_for(pal, "") if pal != null else ""
	_pal_id = pal.peer_id if pal != null else 0
	_haul_t = 0.0
	_tow_t = 0.0
	if hauling():   # a friend comes to you: their game pulls them (NetRope), you stay as you were
		Net.rope.start_haul(_pal_id, friend_mode)
		player.camera.add_trauma(0.1)
		_snap_t = 0.0
		attached.emit(_rope_len)
		return
	player.slam.cancel()
	if player.sliding and slide_hook > 1.0:   # out of a slide: the ground speed carries into the swing
		player.velocity.x *= slide_hook
		player.velocity.z *= slide_hook
	player.slide.end_slide()
	player.move_feel.play(&"hook")
	_snap_t = 0.0
	if yank > 0.0:   # the catch yanks you: a burst toward the hook, on top of your momentum
		player.velocity += (anchor - _body_point()).normalized() * yank
	attached.emit(_rope_len)


## Pulling you in right now (not swinging, not trailing on a tow).
func is_reeling() -> bool:
	if towing():   # on a tow: no zip in, you trail on the rope (hold forward to reel in for a hit)
		return InputMap.has_action("move_forward") and Input.is_action_pressed("move_forward")
	return not swinging()


## Holding back (S): the rope keeps its length and you swing on it.
func swinging() -> bool:
	return state == HOOKED and swing_mode and InputMap.has_action("move_back") and Input.is_action_pressed("move_back")


## Where the pull takes your middle: the hook point, standing height over it on a floor or a top.
## A ledge top you are still below: first up past its rim, a little off the wall.
func _goal() -> Vector3:
	if _below_rim():
		return anchor + _rim_out * (ledge_in + 0.6) + Vector3.UP * 1.3
	return anchor + Vector3.UP if _normal.y > 0.7 else anchor


func _below_rim() -> bool:
	return _rim_out != Vector3.ZERO and _body_point().y < anchor.y + 1.0


## Your velocity while hooked (drive calls it in your step, instead of normal movement). Returns the horizontal part; sets velocity.y itself.
func pull(delta: float, wish: Vector3) -> Vector3:
	var v := player.velocity
	_hooked_t += delta
	var to := anchor - _body_point()
	var dist := to.length()
	var reeling := is_reeling()
	if (reeling and not towing() and _arrived()) or (towing() and reeling and dist < release_distance):   # (a tow you trail on doesn't end because it swung close)
		_arrive()
		v = player.velocity
		return Vector3(v.x, 0.0, v.z)
	if swinging():
		_swing_t += delta
		_stuck_t = 0.0   # (after a swing the pull starts over)
		_nearest = INF
		if swing_timeout and _swing_t > max_swing_time:
			release(false, &"timeout")
			return Vector3(v.x, 0.0, v.z)
	if reeling and not towing() and _stuck(delta):
		release(false, &"stuck")
		return Vector3(v.x, 0.0, v.z)
	var dir := to / maxf(dist, 0.001)
	v.y -= player.gravity * (gravity_scale if reeling else swing_gravity) * delta
	if swing_mode and not towing():   # (S is the swing's key here, not a push backwards)
		var back := Vector3(player.global_basis.z.x, 0.0, player.global_basis.z.z).normalized()
		wish -= back * maxf(wish.dot(back), 0.0)
	v += wish * steer_accel * delta
	# The rope only shortens: no moving away from the anchor past its length (= swing).
	if dist >= _rope_len:
		var away := -v.dot(dir)
		if away > 0.0:
			v += dir * away
	if reeling:   # pulling shortens the rope; swinging keeps its length (slack is fine)
		var had := v.length()
		var way := _goal() - _body_point()
		v = (v + way.normalized() * pull_accel * delta).limit_length(maxf(max_speed, had))   # (what you came with is yours: the pull only never takes you past Max Pull Speed)
		v = _turned(v, way, delta)
		_rope_len = minf(_rope_len, dist)
	player.velocity = v
	return Vector3(v.x, 0.0, v.z)


## Your speed turned toward the hook point, none of it lost: hardly at all from far (you come in on a
## curve), hard up close, so coming in fast from the side never flies past it and round it.
func _turned(v: Vector3, way: Vector3, delta: float) -> Vector3:
	var speed := v.length()
	var off := v.angle_to(way)
	if speed < 0.1 or off < 0.001 or off > PI - 0.01:
		return v
	return v.rotated(v.cross(way).normalized(), minf(off, 2.0 * speed / maxf(way.length(), 0.5) * delta))


## Are you there? Near enough to the hook point, over the rim of a ledge you came up to, up
## against an enemy, or touching what you hooked.
func _arrived() -> bool:
	if _pulled_to_enemy() or friend_mode == "anchor":   # (a friend you zip to: you stop beside them, like an enemy)
		# Pressed against the enemy counts too (hooked its head from below...).
		return anchor.distance_to(_body_point()) < enemy_release_distance or Combat.surface_distance(_target, player.camera.global_position) < 1.2
	if _below_rim():
		return false
	var left := _goal().distance_to(_body_point())
	return left < release_distance or (release_on_touch and _touching_anchor())


## Pulled, but no nearer for stuck_time: something is in the way.
func _stuck(delta: float) -> bool:
	var left := _goal().distance_to(_body_point())
	if left < _nearest - 0.1:
		_nearest = left
		_stuck_t = 0.0
		return false
	_stuck_t += delta
	return stuck_time > 0.0 and _stuck_t > stuck_time


## On the rope to something running that drags you along (a friend): it says how much a
## release sends you off with (tow_quality 0..1, tow_bonus), and you aren't dropped for
## dragging along the floor. The target has tows() -> bool, tow_quality(), tow_bonus().
func towing() -> bool:
	return _target != null and is_instance_valid(_target) and _target.has_method("tows") and bool(_target.call("tows"))


## On the rope to an enemy that reels you in for a hook punch (not one that holds the
## rope still as a swing point: holds_rope(), like a friend online, see FriendRopeBody).
func _pulled_to_enemy() -> bool:
	if _punch_target == null or _target != _punch_target or not is_instance_valid(_target):
		return false
	return not (_target.has_method("holds_rope") and _target.call("holds_rope"))


## Reached the hook point. An enemy: brake so you land in punch range (hook punch
## window opens; an enemy that holds the rope, like a floater, doesn't brake you). Anywhere else
## you keep arrive_keep of your speed: over a ledge's rim it goes on across the top, and at a
## wall you pop up so you clear the edge instead of sticking.
func _arrive() -> void:
	var v := player.velocity
	if friend_mode == "anchor":   # reached a friend: stop beside them
		v *= enemy_arrive_keep
	elif _punch_target != null and _target == _punch_target:
		_punch_t = hook_punch_window
		if _pulled_to_enemy():
			v *= enemy_arrive_keep
	else:
		if _rim_out != Vector3.ZERO:   # came up over a rim: onto the ledge, not on up past it
			var on := Vector3(v.x, 0.0, v.z)
			on = on.normalized() if on.length() > 1.0 and on.normalized().dot(-_rim_out) > 0.3 else -_rim_out
			v = on * v.length()
		v *= arrive_keep
		if _rim_out != Vector3.ZERO or (anchor.y > _body_point().y - 0.3 and _normal.y > -0.5):   # a wall or a top, not a ceiling
			v.y = maxf(v.y, ledge_pop)
	player.velocity = v
	release(false, &"arrived")


## You bumped into something right at the hook point (last step's contacts).
func _touching_anchor() -> bool:
	for i in player.get_slide_collision_count():
		var c := player.get_slide_collision(i)
		for j in c.get_collision_count():
			if c.get_position(j).distance_to(anchor) < 1.0:
				return true
	return false


func _body_point() -> Vector3:
	return player.global_position + Vector3.UP * 1.0


## Left hand, a little below the view: where the rope starts.
func _hand() -> Vector3:
	return player.camera.global_transform * Vector3(-0.3, -0.25, -0.7)


## The rings of directions searched around the crosshair: [share of aim_assist_deg, how many].
const RINGS := [[0.34, 6], [0.67, 10], [1.0, 14]]


## Where the hook would catch now (ray-result-like: position, normal, collider, plus "how":
## aim / assist / ledge), or {}. Only things you can see from your eye count.
## - An enemy dead under the crosshair, else the one nearest it within enemy_first_deg (enemy_first).
## - Then what's dead under the crosshair wins - unless ledge_pick finds a ledge top near the
##   crosshair at less than half its distance (you aimed just past a near ledge, and the far
##   building behind it was what the crosshair touched).
## - Dead on a wall no further than ledge_up under its top: that top (ledge_pick).
## - Nothing dead under it: the nearest thing within aim_assist_deg, where ledge tops (a wall
##   hit just under a walkable top catches on that top) and enemies count as nearer.
## What the hook would catch now, or {} - also when it is under Minimum Range (too_close says so).
func _find_target() -> Dictionary:
	too_close = false
	if min_range > 0.0:
		var cam := player.camera.global_transform
		var under := _ray(player.get_world_3d().direct_space_state, cam.origin, cam.origin - cam.basis.z * min_range, _hook_mask())
		if not under.is_empty():   # (anything solid under the crosshair that close: no shot)
			too_close = true
			return {}
	var hit := _pick_target()
	if min_range > 0.0 and not hit.is_empty() and player.camera.global_position.distance_to(hit["position"]) < min_range:
		too_close = true
		return {}
	return hit


func _pick_target() -> Dictionary:
	var cam := player.camera.global_transform
	var space := player.get_world_3d().direct_space_state
	var eye := cam.origin
	var fwd := -cam.basis.z
	var mask := _hook_mask()
	var straight := _ray(space, eye, eye + fwd * grapple_range, mask)
	if not Surface.allows_hit(straight, &"hook"):
		straight = {}   # (a no-hook surface under the crosshair: nothing to catch there)
	if not straight.is_empty():
		straight["how"] = "aim"
	var coarse := Pad.grapple_assist_mult if Pad.using_pad else 1.0   # a stick aims coarser
	if not straight.is_empty() and _would_parry(straight["collider"]):   # (right at it: that's what you meant)
		return straight
	if enemy_first and (straight.is_empty() or not _is_good(straight["collider"])):
		var foe := _enemy_near(space, eye, fwd, deg_to_rad(enemy_first_deg * coarse))
		if not foe.is_empty():
			return foe
	var cone := deg_to_rad(aim_assist_deg * coarse)
	if cone <= 0.0 or (not straight.is_empty() and not ledge_pick):
		return straight
	var found := []   # [angle, hit], nearest the crosshair first
	for r in RINGS.size():
		var a: float = cone * float(RINGS[r][0])
		var n: int = RINGS[r][1]
		for i in n:
			var t := TAU * (float(i) + 0.5 * float(r % 2)) / float(n)   # rings staggered: no gaps lined up
			var d := fwd.rotated((cam.basis.x * cos(t) + cam.basis.y * sin(t)).normalized(), a)
			var h := _ray(space, eye, eye + d * grapple_range, mask)
			# (A surface the ray only grazes - the wall you run along - isn't something you were
			# aiming near: help never pulls you sideways onto it.)
			if not h.is_empty() and absf((h["normal"] as Vector3).dot(d)) > 0.2 and not _would_parry(h["collider"]):
				found.append([a, h])
	var feet := player.global_position.y
	var best := straight
	if straight.is_empty():
		best = _nearest_in_cone(space, eye, found, feet)
	# Plain wall or floor far behind (dead on or not): a ledge in the cone at less than half
	# its distance is what you were going for. (An enemy or a friend you aim at stays your pick.)
	if ledge_pick and not best.is_empty() and best["how"] != "ledge" and not _is_good(best["collider"]):
		var near := eye.distance_to(best["position"]) * near_ledge
		for f: Array in found:
			var h: Dictionary = f[1]
			if eye.distance_to(h["position"]) < near:
				var ledge := _ledge(space, eye, h, feet)
				if not ledge.is_empty():
					return ledge
		# Dead on a wall just under its own top (ledge_up): the top.
		if best["how"] == "aim" and absf((best["normal"] as Vector3).y) < 0.5:
			var own := _ledge(space, eye, best, feet)
			if not own.is_empty():
				return own
	return best


## The living enemy whose body is nearest the crosshair, within `cone` (radians), in reach and in
## view: the catch point on it, or {}. (Asked of the enemies themselves: the rings' rays slip past
## a thin one.)
func _enemy_near(space: PhysicsDirectSpaceState3D, eye: Vector3, fwd: Vector3, cone: float) -> Dictionary:
	var near := []   # [angle off its body's edge, enemy, the point of its body nearest the crosshair]
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if not e is Node3D or not Combat.is_alive(e) or _would_parry(e):
			continue
		var c := Combat.hit_capsule(e)
		var p := Geometry3D.get_closest_points_between_segments(eye, eye + fwd * grapple_range, c[0], c[1])[1]
		var dist := eye.distance_to(p)
		if dist < 0.1 or dist > grapple_range + float(c[2]):
			continue
		var off := maxf(fwd.angle_to(p - eye) - atan(float(c[2]) / dist), 0.0)
		if off <= cone:
			near.append([off, e, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for n: Array in near:
		for p: Vector3 in [n[2], Combat.center(n[1])]:   # (that point behind a low wall: its middle may still show)
			var h := _ray(space, eye, eye + (p - eye).normalized() * grapple_range)
			if h.is_empty() or not Surface.allows_hit(h, &"hook"):
				continue
			var col := h["collider"] as Node
			if col != null and (col == n[1] or (n[1] as Node).is_ancestor_of(col)):
				h["how"] = "enemy"
				return h
	return {}


## Nothing dead under the crosshair: the best thing in the cone, nearest the crosshair, where
## a ledge top or an enemy counts as ledge_weight as far off.
func _nearest_in_cone(space: PhysicsDirectSpaceState3D, eye: Vector3, found: Array, feet: float) -> Dictionary:
	var best := {}
	var best_score := INF
	for f: Array in found:
		var a: float = f[0]
		if a * (ledge_weight if ledge_pick else 1.0) >= best_score:
			break   # nothing further out can win any more
		var h: Dictionary = f[1]
		var good := {}
		if ledge_pick:
			good = h.duplicate() if _is_good(h["collider"]) else _ledge(space, eye, h, feet)
		if good.is_empty() and not Surface.allows_hit(h, &"hook"):
			continue   # a no-hook surface (its top might still be a ledge: above)
		var score := a * ledge_weight if not good.is_empty() else a
		if score < best_score:
			best_score = score
			best = good if not good.is_empty() else h
			if good.is_empty():
				best["how"] = "assist"
			elif not good.has("how"):
				best["how"] = "assist"   # an enemy near the crosshair
	return best


## If this hit is on a ledge you'd want (a walkable top above your feet, or a wall face just
## under one), the catch point on that top, ledge_in in from the rim; else {}. The point has
## to be in view from your eye (never through a wall, never under a roof).
func _ledge(space: PhysicsDirectSpaceState3D, eye: Vector3, h: Dictionary, feet: float) -> Dictionary:
	var p: Vector3 = h["position"]
	var n: Vector3 = h["normal"]
	var top := {}
	var out := Vector3.ZERO   # (which way is off the ledge, for the way up over its rim)
	if n.y > 0.7:
		top = h   # the top itself (seen: a ray from your eye found it)
	elif absf(n.y) < 0.5:   # a wall: is there a top just above, a little way in?
		var flat := Vector3(n.x, 0.0, n.z).normalized()
		out = flat
		var from := p - flat * ledge_in + Vector3.UP * (ledge_up + 0.1)
		top = _ray(space, from, from + Vector3.DOWN * (ledge_up + 0.2))
		if top.is_empty() or (top["normal"] as Vector3).y <= 0.7 or (top["position"] as Vector3).y < p.y - 0.05:
			return {}
		# The wall really ends there: open air over the top from just outside the rim (not a
		# floor behind a wall that goes on up), and that spot is in view from your eye.
		var top_y: float = (top["position"] as Vector3).y + 0.1
		var rim := Vector3(p.x, top_y, p.z) + flat * 0.1
		if not _ray(space, rim, Vector3(p.x, top_y, p.z) - flat * ledge_in).is_empty():
			return {}
		var seen := _ray(space, eye, rim)
		if not seen.is_empty() and (seen["position"] as Vector3).distance_to(rim) > 0.15:
			return {}
	else:
		return {}
	if not Surface.allows_hit(top, &"hook"):
		return {}   # (a top you can't hook)
	var at: Vector3 = top["position"]
	if at.y < feet + 0.5 or eye.distance_to(at) > grapple_range:
		return {}   # a floor at your level (or out of reach): not a ledge to go for
	return {"position": at, "normal": Vector3.UP, "collider": top["collider"], "shape": top.get("shape", -1), "how": "ledge", "out": out}


## An enemy or a friend (online): a catch worth more than plain wall, like a ledge.
func _is_good(n: Object) -> bool:
	return n is FriendRopeBody or _is_enemy(n)


## What the hook catches on: the level and enemies (layer 1), and friends online (their rope bodies).
func _hook_mask() -> int:
	return Layers.SOLID | (Layers.FRIEND_ROPE if friend_hook else 0)


func _is_enemy(n: Object) -> bool:
	var node := n as Node
	for i in 3:
		if node == null:
			return false
		if node.is_in_group("enemies"):
			return true
		node = node.get_parent()
	return false


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask := Layers.SOLID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = mask
	q.exclude = [player.get_rid()]
	return space.intersect_ray(q)


static var _snag_shape: SphereShape3D


## A miss in flight: it catches the first edge or wall it passes within snag_distance of (a
## ledge it brushes catches on its top). Not right by your hand (the wall you run along).
func _try_snag() -> void:
	if snag_distance <= 0.0:
		return
	var eye := player.camera.global_position
	if _head.distance_to(eye) < 3.0:
		return
	if _snag_shape == null:
		_snag_shape = SphereShape3D.new()
	_snag_shape.radius = snag_distance
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _snag_shape
	q.transform = Transform3D(Basis.IDENTITY, _snag_from)
	q.motion = _head - _snag_from
	q.collision_mask = _hook_mask()
	q.exclude = [player.get_rid()]
	var frac := space.cast_motion(q)
	if frac.is_empty() or frac[1] >= 1.0:
		return
	q.transform = Transform3D(Basis.IDENTITY, _snag_from + q.motion * frac[1])
	q.motion = Vector3.ZERO
	var info := space.get_rest_info(q)
	if info.is_empty():
		return
	# Only what's ahead of it facing back (a wall in front, a block's face) or an edge/top it
	# passes over: never a wall running alongside you, never the underside of something.
	var n: Vector3 = info["normal"]
	var travel := (anchor - _snag_from).normalized()
	if n.dot(-travel) < 0.35 and n.y < 0.6:
		return
	var hit := {"position": info["point"], "normal": n, "collider": instance_from_id(info["collider_id"]), "shape": info.get("shape", -1)}
	var ledge := _ledge(space, eye, hit, player.global_position.y)
	if ledge.is_empty() and not Surface.allows_hit(hit, &"hook"):
		return   # brushed a no-hook surface: flies on
	_aim_at(ledge if not ledge.is_empty() else hit)
	_head = _snag_from + (_head - _snag_from) * frac[1]
	_fly_from = maxf(_head.distance_to(anchor), 0.1)
	last_catch = "snag"


# ---------------------------------------------------------------- what the look asks (HookGear)

## Where the rope's far end is this very frame (the hook moves once a physics step: this is in between).
func seen_end() -> Vector3:
	if state == HOOKED:
		if _target != null and is_instance_valid(_target) and _target.is_inside_tree():
			return _target.get_global_transform_interpolated() * _local
		return bite_point()
	return _head_was.lerp(_head, Engine.get_physics_interpolation_fraction())


## Where the claw bites: the hook point, or the rim of a ledge top you came at from below (on top of it you wouldn't see it).
func bite_point() -> Vector3:
	return anchor + _rim_out * ledge_in if _rim_out != Vector3.ZERO else anchor


## The way off what it bit (sparks and pieces fly there).
func bite_out() -> Vector3:
	return (_rim_out + Vector3.UP * 0.6).normalized() if _rim_out != Vector3.ZERO else _normal


## The way the claw points, holding on: into what it bit, and a little along the chain. On a rim: over the edge.
func bite_way() -> Vector3:
	if _rim_out != Vector3.ZERO:
		return (-_rim_out + Vector3.DOWN * 0.35).normalized()
	var along := (anchor - _body_point()).normalized()
	var way := along - _normal * 0.8
	return way.normalized() if way.length() > 0.1 else along


## How far the rope hangs through, in metres (you swing nearer than it is long).
func rope_slack() -> float:
	if state != HOOKED or is_reeling() or _rope_len <= 0.0:
		return 0.0
	return clampf((_rope_len - _body_point().distance_to(anchor)) * 0.5, 0.0, 1.5)


func _update_visuals(delta: float) -> void:
	_time += delta
	_snap_t += delta
	if chain_hook:   # (HookGear draws it)
		_rope.visible = false
		_hook.visible = false
		_rope_up = 0.0
		return
	var vis := state != IDLE
	_rope.visible = vis
	_hook.visible = vis
	if vis:
		_rope_up = minf(_rope_up + delta / Fx.rope_fade_in, 1.0) if Fx.rope_fade_in > 0.0 else 1.0
		_rope_end = anchor if state == HOOKED else _head
	else:   # (let go: it fades where it was)
		_rope_up = maxf(_rope_up - delta / Fx.rope_fade_out, 0.0) if Fx.rope_fade_out > 0.0 else 0.0
		if _rope_up <= 0.0:
			return
		_rope.visible = true
		_hook.visible = true
	_rope.transparency = 1.0 - Fx.rope_opacity * rope_color.a * _rope_up
	_hook.transparency = _rope.transparency
	var head := _rope_end
	var from := _hand()
	var span := head - from
	var span_len := span.length()
	if span_len < 0.01:
		_rope.visible = false
		return
	_hook.global_position = head
	_rope.global_transform = Transform3D.IDENTITY
	var cam := player.camera.global_position
	var axis := span / span_len
	var across := axis.cross(cam - (from + span * 0.5))   # sideways on screen
	across = across.normalized() if across.length_squared() > 1e-6 else Vector3.RIGHT
	var reeling := state == HOOKED and is_reeling()
	var width := 0.018 if reeling else 0.028
	var n := 28 if living_rope else 1
	# Shape: the hook flies out with a wave that settles as it gets there; the catch twangs;
	# reeling shivers under tension; swinging closer than the rope's length sags.
	var wave := 0.0
	var twang := 0.0
	var sag := 0.0
	var sweet := sweet_quality() if living_rope else 0.0   # the rope hums tighter as you near the sweet spot
	if living_rope:
		if state == FLYING:
			var left := clampf(head.distance_to(anchor) / maxf(_fly_from, 0.1), 0.0, 1.0)
			wave = 0.18 * (0.3 + 0.7 * left)
		elif state == RETRACTING:
			wave = 0.12
		elif state == HOOKED:
			var k := clampf(1.0 - _snap_t / 0.18, 0.0, 1.0)
			twang = 0.12 * k * k
			if not reeling and _rope_len > 0.0:
				sag = clampf((_rope_len - _body_point().distance_to(anchor)) * 0.5, 0.0, 1.5)
	_rope_mesh.clear_surfaces()
	_rope_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var prev := from
	for i in n + 1:
		var t := float(i) / n
		var p := from + span * t
		if living_rope and i > 0 and i < n:
			var env := sin(PI * t)
			p += across * (wave * env * sin(t * TAU * 2.0 - _time * 30.0))
			p += across * (twang * env * sin(3.0 * PI * t + _time * 60.0))
			if reeling:
				p += across * (0.008 * env * sin(_time * 90.0 + t * 40.0))
			p += across * (0.02 * sweet * env * sin(_time * 120.0 + t * 55.0))
			p += Vector3.DOWN * (sag * 4.0 * t * (1.0 - t))
		var tangent := (p - prev) if i > 0 else axis
		prev = p
		var side := tangent.cross(cam - p)
		side = side.normalized() * width * 0.5 if side.length_squared() > 1e-8 else across * width * 0.5
		_rope_mesh.surface_add_vertex(p - side)
		_rope_mesh.surface_add_vertex(p + side)
	_rope_mesh.surface_end()


## A friend's hook: its sounds where they are (the rope between friends is NetRope's).
func show_remote(kind: String, _args: Array, _r: Node3D, at: Vector3) -> void:
	match kind:
		"hook_fire":
			Sfx.play("hook_fire", at)
		"hook_hit":
			Sfx.play("hook_hit", at)


## Its own sounds (from _ready).
func _bind_sounds() -> void:
	fired.connect(func() -> void: Sfx.play("hook_fire"))
	attached.connect(func(_d: float) -> void: Sfx.play("hook_hit"))
	released.connect(func() -> void: Sfx.play("hook_release"))
	slingshot_fired.connect(func(_b: float) -> void: Sfx.play("hook_release", null, 1.4, 1.7))


## On the HUD (it calls this while it draws, as it does a held weapon's): an amber ring on the
## crosshair when something is in hook range (show_ring), and an extremely faint amber speck
## where the hook would catch (catch_cue).
func draw_meter(_hud: Hud, cv: CanvasItem, c: Vector2, outline: Color) -> void:
	if not enabled:
		return
	var ready := aim_hit and cooldown_left() <= 0.0
	if show_ring:
		var amber := hook_ring_color
		if ready:
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, outline, 4.0)
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.9), 2.0)
		elif is_pulling():
			cv.draw_arc(c, 19.0, 0.0, TAU, 32, Color(amber, 0.5), 2.0)
	if catch_cue and ready:
		var cam: Camera3D = player.camera
		if not cam.is_position_behind(aim_point):
			UiStyle.dot(cv, (cv as Control).get_transform().affine_inverse() * cam.unproject_position(aim_point), 1.6, Color(hook_ring_color.lightened(0.1), 0.4))


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var swing := {swing_mode = [true]}
	var sling := {slingshot = [true]}
	var gears := {chain_hook = [true]}
	return {
		chain_size = gears, claw_size = gears, launcher_size = gears, launcher_smoke = gears,
		rope_color = {chain_hook = [false]},
		enemy_first_deg = {enemy_first = [true]},
		ledge_weight = {ledge_pick = [true]}, near_ledge = {ledge_pick = [true]},
		swing_gravity = swing, swing_timeout = swing,
		max_swing_time = {swing_mode = [true], swing_timeout = [true]},
		slingshot_boost = sling, slingshot_up = sling,
		rope_dash_speed = {rope_dash = [true]},
		hook_punch_mult = {hook_punch = [true]}, hook_stagger = {hook_punch = [true]},
	}


func _init() -> void:
	id = &"grapple"
	title = "Grappling hook"
	lab_section = "Grapple"
	lab_tab = "Movement"
	phase = Phase.LATE   # (last of the LATE moves: after a dash decided what it does with the rope)


## Its own counters in the run recording (Telemetry calls this on your own player only).
func bind_telemetry() -> void:
	attached.connect(func(d: float) -> void:   # how = aim / assist / ledge / snag / buffer (the aim help that caught it)
		Telemetry.count("grapples")
		Telemetry.count("grapple_" + last_catch)
		if friend_mode != "":   # (a friend: what the rope did - anchor, tow, catch, yank, drag)
			Telemetry.count("rope_friend_" + friend_mode)
		Telemetry.log_event("grapple", {"dist": snappedf(d, 0.1), "how": last_catch, "friend": friend_mode}))
	ended.connect(func(why: StringName) -> void:
		Telemetry.log_event("grapple_end", {"why": why, "left": snappedf(anchor.distance_to(_body_point()), 0.1), "speed": snappedf(player.velocity.length(), 0.1), "t_on": snappedf(_hooked_t, 0.01)}))
	fired.connect(func() -> void: Telemetry.count("grapple_shots"))
	missed.connect(func() -> void: Telemetry.count("grapple_misses"); Telemetry.log_event("grapple_miss"))
