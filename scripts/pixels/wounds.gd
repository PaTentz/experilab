class_name Wounds
extends Node
## Blood in the pixel look (PixelLook): who you hurt bleeds (WoundLook: its FighterDef's), and it stays. On them where you cut or shot them, in the
## pixels of their own painted sheet; on your sword and your hands; and what flies out of them stays where it lands (Blood). A new try starts clean.
## Many can be painted from one sheet: whoever is hurt wears a copy of their painted material from then on, with wounds of its own (_marked).

const FAR := 3.0            ## metres a cut looks for the body
const RUNS := 5             ## the most drips out of one cut
const SMALL := 0.7          ## metres: what's smaller than this and there more than once on one body (the bones of a tail) shares its wounds


# One piece of a body as it's painted (body.gdshaderinc): where each side of it is on the sheet.
class PaintedPart:
	var sheet: WoundSheet             ## its wounds (null: it has none yet, nor a copy of its own)
	var picture: Texture2D
	var worn: WeakRef                 ## the piece that wears the copy
	var at: Array[Vector4] = []       ## each side: where the piece's middle is
	var box: Array[Rect2i] = []       ## ... and where that side is
	var middle: Vector4
	var along := 0
	var a_metre := 64.0


# A shape a line can meet.
class Triangles:
	var mesh: TriangleMesh
	var surfaces: Array[Array] = []   ## each surface: [its first triangle, its corners, the way each corner looks, which corners each triangle has]

	func _init(shape: Mesh) -> void:
		mesh = shape.generate_triangle_mesh()
		var first := 0
		for s in shape.get_surface_count():
			var a := shape.surface_get_arrays(s)
			var corners: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			surfaces.append([first, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], corners])
			first += floori((corners.size() if not corners.is_empty() else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3.0)

	## The way it looks at this spot of a triangle, rounded between its corners: what the shader goes by too.
	func way_at(triangle: int, at: Vector3) -> Vector3:
		var s: Array = surfaces[0]
		for one in surfaces:
			if one[0] <= triangle:
				s = one
		var c: Array[int] = []
		for k in 3:
			var i: int = (triangle - s[0]) * 3 + k
			c.append(s[3][i] if not (s[3] as PackedInt32Array).is_empty() else i)
		var share := Geometry3D.get_triangle_barycentric_coords(at, s[1][c[0]], s[1][c[1]], s[1][c[2]])
		return (s[2][c[0]] * share.x + s[2][c[1]] * share.y + s[2][c[2]] * share.z).normalized()


# Where a line first meets the body.
class Spot:
	var sheet: WoundSheet
	var pixel: Vector2i
	var box: Rect2i
	var runs := false                 ## down on the sheet runs down the body
	var open := 0.0                   ## how wide the cut is there, 0..1
	var full := false                 ## that side is as red as it gets


# A drip on its way down: one pixel at a time.
class Drip:
	var sheet: WoundSheet
	var pixel: Vector2i
	var box: Rect2i
	var left := 0
	var every := 0.1
	var next := 0.1


var sheets: Array[WoundSheet] = []    ## the wounds of everybody hurt in this try
var sword := 0.0                      ## how bloody your sword is, 0..1
var hands := {"l": 0.0, "r": 0.0}     ## ... and each of your hands
var _sets: Array[PaintedSet] = [null]   # what's painted now
var _on := false
var _pieces := {}                     # a painted material, or a wounded copy of one -> its PaintedPart
var _sides := {}                      # a picture -> [where a side of a piece is on it, how many of its dots are really the body]
var _of := {}                         # who is hurt (its id) -> {its picture: [[a WoundSheet, {which painted materials have their wounds on it}]]}
var _solid := {}                      # a shape -> its Triangles, to find where a line meets it
var _yours := {}                      # "sword", "l", "r" -> the painted materials of that
var _drips: Array[Drip] = []
var _none := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_R8))
var _now := 0.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Wounds"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	set_process(false)


