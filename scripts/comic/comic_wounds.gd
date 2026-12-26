class_name ComicWounds
extends Bleeding
## Blood in the drawn comic (ComicLook), on what Bleeding counts: cuts and holes drawn on whoever you hurt, where you hit them, with ink and flat paint, and what runs out of
## them; on your sword and on you too. They're drawn by the body's own shader (wounds.gdshaderinc) from what stands here in one small sheet of numbers: a row for each piece
## that was hit. So they're sharp from any distance and go along with it wherever it goes, also when it's cut in two or lies there dead (part_of).

const MOST := 24            ## wounds on one piece; from there a new one takes the place of the nearest
const ROWS := 160           ## pieces with wounds at once; from there the oldest row that nobody wears any more is taken, or the oldest
const EACH := 4             ## numbers a wound takes in its row, after the first
const FIRST := 2            ## ... two: what shows inside, and the colour of its blood
const DEEP := [-0.25, 0.0, 0.2, 0.4]    ## metres behind where it hit, that a cut still reaches a piece
const RUN_TIME := 2.4       ## seconds blood runs down out of a wound
const A_PIXEL := 1.0 / 64.0 ## metres (Bleeding._hole counts in those)
const KNOWS := "wounds.gdshaderinc"
const ON_BLADE := Vector3(17.0, 17.0, 6.5)   ## splashes in a metre of your sword, each way: long ones along it
const ON_HILT := Vector3(34.0, 34.0, 24.0)   ## ... of what you hold it by: small ones, or it would be one red stick
const ON_HAND := Vector3(22.0, 13.0, 22.0)   ## ... of your hands and arms
const ON_BODY := Vector3(4.2, 2.2, 4.2)      ## ... of the rest of you, as you are seen from behind

# What's on one piece.
class Row:
	var at := 0                       ## which one it is
	var many := 0
	var on: Material                  ## what the piece wore when it was hurt: the hide comes off it, and they're gone with that
	var worn: Array[WeakRef] = []     ## the piece, and what was made out of it
	var mids := PackedVector3Array()

	func is_worn() -> bool:
		return worn.any(func(w: WeakRef) -> bool: return w.get_ref() != null)

var texture: ImageTexture
var _sheet := Image.create(FIRST + MOST * EACH, ROWS, false, Image.FORMAT_RGBAF)
var _rows: Array[Row] = []            # the oldest first
var _of := {}                         # a piece's id -> its Row
var _running: Array = []              # blood on its way down: [the Row, which wound, how far: 0..1, its down + kind]
var _paints := {}                     # the materials that were told where to read
var _knows := {}                      # a shader -> does it draw wounds?
var _changed := false


func _ready() -> void:
	super()
	texture = ImageTexture.create_from_image(_sheet)


## On or off, in the middle of a fight too.
func show_them(want: bool) -> void:
	_on = want
	set_process(want)
	for m: ShaderMaterial in _paints:
		m.set_shader_parameter(&"st_wounds", texture if want else null)
	_show_yours()
	if want:
		_meet_all()


## None of it left: a new try.
func clean() -> void:
	for r in _rows:
		for w in r.worn:
			_tell(w.get_ref() as GeometryInstance3D, Vector2.ZERO)
	_rows.clear()
	_of.clear()
	_running.clear()
	for m: ShaderMaterial in _paints:
		LetGo.later(m)
	_paints.clear()   # (the next place has others)
	_sheet.fill(Color(0, 0, 0, 0))
	_changed = true
	_wash()


func _process(delta: float) -> void:
	for i in range(_running.size() - 1, -1, -1):
		var d: Array = _running[i]
		d[2] = minf(d[2] + delta / RUN_TIME, 1.0)
		var how: Color = d[3]
		_sheet.set_pixel(FIRST + 3 + d[1] * EACH, (d[0] as Row).at, Color(how.r, how.g, how.b, how.a + (1.0 - pow(1.0 - d[2], 2.5)) * 0.999))   # (slower and slower)
		_changed = true
		if d[2] >= 1.0:
			_running.remove_at(i)
	if _changed:
		_changed = false
		texture.update(_sheet)


## How many wounds there are on this piece, or on all there is (tests).
func many(on: GeometryInstance3D = null) -> int:
	if on != null:
		return (_of[on.get_instance_id()] as Row).many if _of.has(on.get_instance_id()) else 0
	return _rows.reduce(func(n: int, r: Row) -> int: return n + r.many, 0)


# ---------------------------------------------------------------- a hit

