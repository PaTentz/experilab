class_name Wallrun
extends Ability
## Running along walls: in the air, moving along a wall fast enough, you stick to it for a
## moment and barely fall (it gives your double jump back). Your movement keys steer you along the
## wall; forward and a look up or down runs you up or down it. Jump next to any wall, running
## on it or not, and you kick off it, never losing speed.

@export var wallrun_enabled := true     ## you run along walls. Off: a wall never holds you, you fall past it like past anything else (jumping off walls has its own switch)
@export var wall_jump_enabled := true   ## you can jump off a wall you're next to, running on it or not. Off: a jump there is only what you have left in the air (the saved jump, the double jump)

@export_group("Wall")
@export var wallrun_min_speed := 7.0   ## you need to be moving at least this fast (m/s) to run along a wall
@export var wallrun_max_time := 1.4   ## the longest you can stay on a wall, in seconds
@export var wallrun_gravity_scale := 0.15   ## how much gravity pulls you down during a wall-run (0.15 = 15% of normal)
@export_range(0.1, 1.0, 0.05) var wallrun_reach := 0.35   ## how close to a wall (metres) you have to be to run on it or kick off it. More = it catches you from further away, less = you have to touch it

@export_group("Steering on the wall")
@export_range(0.0, 200.0, 1.0) var wallrun_steer := 60.0   ## how strongly your movement keys drive you along the wall: they bring you up to speed, brake you and turn you around. More = you answer at once, less = heavier. 0 = no steering, you only keep the speed you came with
@export_range(0.0, 25.0, 0.5) var wallrun_climb := 8.0   ## hold forward and look up to run up the wall: how fast you climb (m/s) looking well up. 0 = no climbing
@export_range(0.0, 25.0, 0.5) var wallrun_dive := 8.0   ## hold forward and look down to run down the wall: how fast you go down (m/s) looking well down. 0 = looking down does nothing
@export_range(0.0, 60.0, 1.0) var wallrun_look_from := 12.0   ## how far up or down (degrees) you have to look before you start to climb or dive. More = you can look around (aim at enemies) without going up or down
@export_range(5.0, 89.0, 1.0) var wallrun_look_full := 40.0   ## looking this far up or down (degrees) gives the full climb or dive speed. Less = a small look is enough

@export_group("Speed on the wall")
@export_range(0.0, 40.0, 0.5) var wallrun_speed := 0.0   ## the wall brings you up to this speed (m/s) if you are slower. Steering uses it as your top speed there too. 0 = your run speed when you steer, and no push when you don't
@export_range(1.0, 200.0, 1.0) var wallrun_accel := 40.0   ## how quickly the wall brings you up to that speed. More = almost at once, less = it builds up

@export_group("Up and down on the wall")
@export_range(-20.0, 15.0, 0.5) var wallrun_start_up := 2.0   ## touching a wall lifts you at least this fast (m/s), even if you were falling. More = a hop up at the start, 0 = it only stops your fall, below 0 = you keep sinking (no faster than wallrun_max_fall)
@export_range(0.0, 60.0, 0.5) var wallrun_max_rise := 60.0   ## how fast (m/s) you can keep floating up a wall after jumping into it. Faster than this, normal gravity slows you first. Less = no more riding up the wall like a lift, 60 = no limit
@export_range(0.0, 20.0, 0.5) var wallrun_max_fall := 1.5   ## the fastest you sink while on a wall (m/s). More = you slide down it, 0 = you never sink

@export_group("Getting on and off")
@export var wallrun_let_go := false   ## pressing away from the wall lets go of it (off: any movement key keeps you on it)
@export_range(0.0, 1.0, 0.05) var wallrun_rest := 0.2   ## seconds after leaving a wall before you can run on one again. Less = walls catch you again sooner
@export var wallrun_fresh_run := true   ## every time you get on a wall after being off it (a wall jump, a dash away, a fall), you get the full Wallrun Max Time again, the same wall too. Off: the time on all walls adds up until you land
@export var wallrun_new_wall := false   ## a different wall gives you the full time again, even straight from one wall onto the next (off, with Full Time Each Wall-Run off too: the time on all walls adds up until you land)

