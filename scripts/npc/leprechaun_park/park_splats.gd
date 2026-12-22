@icon("res://assets/editor_icons/decor.svg")
class_name ParkSplats
extends Node3D
## The white splatters, one more for every time you're caught: dropped from above onto
## whatever's there (grass, a bench, the statue, the gazebo roof, a tree). Kept as plain
## numbers (world coordinates) so they save; drawn as decals. LeprechaunPark says when.

var grounds: ParkGrounds               ## the place they land in (the park sets it)
var max_splatters := 60                ## the most kept (the oldest go first; the count keeps going)
var splats: Array = []                 ## [[x, y, z, nx, ny, nz, spin, size, variant], ...]
var nodes: Array[Decal] = []           ## the decals drawn for them, in the same order

static var _tex: Array[ImageTexture] = []


## A new one somewhere in the park, landing on the first solid thing below (things in
## `skip` are seen through: the leprechauns, you). False if every try missed.
func add(skip: Array[RID]) -> bool:
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var x := randf_range(grounds.area.position.x + 3.0, grounds.area.end.x - 3.0)
		var z := randf_range(grounds.area.position.y + 3.0, grounds.area.end.y - 3.0)
		if grounds.over_pond(Vector3(x, 0, z), 0.5):
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -2, z))
		q.collision_mask = Layers.SOLID
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var p: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		splats.append([p.x, p.y, p.z, n.x, n.y, n.z, randf() * TAU, randf_range(0.8, 1.7), randi() % 3])
		while splats.size() > max_splatters:
			splats.remove_at(0)
		redraw()
		return true
	return false


## Throw the decals away and draw every splat again (after adding one, or loading).
func redraw() -> void:
	for d: Decal in nodes:
		d.queue_free()
	nodes.clear()
	if splats.is_empty():
		return
	_make_textures()
	for s: Array in splats:
		var d := Decal.new()
		var n := Vector3(s[3], s[4], s[5]).normalized()
		var size := float(s[7])
		d.size = Vector3(size, 0.6, size)
		d.texture_albedo = _tex[int(s[8]) % _tex.size()]
		d.modulate = Color(0.98, 0.97, 0.93)
		d.albedo_mix = 1.0
		d.normal_fade = 0.3
		d.cull_mask = Layers.WORLD
		add_child(d)
		var up := n
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := side.cross(up).normalized()
		var turned := Basis(side, up, fwd).rotated(up, float(s[6]))
		d.global_transform = Transform3D(turned, Vector3(s[0], s[1], s[2]))
		nodes.append(d)


## Is there one within `r` metres of `at`?
func near(at: Vector3, r: float) -> bool:
	for d: Decal in nodes:
		if d.global_position.distance_to(at) < r:
			return true
	return false


## Three splat shapes, drawn once: a blob, drips running off it, droplets round it.
static func _make_textures() -> void:
	if not _tex.is_empty():
		return
	for v in 3:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + v
		var blobs: Array = [[64.0, 64.0, 26.0 + v * 3.0]]
		for i in 7 + v * 2:   # lumps round the main blob
			var a := rng.randf() * TAU
			var d := rng.randf_range(12.0, 30.0)
			blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, rng.randf_range(6.0, 13.0)])
		for i in 3 + v:   # drips: a run of shrinking blobs outward
			var a := rng.randf() * TAU
			var r := 9.0
			for k in 8:
				var d := 26.0 + k * 4.5
				blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, r])
				r *= 0.82
		for i in 10:   # droplets
			var a := rng.randf() * TAU
			var d := rng.randf_range(38.0, 58.0)
			blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, rng.randf_range(1.5, 3.5)])
		var cover := PackedFloat32Array()   # how solid each pixel is (only each blob's own square is visited)
		cover.resize(n * n)
		for b: Array in blobs:
			var bx := float(b[0])
			var by := float(b[1])
			var br := float(b[2])
			for y in range(maxi(int(by - br), 0), mini(int(by + br) + 1, n)):
				for x in range(maxi(int(bx - br), 0), mini(int(bx + br) + 1, n)):
					var dd := Vector2(x - bx, y - by).length() / br
					cover[y * n + x] = maxf(cover[y * n + x], clampf((1.0 - dd) * 3.0, 0.0, 1.0))
		for y in n:
			for x in n:
				var c := cover[y * n + x]
				if c > 0.0:
					var shine := clampf(1.0 - Vector2(x - 56.0, y - 56.0).length() / 30.0, 0.0, 1.0) * 0.08
					img.set_pixel(x, y, Color(0.95 + shine, 0.95 + shine, 0.92 + shine, c * 0.95))
		img.generate_mipmaps()
		_tex.append(ImageTexture.create_from_image(img))
