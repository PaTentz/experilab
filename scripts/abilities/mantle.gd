class_name Mantle
extends Ability
## Climbing a ledge: in the air, move into a wall whose top you can almost reach and you
## pull yourself up onto it (mostly up first, then over the lip). While climbing nothing can
## hurt you, and the climb takes over your whole step. Jump pads don't break it.
## The rule (user, 2026-12-15): "mantling should never feel like you re losing speed". So a climb is
## never slower than you came in (try_start: _takes), runs into the speed you come out with (step:
## _push), and a wall that stopped you before it doesn't count (hit_wall). The faster you come, the
## earlier you grab (mantle_grab_ahead), so you rise toward the ledge instead of hitting the wall, and a
## dash goes straight into the climb.

@export_group("Mantle")
@export var mantle_enabled := true   ## climb up ledges you can almost reach by moving into them
@export var mantle_reach := 1.6           ## the highest ledge you can climb, in metres from your feet
@export var mantle_min_height := 0.25    ## ledges lower than this (metres) you just step or jump over instead of climbing
@export var mantle_time := 0.24   ## how long a climb takes, in seconds (coming in faster than your run speed it takes less: mantle_speed_time)
@export_range(0.0, 1.0, 0.05) var mantle_speed_time := 1.0   ## how much your speed shortens the climb. 1 = you never climb slower than you came in (twice your run speed takes at most half the time), 0 = the climb always takes mantle_time
@export_range(0.0, 1.0, 0.05) var mantle_remember := 0.25   ## hitting the wall stops you: while you slide up it and for this many seconds after, a climb still counts the speed you came in with, and gives it back at the top. 0 = only the speed you have left when you grab the ledge
@export var mantle_time_by_height := false   ## a low ledge takes less time than a high one: mantle_time is then for the highest ledge you can climb (off: every ledge takes the same time)

@export_group("Grabbing the ledge")
@export_range(0.05, 2.0, 0.05) var mantle_grab_from := 0.4   ## how far from the wall (metres) you already grab the ledge. More = it catches you earlier when you come in fast, less = you have to touch the wall
@export_range(0.0, 0.2, 0.01) var mantle_grab_ahead := 0.05   ## the faster you come, the earlier you grab: this many seconds before you would hit the wall. More = you start rising further away from it, 0 = only mantle_grab_from counts. A ledge your jump clears by itself is never grabbed
@export var mantle_from_ground := false   ## walking into a ledge climbs it too, without a jump (off: only in the air)
@export var mantle_hold_jump := false   ## you only climb while you hold jump, so a ledge never grabs you when you didn't want it (off: moving into it is enough)
@export_range(0.0, 1.0, 0.05) var mantle_rest := 0.3   ## seconds after a climb before you can climb again. Less = quick climbs up stacked ledges

@export_group("Coming over the top")
@export var mantle_exit_speed := 7.0     ## the forward speed (m/s) you have at least when you come over the top
@export_range(0.0, 1.5, 0.05) var mantle_keep_speed := 1.0   ## how much of the speed you came in with you get back at the top (1 = all of it, 1.2 = 20% more, 0 = only mantle_exit_speed). Below your run speed the ground brings you up to it anyway
@export_range(0.0, 20.0, 0.5) var mantle_hop := 0.0   ## coming over the top throws you up this fast (m/s), so you fly on instead of landing on the ledge. 0 = you land on it
@export var mantle_exit_look := false   ## you come out where your movement keys and your view point now (off: the way you were going when you grabbed the ledge)

@export_group("Look of the climb")
@export var mantle_feel := true          ## climbing has a camera nod and roll, the gun dips out of the way, and a grab sound (off: just a small dip)
@export var mantle_nod_deg := 7.0        ## how far the camera looks down as you grab the ledge, in degrees
@export var mantle_roll_deg := 6.0       ## how far the camera rolls during a climb, in degrees (alternating sides, like hand over hand)
@export_range(0.0, 15.0, 0.5) var mantle_bump := 5.0   ## how hard the view dips when you grab the ledge. Less = smoother, better with very short climbs; 0 = no dip

