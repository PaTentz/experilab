class_name SeeThroughLights
extends RefCounted
## Which lights fall on the enemies you see through (SeeThroughPicture). A light throws only the shadows of what the camera sees, and theirs sees nothing of the place: the sun would
## shine on them through a roof, a lamp through a wall. So while they're in their picture every light near them that throws shadows is on a drawing layer of its own, and what it really
## reaches (nothing solid in between) is on that layer too: piece by piece, so half of one can stand in the shade. Afterwards every light has back what it had (light_cull_mask).

const FIRST := 20        ## its layer is this bit and the ones after it: no camera sees those, and the Inspector doesn't show them
const MOST := 11         ## so many lights can throw shadows round them at once, the nearest. Any more reach everybody
const ALL := ((1 << MOST) - 1) << FIRST
const TO_THE_SUN := 300.0   ## metres: what's further off throws no shadow on them
const SHORT := 0.4       ## metres: this near the lamp itself nothing counts (its own holder)
const LOOKS_AGAIN := 20  ## frames: which lights are near them now?

var lights: Array[Light3D] = []   ## the ones with a layer of their own now, in that order

var _had: Array[int] = []   # what each of them shines on by itself
var _next := 0           # frames till it looks again
var _bits := {}          # a piece of one (its id) -> the lights that reach it, as layers


## Each frame while somebody is in the picture: the boxes round them.
func choose(boxes: Array[AABB], place: SceneTree) -> void:
	_next -= 1
	if _next > 0:
		return
	_next = LOOKS_AGAIN
	var near: Array = []
	for n in place.get_nodes_in_group(ComicWorld.LIGHTS):
		var l := n as Light3D
		if l == null or not l.shadow_enabled or not l.is_visible_in_tree() or (l.light_cull_mask & Layers.SEEN_THROUGH == 0 and not l in lights):
			continue
		var off := -1.0   # (the sun is never too far)
		if not l is DirectionalLight3D:
			off = INF
			for b in boxes:
				off = minf(off, l.global_position.distance_to(b.get_center()) - b.size.length() * 0.5)
			if off > ((l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range):
				continue
		near.append([off, l])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var chosen: Array[Light3D] = []
	for e: Array in near.slice(0, MOST):
		chosen.append(e[1])
	if chosen == lights:
		return
	let_go()
	_next = LOOKS_AGAIN
	lights = chosen
	for i in lights.size():
		_had.append(lights[i].light_cull_mask)
		lights[i].light_cull_mask = _had[i] & ~(Layers.SEEN_THROUGH | Layers.BOSS_LIGHT | ALL) | 1 << (FIRST + i)


## The layers of the lights that reach this piece, whose middle is there. `bodies`: they themselves, and the others in the picture, are in nobody's light.
func reach(piece: int, at: Vector3, bodies: Array[RID], space: PhysicsDirectSpaceState3D) -> int:
	if _bits.has(piece) and (Engine.get_process_frames() + piece / 7) % 4 != 0:   # (each of them every fourth frame, not all in the same one)
		return _bits[piece]
	var out := 0
	for i in lights.size():
		if not is_instance_valid(lights[i]) or not lights[i].is_inside_tree():
			continue
		var l := lights[i]
		var from := at + l.global_basis.z.normalized() * TO_THE_SUN if l is DirectionalLight3D else l.global_position.move_toward(at, SHORT)
		var q := PhysicsRayQueryParameters3D.create(from, at, Layers.SOLID, bodies)   # (from the light, as its shadow: it shines out of what it's in)
		q.hit_back_faces = false
		if not l.shadow_enabled or space.intersect_ray(q).is_empty():
			out |= 1 << (FIRST + i)
	_bits[piece] = out
	return out


## Nobody is in the picture: every light as it was.
func let_go() -> void:
	for i in lights.size():
		if is_instance_valid(lights[i]):
			lights[i].light_cull_mask = _had[i]
	lights = []
	_had = []
	_bits.clear()
	_next = 0
