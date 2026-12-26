class_name ComicPieces
extends RefCounted
## What is drawn by hand in the comic (ComicLook). A piece of the game's assets/models/WHO/PIECE.res is drawn if there is an assets/materials/comic/WHO/PIECE.tres: its paints and its
## sheet are in there, to change in the editor. Its shape is the game's own, laid flat for the sheet: assets/models/comic/WHO/PIECE.res (none: the game's as it is).
## What a place is made of goes by the name of its material: assets/materials/NAME.tres -> assets/materials/comic/places/NAME.tres.
## How the drawings are made: tools/comic/ (docs/comic_look.md).

const MODELS := "res://assets/models/"
const OUR_MODELS := "res://assets/models/comic/"
const LOOKS := "res://assets/materials/comic/"
const PLACES := "res://assets/materials/"
const FLESH: Array[String] = ["headsman/", "beast/", "reunion/", "undertaker/", "blade/"]   ## drawn as they are; one that wears something else (a dead one's piece in another's skin) isn't
const EARTH := "undertaker/mound"                                                           ## ...but this one: broken floor
const UNDER := "res://assets/materials/blade/under.tres"                                    ## what the Blade shows where his hide fell off
const HALL_WALL := "blade_room_wall.tres"
const YOURS: Array[String] = ["player", "sword", "hand_cannon", "ar", "hook"]               ## in your hands in every place
const GRIPS := {"pistol_hands.tscn": "hand_cannon/grip", "rifle_hands.tscn": "ar/grip"}     ## (made by a script: no file of their own)

var world: ComicWorld
const OVER_HIM: Array[String] = ["res://assets/shaders/third_person/ghost.gdshader", "res://assets/shaders/comic/keres/ghost.gdshader", "res://assets/shaders/burn_away.gdshader"]   ## what a dash leaves behind, a body that burns away: his shape, in this, not his drawing

var drawn_arena := true
var _looks := {}      # "WHO/PIECE" -> [its material, its shape] (null: it isn't drawn)
var _own_of := {}     # a drawn material (its id: this doesn't keep it) -> what the game has there (null: the shape's own)
var _told := {}       # the drawn materials (their ids) that know how theirs moves
var _asked := {}      # a folder of drawings that was read ahead -> [in which place, its keys]
var _place := 0       # (how many there were)
static var _drawn_in := {}   # an enemy's scene -> the folders its drawings are in
static var _redrawn := {}    # a shape of the game -> has the comic another one for it?
var _walls: Array[WeakRef] = []


## Draws this piece, if there's a drawing of it.
func fit(g: GeometryInstance3D) -> bool:
	var mesh := _shape_of(g)
	if mesh == null:
		return false
	if g.material_override != null and _fit_place(g):
		return true
	var key := _key(g, mesh)
	if key == "":
		return false
	var was := g.material_override if g.material_override != null else _worn(g, mesh)
	if was is ShaderMaterial and (was as ShaderMaterial).shader != null and OVER_HIM.has((was as ShaderMaterial).shader.resource_path):
		_burns_as(was as ShaderMaterial, _look(key), mesh)
		return false
	if mesh.resource_path.begins_with(OUR_MODELS) and _is_ours(was):   # (made like one that's drawn: a dead one's, a cut one's)
		return true
	if g.material_override != null and _is_flesh(key):
		if g.material_override.resource_path != UNDER:
			return false
		key = key.replace("blade/", "blade/under/")
	var look := _look(key)
	if look[0] == null:
		return false
	var m := look[0] as ShaderMaterial
	if not _is_ours(m):
		_own_of[m.get_instance_id()] = was
	_tell(m, was as ShaderMaterial)
	if look[1] != null and mesh != look[1]:
		if g is MeshInstance3D:
			for i in mesh.get_surface_count():   # (its other shape has other surfaces: these would be lost with the old one)
				if (g as MeshInstance3D).get_surface_override_material(i) != null:
					world.soft(g, StringName("surface_material_override/%d" % i), null)
			world.soft(g, &"mesh", look[1])
		else:
			world.soft((g as MultiMeshInstance3D).multimesh, &"mesh", look[1])
	world.soft(g, &"material_override", m)
	Look.comic.wounds.wears(g, m)
	return true