var mantle_side := 1.0   ## which side the climb rolls toward (flips every mantle; camera and gun read it)
var _climbing := false
var _t := 0.0
var _cd := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _dir := Vector3.ZERO
var _speed_in := 0.0
var _short := 1.0   ## shortened()
var _push := 0.6    ## how the way over the lip speeds up (ease: above 1 = slow, then fast)
var _gap := 0.0     ## how much of the way over is still before the wall (you cover it while rising)
var _wall_speed := 0.0   ## how fast you were when a wall stopped you (hit_wall), and...
var _wall_keep := 0.0    ## ...how much of that you may get back at the top
var _wall_t := 0.0       ## seconds that still counts
var _takes := 0.24   ## how long this climb takes (mantle_time_by_height)


func _init() -> void:
	id = &"mantle"
	title = "mantle"
	lab_section = "Mantle"
	phase = Phase.EARLY


func state_flags() -> int:
	return PlayerState.CLIMBING if active() else 0


func active() -> bool:
	return _climbing


## 0..1 along the climb while climbing (camera and gun follow it), 0 otherwise.
func phase_t() -> float:
	return _t if _climbing else 0.0


func tick(delta: float, on_floor: bool) -> void:
	_cd = maxf(_cd - delta, 0.0)
	if not on_floor and player.is_on_wall() and not player.wallrun.active() and _wall_t > 0.0:
		return   # (still going up the wall you hit: it keeps counting)
	_wall_t = maxf(_wall_t - delta, 0.0)


## A wall just stopped you, going `speed` m/s; `keep` of it is yours to get back (a dash's own
## speed isn't: only what it leaves you with).
func hit_wall(speed: float, keep: float) -> void:
	if _wall_t > 0.0 and speed < _wall_speed:
		return   # (pressing on against the wall: the hit itself counts)
	_wall_speed = speed
	_wall_keep = keep
	_wall_t = mantle_remember


## 1 = a climb at its full time; less the more your speed shortens this one (the view moves less too).
func shortened() -> float:
	return _short


## Airborne + pushing into a wall whose top is within reach -> climb onto it.
func try_start(on_floor: bool, _hvel: Vector3, wish: Vector3) -> void:
	if (on_floor and not mantle_from_ground) or (player.abilities.busy(self) and not player.is_dashing()):   # (a dash runs into the climb)
		return
	if not mantle_enabled or player.dash.stops_all() or _cd > 0.0 or wish == Vector3.ZERO or player.is_low():
		return
	if player.grapple != null and player.grapple.is_pulling() and not player.grapple.hauling():
		return   # (on your rope: it takes you where you hooked, a ledge on the way doesn't grab you off it)
	if mantle_hold_jump and not Input.is_action_pressed("jump"):
		return
	var xf := player.global_transform
	var wall := KinematicCollision3D.new()
	var toward := maxf(Vector2(player.velocity.x, player.velocity.z).dot(Vector2(wish.x, wish.z)), 0.0)
	if not player.test_move(xf, wish * maxf(mantle_grab_from, toward * mantle_grab_ahead), wall):
		return   # nothing in front
	if wall.get_collider() is CharacterBody3D:
		return   # (an enemy is no ledge)
	var pos := player.global_position
	var gap := wall.get_travel().length()   # what's left to the wall
	var ahead := maxf(0.75, gap + 0.6)   # (just past its edge, also from further off)
	var probe := pos + wish * ahead
	var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (mantle_reach + 0.05), probe + Vector3.UP * mantle_min_height)
	q.collision_mask = Layers.SOLID
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7 or hit["collider"] is CharacterBody3D:
		return
	var ledge: Vector3 = hit["position"] + Vector3.UP * 0.03
	# Your jump clears it by itself: fly on.
	if gap > 0.05 and toward > 0.1 and not on_floor:
		var t := gap / toward
		if player.velocity.y * t - 0.5 * player.rise_gravity() * t * t > ledge.y - pos.y:
			return
	# Room to rise straight up, then room to stand on the ledge.
	if player.test_move(xf, Vector3.UP * (ledge.y - pos.y)):
		return
	var up_xf := xf.translated(Vector3.UP * (ledge.y - pos.y))
	if player.test_move(up_xf, Vector3(ledge.x - pos.x, 0.0, ledge.z - pos.z)):
		return
	_from = pos
	_to = ledge
	_t = 0.0
	var share := clampf((ledge.y - pos.y) / maxf(mantle_reach, 0.1), 0.2, 1.0) if mantle_time_by_height else 1.0
	_dir = wish
	_speed_in = Vector2(player.velocity.x, player.velocity.z).length()
	var came_at := _speed_in
	if player.is_dashing():   # (its speed makes the climb short; what it leaves you with is yours at the top)
		_speed_in = minf(_speed_in, player.dash.exit_speed())
		player.dash.cancel()
	if _wall_t > 0.0:
		came_at = maxf(came_at, _wall_speed)
		_speed_in = maxf(_speed_in, _wall_keep)
		_wall_t = 0.0
	# The climb's full time, and the one that loses no speed: shorter by how much faster than a run you
	# came, and never longer than its way (up and over) takes at the speed you came, or flew up, with.
	var over := Vector2(ledge.x - pos.x, ledge.z - pos.z).length()
	var up := ledge.y - pos.y
	gap = minf(gap * 0.95, over)
	if player.test_move(xf, wish * gap + Vector3.UP * up):   # (something in between: straight up first)
		gap = 0.0
	_gap = gap / maxf(over, 0.01)
	var full := maxf(mantle_time * share, 0.01)
	var quick := minf(full / maxf(came_at / maxf(player.run_speed, 0.1), 1.0), (Vector2(gap, up).length() + over - gap) / maxf(maxf(came_at, player.velocity.y), 0.1))
	_takes = maxf(lerpf(full, quick, mantle_speed_time), minf(full, 0.03))
	_short = _takes / full
	# Over the lip you speed up into what you come out with (no slowing down and then a jump in speed).
	_push = clampf(_out() * 0.6 * _takes / maxf(over - gap, 0.1), 0.6, 3.0)
	_climbing = true
	player.grapple.release()
	player.velocity = Vector3.ZERO
	player.wallrun.stop()
	player.camera.dip(mantle_bump * _short * 0.25)
	mantle_side = -mantle_side
	player.mantled.emit()


