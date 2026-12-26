@tool
class_name CylinderPiece
extends Piece
## A cylinder, a cone or anything between: a pillar, a column, a round platform, a fountain's
## basin, a roof, a lamp post. Origin: the middle of its bottom.
## Few sides (3-12) make a faceted one (an eight-sided bandstand); what you stand on is what
## you see. Round ones (16 sides or more) with straight sides are perfectly round to stand on.

## How wide its bottom is (from the middle to the edge).
@export_custom(PROPERTY_HINT_RANGE, "0.05,100,0.5,or_greater,suffix:m") var radius := 1.0:
	set(v):
		radius = v
		_changed()
## How wide its top is: the same as radius for a straight one, 0 for a cone, wider for a bowl.
@export_custom(PROPERTY_HINT_RANGE, "0,100,0.5,or_greater,suffix:m") var top_radius := 1.0:
	set(v):
		top_radius = v
		_changed()
## How tall it is.
@export_custom(PROPERTY_HINT_RANGE, "0.01,200,0.5,or_greater,suffix:m") var height := 2.0:
	set(v):
		height = v
		_changed()
## How many sides round it: more = rounder (and a bit more to draw).
@export_range(3, 64, 1) var sides := 24:
	set(v):
		sides = v
		_changed()


func fields() -> Array[Field]:
	return [Field.cone_of(Transform3D(), radius, top_radius, height)]


func shapes() -> Array:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = top_radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	var shape: Shape3D
	if is_equal_approx(radius, top_radius) and sides >= 16:
		var cs := CylinderShape3D.new()
		cs.radius = radius
		cs.height = height
		shape = cs
	else:
		shape = _faceted()
	return [{"xf": Transform3D(Basis(), Vector3(0, height * 0.5, 0)), "mesh": cm, "shape": shape}]


# Its corners, as CylinderMesh has them. (create_convex_shape() reads them back from the graphics card and waits for it: VERTIGO has 60 of these.)
func _faceted() -> ConvexPolygonShape3D:
	var corners := PackedVector3Array()
	var round_it := maxi(sides, 4)   # (Godot draws no pillar with fewer)
	for e: Vector2 in [Vector2(top_radius, height * 0.5), Vector2(radius, -height * 0.5)]:
		if e.x <= 0.0:
			corners.append(Vector3(0, e.y, 0))   # (a point)
			continue
		for i in round_it:
			var a := TAU * i / round_it
			corners.append(Vector3(sin(a) * e.x, e.y, cos(a) * e.x))
	var out := ConvexPolygonShape3D.new()
	out.points = corners
	return out
