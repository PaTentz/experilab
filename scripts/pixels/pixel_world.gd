class_name PixelWorld
extends RefCounted
## What's in the world in the pixel look: puts the painted materials (PaintedSet) on what wears their own ones, and gives plain materials,
## ribbons of light and decals their pixels. It remembers all it changes and puts it back.

const RIBBONS := {BaseMaterial3D.BLEND_MODE_MIX: preload("res://assets/shaders/painted/ribbon_mix.gdshader"), BaseMaterial3D.BLEND_MODE_ADD: preload("res://assets/shaders/painted/ribbon_add.gdshader")}
const GRAIN := 32          ## a plain colour gets a few shades of it, in a picture this big...
const GRAIN_ACROSS := 20.0 ## ...with this many of its pixels across the whole thing (a lump of the floor as coarse as the floor)
const GRAIN_LEAST := 14.0  ## ...but no fewer a metre than this
const GRAIN_MOST := 90.0   ## ...and no more
const PICTURE := 32        ## a picture on a plain material: this many pixels across at most...
const STAIN := 40          ## ...and one laid on the floor


# One piece of a painted body.
class Body:
	var piece: WeakRef
	var feel: WeakRef      ## its fighter's FighterFeel (null: nobody's, it never burns)
	var calm := -1.0       ## what its shader was told last
	var red := -1.0
	var colour := Vector3.ZERO


var sets: Array[PaintedSet] = [null]   ## what's painted now
var copies := {}           ## a material made out of another -> that one
var _looks := {}           # its own material -> {on which shape (null: any other): the painted one}
var _own_of := {}          # the painted one -> its own
var _worn := {}            # who wears one (its id) -> [weakref, {which surface (-1: all of it): [its own, the painted one]}]
var _plain := {}           # a plain material (its id) -> [weakref, {property: [its own, in pixels]}]
var _puffs := {}           # a soft picture made of a gradient (its id) -> [weakref, its own size]
var _small := {}           # a picture -> the same in a few big pixels
var _decals := {}          # a decal (its id) -> [weakref, {property: [its own, in pixels]}]
var _ribbon := {}          # how it's laid on -> the material
var _grain: ImageTexture
var _bodies := {}          # who can burn red, in body.gdshaderinc's materials (its id) -> Body
var _on := false


## These are painted now.
func learn(what: Array[PaintedSet]) -> void:
	if what == sets:
		return
	sets = what
	for look: Material in _own_of:
		LetGo.later(look)
	_looks.clear()
	_own_of.clear()
	_worn.clear()
	for s in sets:
		for t in s.things:
			if not _looks.has(t.own):
				_looks[t.own] = {}
			_looks[t.own][t.on_shape] = t.look
			_own_of[t.look] = t.own
	for t: Texture2D in Blood.POOLS + Blood.SPLASHES + [FloorBreak.PICTURES[0][0], FloorBreak.PICTURES[0][2], FloorBreak.PICTURES[1][0], FloorBreak.PICTURES[1][2]]:
		_in_pixels(t, STAIN)   # (made now, not in the fight as the first one is laid down)


func own_of(m: Material) -> Material:
	return _own_of.get(m, m)


## What `own` is painted as on that shape (itself: nothing is painted for it).
func painted(own: Material, shape: Mesh) -> Material:
	var by: Dictionary = _looks.get(copies.get(own, own), {})
	return by.get(shape, by.get(null, own))


## It got another shape and wears its own material: painted as `shape` is.
func paint_as(m: MeshInstance3D, shape: Mesh) -> void:
	for i in m.get_surface_override_material_count():
		var own := m.get_surface_override_material(i)
		var look := painted(own, shape)
		if look != own:
			_note(m, i, own, look)
			if _on:
				_put(m, i, look)


