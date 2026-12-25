class_name LayoutBlock
extends AnimatableBody3D
## One block of a layout (ArenaLayout): it slides out of the floor, a wall or the ceiling of its hall, stands still in its place, and slides
## back in. Whoever stands on it goes with it, the hook holds on it. Away, it isn't there at all.
## One made of a LevelMover (`moves`) goes on moving as that says while the layout stands: a lift, a ledge that comes and goes, a beam that turns.

const TOUCHES := 0.05   ## it comes out of what it is this near to, metres
const PAST := 0.2       ## away, it is this far behind the surface it came out of
const WALKS_UNDER := 4.0   ## a part that never comes lower than this over the floor is in no walker's way, metres (but in a tall one's: ArenaLayouts)
const NO_ROOM := 2.0       ## no walker has room to stand in this much, metres
const LOOKS := 48       ## (one that moves) its way is looked at in this many places
const FEET := 0.25      ## (one that moves) who has their feet this near to its top stands on it, metres

var out := 0.0                ## how far it's out: 0 = away, 1 = in its place
var step := Vector3.ZERO      ## how far it went this tick
var was_put := Vector3.ZERO   ## where it was put last
var solid: Array[Array] = []  ## what of it is solid: [Shape3D, where in the hall], for the enemies' paths (ArenaLayouts)
var moves: LevelMover         ## how it moves while the layout stands (null: it doesn't). Not in the level, only asked where it is when
var at := 0.0                 ## (it moves) how many seconds into that (ArenaLayouts: the same for all of a layout)
var reach := AABB()           ## (it moves) all the room it ever takes up while the layout stands, in the hall...
var rooms: Array[AABB] = []   ## ...and that of each of its parts
var _place := Transform3D()
var _away := Vector3.ZERO     # from its place to where it's gone
var _to := 0.0
var _time := 1.0
var _going := false           # on its way in or out
var _own: Array[Node] = []
var _tops: Array[AABB] = []   # (it moves) the boxes of its parts, round where it turns


## A block made of `parts` (ArenaLayout.blocks), in this hall. With `mover` it moves as that does; it's this block's from now on.
static func of(parts: Array, hall: AABB, mover: LevelMover = null) -> LayoutBlock:
	var b := LayoutBlock.new()
	b.moves = mover
	b._place = mover.transform.orthonormalized() if mover != null else Transform3D()
	var inv := b._place.affine_inverse()
	var box := AABB()
	for p: Dictionary in parts:
		var xf: Transform3D = p["xf"]
		var mesh: Mesh = p["mesh"]
		if p["shape"] != null:
			b.add_child(Piece.shape_node(p["shape"], inv * xf, p["surface"]))
			b.solid.append([p["shape"], xf])
		if mesh != null:
			var seen := Piece.mesh_node(mesh, inv * xf, p["mat"])
			_tell_where(seen, xf)
			b.add_child(seen)
			var its := xf * mesh.get_aabb()
			b._tops.append(inv * its)
			box = its if box.size == Vector3.ZERO else box.merge(its)
	b._own = b.get_children()
	b._away = way_out(box, hall)
	if mover != null:
		b._look_ahead(hall)
	return b


# Drawn stone goes by where a thing is: this goes by its place in the hall, so its bricks don't run over it while it slides (drawn_stone.gdshader).
static func _tell_where(seen: MeshInstance3D, xf: Transform3D) -> void:
	for i in 3:
		seen.set_instance_shader_parameter([&"belongs_x", &"belongs_y", &"belongs_z"][i], Vector4(xf.basis.x[i], xf.basis.y[i], xf.basis.z[i], xf.origin[i]))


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


# All the room it takes up on its way, and what walkers make of it: a pillar up to the ceiling where it comes near the floor (they walk round it,
# and never plan a way over it), nothing where it stays over their heads.
func _look_ahead(hall: AABB) -> void:
	var round_time := 2.0 * (absf(moves.time) + moves.pause)
	solid.clear()
	for part in _tops:
		var room := AABB()
		for i in LOOKS + 1:
			var its := _place * moves.pose(round_time * i / LOOKS) * part
			room = its if i == 0 else room.merge(its)
		room = room.intersection(hall)
		reach = room if rooms.is_empty() else reach.merge(room)
		rooms.append(room)
		if room.position.y < hall.position.y + WALKS_UNDER:
			var slab := BoxShape3D.new()   # (slabs on top of each other: in one box as high as the hall there'd be a floor to stand on)
			slab.size = Vector3(room.size.x, NO_ROOM, room.size.z)
			for i in ceili(hall.size.y / NO_ROOM):
				solid.append([slab, Transform3D(Basis(), Vector3(room.get_center().x, hall.position.y + NO_ROOM * (i + 0.5), room.get_center().z))])


func _ready() -> void:
	sync_to_physics = true   # (moved in physics: whoever stands on it goes with it)
	collision_mask = 0
	transform = where()
	_be_there(false)
	set_physics_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(moves):
		moves.free()


## Out to its place (or back in), in this many seconds.
func go(comes: bool, time: float) -> void:
	_to = 1.0 if comes else 0.0
	_time = maxf(time, 0.02)
	_going = true
	if comes:
		transform = where()
		_be_there(true)
	set_physics_process(true)


## It stands still in its place: as good as a wall (DoorMover opens doors in it).
func stands() -> bool:
	return out >= 1.0 and moves == null


## It's on its way in or out. (Not: it moves while the layout stands.)
func moving() -> bool:
	return _going


func _physics_process(delta: float) -> void:
	var was := was_put
	if _going:
		out = move_toward(out, _to, delta / _time)
	transform = where()
	step = was_put - was
	if _going and out == _to:
		_going = false
		if out <= 0.0:
			_be_there(false)
		if moves == null or out <= 0.0:
			step = Vector3.ZERO
			set_physics_process(false)


## Where it belongs now, in the hall.
func where() -> Transform3D:
	var soft := out * out * (3.0 - 2.0 * out)   # (it starts and stops softly)
	var xf := _place
	if moves != null:
		var p := moves.pose(moves.delay + at)
		p.origin *= soft   # (on its way out it goes back to its place too: from up there it wouldn't be gone)
		xf = _place * p
	xf.origin += _away * (1.0 - soft)
	was_put = xf.origin
	return xf


## (it moves) How far this point on it has gone in the last `ago` seconds, to where it's drawn now: for a friend who rides it, seen as they were a
## moment ago. ZERO: they didn't stand on it then.
func gone_since(feet: Vector3, ago: float) -> Vector3:
	var then := (_place * moves.pose(moves.delay + maxf(at - ago, 0.0))).affine_inverse() * feet
	for box in _tops:
		if absf(then.y - box.end.y) < FEET and box.grow(FEET).has_point(then):
			return (_place * moves.pose(moves.delay + at) if Engine.is_in_physics_frame() else get_parent_node_3d().global_transform.affine_inverse() * get_global_transform_interpolated()) * then - feet
	return Vector3.ZERO


func _be_there(on: bool) -> void:
	visible = on
	collision_layer = Layers.SOLID if on else 0
	if on:
		reset_physics_interpolation()
		return
	for c in get_children():   # (blood, cracks: what the fight left on it goes with it)
		if not _own.has(c):
			c.queue_free()