func owns_step() -> bool:
	return _climbing


## Scripted climb: up, going toward the wall all the while, then over the lip.
func step(delta: float) -> void:
	_t = minf(_t + delta / _takes, 1.0)
	var up_t := ease(clampf(_t / 0.7, 0.0, 1.0), 0.4)
	var fwd_t := _gap * clampf(_t / 0.7, 0.0, 1.0) + (1.0 - _gap) * (ease(clampf((_t - 0.4) / 0.6, 0.0, 1.0), _push))
	player.global_position = Vector3(lerpf(_from.x, _to.x, fwd_t), lerpf(_from.y, _to.y, up_t), lerpf(_from.z, _to.z, fwd_t))
	if _t >= 1.0:
		_climbing = false
		_cd = mantle_rest
		if mantle_exit_look:
			_dir = _keys_now(_dir)
		var out := _out()
		player.velocity = _dir * out
		player.mark_on_floor()
		if mantle_hop > 0.0:   # (a throw: the ground under you doesn't eat it)
			player.launch(player.velocity + Vector3.UP * mantle_hop)
		Telemetry.log_event("mantle", {"h": snappedf(_to.y - _from.y, 0.01), "in": snappedf(_speed_in, 0.1), "out": snappedf(out, 0.1), "took": snappedf(_takes, 0.01)})


## The speed you come over the top with.
func _out() -> float:
	return maxf(_speed_in * mantle_keep_speed, mantle_exit_speed)


## The way your movement keys point now, or `or_else` with none held.
func _keys_now(or_else: Vector3) -> Vector3:
	var k := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var w := player.global_basis * Vector3(k.x, 0.0, k.y)
	w.y = 0.0
	return w.normalized() if w.length_squared() > 0.001 else or_else


func stops_jumps() -> bool:
	return _climbing


func untouchable() -> bool:
	return _climbing


## (A jump pad or another move can't break a climb; only a respawn ends it.)
## (A jump pad mid-climb doesn't break the climb.)
func cancel() -> void:
	pass


## Knocked out of it (staggered, down, hands locked): you fall, the climb doesn't pick up again later.
func let_go() -> void:
	_climbing = false


func reset() -> void:
	_climbing = false
	_wall_t = 0.0
