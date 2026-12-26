class_name Blood
extends Node3D
## Blood that stays (Fx.bleed): drops fly out, and where each lands it leaves a mark; on a wall it runs down. Works in every place, in any
## colour: whatever the one it comes out of is made of. It never shines (a white glint = parry now) and never glows (bright red = only dodge).
## The graphics card flies the drops and draws the marks, each all together; here only the way of each drop is followed, for where it lands.

const DROP := preload("res://assets/shaders/blood_drop.gdshader")
const MARK := preload("res://assets/shaders/blood_mark.gdshader")
const POOLS := [preload("res://assets/textures/blood/pool_1.res"), preload("res://assets/textures/blood/pool_2.res")]
const SPLASHES := [preload("res://assets/textures/blood/splash_1.res"), preload("res://assets/textures/blood/splash_2.res")]
const DULL := preload("res://assets/textures/blood/dull.res")   ## (it takes the shine off what it lies on)
const GRAVITY := 18.0
const FLIES := 3.0           ## seconds: one that meets nothing is gone
const STEP := 0.07           ## seconds of its way looked at in one go
const EARLY := 0.0001        ## seconds: looked at this much too soon rather than a frame late (rounding)
const SIZES := [0.5, 0.5, 0.5, 0.8, 0.8, 1.2, 1.7, 2.6]
const FADE := 2.0            ## seconds a mark takes to go
const DEEP := 0.7            ## metres up and down a pool or a splash reaches (over a small step, not up a wall)

const A_WHOLE_TRY := 7200.0  ## seconds (stays())
const MOST_IN_A_TRY := 6000  ## marks at once while they stay that long

class Drop:
	var from: Vector3
	var speed: Vector3
	var born := 0.0
	var big := 1.0
	var color: Color
	var slot := 0
	var seen_to := 0.0       ## its way is clear up to here (seconds of its flight)
	var lands := -1.0        ## it lands then (-1: not known yet)
	var hit := {}
	var saw: Transform3D     ## where what it lands on was when that was found, if it's one that moves
	var next := 0.0          ## nothing happens to it before then (Blood's clock): it's looked at again, lands or is gone

	func at(t: float) -> Vector3:
		return from + speed * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)

## What moves (a platform, a block that slides away) takes the marks on it along.
class Ride:
	var on: AnimatableBody3D
	var was: Transform3D     ## where it was when its marks were last put
	var marks: Array[int] = []

var landed := 0              ## marks made so far (tests)
var pools: Array = []        ## the pools and splashes that lie around, the oldest first
var _now := 0.0
var _drops: Array[Drop] = []
var _free: Array[int] = []
var _air: MultiMeshInstance3D
var _marks: MultiMeshInstance3D
var _next_mark := 0
var _where: Array[Transform3D] = []   # each mark as the card has it
var _rides := {}             # what moves (its instance id) -> its Ride
var _rider := {}             # a mark -> what it rides on
var _seen_through := 0.0     # Effects Opacity as it's drawn now
var _last_until := -1.0      ## the last mark is gone by then
var _whole_try := false      # there are some that stay till the try is over
var _sinking: StaticBody3D   # a whole floor on its way down (floor_goes())...
var _sinking_from: Vector4   # ...where the middle of its top was, and how far round that it reaches


func _init() -> void:
	name = "Blood"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_PAUSABLE


## None of it left (a restart).
func clear() -> void:
	_sinking = null
	for d: Variant in pools:
		if is_instance_valid(d):
			(d as Node).queue_free()
	pools.clear()
	_start_over()


func _start_over() -> void:
	_drops.clear()
	_now = 0.0
	_last_until = -1.0
	_no_marks()
	for m: MultiMeshInstance3D in [_air, _marks]:
		if m != null:
			m.queue_free()
	_air = null
	_marks = null


func _no_marks() -> void:
	_whole_try = false
	_next_mark = 0
	_where.clear()
	_rides.clear()
	_rider.clear()


## Seconds a mark stays. In the drawn comic and in the pixel look: till the try is over.
static func stays() -> float:
	return A_WHOLE_TRY if Bleeding.stays() else Fx.blood_time


## What stays till the try is over: seen or not (ComicLook and PixelLook, their switches). Out of sight it's still there.
func show_whole_try(yes: bool) -> void:
	for d: Variant in pools:
		if is_instance_valid(d) and (d as Node).has_meta(&"whole_try"):
			(d as Node3D).visible = yes
	if _marks != null:
		(_marks.material_override as ShaderMaterial).set_shader_parameter(&"whole_try_ones", yes)


## A whole floor goes down with the small marks on it, up to `far` metres round `what` (LooseFloor: the middle of its top). Once `what` is gone
## another floor lies where it was, and they lie on that. (Thousands of them, too many to move one by one: the card does it.)
func floor_goes(what: StaticBody3D, far: float) -> void:
	_sinking = what
	_sinking_from = Vector4(what.global_position.x, what.global_position.y, what.global_position.z, far)