## What's painted now: which of it can be cut, and which is yours.
func learn(sets: Array[PaintedSet]) -> void:
	if sets == _sets:   # (the same place, the look off and on again: what was there comes back)
		return
	_sets = sets
	sheets.clear()
	_pieces.clear()
	_sides.clear()
	_of.clear()
	_solid.clear()
	_yours.clear()
	for s in sets:
		for t in s.things:
			var m := t.look as ShaderMaterial
			if m == null or t.on_shape == null:
				continue
			if m.get_shader_parameter(&"middle") != null and t.bleeds:
				var p := _read(m)
				_pieces[m] = p
				for i in p.box.size():
					_sides.get_or_add(p.picture, []).append([p.box[i], int(p.at[i].z)])
				if not _solid.has(t.on_shape):
					_solid[t.on_shape] = Triangles.new(t.on_shape)
			elif m.get_shader_parameter(&"blood_map") != null:
				var path := t.on_shape.resource_path
				var whose := "sword" if path.contains("/sword/") else path.get_basename().right(1) if path.contains("/player/") else ""
				if whose != "":
					_yours.get_or_add(whose, []).append(m)


static func _read(m: ShaderMaterial) -> PaintedPart:
	var p := PaintedPart.new()
	p.picture = m.get_shader_parameter(&"picture")
	p.middle = m.get_shader_parameter(&"middle")
	p.along = m.get_shader_parameter(&"along")
	p.a_metre = m.get_shader_parameter(&"a_metre")
	p.at.assign(m.get_shader_parameter(&"view_at"))
	for i in p.at.size():
		var b: Vector4 = m.get_shader_parameter(&"view_box")[i]
		p.box.append(Rect2i(int(b.x), int(b.y), int(b.z - b.x), int(b.w - b.y)))
	return p


# This piece of `f` with wounds of its own: from the first one on it wears a copy of its painted material.
func _marked(f: Fighter, m: MeshInstance3D, p: PaintedPart) -> PaintedPart:
	if p.sheet != null:
		return p
	var unhurt := _made_of(m)
	var own := _read(unhurt)
	own.sheet = _sheet_of(f, unhurt, own.picture, m.mesh.get_aabb().get_longest_axis_size() < SMALL)
	own.worn = weakref(m)
	var copy := unhurt.duplicate() as ShaderMaterial
	copy.set_shader_parameter(&"wounds", own.sheet.texture)
	_pieces[copy] = own
	Look.pixels.world.wears(m, -1 if m.material_override != null else 0, copy)
	return own


# Where its wounds go: on a sheet of its fighter's own. Two pieces painted alike (the bodies of the Family Reunion) never share one, unless they're small.
func _sheet_of(f: Fighter, unhurt: ShaderMaterial, picture: Texture2D, small: bool) -> WoundSheet:
	var his: Array = (_of.get_or_add(f.get_instance_id(), {}) as Dictionary).get_or_add(picture, [])
	for one: Array in his:
		if small or not one[1].has(unhurt):
			one[1][unhurt] = true
			return one[0]
	var s := WoundSheet.new(Vector2i(picture.get_size()))
	s.most_red = f.def.wounds.most_red
	for side: Array in _sides[picture]:
		s.side(side[0], side[1])
	sheets.append(s)
	his.append([s, {unhurt: true}])
	return s


static func _made_of(m: MeshInstance3D) -> ShaderMaterial:
	return (m.material_override if m.material_override != null else m.get_surface_override_material(0)) as ShaderMaterial


## On or off, in the middle of a fight too.
func show_them(want: bool) -> void:
	_on = want
	set_process(want)
	for m: ShaderMaterial in _pieces:
		if (_pieces[m] as PaintedPart).sheet != null:
			m.set_shader_parameter(&"wounds", (_pieces[m] as PaintedPart).sheet.texture if want else _none)
	_show_yours()
	if want:
		for f: Node in get_tree().root.find_children("*", "Fighter", true, false):
			meet(f as Fighter)


## None of it left: a new try.
func clean() -> void:
	for s in sheets:
		s.clean()
	for m: ShaderMaterial in _pieces.keys():   # (who was hurt is gone, with the try before)
		var p: PaintedPart = _pieces[m]
		if p.sheet != null and p.worn.get_ref() == null:
			_pieces.erase(m)
			Look.pixels.world.forget(m)
	for id: int in _of.keys():
		if not is_instance_id_valid(id):
			for picture: Texture2D in _of[id]:
				for one: Array in _of[id][picture]:
					sheets.erase(one[0])
			_of.erase(id)
	_drips.clear()
	sword = 0.0
	hands = {"l": 0.0, "r": 0.0}
	_show_yours()


