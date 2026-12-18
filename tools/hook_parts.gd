extends SceneTree
## Makes the parts of the chain hook (scenes/abilities/hook_launcher.tscn, scenes/fx/hook_claw.tscn) and saves them
## in assets/models/hook/. Only looks. Run it again after changing a number:
##   Godot --headless --path . -s tools/hook_parts.gd -- --lab-defaults
## Vertex colour as worn_metal.gdshader reads it: red = how worn (the cut-off edges), green = light that reaches it.

const OUT := "res://assets/models/hook/"

var _st: SurfaceTool


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_start()
	_link(Transform3D.IDENTITY, 12)
	_save("link")
	_start()
	_finger()
	_save("finger")
	_start()
	_hub()
	_save("hub")
	_start()
	_drum()
	_save("drum")
	_start()
	_barrel()
	_save("barrel")
	_start()
	_cog(0.052, 0.012, 9)
	_save("cog")
	quit()


func _start() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _save(called: String) -> void:
	_st.index()
	var m := _st.commit()
	ResourceSaver.save(m, OUT + called + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d corners, %s" % [called, m.surface_get_array_len(0), m.get_aabb().size])


func _tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, wear: float, light := 1.0) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(out) > 0.0:   # (Godot's front faces go clockwise)
		var t := b
		b = c
		c = t
	else:
		n = -n
	for p: Vector3 in [a, b, c]:
		_st.set_color(Color(wear, light, 0.0))
		_st.set_normal(n.normalized())
		_st.add_vertex(p)


## A bar's section: a box `w` by `h` with its edges cut off by `c`. Every other side is a cut edge (worn).
func _section(w: float, h: float, c: float) -> PackedVector2Array:
	var x := w * 0.5
	var y := h * 0.5
	return PackedVector2Array([Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y), Vector2(-x + c, y),
		Vector2(-x, y - c), Vector2(-x, -y + c), Vector2(-x + c, -y), Vector2(x - c, -y)])


