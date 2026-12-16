class_name KnotRig
extends Node3D
## The Knot's body: twelve legs far too long, each of five lengths with a joint between, all coming out of four loops
## tied round a ball of thread. Its feet stand on whatever wall it's on and stay there until it has moved on; the legs
## find their own way in between. Its thread cut, the loops spring apart and the ball lies open. Dead, the legs come
## out of the knot one by one, fall, and melt.

@export_group("Its legs")
## How far from its middle the nearest feet stand, metres...
@export_range(0.5, 8.0, 0.1) var feet_near := 2.1
## ...and the furthest.
@export_range(0.5, 8.0, 0.1) var feet_far := 3.7
## A foot moves on once it's this far from where it should stand, metres. More = long slow strides.
@export_range(0.1, 4.0, 0.05) var stride := 1.2
## Seconds one step takes (quicker when it hurries).
@export_range(0.02, 1.0, 0.01) var step_time := 0.13
## How high a foot is lifted, metres.
@export_range(0.0, 3.0, 0.05) var step_lift := 0.8
@export_group("Its knot")
## How far the loops spring apart when it falls, metres.
@export_range(0.0, 2.0, 0.05) var opens := 0.75
@export_group("Its death")
## Its legs fall out of the knot and melt. Off = it's just gone.
@export var falls := true
## Seconds they lie there before they melt.
@export_range(0.2, 30.0, 0.1) var lies_for := 3.0

const MESHES: Array[Mesh] = [preload("res://assets/models/knot/leg1.res"), preload("res://assets/models/knot/leg2.res"), preload("res://assets/models/knot/leg3.res"), preload("res://assets/models/knot/leg3.res"), preload("res://assets/models/knot/leg4.res")]
const KNEES: Array[float] = [0.0, 1.25, 0.55, 1.55, 0.75, 0.0]   ## how far out of the wall each joint wants to be
const LEGS := 12
const LENGTHS: Array[float] = [0.95, 1.0, 1.15, 1.2, 1.05]   ## how long each length of a leg is, metres, from the knot out
const HIP := 0.42          ## the legs come out of the knot this far from its middle

var open := 0.0            ## 0 = tied, 1 = sprung apart
var pull := 0.0            ## 0..1: its front legs draw its thread tight (Spinner)
var pull_to := Vector3.ZERO   ## ...this way (a place in the world)
var lit := 0.3             ## how bright its ball of thread is
var up := Vector3.UP       ## out of the wall it stands on, evened out

var _f: Fighter
var _mover: ClimbMover
var _pts: Array[PackedVector3Array] = []   # (a leg: its joints, in the world)
var _foot := PackedVector3Array()
var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _t := PackedFloat32Array()             # (how far through its step: 1 = it stands)
var _ways := PackedVector3Array()          # (which way each leg goes, in its own space: y = how far out, 0..1)
var _bones: Array[Node3D] = []
var _loops: Array[Node3D] = []
var _loop_at: Array[Transform3D] = []
var _ball: MeshInstance3D
var _set := false
var _homes: Array[Vector3] = []  # (where each foot would stand now)
var _hip: Array[Vector3] = []
var _calm: Array[int] = []       # (so long nothing about this leg has moved)
var _turn_of := 0
var _was := Vector3.INF
var _clock := randf() * 20.0


func _ready() -> void:
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	if _f != null:
		_mover = _f.get_node_or_null("Mover") as ClimbMover
		_f.died.connect(come_apart)
	process_physics_priority = 1   # (after its fighter moved)
	for i in 4:
		var l := get_node("Loop%d" % (i + 1)) as Node3D
		_loops.append(l)
		_loop_at.append(l.transform)
	_ball = get_node("Ball")
	for i in LEGS:
		_ways.append(Vector3(cos(TAU * i / LEGS + 0.13 * sin(i * 5.1)), fposmod(i * 0.37 + 0.2, 1.0), sin(TAU * i / LEGS + 0.13 * sin(i * 5.1))))
		_pts.append(PackedVector3Array())
		_foot.append(Vector3.ZERO)
		_from.append(Vector3.ZERO)
		_to.append(Vector3.ZERO)
		_t.append(1.0)
		_homes.append(Vector3.INF)
		_hip.append(Vector3.INF)
		_calm.append(0)
		for k in LENGTHS.size():
			var m := MeshInstance3D.new()
			m.mesh = MESHES[mini(k, MESHES.size() - 1)]
			m.name = "Leg%dLength%d" % [i + 1, k + 1]
			add_child(m)
			m.set_instance_shader_parameter(&"shift", float(i) + k * 0.31)
			_bones.append(m)
			if k == 1:   # (what your shots find of it)
				m.add_child(_part(LENGTHS[1]))
	_place(0.0)


func _physics_process(delta: float) -> void:
	if _f != null:
		if _f.situation == &"dead":
			return
		delta = _f.body_step(delta)
		if delta <= 0.0:
			return
	_place(delta)


