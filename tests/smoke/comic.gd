extends "res://tests/helpers/look_suite.gd"
## The drawn comic (ComicLook, docs/comic_look.md): on everywhere, all of it goes back when it's off, what warns you is still seen in it, its files are whole.

const Writer := preload("res://tools/comic/writer/writer.gd")
const MATERIALS := "res://assets/materials/comic/"
const MODELS := "res://assets/models/comic/"
const SHADERS := "res://assets/shaders/comic/"
const DRAWN := {17: "Rawhide", 18: "the Headsman", 20: "the Family Reunion", 21: "the Undertaker", 22: "the Hide", 24: "the Choir", 25: "the Witness", 27: "the Deepmouth", 28: "the Knock", 29: "the Blade"}


func sections() -> Array:
	return [
		section("comiclook", "The drawn comic: on in the Blade's fight, and switched off every last thing is as it was", func() -> void: await _switch_checks()),
		section("comicplaces", "The drawn comic: in every place, its own last pass for each, through a new try and VERTIGO", func() -> void: await _place_checks()).on_main(),
		section("comicpixels", "The drawn comic and the pixel look: off in the middle of a fight, the pixels are back on all of it; on again, none is left", func() -> void: await _pixel_checks()).on_main(),
		section("comicred", "The drawn comic: what you can only dodge burns red in the drawing, as long as it ever did", func() -> void: await _red_checks()).on_main(),
		section("comicfiles", "The drawn comic: every file is whole, draws something there is, and is as new as the game's own", func() -> void: _file_checks()),
	]


func _comic():
	return root.get_node("Look").comic


# As the player does it, in the Lab.
func _lab(setting: String, v: Variant) -> void:
	root.get_node("Lab").set_value("Comic look", setting, v)


func _last_pass() -> ShaderMaterial:
	var m = _comic().get_node_or_null("LastPass")
	return m.material_override if m != null else null


# What everything wears, and on top of that what only the comic touches: shapes, what's written in the game's shaders, lights, how blood shines.
func _all_and_shapes() -> Dictionary:
	var out := _all_there_is()
	var shaders := {}
	for g: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D:
			out[[g.get_instance_id(), "'s shape"]] = [g.mesh]
		elif g is MultiMeshInstance3D and g.multimesh != null:
			out[[g.get_instance_id(), "'s shape"]] = [g.multimesh.mesh]
		for m: Material in ComicWorld.made_of(g):
			if m is ShaderMaterial and m.shader != null:
				shaders[m.shader] = true
	for s: Shader in shaders:
		out[[s.get_instance_id(), "is written"]] = [s.code.hash()]
	for l: Node in root.find_children("*", "Light3D", true, false):
		out[[l.get_instance_id(), "'s shadow"]] = [l.shadow_blur]
	for d: Node in root.find_children("*", "Decal", true, false):
		out[[d.get_instance_id(), "shines"]] = [d.emission_energy]
	for c: Node in root.find_children("*", "CanvasItem", true, false):
		out[[c.get_instance_id(), "is made of"]] = [c.material]
	return out


# Which pieces of it are drawn by hand.
func _drawn(of: Node) -> Array:
	return of.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return _comic().pieces._own_of.has(m.material_override))


func _spill(at: Vector3) -> void:
	for i in 6:
		Fx.blood.mark(at + Vector3(i - 3, 0, 2), Vector3.UP, Vector3.RIGHT, 0.4, 0.0, Color.DARK_RED)


