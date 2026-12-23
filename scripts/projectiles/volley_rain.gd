class_name VolleyRain
## A volley that comes down from above (VolleyDef.aim, "Rain on you" and "Rain on drop spots"): a mark on the floor where each drop will
## land, then the drop. Volley calls it for each burst.

const MARK_COLOR := Color(1.0, 0.3, 0.2, 0.55)
const CEILING_GAP := 0.3   ## indoors a drop starts this much under the ceiling, metres

static var _mark_mesh: CylinderMesh


## One burst of `v`'s rain.
static func fall(v: Volley, rng: RandomNumberGenerator) -> void:
	var place := v.get_parent() as Node3D
	if place == null:
		return
	var space := place.get_world_3d().direct_space_state
	for p in _places(v, rng):
		var ground := _floor_under(space, p)
		var top := ground + Vector3.UP * v.def.rain_height
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(ground + Vector3.UP * 0.3, top, Layers.SOLID))
		if not up.is_empty():
			top = (up["position"] as Vector3) + Vector3.DOWN * (v.def.shot.radius + CEILING_GAP)
		_drop(v, ground, top)


# Where the drops land: on the arena's drop spots, or round you (within width / 2).
static func _places(v: Volley, rng: RandomNumberGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if v.def.aim == VolleyDef.Aim.RAIN_ON_SPOTS and v.arena != null and is_instance_valid(v.arena):
		var spots := v.arena.spots(ArenaSpot.Kind.DROP)
		spots.shuffle()
		for s: Node3D in spots.slice(0, mini(v.def.count, spots.size())):
			out.append(s.global_position)
	if out.is_empty():
		var c := v.target.global_position if v.target_ok() else v.origin
		for i in v.def.count:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * v.def.width * 0.5
			out.append(c + Vector3(cos(a) * d, 0.0, sin(a) * d))
	return out


static func _floor_under(space: PhysicsDirectSpaceState3D, p: Vector3) -> Vector3:
	var hit := Combat.level_hit(space, p + Vector3.UP * 2.0, p + Vector3.DOWN * 30.0)   # (not the head of whoever stands there)
	return hit["position"] if not hit.is_empty() else p


# The mark on the floor now, the drop once it has shown for warn_time. The drop waits on the mark: clear the mark (a fight's end) and the
# drop never comes. The volley is often gone by then, so all the drop needs is kept here.
static func _drop(v: Volley, ground: Vector3, top: Vector3) -> void:
	var from := v.def
	var shot := from.shot
	var side := v.side
	var depth := v.depth
	var shooter: WeakRef = weakref(v.shooter) if v.shooter != null and is_instance_valid(v.shooter) else null
	var target: WeakRef = weakref(v.target) if v.target_ok() else null
	var mark := _mark(shot.radius + 0.35 + shot.blast_radius * 0.5)
	mark.set_meta(&"from", v.shooter)   # (whose: a fight's end clears only its own fighters' marks)
	v.get_parent().add_child(mark)
	mark.global_position = ground + Vector3.UP * 0.03
	var let_go := func() -> void:
		var holder := mark.get_parent()
		mark.queue_free()
		if holder == null or not holder.is_inside_tree() or (side.is_empty() and Shot.alive >= Shot.max_alive):
			return
		var by := shooter.get_ref() as Node3D if shooter != null else null
		var who := target.get_ref() as Node3D if target != null else null
		var falls := Vector3.DOWN * maxf(shot.speed * Volley.speed_of(side), 1.0)
		if shot is BeamDef:
			if side.is_empty() and (shooter == null or (by != null and not (by is Fighter and (by as Fighter).health.is_dead))):   # (its enemy died meanwhile: none comes)
				Beam.fire(from, holder, by, null, who, top, falls, false)
			return
		if side.is_empty() and ShotField.fire(holder, shot, by, who, top, falls, depth):
			return
		var k := Shot.new()
		k.def = shot
		k.shooter = by
		k.target = who
		k.depth = depth
		k.spawn_at = top
		k.take_side(side)
		k.velocity = falls
		holder.add_child(k)
	if v.def.warn_time <= 0.0:
		let_go.call()
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = v.def.warn_time
	t.autostart = true
	t.timeout.connect(let_go)
	mark.add_child(t)


static func _mark(radius: float) -> MeshInstance3D:
	if _mark_mesh == null:
		_mark_mesh = CylinderMesh.new()
		_mark_mesh.top_radius = 1.0
		_mark_mesh.bottom_radius = 1.0
		_mark_mesh.height = 0.02
		_mark_mesh.radial_segments = 24
		var m := StandardMaterial3D.new()
		m.albedo_color = MARK_COLOR
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(MARK_COLOR, 1.0)
		_mark_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _mark_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(radius, 1.0, radius)
	mi.add_to_group("volley_marks")
	return mi
