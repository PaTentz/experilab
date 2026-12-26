class_name ParkFlowers
extends RefCounted
## The park's flowers, as meshes for ParkGrass (its shader draws them): COLOR.b says what's petal (0.7 to 1: from its middle to its edge), what's heart (0.5) and what's green (0).
## Each is a whole plant: a few stems, its leaves, its blooms. The colour comes with each plant (INSTANCE_CUSTOM.w: 2 and up).
var t: SurfaceTool
var r := RandomNumberGenerator.new()
var high := 1.0


## What grows in each of the five colours: pink, yellow, violet, white, orange.
func all() -> Array:
	return [[_cups(1, 0.034), _cups(2, 0.034)], [_daisies(3, 9, 0.034), _daisies(4, 9, 0.034)], [_spikes(5), _spikes(6)], [_daisies(7, 14, 0.036), _daisies(8, 14, 0.036)], [_cups(9, 0.038), _cups(10, 0.038)]]


func _begin(seed_: int, tall: float) -> void:
	t = SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	r.seed = seed_ * 311
	high = tall


func _v(p: Vector3, own: float, what: float, side := Vector3.ZERO, wide := 0.02) -> void:
	t.set_color(Color(own, 0.5, what))
	t.set_uv(Vector2(wide, clampf(p.y / high, 0.0, 1.0)))
	t.set_normal(side)
	t.add_vertex(p + side * wide)


# A stem or a long leaf, bent: from a, by way of m, to b.
func _strip(a: Vector3, m: Vector3, b: Vector3, side: Vector3, wide: float, own: float, pointed: bool, steps := 4) -> void:
	for i in steps:
		var q: Array = []
		for f: float in [float(i) / steps, float(i + 1) / steps]:
			var w := wide * ((sin(PI * clampf(f * 0.88 + 0.10, 0.0, 1.0)) if f < 1.0 else 0.0) if pointed else 1.0)
			q.append([a.lerp(m, f).lerp(m.lerp(b, f), f), w])
		for c: Array in [[q[0], -1.0], [q[0], 1.0], [q[1], -1.0], [q[0], 1.0], [q[1], 1.0], [q[1], -1.0]]:
			_v(c[0][0], own, 0.0, side * c[1], maxf(c[0][1], 0.0004))


func _green(leaves: int, long: float, wide: float) -> void:
	for i in leaves:
		var a := (i + r.randf() * 0.7) / leaves * TAU
		var out := Vector3(sin(a), 0, cos(a))
		var l := long * r.randf_range(0.7, 1.2)
		_strip(out * 0.012, out * l * 0.42 + Vector3.UP * l * 0.75, out * l * 0.95 + Vector3.UP * l * r.randf_range(0.35, 0.8), out.rotated(Vector3.UP, PI * 0.5), wide, r.randf(), true)


# Where each bloom sits, and which way it looks.
func _stems(many: int, spread: float) -> Array:
	var out: Array = []
	for i in many:
		var a := i * 2.39996 + r.randf() * 0.8
		var d := Vector3(sin(a), 0, cos(a))
		var top := d * spread * sqrt((i + 0.4) / many) + Vector3.UP * high * r.randf_range(0.62, 0.97)
		_strip(d * 0.015, Vector3(top.x * 0.35, top.y * 0.55, top.z * 0.35), top, d.rotated(Vector3.UP, r.randf() * TAU), 0.0026, r.randf(), false)
		out.append([top, (d * r.randf_range(0.15, 0.75) + Vector3.UP).normalized(), r.randf()])
	return out