# A body that burns away burns in its own drawing: its fire is told which.
func _burns_as(fire: ShaderMaterial, look: Array, mesh: Mesh) -> void:
	var m := look[0] as ShaderMaterial
	if m == null or look[1] != null and mesh != look[1]:
		return
	var kind := m.shader.resource_path.get_file().get_basename()
	var sheet: Variant = m.get_shader_parameter(&"st_sheet") if m.get_shader_parameter(&"st_sheet") != null else m.get_shader_parameter(&"sheet")
	var tones := [PackedColorArray(), PackedColorArray(), PackedColorArray()]   # (of each of its paints: in the shade, its own, in the light)
	if kind == "drawn_body":
		tones = [&"low", &"base", &"high"].map(func(p: StringName) -> PackedColorArray: return m.get_shader_parameter(p))
	else:
		for p: StringName in [&"meat", &"tendon", &"bone", &"dark"] if kind == "raw" else [&"st_a"]:
			var three: Variant = m.get_shader_parameter(p)
			for i in 3 if three is PackedColorArray else 0:
				tones[i].append(three[i])
	if sheet == null or tones[0].is_empty():
		return
	fire.set_shader_parameter(&"st_sheet", sheet)
	fire.set_shader_parameter(&"st_drawn", 1 if kind == "drawn_body" else 3 if kind == "raw" else 2)
	fire.set_shader_parameter(&"st_low", tones[0])
	fire.set_shader_parameter(&"st_mid", tones[1])
	fire.set_shader_parameter(&"st_high", tones[2])


## It has another shape now, that isn't drawn: it goes back to what it's made of.
func undraw(g: MeshInstance3D) -> void:
	if _is_ours(g.material_override):
		g.material_override = null