func _how_much() -> float:
	return Look.comic.comic_blood_amount


func _gash(f: Fighter, at: Vector3, cut: BladeCut, way: Vector3, strong: float, scratch: bool) -> void:
	var lies := _lies(at, cut, way, strong, scratch)
	var wide := 0.016 if scratch else 0.024 + 0.012 * clampf(strong, 0.35, 1.6)
	for g in _pieces_of(f):
		var back := g.global_transform.affine_inverse()
		var room := g.get_aabb()
		var through := false
		for i in 7:
			for deep: float in DEEP:
				through = through or room.has_point(back * (lies[0] + lies[1] * (i / 3.0 - 1.0) * 0.85 + lies[2] * deep))
		if through:
			_mark(f, g, back, lies[0], lies[1], lies[2], wide, 4.0 if scratch else 0.0)


func _hole(f: Fighter, at: Vector3, way: Vector3, big: float, scratch: bool, fist: bool) -> void:
	var nearest: GeometryInstance3D
	var least := INF
	for g in _pieces_of(f):   # (the one it's in, or next to)
		var back := g.global_transform.affine_inverse()
		var room := g.get_aabb()
		var spot := back * (at + way * 0.04)
		var off := spot.distance_to(spot.clamp(room.position, room.end)) / back.basis.x.length()
		off += 0.02 * room.get_center().distance_to(spot) / maxf(room.size.length(), 0.01)
		if off < least:
			least = off
			nearest = g
	if nearest != null and least < 0.35:
		var across := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		_mark(f, nearest, nearest.global_transform.affine_inverse(), at, across * 0.01, way, (0.10 if scratch else 0.15) if fist else maxf(big, 0.9) * A_PIXEL * 1.5, 6.0 if fist else 2.0, scratch)


func _burst(at: Vector3, hard: float, color: Color) -> void:
	if Look.comic.comic_punch_splash > 0.0:
		BloodSplash.burst(at, 1.25 * Look.comic.comic_punch_splash * sqrt(clampf(hard, 0.3, 3.0)), color)


func _spray(at: Vector3, along: Vector3, hard: float, color: Color) -> void:
	if Look.comic.comic_cut_spray > 0.0:
		BloodSplash.spray(at, along, 2.8 * Look.comic.comic_cut_spray * sqrt(clampf(hard, 0.2, 3.0)), color)


# What it's made of now that shows wounds.
func _pieces_of(f: Fighter) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree() and _paint_of(m) != null:
			out.append(m)
	return out


# What it wears, if that draws wounds.
func _paint_of(m: MeshInstance3D) -> ShaderMaterial:
	if m.mesh.get_surface_count() == 0:
		return null
	var s := m.get_active_material(0) as ShaderMaterial
	if s == null or s.shader == null:
		return null
	if not _knows.has(s.shader):
		_knows[s.shader] = s.shader.code.contains(KNOWS)
	return s if _knows[s.shader] else null


# One more on this piece. All given in the world; `back` takes it into the piece's own space.
func _mark(f: Fighter, g: GeometryInstance3D, back: Transform3D, mid: Vector3, half: Vector3, into: Vector3, wide: float, kind: float, dry := false) -> void:
	var r := _row_for(g)
	_told(r, f.def.wounds)
	var big := back.basis.x.length()   # (it can be drawn bigger than it was made)
	mid = back * mid
	half = back.basis * half
	var which := r.many
	if which < MOST:
		r.many += 1
		r.mids.append(mid)
	else:
		which = 0
		for i in MOST:
			if r.mids[i].distance_squared_to(mid) < r.mids[which].distance_squared_to(mid):
				which = i
		r.mids[which] = mid
	for i in range(_running.size() - 1, -1, -1):
		if _running[i][0] == r and _running[i][1] == which:
			_running.remove_at(i)
	var x := FIRST + which * EACH
	into = (back.basis * into).normalized()
	var down := (back.basis * Vector3.DOWN).normalized()
	down = down - into * down.dot(into)   # (seen the way it was hit; from right above it runs any way)
	down = down.normalized() if down.length() > 0.2 else into.cross(half).normalized()
	_sheet.set_pixel(x, r.at, Color(mid.x, mid.y, mid.z, half.length() + 0.5 * big))
	_sheet.set_pixel(x + 1, r.at, Color(half.x, half.y, half.z, wide * big))
	_sheet.set_pixel(x + 2, r.at, Color(into.x, into.y, into.z, _dice.randf_range(1.0, 60.0)))
	_sheet.set_pixel(x + 3, r.at, Color(down.x, down.y, down.z, kind))
	_changed = true
	if not dry:
		_running.append([r, which, 0.0, Color(down.x, down.y, down.z, kind)])
	for w in r.worn:
		_tell(w.get_ref() as GeometryInstance3D, Vector2(r.at, r.many))


