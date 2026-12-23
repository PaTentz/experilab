class_name ShotRows
extends RefCounted
## All the enemy shots of one kind in the air at one place (ShotField has one of these per kind): a line in these lists each, not a node, and
## drawn all in one go. A slot stays a shot's own as long as it flies; an ended one's is used again.

enum Waits { NOT_YET, HANGS, WENT_ON }   ## (ShotDef.pause_after) how far it is with that

const FIRST_SLOTS := 32
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)   # (a free slot is drawn with no size)
const NEAR_YOU := 1.1   # (metres round the middle of you, besides its own size and its way this tick: only then it's looked at closely)

static var _meshes := {}   # ShotBody -> its mesh in its true proportions

var def: ShotDef
var color: Color              ## all of them have the colour their file had when they were fired
var body: ShotBody
var top := 0                  ## no slot from here on is in use
var count := 0                ## how many fly

# One entry per slot.
var key := PackedInt64Array()        ## the number it was born with, never used again (0: the slot is free)
var born := PackedInt64Array()       ## the tick it was fired in, if it doesn't fly in that one yet
var at := PackedVector3Array()
var was := PackedVector3Array()      ## where it was before it last flew
var path := PackedVector3Array()     ## where it would be without its weave
var velocity := PackedVector3Array()
var age := PackedFloat64Array()
var life := PackedFloat64Array()
var radius := PackedFloat64Array()
var damage := PackedFloat64Array()
var speed_k := PackedFloat64Array()
var depth := PackedInt32Array()
var bounced := PackedInt32Array()
var aside := PackedByteArray()
var waits := PackedByteArray()
var going := PackedByteArray()       ## (1) the fight is over, and it's gone when this tick is
var way_kept := PackedVector3Array() ## (one that hangs, or a bolt) the way it was going, or lies
var shooter: Array = []              ## (may be freed by now)
var target: Array = []
var passed: Array = []               ## who dashed through it, or null
var light: Array = []                ## its own light, or null

var _field: ShotField
var _free := PackedInt32Array()
var _batch := MultiMesh.new()
var _shown: MultiMeshInstance3D


func _init(field: ShotField, d: ShotDef, c: Color) -> void:
	_field = field
	def = d
	color = c
	body = d.body_now()
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.mesh = _mesh_of(body)
	_shown = MultiMeshInstance3D.new()
	_shown.multimesh = _batch
	_shown.material_override = ShotLook.plain(c)
	_shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)   # (they're everywhere)
	_shown.ignore_occlusion_culling = true
	_shown.top_level = true
	field.add_child(_shown)
	_shown.global_transform = Transform3D.IDENTITY
	_grow(FIRST_SLOTS)


## Is a shot of this file fired now one of these? (The Lab may have changed its colour or its body since.)
func same(d: ShotDef, c: Color) -> bool:
	return def == d and color == c and body == d.body_now()


## Taken out of the game: nothing of these is left.
func gone() -> void:
	for i in top:
		if key[i] != 0:
			end(i, true)
	_shown.queue_free()


# ---------------------------------------------------------------- one comes, one goes

func add(k: int, from: Vector3, way: Vector3, by: Node3D, who: Node3D, deep: int, beside: bool, flies_from: int) -> void:
	var i := top
	if not _free.is_empty():
		i = _free[-1]
		_free.resize(_free.size() - 1)
	elif top == key.size():
		_grow(top * 2)
	top = maxi(top, i + 1)
	count += 1
	Shot.alive += 1
	key[i] = k
	born[i] = flies_from
	at[i] = from
	was[i] = from
	path[i] = from
	velocity[i] = way
	age[i] = 0.0
	life[i] = def.life
	radius[i] = def.radius
	damage[i] = def.damage
	speed_k[i] = Shot.speed_scale
	depth[i] = deep
	bounced[i] = 0
	aside[i] = int(beside)
	waits[i] = Waits.NOT_YET
	going[i] = 0
	way_kept[i] = Vector3.FORWARD
	shooter[i] = by
	target[i] = who
	passed[i] = null
	light[i] = _own_light(from) if def.glow else null
	_shown.visible = true
	_batch.visible_instance_count = top
	_batch.set_instance_transform(i, _lies(i))
	_batch.reset_instance_physics_interpolation(i)


## It's over, and its slot is free again. Its place under Max Enemy Shots and its light are given back when the tick is over, as a node's are
## (`at_once`: now).
func end(i: int, at_once := false) -> void:
	key[i] = 0
	count -= 1
	if at_once:
		Shot.alive -= 1
	else:
		_field.owed().places += 1
	shooter[i] = null
	target[i] = null
	passed[i] = null
	unlight(i, at_once)
	_free.append(i)
	_batch.set_instance_transform(i, GONE)
	_batch.reset_instance_physics_interpolation(i)
	if count == 0:
		_free.clear()
		top = 0
		_shown.visible = false


## It's gone when this tick is over; till then it flies on, but nobody counts on it.
func leave(i: int) -> void:
	going[i] = 1
	_field.owed().going.append([self, i, key[i]])


## Its light, if it has one, goes back to the shared cap.
func unlight(i: int, at_once: bool) -> void:
	if light[i] == null:
		return
	if at_once:
		Projectile.give_back_light()
	else:
		_field.owed().lights += 1
	if is_instance_valid(light[i]):
		(light[i] as Node).queue_free()
	light[i] = null


func _own_light(from: Vector3) -> OmniLight3D:
	var l := Projectile.take_light(color, maxf(2.5, def.radius * 6.0))
	if l != null:
		l.top_level = true
		_field.add_child(l)
		l.global_position = from
		l.reset_physics_interpolation()
	return l


