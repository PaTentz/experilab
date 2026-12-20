class_name CutSlit
extends Node3D
## The line a flying cut opens in the floor and the wall it reaches (SlitDef): it's cut as the shot flies, burns, blades come up through all
## of it at once, and a scar stays. If the shot ends any other way (it got you, its fighter was opened) the line goes out: only the scar.

const GROUP := "projectiles_left"   ## (Volley.clear_all: a fight that ends puts it out, its scars stay; a new one takes them away)
const STEP := 0.6                   ## metres between two places of the line
const BLADE := 2.95                 ## how long the mesh is: only its top comes out
const RISE := 0.05
const SINK := 0.22
const COOL := 0.7                   ## seconds it glows on after the blades are gone
const ROOM := 0.35                  ## how wide you are

enum Is { CUTTING, BURNING, UP, SCAR }

static var _strip_look: ShaderMaterial
static var _light_look: ShaderMaterial

var def: SlitDef
var shooter: Node3D
var title := ""
var state := Is.CUTTING
var points := PackedVector3Array()
var normals := PackedVector3Array()
var starts := {}                  ## where a new piece begins: the floor had a gap or a step (a place's number -> true)
var across := Vector3.RIGHT       ## to the side of the line: the same on the floor and on the wall
var _t := 0.0
var _last := Vector3.INF          # (where the shot was)
var _gap := false
var _heat := 1.0
var _hit := {}
var _line: MeshInstance3D
var _light: MeshInstance3D
var _blades: MultiMeshInstance3D
var _up_from: Array[Transform3D] = []   # (each blade: where it stands when it's all the way up)


## A shot that cuts the floor, from where it leaves.
static func of(shot: KitShot) -> CutSlit:
	var s := CutSlit.new()
	s.def = shot.def.slit
	s.shooter = shot.shooter
	s.title = ("%s %s" % [str(shot.shooter.get("title")).to_lower() if is_instance_valid(shot.shooter) else "", s.def.label]).strip_edges()
	shot.get_parent().add_child(s)
	s.global_transform = Transform3D.IDENTITY
	s.reset_physics_interpolation()
	return s


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (nothing of it moves from tick to tick: the line grows, the blades are placed every frame)
	add_to_group(GROUP)
	add_to_group("cut_slits")
	set_meta(&"from", shooter)
	if _strip_look == null:
		_strip_look = ShaderMaterial.new()
		_strip_look.shader = load("res://assets/shaders/cut_slit.gdshader")
		_light_look = ShaderMaterial.new()
		_light_look.shader = load("res://assets/shaders/cut_slit_light.gdshader")
	_line = _part(_strip_look)
	_line.set_instance_shader_parameter(&"half_wide", def.radius)
	_line.set_instance_shader_parameter(&"gash", def.scar_width * 0.5)
	_line.set_instance_shader_parameter(&"colour", AttackColors.LOOK.only_dodge)


