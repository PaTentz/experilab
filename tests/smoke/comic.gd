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
		section("comicblood", "The drawn comic: who you hurt has a wound where you hit them, punches burst, it stays on them and on you, and a new try is clean", func() -> void: await _blood_checks()).on_main(),
		section("comiclines", "The drawn comic: the black line round you, enemies, what flies and places: four settings, each reaches only its own", func() -> void: await _line_checks()),
		section("comicahead", "The drawn comic: who comes later in a fight has its drawings read before it's there, a new try reads none again, and other places let go of them", func() -> void: await _ahead_checks()).on_main(),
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
		out[[d.get_instance_id(), "shows"]] = [d.cull_mask, d.get_child_count()]
	for c: Node in root.find_children("*", "CanvasItem", true, false):
		out[[c.get_instance_id(), "is made of"]] = [c.material]
	return out


# Which pieces of it are drawn by hand.
func _drawn(of: Node) -> Array:
	return of.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return _comic().pieces._is_ours(m.material_override))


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
	_check("comic: the Blade's hall comes in two, by a switch", bare == ComicLook.SCREEN_BARE and _last_pass().resource_path == ComicLook.SCREEN_ARENA, [bare, _last_pass().resource_path])
	var cloud: Mesh = _p().land_dust.mesh
	var plain: Node = (load(ComicEffects.DUST) as PackedScene).instantiate()
	_lab("comic_look", false)
	for i in 4:
		await process_frame
	var left := _not_the_same(before, _all_and_shapes())
	_check("comic: what you throw up as you land is a drawn cloud, and white cubes again without the comic", cloud is SphereMesh and _p().land_dust.mesh is BoxMesh and _p().land_dust.amount == 20, [cloud, _p().land_dust.mesh, _p().land_dust.amount])
	var other := ComicEffects.DUST_IS.filter(func(what: StringName) -> bool: return not what in [&"mesh", &"scale_amount_curve"] and _p().land_dust.get(what) != plain.get(what))
	_check("comic: ...and flies as it did, in everything", other.is_empty() and ComicEffects.DUST_IS.size() > 10, other)
	plain.free()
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
	var undressed := []
	var seen := {}
	for mode: int in DRAWN:
		var f = await _his_fight(mode)
		await _frames(4)
		seen[mode] = _drawn(f).size()
		var last := _last_pass()
		var dark: bool = mode == BLADE
		if last == null or last.resource_path != (ComicLook.SCREEN_ARENA if dark else ComicLook.SCREEN) or _of_it(last, &"town") != 0.0 or (_of_it(last, &"see_into") == 0.0) != dark:
			bad.append([DRAWN[mode], last])
		if seen[mode] == 0:
			bad.append([DRAWN[mode], "isn't drawn"])
		if _drawn(_p()).is_empty():
			bad.append([DRAWN[mode], "you aren't drawn"])
		_all_dressed(DRAWN[mode], undressed)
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
	_check("comic: VERTIGO has it, with its own colours and soft edges of nothing", town != null and _of_it(town, &"town") == 1.0 and _of_it(town, &"town_low") < 1.0 and _comic().world.city and current_scene.find_child("Sun", true, false).shadow_blur == ComicWorld.SMOOTH)
	var shot := await _a_shot("res://resources/enemies/shots/orb.tres", _p().global_position + Vector3(0, 6, 0))
	_check("comic: a plain shot is something that flies in VERTIGO too", _all_say(_told(shot), ComicWorld.Whose.FLIES), _told(shot))
	shot.free()
	_all_dressed("VERTIGO", undressed)
	var of_the_street: Array = root.find_children("Mouth ?", "MeshInstance3D", true, false) + root.find_children("Lanterns", "MeshInstance3D", true, false)
	var street_says := of_the_street.map(func(g: Node) -> Variant: return g.get_instance_shader_parameter(&"st_kind"))
	_check("comic: a mouth in VERTIGO's street and the baths' lanterns are the place's, not somebody", street_says.size() >= 5 and street_says.all(func(v: Variant) -> bool: return v == 0.0), street_says)
	_check("comic: every place is dressed by itself as it comes, the Blade's hall and VERTIGO too", undressed.is_empty(), [undressed.size(), undressed.slice(0, 6)])
	await _switch_mode(12, 12)
	var sun = current_scene.find_child("Sun", true, false)
	_check("comic: out of VERTIGO, its colours and its hard shadows stay there", _of_it(_last_pass(), &"town") == 0.0 and not _comic().world.city and sun != null and sun.shadow_blur > ComicWorld.SMOOTH, [_of_it(_last_pass(), &"town"), sun.shadow_blur if sun != null else null])
	_dark_checks()


# What each thing wears in the comic now.
func _dressed() -> Dictionary:
	var out := {}
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		out[g] = [g.material_override, g.mesh if g is MeshInstance3D else null, {}]
	for e: Array in _comic().world._stood:
		var g: Variant = e[0].get_ref()
		if g != null and out.has(g):
			out[g][2][e[1]] = e[2]
	return out


# A place is dressed as it comes: going over all of it once more finds nothing left to do.
func _all_dressed(where: String, bad: Array) -> void:
	var before := _dressed()
	_comic().world.fit_all(root)
	var after := _dressed()
	for g: Variant in after:
		if before.has(g) and before[g] != after[g]:
			bad.append([where, str(g.get_path()).right(60)])


# How dark a place is, is in its own last pass (ModeInfo.comic_screen; none: the dark, warm one).
func _dark_checks() -> void:
	var bad := []
	var own := {}
	for info: ModeInfo in Modes.LIST:
		if info.comic_screen == "":
			continue
		own[info.key] = info.comic_screen.get_file()
		var m := load(info.comic_screen) as ShaderMaterial
		if m == null or m.render_priority != -128 or m.shader != (load(ComicLook.SCREEN) as ShaderMaterial).shader:
			bad.append([info.key, info.comic_screen])
	var pit := load(ComicLook.SCREEN) as ShaderMaterial
	var halls := load(MATERIALS + "screen_halls.tres") as ShaderMaterial
	_check("comic: a place that is as dark as something else says which last pass it has", bad.is_empty() and own.get("vertigo") == "screen_city.tres" and own.get("endless") == "screen_halls.tres" and own.size() >= 5, [bad, own])
	_check("comic: a place that says nothing is dark, with warm shadows", _of_it(pit, &"see_into") < _of_it(halls, &"see_into") * 0.5 and _of_it(pit, &"shade_hue").x > _of_it(pit, &"shade_hue").z, [_of_it(pit, &"see_into"), _of_it(pit, &"shade_hue")])


