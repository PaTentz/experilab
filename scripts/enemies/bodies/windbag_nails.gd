class_name WindbagNails
extends Node3D
## The nails Windbag shot off, once they've done their work: they stick where they hit, or fall and lie on the floor, and hurt nobody any more. When he breathes in,
## those near him fly back into his mouth; the others sink away after a while. (Not bodies the physics moves: a hundred of them cost next to nothing.) Each Windbag
## has one of these; it stays behind when he dies, until the last nail is gone.

const MESH := preload("res://assets/models/windbag/nail.res")
const NOWHERE := Transform3D(Basis(Vector3.RIGHT * 0.001, Vector3.UP * 0.001, Vector3.BACK * 0.001), Vector3.DOWN * 5000.0)
const FALLS := 24.0         ## how fast they fall, metres per second per second
const LIES_AT := 0.07       ## a nail's middle is this high over the floor it lies on (metres)
const IN_DEEP := 0.24       ## how far a nail's middle is from the wall it sticks in (metres)
const SINKS := 0.7          ## seconds it takes one to go
const POURS := 0.03         ## seconds between two nails that pour out of his skin
const LOOKS := 4            ## a flying shot's nail looks for what it hits every so many ticks
const AHEAD := 3            ## a loose one looks this many ticks ahead for what it falls on
const RESTS := 8            ## one that lies there looks whether it's time to go every so many ticks

enum { GONE, FLIES, STICKS, LIES, GOES, BACK, SHOT }

var lies_for := 9.0         ## seconds one lies there before it goes
var farthest := 40.0        ## metres a loose one flies at most: then it's gone
var longest := 3.0          ## seconds it flies at most
var alone := false          ## he's gone: with the last nail this goes too
var by: Node3D              ## whose they are (Volley.clear_all takes them away with his fight)

var _many: MultiMesh
var _is := PackedByteArray()
var _at := PackedVector3Array()
var _go := PackedVector3Array()
var _from := PackedVector3Array()
var _turn: Array[Basis] = []
var _spin := PackedVector3Array()
var _since := PackedFloat32Array()
var _falls := PackedFloat32Array()   # (a shot's) how fast it falls, and how long it lives
var _lives := PackedFloat32Array()
var _clear := PackedFloat32Array()   # (a loose one's) nothing is in its way until then
var _busy := PackedInt32Array()      # those that move, or go
var _next := 0
var _here := 0
var _t := 0.0
var _mouth := Vector3.INF     # (he breathes in) where to, from how far, and until when
var _reach := 0.0
var _breath_until := -1.0
var _tick := 0
var _pour := 0                 # (he's dead) nails still to come out of him, where, and how soon the next one
var _pour_at := Vector3.ZERO
var _pour_in := 0.0
var _you := Vector3.INF