@export_group("Wall kick")
@export var wall_kick := 7.5   ## how hard jumping off a wall pushes you away from it (m/s)
@export_range(0.0, 90.0, 1.0) var wall_kick_steer := 60.0   ## the keys you hold as you jump off a wall turn the jump toward them, up to this many degrees, if they point away from the wall (facing the wall: S straight back, S+A back-left, S+D back-right; along the wall they change nothing). Never faster, only turned. 0 = always the same way off the wall
@export var wall_jump_up := 7.5   ## how high jumping off a wall sends you (upward speed in m/s)
@export_range(0.0, 1.0, 0.05) var wall_kick_free := 0.35   ## seconds after a wall kick before air turning (Player, Air) bends your flight again, so the kick really takes you off the wall. Less = you swing back to where you look sooner, 0 = the kick hardly pushes you away with forward held

const CLIMB_ACCEL := 60.0   ## how quickly the climb and dive speeds are reached (m/s each second)
const CARRY_ACCEL := 110.0  ## how quickly a wall that goes up has you at its speed (m/s each second)
const CARRIES := 2.0        ## slower than this (m/s) it only holds you like any other wall, for as long as those do
const CATCHES := 6.0        ## ...and once that time is up it has you again only where it goes this fast

var wall_normal := Vector3.ZERO        ## the wall you're running on, pointing away from it (camera tilt, friends see you lean)
var last_wall_normal := Vector3.ZERO   ## the wall this step's probes found (zero: none; also the debug overlay)
var _rising: RisingWall   # (the wall beside you goes up: it takes you with it)
var _carried := 0.0       # (how fast it takes you up now, m/s: on top of how you go up or down the wall yourself)
var _running := false
var _time := 0.0   ## on walls since you last stood on the ground (wallrun_fresh_run: since you last got on one)
var _cd := 0.0
var _timed_wall := Vector3.ZERO   ## the wall _time was spent on last (wallrun_new_wall)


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
	if _running and player.abilities.driver() != null:   # (something else moves you now: the rope, water, a dash)
		_running = false


func before_move(on_floor: bool, hvel: Vector3) -> Vector3:
	_rising = null
	last_wall_normal = Vector3.ZERO if on_floor else _find_wall()
	if on_floor:
		_running = false
	return hvel


func air(delta: float, hvel: Vector3, wish: Vector3) -> Variant:
	var wall_n := last_wall_normal
	var along := hvel - wall_n * hvel.dot(wall_n)
	if wallrun_fresh_run and wall_n == Vector3.ZERO and not _running:   # (off every wall: the next run starts full; not while you still hang by one whose time ran out)
		_time = 0.0
	if wallrun_new_wall and wall_n != Vector3.ZERO and wall_n.dot(_timed_wall) < 0.7:   # (turned 45 degrees or more: another wall)
		_time = 0.0
	# (steering can brake you and turn you around: you stay on while you do)
	var lift := _lift()   # (a wall that goes up has you however slow you are, and for as long as it does)
	var fast_enough := along.length() > wallrun_min_speed or (_running and wallrun_steer > 0.0) or lift > 0.0
	var leaving := wallrun_let_go and wish.dot(wall_n) > 0.5
	if wallrun_enabled and wall_n != Vector3.ZERO and wish != Vector3.ZERO and not leaving and _cd <= 0.0 \
			and (_time < wallrun_max_time or lift > (CARRIES if _running else CATCHES)) and fast_enough:
		# Stick to the wall, keep speed, barely fall.
		if not _running:
			player.velocity.y = maxf(player.velocity.y, wallrun_start_up)
			_carried = 0.0
			player.wallran.emit(along.length())
		_running = true
		player.double_jump.refill()   # a wall gives the double jump back
		wall_normal = wall_n
		_timed_wall = wall_n
		if lift <= CARRIES:
			_time += delta
		var vy := player.velocity.y - _carried
		var light := vy - player.gravity * wallrun_gravity_scale * delta
		if vy > wallrun_max_rise:   # (a jump into the wall: your normal arc, down to the rise it allows)
			light = minf(light, maxf(vy - player.gravity * delta, wallrun_max_rise))
		light = maxf(light, -wallrun_max_fall)
		var climb := _climb_wanted(wish)
		if climb > 0.0:
			light = maxf(light, move_toward(vy, climb, CLIMB_ACCEL * delta))
		elif climb < 0.0:
			light = minf(light, move_toward(vy, climb, CLIMB_ACCEL * delta))
		_carried = move_toward(_carried, lift, CARRY_ACCEL * delta)
		player.velocity.y = light + _carried
		var speed := maxf(along.length(), hvel.length() * 0.9)
		var keys := wish - wall_n * wish.dot(wall_n)   # your keys, along the wall
		if wallrun_steer > 0.0 and keys.length() > 0.3:
			var dir := keys.normalized()
			var now := along.normalized().dot(dir) * speed   # (below 0: you want to turn around)
			return dir * move_toward(now, maxf(now, wallrun_speed if wallrun_speed > 0.0 else player.run_speed), wallrun_steer * delta)
		if speed < wallrun_speed:
			speed = move_toward(speed, wallrun_speed, wallrun_accel * delta)
		return along.normalized() * speed
	if _running:
		_cd = wallrun_rest
	_running = false
	return null