# What a last pass has there: its own number, or the shader's (0 for the ones asked here; without a window the shader can't be asked).
func _of_it(m: ShaderMaterial, what: StringName) -> Variant:
	var v: Variant = m.get_shader_parameter(what)
	return v if v != null else 0.0


# Four groups, each with a setting for its black line; what nobody drew (HASP, a plain shot) is in the right one too.
## Whose line goes round each thing under here (ComicWorld.Whose): what its shader says, or was told (-1: it's solid and says nothing). Not dust and sparks: they fly, whoever's they are.
func _told(of: Node) -> Array:
	var out := []
	var world = _comic().world
	var says := RegEx.create_from_string("(?:kind_said\\(|const float st_kind = )KIND_([A-Z]+)")
	var by_itself := RegEx.create_from_string("uniform float st_kind[^=;]*= ([0-9.]+)")
	var through := RegEx.create_from_string("\\bALPHA\\s*[=*]|blend_(add|mul|sub)")
	for g: GeometryInstance3D in of.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D:
			continue
		var stands: Array = world._stood.filter(func(e: Array) -> bool: return e[0].get_ref() == g)
		for m in stands.map(func(e: Array) -> Variant: return e[2]) if not stands.is_empty() else ComicWorld.made_of(g):
			if m is StandardMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				out.append(-1.0)
			if not m is ShaderMaterial or m.shader == null:
				continue
			var own: Variant = g.get_instance_shader_parameter(&"st_kind")
			if own == null:
				own = m.get_shader_parameter(&"st_kind")
			if m.shader.code.contains("uniform float st_kind"):
				out.append(own if own != null else by_itself.search(m.shader.code).get_string(1).to_float())
			elif says.search(m.shader.code) == null:
				if through.search(m.shader.code) == null:
					out.append(-1.0)
			else:
				out.append(float({"YOU": ComicWorld.Whose.YOURS, "ENEMY": ComicWorld.Whose.ENEMY, "FLIES": ComicWorld.Whose.FLIES, "PLACE": ComicWorld.Whose.PLACE}[says.search(m.shader.code).get_string(1)]))
	return out


# A shot of this file, standing in the air there.
func _a_shot(file: String, at: Vector3) -> Shot:
	var shot := Shot.new()
	shot.def = load(file)
	shot.spawn_at = at
	Fx.world().add_child(shot)
	await _frames(2)
	return shot


# These are there, and all of them say this.
func _all_say(told: Array, whose: ComicWorld.Whose) -> bool:
	return not told.is_empty() and told.all(func(v: Variant) -> bool: return v == float(whose))


