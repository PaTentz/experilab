@tool
class_name Brink
extends LevelZone
## The edge of a place: fall into this box and you're back where you last stood, as you were. Not a death, no
## checkpoint, the fight goes on. For a place up in the sky with nothing under its sides (docs/zones.md).

@export_group("Placed")
## Within this many metres of its middle it isn't there (the place itself). 0 = the whole box.
@export_range(0.0, 500.0, 0.5, "or_greater", "suffix:m") var clear := 0.0
## Only ground higher than this above its own bottom counts as where you last stood, metres.
@export_range(0.0, 100.0, 0.5, "or_greater", "suffix:m") var ground_from := 0.0
@export_group("")

const LOOK_EVERY := 0.2   ## seconds between two looks at where you stand
const SIDES := 1.6        ## it only remembers a spot with floor this far round it (metres)

var last := {}            ## player -> where they last stood safely
var _wait := 0.0


func zone_color() -> Color:
	return Color(0.75, 0.8, 0.95)


func contains(p: Vector3) -> bool:
	if not super(p):
		return false
	var l := global_transform.affine_inverse() * p
	return Vector2(l.x, l.z).length() > clear


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK_EVERY
	for p: Player in Players.all():
		var l := global_transform.affine_inverse() * p.global_position
		if p.is_on_floor() and l.y > ground_from and absf(l.x) < size.x * 0.5 and absf(l.z) < size.z * 0.5 and _firm(p):
			last[p] = p.global_position


# Floor all round, so you aren't put back on the very edge.
func _firm(p: Player) -> bool:
	var space := p.get_world_3d().direct_space_state
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var at := p.global_position + way * SIDES + Vector3.UP
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.5, Layers.SOLID)).is_empty():
			return false
	return true


func _on_enter(p: Player) -> void:
	if not last.has(p):
		p.respawn()
		return
	p.grapple.release()
	p.global_position = last[p] + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	inside.erase(p)
