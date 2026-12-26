class_name ThirdPersonSeeThrough
extends RefCounted
## An enemy that gets between the camera behind him and him (ThirdPersonCamera) goes see-through till it's out of the way: big ones would fill your
## screen. The ring round the crosshair says what it does meanwhile (ThreatRing). A door between them isn't drawn at all: you come out of one with your back
## to it.
## In the comic they keep their drawn look: SeeThroughPicture draws them. With the comic off each of their pieces goes see-through by itself.

const SHORT_OF_HIM := 0.7   ## metres: an enemy this near his back is beside him, not in front of the camera
const SOFT := 0.5           ## metres round its body where it starts to go

var fading := {}   ## Fighter -> how see-through it is now (0..1)
var picture: SeeThroughPicture   ## what draws them in the comic (null till the first time it's needed)
var _doors: Array[GeometryInstance3D] = []   ## the pieces of doors that aren't drawn now
var _parts := {}   ## Fighter -> its pieces: each with how see-through it is by itself, or what it is in the picture (SeeThroughPiece)
var _layers := {}  ## Fighter -> the most of its pieces that were in front of each other between them (hide, ribs, guts). Not in the comic: there it's one picture
var _drawn := false   ## they're drawn as in the comic now

static var _rooms := {}   # a swarm -> [the room it takes, the picture it was last asked for in] (_room_of)

const LOOKS_AGAIN := 10   ## frames: has it grown new pieces meanwhile (a hand, a slice), or lost some?


## Each frame, once the camera stands: `him` = where his head is.
func look(cam: ThirdPersonCamera, him: Vector3, delta: float) -> void:
	var from := cam.global_position
	var way := him - from
	var far := way.length()
	var to := from + way * maxf(far - SHORT_OF_HIM, 0.0) / maxf(far, 0.01)
	var most := cam.enemy_see_through
	_as_drawn(cam)
	if most > 0.0:
		for f in Fighters.near(him, far + ThirdPersonCamera.BIG):
			if not fading.has(f) and _in_the_way(f, from, to) > 0.0:
				fading[f] = 0.0
				_parts[f] = {}
				_layers[f] = 1
				_take_parts(f)
	_look_through_doors(cam, from, him)
	for f: Variant in fading.keys():
		if not is_instance_valid(f) or not (f as Fighter).is_inside_tree():
			_forget(f)
			continue
		var want := _in_the_way(f, from, to) if most > 0.0 and not (f as Fighter).health.is_dead else 0.0
		fading[f] = want if cam.at_once else move_toward(fading[f], want, delta / maxf(cam.enemy_fade_time, 0.01))
		if want > 0.0 and not _drawn:
			_layers[f] = maxi(_layers[f], _pieces_between(f, from, to))
		if Engine.get_process_frames() % LOOKS_AGAIN == 0:
			_take_parts(f)
		_show(f, float(fading[f]) * each_piece(most, _layers[f]))
		if fading[f] <= 0.0 and want <= 0.0:
			_forget(f)
	if _drawn:
		_draw(cam, most)


# The comic was switched on or off: the other way from now on.
func _as_drawn(cam: ThirdPersonCamera) -> void:
	if _drawn != ComicLook.on:
		clear()
		_drawn = ComicLook.on
	if _drawn and picture == null:
		picture = SeeThroughPicture.new(cam)
		cam.add_child(picture)


# Solid again, all that's left of it. (It may be gone, and pieces of it lie about.)
func _forget(f: Variant) -> void:
	for g: Variant in _parts[f]:
		_let_go(f, g)
	fading.erase(f)
	_parts.erase(f)
	_layers.erase(f)


func _let_go(f: Variant, g: Variant) -> void:
	if _parts[f][g] is SeeThroughPiece:
		(_parts[f][g] as SeeThroughPiece).give_back()   # (gone or not: its shadow goes)
	elif is_instance_valid(g):
		(g as GeometryInstance3D).transparency = _parts[f][g]


# Its picture: how much of each you see, and where it is. What each has in it that's see-through by itself (its glass) is drawn after it.
func _draw(cam: ThirdPersonCamera, most: float) -> void:
	var from := cam.global_position
	var far := 0.0
	var who: Array[float] = []
	var boxes: Array[AABB] = []
	var over: Array[Color] = []
	var bodies: Array[RID] = []
	for f: Fighter in fading:
		var box := AABB()
		var glass: Array[Vector3] = []
		for g: Variant in _parts[f]:
			if not is_instance_valid(g) or not (g as GeometryInstance3D).is_visible_in_tree():
				continue
			var its := (g as GeometryInstance3D).global_transform * _room_of(g)
			if _parts[f][g] is SeeThroughPiece:
				box = its if box == AABB() else box.merge(its)
			else:
				glass.append(its.get_center())
		if box != AABB():
			who.append(1.0 - float(fading[f]) * most)
			boxes.append(box)
			over.append(f.feel.lies_over() if f.feel != null else Color(0, 0, 0, 0))
			bodies.append(f.get_rid())
			far = maxf(far, from.distance_to(box.get_center()))
			for at in glass:
				if box.has_point(at):   # (not its beam: that is between it and her)
					far = maxf(far, from.distance_to(at) + 0.01)
	if not boxes.is_empty():
		picture.lights.choose(boxes)
	var space := cam.get_world_3d().direct_space_state
	for f: Fighter in fading:   # (who died and is hidden too: its shadow goes with it)
		for g: Variant in _parts[f]:
			var piece := _parts[f][g] as SeeThroughPiece if _parts[f][g] is SeeThroughPiece else null
			if piece == null or not is_instance_valid(g):
				continue
			if (g as GeometryInstance3D).is_visible_in_tree():
				piece.put_on(SeeThroughPicture.layers_for(g, picture.lights.reach(g.get_instance_id(), g.global_transform * _room_of(g).get_center(), bodies, space)))
			piece.follow()
	picture.draw(who, boxes, over, far)


