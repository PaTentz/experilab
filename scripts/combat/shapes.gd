class_name Shapes
extends RefCounted
## Shared meshes and materials for things built in code (enemies, their shots): one per
## size / colour, made the first time it's asked for, then used by every copy.
## Why: each enemy used to build its own eye spheres (Godot's default sphere is ~2000
## vertices, generated on the CPU), capsule and materials - about 1 ms per enemy, and 60
## enemies kept 240 identical eye meshes alive.
## Don't change a mesh or material you got from here (everyone shares it). Anything that
## changes per copy (a hit flash, a charge glow, a fading beam) keeps its own material.

static var _cache := {}


static func sphere(radius: float, segments := 16) -> SphereMesh:
	return _cached("sphere %s %d" % [radius, segments], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = segments
		m.rings = maxi(segments / 2, 4)
		return m) as SphereMesh


static func capsule(radius: float, height: float) -> CapsuleMesh:
	return _cached("capsule %s %s" % [radius, height], func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = height
		m.radial_segments = 24
		m.rings = 6
		return m) as CapsuleMesh


static func box(size: Vector3) -> BoxMesh:
	return _cached("box %s" % size, func() -> Mesh:
		var m := BoxMesh.new()
		m.size = size
		return m) as BoxMesh


static func cylinder(top: float, bottom: float, height: float, segments := 24, rings := 1) -> CylinderMesh:
	return _cached("cyl %s %s %s %d %d" % [top, bottom, height, segments, rings], func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = segments
		m.rings = rings
		return m) as CylinderMesh


static func torus(inner: float, outer: float, rings := 32, ring_segments := 4) -> TorusMesh:
	return _cached("torus %s %s %d %d" % [inner, outer, rings, ring_segments], func() -> Mesh:
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = rings
		m.ring_segments = ring_segments
		return m) as TorusMesh


## A flat colour, no lighting (eyes, markers).
static func unshaded(color: Color) -> StandardMaterial3D:
	return _cached("unshaded " + color.to_html(), func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		return m) as StandardMaterial3D


## A plain lit colour.
static func lit(color: Color, metallic := 0.0, roughness := 1.0) -> StandardMaterial3D:
	return _cached("lit %s %s %s" % [color.to_html(), metallic, roughness], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metallic
		m.roughness = roughness
		return m) as StandardMaterial3D


## Anything else that's made once and shared: `make` builds it the first time.
static func shared(key: String, make: Callable) -> Resource:
	return _cached("custom " + key, make)


## How many things are cached (tests).
static func count() -> int:
	return _cache.size()


static func _cached(key: String, make: Callable) -> Resource:
	var r: Resource = _cache.get(key)
	if r == null:
		r = make.call()
		_cache[key] = r
	return r
