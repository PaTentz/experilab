class_name Rusher
extends Critter
## Charger: runs at you, winds up (squats and glows), then lunges. Slower than you on
## the ground, can't climb: dash through the lunge (perfect dodge), get up high, or
## shotgun it at the end of its lunge. Below a ledge you stand on it paces, waiting:
## a slam lands right on it.

@export_group("Charger")
@export var run_speed := 7.5   ## how fast the charger runs at you, in m/s
@export var lunge_range := 4.0          ## it starts winding up a lunge when you're within this many metres
@export var windup := 0.45              ## seconds it squats and glows before lunging: your warning
@export var lunge_speed := 15.0   ## how fast the lunge moves, in m/s
@export var lunge_time := 0.25   ## how long the lunge lasts, in seconds
@export var damage := 15.0   ## damage of the lunge
@export var recover := 0.8              ## seconds it stands still after a lunge: your chance to hit it

enum S { IDLE, CHASE, WINDUP, LUNGE, RECOVER }
var state := S.IDLE
var _t := 0.0
var _lunge_dir := Vector3.FORWARD
var _hit_done := false
var _wander := Vector3.ZERO
var _wander_t := 0.0


func _init() -> void:
	kind = "rusher"
	color = Color(1.0, 0.32, 0.28)
	body_radius = 0.5
	body_height = 1.6
	head_height = 1.15
	max_health = 60.0


func _think(delta: float) -> void:
	_t -= delta
	match state:
		S.IDLE:
			tell(0.0)
			_wander_t -= delta
			if _wander_t <= 0.0:
				_wander_t = randf_range(2.0, 4.0)
				_wander = home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
			walk_toward(_wander, 2.5, delta)
			face(global_position + velocity, delta, 6.0)
			if aggro:
				state = S.CHASE
		S.CHASE:
			if not aggro:
				state = S.IDLE
				return
			var to := player.global_position - global_position
			var flat := Vector2(to.x, to.z).length()
			if to.y > 2.0 and flat < 5.0:
				# You're up on something it can't climb: pace underneath, waiting.
				var side := Vector3(-to.z, 0, to.x).normalized()
				walk_toward(global_position + side * 3.0, 3.0, delta)
			else:
				walk_toward(player.global_position, run_speed, delta, 40.0, true)
			face(global_position + velocity if nav.detour else player.global_position, delta)   # round a corner: look where it runs
			if flat < lunge_range and absf(to.y) < 1.8 and is_on_floor():
				state = S.WINDUP
				_t = windup
		S.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
			face(player.global_position, delta, 14.0)
			tell(1.0 - _t / windup)
			visual.scale = Vector3(1.15, 0.8, 1.15)
			if _t <= 0.0:
				var to := player.global_position - global_position
				to.y = 0.0
				_lunge_dir = to.normalized() if to.length() > 0.1 else forward()
				state = S.LUNGE
				_t = lunge_time
				_hit_done = false
				visual.scale = Vector3(0.85, 1.15, 0.85)
		S.LUNGE:
			tell(1.0)
			velocity.x = _lunge_dir.x * lunge_speed
			velocity.z = _lunge_dir.z * lunge_speed
			if not _hit_done:
				var d := player.global_position - global_position
				if Vector2(d.x, d.z).length() < body_radius + 1.0 and absf(d.y) < 1.6:
					_hit_done = true
					player.take_hit(damage, _lunge_dir, "charger")
			if _t <= 0.0:
				state = S.RECOVER
				_t = recover
				visual.scale = Vector3.ONE
		S.RECOVER:
			tell(0.0)
			velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
			if _t <= 0.0:
				state = S.CHASE if aggro else S.IDLE


func _on_death() -> void:
	state = S.IDLE
	tell(0.0)
	visual.scale = Vector3.ONE