func _line_checks() -> void:
	var f = await _his_fight(15)
	await _frames(4)
	var names := ["comic_line_you", "comic_line_enemies", "comic_line_flying", "comic_line_places"]
	var bowl := MeshInstance3D.new()   # (the Choir's glass, on an enemy)
	bowl.mesh = SphereMesh.new()
	bowl.material_override = load("res://assets/materials/choir/glass.tres")
	f.add_child(bowl)
	await _frames(2)
	var all_one: bool = _last_pass().get_shader_parameter(&"lines") == Vector4.ONE
	var own_black := func() -> Array: return ["slash", "his_slash", "shard_ink", "health_ink", "splash", "spray"].map(func(n: String) -> Variant: return _comic().effects._look(n).get_shader_parameter(&"line")) + [bowl.material_override.get_shader_parameter(&"line")]
	var wrong := []
	for i in names.size():
		_lab(names[i], 2.5)
		var want := Vector4.ONE
		want[i] = 2.5
		if _last_pass().get_shader_parameter(&"lines") != want:
			wrong.append([names[i], _last_pass().get_shader_parameter(&"lines")])
		if own_black.call() != [want.x, want.y, want.z, want.z, want.z, want.z, want.y]:
			wrong.append([names[i], own_black.call()])
		_lab(names[i], null)
	_check("comic: each of the four line settings changes its own group's line and no other, 1 is as it always was", all_one and wrong.is_empty() and _last_pass().get_shader_parameter(&"lines") == Vector4.ONE, [all_one, wrong])
	var looks := [[1.0, 1.0, 1.0, 1.0], [3.0, 1.0, 1.0, 1.0], [2.0, 3.0, 1.5, 1.0], [0.0, 0.0, 0.0, 0.0], [0.2, 0.5, 0.7, 3.0]].map(func(four: Array) -> Array: return ComicLook.rings(Array(four, TYPE_FLOAT, &"", null)))
	_lab("comic_line_enemies", 3.0)
	var told_far: bool = _last_pass().get_shader_parameter(&"rings") == Vector4(1.0, 2.0, 3.0, 0.0)
	_lab("comic_line_enemies", null)
	_check("comic: it looks for the lines as far as there are any and no further (once round for all four when they're as thick)", told_far and looks == [[1.0, 0.0, 0.0, 0.0, 0.0, 0.0], [1.0, 2.0, 3.0, 0.0, 0.0, 0.0], [1.0, 1.5, 2.0, 3.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0.2, 0.5, 0.7, 1.0, 2.0, 3.0]], [told_far, looks])
	var deaf := []
	for n: String in ["effects/slash", "effects/his_slash", "effects/shard_ink", "effects/health_ink", "effects/splash", "effects/spray", "big_mouth_drops", "world/choir_glass", "world/third_person/sword_arc", "keres/arc", "keres/hair"]:
		var path := SHADERS + n + ".gdshader"
		if n != "effects/his_slash" and (not FileAccess.file_exists(path) or not FileAccess.get_file_as_string(path).contains(ComicWorld.INKS)):
			deaf.append(n)
	_check("comic: what draws its own black line knows how thick it should be", deaf.is_empty(), deaf)
	bowl.free()
	var soft: Array[MeshInstance3D] = []   # (a bullet's streak, a flash: see-through too, each told by itself)
	for name: String in ["Streak", "Flash"]:
		var m := MeshInstance3D.new()
		m.name = name
		m.mesh = QuadMesh.new()
		m.material_override = Fx.stage.soft_line(Color.WHITE, 0.0) if name == "Streak" else Fx.stage.soft(Color.WHITE, 1.0)
		f.add_child(m)
		soft.append(m)
	await _frames(2)
	var not_told := []
	for i in names.size():
		_lab(names[i], 2.5)
		var is_now := soft.map(func(m: MeshInstance3D) -> Variant: return m.get_instance_shader_parameter(&"st_line"))
		if is_now != [2.5 if i == 2 else 1.0, 2.5 if i == 0 else 1.0]:
			not_told.append([names[i], is_now])
		_lab(names[i], null)
	var draw_it := ["soft_bullet", "soft_glow"].filter(func(n: String) -> bool: return FileAccess.get_file_as_string(SHADERS + "world/" + n + ".gdshader").count("st_line") >= 2)
	_check("comic: a bullet's streak has the line of what flies, the flash out of your gun yours", not_told.is_empty() and draw_it.size() == 2, [not_told, draw_it])
	for m in soft:
		m.free()

	var told := {"an enemy nobody drew": [_told(f), ComicWorld.Whose.ENEMY]}
	var up: Vector3 = f.global_position + Vector3(0, 6, 0)
	var orb := await _a_shot("res://resources/enemies/shots/orb.tres", up)
	told["a plain shot"] = [_told(orb), ComicWorld.Whose.FLIES]
	orb._look.tint(Color.CYAN)
	told["a shot sent back"] = [_told(orb), ComicWorld.Whose.FLIES]
	var its: ShaderMaterial = _comic().world._stood.filter(func(e: Array) -> bool: return e[0].get_ref() == orb._look.strokes[0])[-1][2]
	_check("comic: a shot you sent back has its new colour in the comic too", its.get_shader_parameter(&"colour") == orb._look.strokes[0].material_override.albedo_color, [its.get_shader_parameter(&"colour"), orb._look.strokes[0].material_override.albedo_color])
	orb.free()
	var nail := await _a_shot("res://resources/enemies/windbag/nail.tres", up)
	told["a shot that wears its enemy's drawing"] = [_told(nail), ComicWorld.Whose.FLIES]
	nail.free()
	var together: bool = ShotField.on
	ShotField.on = true
	var there := ShotField.fire(Fx.world(), load("res://resources/enemies/shots/orb.tres"), f, _p(), up, Vector3(0, 0.1, 0))
	await _frames(3)
	told["shots that fly together"] = [_told(Fx.world().get_meta(ShotField.HERE)) if there else [], ComicWorld.Whose.FLIES]
	ShotField.on = together
	Fx.shots.casing(up, Basis.IDENTITY, Vector3.ZERO, null)
	await _frames(2)
	told["a spent shell"] = [_told(Fx.shots.casings[-1]), ComicWorld.Whose.FLIES]
	Fx.tracer(up, up + Vector3.UP, Color.ORANGE, 1.0, 2.0)
	await _frames(2)
	told["a spark off your sword"] = [_told(Fx.stage).slice(-1), ComicWorld.Whose.FLIES]
	var rope := MeshInstance3D.new()   # (it has a file, and a colour in the Lab)
	rope.mesh = BoxMesh.new()
	var its_colour: StandardMaterial3D = HookRope.MATERIAL
	rope.material_override = its_colour
	_p().add_child(rope)
	await _frames(2)
	var was := its_colour.albedo_color
	its_colour.albedo_color = Color.CYAN
	await _frames(2)
	var on_it: Array = _comic().world._stood.filter(func(e: Array) -> bool: return e[0].get_ref() == rope)
	_check("comic: your rope has the colour the Lab says, at once", on_it.size() == 1 and on_it[0][2].get_shader_parameter(&"colour") == Color.CYAN, on_it)
	its_colour.albedo_color = was
	rope.free()
	BigMouthDrops.throw(up, Vector3.UP, 3, 2.0, Color.PURPLE, 1.0, 0.2)
	await _frames(2)
	var drops: ShaderMaterial = ComicWorld.made_of(BigMouthDrops._all)[0]
	_lab("comic_line_flying", 2.5)
	var thick: Variant = drops.get_shader_parameter(&"line")
	_lab("comic_look", false)
	_check("comic: a Big Mouth's drops have the line of what flies, and with the comic off their own again", thick == 2.5 and drops.get_shader_parameter(&"line") == 1.0, [thick, drops.get_shader_parameter(&"line")])
	_lab("comic_line_flying", null)
	_lab("comic_look", true)
	await _frames(4)
	_p().sword.hits._mark(up, Vector3.RIGHT, false)
	await _frames(2)
	told["the bright line your sword leaves across him"] = [_told(Fx.stage).slice(-1), ComicWorld.Whose.YOURS]
	var piece := MeshInstance3D.new()   # (a piece that came off him lies about in the world, under nobody)
	piece.mesh = BoxMesh.new()
	piece.material_override = StandardMaterial3D.new()
	PixelLook.part_of(piece, f.find_children("*", "MeshInstance3D", true, false)[0])
	var lies := Node3D.new()
	lies.add_child(piece)
	Fx.world().add_child(lies)
	await _frames(2)
	told["a piece that came off him"] = [_told(lies), ComicWorld.Whose.ENEMY]
	lies.free()
	var third = root.find_child("ThirdPerson", true, false)
	third.third_person = true
	await _frames(10)
	told["you from behind, and what you hold"] = [_told(third.body), ComicWorld.Whose.YOURS]
	var had: int = _p().arsenal.weapon
	await _hold_weapon(_p(), Weapons.slot_of(&"sword"))
	_lab("comic_line_you", 2.5)
	var cuts: int = third.body.arcs.drawn
	_p().sword.slash()
	await _until(func() -> bool: return third.body.arcs.drawn > cuts, 60)
	var her_own := {}   # (what draws its own black on her: the shader -> how thick it is told to be)
	for g: GeometryInstance3D in third.body.find_children("*", "GeometryInstance3D", true, false):
		for m in ComicWorld.made_of(g):
			if m is ShaderMaterial and g.is_visible_in_tree() and (m as ShaderMaterial).shader.code.contains(ComicWorld.INKS):
				her_own[(m as ShaderMaterial).shader.resource_path.trim_prefix(SHADERS)] = (m as ShaderMaterial).get_shader_parameter(&"line")
	_check("comic: the line round Keres' hair and round her cut is yours too", her_own == {"keres/hair.gdshader": 2.5, "keres/arc.gdshader": 2.5}, her_own)
	_lab("comic_line_you", null)
	await _until(func() -> bool: return not _p().sword.swinging(), 60)
	_p().arsenal.set_weapon(Weapons.slot_of(&"pistol"))
	await _frames(20)
	var flash: MeshInstance3D = third.body.get_node_or_null(^"Flash")
	_p().gun.view.flash.visible = true
	third.body._barrel()
	_lab("comic_line_you", 2.5)
	_check("comic: the flash out of your gun is yours from behind too: gold, with your line", flash != null and flash.visible and flash.get_instance_shader_parameter(&"st_warm") == 1.0 and flash.get_instance_shader_parameter(&"st_line") == 2.5, [flash, flash.visible if flash != null else null, flash.get_instance_shader_parameter(&"st_line") if flash != null else null])
	_lab("comic_line_you", null)
	_p().gun.view.flash.visible = false
	_p().arsenal.set_weapon(had)
	await _frames(20)
	third.third_person = false
	told["what you hold"] = [_told(_p()), ComicWorld.Whose.YOURS]
	for what: String in told:
		var is_right: bool = _all_say(told[what][0], told[what][1])
		_check("comic: the black line knows whose this is: %s" % what, is_right, told[what])
	var level: Node = root.find_child("Level", true, false)
	var stone: Array = _told(level.get_node("Geometry")) + _told(level.get_node("Hooks"))   # (nothing said = a place)
	_check("comic: ...and the Pit's walls and hooks are the place's", stone.size() > 40 and stone.all(func(v: Variant) -> bool: return v == 0.0 or v == -1.0), [stone.size(), stone])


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
		var shine: Array = root.find_children("*", "Decal", true, false).filter(func(d: Decal) -> bool: return d.cull_mask == 0 or d.has_node("ComicPool"))
		_check("comic: off in the middle of %s's fight, the pixel look is on all of it, and the blood on the floor is the game's own again" % DRAWN[mode], PixelLook.on and smooth == smooth_ones and shine.is_empty() and _drawn(root).is_empty(), [PixelLook.on, smooth, smooth_ones, shine.size(), _drawn(root).size()])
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


