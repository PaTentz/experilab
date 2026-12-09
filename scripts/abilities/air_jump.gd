class_name AirJump
extends Ability
## The saved jump: leave the ground without jumping (walked off, launched, let go of the
## hook, knocked back) and you still have that one jump in the air. Jumping off the ground
## uses it up. Landing, an updraft or the rope give it back.

@export_group("Air jump")
@export var saved_air_jump := true    ## if you leave the ground without jumping (walked off, launched, let go of the hook, knocked back), you can still jump once in the air

var _left := false   ## the jump you haven't used since you left the ground


func _init() -> void:
	id = &"air_jump"
	title = "saved jump"
	lab_section = "Air jump"


## Still yours to use.
func is_ready() -> bool:
	return _left


func tick(_delta: float, on_floor: bool) -> void:
	if on_floor:
		_left = true


func jumped_off_ground(hvel: Vector3) -> Vector3:
	_left = false
	return hvel


func refill_air() -> void:
	_left = true


func jump(hvel: Vector3, _wish: Vector3) -> Variant:
	if not saved_air_jump or not _left or player.abilities.stops_jumps():
		return null
	player.velocity.y = maxf(player.velocity.y, player.jump_velocity)
	_left = false
	player.jump_done()
	player.air_jumped.emit()
	return hvel
