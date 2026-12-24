class_name BackbreakerBone
extends MeshInstance3D
## The look of the bone Backbreaker shoots (ShotDef.look): it lies along its flight. In a wall it stays, quivers and does nothing any more; then it's gone.

## Seconds a bone stays in the wall it hit. More = the walls behind you keep telling how often it missed.
@export_range(0.0, 60.0, 0.5) var stays_for := 9.0
## How many can be in walls at once: one more and the oldest goes. 0 = none ever stays.
@export_range(0, 60) var most := 10
## How far its end quivers as it goes in, degrees.
@export_range(0.0, 45.0, 0.5) var quivers := 13.0

const DEEP := 0.30    # how far in it goes, metres
const LONG := 1.15

static var _stuck: Array[Node3D] = []

var _shot: Shot
var _big := 1.0   # (as big as who shoots it)


func _ready() -> void:
	_shot = get_parent() as Shot
	if _shot != null and _shot.shooter is Fighter:
		_big = (_shot.shooter as Fighter).size
	scale = Vector3.ONE * _big
	_point()


func _process(_delta: float) -> void:
	_point()


func _exit_tree() -> void:
	if _shot != null and _shot.ended and most > 0 and stays_for > 0.0 and is_instance_valid(Fx.world()):
		_stay()


# The mesh hangs down from its blunt end: down goes the way it flies.
func _point() -> void:
	if _shot != null:
		var way := _shot.way()
		_shot.global_basis = Basis(Quaternion(Vector3.DOWN, way) if way.y < 0.999 else Quaternion(Vector3.RIGHT, PI)).orthonormalized()
		position = Vector3.UP * LONG * 0.6 * _big


func _stay() -> void:
	var way := _shot.way()
	var wall := _shot.level_hit(_shot.ended_at - way * 1.2, _shot.ended_at + way * 0.6)
	if wall.is_empty():
		return
	var stuck := Node3D.new()   # (turned round the place it went in)
	var bone := MeshInstance3D.new()
	bone.mesh = mesh
	bone.scale = Vector3.ONE * _big
	bone.position = Vector3.UP * (LONG * _big - DEEP)
	stuck.add_child(bone)
	stuck.set_meta(&"from", _shot.shooter)
	stuck.add_to_group("projectiles_left")
	Fx.world().add_child(stuck)
	var at := Basis(Quaternion(Vector3.DOWN, way) if way.y < 0.999 else Quaternion(Vector3.RIGHT, PI)).orthonormalized()
	stuck.global_transform = Transform3D(at, wall["position"])
	for i in range(_stuck.size() - 1, -1, -1):
		if not is_instance_valid(_stuck[i]) or _stuck[i].is_queued_for_deletion():
			_stuck.remove_at(i)
	_stuck.append(stuck)
	if _stuck.size() > most:
		_stuck.pop_front().queue_free()
	var swings := deg_to_rad(quivers)
	var t := stuck.create_tween()
	t.tween_method(func(s: float) -> void: stuck.global_basis = at * Basis(Vector3.RIGHT, swings * exp(-5.0 * s) * sin(s * 95.0)), 0.0, 1.0, 1.0)
	t.tween_interval(maxf(stays_for - 1.4, 0.0))
	t.tween_property(bone, ^"scale", Vector3(0.05, 0.05, 0.05), 0.4)
	t.tween_callback(stuck.queue_free)