# What of him has wounds: [the piece, what its drawing is told: which row, how many].
func _hurt(of: Node) -> Array:
	return of.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.get_instance_shader_parameter(&"hurt") is Vector2 and m.get_instance_shader_parameter(&"hurt").y > 0.0)


# Cut or punched from in front, again and again, till it has a wound more.
func _hit_him(f, how: String, times := 6) -> bool:
	var player = _p()
	var w = _comic().wounds
	var was: int = w.many()
	for i in times:
		f.health.health = f.health.max_health
		_put(player, f.global_position + Vector3(0, 0.1, 1.9))
		await _frames(6)
		_aim_at(player, Combat.center(f))
		await _hitstop_over()
		if how == "cut":
			player.sword.swing.step = i % 3
			player.sword.since_end = 99.0
			player.sword.slash()
		else:
			player.fist.punch()
		await _frames(26)
		if w.many() > was:
			return true
	return false


# How bloody what you hold and wear is drawn: "sword/blade" -> 0..1.
func _on_you() -> Dictionary:
	var out := {}
	var yours: Dictionary = _comic().pieces.yours()
	for key: String in yours:
		if not key.begins_with("sword/") and not key.begins_with("player/"):
			continue
		out[key] = snappedf(float(yours[key].get_shader_parameter(&"st_bloody") if yours[key].get_shader_parameter(&"st_bloody") != null else 0.0), 0.001)
	return out


func _blood_checks() -> void:
	var w = _comic().wounds
	var fx = root.get_node("Fx")
	for mode: int in [17, 18, 20, 21, 29, 25]:
		var f = await _his_fight(mode)
		await _hold_weapon(_p(), Weapons.slot_of(&"sword"))
		if mode == 21:   # (out of the floor first)
			var slam := Combat.hit_info(&"hit", 0.06, f.global_position)
			slam.tags = PackedStringArray(["slam"])
			f.receive_hit(slam)
			await _frames(40)
			w.clean()
			fx.blood.clear()
		for n: Node in [f, f.get_node("Body/Rig")]:
			n.set_process(false)
			n.set_physics_process(false)
		f.set("situation", &"broken")   # (nothing of his guards)
		_check("comic: %s, a new try starts clean" % DRAWN[mode], w.many() == 0 and _hurt(f).is_empty() and w.sword == 0.0 and _on_you().values().max() == 0.0, [w.many(), _hurt(f).size(), w.sword, _on_you()])
		var cut := await _hit_him(f, "cut")
		var hurt := _hurt(f)
		var drawn: bool = hurt.all(func(m: MeshInstance3D) -> bool: return m.get_active_material(0).get_shader_parameter(&"st_wounds") == w.texture and m.get_active_material(0).shader.code.contains("st_wounded("))
		var rows := {}
		for m: MeshInstance3D in hurt:
			rows[m.get_instance_shader_parameter(&"hurt").x] = true
		var whole: int = _drawn(f).size() - hurt.size()   # (the Witness is five pieces: one cut can go through them all)
		_check("comic: %s cut: only what the blade went through has a wound, each piece its own, and its drawing shows it" % DRAWN[mode], cut and not hurt.is_empty() and (whole > 0 or mode == 25) and drawn and rows.size() == hurt.size(), [cut, hurt.size(), whole, drawn, rows.size()])
		if mode == 25:   # (marble: a mark, no blood)
			_check("comic: the Witness is stone: it's marked and no blood flies out of it", w._sheet.get_pixel(0, w._rows[0].at).a == 0.0 and fx.blood.flying() == 0, [w._sheet.get_pixel(0, w._rows[0].at), fx.blood.flying()])
			continue
		_check("comic: %s bled on your sword and on you" % DRAWN[mode], w.sword > 0.0 and w.you > 0.0 and _on_you().get("sword/blade", 0.0) > 0.0, [w.sword, w.you, _on_you()])
		if mode == 18:
			await _punch_checks(f)
			await _goes_with_it(f, hurt[0])
		if mode == 17:
			f.health.max_health = 1.0e5   # (he takes a few)
			await _spray_checks(f)
			await _whose_checks(f)


