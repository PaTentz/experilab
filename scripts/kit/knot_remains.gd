class_name KnotRemains
extends Node3D
## What's left of a Knot: its legs fall out of it one after another, lie down limp and melt; its ball of thread goes out.
## (KnotRig makes it as it dies; it's gone by itself.)

const GRAVITY := 26.0
const FLOOR_LOOK := 4      ## each joint looks for the floor under it once every this many ticks
const DEEPEST := 80.0      ## nothing under it for this far (metres): it falls on

var _legs: Array[PackedVector3Array] = []
var _old: Array[PackedVector3Array] = []
var _under: Array[PackedFloat32Array] = []
var _bones: Array[MeshInstance3D] = []
var _bits: Array[Dictionary] = []     # (the loops and the ball: node, v, spin, r, under)
var _lengths: Array[float] = []
var _k := 1.0
var _t := 0.0
var _stay := 3.0
var _tick := 0


func take(rig: Node3D, legs: Array[PackedVector3Array], lengths: Array[float], bones: Array[Node3D], loops: Array[Node3D], ball: MeshInstance3D, v: Vector3, stay: float) -> void:
	_lengths = lengths
	_k = rig.global_basis.get_scale().x
	_stay = stay
	for b in bones:
		_bones.append(_copy(b as MeshInstance3D))
	for l in legs:
		_legs.append(l.duplicate())
		var old := l.duplicate()
		var under := PackedFloat32Array()
		var kick := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)) * 2.5 + v * 0.4
		for j in old.size():
			old[j] -= kick * (1.0 - float(j) / old.size()) / Engine.physics_ticks_per_second
			under.append(-INF)
		_old.append(old)
		_under.append(under)
	for n: Node3D in loops + [ball]:
		var m := _copy(n as MeshInstance3D)
		var out := (m.global_position - rig.global_position) + Vector3(randf_range(-1.0, 1.0), 0.6, randf_range(-1.0, 1.0))
		_bits.append({"node": m, "v": v * 0.5 + out.normalized() * randf_range(1.5, 4.0), "spin": Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 5.0, "r": (0.34 if n == ball else 0.26) * _k, "under": -INF, "ball": n == ball})


func _copy(from: MeshInstance3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = from.mesh
	m.material_override = from.material_override
	add_child(m)
	m.global_transform = from.global_transform
	m.reset_physics_interpolation()
	return m


func _physics_process(delta: float) -> void:
	_t += delta
	_tick += 1
	var melt := clampf((_t - _stay) / 1.6, 0.0, 1.0)
	if melt >= 1.0:
		queue_free()
		return
	var space := get_world_3d().direct_space_state
	var n := _lengths.size()
	for i in _legs.size():
		var p := _legs[i]
		var o := _old[i]
		var u := _under[i]
		var holds := _t < 0.05 * (i % 12)   # (one after another)
		for j in p.size():
			if (j + _tick) % FLOOR_LOOK == 0 or u[j] == -INF:
				u[j] = _floor(space, p[j])
			if holds and j > 0:
				continue
			var was := p[j]
			var slow := 0.90 if p[j].y < u[j] + 0.14 else 0.995
			p[j] += (p[j] - o[j]) * slow + Vector3.DOWN * GRAVITY * delta * delta
			o[j] = was
		for _turn in 3:
			for j in n:
				var d := p[j + 1] - p[j]
				var l := d.length()
				if l > 0.001:
					d *= (l - _lengths[j] * _k) / l * 0.5
					p[j] += d
					p[j + 1] -= d
			for j in p.size():
				p[j].y = maxf(p[j].y, u[j] + 0.07 * _k)
		_legs[i] = p
		_old[i] = o
		for j in n:
			KnotRig._bone(_bones[i * n + j], p[j], p[j + 1] + Vector3.DOWN * 0.001, Vector3.UP, _k, 1.0 - 0.96 * melt)
	for b in _bits:
		var m: MeshInstance3D = b["node"]
		if _tick % FLOOR_LOOK == 0 or b["under"] == -INF:
			b["under"] = _floor(space, m.global_position)
		var v: Vector3 = b["v"]
		v.y -= GRAVITY * delta
		var at := m.global_position + v * delta
		if at.y < float(b["under"]) + float(b["r"]):
			at.y = float(b["under"]) + float(b["r"])
			v = Vector3(v.x, absf(v.y) * 0.25 if absf(v.y) > 2.0 else 0.0, v.z) * (1.0 - 1.8 * delta)
			b["spin"] = Vector3(v.z, 0.0, -v.x) / float(b["r"])   # (it rolls)
		b["v"] = v
		var spin: Vector3 = b["spin"]
		var basis_now := m.global_basis.orthonormalized()
		if spin.length() > 0.05:
			basis_now = basis_now.rotated(spin.normalized(), spin.length() * delta)
		m.global_transform = Transform3D(basis_now.scaled_local(Vector3.ONE * _k * (1.0 - 0.96 * melt)), at)
		if b["ball"]:
			m.set_instance_shader_parameter(&"lit", 1.4 * maxf(1.0 - _t / maxf(_stay * 0.7, 0.1), 0.0))


func _floor(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * DEEPEST, 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() and not hit["collider"] is CharacterBody3D else at.y - DEEPEST
