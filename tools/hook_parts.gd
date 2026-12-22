extends SceneTree
## Makes the parts of the chain hook (scenes/abilities/hook_launcher.tscn, scenes/abilities/hook_claw.tscn) and saves them
## in assets/models/hook/. Only looks. Run it again after changing a number:
##   Godot --headless --path . -s tools/hook_parts.gd -- --lab-defaults
## Vertex colour as worn_metal.gdshader reads it: red = how worn (the cut-off edges), green = light that reaches it.

const OUT := "res://assets/models/hook/"

var _st: SurfaceTool
var _blue := 0.0   ## the vertex blue what's made now gets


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
	for part: String in ["reel", "reel_light", "shell", "rails", "rings", "fist"]:
		_start()
		call("_" + part)
		_save(part)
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
		_st.set_color(Color(wear, light, _blue))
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


## Round things along X: [x, radius] one after another.
func _turned_x(way: Array, sides: int, wears: Array, light := 1.0) -> void:
	_turned(way, sides, wears, light, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))


## A bar between places [middle, width, height], in the launcher's own space (its sides stay upright).
func _bar(way: Array, cut := 0.22) -> void:
	var rings := []
	for e: Array in way:
		var ring := PackedVector3Array()
		for q in _section(e[1], e[2], minf(e[1], e[2]) * cut):
			ring.append((e[0] as Vector3) + Vector3(q.x, q.y, 0.0))
		rings.append(ring)
	_skin(rings, [-1.0])


## The closed reel the chain is wound up in: it turns round X, a groove round its middle.
func _reel() -> void:
	_turned_x([[-0.034, 0.016], [-0.031, 0.044], [-0.026, 0.057], [-0.019, 0.062], [-0.011, 0.062], [-0.008, 0.053], [0.008, 0.053], [0.011, 0.062], [0.019, 0.062], [0.026, 0.057], [0.031, 0.044], [0.034, 0.016]],
		20, [0.1, 0.2, 0.9, 0.15, 0.9, 0.1, 0.9, 0.15, 0.9, 0.2, 0.1])


## What's lit on the reel, so you see it turn: slots in its sides and dashes in its groove.
func _reel_light() -> void:
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var a := i * TAU / 5.0
			var out := Vector3(0.0, cos(a), sin(a))
			var along := Vector3(0.0, -sin(a), cos(a))
			var slot := []
			for e: Array in [[0.022, 0.005], [0.041, 0.013]]:
				var ring := PackedVector3Array()
				for q in _section(0.004, e[1], 0.0006):
					ring.append(Vector3(side * 0.0335, 0.0, 0.0) + out * e[0] + Vector3.RIGHT * q.x + along * q.y)
				slot.append(ring)
			_skin(slot, [0.0])
	for i in 10:
		var a := i * TAU / 10.0
		var dash := []
		for da: float in [-0.16, 0.16]:
			var out := Vector3(0.0, cos(a + da), sin(a + da))
			var ring := PackedVector3Array()
			for q in _section(0.008, 0.003, 0.0006):
				ring.append(out * (0.0535 + q.y) + Vector3.RIGHT * q.x)
			dash.append(ring)
		_skin(dash, [0.0])


## The body: a guard round the back and the bottom of the reel, a strut to its axle on each side, and the block its rails grow out of.
func _shell() -> void:
	var rings := []
	for i in 12:
		var a := deg_to_rad(lerpf(38.0, 262.0, i / 11.0))
		var out := Vector3(0.0, cos(a), sin(a))
		var thick := lerpf(0.008, 0.018, sin(PI * i / 11.0))
		var wide := lerpf(0.05, 0.078, sin(PI * i / 11.0))
		var ring := PackedVector3Array()
		for q in _section(wide, thick, 0.003):
			ring.append(out * (0.068 + thick * 0.5 + q.y) + Vector3.RIGHT * q.x)
		rings.append(ring)
	_skin(rings, [-1.0])
	for side: float in [-1.0, 1.0]:
		_bar([[Vector3(side * 0.037, 0.008, -0.012), 0.007, 0.018], [Vector3(side * 0.038, -0.022, 0.026), 0.008, 0.016], [Vector3(side * 0.036, -0.052, 0.062), 0.008, 0.02]], 0.3)
	_bar([[Vector3(0.0, -0.088, 0.055), 0.044, 0.03], [Vector3(0.0, -0.086, 0.02), 0.056, 0.04], [Vector3(0.0, -0.062, -0.04), 0.07, 0.044], [Vector3(0.0, -0.035, -0.095), 0.078, 0.05], [Vector3(0.0, -0.014, -0.13), 0.07, 0.046], [Vector3(0.0, -0.012, -0.142), 0.05, 0.036]])