## `m` was made like `from`, or cut out of it, while the look is off: it wears what that one would.
func part_of(m: MeshInstance3D, from: MeshInstance3D, of: Array) -> void:
	var known: Dictionary = _worn.get(from.get_instance_id(), [null, {}])[1]
	for i: int in [-1] if from.material_override != null else range(m.mesh.get_surface_count()):
		var was: int = i if i < 0 or of.is_empty() else of[i]
		var own := from.material_override if i < 0 else from.get_active_material(was)
		var look := painted(own, from.mesh)
		if known.has(was) and known[was][0] == _worn_at(from, was):   # (it was painted already: with its wounds)
			look = known[was][1]
		if look != own:
			_note(m, i, _worn_at(m, i), look)


## `m` wears this from now on: a copy of the painted material it has (Wounds).
func wears(m: MeshInstance3D, i: int, copy: ShaderMaterial) -> void:
	_own_of[copy] = own_of(_worn_at(m, i))
	_wear(m, i, _worn[m.get_instance_id()][1][i][0], copy)


## Nobody wears this copy any more.
func forget(copy: ShaderMaterial) -> void:
	LetGo.later(copy)
	_own_of.erase(copy)


func show_all(root: Node, want: bool) -> void:
	_on = want
	for id: int in _worn.keys():
		var m := (_worn[id][0] as WeakRef).get_ref() as GeometryInstance3D
		if m == null:
			_worn.erase(id)
			continue
		for i: int in _worn[id][1]:
			var pair: Array = _worn[id][1][i]
			if _worn_at(m, i) == pair[0 if want else 1]:   # (it may wear something else by now)
				_put(m, i, pair[1 if want else 0])
	for list: Dictionary in [_plain, _decals]:
		for id: int in list.keys():
			var o: Object = (list[id][0] as WeakRef).get_ref()
			if o == null:
				list.erase(id)
				continue
			for p: StringName in list[id][1]:
				o.set(p, list[id][1][p][1 if want else 0])
	for id: int in _puffs.keys():
		var t := (_puffs[id][0] as WeakRef).get_ref() as GradientTexture2D
		if t == null:
			_puffs.erase(id)
			continue
		var full: Vector2i = _puffs[id][1]
		t.width = 8 if want else full.x
		t.height = 8 if want else full.y
	if want:
		for kind: String in ["GeometryInstance3D", "Decal"]:
			for n: Node in root.find_children("*", kind, true, false):
				fit(n)


## Something in the world, now or just come.
func fit(n: Node) -> void:
	if not _on or n is EdgeLight or n.get_parent() is ParryGlint:   # ("parry now" is the same smooth white light everywhere)
		return
	if n is Decal:
		_fit_decal(n as Decal)
		return
	var m := n as MeshInstance3D
	if m != null and m.mesh is ImmediateMesh and _is_ribbon(m.material_override as StandardMaterial3D):
		var own := m.material_override as StandardMaterial3D
		_wear(m, -1, own, _ribbon_like(own))
		return
	if m != null and m.mesh != null:
		_paint(m)
	var g := n as GeometryInstance3D
	if g != null:
		var mesh := _mesh_of(g)
		var across := mesh.get_aabb().get_longest_axis_size() if mesh != null else 1.0
		for what: Material in _made_of(g, mesh):
			if what is StandardMaterial3D:
				_fit_plain(what as StandardMaterial3D, across)


# ---------------------------------------------------------------- painted

func _paint(m: MeshInstance3D) -> void:
	if m.material_override != null:
		_paint_one(m, -1, m.material_override)
		return
	for i in m.get_surface_override_material_count():
		_paint_one(m, i, m.get_active_material(i))


func _paint_one(m: MeshInstance3D, i: int, now: Material) -> void:
	if _own_of.has(now):
		var known: Dictionary = _worn.get(m.get_instance_id(), [null, {}])[1]
		if not known.has(i) or known[i][1] != now:   # (a half of him, cut in two: it was made of the painted one)
			_note(m, i, _own_of[now], now)
		return
	var look := painted(now, m.mesh)
	if look != now:
		_wear(m, i, now if i < 0 else m.get_surface_override_material(i), look)


