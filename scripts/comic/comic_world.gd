class_name ComicWorld
extends RefCounted
## What the comic makes of everything that isn't drawn by hand (ComicLook). Two ways:
##   a shader of the game   its text is swapped for the comic's version of it (assets/shaders/comic/world/, written by tools/comic/writer): whatever wears it changes at once
##   a plain material       a shader material stands in for it (…/world/plain/, in VERTIGO …/world/city_plain/ with the strokes of a pen). Only the renderer knows: the node keeps its own
##                          material, so whatever asks for it or colours it goes on as always
## It also remembers every property ComicPieces and ComicEffects change (soft()) and puts it back.

const SHADERS := "res://assets/shaders/"
const OURS := "res://assets/shaders/comic/"
const WORLD := OURS + "world/"
const SHEETS := "res://assets/textures/comic/places/"   ## the strokes of a pen, for the city
const WRITER := "res://tools/comic/writer/writer.gd"    ## (not in an exported game: there they are as they were)
const EARLY: Array[String] = ["sky", "flying_cut", "soft_glow", "blood_mark", "blood_drop", "cut_face"]   ## the sky is on no node; the others get theirs after they came
## VERTIGO's plain materials that have strokes on them, by their name: which sheet.
const STROKES := {"grass": "park_grass", "hedge": "park_leaf", "leaves_1": "park_leaf", "leaves_2": "park_leaf", "leaves_3": "park_leaf", "leaves_4": "park_leaf", "bark": "city_wood", "wood": "city_wood", "white_wood": "city_wood",
	"path": "city_stone", "stone": "city_stone", "iron": "city_iron", "bronze": "city_iron", "roof_red": "city_wood", "tower_wood": "city_wood", "basket": "city_wood"}
const MANY := 3000
const TOLD := "instance uniform float st_kind"   ## in a shader that wants to know whose the thing is
const INKS := "\nuniform float line = 1.0;"     ## ...and in one that draws its own black line (it's see-through: the last pass draws none round it)
const STAYS := &"stays"     ## (metadata of a material without a file: its colour never changes, there's no need to look every frame)
const WHOSE := &"whose"     ## (metadata of a node: it says itself whose it is, a number of Whose. You from behind, the park's old people)
const AHEAD_LOOKS := 20     ## how many shaders it looks for in a frame while you play
const AHEAD_BLACK := 25000  ## microseconds a frame for them while it's black
enum Whose { PLACE, YOURS, ENEMY, FLIES }   ## for the black line round it (assets/shaders/comic/kind.gdshaderinc)
const SMOOTH := 0.0   ## how soft the sun's shadows are in VERTIGO: their soft edge is grain, pixel by pixel, and drawn flat that's a cloud of dots

static var lights := {}   ## the ids of every light it came by (some of them may be gone: SeeThroughLights clears those out)

var pieces: ComicPieces
var effects: ComicEffects
var city := false      ## it's VERTIGO
var _own := {}         # Shader -> [the game's text, the comic's] (kept: read again from its file it would be the game's)
var _worn := {}        # the shaders that wear the comic's text now
var _flat := {}        # a plain material's id -> [a weakref to it, what stands in for it here, ... for each Whose, ... for what's in your hands]
var _stood := []       # [a weakref to the node, which surface (-1: all of it), what stands in]
var _soft := []        # [a weakref to it, the property, what it was, what it is now]
var _living := []      # plain materials made while you play: they may change their colour. [a weakref, what stands in, colour, glow]
var _feels: Array[WeakRef] = []
var _seen := {}        # the ids of the nodes that are done
var _sheets := {}
var _asks := {}        # Shader -> does it want to know whose the thing is (1), does it draw its own line (2)
var _to_come := PackedStringArray()   # the game's shaders that have a comic text and don't wear it yet: some of them are read much later. And what stands in for plain materials in VERTIGO
var _next := 0          # where in it to look on
var behind := false     ## black, before the next place: some shaders it brings still wait for their text (Transition waits too)
var _full := MANY       # so many changed properties, then it looks which of their things are gone
static var _fresh := false
static var _plain := {}   # what stands in for plain materials, by its file: kept (let go of, each was worked out anew whenever you came back to VERTIGO, 2 ms apiece)


# ---------------------------------------------------------------- on and off

