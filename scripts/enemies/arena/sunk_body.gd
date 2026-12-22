class_name SunkBody
extends Node3D
## One body sunk into the wall of a PitRoom: about half of it out of the stone, a dark stain round it on the wall, as if it came out of it.
## Only how it looks: it never sticks out more than a hand's width past where you touch the wall.

const MANY := 10           ## how many a room has (all: they're shared out round it, and up it)
const LOOKS := 6           ## it goes where the stone is flattest of this many places, or it would hang in a groove
const STAIN := 1.6         ## the stain is this much wider and taller than the body, metres

static var _stain: StandardMaterial3D

var middle := Vector3.ZERO ## the middle of it (its room's own place): the light its boss drinks runs out of there


## Number `i` of MANY in this room, its own way out of the wall (`rng`).
static func make(i: int, body: Mesh, radius: float, height: float, noise: FastNoiseLite, rng: RandomNumberGenerator) -> SunkBody:
	var v := _flattest(roundi((i + rng.randf_range(0.0, 0.6)) * PitShaft.ROUND / float(MANY)), noise)
	var a := v * TAU / PitShaft.ROUND
	var out := -Vector3(sin(a), 0, cos(a))   # (into the room)
	var along := Vector3.UP.cross(out).normalized()
	var wall := Basis(along, Vector3.UP, out)
	var size := rng.randf_range(1.0, 1.3)
	var turned := (wall * _ways()[i % _ways().size()] * Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25))).scaled(Vector3.ONE * size)
	var near := INF   # (how far into the room it goes, from its middle; and how wide and tall it is on the wall)
	var lo := Vector2.ONE * INF
	var hi := -Vector2.ONE * INF
	var box := body.get_aabb()
	for k in 8:
		var c := turned * box.get_endpoint(k)
		near = minf(near, -c.dot(out))
		lo = lo.min(Vector2(c.dot(along), c.y))
		hi = hi.max(Vector2(c.dot(along), c.y))
	var groove := PitShaft.groove(noise, v)
	var shows := rng.randf_range(0.45, 0.75) * (-near * 2.0)
	var front := maxf(radius + groove - shows, radius - 0.3)   # (the most of it out of the stone)
	var up := lerpf(1.2, 0.62 * height, (float(i * 7 % MANY) + rng.randf()) / MANY)
	var it := SunkBody.new()
	it.position = -out * (front - near) + Vector3.UP * maxf(up, -lo.y + 0.4)   # (none of it in the floor)
	var mid := along * (lo.x + hi.x) * 0.5 + Vector3.UP * (lo.y + hi.y) * 0.5
	it.middle = it.position + mid
	it._put(body, turned, Vector3.ZERO)
	var patch := QuadMesh.new()   # (on the stone, just over it: what of the body is in the stone is in the dark)
	patch.size = hi - lo + Vector2.ONE * STAIN
	patch.material = _stain_look()
	it._put(patch, wall, mid + out * (front - radius - groove - near + 0.04))
	return it


func _put(mesh: Mesh, turned: Basis, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.basis = turned
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


# The corner of the wall from this one on where the stone is flattest.
static func _flattest(from: int, noise: FastNoiseLite) -> int:
	var best := 0
	var deep := INF
	for v in range(from, from + LOOKS):
		var g := PitShaft.groove(noise, v) + 0.5 * (PitShaft.groove(noise, v - 1) + PitShaft.groove(noise, v + 1))
		if g < deep:
			deep = g
			best = v
	return best


# The ways one can lie in it: its front out of the wall is a body's back.
static func _ways() -> Array[Basis]:
	return [
		Basis.IDENTITY,                                          # its back
		Basis(Vector3.UP, PI),                                   # its face
		Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI),   # lying on its side
		Basis(Vector3.RIGHT, 0.6) * Basis(Vector3.UP, PI),       # reaching out, its legs in the stone
		Basis(Vector3.BACK, PI) * Basis(Vector3.UP, PI),         # head down
	]


static func _stain_look() -> StandardMaterial3D:
	if _stain != null:
		return _stain
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	tex.gradient.colors = PackedColorArray([Color(0.06, 0.03, 0.03, 0.92), Color(0.06, 0.03, 0.03, 0.6), Color(0.06, 0.03, 0.03, 0.0)])
	_stain = StandardMaterial3D.new()
	_stain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stain.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_stain.albedo_texture = tex
	return _stain