## Somebody new: what hits it is heard here.
func meet(f: Fighter) -> void:
	if not f.hit_taken.is_connected(_hit):
		f.hit_taken.connect(_hit.bind(f))


func _process(delta: float) -> void:
	_now += delta
	for i in range(_drips.size() - 1, -1, -1):
		var d := _drips[i]
		d.next -= delta
		while d.next <= 0.0 and d.left > 0:
			d.next += d.every * _dice.randf_range(0.5, 2.0)
			d.pixel.y += 1
			d.left -= 1
			d.sheet.put(d.pixel, WoundSheet.THIN, d.box)
		if d.left <= 0:
			_drips.remove_at(i)
	for s in sheets:
		if s.send(_now):   # (one a frame at most: they're big)
			break


# ---------------------------------------------------------------- a hit

func _hit(h: HitInfo, r: HitResult, f: Fighter) -> void:
	if not _on or f.def.wounds == null or r.damage <= 0.0 or h.kind == &"condition" or h.kind == &"hazard":
		return
	var look := f.def.wounds
	var cam := get_viewport().get_camera_3d()
	var way := h.from_dir.normalized() if h.from_dir != Vector3.ZERO else -cam.global_basis.z
	var at := h.at if h.at != Vector3.ZERO else f.global_position + Vector3.UP * 1.3
	var strong := clampf(r.damage / look.normal_hit, 0.35, 2.0)
	var scratch := r.scratch or r.armored                # (it wasn't open: it hardly hurt)
	if h.cut != null:
		_gash(f, at, h.cut, way, strong, scratch)
		# the blade throws it out along its own swing, in one flat fan
		var n := h.cut.plane.normal
		for i in 7 if scratch else 8 + roundi(18.0 * strong):
			_throw(look, at, (h.cut.travel.rotated(n, _dice.randfn(0.0, 0.32)) + way * 0.35 + n * _dice.randfn(0.0, 0.05)).normalized() * 13.0 + Vector3.UP * _dice.randf_range(0.0, 2.5), 1, 0.0)
		_throw(look, at, Vector3.UP * 2.0, 1 if scratch else 2 + roundi(5.0 * strong), 0.7)   # (and some just falls out of it)
		sword = minf(sword + (0.012 if scratch else 0.045 * strong), 1.0)
		hands.r = minf(hands.r + (0.006 if scratch else 0.02 * strong), 1.0)
	else:
		if h.kind != &"slam" and Combat.now.travel == Vector3.ZERO:
			way = (at - cam.global_position).normalized()     # (a shot that lands at once and a fist come from your eyes, not from your feet)
		var fist := h.kind == &"punch" or h.has("melee")
		_hole(f, at, way, (1.0 if scratch else 1.6) if fist else (0.6 if scratch else 1.4 + strong * 0.6), scratch)
		_throw(look, at, (way + Vector3.UP * 0.05) * 15.0, 3 if scratch else 3 + roundi((8.0 if fist else 14.0) * strong), 0.16)   # (a shot takes it out through its back)
		if fist:
			hands.l = minf(hands.l + (0.03 if scratch else 0.08), 1.0)
	if r.killed:   # (the last one: it bursts out both ways along the cut)
		var out := h.cut.travel if h.cut != null else way
		_throw(look, at, (out + Vector3.UP * 0.25) * 14.0, 130, 0.35)
		_throw(look, at, (Vector3.UP * 0.25 - out) * 14.0, 70, 0.35)
	_show_yours()


func _throw(look: WoundLook, at: Vector3, speed: Vector3, count: int, wide: float) -> void:
	var n := count * look.blood * Look.pixels.blood_amount
	Fx.bleed(at, speed, floori(n) + int(_dice.randf() < n - floorf(n)), speed.length(), look.color, wide)