# Poppies: four broad petals round a dark heart, some half closed.
func _cups(seed_: int, size: float) -> Mesh:
	_begin(seed_, 0.34)
	_green(9, 0.17, 0.011)
	for s: Array in _stems(6, 0.13):
		var up: Vector3 = s[1]
		var x := up.cross(Vector3.FORWARD).normalized()
		var z := x.cross(up)
		var open := r.randf_range(0.45, 1.15)
		var big := size * r.randf_range(0.85, 1.2)
		var turn := r.randf() * TAU
		for i in 4:
			var a := turn + i * TAU / 4.0
			var ring: Array = []
			for j in 5:   # (its rim, a little torn)
				var b := a + (j - 2) * 0.42
				var way := x * cos(b) + z * sin(b)
				ring.append([s[0] + (way * open + up * (1.25 - 0.75 * open)) * big * (1.0 if j % 4 != 0 else 0.86) * r.randf_range(0.93, 1.06), 1.0])
			var foot: Vector3 = s[0] + (x * cos(a) + z * sin(a)) * big * 0.10
			var mid: Vector3 = s[0] + ((x * cos(a) + z * sin(a)) * 0.62 * open + up * 0.32) * big
			for j in 4:
				_v(mid, s[2], 0.84)
				_v(ring[j][0], s[2], 1.0)
				_v(ring[j + 1][0], s[2], 1.0)
			for q: Array in [[ring[0][0], 0.95], [ring[4][0], 0.95]]:
				_v(foot, s[2], 0.70)
				_v(mid, s[2], 0.84)
				_v(q[0], s[2], q[1])
		_heart(s[0] + up * big * 0.12, up, x, z, big * 0.26, s[2])
	return ParkGrass.shared(t)


# Daisies: long petals round a high yellow heart.
func _daisies(seed_: int, petals: int, size: float) -> Mesh:
	_begin(seed_, 0.30)
	_green(10, 0.13, 0.012)
	for s: Array in _stems(8, 0.15):
		var up: Vector3 = s[1]
		var x := up.cross(Vector3.FORWARD).normalized()
		var z := x.cross(up)
		var big := size * r.randf_range(0.8, 1.2)
		var sinks := r.randf_range(-0.30, 0.28)
		for i in petals:
			var a := (i + r.randf_range(-0.2, 0.2)) * TAU / petals
			var way := x * cos(a) + z * sin(a)
			var side := (z * cos(a) - x * sin(a)) * PI / petals * 0.88
			var l := big * r.randf_range(0.9, 1.08)
			var at := [s[0] + way * l * 0.22, s[0] + (way * 0.68 + side * 0.68 + up * sinks * 0.5) * l, s[0] + (way * 0.68 - side * 0.68 + up * sinks * 0.5) * l, s[0] + (way + side * 0.30 + up * sinks) * l, s[0] + (way - side * 0.30 + up * sinks) * l]
			for q: Array in [[0, 0.72], [1, 0.92], [2, 0.92], [1, 0.92], [3, 1.0], [2, 0.92], [3, 1.0], [4, 1.0], [2, 0.92]]:
				_v(at[q[0]], s[2], q[1])
		_heart(s[0] + up * big * 0.03, up, x, z, big * 0.30, s[2])
	return ParkGrass.shared(t)


# Foxgloves: spikes of small bells, biggest at the bottom.
func _spikes(seed_: int) -> Mesh:
	_begin(seed_, 0.46)
	_green(9, 0.18, 0.019)
	for s: Array in _stems(3, 0.10):
		var top: Vector3 = s[0]
		for i in 15:
			var f := i / 15.0
			var at := top - Vector3.UP * high * 0.46 * (1.0 - f)
			at.x *= 0.82 + 0.18 * f
			at.z *= 0.82 + 0.18 * f
			var a := i * 2.39996
			var out := (Vector3(sin(a), 0, cos(a)) + Vector3.DOWN * 0.55).normalized()
			var x := out.cross(Vector3.UP).normalized()
			var z := x.cross(out)
			var l := 0.034 * (1.15 - 0.85 * f)
			var rim: Array[Vector3] = []
			for j in 5:
				rim.append(at + out * l + (x * cos(j * TAU / 5.0) + z * sin(j * TAU / 5.0)) * l * 0.48)
			for j in 5:
				_v(at, s[2], 0.72)
				_v(rim[j], s[2], 1.0)
				_v(rim[(j + 1) % 5], s[2], 0.90)
	return ParkGrass.shared(t)


func _heart(at: Vector3, up: Vector3, x: Vector3, z: Vector3, size: float, own: float) -> void:
	for i in 6:
		_v(at + up * size * 0.75, own, 0.5)
		for j: int in [i, i + 1]:
			_v(at + (x * cos(j * TAU / 6.0) + z * sin(j * TAU / 6.0)) * size, own, 0.5)