func _process(_delta: float) -> void:
	_ball.set_instance_shader_parameter(&"lit", lit)


static func _part(long: float) -> BodyPart:
	var p := BodyPart.new()
	p.name = "Leg"
	p.damage_mult = 0.5
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	(c.shape as CapsuleShape3D).radius = 0.17
	(c.shape as CapsuleShape3D).height = long + 0.2
	c.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -long * 0.5))
	p.add_child(c)
	return p


## Where its thread leaves it.
func mouth() -> Vector3:
	return _ball.global_position


## Where its feet are (tests).
func feet() -> PackedVector3Array:
	return _foot


func _place(delta: float) -> void:
	_clock += delta
	if _mover != null and not _mover.on and _f.situation == &"idle":
		_mover.grab(_f)
	var loose := _mover != null and _f.is_down()
	var flies := _mover != null and (_mover.flying or (not _mover.on and not loose))
	open = move_toward(open, 1.0 if loose else 0.0, delta * (6.0 if loose else 1.6))
	var out := _mover.normal if _mover != null and not loose and not flies else (Vector3.UP if _mover == null or _f.is_on_floor() else up)
	up = ClimbMover.toward(up, out, 1.0 - exp(-9.0 * delta)) if delta > 0.0 else out
	var k := global_basis.get_scale().x
	var fwd := -(_f.global_basis.z if _f != null else get_parent_node_3d().global_basis.z)
	fwd = fwd.slide(up)
	fwd = fwd.normalized() if fwd.length() > 0.1 else up.cross(Vector3.RIGHT).normalized()
	var b := Basis(fwd.cross(up), up, -fwd)
	var breathe := 1.0 + 0.02 * sin(_clock * 2.1)
	global_basis = b.scaled_local(Vector3.ONE * k)
	var at := global_position
	if _was != Vector3.INF and at.distance_to(_was) > 5.0:
		_set = false
	var v := (at - _was) / delta if _was != Vector3.INF and delta > 0.0 and _set else Vector3.ZERO
	_was = at
	for i in 4:   # (the knot: it works as it walks, and springs apart)
		var o := _loop_at[i]
		var turn := Vector3(sin(i * 2.1 + 0.4), cos(i * 1.3), cos(i * 2.1)).normalized()
		var work := 0.10 * sin(_clock * (1.3 + i * 0.4) + i * 2.0)
		_loops[i].transform = Transform3D(o.basis.rotated(turn, work + open * (0.9 - 0.3 * i)).scaled_local(Vector3.ONE * breathe * (1.0 + 0.22 * open)), o.origin + Vector3(cos(i * PI * 0.5 + 0.5), -0.25, sin(i * PI * 0.5 + 0.5)) * opens * open)
	_ball.position = Vector3.UP * 0.25 * open
	var space := get_world_3d().direct_space_state
	_turn_of += 1
	var busy := 0
	for i in LEGS:
		if _t[i] < 1.0:
			busy += 1
	var pace := step_time / maxf(1.0, v.length() / 7.0)
	for i in LEGS:
		var w := _ways[i]
		var dir := (b.x * w.x + b.z * w.z).normalized()
		var reach := lerpf(feet_near, feet_far, w.y) * k
		var stands := true
		var home: Vector3
		if loose and not _f.is_on_floor():   # (falling: they fly up after it)
			stands = false
			home = at + dir * reach * 0.75 + Vector3.UP * (1.6 + w.y) * k + Vector3(sin(_clock * 11.0 + i * 2.0), 0.0, cos(_clock * 13.0 + i)) * 0.5 * k
		elif flies:   # (through the air: trailing behind it)
			stands = false
			var back := -v.normalized() if v.length() > 1.0 else up
			home = at + back * (2.8 + 1.6 * w.y) * k + dir * 0.7 * k * (1.0 + 0.4 * sin(_clock * 6.0 + i * 1.7))
		elif pull > 0.0 and i == _nearest_leg(b, pull_to - at):
			stands = false
			home = at + (pull_to - at).normalized() * lerpf(0.8, 2.4, pull) * k
		else:
			if not _set or _homes[i] == Vector3.INF or (_turn_of + i) % 3 == 0:   # (a third of them feel for the wall at a time)
				_homes[i] = _ground(space, at, dir, reach, k)
			home = _homes[i]
			if home == Vector3.INF:   # (nothing there to stand on: it feels about)
				stands = false
				home = at + dir * reach * 0.8 - up * (0.8 + 0.5 * sin(_clock * 2.3 + i * 1.9)) * k + up.cross(dir) * 0.6 * sin(_clock * 1.7 + i) * k
		if not _set:
			_foot[i] = home
			_t[i] = 1.0
		elif not stands:
			_foot[i] = _foot[i].lerp(home, 1.0 - exp(-12.0 * delta))
			_t[i] = 1.0
			_to[i] = Vector3.INF
		elif _t[i] < 1.0:
			_t[i] = minf(_t[i] + delta / pace, 1.0)
			var s := _t[i]
			_to[i] = home + (v * pace * 0.8).limit_length(stride)
			_foot[i] = _from[i].lerp(_to[i], smoothstep(0.0, 1.0, s)) + up * step_lift * k * sin(s * PI)
			if s >= 1.0:
				_foot[i] = home
		elif _to[i] == Vector3.INF or (_foot[i].distance_to(home) > stride * k and busy < LEGS / 2):
			_from[i] = _foot[i]
			_to[i] = home
			_t[i] = 0.0
			busy += 1
		var hip := at + dir * (HIP + opens * 0.8 * open) * k + up * 0.12 * k
		if _set and hip.distance_squared_to(_hip[i]) < 0.000001 and _foot[i].distance_squared_to(_pts[i][LENGTHS.size()]) < 0.000001:
			_calm[i] += 1
			if _calm[i] > 20:   # (nothing about it moves: it lies as it lay)
				continue
		else:
			_calm[i] = 0
		_hip[i] = hip
		_leg(i, hip, dir, k, 1.0 if not _set else 0.0)
	_set = true


