@tool
class_name FleshRig
extends Node3D
## Moves a sculpted body (tools/bodies/) with no bones and no walking animation: legs that reach for the
## floor, a gait that goes with its real speed (its feet don't slide), breathing, a head that watches you.
## A kind of body extends it: what hangs where (_build), its poses (_poses: the numbers its moves'
## animations turn up and down, 0 = not at all, 1 = fully).

## One leg or arm: two long pieces and a foot, hanging from a joint on a piece of the trunk.
class Limb:
	var upper: Node3D
	var lower: Node3D
	var foot: Node3D
	var root: Node3D          ## the piece of the trunk it hangs on
	var joint := Vector3.ZERO ## where on it
	var upper_length := 0.6
	var lower_length := 0.6
	var rest := Vector3.ZERO  ## where its ankle is, standing
	var pole := Vector3.FORWARD   ## which way its knee points (in the trunk piece's space)
	var pose := &"front":     ## which place in a pose is its foot's: pose[&"front"] (for the right side, mirrored for the left)
		set(v):
			pose = v
			tip_key = StringName(String(v) + "_tip")
	var tip_key := &"front_tip"   ## ...and how far that foot tips
	var side := 1.0           ## 1 right, -1 left
	var run := 0.0            ## when in the gait it steps, running (0..1)
	var walk := 0.0           ## ...and walking
	var down := true          ## its foot is on the floor now
	var at := Vector3.ZERO    ## where its ankle is now (this rig's space)

@export_group("Walking")
## Metres one whole gait covers standing nearly still; it grows with its speed (stride_per_speed).
@export var stride := 1.5
## How much longer its strides get with speed (metres for each metre a second). More = fewer, longer leaps.
@export var stride_per_speed := 0.26
## How high its feet come up when it runs, metres.
@export var step_height := 0.32
## How fast it has to go to run flat out (its feet pair up, its back bends), metres per second.
@export var run_at := 9.0
## The sound of a foot coming down (empty = none).
@export var step_sound: SoundDef
@export_group("Looking")
## How far its head turns to keep an eye on you, degrees. 0 = it looks straight ahead.
@export_range(0.0, 120.0, 1.0) var look_turn := 75.0
## Running somewhere else than at you, its body turns the way it runs (its head stays on you). Off = it
## runs sideways.
@export var turns_to_run := true

var limbs: Array[Limb] = []
var phase := 0.0             ## where in its gait it is, 0..1
var speed := 0.0             ## how fast it goes over the floor (evened out)
var now := {}                ## the pose it's in this tick (trunk numbers and feet)
var look := Vector2.ZERO     ## where its head is turned (yaw, pitch; radians)
var _f: Fighter
var _was := Vector3.INF
var _t := 0.0
var _vel := Vector3.ZERO     ## (this rig's parent space, evened out)
var _heading := 0.0


func _ready() -> void:
	_t = randf() * 10.0
	_build()
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)


