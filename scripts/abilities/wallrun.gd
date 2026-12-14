class_name Wallrun
extends Ability
## Running along walls: in the air, moving along a wall fast enough, you stick to it for a
## moment and barely fall (it gives your double jump back). Jump next to any wall, running
## on it or not, and you kick off it, never losing speed.

@export_group("Wall")
@export var wallrun_min_speed := 7.0   ## you need to be moving at least this fast (m/s) to run along a wall
@export var wallrun_max_time := 1.4   ## the longest you can stay on a wall, in seconds
@export var wallrun_gravity_scale := 0.15   ## how much gravity pulls you down during a wall-run (0.15 = 15% of normal)
@export var wall_kick := 7.5   ## how hard jumping off a wall pushes you away from it (m/s)
@export var wall_jump_up := 7.5   ## how high jumping off a wall sends you (upward speed in m/s)

var wall_normal := Vector3.ZERO        ## the wall you're running on, pointing away from it (camera tilt, friends see you lean)
var last_wall_normal := Vector3.ZERO   ## the wall this step's probes found (zero: none; also the debug overlay)
var _running := false
var _time := 0.0   ## on walls since you last stood on the ground
var _cd := 0.0


func _init() -> void:
	id = &"wallrun"
	title = "wall-run"
	lab_section = "Wall-run"


func state_flags() -> int:
	return PlayerState.WALLRUN if active() else 0


func net_flags() -> int:
	if not active():
		return 0
	var f := RemotePlayer.F_WALLRUN
	if wall_normal.dot(player.global_basis.x) > 0.0:   # the wall pushes you right: it's on your left
		f |= RemotePlayer.F_WALL_LEFT
	return f


func active() -> bool:
	return _running


## Running on a wall never stops another move starting (a slam, a dash, a ledge climb).
func blocks_others() -> bool:
	return false


func tick(delta: float, on_floor: bool) -> void:
	if on_floor:
		_time = 0.0
	_cd = maxf(_cd - delta, 0.0)


func before_move(on_floor: bool, hvel: Vector3) -> Vector3:
	last_wall_normal = Vector3.ZERO if on_floor else _find_wall()
	if on_floor:
		_running = false
	return hvel


func air(delta: float, hvel: Vector3, wish: Vector3) -> Variant:
	var wall_n := last_wall_normal
	var along := hvel - wall_n * hvel.dot(wall_n)
	if wall_n != Vector3.ZERO and wish != Vector3.ZERO and _cd <= 0.0 \
			and _time < wallrun_max_time and along.length() > wallrun_min_speed:
		# Stick to the wall, keep speed, barely fall.
		if not _running:
			player.velocity.y = maxf(player.velocity.y, 2.0)
			player.wallran.emit(along.length())
		_running = true
		player.double_jump.refill()   # a wall gives the double jump back
		wall_normal = wall_n
		_time += delta
		player.velocity.y = maxf(player.velocity.y - player.gravity * wallrun_gravity_scale * delta, -1.5)
		return along.normalized() * maxf(along.length(), hvel.length() * 0.9)
	if _running:
		_cd = 0.2
	_running = false
	return null


## The wall kick: away from the wall and up, never slower than you were (or than running).
func jump(hvel: Vector3, _wish: Vector3) -> Variant:
	if last_wall_normal == Vector3.ZERO:
		return null
	var keep := maxf(hvel.length(), player.run_speed)
	hvel += last_wall_normal * wall_kick
	hvel = hvel.normalized() * maxf(hvel.length(), keep)
	player.velocity.y = wall_jump_up
	player.jump_done()
	_running = false
	_cd = 0.3
	player.camera.punch_fov(4.0)
	player.camera.add_trauma(0.15)
	return hvel


## Another move took over (a dash, a slam, a ledge climb): off the wall.
func stop() -> void:
	_running = false


## Off the grapple rope onto a wall: a fresh wall-run.
func fresh() -> void:
	_time = 0.0
	_cd = 0.0


## (A jump pad doesn't knock you off a wall by itself: the next step decides.)
func cancel() -> void:
	pass


func reset() -> void:
	_running = false
	_time = 0.0
	_cd = 0.0


func _find_wall() -> Vector3:
	var b := player.global_basis
	for d: Vector3 in [b.x, -b.x, -b.z, b.z]:
		var c := player.move_and_collide(d * 0.35, true)
		if c != null:
			var n := c.get_normal()
			var s := Surface.of(c.get_collider(), c.get_collider_shape_index())
			if s != null and not s.allows(&"wall_run"):
				continue   # a no-wall-run surface (docs/level_pieces.md): not a wall to run on or kick off
			if absf(n.y) < 0.3:
				return Vector3(n.x, 0.0, n.z).normalized()
	return Vector3.ZERO