## Room for `most` of them, in the level `beside` is in.
static func make(most: int, beside: Node) -> WindbagNails:
	var n := WindbagNails.new()
	n.name = "WindbagNails"
	n.top_level = true
	n.by = beside as Node3D
	n.set_meta(&"from", beside)   # (he's gone before them: a fight's end takes them all the same)
	n.add_to_group("projectiles_left")
	n._many = MultiMesh.new()
	n._many.transform_format = MultiMesh.TRANSFORM_3D
	n._many.mesh = MESH
	n._many.instance_count = most
	var m := MultiMeshInstance3D.new()
	m.multimesh = n._many
	m.material_override = MESH.surface_get_material(0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	n.add_child(m)
	n._is.resize(most)
	n._at.resize(most)
	n._go.resize(most)
	n._from.resize(most)
	n._spin.resize(most)
	n._since.resize(most)
	n._falls.resize(most)
	n._lives.resize(most)
	n._clear.resize(most)
	n._turn.resize(most)
	for i in most:
		n._many.set_instance_transform(i, NOWHERE)
	beside.get_parent().add_child(n)
	return n


## How many are there now.
func count() -> int:
	return _here


## The nails `f` shot off just now, the real ones (Shot): each one is followed from here, and sticks where it hits the level. (Not seen until then: the shot is.)
func follow(f: Fighter) -> void:
	for s: Shot in f.get_tree().get_nodes_in_group("shots"):
		if s.shooter == f and s.age <= 0.0 and not s.ended:
			_shot(s.global_position, s.velocity, s.def)
	for one: Dictionary in ShotField.list():
		if one["shooter"] == f and float(one["age"]) <= 0.0:
			_shot(one["at"], one["velocity"], one["def"])


func _shot(at: Vector3, speed: Vector3, d: ShotDef) -> void:
	var i := _take()
	_moves(i, SHOT)
	_at[i] = at
	_from[i] = at
	_go[i] = speed
	_falls[i] = d.gravity
	_lives[i] = d.life


## A loose one: it flies off, falls and lies there.
func throw(at: Vector3, speed: Vector3) -> void:
	var i := _take()
	_moves(i, FLIES)
	_at[i] = at
	_from[i] = at
	_go[i] = speed
	_turn[i] = _along(speed + Vector3.UP * 0.01)
	_spin[i] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(4.0, 16.0)
	_show(i, Transform3D(_turn[i], at), true)


## He died there: this many pour out of his skin, wherever it falls.
func pour(at: Vector3, many: int) -> void:
	_pour = many
	_pour_at = at
	_pour_in = 0.0


func _pours(delta: float) -> void:
	_pour_in -= delta
	if _pour_in > 0.0:
		return
	_pour_in = POURS
	_pour -= 1
	var goes := Vector3.ZERO
	for b in DeadBodies.all:
		if is_instance_valid(b) and is_instance_valid(b.first) and b.first.middle().distance_to(_pour_at) < 5.0:
			_pour_at = b.first.middle()
			goes = b.first.linear_velocity * 0.5
	var a := randf() * TAU
	throw(_pour_at + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.2, 1.1) + Vector3.UP * 0.25, goes + Vector3(cos(a) * randf_range(0.5, 4.0), randf_range(1.0, 4.5), sin(a) * randf_range(0.5, 4.0)))


## He breathes in: those on the floor and in the walls this near fly to his mouth.
func suck(mouth: Vector3, reach: float) -> void:
	_mouth = mouth
	_reach = reach
	_breath_until = _t + 0.1


func _take() -> int:
	var i := _next
	_next = (_next + 1) % _is.size()
	_here += int(_is[i] == GONE)
	_show(i, NOWHERE, true)
	_since[i] = _t
	_clear[i] = 0.0
	return i


func _moves(i: int, how: int) -> void:
	_is[i] = how
	if not _busy.has(i):
		_busy.append(i)


# (`jumps`: it wasn't there a tick ago: not drawn on its way to there)
func _show(i: int, at: Transform3D, jumps := false) -> void:
	_many.set_instance_transform(i, at)
	if jumps:
		_many.reset_instance_physics_interpolation(i)