func _round(r: float, sides: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.append(Vector2.from_angle((i + 0.5) * TAU / sides) * r)
	return out


## Skin over sections one after another. `rings`: the corners of each; `wears`: how worn each stretch is (below 0: only its cut edges).
func _skin(rings: Array, wears: Array, round_again := false, caps := true, light := 1.0) -> void:
	var n := rings.size()
	var mids := rings.map(func(r: PackedVector3Array) -> Vector3:
		var m := Vector3.ZERO
		for p in r:
			m += p / r.size()
		return m)
	for i in (n if round_again else n - 1):
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[(i + 1) % n]
		var mid: Vector3 = (mids[i] + mids[(i + 1) % n]) * 0.5
		var w: float = wears[i % wears.size()]
		for k in a.size():
			var l := (k + 1) % a.size()
			var out := (a[k] + a[l] + b[k] + b[l]) * 0.25 - mid
			var wear := w if w >= 0.0 else (1.0 if k % 2 == 1 else 0.12)
			_tri(a[k], a[l], b[l], out, wear, light)
			_tri(a[k], b[l], b[k], out, wear, light)
	if caps and not round_again:
		for e: Array in [[rings[0], mids[0], mids[0] - mids[1]], [rings[n - 1], mids[n - 1], mids[n - 1] - mids[n - 2]]]:
			var r: PackedVector3Array = e[0]
			for k in r.size():
				_tri(e[1], r[k], r[(k + 1) % r.size()], e[2], 0.5, light)


## One link along Z; the next one starts 1 m further on (the chain's shader sizes it). It reaches into its neighbours.
func _link(at: Transform3D, steps: int) -> void:
	var sect := _section(0.24, 0.24, 0.06)
	var rings := []
	for i in steps:
		var a := (i + 0.5) * TAU / steps
		var d := Vector3(sin(a), 0.0, cos(a))
		var mid := Vector3(d.x * 0.36, 0.0, d.z * 0.36 + signf(d.z) * 0.24)
		var ring := PackedVector3Array()
		for q in sect:
			ring.append(at * (mid + d * q.x + Vector3.UP * q.y))
		rings.append(ring)
	_skin(rings, [-1.0], true)


## A finger of the claw: from its hinge out, forward and back in to a point, with a spur on its knuckle. Z- is forward, Y+ is out.
func _finger() -> void:
	var way := [[0.0, 0.02, 0.085], [0.12, -0.06, 0.095], [0.235, -0.2, 0.09], [0.265, -0.36, 0.075], [0.205, -0.52, 0.055], [0.09, -0.64, 0.03], [-0.02, -0.7, 0.004]]
	var rings := []
	for i in way.size():
		var p := Vector3(0.0, way[i][0], way[i][1])
		var b: Array = way[maxi(i - 1, 0)]
		var f: Array = way[mini(i + 1, way.size() - 1)]
		var along := Vector3(0.0, f[0] - b[0], f[1] - b[1]).normalized()
		var out := along.cross(Vector3.LEFT).normalized()
		var s: float = way[i][2]
		var ring := PackedVector3Array()
		for q in _section(s * 0.8, s * 1.35, s * 0.24):
			ring.append(p + Vector3.RIGHT * q.x + out * q.y)
		rings.append(ring)
	_skin(rings, [-1.0, -1.0, -1.0, 0.75, 0.95, 1.0])
	var foot := Vector3(0.0, 0.235, -0.22)
	var spur := []
	for e: Array in [[0.0, 0.06], [0.06, 0.04], [0.15, 0.002]]:
		var ring := PackedVector3Array()
		for q in _section(e[1], e[1] * 1.4, e[1] * 0.2):
			ring.append(foot + Vector3(0.0, 0.7, 0.71) * e[0] + Vector3(q.x, q.y * -0.71, q.y * 0.7))
		spur.append(ring)
	_skin(spur, [-1.0, 1.0])


## Round things along Z: [z, radius] one after another.
func _turned(way: Array, sides: int, wears: Array, light := 1.0, at := Transform3D.IDENTITY) -> void:
	var rings := []
	for e: Array in way:
		var ring := PackedVector3Array()
		for q in _round(e[1], sides):
			ring.append(at * Vector3(q.x, q.y, e[0]))
		rings.append(ring)
	_skin(rings, wears, false, true, light)


## What the three fingers hang on; the chain holds it by the ring at its back (Z+).
func _hub() -> void:
	_turned([[-0.16, 0.03], [-0.1, 0.085], [0.0, 0.1], [0.02, 0.13], [0.09, 0.13], [0.11, 0.1], [0.24, 0.075], [0.27, 0.05]], 9, [0.9, 0.2, 0.9, 0.15, 0.9, 0.15, 0.8])
	_link(Transform3D(Basis.from_scale(Vector3(0.2, 0.2, 0.2)), Vector3(0.0, 0.0, 0.33)), 10)


## The drum: round X, with the chain wound on it and teeth round its rims (so you see it turn).
func _drum() -> void:
	var turn := Basis(Vector3.UP, PI * 0.5)
	_turned([[-0.045, 0.05], [0.045, 0.05]], 12, [0.1], 0.5, Transform3D(turn, Vector3.ZERO))
	for side: float in [-1.0, 1.0]:
		_turned([[-0.006, 0.084], [-0.003, 0.088], [0.003, 0.088], [0.006, 0.084]], 16, [1.0, 0.4, 1.0], 1.0, Transform3D(turn, Vector3(side * 0.048, 0.0, 0.0)))
		for i in 8:
			var a := i * TAU / 8.0
			var out := Vector3(0.0, cos(a), sin(a))
			var along := Vector3(0.0, -sin(a), cos(a))
			var tooth := []
			for e: Array in [[0.082, 0.022], [0.102, 0.013]]:
				var ring := PackedVector3Array()
				for q in _section(0.011, e[1], 0.002):
					ring.append(Vector3(side * 0.048, 0.0, 0.0) + out * e[0] + Vector3.RIGHT * q.x + along * q.y)
				tooth.append(ring)
			_skin(tooth, [-1.0])
	for row in 3:
		for i in 11:
			var a := (i + row * 0.33) * TAU / 11.0
			var out := Vector3(0.0, cos(a), sin(a))
			var along := Vector3(0.0, -sin(a), cos(a))
			var b := Basis(along.cross(out), out, along) if i % 2 == 0 else Basis(out, out.cross(along).normalized(), along)
			_link(Transform3D(b.scaled_local(Vector3.ONE * 0.037), Vector3((row - 1) * 0.028, 0.0, 0.0) + out * 0.063), 8)


## What the claw and the chain come out of: a short eight-sided barrel, wider at its mouth, dark inside. Mouth at Z -0.3.
func _barrel() -> void:
	_turned([[-0.06, 0.03], [-0.07, 0.042], [-0.15, 0.042], [-0.155, 0.05], [-0.18, 0.05], [-0.185, 0.04], [-0.25, 0.04], [-0.295, 0.056], [-0.3, 0.05]], 8, [0.9, 0.1, 1.0, 0.2, 1.0, 0.1, 0.35, 1.0])
	_turned([[-0.3001, 0.044], [-0.3002, 0.001]], 8, [0.0], 0.0)


func _cog(r: float, thick: float, teeth: int) -> void:
	var turn := Basis(Vector3.UP, PI * 0.5)
	_turned([[-thick * 0.5, r * 0.8], [thick * 0.5, r * 0.8]], 18, [0.5], 1.0, Transform3D(turn, Vector3.ZERO))
	for i in teeth:
		var a := i * TAU / teeth
		var out := Vector3(0.0, cos(a), sin(a))
		var along := Vector3(0.0, -sin(a), cos(a))
		var tooth := []
		for e: Array in [[r * 0.72, r * 0.42], [r, r * 0.24]]:
			var ring := PackedVector3Array()
			for q in _section(thick, e[1], thick * 0.2):
				ring.append(out * e[0] + Vector3.RIGHT * q.x + along * q.y)
			tooth.append(ring)
		_skin(tooth, [-1.0])
