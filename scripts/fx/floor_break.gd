class_name FloorBreak
extends Decal
## A spot of broken floor (Fx.break_floor): the cracks, laid on whatever the floor is (edges, ramps and steps too),
## shooting out, cooling down and fading away. The pictures: tools/floor_cracks.gd.

const PICTURES := [
	[preload("res://assets/textures/floor_cracks/dark_1.res"), preload("res://assets/textures/floor_cracks/lean_1.res"), preload("res://assets/textures/floor_cracks/glow_1.res")],
	[preload("res://assets/textures/floor_cracks/dark_2.res"), preload("res://assets/textures/floor_cracks/lean_2.res"), preload("res://assets/textures/floor_cracks/glow_2.res")],
]
const STONE := Color(0.34, 0.32, 0.31)   ## a floor whose colour can't be told
const DEEP := 0.8   ## metres up and down it reaches (over a small step, not up a wall)

var reach := 0.0   ## how far from its middle it goes, in metres

static var _tones := {}   ## a material -> its colour (kept, restarts too: reading it off its picture takes a moment)
static var _lump: ArrayMesh


static func make(look: FloorBreakLook, radius: float, hot: Color) -> FloorBreak:
	var d := FloorBreak.new()
	var p: Array = PICTURES.pick_random()
	d.texture_albedo = p[0]
	d.texture_normal = p[1]
	d.texture_emission = p[2]
	d.reach = radius
	d.normal_fade = 0.5   # (not smeared down the side of an edge)
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = Layers.WORLD
	d.modulate = Color(hot.r, hot.g, hot.b, look.opacity)   # (the cracks themselves are black: only their glow takes it)
	d.emission_energy = look.glow
	d.size = Vector3(radius * 2.0, DEEP, radius * 2.0)
	return d


## Laid down and on the tree: out it goes, then it cools, and fades away.
func go(look: FloorBreakLook) -> void:
	if look.grow_time > 0.0:
		var full := size
		size = Vector3(full.x * 0.25, full.y, full.z * 0.25)
		create_tween().tween_property(self, "size", full, look.grow_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if look.glow > 0.0:
		create_tween().tween_property(self, "emission_energy", 0.0, look.glow_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	tw.tween_interval(look.grow_time + look.stay)
	tw.tween_property(self, "modulate:a", 0.0, look.fade_out)
	tw.tween_callback(queue_free)


## The colours of everything `level` is built of, worked out now (Level, as it's built): not in the fight, as it first breaks.
static func learn(level: Level) -> void:
	var mats := {}   # (each once: hundreds of parts share a few)
	for p: Dictionary in level.parts:
		mats[p["mat"]] = true
	for mat: Material in mats:
		tone_of(mat)
		if _picture_missing(mat):
			_learn_later(mat as BaseMaterial3D)


# Grass, stone and hedge get their picture from noise, which Godot makes on a thread after the file is loaded.
static func _learn_later(mat: BaseMaterial3D) -> void:
	await mat.albedo_texture.changed
	tone_of(mat)


static func _picture_missing(mat: Material) -> bool:
	var picture := (mat as BaseMaterial3D).albedo_texture as NoiseTexture2D if mat is BaseMaterial3D else null
	return picture != null and picture.get_image() == null


## The floor's own colour at `at` (what a ray down hit), so the pieces that fly up look like pieces of it.
static func tone_at(body: Object, at: Vector3) -> Color:
	var mat: Material = null
	var node := body as Node
	if node == null:
		return STONE
	var level := node.get_parent() as Level
	if level != null:
		for i in range(level.parts.size() - 1, -1, -1):   # (the last one built is over the others)
			var p: Dictionary = level.parts[i]
			var local: Vector3 = (level.global_transform * (p["xf"] as Transform3D)).affine_inverse() * at
			var half: Vector3 = (p["size"] as Vector3) * 0.5 + Vector3.ONE * 0.03
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				mat = p["mat"]
				break
	if mat == null:
		var least := INF
		var near: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
		if node.get_parent() is MeshInstance3D:
			near.append(node.get_parent())
		elif node.get_parent() != null:
			near.append_array(node.get_parent().get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D))
		for m: MeshInstance3D in near:
			if m.mesh == null or not m.is_visible_in_tree():
				continue
			var box := (m.global_transform * m.get_aabb()).grow(0.1)
			if box.has_point(at) and box.get_volume() < least:
				least = box.get_volume()
				mat = m.material_override if m.material_override != null else m.get_active_material(0)
	return tone_of(mat)


## A material's colour, its picture's too. Kept once it's known (a noise picture still being made: asked again next time).
static func tone_of(mat: Material) -> Color:
	mat = PixelLook.own(mat)
	if mat == null:
		return STONE
	if _tones.has(mat):
		return _tones[mat]
	var tone := STONE
	if mat is BaseMaterial3D:
		tone = (mat as BaseMaterial3D).albedo_color
		var tex := (mat as BaseMaterial3D).albedo_texture
		var img := tex.get_image() if tex != null else null
		if img != null and not img.is_empty():
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
			tone *= img.get_pixel(0, 0)
	elif mat is ShaderMaterial:
		var seen: Array[Color] = []
		for k: String in ["colour_a", "colour_b", "albedo", "color", "base"]:
			var v: Variant = (mat as ShaderMaterial).get_shader_parameter(k)
			if v is Color:
				seen.append(v)
		if not seen.is_empty():   # (its picture darkens it some more)
			tone = Color.BLACK
			for c in seen:
				tone += c / seen.size()
			tone = tone.darkened(0.35)
	tone.a = 1.0
	if not _picture_missing(mat):
		_tones[mat] = tone
	return tone


## The colours of pieces broken off something of this `tone`.
static func shades(tone: Color) -> Array[Color]:
	return [tone, tone.darkened(0.3), tone.darkened(0.55)]


## A rough lump of stone, about 1 m across, for whatever throws pieces (one mesh, shared: don't change it).
static func lump() -> ArrayMesh:
	if _lump == null:
		_lump = _make_lump()
	return _lump


# Flat faces, so the light catches every one.
static func _make_lump() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var top := PackedVector3Array()
	var low := PackedVector3Array()
	var n := 6
	for i in n:
		var a := (i + rng.randf_range(-0.3, 0.3)) * TAU / n
		var r := rng.randf_range(0.38, 0.62)
		top.append(Vector3(cos(a) * r, rng.randf_range(0.16, 0.22), sin(a) * r))
		var r2 := r * rng.randf_range(0.45, 0.85)
		low.append(Vector3(cos(a + 0.2) * r2, rng.randf_range(-0.34, -0.12), sin(a + 0.2) * r2))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in n:
		var j := (i + 1) % n
		for v: Vector3 in [Vector3(0, 0.2, 0), top[i], top[j], top[i], low[i], top[j], top[j], low[i], low[j], Vector3(0, -0.3, 0), low[j], low[i]]:
			st.set_color(Color.WHITE)
			st.add_vertex(v)
	st.generate_normals()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.95
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := st.commit()
	m.surface_set_material(0, skin)
	return m