# The room it takes (its own space). A swarm's is known where it's drawn: while that's a core of its own it's asked over there, and the answer of a picture ago is taken.
static func _room_of(g: GeometryInstance3D) -> AABB:
	var many := g as MultiMeshInstance3D
	if many == null or many.multimesh == null or not Swarm.apart:
		return g.get_aabb()
	var which := many.multimesh.get_rid()
	if not _rooms.has(which):
		if _rooms.size() > 100:   # (most of them long gone)
			_rooms.clear()
		_rooms[which] = [g.get_aabb(), -1]
	var known: Array = _rooms[which]
	if known[1] != Engine.get_process_frames():   # (once a picture)
		known[1] = Engine.get_process_frames()
		RenderingServer.call_on_render_thread(ThirdPersonSeeThrough._ask_room.bind(which))
	return known[0]


static func _ask_room(which: RID) -> void:
	ThirdPersonSeeThrough._hear_room.call_deferred(which, RenderingServer.multimesh_get_aabb(which))


static func _hear_room(which: RID, room: AABB) -> void:
	if _rooms.has(which):
		_rooms[which][0] = room


## How see-through each of so many pieces in front of each other must be for all of them together to be `all`: one by one at 0.8, Rawhide's hide, ribs and guts
## add up to a wall.
static func each_piece(all: float, pieces: int) -> float:
	return pow(all, 1.0 / maxi(pieces, 1))


## All of them solid again (first person).
func clear() -> void:
	for f: Variant in fading.keys():
		_forget(f)
	if picture != null:
		picture.draw([] as Array[float], [] as Array[AABB], [] as Array[Color], 0.0)
	_draw_doors()


func _look_through_doors(cam: ThirdPersonCamera, from: Vector3, him: Vector3) -> void:
	_draw_doors()
	for n in cam.get_tree().get_nodes_in_group(Portal.GROUP):
		var door := n as Portal
		if door == null or not door.is_visible_in_tree():
			continue
		var a := door.to_local(from)
		var b := door.to_local(him)
		if a.z * b.z >= 0.0:
			continue
		var at := a.lerp(b, a.z / (a.z - b.z))
		if absf(at.x) < door.width * 0.5 + SOFT and at.y > -SOFT and at.y < door.height + SOFT:
			for piece in door.pieces():
				if piece.visible:
					piece.visible = false
					_doors.append(piece)


func _draw_doors() -> void:
	for piece: Variant in _doors:
		if is_instance_valid(piece):
			(piece as Node3D).visible = true
	_doors.clear()


## 0..1: how much of the way from `a` (the camera) to `b` (him) is in it.
static func _in_the_way(f: Fighter, a: Vector3, b: Vector3) -> float:
	if not f.visible:
		return 0.0
	var least := INF
	for c: Array in f.body.capsules():
		var near := Geometry3D.get_closest_points_between_segments(a, b, c[0], c[1])
		least = minf(least, near[0].distance_to(near[1]) - float(c[2]))
	return 1.0 - smoothstep(0.0, SOFT, least)


func _pieces_between(f: Fighter, a: Vector3, b: Vector3) -> int:
	var n := 0
	for one: Variant in _parts[f]:
		var g := one as MeshInstance3D if is_instance_valid(one) else null
		if g != null and g.is_visible_in_tree() and (g.global_transform * g.get_aabb()).intersects_segment(a, b) != null:
			n += 1
	return n


func _take_parts(f: Fighter) -> void:
	for g: Variant in _parts[f].keys():
		if not is_instance_valid(g) or not f.is_ancestor_of(g):   # (cut off, thrown: it's a thing of its own now)
			_let_go(f, g)
			_parts[f].erase(g)
	for g: GeometryInstance3D in f.find_children("*", "GeometryInstance3D", true, false):
		if g is EdgeLight or _parts[f].has(g):   # ("parry now" looks the same everywhere)
			continue
		if _drawn and SeeThroughPicture.can_hold(g):
			_parts[f][g] = SeeThroughPiece.new(g)
			(_parts[f][g] as SeeThroughPiece).put_on(SeeThroughPicture.layers_for(g, 0))
		else:
			_parts[f][g] = g.transparency


func _show(f: Variant, k: float) -> void:
	for g: Variant in _parts[f]:
		if is_instance_valid(g) and not _parts[f][g] is SeeThroughPiece:
			(g as GeometryInstance3D).transparency = maxf(float(_parts[f][g]), k)
