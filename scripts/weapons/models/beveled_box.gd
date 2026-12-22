@tool
class_name BeveledBox
extends PrimitiveMesh
## A box with its edges cut off, so they catch the light and wear (worn_metal.gdshader reads how worn from
## the colour: 1 on the cut edges, 0 on the flat sides). Used like a BoxMesh.

@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector3(0.1, 0.1, 0.1):
	set(v):
		size = v
		request_update()
## How much of each edge is cut off, metres.
@export_range(0.0, 0.1, 0.001, "or_greater", "suffix:m") var bevel := 0.006:
	set(v):
		bevel = v
		request_update()


func _create_mesh_array() -> Array:
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var i := h - Vector3.ONE * b
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var t := PackedFloat32Array()
	var ix := PackedInt32Array()
	var face := func(pts: Array[Vector3], way: Vector3, wear: float) -> void:
		var from := p.size()
		var side := (pts[1] - pts[0]).normalized()
		for q in pts:
			p.append(q)
			n.append(way)
			c.append(Color(wear, 1.0, 0.0))
			uv.append(Vector2(q.dot(side), q.dot(way.cross(side))))
			t.append_array([side.x, side.y, side.z, 1.0])
		for k in range(1, pts.size() - 1):
			if (pts[k] - pts[0]).cross(pts[k + 1] - pts[0]).dot(way) > 0.0:
				ix.append_array([from, from + k + 1, from + k])
			else:
				ix.append_array([from, from + k, from + k + 1])
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var x := Vector3.ZERO
				x[a] = h[a] * s
				x[u] = i[u] * q.x
				x[v] = i[v] * q.y
				pts.append(x)
			var straight := Vector3.ZERO
			straight[a] = s
			face.call(pts, straight, 0.0)
			for s2: float in [-1.0, 1.0]:   # (the edge between this side and the next one round)
				var e: Array[Vector3] = []
				for q: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var x := Vector3.ZERO
					x[a] = (h[a] if q.x == 0.0 else i[a]) * s
					x[u] = (i[u] if q.x == 0.0 else h[u]) * s2
					x[v] = i[v] * q.y
					e.append(x)
				var way := Vector3.ZERO
				way[a] = s
				way[u] = s2
				face.call(e, way.normalized(), 1.0)
	for k in 8:
		var s := Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)
		var tri: Array[Vector3] = [Vector3(h.x, i.y, i.z) * s, Vector3(i.x, h.y, i.z) * s, Vector3(i.x, i.y, h.z) * s]
		face.call(tri, s.normalized(), 1.0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = p
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TANGENT] = t
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = ix
	return out
