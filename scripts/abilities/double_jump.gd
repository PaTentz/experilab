class_name DoubleJump
extends Ability
## The double jump: once more in mid-air, a fresh push up that turns you toward the keys
## you hold. Landing, a wall-run, an updraft or the rope give it back.

@export_group("Double jump")
@export var double_jump := true         ## jump a second time in mid-air, once per jump (landing or a wall-run gives it back)
@export var double_jump_velocity := 8.0   ## how high the double jump goes (upward speed in m/s)
@export var double_jump_color := Color(0.75, 0.95, 1.0)   ## the colour of the ring under you when you double jump
@export var double_jump_steer := 0.6    ## how much the double jump turns you toward the keys you're holding (0 = keeps your path, 1 = fully turns)

var _left := false   ## refilled on the ground or a wall


func _init() -> void:
	id = &"double_jump"
	title = "double jump"
	lab_section = "Double jump"


## Still yours to use.
func is_ready() -> bool:
	return _left


func tick(_delta: float, on_floor: bool) -> void:
	if on_floor:
		_left = true


func refill_air() -> void:
	_left = true


## Just this one back (a wall-run gives it).
func refill() -> void:
	_left = true


func jump(hvel: Vector3, wish: Vector3) -> Variant:
	if not double_jump or not _left or player.abilities.stops_jumps():
		return null
	player.velocity.y = maxf(player.velocity.y, double_jump_velocity)
	if wish != Vector3.ZERO:
		hvel = hvel.lerp(wish * hvel.length(), clampf(double_jump_steer, 0.0, 1.0))
	_left = false
	player.jump_done()
	player.double_jumped.emit()
	Fx.shockwave(player.global_position, 1.2, double_jump_color, Fx.double_jump_ring)
	return hvel