# Every spray and splash that comes while `what` goes on: [is it a spray, which way it flies, the colour of it].
func _bursts(what: Callable) -> Array:
	var out := []
	var count := func(n: Node) -> void:
		if n is BloodSplash:
			(func() -> void: out.append([n._time == BloodSplash.LONG_TIME, (n as Node3D).global_basis.x.normalized(), n.get_instance_shader_parameter(&"whose")])).call_deferred()   # (once it's all there)
	root.get_tree().node_added.connect(count)
	await what.call()
	root.get_tree().node_added.disconnect(count)
	return out


# A cut that lands throws blood along the way the blade went.
func _spray_checks(f) -> void:
	var ways := []
	var note := func(h: HitInfo, _r: HitResult) -> void: ways.append(h.cut.travel.normalized() if h.cut != null else Vector3.ZERO)
	f.hit_taken.connect(note)
	var out := await _bursts(func() -> void: await _hit_him(f, "cut"))
	f.hit_taken.disconnect(note)
	_check("comic: a cut that lands throws one spray of blood, the way the blade went", ways.size() >= 1 and out.size() == ways.size() and range(out.size()).all(func(i: int) -> bool: return out[i][0] and out[i][1].dot(ways[i]) > 0.999), [out, ways])
	_lab("comic_cut_spray", 0.0)
	var hit := [false]
	var none := await _bursts(func() -> void: hit[0] = await _hit_him(f, "cut"))
	_lab("comic_cut_spray", 1.0)
	_check("comic: Cut Spray at 0: the wound, but no spray", hit[0] and none.is_empty(), [hit, none])


# What it bleeds has one colour, in its own file: slime, oil, or nothing at all.
func _whose_checks(f) -> void:
	var w = _comic().wounds
	var fx = root.get_node("Fx")
	var look: WoundLook = f.def.wounds
	var had := [look.color, look.blood]
	var slime := Color(0.07, 0.17, 0.03)
	var is_ := Vector3(slime.srgb_to_linear().r, slime.srgb_to_linear().g, slime.srgb_to_linear().b)
	var same := func(v: Variant) -> bool: return v is Vector3 and v.distance_to(is_) < 0.001
	w.clean()
	fx.blood.clear()
	look.color = slime
	var pieces: ComicPieces = _comic().pieces
	pieces._look("player/hand_fist_l")   # (the hunter's: nobody wears it here)
	var flew := []
	var out := await _bursts(func() -> void:
		await _hit_him(f, "cut")
		await _hit_him(f, "punch"))
	for d in fx.blood._drops:
		flew.append(d.color)
	var row: Color = w._sheet.get_pixel(1, w._rows[0].at) if not w._rows.is_empty() else Color.BLACK
	var yours: Dictionary = pieces.yours()
	var on_you: Array = ["sword/blade", "player/hand_fist_l"].filter(func(k: String) -> bool: return yours.has(k)).map(func(k: String) -> Variant: return yours[k].get_shader_parameter(&"st_whose"))
	_check("comic: one that bleeds slime: its wounds, the spray, the splash, the drops, your sword and your fist have its colour", same.call(Vector3(row.r, row.g, row.b)) and out.size() >= 2 and out.any(func(o: Array) -> bool: return o[0]) and out.any(func(o: Array) -> bool: return not o[0])
		and out.all(func(o: Array) -> bool: return same.call(o[2])) and not flew.is_empty() and flew.all(func(c: Color) -> bool: return c.is_equal_approx(slime)) and on_you.size() == 2 and on_you.all(same), [row, out, flew.size(), on_you])
	var pool: Decal = fx.blood.pool(f.global_position, 2.0, 0.1, f.blood_color())
	await _frames(3)
	_check("comic: and the pool under it (drawn as the drops are: the game's own shows nothing)", pool.has_node("ComicPool") and same.call(pool.get_node("ComicPool").get_instance_shader_parameter(&"whose")) and pool.cull_mask == 0, [pool.get_children(), pool.cull_mask])
	look.blood = 0.0
	w.clean()
	fx.blood.clear()
	var landed: int = fx.blood.landed   # (counts on)
	var hit := [false, false]
	var none := await _bursts(func() -> void:
		hit[0] = await _hit_him(f, "cut")
		hit[1] = await _hit_him(f, "punch"))
	f.bleed(f.global_position + Vector3.UP, Vector3.UP, 10, 3.0)
	_check("comic: one that has no blood: it's marked, and nothing flies out of it or gets on you", hit == [true, true] and none.is_empty() and fx.blood.flying() == 0 and fx.blood.landed == landed and _on_you().values().max() == 0.0, [hit, none, fx.blood.flying(), fx.blood.landed - landed, _on_you()])
	fx.blood.clear()
	f.receive_hit(Combat.hit_info(&"hit", 1.0e7, f.global_position + Vector3.UP * 1.5))
	await _until(func() -> bool: return not DeadBodies.all.is_empty(), 120)
	var dead: DeadBody = DeadBodies.all.back() if not DeadBodies.all.is_empty() else null
	await _frames(60)
	_check("comic: dead it bleeds the same as alive: that colour, and here nothing at all, no pool under it either", f.health.is_dead and dead != null and dead.blood_is == slime and fx.blood.flying() == 0 and fx.blood.landed == landed and fx.blood.pools.is_empty(), [f.health.is_dead, dead, dead.blood_is if dead != null else null, fx.blood.flying(), fx.blood.landed - landed, fx.blood.pools.size()])
	look.color = had[0]
	look.blood = had[1]
	fx.blood.clear()