func _wear(m: MeshInstance3D, i: int, own: Material, look: Material) -> void:
	_note(m, i, own, look)
	_put(m, i, look)


func _note(m: MeshInstance3D, i: int, own: Material, look: Material) -> void:
	var id := m.get_instance_id()
	if not _worn.has(id):
		if _worn.size() > 600:   # (sparks and strips long gone)
			_forget(_worn)
		_worn[id] = [weakref(m), {}]
	_worn[id][1][i] = [own, look]
	if not _bodies.has(id) and (look as ShaderMaterial).get_shader_parameter(&"middle") != null:
		var b := Body.new()
		b.piece = weakref(m)
		var who: Node = m
		while who != null and not who is Fighter:
			who = who.get_parent()
		if who != null and (who as Fighter).feel != null:
			b.feel = weakref((who as Fighter).feel)
		_bodies[id] = b


static func _put(m: GeometryInstance3D, i: int, what: Material) -> void:
	if i < 0:
		m.material_override = what
	elif i < (m as MeshInstance3D).get_surface_override_material_count():
		(m as MeshInstance3D).set_surface_override_material(i, what)


static func _worn_at(m: GeometryInstance3D, i: int) -> Material:
	if i < 0:
		return m.material_override
	return (m as MeshInstance3D).get_surface_override_material(i) if i < (m as MeshInstance3D).get_surface_override_material_count() else null


static func _forget(list: Dictionary) -> void:
	for id: int in list.keys():
		if (list[id][0] as WeakRef).get_ref() == null:
			list.erase(id)


## Is this a piece of a painted body?
func is_body(m: MeshInstance3D) -> bool:
	return _bodies.has(m.get_instance_id())


## Who burns red (winding up what you can only dodge), as strongly as FighterFeel says. `in_drawing`: in its own drawing. Not: a plain red light lies over it,
## and its own colours go down under that, or a pale body would come out pink.
func each_frame(in_drawing: bool) -> void:
	var colour := AttackColors.painted_colour()
	for id: int in _bodies.keys():
		var b: Body = _bodies[id]
		var m := b.piece.get_ref() as MeshInstance3D
		if m == null:
			_bodies.erase(id)
			continue
		var over := m.material_overlay as StandardMaterial3D
		var c := over.albedo_color if over != null else Color.BLACK
		var calm := 1.0 - 0.84 * clampf(c.a * 2.2, 0.0, 1.0) if AttackColors.is_red(c) else 1.0
		if b.calm != calm:
			b.calm = calm
			m.set_instance_shader_parameter(&"calm", calm)
		var feel := b.feel.get_ref() as FighterFeel if in_drawing and b.feel != null else null
		var red := AttackColors.painted_red(feel.burn_now()) if feel != null else 0.0
		if b.red != red:
			b.red = red
			m.set_instance_shader_parameter(&"red", red)
		if b.colour != colour:
			b.colour = colour
			m.set_instance_shader_parameter(&"red_colour", colour)


# ---------------------------------------------------------------- plain materials

static func _is_ribbon(m: StandardMaterial3D) -> bool:
	return m != null and m.vertex_color_use_as_albedo and m.albedo_texture == null


func _ribbon_like(m: StandardMaterial3D) -> ShaderMaterial:
	var how := m.blend_mode if RIBBONS.has(m.blend_mode) else BaseMaterial3D.BLEND_MODE_MIX
	if not _ribbon.has(how):
		_ribbon[how] = ShaderMaterial.new()
		(_ribbon[how] as ShaderMaterial).shader = RIBBONS[how]
	return _ribbon[how]