func _switch_checks() -> void:
	root.get_node("Lab").set_value("Pixel look", "pixel_look", false)   # (just the comic)
	_lab("comic_look", false)
	var f = await _his_fight()
	await _hold_weapon(_p(), Weapons.slot_of(&"sword"))
	_spill(f.global_position)
	await _frames(20)
	_check("comic: switched off, the Blade's fight has none", not ComicLook.on and _last_pass() == null and _drawn(root).is_empty())
	paused = true   # (nothing but the switch changes anything)
	for i in 3:
		await process_frame
	var before := _all_and_shapes()
	_lab("comic_look", true)
	for i in 3:
		await process_frame
	var changed := _not_the_same(before, _all_and_shapes())
	var many := func(what: String) -> int: return changed.filter(func(s: String) -> bool: return s.ends_with(what)).size()
	_check_all("comic: switched on in the middle of it, he, you, the hall and everything else have it at once",
		{"it's on": ComicLook.on and _last_pass() != null, "things wear it": many.call("wears") > 60, "shapes": many.call("'s shape") > 20, "the game's shaders": many.call("is written") >= 10,
			"him": _drawn(f).size() >= 15, "you": _drawn(_p()).size() >= 3, "the hall": not _comic().world._stood.is_empty()},
		{"changed": changed.size(), "wears": many.call("wears"), "shapes": many.call("'s shape"), "written": many.call("is written"), "him": _drawn(f).size(), "you": _drawn(_p()).size()})
	_lab("drawn_arena", false)
	await process_frame
	var bare := _last_pass().resource_path
	_lab("drawn_arena", true)
	await process_frame
	_check("comic: the Blade's hall comes in two, by a switch", bare == ComicLook.SCREEN and _last_pass().resource_path == ComicLook.SCREEN_ARENA, [bare, _last_pass().resource_path])
	_lab("comic_look", false)
	for i in 4:
		await process_frame
	var left := _not_the_same(before, _all_and_shapes())
	_check("comic: switched off again, every single thing is as it was", not ComicLook.on and _last_pass() == null and left.is_empty() and before.size() > 400, [before.size(), left.slice(0, 8)])
	# there and back a few times: nothing adds up
	for i in 3:
		_lab("comic_look", true)
		await process_frame
		_lab("comic_look", false)
		await process_frame
	left = _not_the_same(before, _all_and_shapes())
	_check("comic: on and off three times over leaves nothing behind", left.is_empty() and _comic().world._soft.is_empty() and _comic().world._stood.is_empty(), left.slice(0, 8))
	paused = false
	# what comes while it's on gets it too, and gives it back
	_lab("comic_look", true)
	await _frames(3)
	var piece := MeshInstance3D.new()
	piece.mesh = load("res://assets/models/headsman/head.res")
	var own := piece.mesh
	root.add_child(piece)
	await _frames(3)
	var got := piece.mesh != own and piece.material_override != null
	_lab("comic_look", false)
	await _frames(3)
	_check("comic: a thing that comes in the middle of it is drawn, and gives it back", got and piece.mesh == own and piece.material_override == null, [got, piece.mesh, piece.material_override])
	piece.queue_free()
	_lab("comic_look", true)
	# his shape in something else is no drawing: what a dash leaves behind stays see-through, a body that burns away burns
	var kept := []
	for shader: String in ["third_person/ghost", "burn_away"]:
		var over := ShaderMaterial.new()
		over.shader = load("res://assets/shaders/%s.gdshader" % shader)
		for as_override: bool in [true, false]:
			var shape := MeshInstance3D.new()
			shape.mesh = load("res://assets/models/comic/headsman/head.res")
			if as_override:
				shape.material_override = over
			else:
				shape.set_surface_override_material(0, over)
			root.add_child(shape)
			await _frames(3)
			kept.append(shape.get_active_material(0) == over and (shader != "burn_away" or as_override or over.get_shader_parameter("st_drawn") == 3))
			shape.queue_free()
	_check("comic: a dash's shapes and a body that burns away keep what they're made of, and he burns in his own drawing", kept == [true, true, true, true], kept)
	# a long fight: what's gone is forgotten
	var world = _comic().world
	for i in 2:
		var crowd := []
		for k in 400:
			var one := MeshInstance3D.new()
			one.mesh = load("res://assets/models/headsman/head.res")
			root.add_child(one)
			crowd.append(one)
		await _frames(2)
		for one: Node in crowd:
			one.free()
	world._full = world._soft.size()
	var held: int = world._soft.size()
	var last := Node3D.new()
	world.soft(last, &"visible", false)
	_check("comic: what's gone is forgotten, in a long fight too", held > 1200 and world._soft.size() < held - 1200, [held, world._soft.size()])
	last.free()
	# what shines by itself says so (the ring you can hook), and a chain's links get the comic's paint as well
	var hook: Node3D = load("res://scenes/level_kit/props/meat_hook.tscn").instantiate()
	root.add_child(hook)
	await _frames(3)
	var stands := {}
	for e: Array in _comic().world._stood:
		var g = e[0].get_ref()
		if g != null and hook.is_ancestor_of(g):
			stands[g.get_class() if g is MultiMeshInstance3D else String(g.name)] = e[2]
	var ring: Color = stands["Ring"].get_shader_parameter("glow") if stands.has("Ring") else Color.BLACK
	_check("comic: the ring you can hook keeps its purple light, and its chain is drawn too", ring.b > 1.5 and ring.b > ring.r * 1.5 and stands["Ring"].shader.code.contains("st_glow") and stands.has("MultiMeshInstance3D"), [ring, stands.keys()])
	hook.queue_free()


