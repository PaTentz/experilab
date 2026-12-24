class_name ThirdPersonSeeThrough
extends RefCounted
## An enemy that gets between the camera behind him and him (ThirdPersonCamera) goes see-through till it's out of the way: big ones would fill your
## screen. The ring round the crosshair says what it does meanwhile (ThreatRing). A door between them isn't drawn at all: you come out of one with your back
## to it.

const SHORT_OF_HIM := 0.7   ## metres: an enemy this near his back is beside him, not in front of the camera
const SOFT := 0.5           ## metres round its body where it starts to go

var fading := {}   ## Fighter -> how see-through it is now (0..1)
var _doors: Array[GeometryInstance3D] = []   ## the pieces of doors that aren't drawn now
var _meshes := {}  ## Fighter -> its GeometryInstance3Ds, each with how see-through it is by itself
var _layers := {}  ## Fighter -> the most of its pieces that were in front of each other between them (hide, ribs, guts)


## Each frame, once the camera stands: `him` = where his head is.
func look(cam: ThirdPersonCamera, him: Vector3, delta: float) -> void:
	var from := cam.global_position
	var way := him - from
	var far := way.length()
	var to := from + way * maxf(far - SHORT_OF_HIM, 0.0) / maxf(far, 0.01)
	var most := cam.enemy_see_through
	if most > 0.0:
		for f in Fighters.near(him, far + ThirdPersonCamera.BIG):
			if not fading.has(f) and _in_the_way(f, from, to) > 0.0:
				fading[f] = 0.0
				_meshes[f] = _parts_of(f)
				_layers[f] = 1
	_look_through_doors(cam, from, him)
	for f: Variant in fading.keys():
		if not is_instance_valid(f) or not (f as Fighter).is_inside_tree():
			_forget(f)
			continue
		var want := _in_the_way(f, from, to) if most > 0.0 and not (f as Fighter).health.is_dead else 0.0
		fading[f] = move_toward(fading[f], want, delta / maxf(cam.enemy_fade_time, 0.01))
		if want > 0.0:
			_layers[f] = maxi(_layers[f], _pieces_between(f, from, to))
		_show(f, float(fading[f]) * each_piece(most, _layers[f]))
		if fading[f] <= 0.0 and want <= 0.0:
			_forget(f)


func _forget(f: Variant) -> void:
	fading.erase(f)
	_meshes.erase(f)
	_layers.erase(f)


## How see-through each of so many pieces in front of each other must be for all of them together to be `all`: one by one at 0.8, Rawhide's hide, ribs and guts
## add up to a wall.
static func each_piece(all: float, pieces: int) -> float:
	return pow(all, 1.0 / maxi(pieces, 1))


## All of them solid again (first person).
func clear() -> void:
	for f: Variant in fading.keys():
		if is_instance_valid(f):
			_show(f, 0.0)
	fading.clear()
	_meshes.clear()
	_layers.clear()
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
	for one: Array in _meshes[f]:
		var g := one[0] as MeshInstance3D if is_instance_valid(one[0]) else null
		if g != null and g.is_visible_in_tree() and (g.global_transform * g.get_aabb()).intersects_segment(a, b) != null:
			n += 1
	return n


static func _parts_of(f: Fighter) -> Array:
	var out := []
	for g: Node in f.find_children("*", "GeometryInstance3D", true, false):
		if not g is EdgeLight:   # ("parry now" looks the same everywhere)
			out.append([g, (g as GeometryInstance3D).transparency])
	return out


func _show(f: Fighter, k: float) -> void:
	for one: Array in _meshes[f]:
		if is_instance_valid(one[0]):
			(one[0] as GeometryInstance3D).transparency = maxf(float(one[1]), k)