# Where it is cut: the blade's flat goes through it, and what it meets first on this side opens.
func _gash(f: Fighter, at: Vector3, cut: BladeCut, way: Vector3, strong: float, scratch: bool) -> void:
	var n := cut.plane.normal
	var into := (way - n * way.dot(n)).normalized()
	if into.length_squared() < 0.5:
		into = -cut.travel
	var along := n.cross(into).normalized()
	var half := _dice.randf_range(0.28, 0.44) * (0.65 if scratch else sqrt(maxf(strong, 0.55)))
	var mid := at + n * _dice.randfn(0.0, 0.10) + along * _dice.randfn(0.0, 0.08)
	var line := _whole(_line(f, _worn_by(f), mid, along * half, into))
	if not scratch:   # first the flesh, over whatever was there: the new cut is always the one you see...
		for s in line:
			var wide := 0 if s.open < 0.12 else 1 if s.open < 0.6 else 2
			if s.full:
				wide = mini(wide, 1)
			for y in range(-wide, wide + 1):
				for x in range(absi(y) - wide, wide - absi(y) + 1):
					s.sheet.put(s.pixel + Vector2i(x, y), WoundSheet.THIN, s.box, true, s.full)
		for i in range(0, line.size(), 3):
			_no_gaps(line[i])
	var runs := 0
	for s in line:   # ... then the slit in it. A scratch is only one thin red line.
		s.sheet.put(s.pixel, WoundSheet.THIN if scratch else WoundSheet.THICK, s.box, true, s.full)
		if s.runs and not scratch and not s.full and runs < RUNS and _dice.randf() < 0.07 * s.open:
			runs += 1
			_run(s, s.pixel + Vector2i.DOWN, _dice.randi_range(4, 9) + roundi(16.0 * s.open * _dice.randf()), _dice.randf_range(0.05, 0.16))


# The pixels a cut goes through, one after another: `half`, half of it, from its middle to its end.
func _line(f: Fighter, worn: Array, mid: Vector3, half: Vector3, into: Vector3) -> Array[Spot]:
	var out: Array[Spot] = []
	var steps := ceili(half.length() * 192.0)
	for i in steps + 1:
		var along := float(i) / steps * 2.0 - 1.0
		var s := _meets(f, worn, mid + half * along - into * 1.2, into)
		if s == null:
			continue
		s.open = 1.0 - along * along   # (widest in the middle, a scratch at its ends)
		s.full = s.sheet.full(s.box)
		var last: Spot = out[-1] if not out.is_empty() else null
		if last != null and last.sheet == s.sheet and last.box == s.box:
			if last.pixel == s.pixel:
				continue
			var step := (s.pixel - last.pixel).abs()
			if step == Vector2i.ONE:   # (no pixels that only touch at their corners: one line)
				var corner := Spot.new()
				corner.sheet = s.sheet
				corner.pixel = Vector2i(s.pixel.x, last.pixel.y)
				corner.box = s.box
				corner.runs = s.runs
				corner.open = s.open
				corner.full = s.full
				out.append(corner)
		out.append(s)
	return out


# On a side that is red enough already, only where the cut runs on without a gap: short bits look like noise.
static func _whole(line: Array[Spot]) -> Array[Spot]:
	var out: Array[Spot] = []
	var bit: Array[Spot] = []
	for i in line.size() + 1:
		var s: Spot = line[i] if i < line.size() else null
		if s != null and (not s.full or s.sheet.at(s.pixel) > 0):
			bit.append(s)
			continue
		if bit.size() >= 6 or bit.any(func(b: Spot) -> bool: return not b.full):
			out.append_array(bit)
		bit.clear()
	return out


# No lone pale pixels left inside a wound.
static func _no_gaps(s: Spot) -> void:
	for y in range(-3, 4):
		for x in range(-1, 2):
			var p := s.pixel + Vector2i(x, y)
			if s.sheet.at(p) > 0:
				continue
			var round_it := 0
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				round_it += int(s.sheet.at(p + d) > 0)
			if round_it >= 3:
				s.sheet.put(p, WoundSheet.THIN, s.box)


# A shot or a fist: one round hole in torn flesh, over whatever was there, and what runs out of it.
func _hole(f: Fighter, at: Vector3, way: Vector3, big: float, scratch: bool) -> void:
	var s := _meets(f, _worn_by(f), at - way * 1.2, way)
	if s == null:
		return
	var far := ceili(big + 1.0)
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var d := Vector2(x, y).length() + _dice.randf_range(-0.3, 0.3)
			if d < big + 0.6:
				s.sheet.put(s.pixel + Vector2i(x, y), WoundSheet.THICK if d < big * 0.5 and not scratch else WoundSheet.THIN, s.box, true)
	if scratch or s.sheet.full(s.box):
		return
	for i in _dice.randi_range(3, 6):
		s.sheet.put(s.pixel + Vector2i((Vector2.from_angle(_dice.randf() * TAU) * (big + _dice.randf_range(1.0, 3.0))).round()), WoundSheet.THIN, s.box)
	if s.runs:
		for i in _dice.randi_range(1, 2):
			_run(s, s.pixel + Vector2i(_dice.randi_range(-1, 1), roundi(big)), _dice.randi_range(5, 18), _dice.randf_range(0.05, 0.14))