func _process(delta: float) -> void:
	_pose_body(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	_pose_body(delta)


## Its limbs: filled in by the kind of body.
func _build() -> void:
	pass


## Its standing pose: {"y": hips up/down, "pitch": ..., "front": Vector3 ankle...}; every pose changes some of these.
func _stand() -> Dictionary:
	return {}


## The poses it's in now: [[0..1, {numbers}], ...], later ones over earlier ones.
func _poses() -> Array:
	return []


## Puts its trunk where `now` says, plus `gait` (0..1: how much it runs) and breathing.
func _place_trunk(_gait: float, _delta: float) -> void:
	pass


func _pose_body(delta: float) -> void:
	_t += delta
	_measure(delta)
	now = _stand()
	var posed := 0.0
	for p: Array in _poses():
		var w := clampf(p[0], 0.0, 1.0)
		if w <= 0.0:
			continue
		if not (p[1] as Dictionary).has("over"):   # (one that goes on top of running: a lean, an open mouth)
			posed = maxf(posed, w)
		for k: Variant in p[1]:
			if now.has(k):
				now[k] = lerp(now[k], p[1][k], w)
	var gait := clampf(speed / maxf(run_at, 0.1), 0.0, 1.0) * (1.0 - posed)
	_turn(posed, delta)
	_look(posed, delta)
	_place_trunk(gait, delta)
	for l in limbs:
		_move_limb(l, posed, delta)


# How fast it goes, from where it was (whatever moved it).
func _measure(delta: float) -> void:
	var p := get_parent() as Node3D
	if delta <= 0.0 or p == null or Engine.is_editor_hint():
		return
	var at := global_position
	if _was == Vector3.INF or at.distance_to(_was) > 4.0:   # (put somewhere else)
		_was = at
	var v := (at - _was) / delta
	_was = at
	v = (get_parent() as Node3D).global_basis.inverse() * v   # (in its own metres: a bigger one takes bigger steps)
	v.y = 0.0
	_vel = _vel.lerp(v, 1.0 - exp(-14.0 * delta))
	speed = _vel.length()
	var before := phase
	phase = fposmod(phase + speed * delta / (stride + stride_per_speed * speed), 1.0)
	if step_sound != null and speed > 1.5 and _walks() and (_f == null or not _f.in_air()):
		for l in limbs:
			var lands := _lands_at(l)
			if fposmod(lands - before, 1.0) < fposmod(phase - before, 1.0) and fposmod(phase - before, 1.0) < 0.5:
				Sfx.play_def(step_sound, to_global(Vector3(l.at.x, 0.0, l.at.z)))


# The whole body turns the way it runs.
func _turn(posed: float, delta: float) -> void:
	var want := 0.0
	if turns_to_run and speed > 2.5 and _vel.z < speed * 0.75 and posed < 0.3:   # (not when it backs off)
		want = atan2(-_vel.x, -_vel.z)
	_heading = lerp_angle(_heading, want, 1.0 - exp(-(9.0 if posed < 0.3 else 22.0) * delta))
	rotation.y = _heading


func _look(posed: float, delta: float) -> void:
	var to := Vector2.ZERO
	if _f != null and _f.target != null and is_instance_valid(_f.target) and look_turn > 0.0 and _f.situation != &"idle":
		var d := global_basis.orthonormalized().inverse() * (_f.target.global_position + Vector3.UP * 1.2 - to_global(_eyes()))
		var far := deg_to_rad(look_turn)
		to = Vector2(clampf(atan2(-d.x, -d.z), -far, far), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.7, 0.9))
	look = look.lerp(to * (1.0 - posed * 0.6), 1.0 - exp(-10.0 * delta))


## About where its eyes are (this rig's space).
func _eyes() -> Vector3:
	return Vector3(0.0, 1.6, -1.0)


func _run_share() -> float:
	return smoothstep(0.25, 0.8, speed / maxf(run_at, 0.1))


func _on_floor() -> float:
	return lerpf(0.62, 0.34, _run_share())   # (how much of a gait a foot is down)


func _offset(l: Limb) -> float:
	return lerpf(l.walk, l.run, _run_share())


func _lands_at(l: Limb) -> float:
	return fposmod(-_offset(l), 1.0)


## Does it walk on its feet now (its steps are heard)? A kind of body that's dragged along says no.
func _walks() -> bool:
	return true


## A kind of body can soften where a foot goes (the first boss: no twitching between running and a pose).
func _ease_foot(_l: Limb, foot: Vector3, _posed: float, _delta: float) -> Vector3:
	return foot


## Its foot: on the floor it goes back under the body exactly as fast as the body goes on; then it swings
## to the front. Standing still it just stands. A pose takes it wherever the pose says.
func _move_limb(l: Limb, posed: float, delta: float) -> void:
	var rest := Vector3(l.rest.x * l.side, l.rest.y, l.rest.z)
	var foot := rest
	var k := fposmod(phase + _offset(l), 1.0)
	var down := _on_floor()
	var moving := smoothstep(0.2, 1.4, speed)
	var way := (Basis(Vector3.UP, -rotation.y) * _vel).normalized() if speed > 0.05 else Vector3.ZERO
	var reach := down * (stride + stride_per_speed * speed)
	var tip := 0.0
	if k < down:
		foot += way * reach * (0.5 - k / down) * moving
	else:
		var s := (k - down) / (1.0 - down)
		foot += way * reach * (smoothstep(0.0, 1.0, s) - 0.5) * moving
		foot.y += step_height * lerpf(0.5, 1.0, _run_share()) * sin(s * PI) * moving
		tip = -sin(s * PI) * 0.9 * moving
	l.down = k < down or moving < 0.1
	var p: Vector3 = now.get(l.pose, l.rest)
	var want := Vector3(p.x * l.side, p.y, p.z)
	if posed > 0.0:
		foot = foot.lerp(want, posed)
	if now.has("feet_in_trunk") and float(now["feet_in_trunk"]) > 0.0:   # (on its back: its legs go with the body)
		var t := _in_rig(_hips()) * (want - _hips_rest())
		foot = foot.lerp(t, float(now["feet_in_trunk"]))
	foot = _ease_foot(l, foot, posed, delta)
	tip = lerpf(tip, now.get(l.tip_key, 0.0), posed)
	l.at = foot
	_reach(l, foot, tip, float(now.get("feet_in_trunk", 0.0)))