func _grow(to: int) -> void:
	for list: Variant in [key, born, at, was, path, velocity, age, life, radius, damage, speed_k, depth, bounced, aside, waits, going, way_kept, shooter, target, passed, light]:
		list.resize(to)
	_batch.instance_count = to   # (this empties it)
	var flew := _field.flew()
	for i in to:   # (each is drawn on its way from where it was a tick ago, as it was)
		_batch.set_instance_transform(i, Transform3D(_lies(i).basis, was[i] if flew else at[i]) if i < top and key[i] != 0 else GONE)
	_batch.reset_instances_physics_interpolation()
	if flew:
		for i in top:
			if key[i] != 0:
				_batch.set_instance_transform(i, _lies(i))
	_batch.visible_instance_count = top


# ---------------------------------------------------------------- one tick of their flight

## All of them fly on. What one meets on its way (`you`: the middle of everyone they can hit) isn't settled here: it goes into `meets`, as
## [its key, these, its slot, from, to, the wall it meets or {}]; one whose time is up: [its key, these, its slot].
func fly(delta: float, tick: int, space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, you: PackedVector3Array, all_close: bool, meets: Array) -> void:
	var d := def
	var hangs := d.pause_after > 0.0
	var turns := d.homing > 0.0 or d.curve != 0.0 or d.accel != 0.0 or d.gravity != 0.0
	var homes := d.homing > 0.0
	var weaves := d.wave > 0.0
	var points := body.along_flight
	var slowest := d.min_speed
	var fastest := d.max_speed
	for i in top:
		if key[i] == 0 or born[i] == tick:
			continue
		var a := age[i] + delta
		age[i] = a
		var left := life[i] - delta
		life[i] = left
		if left <= 0.0:
			meets.append([key[i], self, i])
			continue
		if not (hangs and waits[i] != Waits.WENT_ON and _hangs(i)):
			var v := velocity[i]
			if turns:
				velocity[i] = ShotFlight.steer(d, v, at[i], a, speed_k[i], _goal(i) if homes else Vector3.INF, delta)
			else:   # (nothing changes it, unless it goes faster or slower than its file lets it)
				var speed := v.length()
				if speed > fastest * speed_k[i] or speed < slowest * speed_k[i]:
					velocity[i] = ShotFlight.steer(d, v, at[i], a, speed_k[i], Vector3.INF, delta)
				elif speed >= 0.001:
					velocity[i] = v / speed * speed   # (what steer comes to, rounding and all, without the call)
		var from := at[i]
		was[i] = from
		var to := path[i] + velocity[i] * delta
		path[i] = to
		if weaves:
			to += ShotFlight.weave(d, velocity[i], a)
		ray.from = from
		ray.to = to
		var wall := space.intersect_ray(ray)
		if not wall.is_empty() and (wall["collider"] is CharacterBody3D or wall["collider"] is RigidBody3D):
			wall = Shot.level_on(space, from, to)   # (a body in the way: it looks past it)
		var close := all_close or not wall.is_empty()
		if not close:
			var reach := radius[i] + NEAR_YOU + from.distance_to(to)
			for mid in you:
				if mid.distance_squared_to(from) < reach * reach:
					close = true
					break
		if close:
			meets.append([key[i], self, i, from, to, wall])
			continue
		at[i] = to
		if points:
			_batch.set_instance_transform(i, _lies(i))
		else:
			_batch.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (radius[i] * 2.0)), to))
		if light[i] != null:
			(light[i] as Node3D).global_position = to


## It's drawn where it is now (`turns`: along its flight; else as it lay).
func show(i: int, turns: bool) -> void:
	_batch.set_instance_transform(i, _lies(i, turns))
	if light[i] != null:
		(light[i] as Node3D).global_position = at[i]


## What it homes on is there, or INF.
func _goal(i: int) -> Vector3:
	var who: Variant = target[i]
	return ShotFlight.goal_on(who) if is_instance_valid(who) and (who as Node3D).is_inside_tree() else Vector3.INF


# It stops, hangs there a moment and goes on (ShotDef.pause_after): true while it hangs. As it stops and as it goes on, Shot says how.
func _hangs(i: int) -> bool:
	var now := waits[i] == Waits.HANGS
	if age[i] < def.pause_after and not now:
		return false
	if now and age[i] < def.pause_after + def.pause_for:
		return true
	return _field.pauses(self, i)


# How it lies: a ball anyhow, a bolt along its flight.
func _lies(i: int, turns := true) -> Transform3D:
	var size := Basis.from_scale(Vector3.ONE * (radius[i] * 2.0))
	if not body.along_flight:
		return Transform3D(size, at[i])
	if turns and velocity[i].length() > 0.1:
		way_kept[i] = velocity[i].normalized()
	var way := way_kept[i]   # (one that hardly moves lies as it did)
	return Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT) * size, at[i])


# The body's mesh in its true proportions (a bolt is long and thin), so that each only needs its size: stretched one by one in a batch, the
# light would fall on them wrong.
static func _mesh_of(b: ShotBody) -> Mesh:
	if b.size.is_equal_approx(Vector3.ONE):
		return b.mesh
	if _meshes.has(b) and _meshes[b][0] == b.mesh and _meshes[b][1] == b.size:
		return _meshes[b][2]
	var out := ArrayMesh.new()
	for s in b.mesh.get_surface_count():
		var parts := b.mesh.surface_get_arrays(s)
		var places: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
		for i in places.size():
			places[i] *= b.size
			normals[i] = (normals[i] / b.size).normalized()
		parts[Mesh.ARRAY_VERTEX] = places
		parts[Mesh.ARRAY_NORMAL] = normals
		parts[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_meshes[b] = [b.mesh, b.size, out]
	return out