func _run(from: Spot, pixel: Vector2i, long: int, every: float) -> void:
	var d := Drip.new()
	d.sheet = from.sheet
	d.pixel = pixel
	d.box = from.box
	d.left = long
	d.every = every
	d.next = every
	_drips.append(d)


# ---------------------------------------------------------------- where on the sheet

# What it's made of now that can be cut: [the piece of its body, its PaintedPart].
func _worn_by(f: Fighter) -> Array:
	var out := []
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if _solid.has(m.mesh) and m.is_visible_in_tree():
			var p: PaintedPart = _pieces.get(_made_of(m))
			if p != null:
				out.append([m, p])
	return out


func _meets(f: Fighter, worn: Array, from: Vector3, way: Vector3) -> Spot:
	var nearest := FAR
	var met: Array = []
	var got := {}
	for one: Array in worn:
		var m: MeshInstance3D = one[0]
		var back := m.global_transform.affine_inverse()
		var a := back * from
		var d := back.basis * way
		if m.mesh.get_aabb().grow(0.02).intersects_segment(a, a + d * FAR) == null:
			continue
		var here: Dictionary = (_solid[m.mesh] as Triangles).mesh.intersect_ray(a, d.normalized())
		if here.is_empty():
			continue
		var far := a.distance_to(here["position"])
		if far < nearest:
			nearest = far
			met = one
			got = here
	if met.is_empty():
		return null
	met[1] = _marked(f, met[0], met[1])
	var piece: MeshInstance3D = met[0]
	var out := spot_of(met[1], got["position"], (_solid[piece.mesh] as Triangles).way_at(got["face_index"], got["position"]))
	out.runs = out.runs and piece.global_basis.y.y > 0.35
	return out


## The pixel of the sheet at this spot of a piece (its own space). body.gdshaderinc chooses the side the same way.
static func spot_of(p: PaintedPart, at: Vector3, way: Vector3) -> Spot:
	var side: int
	var on: Vector2
	if p.along == 0:
		var d := Vector2((at.x - p.middle.x) / p.middle.z, (at.z - p.middle.y) / p.middle.w)
		if way.y > 0.8:
			side = 4
			on = Vector2(at.x, at.z)
		elif absf(d.x) > absf(d.y):
			side = 2 if d.x < 0.0 else 3
			on = Vector2(at.z, at.y)
		else:
			side = 0 if d.y < 0.0 else 1
			on = Vector2(at.x, at.y)
	elif p.along == 3:
		var n := way.abs()
		if n.y > maxf(n.x, n.z):
			side = 4 if way.y > 0.0 else 5
			on = Vector2(at.x, at.z)
		elif n.x > n.z:
			side = 2 if way.x < 0.0 else 3
			on = Vector2(at.z, at.y)
		else:
			side = 0 if way.z < 0.0 else 1
			on = Vector2(at.x, at.y)
	else:
		var d := Vector2((at.x - p.middle.x) / p.middle.z, (at.y - p.middle.y) / p.middle.w)
		if p.along == 1 and absf(d.y) > absf(d.x):
			side = 0 if d.y > 0.0 else 1
			on = Vector2(at.z, at.x)
		else:
			side = (0 if p.along == 2 else 2) + (0 if d.x < 0.0 else 1)
			on = Vector2(at.z, at.y)
	var s := Spot.new()
	s.sheet = p.sheet
	s.box = p.box[side]
	s.pixel = Vector2i((Vector2(p.at[side].x, p.at[side].y) + on * Vector2(p.a_metre, -p.a_metre)).floor())
	s.runs = (p.along == 0 or p.along == 3) and side < 4
	return s


# ---------------------------------------------------------------- your sword and your hands

func _show_yours() -> void:
	for whose: String in _yours:
		var much: float = sword if whose == "sword" else hands[whose]
		for m: ShaderMaterial in _yours[whose]:
			m.set_shader_parameter(&"bloody", much if _on else 0.0)
