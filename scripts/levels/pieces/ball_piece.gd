@tool
class_name BallPiece
extends Piece
## A ball, or the top of one: a dome, a grassy hill, a boulder, a knob. Origin: the middle of
## its bottom. A whole ball has height = twice its radius; a lower height keeps only its top
## (a big radius with a small height = a gentle hill).

## How big the ball is: from its middle to its skin.
@export_custom(PROPERTY_HINT_RANGE, "0.05,200,0.5,or_greater,suffix:m") var radius := 1.0:
	set(v):
		radius = v
		_changed()
## How much of the ball stands up from its bottom: twice the radius = the whole ball.
@export_custom(PROPERTY_HINT_RANGE, "0.01,400,0.5,or_greater,suffix:m") var height := 2.0:
	set(v):
		height = v
		_changed()
## How many sides round it: more = rounder (and a bit more to draw).
@export_range(6, 64, 1) var sides := 24:
	set(v):
		sides = v
		_changed()


func whole() -> bool:
	return height >= radius * 2.0 - 0.001


## How wide its bottom is (a whole ball: 0).
func base_radius() -> float:
	if whole():
		return 0.0
	var h := minf(height, radius * 2.0)
	return sqrt(maxf(h * (2.0 * radius - h), 0.0))


## How high its surface is above a world point (x, z), or -INF off it (grass on hills: Scatter).
func top_at(x: float, z: float) -> float:
	var c := global_position + Vector3.UP * (minf(height, radius * 2.0) - radius)   # the ball's middle
	var d := Vector2(x - c.x, z - c.z).length()
	if d >= radius:
		return -INF
	return c.y + sqrt(radius * radius - d * d)


func fields() -> Array[Field]:
	var h := minf(height, radius * 2.0)
	return [Field.ball_of(Transform3D(Basis(), Vector3(0, h - radius, 0)), radius, radius - h)]


func shapes() -> Array:
	var h := minf(height, radius * 2.0)
	var mid := Vector3(0, h - radius, 0)
	if whole():
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = sides
		@warning_ignore("integer_division")
		sm.rings = maxi(sides / 2, 4)
		var ss := SphereShape3D.new()
		ss.radius = radius
		return [{"xf": Transform3D(Basis(), mid), "mesh": sm, "shape": ss}]
	# The top of a ball: rings from the top down to where it's cut, and a flat bottom.
	@warning_ignore("integer_division")
	var rings := maxi(sides / 3, 6)
	var cut := acos(clampf((radius - h) / radius, -1.0, 1.0))   # angle from the top to the cut
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(ring: int, k: int) -> Vector3:
		var a := cut * ring / rings
		var b := TAU * k / sides
		return mid + Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * radius
	for ring in rings:
		for k in sides:
			var p00: Vector3 = pt.call(ring, k)
			var p01: Vector3 = pt.call(ring, k + 1)
			var p10: Vector3 = pt.call(ring + 1, k)
			var p11: Vector3 = pt.call(ring + 1, k + 1)
			for p: Vector3 in [p00, p11, p10, p00, p01, p11]:
				st.set_normal((p - mid).normalized())
				st.set_uv(Vector2(p.x, p.z))
				st.add_vertex(p)
	var rim := base_radius()
	for k in sides:   # the flat bottom
		var b0 := TAU * k / sides
		var b1 := TAU * (k + 1) / sides
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(b1), 0, sin(b1)) * rim, Vector3(cos(b0), 0, sin(b0)) * rim]:
			st.set_normal(Vector3.DOWN)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	var mesh := st.commit()
	var pts := PackedVector3Array()   # (solid: a rounded hull, at most 24 x 9 points)
	var n := mini(sides, 24)
	for ring in 9:
		var a := cut * ring / 8.0
		for k in n:
			var b := TAU * k / n
			pts.append(mid + Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * radius)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	return [{"xf": Transform3D(), "mesh": mesh, "shape": shape}]