func _place_checks() -> void:
	_check("comic: it's on by default, and it's the pixel look that stands back", _comic().comic_look and ComicLook.on and not PixelLook.on)
	var bad := []
	var seen := {}
	for mode: int in DRAWN:
		var f = await _his_fight(mode)
		await _frames(4)
		seen[mode] = _drawn(f).size()
		var last := _last_pass()
		var dark: bool = mode == BLADE
		if last == null or last.resource_path != (ComicLook.SCREEN_ARENA if dark else ComicLook.SCREEN) or last.get_shader_parameter(&"town") != 0.0 or (last.get_shader_parameter(&"see_into") == 0.0) != dark:
			bad.append([DRAWN[mode], last])
		if seen[mode] == 0:
			bad.append([DRAWN[mode], "isn't drawn"])
		if _drawn(_p()).is_empty():
			bad.append([DRAWN[mode], "you aren't drawn"])
	_check("comic: in every fight of today's enemies they are drawn, and you, with the last pass of that place", bad.is_empty(), [bad, seen])
	# a new try: a new Blade
	var old: int = get_first_node_in_group("run").get_instance_id()
	get_first_node_in_group("run").restart()
	var again := await _another(old)
	await _frames(4)
	var him = get_first_node_in_group("run").fight.all_fighters()[0] if again else null
	_check("comic: a new try has it too", again and _drawn(him).size() >= 15 and _last_pass() != null, again)
	_lab("comic_look", false)
	_lab("comic_look", true)
	await _frames(4)
	_check("comic: off and on again in the same frame, it's there, once", _last_pass() != null and _comic().find_children("*", "MeshInstance3D", false, false).size() == 1 and _drawn(him).size() >= 15)
	await _switch_mode(7, 12)
	var town := _last_pass()
	_check("comic: VERTIGO has it, with its own colours and soft edges of nothing", town != null and town.get_shader_parameter(&"town") == 1.0 and _comic().world.city and current_scene.find_child("Sun", true, false).shadow_blur == ComicWorld.SMOOTH)
	await _switch_mode(12, 12)
	_check("comic: out of VERTIGO, its colours stay there", _last_pass().get_shader_parameter(&"town") == 0.0 and not _comic().world.city)


func _pixel_checks() -> void:
	for mode: int in [18, 29]:
		_lab("comic_look", false)
		var f = await _his_fight(mode)
		await _frames(4)
		_spill(f.global_position)
		await _frames(2)
		var arena = get_first_node_in_group("run").fight
		var smooth_ones := _smooth(arena)   # (as the pixel look has it by itself)
		_lab("comic_look", true)
		await _frames(4)
		_lab("comic_look", false)
		await _frames(4)
		var smooth := _smooth(arena)
		var shine: Array = root.find_children("*", "Decal", true, false).filter(func(d: Decal) -> bool: return d.texture_emission != null and d.texture_emission.resource_path.contains("/comic/"))
		_check("comic: off in the middle of %s's fight, the pixel look is on all of it, and no blood is left shining" % DRAWN[mode], PixelLook.on and smooth == smooth_ones and shine.is_empty() and _drawn(root).is_empty(), [PixelLook.on, smooth, smooth_ones, shine.size(), _drawn(root).size()])
		_lab("comic_look", true)
		await _frames(4)
		var pixels: Array = root.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and m.material_override is ShaderMaterial and m.material_override.shader.resource_path.contains("/painted/"))
		_check("comic: on again, he is drawn and nothing wears its pixels", not PixelLook.on and _drawn(f).size() >= 8 and pixels.is_empty(), [_drawn(f).size(), pixels.slice(0, 5)])


# He starts one you can only dodge, and it's seen (`seen`). Most of today's have none: then one of their blows is made one for the moment (it's the drawing that is looked at).
func _burns_red(f, seen: Callable) -> bool:
	for own: bool in [true, false]:
		for id: StringName in f.move_names():
			var m: MoveDef = f.move_by_id(id)
			var blow: Resource = m.hits[0] if not m.hits.is_empty() else m.volleys[0].shot if not m.volleys.is_empty() else null
			if blow == null or own and not AttackColors.is_only_dodge(blow.flags):
				continue
			f.cancel_move()
			await _frames(2)
			var was: int = blow.flags
			blow.flags |= HitInfo.UNPARRYABLE
			var burns: bool = f.force_move(id) and await _until(seen, 60)
			f.cancel_move()
			blow.flags = was
			if burns:
				return true
	return false


