class_name EnemyArrival
extends Node3D
## An enemy about to come in: a sign where it will stand, then it's there (scenes/fx/arrival_sign.tscn: how that looks, its two animations
## "coming" and "there"). Any fight can use it: start(), then `came` hands you the enemy, which still has to be told about you.

signal came(f: Fighter)

@onready var _shown: AnimationPlayer = $Shown

var file := ""          ## the scene of who comes
var id := 0            ## (online) its number in the fight (NetWaves)
var _who: Fighter       # made already, not in the game yet
var _left := 0.0
var _time := 0.0


## `who` comes in at `at` in `time` seconds, under `under`. `seen` off: without the sign.
static func start(sign_scene: PackedScene, under: Node3D, who: PackedScene, at: Vector3, time: float, seen := true) -> EnemyArrival:
	var a := sign_scene.instantiate() as EnemyArrival
	a._who = who.instantiate() as Fighter
	ComicLook.expect(who)
	a.file = who.resource_path
	a._left = time
	a._time = time
	a.visible = seen
	under.add_child(a)
	a.global_position = at
	return a


## Seconds till it's there.
func time_left() -> float:
	return maxf(_left, 0.0)


func _ready() -> void:
	_shown.play(&"coming", -1.0, _shown.get_animation(&"coming").length / maxf(_time, 0.01))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_who) and not _who.is_inside_tree():   # (the fight ended before it came)
		_who.free()


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	set_physics_process(false)
	var f := _who
	_who = null
	get_parent().add_child(f)
	f.place_at(global_position)
	var you := Players.local()
	if you != null:
		var to := you.global_position - global_position
		f.rotation.y = atan2(-to.x, -to.z)
		f.reset_physics_interpolation()
	came.emit(f)
	_shown.play(&"there")
	_shown.animation_finished.connect(func(_name: StringName) -> void: queue_free())
