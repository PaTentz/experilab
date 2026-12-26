class_name PartBox
extends StaticBody3D
## A body part's shape for your shots (BodyPart builds it): only gun rays look for its layer,
## nothing walks into it, so an arm or a tail sticking out of the body can be shot. A shot
## that finds it hands the hit to the fighter, which picks the part by where it landed.
## They go along with their body only while somebody looks for them (asked): with the sword nobody does, and thirty enemies have hundreds.

const STAYS := 120   # they go along this many ticks after the last time somebody looked

static var _all := {}        # every one there is (PartBox -> true)
static var _go_along := false
static var _until := 0       # ...up to this tick

var fighter: Node   ## (the Fighter it belongs to)


## Before a ray that looks for them (Layers.PARTS): from now on they are where their parts are.
static func asked() -> void:
	_until = Engine.get_physics_frames() + STAYS
	if _go_along:
		return
	_go_along = true
	for b: PartBox in _all:
		b._stand()
	(Engine.get_main_loop() as SceneTree).physics_frame.connect(_nobody_looks)


# (every tick, while they go along)
static func _nobody_looks() -> void:
	if Engine.get_physics_frames() <= _until:
		return
	_go_along = false
	(Engine.get_main_loop() as SceneTree).physics_frame.disconnect(_nobody_looks)
	for b: PartBox in _all:
		b._rest()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_WORLD:
			_all[self] = true
			if not _go_along:
				_rest()
		NOTIFICATION_EXIT_WORLD:
			_all.erase(self)


# It stays where it is in the physics world, whatever its body does.
func _rest() -> void:
	ShapeMath.only_asked(self)


func _stand() -> void:
	set_notify_transform(true)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)


func receive_hit(hit: HitInfo) -> HitResult:
	return fighter.receive_hit(hit) if is_instance_valid(fighter) else HitResult.new()


func take_hit(amount: float, at: Vector3) -> HitResult:
	return fighter.take_hit(amount, at) if is_instance_valid(fighter) else HitResult.new()


## What a shot that went through it shouldn't hit again: its fighter (body and every part).
func also_skip() -> Array[RID]:
	return fighter.shot_skips() if is_instance_valid(fighter) and fighter.has_method("shot_skips") else []