func _part(look: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


# ---------------------------------------------------------------- cutting

## The shot went on to `to`: the floor under its lower end is cut.
func fly(shot: KitShot, to: Vector3) -> void:
	if _last == Vector3.INF:
		_last = shot.spawn_at
		var way := shot.velocity.normalized()
		across = shot.half_long().cross(way).normalized() if shot.def.long > 0.0 else way.cross(Vector3.UP).normalized()
	var n := maxi(1, ceili(_last.distance_to(to) / STEP))
	for i in n:
		_floor(shot, _last.lerp(to, (i + 1.0) / n))
	_last = to
	_draw_line(false)


func _lower(shot: KitShot) -> Vector3:
	var half := shot.half_long()
	return half if half.y < 0.0 else -half


# The floor its lower end goes through there (nothing = it's too high over it).
func _floor(shot: KitShot, at: Vector3) -> Dictionary:
	var down := _lower(shot)
	var hit := shot._level_hit(at, at + down) if down.y < -0.2 else {}
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5:
		_gap = true
		return {}
	_add(hit["position"], hit["normal"])
	return hit


func _add(at: Vector3, normal: Vector3) -> void:
	var i := points.size()
	if i > 0 and not _gap and points[i - 1].distance_to(at) > STEP * 3.0:   # (over an edge)
		_gap = true
	if _gap or i == 0:
		starts[i] = true
	_gap = false
	points.append(at)
	normals.append(normal)


## The shot is at the end of its way (`hit`: the wall it met, or nothing): it cuts as much of the wall as it's long, and the line burns.
func land(shot: KitShot, hit: Dictionary) -> void:
	if state != Is.CUTTING:
		return
	if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.7 and not hit.get("collider") is RisingWall:   # (a wall going up would carry it off)
		_wall(shot, hit["position"])
	if points.size() < 2:
		queue_free()
		return
	state = Is.BURNING
	_t = 0.0
	_draw_line(true)
	_light = _part(_light_look)
	_light.mesh = _sheet()
	_light.set_instance_shader_parameter(&"colour", AttackColors.LOOK.only_dodge)
	_light.set_instance_shader_parameter(&"tall", def.height)
	_light.set_instance_shader_parameter(&"rise", 0.0)
	Sfx.play_def(def.warn_sound, _by_you())


func _wall(shot: KitShot, at: Vector3) -> void:
	fly(shot, at)
	var way := shot.velocity.normalized()
	var low := _lower(shot)
	if low.y < -0.2:
		_floor(shot, at - way * 0.15)
	var foot: float = points[-1].y if not points.is_empty() and points[-1].distance_to(Vector3(at.x, points[-1].y, at.z)) < STEP * 2.5 else -INF   # (where the floor meets it; often a round corner, too steep for a floor)
	var n := maxi(2, ceili(shot.def.long / (STEP * 0.8)))
	var back := at - way * 0.6
	_gap = foot == -INF
	for i in n + 1:
		var o := low.lerp(-low, i / float(n))
		if at.y + o.y < foot + 0.05:
			continue
		if not shot._level_hit(back, back + o).is_empty():   # (something between: a roof, a ledge)
			_gap = true
			continue
		var hit := shot._level_hit(back + o, back + o + way * 2.0)
		if hit.is_empty() or (hit["normal"] as Vector3).dot(way) > -0.1:
			_gap = true
			continue
		_add(hit["position"], hit["normal"])


# ---------------------------------------------------------------- burning, the blades, the scar

## Nothing comes of it any more: it goes dark, and what it has cut so far stays a scar.
func put_out() -> void:
	if state == Is.SCAR:
		return
	if points.size() < 2:
		queue_free()
		return
	_draw_line(true)
	_become_scar()


## The round piece of floor it's in (`far` metres from `mid`) goes (LooseFloor). Given back: its line on that, to go with it (null: none). What's cut
## into the wall and the rim stays.
func floor_goes(mid: Vector3, far: float) -> MeshInstance3D:
	put_out()
	if points.size() < 2:
		return null
	var goes := _those(mid, far, true)
	var stays := _those(mid, far, false)
	var out: MeshInstance3D = null
	if goes[0].size() >= 2:
		points = goes[0]
		normals = goes[1]
		starts = goes[2]
		out = MeshInstance3D.new()
		out.material_override = _strip_look
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for p: StringName in [&"half_wide", &"gash", &"colour", &"fill"]:
			out.set_instance_shader_parameter(p, _line.get_instance_shader_parameter(p))
		out.set_instance_shader_parameter(&"heat", 0.0)
		_draw_line(true, out)
	points = stays[0]
	normals = stays[1]
	starts = stays[2]
	if points.size() < 2:
		queue_free()
	else:
		_draw_line(true)
	return out


# Its places on that round piece of floor, or the others: [points, normals, starts].
func _those(mid: Vector3, far: float, on_it: bool) -> Array:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var first := {}
	var cut_off := true
	for i in points.size():
		var off := points[i] - mid
		if (normals[i].y > 0.5 and Vector2(off.x, off.z).length() < far) != on_it:
			cut_off = true
			continue
		if cut_off or starts.has(i):
			first[p.size()] = true
		cut_off = false
		p.append(points[i])
		n.append(normals[i])
	return [p, n, first]


func _become_scar() -> void:
	state = Is.SCAR
	remove_from_group("cut_slits")
	add_to_group("cut_scars")
	for m: Node3D in [_light, _blades]:
		if m != null:
			m.queue_free()
	_light = null
	_blades = null
	_line.set_instance_shader_parameter(&"fill", 0.0)
	var mine: Array[Node] = get_tree().get_nodes_in_group("cut_scars").filter(func(s: Node) -> bool: return (s as CutSlit).def == def and not s.is_queued_for_deletion())
	for i in mine.size() - def.scars:
		mine[i].queue_free()


## It hurts now.
func live() -> bool:
	return state == Is.UP and _t < def.hurts_for


func _physics_process(delta: float) -> void:
	if state == Is.CUTTING:
		return
	_t += delta
	match state:
		Is.BURNING:
			if _t >= def.warn:
				state = Is.UP
				_t = 0.0
				_light.visible = false
				_line.set_instance_shader_parameter(&"fill", 0.0)
				_raise()
				Sfx.play_def(def.up_sound, _by_you())
		Is.UP:
			if live():
				_touch()
			elif _t > def.hurts_for + def.stays + SINK:
				_become_scar()


func _process(delta: float) -> void:
	if state == Is.CUTTING:
		return
	var t := _t + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	if state == Is.BURNING:
		var k := clampf(t / maxf(def.warn, 0.01), 0.0, 1.0)
		_line.set_instance_shader_parameter(&"fill", lerpf(0.05, 1.0, k * k))   # (it fills: full = now)
		_light.set_instance_shader_parameter(&"rise", 0.35 + 0.65 * minf(k * 1.6, 1.0))
	elif state == Is.UP:
		var high := smoothstep(0.0, 1.0, clampf(t / RISE, 0.0, 1.0)) * (1.0 - smoothstep(0.0, SINK, t - def.hurts_for - def.stays))
		for i in _up_from.size():
			var at := _up_from[i]
			_blades.multimesh.set_instance_transform(i, at.translated(at.basis.z.normalized() * (1.0 - high) * (def.height + 0.6)))
	else:
		_heat = move_toward(_heat, 0.0, delta / COOL)
		_line.set_instance_shader_parameter(&"heat", _heat)
		if _heat <= 0.0:   # (a scar costs nothing but its drawing)
			set_process(false)
			set_physics_process(false)


# A row of blades along it, each a little different.
func _raise() -> void:
	if def.mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = points.size()
	var left := 0.0
	for i in points.size() - 1:
		if starts.has(i + 1):
			continue
		var a := points[i]
		var way := points[i + 1] - a
		var long := way.length()
		if long < 0.01:
			continue
		while left < long:
			var n := normals[i].lerp(normals[i + 1], left / long).normalized()
			var b := Basis.looking_at(n, -way / long) if absf(n.dot(way / long)) < 0.95 else Basis.looking_at(n, across)
			b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.22, 0.22)) * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			_up_from.append(Transform3D(b, a + way * left / long - n * (BLADE - def.height * rng.randf_range(0.85, 1.12))))
			left += def.spacing
		left -= long
	_blades = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = def.mesh
	mm.instance_count = _up_from.size()
	_blades.multimesh = mm
	_blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	_blades.custom_aabb = box.grow(4.0)
	for i in _up_from.size():
		mm.set_instance_transform(i, _up_from[i].translated(_up_from[i].basis.z.normalized() * (def.height + 0.6)))
	add_child(_blades)


