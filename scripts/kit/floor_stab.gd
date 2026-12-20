class_name FloorStab
extends Node3D
## One blade coming up out of the floor (StabDef), and the floor burning where it will. FloorStab.line() puts down a whole line.

const GROUP := "projectiles_left"   ## (Volley.clear_all takes them away with the rest of what a fighter left behind)
const BLADE := 2.95                 ## how long the mesh is: only its top comes out
const RISE := 0.05                  ## seconds it takes to be all the way up
const SINK := 0.22                  ## seconds it takes to go back down

var def: StabDef
var shooter: Fighter
var title := ""
var wait := 0.5          ## seconds until it comes up
var _t := 0.0
var _hit := {}
var _blade: MeshInstance3D
var _zone: MeshInstance3D
var _slit: MeshInstance3D
var _light: MeshInstance3D   ## red light standing up out of the floor, as high as the blades will reach: what you have to jump over
static var _mats := {}


## A line of them across where `target` will be when the first comes up, along the way it goes (standing still: from `f` to it).
static func line(d: StabDef, f: Fighter, target: Node3D, what: String) -> Array[FloorStab]:
	var out: Array[FloorStab] = []
	if d == null or target == null or not is_instance_valid(target) or not f.is_inside_tree():
		return out
	var v := (target as CharacterBody3D).velocity if target is CharacterBody3D else Vector3.ZERO
	v.y = 0.0
	var way := v.normalized() if v.length() > 2.0 else (target.global_position - f.global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else -f.global_basis.z
	var mid := (d.count - 1) * 0.5
	var there := Foresight.at(target, d.warn + mid * d.every)
	there.y = target.global_position.y
	var space := f.get_world_3d().direct_space_state
	for i in d.count:
		var p := there + way * (i - mid) * d.spacing
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 12.0, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(target.global_position + Vector3.UP, p + Vector3.UP, 1)).is_empty():   # (no floor there, or a wall before it)
			continue
		var s := FloorStab.new()
		s.def = d
		s.shooter = f
		s.title = what
		s.wait = d.warn + i * d.every
		f.get_parent().add_child(s)
		s.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), hit["position"])
		s.reset_physics_interpolation()
		out.append(s)
	if not out.is_empty():
		Sfx.play_def(d.warn_sound, out[out.size() / 2].global_position)
	return out


## Is there a floor for it where `target` will be `later` seconds from now, when it comes up?
static func has_floor(d: StabDef, target: Node3D, later: float) -> bool:
	var there := Foresight.at(target, later + d.warn + (d.count - 1) * 0.5 * d.every)
	there.y = target.global_position.y
	var hit := target.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(there + Vector3.UP, there + Vector3.DOWN * 3.0, 1))
	return not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.7


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group("floor_stabs")
	set_meta(&"from", shooter)
	_zone = _quad(Vector2(def.radius * 2.0, def.spacing), 0.02, 0.22)
	_slit = _quad(Vector2(def.radius * 2.0, def.spacing), 0.04, 0.95)
	_slit.scale.x = 0.05
	_light = _upright()
	if def.mesh != null:
		_blade = MeshInstance3D.new()
		_blade.mesh = def.mesh
		_blade.rotation.x = PI * 0.5   # (its point up)
		_blade.visible = false
		add_child(_blade)


# Light out of the floor, across the way: you see it coming even low and fast, when the floor itself is only a line.
func _upright() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(def.radius * 2.0, 1.0)
	q.center_offset = Vector3(0.0, 0.5, 0.0)   # (it stands on the floor)
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var key := "up" + AttackColors.LOOK.only_dodge.to_html()
	if not _mats.has(key):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(1, 1, 1, 0.85))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill_from = Vector2(0.0, 0.0)
		tex.fill_to = Vector2(0.0, 1.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = AttackColors.LOOK.only_dodge
		mat.albedo_texture = tex
		mat.disable_fog = true
		_mats[key] = mat
	m.material_override = _mats[key]
	m.scale.y = 0.01
	add_child(m)
	return m


# A patch of burning floor.
func _quad(size: Vector2, up: float, alpha: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	m.mesh = q
	m.position.y = up
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := Color(AttackColors.LOOK.only_dodge, alpha)
	var key := c.to_html()
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = c
		mat.disable_fog = true
		_mats[key] = mat
	m.material_override = _mats[key]
	add_child(m)
	return m


## It hurts now.
func live() -> bool:
	return _t >= wait and _t < wait + def.hurts_for


func _physics_process(delta: float) -> void:
	_t += delta
	var up := _t - wait
	if up < 0.0:
		var k := clampf(_t / maxf(wait, 0.01), 0.0, 1.0)
		_slit.scale.x = lerpf(0.05, 1.0, k * k)   # (it fills: full = now)
		_light.scale.y = def.height * (0.35 + 0.65 * minf(k * 1.6, 1.0))   # (there at once, as high as it will hurt well before it does)
		return
	if _zone.visible:
		_zone.visible = false
		_slit.visible = false
		_light.visible = false
		if _blade != null:
			_blade.visible = true
		Sfx.play_def(def.up_sound, global_position + Vector3.UP)
	if _blade != null:
		var out := up - def.hurts_for - def.stays
		var high := smoothstep(0.0, 1.0, clampf(up / RISE, 0.0, 1.0)) * (1.0 - smoothstep(0.0, SINK, out))
		_blade.position.y = lerpf(-3.2, def.height + 0.25 - BLADE, high)
	if live():
		Combat.zone_sphere(global_position + Vector3.UP * def.height * 0.5, def.radius)
		_touch()
	elif up > def.hurts_for + def.stays + SINK:
		queue_free()


func _touch() -> void:
	for p: Node3D in Players.targets():
		if _hit.has(p) or not p.has_method("receive_hit"):
			continue
		var off := p.global_position - global_position
		if Vector2(off.x, off.z).length() > def.radius + 0.35 or off.y > def.height or off.y < -1.6:
			continue
		_hit[p] = true
		for s: Node in get_tree().get_nodes_in_group("floor_stabs"):   # (the whole line is one blow: it gets you once)
			if (s as FloorStab).shooter == shooter and (s as FloorStab).def == def:
				(s as FloorStab)._hit[p] = true
		var away := Vector3(off.x, 0.0, off.z).normalized() if Vector2(off.x, off.z).length() > 0.05 else Vector3.UP
		var h := def.info(def.damage * Fighter.damage_scale, away, title)
		h.at = p.global_position
		h.by = shooter if is_instance_valid(shooter) else null
		p.call("receive_hit", h)
