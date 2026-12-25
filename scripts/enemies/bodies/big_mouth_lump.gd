extends MeshInstance3D
## The look of the lump a Big Mouth spits (ShotDef.look): fat and wet, it wobbles. Sent back it flies straight home, into the mouth it came from, and
## that opens up for it. Where it ends it splats.

## Sent back, it flies this fast, metres per second. More = you see less of it, but it's in its mouth sooner.
@export_range(5.0, 150.0, 1.0) var home_speed := 46.0
## It splats at the latest after this many metres (its time is with the shot itself: Life). More = they spit further.
@export_range(5.0, 300.0, 1.0) var goes_at_most := 60.0
## How hard it wobbles. 0 = it's a stiff ball.
@export_range(0.0, 0.5, 0.01) var wobble := 0.15
## How wide the stain is it leaves, metres. 0 = none.
@export_range(0.0, 6.0, 0.1) var stain := 1.7
## So many drops fly out of it as it splats.
@export_range(0, 80) var drops := 16
## The colour of the stain and the drops.
@export var slime := Color(0.60, 0.64, 0.27)

const GROWS := 0.12          # it comes out this fast (seconds)
const DRIPS := 0.09          # it loses a drop this often (seconds)

var _shot: Shot
var _t := 0.0
var _drip := 0.0
var _home: BigMouthRig       # the one it goes back to
var _gone := 0.0             # metres so far


func _ready() -> void:
	_shot = get_parent() as Shot
	_t = randf() * 10.0
	set_instance_shader_parameter(&"shift", _t)
	if _shot == null:
		set_process(false)
		set_physics_process(false)
		return
	_shot.parried_shot.connect(_sent_back)
	scale = Vector3.ONE * 0.6


func _process(delta: float) -> void:
	_t += delta
	var big := lerpf(0.6, 1.0, clampf(_shot.age / GROWS, 0.0, 1.0)) * _shot.def.radius * 2.0 * 1.1
	var way := _shot.velocity
	if way.length() < 0.1:
		return
	var long := 1.0 + wobble * sin(_t * 15.0) + clampf(way.length() * 0.006, 0.0, 0.25)
	var side := 1.0 + wobble * 0.6 * sin(_t * 11.0 + 1.0)
	# (long the way it flies, and it tumbles inside that)
	var along := Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
	global_basis = along * Basis.from_scale(Vector3(side, 1.0 / (long * side), long) * big) * along.transposed() * Basis(Vector3(0.8, 0.5, 0.33).normalized(), _t * 2.2)
	_drip -= delta
	if _drip <= 0.0 and drops > 0:
		_drip = DRIPS
		BigMouthDrops.throw(global_position - way * 0.03, way * 0.1 + Vector3.DOWN, 1, 2.0, slime, 0.4, 0.16)


func _physics_process(delta: float) -> void:
	_gone += _shot.velocity.length() * delta
	if _gone > goes_at_most:
		_shot.end(_shot.global_position, Vector3.ZERO, false)
	if not is_instance_valid(_home) or not _home.is_inside_tree():
		return
	if not _home.eats():   # (somebody else got it: on it flies)
		_home = null
		return
	_shot.velocity = _shot.global_position.direction_to(_home.mouth()) * home_speed


func _sent_back() -> void:
	_gone = 0.0
	if is_instance_valid(_shot.shooter):
		var rig := _shot.shooter.get_node_or_null("Body/Rig") as BigMouthRig
		if rig != null and rig.eats():
			_home = rig
			rig.comes_back(_shot)


# It splats: drops, and a stain on whatever is near there. (In somebody's mouth: none, that keeps it.)
func _exit_tree() -> void:
	if _shot == null or not _shot.ended:
		return
	var at := _shot.ended_at
	if _shot.is_parried:
		BigMouthDrops.throw(at, -_shot.velocity, int(drops * 0.5), 6.0, slime, 0.5, 0.15)
		return
	BigMouthDrops.throw(at, Vector3.UP - _shot.velocity.normalized(), drops, 7.0, slime, 0.8, 0.24)
	if stain <= 0.0:
		return
	var way := _shot.velocity.normalized()
	for look: Vector3 in [way, Vector3.DOWN]:
		var hit := Combat.level_hit(_shot.get_world_3d().direct_space_state, at - way * 0.3, at + look * 1.6)
		if not hit.is_empty():
			Fx.blood.splash.call_deferred(hit["position"], hit["normal"], stain, slime, hit["collider"])
			return
