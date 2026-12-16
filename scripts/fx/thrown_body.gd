class_name ThrownBody
extends RigidBody3D
## A dead body flying off whole (Fx.throw_body): it breaks on the first thing it hits hard enough, or
## once it has nearly stopped, or in the air when it has gone too far or too long (open places). Then `broke` says where, and which way its
## pieces should go. Only a look: it hurts nobody and nobody bumps into it.

signal broke(at: Vector3, out: Vector3)

const STOPPED := 2.0   ## touching something and slower than this (m/s), it counts as stopped

var break_at := 5.0
var longest := 3.0
var farthest := 40.0
var _from := Vector3.ZERO
var _was := Vector3.ZERO   ## how it flew a step ago
var _t := 0.0


func launch(velocity: Vector3, spin: Vector3) -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true   # (fast: never through a wall)
	freeze = false
	linear_velocity = velocity
	angular_velocity = spin
	_was = velocity
	_from = global_position


func _physics_process(delta: float) -> void:
	if freeze:
		return
	_t += delta
	var lost := linear_velocity - _was   # (what the hit did to it: away from what it hit)
	var hit := get_contact_count() > 0 and (lost.length() >= maxf(break_at, 0.01) or linear_velocity.length() < STOPPED)
	if hit or _t >= longest or global_position.distance_to(_from) >= farthest:
		var out := lost.normalized() + _was.normalized() * 0.3 if hit and lost.length() > 0.5 else _was.normalized()
		freeze = true
		broke.emit(global_position, out)
		queue_free()
		return
	_was = linear_velocity