static func _along(way: Vector3) -> Basis:
	var w := way.normalized()
	return Basis.looking_at(w, Vector3.UP if absf(w.y) < 0.95 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	_t += delta
	_tick += 1
	if _pour > 0:
		_pours(delta)
	if _here == 0:
		if alone and _pour <= 0:
			queue_free()
		return
	var breath := _t < _breath_until
	var you := Players.local()
	_you = you.global_position + Vector3.UP * 0.9 if you != null else Vector3.INF
	for i in range(_tick % RESTS, _is.size(), RESTS):
		if _is[i] != STICKS and _is[i] != LIES:
			continue
		if breath and _at[i].distance_squared_to(_mouth) < _reach * _reach:
			_moves(i, BACK)
			_since[i] = _t + randf() * 0.3
			_go[i] = Vector3.UP * randf_range(1.0, 4.0)
		elif _t - _since[i] > lies_for:
			_moves(i, GOES)
			_since[i] = _t
	var still := PackedInt32Array()
	for i in _busy:
		match _is[i]:
			SHOT:
				if (_tick + i) % LOOKS == 0:
					_fly(i)
			FLIES:
				_fall(i, delta)
			GOES:
				var left := 1.0 - (_t - _since[i]) / SINKS
				if left <= 0.0:
					_out(i)
				else:
					_show(i, Transform3D(_turn[i].scaled(Vector3.ONE * left), _at[i]))
			BACK:
				_home(i, delta, breath)
		if _is[i] != GONE and _is[i] != STICKS and _is[i] != LIES:
			still.append(i)
	_busy = still


# As the shot flies. It's gone if you were in its way: it hit you, or you sent it back.
func _fly(i: int) -> void:
	var t := _t - _since[i]
	var was := _at[i]
	_at[i] = _from[i] + _go[i] * t + Vector3.DOWN * _falls[i] * t * t * 0.5
	if t > _lives[i] or Geometry3D.get_closest_point_to_segment(_you, was, _at[i]).distance_squared_to(_you) < 1.2:
		_out(i)
		return
	var hit := Combat.level_hit(get_world_3d().direct_space_state, was, _at[i])
	if hit.is_empty():
		return
	var way := (_at[i] - was).normalized()
	_is[i] = STICKS
	_since[i] = _t
	_turn[i] = _along(way)
	_at[i] = (hit["position"] as Vector3) - way * IN_DEEP
	_show(i, Transform3D(_turn[i], _at[i]), true)


func _fall(i: int, delta: float) -> void:
	_go[i] += Vector3.DOWN * FALLS * delta
	var to := _at[i] + _go[i] * delta
	var hit := {}
	if _t >= _clear[i]:
		hit = Combat.level_hit(get_world_3d().direct_space_state, _at[i], _at[i] + _go[i] * delta * AHEAD + _go[i].normalized() * LIES_AT)
		if hit.is_empty():
			_clear[i] = _t + delta * (AHEAD - 1.5)
	if not hit.is_empty() and _at[i].distance_to(hit["position"]) <= _go[i].length() * delta + LIES_AT:
		var n: Vector3 = hit["normal"]
		to = (hit["position"] as Vector3) + n * LIES_AT
		if n.y > 0.6 and _go[i].y > -5.0:
			_is[i] = LIES
			_since[i] = _t
			var flat := _turn[i].z.slide(n)
			_turn[i] = Basis.looking_at(-flat if flat.length() > 0.05 else n.cross(Vector3.RIGHT), n) * Basis(Vector3.RIGHT, -0.10)   # (its head holds that end up)
			_at[i] = to
			_show(i, Transform3D(_turn[i], to))
			return
		_go[i] = _go[i].bounce(n) * 0.38
		_spin[i] *= 0.6
	_at[i] = to
	_turn[i] = (Basis(_spin[i].normalized(), _spin[i].length() * delta) * _turn[i]).orthonormalized()
	_show(i, Transform3D(_turn[i], to))
	if _t - _since[i] > longest or to.distance_to(_from[i]) > farthest:
		_out(i)


# Back into his mouth, faster and faster; he stops breathing in and it falls.
func _home(i: int, delta: float, breath: bool) -> void:
	if _t < _since[i]:   # (each lets go in its own time)
		return
	if not breath:
		_is[i] = FLIES
		_since[i] = _t
		_from[i] = _at[i]
		_clear[i] = 0.0
		_spin[i] = Vector3(randf_range(-6, 6), randf_range(-6, 6), 1.0)
		return
	var to := _mouth - _at[i]
	_go[i] = _go[i].lerp(to.normalized() * (10.0 + (_t - _since[i]) * 50.0), 1.0 - exp(-9.0 * delta))
	if to.length() < maxf(_go[i].length() * delta, 0.45):
		_out(i)
		return
	_at[i] += _go[i] * delta
	_turn[i] = _turn[i].slerp(_along(_go[i]), 1.0 - exp(-10.0 * delta)).orthonormalized()
	_show(i, Transform3D(_turn[i].scaled(Vector3.ONE * clampf(to.length() / 1.6, 0.35, 1.0)), _at[i]))


func _out(i: int) -> void:
	_is[i] = GONE
	_here -= 1
	_show(i, NOWHERE, true)