static func _mesh_of(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D:
		return (g as MeshInstance3D).mesh
	if g is GPUParticles3D:
		return (g as GPUParticles3D).draw_pass_1
	if g is CPUParticles3D:
		return (g as CPUParticles3D).mesh
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		return (g as MultiMeshInstance3D).multimesh.mesh
	return null


static func _made_of(g: GeometryInstance3D, mesh: Mesh) -> Array[Material]:
	var out: Array[Material] = []
	if g.material_override != null:
		out.append(g.material_override)
	elif g is MeshInstance3D:
		for i in (g as MeshInstance3D).get_surface_override_material_count():
			out.append((g as MeshInstance3D).get_active_material(i))
	elif mesh != null and mesh.get_surface_count() > 0:
		out.append(mesh.surface_get_material(0))
	return out


# `across`: how long what it's on is, metres.
func _fit_plain(m: StandardMaterial3D, across: float) -> void:
	var id := m.get_instance_id()
	if _plain.has(id):
		return
	if _plain.size() > 400:
		_forget(_plain)
	var to := {&"texture_filter": BaseMaterial3D.TEXTURE_FILTER_NEAREST}
	var t := m.albedo_texture
	if t is GradientTexture2D:
		_fit_puff(t as GradientTexture2D)
	elif t != null:
		to[&"albedo_texture"] = _in_pixels(t, PICTURE)
	elif m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:   # one plain colour: a few shades of it
		if _grain == null:
			_grain = _make_grain()
		to[&"albedo_texture"] = _grain
		to[&"texture_filter"] = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		to[&"normal_enabled"] = false
		to[&"roughness_texture"] = null
		to[&"uv1_triplanar"] = true
		to[&"uv1_world_triplanar"] = false
		to[&"uv1_triplanar_sharpness"] = 60.0
		to[&"uv1_scale"] = Vector3.ONE * clampf(GRAIN_ACROSS / maxf(across, 0.01), GRAIN_LEAST, GRAIN_MOST) / GRAIN
		if m.emission_enabled and m.emission_texture == null:
			to[&"emission_texture"] = _grain
			to[&"emission_operator"] = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_plain[id] = [weakref(m), _change(m, to)]


func _fit_puff(t: GradientTexture2D) -> void:
	if _puffs.has(t.get_instance_id()):
		return
	_puffs[t.get_instance_id()] = [weakref(t), Vector2i(t.width, t.height)]
	t.width = 8
	t.height = 8


func _change(o: Object, to: Dictionary) -> Dictionary:
	var was := {}
	for p: StringName in to:
		was[p] = [o.get(p), to[p]]
		o.set(p, to[p])
	return was


static func _make_grain() -> ImageTexture:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var im := Image.create(GRAIN, GRAIN, true, Image.FORMAT_RGB8)
	for y in GRAIN:
		for x in GRAIN:
			var v: float = [0.62, 0.76, 0.87, 0.93, 1.0, 1.0][dice.randi() % 6]
			im.set_pixel(x, y, Color(v, v, v))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# The same picture, `most` pixels across at most. One drawn in pixels already lies in a folder "pixels" beside its own (the cracks: tools/floor_cracks.gd).
func _in_pixels(t: Texture2D, most: int) -> Texture2D:
	if not _small.has(t):
		var drawn := t.resource_path.get_base_dir() + "/pixels/" + t.resource_path.get_file()
		_small[t] = BackgroundReader.here(drawn) if t.resource_path != "" and ResourceLoader.exists(drawn) else _smaller(t, most)
	return _small[t]


static func _smaller(t: Texture2D, most: int) -> Texture2D:
	var im := t.get_image() if maxi(t.get_width(), t.get_height()) > most else null
	if im == null:
		return t
	im = im.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	var by := float(most) / maxi(im.get_width(), im.get_height())
	im.resize(maxi(roundi(im.get_width() * by), 1), maxi(roundi(im.get_height() * by), 1), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(im)


func _fit_decal(d: Decal) -> void:
	var id := d.get_instance_id()
	if _decals.has(id):
		return
	if _decals.size() > 200:
		_forget(_decals)
	var to := {}
	for p: StringName in [&"texture_albedo", &"texture_normal", &"texture_orm", &"texture_emission"]:
		var t: Texture2D = d.get(p)
		if t != null:
			to[p] = null if p == &"texture_normal" else _in_pixels(t, STAIN)   # (flat: no smooth dents)
	_decals[id] = [weakref(d), _change(d, to)]