# How far down it is, as it's drawn now.
func _sunk() -> float:
	if not is_instance_valid(_sinking) or not _sinking.is_inside_tree():
		_sinking = null
		return 0.0
	return _sinking_from.y - _sinking.get_global_transform_interpolated().origin.y


func _moves(on: Object) -> bool:
	return on is AnimatableBody3D or (on != null and on == _sinking)


func _most() -> int:   # (some of a whole try there, out of sight: room for them too, or the next one would sweep them away)
	return maxi(Fx.max_blood_marks, MOST_IN_A_TRY) if (Bleeding.stays() or _whole_try) and Fx.max_blood_marks > 0 else Fx.max_blood_marks


## How many drops are in the air (tests).
func flying() -> int:
	return _drops.size()


## `count` drops out of `at` along `way`, at up to `how_fast` m/s. `wide`: how far they stray from it (0 = all one way, 1 = every way).
## `big`: how big they are.
func bleed(at: Vector3, way: Vector3, count: int, how_fast: float, color: Color, wide := 0.3, big := 1.0) -> void:
	if count <= 0:
		return
	if _air != null and _air.multimesh.instance_count != maxi(Fx.max_blood_drops, 1):   # (the Lab's slider moved)
		_start_over()
	_be_there()
	var dir := way.normalized() if way.length() > 0.01 else Vector3.UP
	for i in count:
		var d := Drop.new()
		d.from = at
		d.speed = (dir + Vector3(randfn(0.0, wide), randfn(0.0, wide), randfn(0.0, wide))).normalized() * how_fast * randf_range(0.25, 1.0)
		d.born = _now + randf() * 0.03
		d.next = d.born
		d.big = float(SIZES.pick_random()) * big
		d.color = color
		_add(d)


func _add(d: Drop) -> void:
	if _free.is_empty():
		_end(_drops.pop_front())
	d.slot = _free.pop_back()
	_drops.append(d)
	var mm := _air.multimesh
	mm.set_instance_transform(d.slot, Transform3D(d.speed, Vector3(d.born, FLIES, 0.008 + 0.006 * d.big), Vector3.ZERO, d.from))
	mm.set_instance_color(d.slot, d.color.srgb_to_linear())   # (the card takes it as it comes)


func _end(d: Drop) -> void:
	_free.append(d.slot)
	_air.multimesh.set_instance_transform(d.slot, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))


func _process(delta: float) -> void:
	if _air == null:
		return
	_now += delta
	(_air.material_override as ShaderMaterial).set_shader_parameter(&"now", _now)
	var look := _marks.material_override as ShaderMaterial
	look.set_shader_parameter(&"now", _now)
	look.set_shader_parameter(&"sinking_from", _sinking_from)
	look.set_shader_parameter(&"sunk", _sunk())
	if _seen_through != Fx.effects_opacity:
		_seen_through = Fx.effects_opacity
		for m: MultiMeshInstance3D in [_air, _marks]:
			m.transparency = 1.0 - clampf(_seen_through, 0.0, 1.0)
	for id: int in _rides.keys():
		_go_along(id)
	if _drops.is_empty():
		if _now > _last_until:   # (nothing left of it anywhere: the clock starts anew, the card counts less finely the further it gets)
			_start_over()
		return
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.SOLID
	for i in range(_drops.size() - 1, -1, -1):
		var d := _drops[i]
		if d.next > _now:   # (hundreds fly at once: most frames nothing is due on most of them)
			continue
		var t := _now - d.born
		while d.lands < 0.0 and d.seen_to <= t and d.seen_to < FLIES:
			_look_ahead(d, space, ray)
		if d.lands >= 0.0 and t >= d.lands:
			_land(d)
		elif t < FLIES:
			d.next = d.born + minf(d.lands if d.lands >= 0.0 else d.seen_to, FLIES) - EARLY
			continue
		_end(d)
		_drops.remove_at(i)


# The next bit of its way: is there anything on it?
func _look_ahead(d: Drop, space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D) -> void:
	ray.from = d.at(d.seen_to)
	ray.to = d.at(d.seen_to + STEP)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and not (hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D):   # (somebody alive: past them)
		d.lands = d.seen_to + STEP * ray.from.distance_to(hit["position"]) / maxf(ray.from.distance_to(ray.to), 0.0001)
		d.hit = hit
		if _moves(hit["collider"]):
			d.saw = _solid_at(hit["collider"] as PhysicsBody3D)
	d.seen_to += STEP