# Your fist: a mark of its own where you look, a splash, a bloody hand.
func _punch_checks(f) -> void:
	var w = _comic().wounds
	var fx = root.get_node("Fx")
	w.clean()
	fx.blood.clear()
	var splashes := [0]
	var count := func(n: Node) -> void: splashes[0] += int(n is BloodSplash)
	root.get_tree().node_added.connect(count)
	var where := []
	for high: float in [1.1, 1.9]:
		_put(_p(), f.global_position + Vector3(0, 0.1, 1.9))
		await _frames(6)
		_aim_at(_p(), f.global_position + Vector3.UP * high)
		await _frames(2)
		where.append(Combat.looked_at(f, _p().camera.global_transform).y - f.global_position.y)
	var hit := await _hit_him(f, "punch")
	var r = w._rows[0] if hit else null
	var kind: float = w._sheet.get_pixel(w.FIRST + 3, r.at).a if hit else 0.0
	var drops: int = fx.blood.flying() + fx.blood.landed
	_check("comic: a punch leaves a fist's mark, a splash bursts out round it, far more flies than a few drops, and it's your left hand that gets bloody", hit and kind >= 6.0 and splashes[0] >= 1 and drops > 30 and w.hands.l > 0.0 and w.hands.r == 0.0 and w.sword == 0.0, [hit, kind, splashes[0], drops, w.hands, w.sword])
	_check("comic: a punch goes in where you look, not in the middle of him", where[1] - where[0] > 0.4, where)
	splashes[0] = 0
	_lab("comic_punch_splash", 0.0)
	var again := await _hit_him(f, "punch")
	_check("comic: Punch Splash at 0: the mark, but no splash", again and splashes[0] == 0, [again, splashes[0]])
	_lab("comic_punch_splash", 1.0)
	root.get_tree().node_added.disconnect(count)
	await _hitstop_over()


# What becomes of a wound: cut in two, the switches, another skin, a new try.
func _goes_with_it(f, _piece: MeshInstance3D) -> void:
	var w = _comic().wounds
	await _hit_him(f, "cut")
	var one: MeshInstance3D = _hurt(f)[0]
	var told: Vector2 = one.get_instance_shader_parameter(&"hurt")
	var half := MeshInstance3D.new()
	half.mesh = one.mesh
	half.material_override = one.get_active_material(0)
	f.add_child(half)
	PixelLook.part_of(half, one)
	_check("comic: a piece cut out of him has his wounds", half.get_instance_shader_parameter(&"hurt") == told, [half.get_instance_shader_parameter(&"hurt"), told])
	half.free()
	var many: int = w.many()
	_lab("comic_blood", false)
	await _frames(2)
	var off := [one.get_active_material(0).get_shader_parameter(&"st_wounds"), _on_you().values().max()]
	var none := not await _hit_him(f, "cut", 2)
	_lab("comic_blood", true)
	await _frames(2)
	_check("comic: Blood off: none on him, none on you, and no new ones; on again they're back", off == [null, 0.0] and none and w.many() == many and one.get_active_material(0).get_shader_parameter(&"st_wounds") == w.texture and _on_you().get("sword/blade", 0.0) > 0.0, [off, none, many, w.many()])
	# the floor's: seen in the comic, also after the pixel look's own settings are put on once more (as every place that loads does)
	var fx = root.get_node("Fx")
	_spill(f.global_position)
	await _frames(2)
	var seen := func() -> Array: return [fx.blood._marks.material_override.get_shader_parameter(&"whole_try_ones") != false, fx.blood._where.size() > 0, Blood.stays() == Blood.A_WHOLE_TRY]
	var before_that: Array = seen.call()
	var px = root.get_node("Look").pixels
	px.pixel_blood = false
	px.pixel_blood = true
	px.stands_back = px.stands_back
	await _frames(2)
	_check("comic: the blood on the floor stays there and is seen, also when the pixel look's settings are put on again", before_that == [true, true, true] and seen.call() == before_that, [before_that, seen.call()])
	w.wears(one, ShaderMaterial.new())
	_check("comic: what's under a skin that came off is whole", one.get_instance_shader_parameter(&"hurt") == Vector2.ZERO and w.many() < many, [one.get_instance_shader_parameter(&"hurt"), many, w.many()])
	var run = get_first_node_in_group("run")
	var before: int = run.get_instance_id()
	run.restart()
	await _another(before)
	await _frames(4)
	_check("comic: a new try: no wounds, no blood on you", w.many() == 0 and w._rows.is_empty() and w._running.is_empty() and w.sword == 0.0 and w.you == 0.0 and w.hands == {"l": 0.0, "r": 0.0} and _on_you().values().max() == 0.0, [w.many(), w.sword, w.you, w.hands, _on_you()])