static func _shape_of(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D:
		return (g as MeshInstance3D).mesh
	return (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null else null


static func _worn(g: GeometryInstance3D, mesh: Mesh) -> Material:
	if mesh.get_surface_count() == 0:
		return null
	return (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else mesh.surface_get_material(0)


# "WHO/PIECE" ("": nothing of ours).
static func _key(g: GeometryInstance3D, mesh: Mesh) -> String:
	var path := mesh.resource_path
	if path.begins_with(OUR_MODELS):
		return path.trim_prefix(OUR_MODELS).get_basename()
	if path.begins_with(MODELS):
		return path.trim_prefix(MODELS).get_basename()
	if g.name == &"Grip":
		for scene: String in GRIPS:
			if path.contains(scene):
				return GRIPS[scene]
	return ""


static func _is_flesh(key: String) -> bool:
	return key != EARTH and FLESH.any(func(who: String) -> bool: return key.begins_with(who))


func _look(key: String) -> Array:
	if not _looks.has(key):
		var m := LOOKS + key + ".tres"
		var shape := OUR_MODELS + key + ".res"
		_looks[key] = [BackgroundReader.now(m) if ResourceLoader.exists(m) else null, null]
		if _looks[key][0] != null and ResourceLoader.exists(shape):
			_looks[key][1] = BackgroundReader.now(shape)
		if key.get_slice("/", 0) in YOURS:
			Look.comic.wounds.show_on(key, _looks[key][0] as ShaderMaterial)   # (read in the middle of a fight: as bloody as you are)
		BackgroundReader.forget(m)   # (they're kept here)
		BackgroundReader.forget(shape)
	return _looks[key]


# Cloth, wax, eels, a door: how it moves is the game's, so it's told what the game's own is told.
func _tell(m: ShaderMaterial, was: ShaderMaterial) -> void:
	if _told.has(m.get_instance_id()) or was == null or was.shader == null or not m.shader.resource_path.begins_with(ComicWorld.OURS + "enemies/"):
		return
	_told[m.get_instance_id()] = true
	for u: Dictionary in was.shader.get_shader_uniform_list():
		var name: String = u["name"]
		if not name.begins_with("st_") and m.get_shader_parameter(name) == null and was.get_shader_parameter(name) != null:
			m.set_shader_parameter(name, was.get_shader_parameter(name))


# ---------------------------------------------------------------- what a place is made of

func _fit_place(g: GeometryInstance3D) -> bool:
	var path := g.material_override.resource_path
	if path.get_base_dir() + "/" != PLACES:
		return false
	if path.ends_with(HALL_WALL):
		_walls.append(weakref(g))
	var name := path.get_file().get_basename()
	var look: Array = _look("places/" + name)
	if not drawn_arena and _look("places/bare/" + name)[0] != null:
		look = _look("places/bare/" + name)
	if look[0] == null or world.city:
		return false
	world.stands_for(g, look[0] as ShaderMaterial)
	return true


## Do you see the wall of the Blade's hall? (Not in the hole he takes you down.)
func hall_wall_there() -> bool:
	return _walls.any(func(w: WeakRef) -> bool:
		var g := w.get_ref() as GeometryInstance3D
		return g != null and g.is_visible_in_tree())


# ---------------------------------------------------------------- back to the game's own

## What the game has there (for whoever makes something out of it).
func own_of(m: Material) -> Material:
	return _own_of[m.get_instance_id()] if _is_ours(m) else m


func _is_ours(m: Material) -> bool:
	return m != null and _own_of.has(m.get_instance_id())


## What you and what's in your hands are drawn with, so far: "WHO/PIECE" -> its material.
func yours() -> Dictionary:
	var out := {}
	for key: String in _looks:
		if key.get_slice("/", 0) in YOURS and _looks[key][0] != null:
			out[key] = _looks[key][0]
	return out


## A place is up. Once more the same one (`another` off): the same enemies are drawn there. Another: what nobody asked for since the last one goes, but what's in your hands
## and what places are made of. (Its own were asked for before it was up.)
func new_place(another: bool) -> void:
	_walls = _walls.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	if not another:
		return
	_place += 1
	for who: String in _asked.keys():
		if _asked[who][0] < _place - 1 and not who in YOURS:
			for key: String in _asked[who][1]:
				BackgroundReader.forget(LOOKS + key + ".tres")   # (one that never came)
				BackgroundReader.forget(OUR_MODELS + key + ".res")
			_asked.erase(who)
	for key: String in _looks.keys():
		if not key.get_slice("/", 0) in YOURS and not key.begins_with("places/") and not _asked.has(key.get_base_dir()):
			for what: Resource in _looks[key]:   # (nobody else has it any more)
				LetGo.later(what)
			_looks.erase(key)
	for id: int in _own_of.keys():
		if not is_instance_id_valid(id):
			_own_of.erase(id)
			_told.erase(id)


## The comic is off: what was made while it was on, like something drawn (a cut half, a dead one's arm), still wears it.
func leave(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if _is_ours(g.material_override):
			g.material_override = own_of(g.material_override) if g.mesh != null and not g.mesh.resource_path.begins_with(OUR_MODELS) else null
		if g.mesh != null and g.mesh.resource_path.begins_with(OUR_MODELS):
			g.mesh = BackgroundReader.here(g.mesh.resource_path.replace(OUR_MODELS, MODELS)) as Mesh
	_walls.clear()


# ---------------------------------------------------------------- read ahead

## What's in your hands, and what this fight's boss is drawn with.
func warm(info: ModeInfo) -> void:
	for who in YOURS:
		_ask(who)
	var boss := info.scene.get_file().trim_suffix("_arena.tscn")
	_ask(boss)
	if boss == "blade":
		_ask("blade/under")


## One of these comes into the fight later: what it's drawn with is read ahead. (Read as it comes in, it stopped the game for 60 to 100 ms.)
func expect(who: PackedScene) -> void:
	for folder: String in folders_of(who):
		_ask(folder, true)


## The folders its drawings are in.
static func folders_of(who: PackedScene) -> Array:
	var path := who.resource_path
	if not _drawn_in.has(path):
		var all := {}
		_folders_in(who.get_state(), all)
		if all.has("blade"):
			all["blade/under"] = true
		_drawn_in[path] = all.keys().filter(func(folder: String) -> bool: return not ResourceLoader.list_directory(LOOKS + folder).is_empty())
	return _drawn_in[path]


# The folders that the shapes in this scene are from (by those, as _key does).
static func _folders_in(scene: SceneState, all: Dictionary) -> void:
	for i in scene.get_node_count():
		var inside := scene.get_node_instance(i)
		if inside != null:
			_folders_in(inside.get_state(), all)
		for p in scene.get_node_property_count(i):
			var what: Variant = scene.get_node_property_value(i, p)
			if what is Mesh and (what as Mesh).resource_path.begins_with(MODELS):
				all[(what as Mesh).resource_path.trim_prefix(MODELS).get_base_dir()] = true


## Has this shape of the game another one in the comic? (Then the game's own is never seen, or cut.)
static func redraws(mesh: Mesh) -> bool:
	var path := mesh.resource_path
	if not _redrawn.has(path):   # (asked for every piece of everyone who comes in: the disk only once)
		_redrawn[path] = path.begins_with(MODELS) and not path.begins_with(OUR_MODELS) and ResourceLoader.exists(OUR_MODELS + path.trim_prefix(MODELS))
	return _redrawn[path]


func _ask(who: String, later := false) -> void:
	if _asked.has(who):
		_asked[who][0] = _place
		if not later:
			_read(_asked[who][1], false)   # (it may be on its way, but for later)
		return
	var keys := PackedStringArray()
	for f in ResourceLoader.list_directory(LOOKS + who):
		if not f.ends_with(".tres"):
			continue
		keys.append(who + "/" + f.get_basename())
	_asked[who] = [_place, keys]
	_read(keys, later)


func _read(keys: PackedStringArray, later: bool) -> void:
	for key in keys:
		if not _looks.has(key):
			BackgroundReader.ask(LOOKS + key + ".tres", later)
			BackgroundReader.ask(OUR_MODELS + key + ".res", later)   # (none: nothing is read)
