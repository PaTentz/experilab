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
@export var mantle_exit_speed := 7.0     ## the forward speed (m/s) you have at least when you come over the top
@export var mantle_feel := true          ## climbing has a camera nod and roll, the gun dips out of the way, and a grab sound (off: just a small dip)
@export var mantle_nod_deg := 7.0        ## how far the camera looks down as you grab the ledge, in degrees
@export var mantle_roll_deg := 6.0       ## how far the camera rolls during a climb, in degrees (alternating sides, like hand over hand)

var mantle_side := 1.0   ## which side the climb rolls toward (flips every mantle; camera and gun read it)
var _climbing := false
var _t := 0.0
var _cd := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _dir := Vector3.ZERO
var _speed_in := 0.0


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
	if on_floor or player.abilities.busy(self):
		return
	if not mantle_enabled or _cd > 0.0 or wish == Vector3.ZERO or player.is_low():
		return
	var xf := player.global_transform
	if not player.test_move(xf, wish * 0.4):
		return   # nothing in front
	var pos := player.global_position
	var probe := pos + wish * 0.75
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
	_dir = wish
	_speed_in = Vector2(player.velocity.x, player.velocity.z).length()
	_climbing = true
	player.grapple.release()
	player.velocity = Vector3.ZERO
	player.wallrun.stop()
	player.camera.land_impulse(5.0)
	mantle_side = -mantle_side
	player.mantled.emit()


func owns_step() -> bool:
	return _climbing


## Scripted climb: mostly up first, then over the lip.
func step(delta: float) -> void:
	_t = minf(_t + delta / mantle_time, 1.0)
	var up_t := ease(clampf(_t / 0.7, 0.0, 1.0), 0.4)
	var fwd_t := ease(clampf((_t - 0.4) / 0.6, 0.0, 1.0), 0.6)
	player.global_position = Vector3(lerpf(_from.x, _to.x, fwd_t), lerpf(_from.y, _to.y, up_t), lerpf(_from.z, _to.z, fwd_t))
	if _t >= 1.0:
		_climbing = false
		_cd = 0.3
		player.velocity = _dir * maxf(_speed_in, mantle_exit_speed)
		player.mark_on_floor()


func stops_jumps() -> bool:
	return _climbing


func untouchable() -> bool:
	return _climbing


## (A jump pad or another move can't break a climb; only a respawn ends it.)
func cancel() -> void:
	pass


func reset() -> void:
	_climbing = false