# Where a foot going `dir` stands: on the wall under it, or round its edge. INF: nowhere.
func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, dir: Vector3, reach: float, k: float) -> Vector3:
	var mid := at + dir * reach * 0.55 + up * 0.5 * k
	var hit := _ray(space, at, mid)   # (a wall beside it)
	if hit.is_empty():
		hit = _ray(space, mid, at + dir * reach - up * 2.6 * k)
	if hit.is_empty():
		hit = _ray(space, at + dir * reach - up * 2.4 * k, at - up * 2.4 * k)
	return hit["position"] if not hit.is_empty() else Vector3.INF


var _q: PhysicsRayQueryParameters3D

func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	if _q == null:
		_q = PhysicsRayQueryParameters3D.new()
		_q.collision_mask = 1
		if _f != null:
			_q.exclude = [_f.get_rid()]
	_q.from = a
	_q.to = b
	var hit := space.intersect_ray(_q)
	return hit if hit.is_empty() or not hit["collider"] is CharacterBody3D else {}


func _nearest_leg(b: Basis, to: Vector3) -> int:
	var l := to.slide(up).normalized() * b
	var best := 0
	var most := -2.0
	for i in LEGS:
		var d := Vector3(_ways[i].x, 0.0, _ways[i].z).dot(l)
		if d > most:
			most = d
			best = i
	return best


# Hip to foot through its joints: each wants to be at its own height out of the wall, the lengths decide the rest.
func _leg(i: int, hip: Vector3, dir: Vector3, k: float, fresh: float) -> void:
	var n := LENGTHS.size()
	var foot := _foot[i]
	var p := _pts[i]
	if p.size() != n + 1:
		p.resize(n + 1)
		fresh = 1.0
	var side := up.cross(dir) * 0.35 * sin(i * 2.7)
	var limp := 1.0 - 0.75 * open
	for j in range(1, n):
		var u := float(j) / n
		var want := hip.lerp(foot, u) + (up * KNEES[mini(j, KNEES.size() - 1)] * (0.8 + 0.5 * _ways[i].y) * limp + side * sin(u * PI)) * k
		p[j] = p[j].lerp(want, maxf(fresh, 0.35))
	for _turn in 2:
		p[n] = foot
		for j in range(n - 1, 0, -1):
			p[j] = p[j + 1] + (p[j] - p[j + 1]).normalized() * LENGTHS[j] * k
		p[0] = hip
		for j in range(1, n + 1):
			p[j] = p[j - 1] + (p[j] - p[j - 1]).normalized() * LENGTHS[j - 1] * k
	_pts[i] = p
	for j in n:
		_bone(_bones[i * n + j], p[j], p[j + 1], up, k)


static func _bone(m: Node3D, a: Vector3, b: Vector3, over: Vector3, k: float, fat := 1.0) -> void:
	var z := a - b
	var l := z.length()
	if l < 0.01:
		return
	z /= l
	var x := over.cross(z)
	x = x.normalized() if x.length() > 0.05 else z.cross(Vector3.RIGHT if absf(z.x) < 0.9 else Vector3.BACK).normalized()
	m.global_transform = Transform3D(Basis(x * k * fat, z.cross(x) * k * fat, z * l), a)


## Dead: nothing ties it any more.
func come_apart() -> void:
	if not falls or not is_inside_tree():
		return
	var r := KnotRemains.new()
	Fx.world().add_child(r)
	r.take(self, _pts, LENGTHS, _bones, _loops, _ball, _f.velocity if _f != null else Vector3.ZERO, lies_for)