func _hips() -> Node3D:
	return limbs[0].root


func _hips_rest() -> Vector3:
	return Vector3.ZERO


## A node's place in this rig's space.
func _in_rig(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != self:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


# Two long pieces from the joint to the ankle, the knee out along the pole.
func _reach(l: Limb, foot: Vector3, tip: float, with_trunk := 0.0) -> void:
	var r := _in_rig(l.root)
	var hip := r * l.joint
	var d := foot - hip
	var a := l.upper_length
	var b := l.lower_length
	var far := clampf(d.length(), absf(a - b) + 0.03, (a + b) * 0.995)
	var way := d.normalized() if d.length() > 0.01 else Vector3.DOWN
	foot = hip + way * far
	var x := (a * a + far * far - b * b) / (2.0 * far)
	var y := sqrt(maxf(a * a - x * x, 0.0))
	var pole := r.basis * Vector3(l.pole.x * l.side, l.pole.y, l.pole.z)
	pole -= way * pole.dot(way)
	pole = pole.normalized() if pole.length() > 0.01 else Vector3.FORWARD
	var knee := hip + way * x + pole * y
	var front := r.basis * Vector3.FORWARD
	_hang(l.upper, hip, knee, front)
	_hang(l.lower, knee, foot, front)
	if l.foot != null:
		var flat := Basis(Vector3.UP, -l.side * float(now.get("toes_out", 0.12))) * Basis(Vector3.RIGHT, tip)
		if with_trunk > 0.0:
			flat = flat.slerp(r.basis.orthonormalized() * Basis(Vector3.RIGHT, -0.9), with_trunk)
		l.foot.transform = Transform3D(flat, foot)


# A piece modelled hanging down from its joint, from `a` to `b`, its front toward `front`.
func _hang(n: Node3D, a: Vector3, b: Vector3, front: Vector3) -> void:
	if n != null:
		n.transform = Transform3D(_hanging(a, b, front), a)


static func _hanging(a: Vector3, b: Vector3, front: Vector3) -> Basis:
	var y := (a - b).normalized()
	var z := -front + y * front.dot(y)
	z = z.normalized() if z.length() > 0.05 else (Vector3.BACK - y * y.z).normalized()
	return Basis(y.cross(z), y, z)


## A thin strand of flesh stretched from `a` to `b` (this rig's space): thinner the longer it's pulled.
func stretch(n: Node3D, a: Vector3, b: Vector3, length: float) -> void:
	var d := b - a
	var l := maxf(d.length(), 0.001)
	var y := d / l
	var x := y.cross(Vector3.FORWARD)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var thin := clampf(sqrt(length / l), 0.25, 1.0)
	n.transform = Transform3D(Basis(x * thin, y * l, x.cross(y) * thin), (a + b) * 0.5)


## Pieces one after the other along a line of points (this rig's space, first to last): each is modelled hanging down from its top, `long` metres of
## it, and is made as long as the bit it covers. `front`: where their front faces.
func string_along(pieces: Array[Node3D], along: PackedVector3Array, long: float, front := Vector3.FORWARD) -> void:
	var last := along.size() - 1
	var many := pieces.size()
	if many == 0:
		return
	var a := _on_line(along, 0.0)
	for i in many:
		var b := _on_line(along, float(i + 1) / many * last)
		pieces[i].transform = Transform3D(_hanging(a, b, front) * Basis.from_scale(Vector3(1.0, maxf(a.distance_to(b), 0.01) / long, 1.0)), a)
		a = b


static func _on_line(along: PackedVector3Array, at: float) -> Vector3:
	var i := clampi(int(at), 0, along.size() - 2)
	return along[i].lerp(along[i + 1], at - i)


## A curve from a to b that leaves a toward `from` and comes into b out of `into` (both as steps away from it), as points.
static func curve(a: Vector3, from: Vector3, into: Vector3, b: Vector3, count := 9) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		out.append(a.bezier_interpolate(a + from, b + into, b, float(i) / (count - 1)))
	return out