func put_on(root: Node) -> void:
	_freshen()
	for s in EARLY:
		dress(BackgroundReader.here(SHADERS + s + ".gdshader") as Shader)
	_to_come = _all_in(WORLD)
	fit_all(root)


func take_off(root: Node) -> void:
	for s: Shader in _worn:
		if _own[s][1] != "":
			s.code = _own[s][0]
			FighterFeel.other_paint(s)
	_worn.clear()
	for e: Array in _stood:
		var g := (e[0] as WeakRef).get_ref() as GeometryInstance3D
		if g != null:
			_give(g, e[1], null)
	_stood.clear()
	for id: int in _flat.keys():
		_no_stand_in(id)
	_living.clear()
	_soft.reverse()
	for e: Array in _soft:
		var o: Object = (e[0] as WeakRef).get_ref()
		var is_now: Variant = o.get(e[1]) if o != null else null
		if o != null and (is_same(is_now, e[3]) or is_now == null and e[3] == null):   # (else the game changed it meanwhile: his hide came off. That stays)
			o.set(e[1], e[2])
	_soft.clear()
	_seen.clear()
	pieces.leave(root)
	effects.leave()


## Everything there is now.
func fit_all(root: Node) -> void:
	_seen.clear()
	_feels.clear()
	for n in root.find_children("*", "", true, false):
		if is_ours(n):
			fit(n)


## What gets something from the comic.
static func is_ours(n: Node) -> bool:
	return n is GeometryInstance3D or n is Decal or n is Control or n is Light3D or n is FighterFeel


## This place is up, new or once more (`another`: it wasn't here before): what was in the last one is forgotten, and who came before it (you, the sun) is dressed for this one.
func new_place(another: bool) -> void:
	_forget_the_gone()
	pieces.new_place(another)
	effects.new_place()
	if not another:
		return
	var came_before := _seen.keys()
	_living.clear()
	_feels.clear()
	for id: int in _flat.keys():   # (the city's are others)
		_no_stand_in(id)
	_seen.clear()
	for id: int in came_before:
		var n := instance_from_id(id) as Node
		if n != null and n.is_inside_tree():
			fit(n)


## Changes this property while the comic is on.
func soft(o: Object, what: StringName, to: Variant) -> void:
	_soft.append([weakref(o), what, o.get(what), to])
	o.set(what, to)
	if _soft.size() > _full:
		_forget_the_gone()


# This property is what it was before the comic changed it.
func _give_back(o: Object, what: StringName) -> void:
	for i in range(_soft.size() - 1, -1, -1):
		if _soft[i][1] == what and (_soft[i][0] as WeakRef).get_ref() == o:
			o.set(what, _soft[i][2])
			_soft.remove_at(i)


# A long fight in one place: sparks, drops and pieces come and go by the thousand.
func _forget_the_gone() -> void:
	var there := func(e: Array) -> bool: return (e[0] as WeakRef).get_ref() != null
	_soft = _soft.filter(there)
	_stood = _stood.filter(there)
	for id: int in _flat.keys():
		if (_flat[id][0] as WeakRef).get_ref() == null:
			_no_stand_in(id)
	for id: int in _seen.keys():
		if not is_instance_id_valid(id):
			_seen.erase(id)
	_full = maxi(MANY, _soft.size() * 2)


# ---------------------------------------------------------------- one thing

## Something is there: it gets the comic too. `again`: it changed since.
func fit(n: Node, again := false) -> void:
	if _seen.has(n.get_instance_id()) and not again:
		return
	_seen[n.get_instance_id()] = true
	if n is Control or n is Decal:
		effects.fit_flat(n)
	elif n is FighterFeel:
		_feels.append(weakref(n))
	elif n is Light3D:
		(n as Light3D).layers |= Layers.SEEN_THROUGH   # (a camera has only the lights it sees itself: these fall on an enemy you see through too)
		lights[n.get_instance_id()] = true
		if n is DirectionalLight3D and city:
			soft(n, &"shadow_blur", SMOOTH)
		elif n is DirectionalLight3D:
			_give_back(n, &"shadow_blur")   # (it came before the place was known: out of the city)
	elif n is GeometryInstance3D:
		if not pieces.fit(n as GeometryInstance3D) and not effects.fit(n as GeometryInstance3D):
			_fit_plain(n as GeometryInstance3D)
		_tell_whose(n as GeometryInstance3D)


