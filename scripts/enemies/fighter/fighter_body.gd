class_name FighterBody
extends RefCounted
## A fighter's body in the world: where your hits land on it, how high it reaches, how big it is, whether you run through it, and how
## often what you see of it has to move. Every Fighter has one (Fighter.body); its rigs ask it for their ticks.

const OVER_HEAD := 0.2       ## metres between what you see of its body and what hangs over it...
const OVER_HEAD_FAR := 0.03  ## ...at least this share of how far away it is (far off, so it never touches)

var f: Fighter
var shape: CollisionShape3D   ## its "Shape" node, the capsule it stands and is hit with (null: it has none)

var _built := {}             # its 3D children as the scene built them: node -> [position, scale] (its size works from these)
var _let: Array[Player] = []   # who runs through it now
var _capsules: Array = []    # what get_hit_capsules said last, and on which tick and frame
var _capsules_at := Vector2i(-1, -1)
var _ends_known := false     # the lowest and the highest of those are worked out: where, and how high
var _lo := Vector3.ZERO
var _hi := Vector3.ZERO
var _low := INF
var _high := -INF
var _meshes: Array[MeshInstance3D] = []   # what you see of it
var _over := 0.0             # how far over its middle its top is on your screen, evened out (its legs move, the bar shouldn't jump)
var _over_at := -1.0
var _step_t := 0.0           # seconds since its rig last moved, and the ticks until it does again
var _step_in := 0


func _init(of: Fighter) -> void:
	f = of


## Its scene is there (Fighter._ready): from here on its size counts.
func build() -> void:
	shape = f.get_node_or_null("Shape") as CollisionShape3D
	for n in f.get_children():
		if n is Node3D:
			_built[n] = [(n as Node3D).position, (n as Node3D).scale]
	apply_size()


## Its body and its shapes at Fighter.size.
func apply_size() -> void:
	for n: Node3D in _built:
		if is_instance_valid(n):
			n.position = (_built[n][0] as Vector3) * f.size
			n.scale = (_built[n][1] as Vector3) * f.size


## Off: nothing hits it or bumps into it (it died, it's out of the fight for a while). On again: all of it but the parts that broke.
func be_there(on: bool) -> void:
	if shape != null:
		shape.set_deferred("disabled", not on)
	for p in f.parts:
		if not on or not p.is_broken:
			p.set_shootable(on)


# ---------------------------------------------------------------- where your hits land

## Do your hits land on its body parts (FighterDef.hits_on_parts), not on its one standing shape?
func hit_on_parts() -> bool:
	return f.def != null and f.def.hits_on_parts and not f.parts.is_empty() and (f.health == null or not f.health.is_dead)


## Where your hits land, as one capsule: [segment start, segment end, radius]. Hit on its parts: from its lowest one to its highest.
func capsule() -> Array:
	return _around_parts() if hit_on_parts() else _standing()


## Every shape your hits land on: its body parts, a little bigger (FighterDef.part_reach), or its one standing shape.
func capsules() -> Array:
	if not hit_on_parts():
		return [_standing()]
	var now := Vector2i(Engine.get_physics_frames(), Engine.get_process_frames())
	if now == _capsules_at:
		return _capsules
	_capsules_at = now
	_capsules = []
	_ends_known = false
	var grow := f.def.part_reach
	for p in f.parts:
		if p.is_broken or not p.is_inside_tree():
			continue
		for cs in p.shapes():
			if cs.shape != null and not cs.disabled:
				_capsules.append(ShapeMath.capsule_of(cs, grow))
	if _capsules.is_empty():
		_capsules = [_standing()]
	return _capsules


func _around_parts() -> Array:
	var all := capsules()
	if not _ends_known:   # (once for all who ask in this tick)
		_ends_known = true
		_low = INF
		_high = -INF
		for c: Array in all:
			var thick: float = c[2]
			for i in 2:
				var e: Vector3 = c[i]
				if e.y - thick < _low:
					_low = e.y - thick
					_lo = Vector3(e.x, _low, e.z)
				if e.y + thick > _high:
					_high = e.y + thick
					_hi = Vector3(e.x, _high, e.z)
	var r := _thick()
	if _high - _low <= r * 2.0:
		var mid := (_lo + _hi) * 0.5
		return [mid, mid, r]
	return [_lo + Vector3.UP * r, _hi + Vector3.DOWN * r, r]


# How thick its standing shape is (its radius).
func _thick() -> float:
	var cap := shape.shape as CapsuleShape3D if shape != null else null
	return cap.radius * shape.global_basis.get_scale().x if cap != null else 0.6


