@tool
class_name EditorView
extends RefCounted
## What a level part shows only while you build with it: thin lines and see-through shapes (a zone's
## box, a pad's path, a mover's route). The part adds what it gets from here as an internal child,
## so it's never saved.


## Thin lines, each between two points (from, to, from, to...).
static func lines(pairs: PackedVector3Array, color: Color, on_top := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not pairs.is_empty():
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		for p in pairs:
			im.surface_add_vertex(p)
		im.surface_end()
		mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.no_depth_test = on_top
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	return mi


## Points one after another, as the pairs lines() wants.
static func joined(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size() - 1:
		out.append(points[i])
		out.append(points[i + 1])
	return out


## A flat circle round `middle`, as pairs.
static func circle(radius: float, middle := Vector3.ZERO) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 49:
		var a := TAU * i / 48.0
		points.append(middle + Vector3(cos(a), 0, sin(a)) * radius)
	return joined(points)


## The edges of a box between two corners, as pairs.
static func box(low: Vector3, high: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var round_it := [Vector2(low.x, low.z), Vector2(high.x, low.z), Vector2(high.x, high.z), Vector2(low.x, high.z)]
	for i in 4:
		var a: Vector2 = round_it[i]
		var b: Vector2 = round_it[(i + 1) % 4]
		for y: float in [low.y, high.y]:
			out.append(Vector3(a.x, y, a.y))
			out.append(Vector3(b.x, y, b.y))
		out.append(Vector3(a.x, low.y, a.y))
		out.append(Vector3(a.x, high.y, a.y))
	return out


## A see-through material, the same from both sides.
static func see_through(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m
