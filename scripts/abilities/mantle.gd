class_name Mantle
extends Ability
## Climbing a ledge: in the air, move into a wall whose top you can almost reach and you
## pull yourself up onto it (mostly up first, then over the lip). While climbing nothing can
## hurt you, and the climb takes over your whole step. Jump pads don't break it.

@export_group("Mantle")
@export var mantle_enabled := true   ## climb up ledges you can almost reach by moving into them
@export var mantle_reach := 1.6           ## the highest ledge you can climb, in metres from your feet
@export var mantle_min_height := 0.25    ## ledges lower than this (metres) you just step or jump over instead of climbing
@export var mantle_time := 0.24   ## how long a climb takes, in seconds
@export var mantle_time_by_height := false   ## a low ledge takes less time than a high one: mantle_time is then for the highest ledge you can climb (off: every ledge takes the same time)

@export_group("Grabbing the ledge")
@export_range(0.05, 2.0, 0.05) var mantle_grab_from := 0.4   ## how far from the wall (metres) you already grab the ledge. More = it catches you earlier when you come in fast, less = you have to touch the wall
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


func tick(delta: float, _on_floor: bool) -> void:
	_cd = maxf(_cd - delta, 0.0)


## Airborne + pushing into a wall whose top is within reach -> climb onto it.
func try_start(on_floor: bool, _hvel: Vector3, wish: Vector3) -> void:
	if (on_floor and not mantle_from_ground) or player.abilities.busy(self):
		return
	if not mantle_enabled or _cd > 0.0 or wish == Vector3.ZERO or player.is_low():
		return
	if mantle_hold_jump and not Input.is_action_pressed("jump"):
		return
	var xf := player.global_transform
	var wall := KinematicCollision3D.new()
	if not player.test_move(xf, wish * mantle_grab_from, wall):
		return   # nothing in front
	var pos := player.global_position
	var ahead := 0.75 if mantle_grab_from <= 0.4 else wall.get_travel().length() + 0.6   # (from further off: just past the wall's edge)
	var probe := pos + wish * ahead
	var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (mantle_reach + 0.05), probe + Vector3.UP * mantle_min_height)
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return
	var ledge: Vector3 = hit["position"] + Vector3.UP * 0.03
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
	_takes = maxf(mantle_time * share, 0.01)
	_dir = wish
	_speed_in = Vector2(player.velocity.x, player.velocity.z).length()
	_climbing = true
	player.grapple.release()
	player.velocity = Vector3.ZERO
	player.wallrun.stop()
	player.camera.land_impulse(mantle_bump)
	mantle_side = -mantle_side
	player.mantled.emit()


func owns_step() -> bool:
	return _climbing


## Scripted climb: mostly up first, then over the lip.
func step(delta: float) -> void:
	_t = minf(_t + delta / _takes, 1.0)
	var up_t := ease(clampf(_t / 0.7, 0.0, 1.0), 0.4)
	var fwd_t := ease(clampf((_t - 0.4) / 0.6, 0.0, 1.0), 0.6)
	player.global_position = Vector3(lerpf(_from.x, _to.x, fwd_t), lerpf(_from.y, _to.y, up_t), lerpf(_from.z, _to.z, fwd_t))
	if _t >= 1.0:
		_climbing = false
		_cd = mantle_rest
		if mantle_exit_look:
			_dir = _keys_now(_dir)
		var out := maxf(_speed_in * mantle_keep_speed, mantle_exit_speed)
		player.velocity = _dir * out
		player.mark_on_floor()
		if mantle_hop > 0.0:   # (a throw: the ground under you doesn't eat it)
			player.launch(player.velocity + Vector3.UP * mantle_hop)
		Telemetry.log_event("mantle", {"h": snappedf(_to.y - _from.y, 0.01), "in": snappedf(_speed_in, 0.1), "out": snappedf(out, 0.1), "took": snappedf(_takes, 0.01)})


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
func cancel() -> void:
	pass


func reset() -> void:
	_climbing = false