func _fit_plain(g: GeometryInstance3D) -> void:
	for m in made_of(g):
		if m is ShaderMaterial:
			dress((m as ShaderMaterial).shader)
	if g.material_override is StandardMaterial3D:
		_stand_in(g, -1, g.material_override as StandardMaterial3D)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null and g.material_override == null:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			var m := (g as MeshInstance3D).get_active_material(i)
			if m is StandardMaterial3D:
				_stand_in(g, i, m as StandardMaterial3D)
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and g.material_override == null:   # (a chain's links)
		var many := (g as MultiMeshInstance3D).multimesh.mesh
		if many != null and many.get_surface_count() == 1 and many.surface_get_material(0) is StandardMaterial3D:
			_stand_in(g, -1, many.surface_get_material(0) as StandardMaterial3D)
	elif _is_dust(g) and g.material_override == null:   # (sparks, drops: only what shines by itself)
		var each := made_of(g)
		if each.size() == 1 and each[0] is StandardMaterial3D and (each[0] as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			_stand_in(g, -1, each[0] as StandardMaterial3D)


# Its shader wants to know whose it is, or draws its own black line.
func _tell_whose(g: GeometryInstance3D) -> void:
	for m in made_of(g):
		var s := (m as ShaderMaterial).shader if m is ShaderMaterial else null
		if s == null:
			continue
		if not _asks.has(s):
			var text := s.code if s.resource_path.begins_with(OURS) else _text_for(s)
			_asks[s] = (1 if TOLD in text else 0) + (2 if INKS in text else 0)
		if _asks[s] == 0:
			continue
		var whose := whose_is(g)
		if _asks[s] & 1 and (whose != Whose.PLACE or g.has_meta(WHOSE)):   # (else what its shader says)
			g.set_instance_shader_parameter(&"st_kind", float(whose))
		if _asks[s] & 2:
			effects.inks(m as ShaderMaterial, whose)


## Whose is this? What it hangs on says so.
static func whose_is(n: Node) -> Whose:
	if _is_dust(n):
		return Whose.FLIES
	while n != null:
		if n.has_meta(WHOSE):
			return n.get_meta(WHOSE)
		if n is Projectile or n is EnemyThing or n is ShotField or n is BigMouthDrops:
			return Whose.FLIES
		if n is Fighter or n is DeadBody or n is DeadPiece or n is BurntBody or n is ThrownBody or n is DeepmouthRemains:
			return Whose.ENEMY
		if n is Player:
			return Whose.YOURS
		n = n.get_parent()
	return Whose.PLACE


static func _is_dust(n: Node) -> bool:
	return n is GPUParticles3D or n is CPUParticles3D


static func made_of(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	for m: Material in [g.material_override, g.material_overlay]:
		if m != null:
			out.append(m)
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	elif g is GPUParticles3D:
		mesh = (g as GPUParticles3D).draw_pass_1
	elif g is CPUParticles3D:
		mesh = (g as CPUParticles3D).mesh
	if mesh != null:
		for i in mesh.get_surface_count():
			var m := (g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else mesh.surface_get_material(i)
			if m != null:
				out.append(m)
	return out


# ---------------------------------------------------------------- the game's shaders

## This shader of the game wears the comic's text.
func dress(s: Shader) -> void:
	if s == null or _worn.has(s) or not s.resource_path.begins_with(SHADERS) or s.resource_path.begins_with(OURS):
		return
	_worn[s] = true
	var text := _text_for(s)
	if text != "":
		s.code = text
		FighterFeel.other_paint(s)
		_give_sheets(s)


# What the comic says instead of this shader of the game ("": nothing).
func _text_for(s: Shader) -> String:
	if s.resource_path.begins_with(WORLD):   # (it's the comic's own)
		return s.code
	if not _own.has(s):
		var path := WORLD + s.resource_path.trim_prefix(SHADERS)
		_own[s] = [s.code, FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""]
	return _own[s][1]


# The pictures it reads that no material of the game knows about ("// sheet: st_sheet = city_wall" at its top).
func _give_sheets(s: Shader) -> void:
	for p in _sheets_in(s.code):
		if not _sheets.has(p[1]):
			_sheets[p[1]] = BackgroundReader.here(SHEETS + p[1] + ".webp")
			BackgroundReader.forget(SHEETS + p[1] + ".webp")   # (it's kept here)
		s.set_default_texture_parameter(p[0], _sheets[p[1]])


static func _sheets_in(text: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for line in text.left(2000).split("\n"):
		if line.begins_with("// sheet: "):
			out.append(line.trim_prefix("// sheet: ").split(" = "))
	return out


# Are all of its pictures read? (The ones that aren't are asked for: read here and now, they'd wait for the whole place that's being read.)
func _has_its_sheets(s: Shader) -> bool:
	var has_all := true
	for p in _sheets_in(_text_for(s)):
		var path := SHEETS + p[1] + ".webp"
		if not _sheets.has(p[1]) and not ResourceLoader.has_cached(path):
			BackgroundReader.ask(path)
			has_all = false
	return has_all


# Played from the project: a shader of the game that was changed since is written again for the comic.
static func _freshen() -> void:
	if _fresh or not ResourceLoader.exists(WRITER):
		return
	_fresh = true
	var wrote: PackedStringArray = (BackgroundReader.here(WRITER) as GDScript).new().freshen()
	if not wrote.is_empty():
		print("Comic: written again from the game's shaders: ", ", ".join(wrote))


# ---------------------------------------------------------------- plain materials

func _stand_in(g: GeometryInstance3D, surface: int, m: StandardMaterial3D) -> void:
	var to := _in_flat_paint(m, whose_is(g), g.is_in_group(WeaponModel.IN_FRONT))
	if to != null:
		stands_for(g, to, surface)


## `m` stands in for what this wears (`surface` -1: for all of it): only the renderer knows.
func stands_for(g: GeometryInstance3D, m: ShaderMaterial, surface := -1) -> void:
	_give(g, surface, m)
	_stood.append([weakref(g), surface, m])


static func _give(g: GeometryInstance3D, surface: int, m: Material) -> void:
	if surface == -1:
		if m == null:
			m = g.material_override
		RenderingServer.instance_geometry_set_material_override(g.get_instance(), m.get_rid() if m != null else RID())
	else:
		var mesh := (g as MeshInstance3D).mesh
		if mesh == null or surface >= mesh.get_surface_count():
			return
		if m == null:
			m = (g as MeshInstance3D).get_surface_override_material(surface)
		RenderingServer.instance_set_surface_override_material(g.get_instance(), surface, m.get_rid() if m != null else RID())


# What stood in for this material isn't needed any more. (Only the renderer knew them: they were on no node.)
func _no_stand_in(id: int) -> void:
	for m: Variant in (_flat[id] as Array).slice(1):
		LetGo.later(m as Resource)
	_flat.erase(id)


# What stands in for a plain material here (null: it's light, or see-through: it stays as it is).
func _in_flat_paint(m: StandardMaterial3D, whose: Whose, in_hands: bool) -> ShaderMaterial:
	var id := m.get_instance_id()
	if not _flat.has(id) or (_flat[id][0] as WeakRef).get_ref() != m:
		_flat[id] = [weakref(m), null, null, null, null, null]
	var shines := m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	if shines and in_hands and whose == Whose.PLACE:
		whose = Whose.YOURS
	var k := 5 if in_hands and not shines else 1 + whose
	if _flat[id][k] == null:
		var name := m.resource_path.get_file().get_basename()
		if city and name == "water":   # (the pond: see-through, and the last pass would lose it)
			_flat[id][k] = BackgroundReader.here("res://assets/materials/comic/places/pond.tres")
		elif m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX \
				and (not shines or whose != Whose.PLACE and not m.no_depth_test and not m.grow and not m.fixed_size):   # (what shines stays as it is: it only has to say whose it is)
			_flat[id][k] = _made_like(m, name, whose, in_hands)
	return _flat[id][k]


func _plain_one(path: String) -> Shader:
	if not _plain.has(path):
		_plain[path] = BackgroundReader.here(path)
		_give_sheets(_plain[path])
	return _plain[path]


func _made_like(m: StandardMaterial3D, name: String, whose: Whose, in_hands: bool) -> ShaderMaterial:
	var cull: String = ["cull_back", "cull_front", "cull_disabled"][m.cull_mode]
	var to := ShaderMaterial.new()
	to.shader = _plain_one(WORLD + ("shines_plain/%s.gdshader" % cull if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else "yours_plain/%s.gdshader" % cull if in_hands else "city_plain/%s_%s.gdshader" % [STROKES.get(name, "bare"), cull] if city else "plain/%s.gdshader" % cull))
	to.set_shader_parameter(&"picture", m.albedo_texture)
	to.set_shader_parameter(&"uv_scale", m.uv1_scale)
	to.set_shader_parameter(&"uv_from", m.uv1_offset)
	to.set_shader_parameter(&"three_sides", m.uv1_triplanar)
	to.set_shader_parameter(&"in_the_world", m.uv1_world_triplanar)
	to.set_shader_parameter(&"by_vertex", m.vertex_color_use_as_albedo)
	to.set_shader_parameter(&"vertex_srgb", m.vertex_color_is_srgb)
	to.set_shader_parameter(&"rough", m.roughness)
	to.set_shader_parameter(&"metal", m.metallic)
	if whose != Whose.PLACE:
		to.set_shader_parameter(&"st_kind", float(whose))
	var e := [weakref(m), to, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]
	_follow(e, m)
	if not m.has_meta(STAYS) and (m.resource_path == "" or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):   # (a file's own colour changes too: the rope's, in the Lab)
		_living.append(e)
	return to


static func _follow(e: Array, m: StandardMaterial3D) -> void:
	var glow := m.emission * m.emission_energy_multiplier if m.emission_enabled else Color.BLACK
	if m.albedo_color != e[2]:
		e[2] = m.albedo_color
		(e[1] as ShaderMaterial).set_shader_parameter(&"colour", m.albedo_color)
	if glow != e[3]:
		e[3] = glow
		(e[1] as ShaderMaterial).set_shader_parameter(&"glow", glow)


## Does anybody drawn burn red now ("only dodge")?
func burning() -> bool:
	for i in range(_feels.size() - 1, -1, -1):
		var f := _feels[i].get_ref() as FighterFeel
		if f == null:
			_feels.remove_at(i)
		elif f.painted_red() > 0.5:
			return true
	return false


## The game has read a shader, for the next place say: it gets the comic's text before it's needed, one a frame, many while it's black.
## (All of VERTIGO's in the frame it comes in took a quarter of a second, on a busy PC a whole one.)
func _dress_ahead() -> void:
	var black: bool = Transition.is_waiting()
	var until := Time.get_ticks_usec() + (AHEAD_BLACK if black else 0)
	behind = false
	if BackgroundReader.holds_up() or not black and BackgroundReader.busy():   # (changed while a place is still being read, a shader made the whole game wait for the end of that: a second)
		return
	for i in _to_come.size() if black else mini(AHEAD_LOOKS, _to_come.size()):
		if _to_come.is_empty():
			return
		_next = (_next + 1) % _to_come.size()
		var path := _to_come[_next]
		if not ResourceLoader.has_cached(path):
			continue
		if behind:
			return
		var s := BackgroundReader.here(path) as Shader
		if not _worn.has(s) and not _has_its_sheets(s):
			continue
		_to_come.remove_at(_next)
		_next -= 1
		if _worn.has(s):
			continue
		if path.begins_with(WORLD):
			_plain_one(path).get_rid()   # (only now it's worked out)
			BackgroundReader.forget(path)
		else:
			dress(s)
		if Time.get_ticks_usec() >= until:
			if not black:
				return
			behind = true   # (if there's another one)
	behind = false


## VERTIGO comes next: what stands in for plain materials there is read, and made before it's needed (in the frame it comes in they took 40 ms).
func expect_city() -> void:
	for folder: String in ["plain/", "yours_plain/", "shines_plain/", "city_plain/"]:
		for f in ResourceLoader.list_directory(WORLD + folder):
			var path := WORLD + folder + f
			if f.ends_with("cull_back.gdshader") and not _plain.has(path) and not path in _to_come:   # (hardly anything there is seen from inside)
				_to_come.append(path)
				BackgroundReader.ask(path)


# Every shader of the game with a comic text in there.
static func _all_in(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(folder):
		if f.ends_with("plain/"):   # (these stand in for plain materials)
			continue
		if f.ends_with("/"):
			out.append_array(_all_in(folder + f))
		elif f.ends_with(".gdshader"):
			out.append(SHADERS + (folder + f).trim_prefix(WORLD))
	return out


func each_frame() -> void:
	_dress_ahead()
	for i in range(_living.size() - 1, -1, -1):
		var m := (_living[i][0] as WeakRef).get_ref() as StandardMaterial3D
		if m == null:
			_living.remove_at(i)
		else:
			_follow(_living[i], m)