func _red_checks() -> void:
	var told := {}
	for mode: int in DRAWN:
		var f = await _his_fight(mode)
		await _frames(4)
		var pieces := _drawn(f)
		var red := func() -> int: return pieces.filter(func(m: MeshInstance3D) -> bool:
			var v: Variant = m.get_instance_shader_parameter(&"burn")
			return v != null and v > 0.5 or m.material_overlay != null and m.material_overlay == f.feel._burn_mat).size()   # (eyes have no paint: the light lies over them)
		var pass_knows := func() -> bool: return _last_pass().get_shader_parameter(&"burning") == true
		await _frames(2)
		var calm: Array = [red.call(), pass_knows.call()]
		var most := [0, false]
		var burns := await _burns_red(f, func() -> bool:
			most[0] = maxi(most[0], red.call())
			most[1] = most[1] or _comic().world.burning()
			told[mode] = told.get(mode, false) or pass_knows.call()
			return most == [pieces.size(), true] and (told[mode] or not f.feel.burning()))   # (the last pass is told just before the next picture; a blow can be over by then)
		await _until(func() -> bool: return not f.feel.burning() and red.call() == 0, 90)
		await _frames(2)
		var after: Array = [red.call(), pass_knows.call()]
		_check("comic: %s winding up what you can only dodge burns red in the drawing, all of it, and only then" % DRAWN[mode], burns and pieces.size() >= 3 and calm == [0, false] and after == [0, false],
			[burns, pieces.size(), most, calm, after])
	_check("comic: the last pass knows it too (it leaves that red as it is)", told.values().count(true) >= DRAWN.size() - 1, told)


func _files(at: String, end: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in ResourceLoader.list_directory(at):
		if f.ends_with("/"):
			out.append_array(_files(at + f, end))
		elif f.ends_with(end):
			out.append(at + f)
	return out


func _file_checks() -> void:
	var bad := []
	var whose := {}
	for path in _files(MATERIALS, ".tres"):
		var m := load(path) as ShaderMaterial
		var key := path.trim_prefix(MATERIALS).get_basename()
		if load(path) is StandardMaterial3D or m == null and load(path) != null:
			continue   # (the ten new enemies' own files, and what the HUD wears)
		if m == null or m.shader == null:
			bad.append([key, "no shader"])
			continue
		for u: Dictionary in m.shader.get_shader_uniform_list():
			if u["name"] == "sheet" and m.get_shader_parameter("sheet") == null:
				bad.append([key, "no sheet"])
		if key.begins_with("places/"):
			if not ResourceLoader.exists("res://assets/materials/%s.tres" % key.get_file()) and not key.get_file() in ["pond"]:
				bad.append([key, "no such material in the game"])
		whose[key] = true
	for path in _files(MODELS, ".res"):
		var key := path.trim_prefix(MODELS).get_basename()
		if not ResourceLoader.exists(ComicPieces.MODELS + key + ".res") and not key.contains("grip"):
			bad.append([key, "a shape of nothing in the game"])
		elif not whose.has(key) and not whose.has(key.replace("blade/", "blade/under/")):
			bad.append([key, "a shape without its drawing"])
	_check("comic: every drawing has its sheet and its shape, of something there is", bad.is_empty() and whose.size() > 100, [bad.slice(0, 10), bad.size(), whose.size()])
	# As new as the game's own shaders: written from what they say now.
	var w := Writer.new()
	var old := []
	for path: String in w.list():
		var made: String = w.make(path, w.list()[path])
		var is_now := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if is_now.begins_with(Writer.SAYS) and is_now.get_slice("\n", 0).length() + 1 + made.length() != is_now.length() or is_now == "" and made != "":
			old.append(path.trim_prefix(SHADERS))
	_check("comic: its versions of the game's shaders are written from what those say now", old.is_empty() and w.list().size() > 150 and w.problems.is_empty(), [old.slice(0, 8), w.problems.slice(0, 5)])
	# "dont use that holes thing": nothing in it is made of dots.
	var holes := []
	for path in _files(SHADERS, ".gdshader"):
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["dither", "bayer", "halftone"]:
			if text.to_lower().contains(word):
				holes.append([path.trim_prefix(SHADERS), word])
	_check("comic: nothing in it is made of dots or holes", holes.is_empty(), holes.slice(0, 8))