func _land(d: Drop) -> void:
	if not Fx.blood_marks or Fx.max_blood_marks <= 0 or not is_instance_valid(d.hit["collider"]):   # (what was there is gone)
		return
	var on: Object = d.hit["collider"]
	var at: Vector3 = d.hit["position"]
	var n: Vector3 = d.hit["normal"]
	if _moves(on):   # (it moved on since)
		var moved := _solid_at(on as PhysicsBody3D) * d.saw.affine_inverse()
		at = moved * at
		n = (moved.basis * n).normalized()
	var v := d.speed + Vector3.DOWN * GRAVITY * d.lands
	var along := v - n * v.dot(n)
	var slant := along.length() / maxf(absf(v.dot(n)), 2.0)
	var r := 0.045 * d.big
	if along.length() < 0.05:
		along = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP)
	mark(at, n, along, r, clampf(slant * r * 2.6, 0.0, r * 7.0), d.color, on)
	if absf(n.y) < 0.5 and d.big > 1.0:   # (a wall: it runs down)
		for i in 1 + roundi(d.big * 0.5):
			_runs_down(at + n.cross(Vector3.UP) * randf_range(-0.6, 0.6) * r, n, r * randf_range(0.35, 0.6), randf_range(3.0, 10.0) * r, d.color, on)


## One mark: `r` metres round, its tail `tail` metres along `along` (the way it was going). `on`: what it's on.
func mark(at: Vector3, n: Vector3, along: Vector3, r: float, tail: float, color: Color, on: Object = null) -> void:
	along = (along - n * along.dot(n)).normalized()
	var wide := r * 3.6
	tail = _goes_on(at, n, along, tail)
	_put(Transform3D(along.cross(n) * wide, along * (wide + tail), Vector3.ZERO, at + n * 0.012 + along * tail * 0.5), Color(r, tail, 0.0), color, on)


func _runs_down(at: Vector3, n: Vector3, r: float, far: float, color: Color, on: Object = null) -> void:
	var up := (Vector3.UP - n * n.y).normalized()
	far = _goes_on(at, n, -up, far)
	if far < r:   # (it's at the edge already)
		return
	var high := far + r
	_put(Transform3D(up.cross(n) * r * 3.0, up * high, Vector3.ZERO, at + n * 0.014 - up * high * 0.5), Color(r, far, 1.0), color, on)


# How far along `way` what it's on goes on, up to `far` metres: blood doesn't hang in the air past an edge.
func _goes_on(at: Vector3, n: Vector3, way: Vector3, far: float) -> float:
	if far < 0.04:   # (too little to see)
		return far
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.SOLID
	for part: float in [1.0, 0.75, 0.5, 0.25]:
		var there := at + way * far * part
		ray.from = there + n * 0.1
		ray.to = there - n * 0.1
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return far * part
	return 0.0


func _put(xf: Transform3D, how: Color, color: Color, on: Object = null) -> void:
	_be_there()
	var most := _most()
	var mm := _marks.multimesh
	if mm.instance_count != most:   # (the Lab's slider moved: they start over)
		mm.visible_instance_count = 0
		mm.instance_count = most
		_no_marks()
	xf.basis.z = Vector3(_now, stays() + FADE, randf() * 50.0)
	if _rider.has(_next_mark):   # (the oldest makes room)
		var old: Ride = _rides.get(_rider[_next_mark])
		if old != null:
			old.marks.erase(_next_mark)
		_rider.erase(_next_mark)
	if on is AnimatableBody3D:
		xf = _ride_on(on as AnimatableBody3D, _next_mark, xf)
	elif _moves(on):   # (as if it had landed before that floor went)
		xf.origin.y += _sinking_from.y - _solid_at(_sinking).origin.y
	if _next_mark >= _where.size():
		_where.resize(_next_mark + 1)
	_where[_next_mark] = xf
	mm.set_instance_transform(_next_mark, xf)
	mm.set_instance_custom_data(_next_mark, how)
	mm.set_instance_color(_next_mark, color.srgb_to_linear())
	mm.visible_instance_count = maxi(mm.visible_instance_count, _next_mark + 1)
	_next_mark = (_next_mark + 1) % most
	_last_until = maxf(_last_until, _now + stays() + FADE)
	_whole_try = _whole_try or Bleeding.stays()
	landed += 1


# The mark goes along with it from now on. Back: where the mark is put, as that thing is drawn now.
func _ride_on(what: AnimatableBody3D, which: int, xf: Transform3D) -> Transform3D:
	var id := what.get_instance_id()
	if not _rides.has(id):
		var r := Ride.new()
		r.on = what
		r.was = what.global_transform
		_rides[id] = r
	var ride: Ride = _rides[id]
	ride.marks.append(which)
	_rider[which] = id
	return _moved(xf, ride.was * _solid_at(what).affine_inverse())