func _row_for(g: GeometryInstance3D) -> Row:
	var id := g.get_instance_id()
	var paint := _paint_of(g as MeshInstance3D)
	if not _paints.has(paint):
		_paints[paint] = true
		paint.set_shader_parameter(&"st_wounds", texture)
	if _of.has(id) and (_of[id] as Row).on == paint:
		return _of[id]
	forget(g)
	var r := Row.new()
	r.at = _free_row()
	r.on = paint
	r.worn.append(weakref(g))
	_rows.append(r)
	_of[id] = r
	return r


# What its wounds look like inside, and the colour of its blood (each time anew: it can be tuned in the Lab).
func _told(r: Row, look: WoundLook) -> void:
	var inside := look.inside.srgb_to_linear()
	_sheet.set_pixel(0, r.at, Color(inside.r, inside.g, inside.b, 1.0 if look.blood > 0.0 else 0.0))
	var is_ := look.color.srgb_to_linear()
	_sheet.set_pixel(1, r.at, Color(is_.r, is_.g, is_.b, 1.0))


func _free_row() -> int:
	if _rows.size() < ROWS:
		var taken := {}
		for r in _rows:
			taken[r.at] = true
		for i in ROWS:
			if not taken.has(i):
				return i
	var old := _rows[0]
	for r in _rows:
		if not r.is_worn():
			old = r
			break
	_drop(old)
	return old.at


func _drop(r: Row) -> void:
	_rows.erase(r)
	for w in r.worn:
		var g := w.get_ref() as GeometryInstance3D
		if g != null:
			_of.erase(g.get_instance_id())
			_tell(g, Vector2.ZERO)
	_running = _running.filter(func(d: Array) -> bool: return d[0] != r)


static func _tell(g: GeometryInstance3D, hurt: Vector2) -> void:
	if g != null:
		g.set_instance_shader_parameter(&"hurt", hurt)


# ---------------------------------------------------------------- what becomes of it

## `m` was made like `from` or cut out of it: its wounds are on it too.
func part_of(m: GeometryInstance3D, from: GeometryInstance3D) -> void:
	var r: Row = _of.get(from.get_instance_id())
	if r == null:
		return
	r.worn.append(weakref(m))
	_of[m.get_instance_id()] = r
	_tell(m, Vector2(r.at, r.many))


## It wears `paint` now: if that's another than when it was hurt (its hide came off), what's under it is whole.
func wears(g: GeometryInstance3D, paint: Material) -> void:
	var r: Row = _of.get(g.get_instance_id())
	if r != null and r.on != paint:
		forget(g)


## No wounds on this one any more.
func forget(g: GeometryInstance3D) -> void:
	var r: Row = _of.get(g.get_instance_id())
	if r == null:
		return
	_of.erase(g.get_instance_id())
	r.worn = r.worn.filter(func(w: WeakRef) -> bool: return w.get_ref() != null and w.get_ref() != g)
	_tell(g, Vector2.ZERO)
	if r.worn.is_empty():
		_drop(r)


# ---------------------------------------------------------------- your sword and you

func _show_yours() -> void:
	var all := Look.comic.pieces.yours()   # (made anew each time it's asked for: once is enough, this runs with every hit)
	for key: String in all:
		show_on(key, all[key])


## How bloody this piece of yours is now ("sword/blade", "player/hand_fist_l"...), told to what it's drawn with.
func show_on(key: String, m: ShaderMaterial) -> void:
	var on := key.get_slice("/", 0)
	if m == null or on not in ["sword", "player"]:
		return
	var side := key.right(1) if key.contains("hand_") or key.contains("arm_") else ""
	var much: float = sword if on == "sword" else hands[side] if side != "" else you
	m.set_shader_parameter(&"st_spread", (ON_BLADE if key.ends_with("/blade") else ON_HILT) if on == "sword" else ON_HAND if side != "" else ON_BODY)
	m.set_shader_parameter(&"st_bloody", much if _on else 0.0)
	var is_: Color = colors.get("sword" if on == "sword" else side if side != "" else "you", Color.BLACK)
	m.set_shader_parameter(&"st_whose", Vector3(is_.r, is_.g, is_.b))