## The place of it that would get someone standing at `feet`, this tall (more room = it's near them, not in them yet); INF = none.
func reaches(feet: Vector3, tall: float, room := 0.0) -> Vector3:
	var wide := def.radius + ROOM
	var low := feet + Vector3.UP * minf(0.1, tall * 0.5)
	var high := feet + Vector3.UP * maxf(tall - ROOM, tall * 0.5)
	var best := INF
	var at := Vector3.INF
	for i in points.size():
		var p := points[i]
		if p.distance_squared_to(feet) > 64.0 + wide * wide:
			continue
		var out := normals[i] * def.height
		var two := Geometry3D.get_closest_points_between_segments(low, high, p, p + out)
		var off := two[0] - two[1]
		var up := (two[0] - p).dot(normals[i])
		if up > def.height or up < -1.6:   # (over the blades, or on the other side of the floor)
			continue
		var d := (off - normals[i] * off.dot(normals[i])).length()
		if d <= wide + room and d < best:
			best = d
			at = p
	return at


func _touch() -> void:
	for i in range(0, points.size(), 2):
		Combat.zone_sphere(points[i] + normals[i] * def.height * 0.5, def.radius)
	for p: Node3D in Players.targets():
		if _hit.has(p) or not p.has_method("receive_hit"):
			continue
		var at := reaches(p.global_position, KitShot._tall(p))
		if at == Vector3.INF:
			continue
		_hit[p] = true   # (all of it is one blow: it gets you once)
		var off := (p.global_position - at).dot(across)
		var h := def.info(def.damage * Fighter.damage_scale, across * (1.0 if off >= 0.0 else -1.0), title)
		h.at = p.global_position
		h.by = shooter if is_instance_valid(shooter) else null
		p.call("receive_hit", h)


# Where you hear it: the place of it nearest to you.
func _by_you() -> Vector3:
	var all := Players.targets()
	var best := points[0]
	if not all.is_empty():
		var me: Vector3 = (all[0] as Node3D).global_position
		for p in points:
			if p.distance_squared_to(me) < best.distance_squared_to(me):
				best = p
	return best


# ---------------------------------------------------------------- its meshes

# A strip as wide as it hurts, laid on the floor and the wall. UV = metres to the side, metres along.
func _draw_line(done: bool, into: MeshInstance3D = null) -> void:
	if points.size() < 2:
		return
	into = _line if into == null else into
	var along := _strip(func(i: int, k: int) -> Vector3: return points[i] + normals[i] * 0.03 + across * (def.radius if k == 1 else -def.radius),
		func(k: int, m: float) -> Vector2: return Vector2(def.radius if k == 1 else -def.radius, m), into)
	into.set_instance_shader_parameter(&"ends_at", along if done else 1.0e6)


# Light standing up out of it, as high as the blades will reach. UV.y = 0 on the floor, 1 at the top.
func _sheet() -> ArrayMesh:
	var m := MeshInstance3D.new()
	_strip(func(i: int, k: int) -> Vector3: return points[i] + normals[i] * (0.02 + def.height * k), func(k: int, at: float) -> Vector2: return Vector2(at, k), m)
	var out := m.mesh as ArrayMesh
	m.free()
	return out


# Two edges along the line, a piece for each stretch without a gap. Gives how long it is.
func _strip(place: Callable, uv: Callable, into: MeshInstance3D) -> float:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	var along := 0.0
	for i in points.size():
		if i > 0 and not starts.has(i):
			along += points[i].distance_to(points[i - 1])
			var a := i * 2
			ids.append_array(PackedInt32Array([a - 2, a - 1, a, a, a - 1, a + 1]))
		for k in 2:
			verts.append(place.call(i, k))
			norms.append(normals[i])
			uvs.append(uv.call(k, along))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	if not ids.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	into.mesh = mesh
	return along