# Where its solid is, as rays find it: a step ahead of the node, that hears of it at the next one.
static func _solid_at(what: PhysicsBody3D) -> Transform3D:
	return PhysicsServer3D.body_get_state(what.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)


# The marks on something that moved go where it is now; it's gone, or hidden (a block away in the floor): so are they.
func _go_along(id: int) -> void:
	var ride: Ride = _rides[id]
	var there := is_instance_valid(ride.on) and ride.on.is_inside_tree() and ride.on.is_visible_in_tree()
	if there and not ride.marks.is_empty():
		var now_at := ride.on.get_global_transform_interpolated()
		if now_at == ride.was:
			return
		var by := now_at * ride.was.affine_inverse()
		ride.was = now_at
		for i in ride.marks:
			_where[i] = _moved(_where[i], by)
			_marks.multimesh.set_instance_transform(i, _where[i])
		return
	for i in ride.marks:
		_marks.multimesh.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))
		_rider.erase(i)
	_rides.erase(id)


# (Its third side isn't one: the card reads its times there.)
static func _moved(xf: Transform3D, by: Transform3D) -> Transform3D:
	return Transform3D(by.basis * xf.basis.x, by.basis * xf.basis.y, xf.basis.z, by * xf.origin)


# ---------------------------------------------------------------- the big ones: laid on whatever is there, over edges and steps

## A pool under something that lies there: it spreads to `across` metres in `secs` seconds. `on`: what it's on.
func pool(at: Vector3, across: float, secs: float, color: Color, on: Object = null) -> Decal:
	return _lay(POOLS.pick_random(), at, Vector3.UP, across, secs, color, on)


## What a body leaves where it bursts, or on the wall it hit (`n`: the way out of it). `on`: what that is.
func splash(at: Vector3, n: Vector3, across: float, color: Color, on: Object = null) -> Decal:
	if absf(n.y) < 0.5 and across > 1.0 and Fx.blood_marks and Fx.max_blood_marks > 0:   # (on a wall: it runs down)
		var side := n.cross(Vector3.UP).normalized()
		for i in roundi(across * 2.0):
			_runs_down(at + side * randfn(0.0, 0.13) * across + Vector3.UP * randf_range(-0.12, 0.05) * across, n, randf_range(0.03, 0.06), randf_range(0.10, 0.40) * across, color, on)
	return _lay(SPLASHES.pick_random(), at, n, across, 0.12, color, on)


func _lay(picture: Texture2D, at: Vector3, n: Vector3, across: float, secs: float, color: Color, on: Object) -> Decal:
	if not Fx.blood_marks or Fx.max_blood_pools <= 0 or across <= 0.0:
		return null
	var d := Decal.new()
	d.texture_albedo = picture
	d.texture_orm = DULL
	d.normal_fade = 0.4
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = Layers.WORLD
	d.modulate = Color(color, Fx.effects_opacity)
	d.size = Vector3(0.05, DEEP, 0.05)
	d.process_mode = Node.PROCESS_MODE_PAUSABLE   # (it doesn't fade while the game is paused)
	(on as Node if on is AnimatableBody3D else Fx.world()).add_child(d)   # (one that moves takes it along)
	d.global_transform = Transform3D(EffectStage.lying_on(n).rotated(n, randf() * TAU), at)
	EffectStage.keep(pools, d, Fx.max_blood_pools)
	if Bleeding.stays():
		d.set_meta(&"whole_try", true)
	d.create_tween().tween_property(d, "size", Vector3(across, DEEP, across), maxf(secs, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var end := d.create_tween()
	end.tween_interval(secs + stays())
	end.tween_property(d, "modulate:a", 0.0, FADE)
	end.tween_callback(d.queue_free)
	return d


# ---------------------------------------------------------------- what they're drawn with

func _be_there() -> void:
	if _air != null:
		return
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 8
	drop.rings = 5
	var most := maxi(Fx.max_blood_drops, 1)
	_air = _drawn(drop, DROP, most, false)
	(_air.material_override as ShaderMaterial).set_shader_parameter(&"gravity", GRAVITY)
	_seen_through = Fx.effects_opacity
	_air.multimesh.visible_instance_count = most
	_free.assign(range(most))
	for i in most:
		_air.multimesh.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))
	_marks = _drawn(QuadMesh.new(), MARK, maxi(_most(), 1), true)
	(_marks.material_override as ShaderMaterial).set_shader_parameter(&"fade", FADE)
	_marks.multimesh.visible_instance_count = 0


func _drawn(mesh: Mesh, shader: Shader, most: int, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = most
	mm.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)   # (they're wherever the fight is)
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	var look := ShaderMaterial.new()
	look.shader = shader
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transparency = 1.0 - clampf(Fx.effects_opacity, 0.0, 1.0)
	add_child(m)
	return m
