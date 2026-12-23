class_name LayoutBlock
extends AnimatableBody3D
## One block of a layout (ArenaLayout): it slides out of the floor, a wall or the ceiling of its hall, stands still in its place, and slides
## back in. Whoever stands on it goes with it, the hook holds on it. Away, it isn't there at all.

const TOUCHES := 0.05   ## it comes out of what it is this near to, metres
const PAST := 0.2       ## away, it is this far behind the surface it came out of

var out := 0.0                ## how far it's out: 0 = away, 1 = in its place
var step := Vector3.ZERO      ## how far it went this tick
var solid: Array[Array] = []  ## what of it is solid: [Shape3D, where in the hall], for the enemies' paths (ArenaLayouts)
var _place := Vector3.ZERO
var _away := Vector3.ZERO     # from its place to where it's gone
var _to := 0.0
var _time := 1.0
var _own: Array[Node] = []


## A block made of `parts` (ArenaLayout.blocks), in this hall.
static func of(parts: Array, hall: AABB) -> LayoutBlock:
	var b := LayoutBlock.new()
	var box := AABB()
	for p: Dictionary in parts:
		var xf: Transform3D = p["xf"]
		var mesh: Mesh = p["mesh"]
		if p["shape"] != null:
			b.add_child(Piece.shape_node(p["shape"], xf, p["surface"]))
			b.solid.append([p["shape"], xf])
		if mesh != null:
			b.add_child(Piece.mesh_node(mesh, xf, p["mat"]))
			var its := xf * mesh.get_aabb()
			box = its if box.size == Vector3.ZERO else box.merge(its)
	b._own = b.get_children()
	b._away = way_out(box, hall)
	return b


## From where a block with this box stands to where the hall's side it came out of hides it. What stands on the floor comes out of the floor
## (nothing ever comes down on you), the rest out of the side it touches; it touches none: out of the nearest.
static func way_out(box: AABB, hall: AABB) -> Vector3:
	var ways: Array[Array] = [   # [how far it is from that side, how it goes]
		[box.position.y - hall.position.y, Vector3.DOWN * (box.end.y - hall.position.y + PAST)],
		[hall.end.y - box.end.y, Vector3.UP * (hall.end.y - box.position.y + PAST)],
		[box.position.x - hall.position.x, Vector3.LEFT * (box.end.x - hall.position.x + PAST)],
		[hall.end.x - box.end.x, Vector3.RIGHT * (hall.end.x - box.position.x + PAST)],
		[box.position.z - hall.position.z, Vector3.FORWARD * (box.end.z - hall.position.z + PAST)],
		[hall.end.z - box.end.z, Vector3.BACK * (hall.end.z - box.position.z + PAST)]]
	if ways[0][0] <= TOUCHES:
		return ways[0][1]
	var touching := ways.filter(func(w: Array) -> bool: return w[0] <= TOUCHES)
	var best: Array = []
	for w: Array in (touching if not touching.is_empty() else ways):
		if best.is_empty() or (w[1] as Vector3).length() < (best[1] as Vector3).length():
			best = w
	return best[1]


func _ready() -> void:
	sync_to_physics = true   # (moved in physics: whoever stands on it goes with it)
	collision_mask = 0
	_place = position
	_put()
	_be_there(false)
	set_physics_process(false)


## Out to its place (or back in), in this many seconds.
func go(comes: bool, time: float) -> void:
	_to = 1.0 if comes else 0.0
	_time = maxf(time, 0.02)
	if comes:
		_be_there(true)
	set_physics_process(true)


## It stands still in its place: as good as a wall (DoorMover opens doors in it).
func stands() -> bool:
	return out >= 1.0


func moving() -> bool:
	return is_physics_processing()


func _physics_process(delta: float) -> void:
	var was := _offset()
	out = move_toward(out, _to, delta / _time)
	_put()
	step = _offset() - was
	if out == _to:
		step = Vector3.ZERO
		set_physics_process(false)
		if out <= 0.0:
			_be_there(false)


func _put() -> void:
	position = _place + _offset()


func _offset() -> Vector3:
	return _away * (1.0 - out * out * (3.0 - 2.0 * out))   # (it starts and stops softly)


func _be_there(on: bool) -> void:
	visible = on
	collision_layer = Layers.SOLID if on else 0
	if on:
		reset_physics_interpolation()
		return
	for c in get_children():   # (blood, cracks: what the fight left on it goes with it)
		if not _own.has(c):
			c.queue_free()