func _standing() -> Array:
	var cap := shape.shape as CapsuleShape3D if shape != null else null
	if cap == null:
		return [f.global_position + Vector3.UP * 0.6, f.global_position + Vector3.UP * 1.6, 0.6]
	var c := shape.global_position
	var up := shape.global_basis.y.normalized()
	var s := shape.global_basis.get_scale().x   # (Fighter.size grows the shape's node)
	var half := maxf(cap.height * 0.5 - cap.radius, 0.0) * s
	return [c - up * half, c + up * half, cap.radius * s]


## The top of what your hits land on right now (world height).
func top_y() -> float:
	var c := capsule()
	return maxf((c[0] as Vector3).y, (c[1] as Vector3).y) + float(c[2])


## Its chest: where a shot comes from when a move names no node.
func chest() -> Vector3:
	var c := capsule()
	return (c[0] as Vector3).lerp(c[1], 0.8)


## Where its small bar, the rings of what's building on it and their names hang: just over its body AS YOU
## SEE IT. "Up" is up on your screen: something flying over you would otherwise carry them across its
## middle. Standing so close that its top is off the screen, they stay at the screen's upper edge.
func over_head() -> Vector3:
	var at := f.global_position
	var mid := Vector3(at.x, shape.global_position.y if shape != null else at.y + 1.0, at.z)
	var cam := f.get_viewport().get_camera_3d()
	var plain := Vector3(mid.x, top_y() + OVER_HEAD, mid.z)
	if cam == null:
		return plain
	var to_cam := cam.global_transform.affine_inverse()
	var m := to_cam * mid
	var away := -m.z
	if away < 0.3:   # (beside or behind you)
		return plain
	var top := _top_on_screen(to_cam, away)
	if top == -INF:   # (nothing of it to see)
		return plain
	var over := top * away - m.y
	var now := Fx.now()
	var dt := now - _over_at
	if dt > 0.0:
		_over = over if _over_at < 0.0 or dt > 0.25 else lerpf(_over, over, 1.0 - exp(-14.0 * dt))
		_over_at = now
	var up := _over + maxf(OVER_HEAD, OVER_HEAD_FAR * away)
	var edge := tan(deg_to_rad(cam.fov) * 0.5) * 0.95 * away   # (the screen's upper edge at its distance)
	if m.y < edge:
		up = minf(up, edge - m.y)
	return mid + cam.global_basis.y * up


# How high on the screen what you see of it reaches: height over distance (-INF: nothing to see).
func _top_on_screen(to_cam: Transform3D, away: float) -> float:
	if _meshes.is_empty() and f.has_node("Body"):
		for n in f.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			_meshes.append(n as MeshInstance3D)
	var top := -INF
	for n in _meshes:
		if not is_instance_valid(n) or n.mesh == null or not n.is_visible_in_tree():
			continue
		var box := n.mesh.get_aabb()
		var xf := to_cam * n.global_transform
		for i in 8:
			var p := xf * box.get_endpoint(i)
			if -p.z > away * 0.5:
				top = maxf(top, p.y / -p.z)
	return top


# ---------------------------------------------------------------- running through it

## Lets through whoever may run through it now: everybody (FighterDef.blocks_you off), or a dash (dash_through), until they're out of it.
func let_through() -> void:
	if f.def.blocks_you and not f.def.dash_through:
		if not _let.is_empty():
			be_solid()
		return
	for p in Players.all():
		var through := not f.def.blocks_you or p.is_dashing() or (_let.has(p) and _is_inside(p))   # (solid again once you're out of it)
		if through and not _let.has(p):
			p.add_collision_exception_with(f)
			_let.append(p)
		elif not through and _let.has(p):
			p.remove_collision_exception_with(f)
			_let.erase(p)


## Nobody runs through it any more.
func be_solid() -> void:
	for p: Variant in _let:
		if is_instance_valid(p):
			(p as Player).remove_collision_exception_with(f)
	_let.clear()


# Is that player still standing in its body (a dash went through it)?
func _is_inside(p: Player) -> bool:
	var c := shape.shape as CapsuleShape3D if shape != null else null
	var off := p.global_position - f.global_position
	return c != null and absf(off.y) < c.height * f.size and Vector2(off.x, off.z).length() < (c.radius + 0.55) * f.size


# ---------------------------------------------------------------- how often you see it move

## A rig asks this every tick: the seconds to move its body by now, or 0 = not this tick. Near you it's every
## tick; far off, or out of sight behind you, less often: with fifty of them that's most of what they cost.
func step(delta: float) -> float:
	_step_t += delta
	_step_in -= 1
	if _step_in > 0:
		return 0.0
	_step_in = 1
	var cam := f.get_viewport().get_camera_3d()
	if cam != null:
		var d := cam.global_position.distance_to(f.global_position)
		if d > 20.0 and (d > 50.0 or cam.is_position_behind(f.global_position)):
			_step_in = 2
		if f.situation == &"idle" and d > 25.0:
			_step_in = 3 if d < 60.0 else 8
	var t := _step_t
	_step_t = 0.0
	return t