## The two rails the chain runs between, and the dark collars that hold the lit rings. They open out a little at the mouth.
func _rails() -> void:
	for side: float in [-1.0, 1.0]:
		_bar([[Vector3(side * 0.041, -0.012, -0.09), 0.016, 0.036], [Vector3(side * 0.041, -0.012, -0.2), 0.012, 0.03], [Vector3(side * 0.04, -0.012, -0.31), 0.01, 0.022],
			[Vector3(side * 0.046, -0.012, -0.345), 0.009, 0.02], [Vector3(side * 0.053, -0.012, -0.375), 0.004, 0.008]])
	for i in 4:
		_hoop(-0.165 - i * 0.046, 0.0335, 0.0405, 0.011, 0.2, 0.0)


func _rings() -> void:
	for i in 4:
		_hoop(-0.178 - i * 0.046, 0.032, 0.0385, 0.007, 1.0, (i + 0.5) / 4.0)
	var line := []   # (and a thin line round the back of the guard: it only glows)
	for i in 10:
		var a := deg_to_rad(lerpf(52.0, 205.0, i / 9.0))
		var out := Vector3(0.0, cos(a), sin(a))
		var thick := lerpf(0.008, 0.018, sin(PI * (rad_to_deg(a) - 38.0) / 224.0))
		var ring := PackedVector3Array()
		for q in _section(0.006, 0.004, 0.0008):
			ring.append(out * (0.068 + thick + q.y) + Vector3.RIGHT * q.x)
		line.append(ring)
	_skin(line, [0.0])


## The hand that holds it, in a glove: four fingers round the grip, the thumb over them.
func _fist() -> void:
	var lean := Basis(Vector3.RIGHT, 0.26)
	for i in 4:
		var at := lean * Vector3(0.0, -0.012 - i * 0.0205, -0.004 * absf(i - 1.0))
		var wide := 0.052 - 0.003 * i
		var finger := []
		for e: Array in [[-0.5, 0.013, 0.036], [-0.36, 0.02, 0.05], [0.0, 0.0215, 0.056], [0.36, 0.02, 0.05], [0.5, 0.013, 0.036]]:
			var ring := PackedVector3Array()
			for q in _section(e[2], e[1], 0.0055):
				ring.append(at + lean * Vector3(e[0] * wide, q.y, q.x))
			finger.append(ring)
		_skin(finger, [0.5, 0.15, 0.15, 0.5])
	var thumb := []
	for e: Array in [[Vector3(0.026, -0.03, 0.022), 0.014], [Vector3(0.033, -0.016, 0.004), 0.018], [Vector3(0.031, -0.008, -0.022), 0.016], [Vector3(0.028, -0.008, -0.036), 0.009]]:
		var ring := PackedVector3Array()
		for q in _section(e[1], e[1], e[1] * 0.25):
			ring.append(lean * ((e[0] as Vector3) + Vector3(q.x, q.y, 0.0)))
		thumb.append(ring)
	_skin(thumb, [0.3])


## A six-sided hoop round the chain's way at `z`. `b`: the vertex blue it gets (the light's shader reads it).
func _hoop(z: float, inside: float, outside: float, wide: float, red: float, b: float) -> void:
	var loop := []
	for i in 6:
		var d := Vector2.from_angle(i * TAU / 6.0)
		var ring := PackedVector3Array()
		for q: Vector2 in [Vector2(outside, -0.5), Vector2(outside, 0.5), Vector2(inside, 0.5), Vector2(inside, -0.5)]:
			ring.append(Vector3(d.x * q.x, d.y * q.x - 0.012, z + q.y * wide))
		loop.append(ring)
	_blue = b
	_skin(loop, [red], true)
	_blue = 0.0
