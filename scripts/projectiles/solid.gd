class_name Solid
extends AnimatableBody3D
## Something solid an enemy's shot brings out of the floor or a wall (SolidDef; docs/projectiles.md, "What a shot leaves"): you stand on it, run along
## it, hide behind it. A mark shows where, it comes up with whoever stands there, stays, and sinks back. It's part of the level while it's there.

const FOOT := 0.3   ## it reaches this far into what it comes out of, metres
const ROOM := 2.0   ## it leaves this much free over it: you, standing on it (metres)...
const ROOM_SIDE := 1.1   ## ...and this much before it, out of a wall: you, going by
const BURIED := 1.2  ## (down a slope) something nearer than this over the slope is the flat floor it runs into, no roof
const LEAST := 0.5  ## with less room than for this much of it, it doesn't come

static var _mesh: BoxMesh

var def: SolidDef
var out := 0.0          ## how far it's out now, metres
var _t := 0.0
var _base := Transform3D()
var _tall := 0.0               # how far it comes out here: all of it, or as far as there's room
var _faces := Vector3.UP       # which way the floor there faces, in its own axes (a slope: it stands upright all the same)...
var _drop := 0.0               # ...so its lowest corner has to reach this far down, metres
var _on: Node3D                # what it came out of...
var _on_at := Transform3D()    # ...and where on it
var _held := false             # ...and it goes where that goes
var _box := BoxShape3D.new()
var _shape := CollisionShape3D.new()
var _shown := MeshInstance3D.new()
var _mark := MeshInstance3D.new()


## `shot` ended at `at`, on something that faces `normal` (zero: in the air, then it comes out of the floor under it). Null when there's none.
static func start(d: SolidDef, shot: Shot, at: Vector3, normal: Vector3) -> Solid:
	var space := shot.get_world_3d().direct_space_state
	var under := {}
	if normal != Vector3.ZERO:
		under = Shot.level_on(space, at + normal * 0.1, at - normal * (shot.radius + 0.3))
	if under.is_empty():
		under = Shot.level_on(space, at + Vector3.UP * 0.2, at + Vector3.DOWN * 6.0)
	if under.is_empty():
		return null
	at = under["position"]
	normal = under["normal"]
	var on := under["collider"] as Node3D
	if on is Solid:   # (one on top of another would hang there when that one sinks)
		return null
	var s := Solid.new()
	s.def = d
	s._base = Transform3D(lies(normal, shot.way()), at)
	s._faces = s._base.basis.inverse() * normal
	s._drop = (absf(s._faces.x) * d.wide + absf(s._faces.z) * d.long) * 0.5 / maxf(s._faces.y, 0.1)
	s.set_meta(&"from", &"gone" if shot.shooter_lost else shot.shooter)   # (whose: a fight's end clears only its own fighters')
	if on != null:
		s._held = true
		s._on = on
		s._on_at = on.global_transform.affine_inverse() * s._base
	shot.place().add_child(s)
	return s


## How it stands on something that faces `normal`, from a shot that flew `way`: its y is out. Out of a floor it stands upright, whatever the slope.
static func lies(normal: Vector3, way: Vector3) -> Basis:
	var up := normal
	var along := Vector3.UP.cross(normal)   # (a wall: level along it)
	if absf(normal.y) >= 0.5:
		up = Vector3.UP * signf(normal.y)
		along = Vector3(way.x, 0.0, way.z)
		if along.length() < 0.05:
			along = Vector3.FORWARD
	along = along.normalized()
	return Basis(up.cross(along), up, along)


func _ready() -> void:
	add_to_group(EnemyThing.GROUP)
	top_level = true
	sync_to_physics = true   # (moved in physics: whoever stands on it goes with it)
	collision_layer = Layers.SOLID
	collision_mask = 0
	global_transform = _base
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3.ONE
	_shape.shape = _box
	_shape.disabled = true
	add_child(_shape)
	_shown.mesh = _mesh
	_shown.visible = false
	var m := StandardMaterial3D.new()
	m.albedo_color = def.color
	m.roughness = 0.9
	_shown.material_override = m
	add_child(_shown)
	_mark.mesh = _mesh
	_mark.top_level = true
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(def.color.lightened(0.5), 0.6)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark.material_override = mm
	add_child(_mark)
	_show_mark()


func _show_mark() -> void:
	_mark.global_transform = Transform3D(_base.basis * Basis.from_scale(Vector3(def.wide, 0.03, def.long)), _base.origin + _base.basis.y * 0.03)


# How far there's room for it to come out, before a roof or the wall across (with room left for you).
func _room() -> float:
	var up := _base.basis.y
	var room := ROOM if absf(up.y) > 0.5 else ROOM_SIDE
	var free := def.high
	var space := get_world_3d().direct_space_state
	for spot: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var x := spot.x * (def.wide * 0.5 - 0.05)
		var z := spot.y * (def.long * 0.5 - 0.05)
		var from := 0.05 - (_faces.x * x + _faces.z * z) / maxf(_faces.y, 0.1)   # (just over the floor there)
		var foot := _base * Vector3(x, from, z)
		var hit := Shot.level_on(space, foot, foot + up * maxf(def.high + room - from, 0.1))
		if from < 0.0 and not hit.is_empty() and foot.distance_to(hit["position"]) < BURIED:
			from = 0.05
			foot = _base * Vector3(x, from, z)
			hit = Shot.level_on(space, foot, foot + up * (def.high + room))
		if not hit.is_empty():
			free = minf(free, from + foot.distance_to(hit["position"]) - room)
	return free


# It goes where what it came out of goes; when that's gone it sinks from where it is. False: it wasn't out yet, and it won't come.
func _holds_on() -> bool:
	if not _held:
		return true
	if not ShotStay.holds(_on):
		_held = false
		_t = maxf(_t, def.warn_time + def.rises_in + def.stays + def.sinks_in * (1.0 - (out + _drop) / (_tall + _drop)))
		return not _shape.disabled
	var now := _on.global_transform * _on_at
	if not now.is_equal_approx(_base):
		_base = now
		_show_mark()
		if not _shape.disabled:
			_put(out)
	return true


func _physics_process(delta: float) -> void:
	_t += delta
	if not _holds_on():
		queue_free()
		return
	var t := _t - def.warn_time
	if t < 0.0:
		return
	if _shape.disabled:
		_tall = _room()
		if _tall < minf(LEAST, def.high):
			queue_free()
			return
		_shape.disabled = false
		_shown.visible = true
		_mark.visible = false
	var left := def.rises_in + def.stays + def.sinks_in - t
	if left <= 0.0:
		queue_free()
		return
	var far := lerpf(-_drop, _tall, minf(minf(t / def.rises_in, left / def.sinks_in), 1.0))
	if far != out or _box.size.x != def.wide:   # (standing still it isn't touched)
		_put(far)


# Its top is `far` out: its top face is where it is, the rest hangs under that, no deeper than it has to.
func _put(far: float) -> void:
	out = far
	global_transform = Transform3D(_base.basis, _base.origin + _base.basis.y * far)
	_box.size = Vector3(def.wide, far + _drop + FOOT, def.long)
	_shape.position = Vector3.DOWN * _box.size.y * 0.5
	_shown.position = _shape.position
	_shown.scale = _box.size
