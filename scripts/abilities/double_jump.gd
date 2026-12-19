class_name DoubleJump
extends Ability
## The double jump: once more in mid-air, a fresh push up that turns you toward the keys
## you hold. Landing, a wall-run, an updraft or the rope give it back. It has the normal jump's settings, its own:
## you rise and fall by them until you land or something else carries you.

@export_group("Double jump")
@export var double_jump := true         ## jump a second time in mid-air, once per jump (landing or a wall-run gives it back)
@export_range(0.1, 30.0, 0.01, "or_greater", "suffix:m") var double_jump_height := 1.4:   ## how high the double jump takes you from where you press it, in metres (Hang Time adds a little on top)
	set(v):
		double_jump_height = maxf(v, 0.01)
		_numbers()
@export_range(0.05, 3.0, 0.01, "or_greater", "suffix:s") var double_jump_rise_time := 0.3333333:   ## seconds from the double jump to its top. Less = a quick, snappy one; more = a slow, floaty one. It also sets how heavy you are as you fall from it (Fall Gravity on top)
	set(v):
		double_jump_rise_time = maxf(v, 0.01)
		_numbers()
@export_range(0.1, 5.0, 0.05) var double_jump_fall := 1.0   ## how much heavier you are on the way down from a double jump than on the way up: 1 = the same (one even arc), 2 = you drop twice as hard, less = you float down
@export_range(0.05, 1.0, 0.05) var double_jump_hang := 1.0   ## at the top of a double jump (see Hang Speed) gravity is this much of normal: 1 = no hang, 0.3 = you hang there a moment
@export_range(0.0, 10.0, 0.1) var double_jump_hang_speed := 2.0   ## the hang works while you rise or fall slower than this (m/s): around the top of the double jump. More = a longer hang
@export_range(0.0, 20.0, 0.1, "or_greater") var double_jump_boost := 0.0   ## speed added the way you're moving (m/s) each time you double jump. 0 = none
@export var double_jump_short := false   ## let go of jump early for a shorter double jump
@export var double_jump_cut := 0.55      ## with that on: how much upward speed you keep when you let go early (1 = no effect)
@export var double_jump_color := Color(0.75, 0.95, 1.0)   ## the colour of the ring under you when you double jump
@export var double_jump_steer := 0.6    ## how much the double jump turns you toward the keys you're holding (0 = keeps your path, 1 = fully turns)

var speed := 8.0      ## your upward speed as it starts (m/s), worked out from its height and time to top
var gravity := 24.0   ## how strongly you fall in it (m/s per second), worked out from them too
var _left := false   ## refilled on the ground or a wall
var _on := false     ## you're in one: it carries you


func _init() -> void:
	id = &"double_jump"
	title = "double jump"
	lab_section = "Double jump"


func _ready() -> void:
	player.jumped.connect(done)   # (any other jump; its own says so again right after)


func _numbers() -> void:
	speed = Player.jump_speed(double_jump_height, double_jump_rise_time)
	gravity = speed / double_jump_rise_time


## You're in a double jump (rising or falling from it).
func carrying() -> bool:
	return _on


## Something else carries you now (a wall, the hook, a throw, the ground, another jump).
func done() -> void:
	_on = false


## Its gravity now, if it's what carries you at this upward speed. (Faster than it would ever throw you, what threw you
## still does: a double jump in the middle of a strong rise doesn't make you light.)
func pulls(vy: float) -> bool:
	return _on and vy <= speed + 0.01


func pull(vy: float) -> float:
	return Player.pull_at(vy, gravity, double_jump_fall, double_jump_hang, double_jump_hang_speed)


## Still yours to use.
func is_ready() -> bool:
	return _left


func tick(_delta: float, on_floor: bool) -> void:
	if on_floor:
		_left = true
	if on_floor or _on and (player.grapple.is_pulling() or player.swim.active()):
		done()


func refill_air() -> void:
	_left = true
	done()


## Just this one back (a wall-run gives it).
func refill() -> void:
	_left = true
	done()


func reset() -> void:
	done()


func jump(hvel: Vector3, wish: Vector3) -> Variant:
	if not double_jump or not _left or player.abilities.stops_jumps():
		return null
	player.velocity.y = maxf(player.velocity.y, speed)
	if wish != Vector3.ZERO:
		hvel = hvel.lerp(wish * hvel.length(), clampf(double_jump_steer, 0.0, 1.0))
	if double_jump_boost > 0.0:
		var way := hvel if hvel.length() > 0.5 else wish
		hvel += way.normalized() * double_jump_boost
	_left = false
	player.jump_done()
	_on = true
	player.double_jumped.emit()
	Fx.shockwave(player.global_position, 1.2, double_jump_color, Fx.double_jump_ring)
	return hvel


## With the double jump off, none of its settings do anything; the short one's number needs its switch too.
func lab_needs() -> Dictionary:
	var out := {}
	for p: String in ["double_jump_height", "double_jump_rise_time", "double_jump_fall", "double_jump_hang", "double_jump_hang_speed", "double_jump_boost",
			"double_jump_short", "double_jump_cut", "double_jump_color", "double_jump_steer"]:
		out[p] = {double_jump = [true]}
	out["double_jump_cut"] = {double_jump = [true], double_jump_short = [true]}
	return out