## How fast the wall beside you takes you up, m/s (RisingWall; 0: it's like any other).
func _lift() -> float:
	return _rising.lift_at(player.global_position.y) if _rising != null and is_instance_valid(_rising) else 0.0


## How fast you want to go up (or down, below 0) on the wall: forward held, by how far up or down
## you look. 0: neither, the wall-run's own light gravity.
func _climb_wanted(wish: Vector3) -> float:
	var forward := wish.dot(-player.global_basis.z)
	if forward < 0.5:
		return 0.0
	var look := rad_to_deg(player.head.rotation.x)
	var share := clampf((absf(look) - wallrun_look_from) / maxf(wallrun_look_full - wallrun_look_from, 1.0), 0.0, 1.0)
	return share * (wallrun_climb if look > 0.0 else -wallrun_dive)


## The wall kick: away from the wall and up, never slower than you were (or than running).
func jump(hvel: Vector3, wish: Vector3) -> Variant:
	if not wall_jump_enabled or last_wall_normal == Vector3.ZERO:
		return null
	var keep := maxf(hvel.length(), player.run_speed)
	hvel += last_wall_normal * wall_kick
	hvel = hvel.normalized() * maxf(hvel.length(), keep)
	hvel = _steered_kick(hvel, wish)
	player.velocity.y = wall_jump_up + _lift()   # (off one that goes up, with its speed)
	player.hold_air_turn(wall_kick_free)
	player.jump_done()
	_running = false
	_cd = 0.3
	player.move_feel.play(&"wall_kick")
	return hvel


## Kick steering: keys that point away from the wall turn the jump toward them, by at most
## wall_kick_steer degrees; the speed stays the same.
func _steered_kick(kick: Vector3, wish: Vector3) -> Vector3:
	var keys := Vector3(wish.x, 0.0, wish.z)
	if wall_kick_steer <= 0.0 or keys.length() < 0.1 or kick.length() < 0.1 or keys.normalized().dot(last_wall_normal) < 0.2:
		return kick
	var turn := clampf(kick.signed_angle_to(keys, Vector3.UP), -deg_to_rad(wall_kick_steer), deg_to_rad(wall_kick_steer))
	return kick.rotated(Vector3.UP, turn)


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


## With a switch off, its own settings do nothing. (Wallrun Reach is for both, so it stays.)
func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["wallrun_min_speed", "wallrun_max_time", "wallrun_gravity_scale", "wallrun_steer", "wallrun_climb", "wallrun_dive", "wallrun_look_from",
			"wallrun_look_full", "wallrun_speed", "wallrun_accel", "wallrun_start_up", "wallrun_max_rise", "wallrun_max_fall", "wallrun_let_go", "wallrun_rest",
			"wallrun_fresh_run", "wallrun_new_wall"]:
		out[p] = {wallrun_enabled = [true]}
	for p: String in ["wall_kick", "wall_kick_steer", "wall_jump_up", "wall_kick_free"]:
		out[p] = {wall_jump_enabled = [true]}
	return out


func _find_wall() -> Vector3:
	var b := player.global_basis
	for d: Vector3 in [b.x, -b.x, -b.z, b.z]:
		var c := player.move_and_collide(d * wallrun_reach, true)
		if c != null:
			var n := c.get_normal()
			var s := Surface.of(c.get_collider(), c.get_collider_shape_index())
			if s != null and not s.allows(&"wall_run"):
				continue   # a no-wall-run surface (docs/level_pieces.md): not a wall to run on or kick off
			if absf(n.y) < 0.3:
				_rising = c.get_collider() as RisingWall
				return Vector3(n.x, 0.0, n.z).normalized()
	return Vector3.ZERO
