class_name Rusher
extends Critter
## Charger: runs at you, winds up (squats and glows), then lunges. Slower than you on
## the ground, can't climb: dash through the lunge (perfect dodge), get up high, or
## shotgun it at the end of its lunge. Below a ledge you stand on it paces, waiting:
## a slam lands right on it. Where the level has a jump link (VERTIGO's rooftops) it
## leaps up after you instead: a crouch and a glow first, then a high arc - shoot it
## out of the air, or be somewhere else when it lands.

@export_group("Charger")
@export var run_speed := 7.5   ## how fast the charger runs at you, in m/s
@export var lunge_range := 4.0          ## it starts winding up a lunge when you're within this many metres
@export var windup := 0.45              ## seconds it squats and glows before lunging: your warning
@export var lunge_speed := 15.0   ## how fast the lunge moves, in m/s
@export var lunge_time := 0.25   ## how long the lunge lasts, in seconds
@export var damage := 15.0   ## damage of the lunge
@export var recover := 0.8              ## seconds it stands still after a lunge: your chance to hit it
@export var can_leap := true   ## it jumps between floors where the level has a jump link (off: it can only wait below you)
@export var leap_windup := 0.35   ## seconds it crouches and glows before a jump: your warning
@export var leap_clear := 1.5   ## how high above the landing spot its jump arcs, in metres (higher = a slower, floatier jump)
@export var leap_cooldown := 1.5   ## seconds after landing before it can jump again

enum S { IDLE, CHASE, WINDUP, LUNGE, RECOVER, LEAP_WINDUP, LEAP }
var state := S.IDLE
var _t := 0.0
var _lunge_dir := Vector3.FORWARD
var _hit_done := false
var _wander := Vector3.ZERO
var _wander_t := 0.0
var _leap_cd := 0.0
var _leap_to := Vector3.ZERO
var leaps := 0                       ## jumps made (tests)


func _init() -> void:
	kind = "rusher"
	color = Color(1.0, 0.32, 0.28)
	body_radius = 0.5
	body_height = 1.6
	head_height = 1.15
	max_health = 60.0


func _think(delta: float) -> void:
	_t -= delta
	_leap_cd -= delta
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
			var step := nav.next(self, player.global_position, delta)
			var jump := can_leap and nav.leap
			if jump and _leap_cd <= 0.0 and is_on_floor() and NavPath._flat(global_position, nav.leap_from) < 1.0:
				state = S.LEAP_WINDUP   # at the take-off: crouch, then jump
				_t = leap_windup
				_leap_to = nav.leap_to
				Sfx.play("windup_low", global_position, 0.5)
				return
			if to.y > 2.0 and flat < 5.0 and not jump:
				# You're up on something it can't reach: pace underneath, waiting.
				var side := Vector3(-to.z, 0, to.x).normalized()
				walk_toward(global_position + side * 3.0, 3.0, delta)
			else:
				walk_toward(step, run_speed, delta, 40.0)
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
		S.LEAP_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
			face(_leap_to, delta, 14.0)
			tell(1.0 - _t / leap_windup)
			visual.scale = Vector3(1.2, 0.7, 1.2)
			if _t <= 0.0:
				velocity = leap_velocity(_leap_to, leap_clear)
				state = S.LEAP
				_t = 0.15   # leaving the floor
				leaps += 1
				visual.scale = Vector3(0.85, 1.2, 0.85)
		S.LEAP:
			tell(0.6)
			if _t <= 0.0 and is_on_floor():   # landed: a short stumble, then a fresh path
				visual.scale = Vector3(1.2, 0.8, 1.2)
				state = S.RECOVER
				_t = 0.25
				_leap_cd = leap_cooldown
				Sfx.play("boss_land", global_position, 0.35)
				nav.reset()


func _on_death() -> void:
	state = S.IDLE
	tell(0.0)
	visual.scale = Vector3.ONE