func _files(at: String, end: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in ResourceLoader.list_directory(at):
		if f.ends_with("/"):
			out.append_array(_files(at + f, end))
		elif f.ends_with(end):
			out.append(at + f)
	return out


# A shader with what it includes, and without its comments.
func _whole(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("#include"):
			var other := line.get_slice("\"", 1)
			out.append("" if other.ends_with("/kind.gdshaderinc") else _whole(other))
		else:
			out.append(line.get_slice("//", 0))
	return "\n".join(out)


# What isn't in memory yet of what these are drawn with: each piece's paints and its shape.
func _unread(pieces: ComicPieces, who: String) -> Array:
	if not pieces._asked.has(who):
		return [who + ": nobody asked"]
	return Array(pieces._asked[who][1]).filter(func(key: String) -> bool: return not pieces._looks.has(key) and [ComicPieces.LOOKS + key + ".tres", ComicPieces.OUR_MODELS + key + ".res"].any(
		func(path: String) -> bool: return ResourceLoader.exists(path) and not BackgroundReader._kept.has(path)))


# The drawings of who comes in the wave that this seed picks.
func _drawn_in_wave(a, with_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = with_seed
	a.layouts.another(rng)   # (it draws this first, too: EndlessArena._change)
	var out := {}
	for e in a.rules.plan.pick(a.rules.start_at, a.rules.points(a.rules.start_at, 1), rng):
		for who: String in ComicPieces.folders_of(e.scene):
			out[who] = true
	return out


# As if you had never seen these.
func _never_seen(pieces: ComicPieces) -> void:
	for who: String in pieces._asked.keys():
		if not who in ComicPieces.YOURS:
			for key: String in pieces._asked[who][1]:
				BackgroundReader.forget(ComicPieces.LOOKS + key + ".tres")
				BackgroundReader.forget(ComicPieces.OUR_MODELS + key + ".res")
				pieces._looks.erase(key)
			pieces._asked.erase(who)


func _ahead_checks() -> void:
	await _switch_mode(33, 20)
	_p().invulnerable = true
	var a = get_first_node_in_group("run").fight
	var pieces: ComicPieces = _comic().pieces
	a.rules.start_at = 10   # (enough points for several kinds; who comes is chance, so: a wave with three that are drawn)
	var with_seed: int = range(1, 200).filter(func(s: int) -> bool: return _drawn_in_wave(a, s).size() >= 3).front()
	await _until(func() -> bool:   # (what's in your hands is still being read as the place comes in)
		OS.delay_msec(8)
		return not BackgroundReader.busy(), 1200)
	_never_seen(pieces)
	var in_memory: Array = pieces._looks.keys()
	a._rng.seed = with_seed
	a._change()
	var waits: bool = BackgroundReader.busy() and not BackgroundReader.holds_up()
	var kinds := {}
	for e in a._to_come:
		for who: String in ComicPieces._drawn_in[e.scene.resource_path]:
			kinds[who] = false
	var before := in_memory.filter(func(k: String) -> bool: return kinds.has(k.get_base_dir()))
	var asked: Array = kinds.keys().filter(func(who: String) -> bool: return pieces._asked.has(who))
	_check("comic ahead: as a wave is picked, what its enemies are drawn with starts being read, and none of it was there before", before.is_empty() and kinds.size() >= 3 and asked.size() == kinds.size(), [before, kinds.keys(), asked])
	_check("comic ahead: you leave now: the black screen doesn't wait for them", waits, [BackgroundReader._on, BackgroundReader._waiting.size()])
	# Each one as it comes in, before it's dressed.
	var late := []
	var told := {}
	var come := [0]
	await _until(func() -> bool:
		OS.delay_msec(8)   # (a test runs faster than the clock, the disk does not)
		for arrival in a._arrivals:
			if not told.has(arrival):
				told[arrival] = true
				arrival.came.connect(func(_f: Fighter) -> void:
					come[0] += 1
					for who: String in ComicPieces._drawn_in[arrival.file]:
						kinds[who] = true
						late.append_array(_unread(pieces, who)))
		return come[0] > 0 and kinds.values().all(func(seen: bool) -> bool: return seen), 2400)
	_check("comic ahead: when they come in, all of it is read already", come[0] >= kinds.size() and kinds.values().all(func(seen: bool) -> bool: return seen) and late.is_empty(), [come[0], kinds, late.slice(0, 6)])
	await _frames(3)
	# One nobody told of (a friend's game sends it): as its sign comes.
	_never_seen(pieces)
	var alone: PackedScene = load("res://scenes/enemies/witness.tscn")
	a._left = 1e9
	a.sends(alone, a.global_position + Vector3(0, 1, 6), 1.0, true)
	var at_its_sign: bool = pieces._asked.has("witness")
	var there := [null]
	a._arrivals.back().came.connect(func(_f: Fighter) -> void: there[0] = _unread(pieces, "witness"))
	await _until(func() -> bool:
		OS.delay_msec(8)
		return there[0] != null, 300)
	_check("comic ahead: one that nobody told of is read as its sign comes", at_its_sign and there[0] == [], [at_its_sign, there[0]])
	await _frames(3)
	# A new try, then two other places.
	var chest: String = Array(pieces._asked["witness"][1]).filter(func(k: String) -> bool: return pieces._looks.has(k) and pieces._looks[k][1] != null)[0]
	var its_shape: Mesh = pieces._looks[chest][1]
	var its_paints: String = pieces._looks[chest][0].resource_path
	a.retry()
	await _frames(10)
	var again: bool = pieces._looks.has(chest) and pieces._looks[chest][1] == its_shape
	await _switch_mode(24, 20)
	var next_door: bool = pieces._asked.has("witness")
	await _switch_mode(22, 20)
	var left: Array = pieces._looks.keys().filter(func(k: String) -> bool: return k.begins_with("witness/"))
	var kept: Array = BackgroundReader._kept.keys().filter(func(p: String) -> bool: return p.contains("comic/witness/"))
	_check("comic ahead: a new try has the same drawings, nothing is read again; two places on they're let go of", again and next_door and left.is_empty() and kept.is_empty() and not ResourceLoader.has_cached(its_paints) and not pieces._asked.has("witness"),
		[again, next_door, left, kept, ResourceLoader.has_cached(its_paints)])
	# A group of a level that comes in later.
	_never_seen(pieces)
	var g := EnemyGroup.new()
	var e := PackEntry.new()
	e.fighter = load("res://scenes/enemies/hatchling.tscn")
	g.pack = [e] as Array[PackEntry]
	g.trigger = EnemyGroup.Trigger.CALLED
	root.add_child(g)
	_check("comic ahead: a group that comes in later has its drawings read as the level starts, by its shapes (a Hatchling is drawn in the Deepmouth's)", pieces._asked.has("deepmouth"), pieces._asked.keys())
	g.queue_free()
	# Off: nothing is read for it.
	_never_seen(pieces)
	_lab("comic_look", false)
	ComicLook.expect(alone)
	var none: bool = not pieces._asked.has("witness")
	_lab("comic_look", true)
	_check("comic ahead: with the comic off nothing of it is read", none, pieces._asked.keys())
	# Off in the middle of a fight: he wears the game's own shapes again, and those are ready to be cut too.
	var he = get_first_node_in_group("run").fight.all_fighters()[0]
	var worn := func() -> Array: return he.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null).map(func(m: MeshInstance3D) -> Mesh: return m.mesh)
	var drawn: Array = worn.call().filter(func(m: Mesh) -> bool: return m.resource_path.begins_with(MODELS))
	for m: Mesh in drawn:
		var own := load(ComicPieces.MODELS + m.resource_path.trim_prefix(MODELS)) as Mesh
		if own.has_meta(&"cut_points"):
			own.remove_meta(&"cut_points")
	_lab("comic_look", false)
	var his: Array = worn.call().filter(func(m: Mesh) -> bool: return ComicPieces.redraws(m))
	_lab("comic_look", true)
	# ...and those of who comes in later: the game's own are read as the level starts, though the comic is on.
	var chest_own := load("res://assets/models/headsman/chest.res") as Mesh
	chest_own.remove_meta(&"cut_points")
	FighterWarmup.get_ready(load("res://scenes/enemies/headsman.tscn"))
	_check("comic ahead: ...and of who comes in later too: they're read as the level starts, though the comic is on", ComicPieces.redraws(chest_own) and chest_own.has_meta(&"cut_points"))
	_check("comic ahead: switched off in the middle of a fight, the game's own shapes are ready to be cut at once", drawn.size() > 1 and his.size() == drawn.size() and his.all(func(m: Mesh) -> bool: return m.has_meta(&"cut_points")),
		[drawn.size(), his.size(), his.filter(func(m: Mesh) -> bool: return not m.has_meta(&"cut_points")).size()])
	# VERTIGO comes next: what stands in for its plain materials is made while you're still somewhere else, not in the frame it's built in.
	ComicWorld._plain.clear()
	SceneLoader.warm_mode(Modes.VERTIGO)
	var world: ComicWorld = _comic().world
	await _until(func() -> bool:
		OS.delay_msec(4)
		return not BackgroundReader.busy() and not Array(world._to_come).any(func(p: String) -> bool: return p.begins_with(ComicWorld.WORLD)), 1500)
	var ready_then: Array = ComicWorld._plain.keys()
	await _switch_mode(Modes.VERTIGO, 20)
	var too_late: Array = ComicWorld._plain.keys().filter(func(p: String) -> bool: return not p in ready_then and p.ends_with("cull_back.gdshader"))
	_check("comic ahead: what stands in for VERTIGO's plain materials is made before it comes in", ready_then.size() >= 10 and too_late.is_empty() and ComicWorld._plain.size() <= ready_then.size() + 2, [ready_then.size(), too_late, ComicWorld._plain.size()])
	_check("comic: in VERTIGO it follows only the materials whose colour may change, not every sign's board", world._living.size() > 0 and world._living.size() < 100, world._living.size())
	await _mode_back(10)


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
	# Cut or burnt, an enemy's shape isn't read back from the graphics card: its points are in its file, and they're that shape's.
	var tool: GDScript = load("res://tools/comic/drawings/into_game.gd")
	var not_its := []
	var with_points := 0
	for path in _files(MODELS, ".res"):
		if not tool.gets_cut(path.trim_prefix(MODELS).get_slice("/", 0)):
			continue
		var m := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh   # (as it is in its file, not as the game holds it)
		var kept: Variant = m.get_meta(&"cut_points", null) if m.get_meta(&"cut_shape", null) == BodyCutter._shape_of(m) else null
		m.remove_meta(&"cut_points")
		var is_now := BodyCutter.points_of(m)
		with_points += 1
		if kept != is_now or is_now.is_empty() or is_now[0]["v"].is_empty():
			not_its.append(path.trim_prefix(MODELS))
	_check("comic: the shape of an enemy that gets cut or burnt has its points in its file, and they are that shape's (into_game.gd points=1)", not_its.is_empty() and with_points > 80, [not_its.slice(0, 8), with_points])
	# Burning: of a finely made one only some of its faces are looked at, yet it burns as much as a rough one of the same size.
	var fine := PlaneMesh.new()
	fine.size = Vector2.ONE
	fine.subdivide_width = 60
	fine.subdivide_depth = 60
	var plain := PlaneMesh.new()
	plain.size = Vector2.ONE
	var burns := BurntBody.new()
	burns._look = BurntKillLook.new()
	burns._look.flakes = 4000
	var two: Array[MeshInstance3D] = []
	for m: Mesh in [fine, plain]:
		two.append(MeshInstance3D.new())
		two[-1].mesh = m
		two[-1].position.x = -10.0 if m == fine else 10.0
	burns._find_spots(two)
	var on_fine := Array(burns._spots).filter(func(at: Vector3) -> bool: return at.x < 0.0).size() / float(maxi(burns._spots.size(), 1))
	_check("comic: a finely made body burns as much as a rough one", burns._spots.size() == 4000 and absf(on_fine - 0.5) < 0.05, [burns._spots.size(), on_fine])
	for m in two:
		m.free()
	burns.free()
	# As new as the game's own shaders: written from what they say now.
	var w := Writer.new()
	var old := []
	for path: String in w.list():
		var made: String = w.make(path, w.list()[path])
		var is_now := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if is_now.begins_with(Writer.SAYS) and is_now.substr(is_now.find("\n") + 1) != made or is_now == "" and made != "":
			old.append(path.trim_prefix(SHADERS))
	_check("comic: its versions of the game's shaders are written from what those say now", old.is_empty() and w.list().size() > 150 and w.problems.is_empty(), [old.slice(0, 8), w.problems.slice(0, 5)])
	# The black line goes by whose a thing is, so all that's solid says it (a natural direction can look like any of them). Not what's rougher than 0.77: a hall's own paint.
	var silent := []
	var solid := 0
	for path in _files(SHADERS, ".gdshader"):
		var text := _whole(path)
		if not text.contains("shader_type spatial") or path.contains("/screen") or RegEx.create_from_string("\\bALPHA\\s*[=*]|blend_(add|mul|sub)").search(text) != null:
			continue
		solid += 1
		var roughs := RegEx.create_from_string("\\bROUGHNESS = [^;]+").search_all(text)
		var rough := roughs[-1].get_string() if not roughs.is_empty() else "" if text.contains("put(ALBEDO, ROUGHNESS") or text.contains(", ALBEDO, ROUGHNESS);") else "ROUGHNESS = 1.0"   # (what it ends as; your body's is put by coat.gdshaderinc, Keres' by keres/paint.gdshaderinc: 0.54 to 0.76)
		var unheard := RegEx.create_from_string("0\\.(7[89]|8\\d?|9\\d?)\\b|= 1\\.0").search(rough) != null
		if text.contains("= kind_said("):
			if unheard:
				silent.append([path.trim_prefix(SHADERS), "says it with a roughness the last pass doesn't listen to", rough])
			if not text.contains("unshaded") and not text.contains("dot(st_true"):
				silent.append([path.trim_prefix(SHADERS), "its light sees the little turn"])
		elif not text.contains("= kind_said") and not unheard and not path.ends_with("/no_room.gdshader"):
			silent.append([path.trim_prefix(SHADERS), "says nothing"])
	_check("comic: every solid thing says whose it is (kind.gdshaderinc)", silent.is_empty() and solid > 100, [silent.slice(0, 8), solid])
	# "dont use that holes thing": nothing in it is made of dots.
	var holes := []
	for path in _files(SHADERS, ".gdshader"):
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["dither", "bayer", "halftone"]:
			if text.to_lower().contains(word):
				holes.append([path.trim_prefix(SHADERS), word])
	_check("comic: nothing in it is made of dots or holes", holes.is_empty(), holes.slice(0, 8))
