extends "res://tests/helpers/fight_suite.gd"
## The pixel look (PixelLook, docs/pixel_look.md): where it's on, that all of it goes back when it's off, the blood that stays, the HUD's letters.

const BLADE := 29
const PIT := {17: "Rawhide", 18: "the Headsman", 20: "the Family Reunion"}   ## the Pit's fights that are painted


func sections() -> Array:
	return [
		section("pixellook", "The pixel look: on in the Blade's fight, and switched off every last thing is as it was", func() -> void: await _switch_checks()),
		section("pixelplaces", "The pixel look: only in places painted for it, through every phase, a new try and leaving", func() -> void: await _place_checks()).on_main(),
		section("pixelblood", "The pixel look: who you cut bleeds and it stays, till the next try", func() -> void: await _blood_checks()).on_main(),
		section("pixelpit", "The pixel look: the Pit and who's painted in it, everybody's own wounds, a dead body that comes apart", func() -> void: await _pit_checks()).on_main(),
		section("pixelwounds", "The pixel look: a wound is where you hit, and stays with the body: in pieces, cut, the look off and on around it", func() -> void: await _wound_checks()).on_main(),
		section("pixelred", "The pixel look: the Blade burns red in his own drawing, exactly when and as long as he ever did", func() -> void: await _red_checks()).on_main(),
		section("pixelstrips", "The pixel look: the Blade's strips of hide hang on him, burn with him, and fall off with his hide", func() -> void: await _strip_checks()).on_main(),
		section("pixelhud", "The pixel look: the HUD's letters, and a crosshair as big as it always is", func() -> void: await _hud_checks()),
		section("pixelfiles", "The pixel look: every painted file is whole, and paints something there is", func() -> void: _file_checks()),
	]


func _pixels():
	return root.get_node("Look").pixels


# As the player does it, in the Lab.
func _lab(setting: String, v: Variant) -> void:
	root.get_node("Lab").set_value("Pixel look", setting, v)


# The next fight is up (`old`: the one before, by its id: it's gone by then).
func _another(old: int) -> bool:
	return await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.get_instance_id() != old and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 600)


# The Blade's fight up, he stands still.
func _his_fight(mode := BLADE):
	await _switch_mode(mode, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 600)
	await _countdown_over()
	var f = get_first_node_in_group("run").fight.all_fighters()[0]
	await _until(func() -> bool: return f.is_visible_in_tree() and f.can_process(), 400)
	f.brain_on = false
	f.cancel_move()
	_p().invulnerable = true
	return f


# Everything the look can touch: what each thing in the world wears and how its materials are, how every word and box is written.
func _all_there_is() -> Dictionary:
	var out := {}
	for m: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var wears := [m.material_override]
		if m is MeshInstance3D:
			for i in m.get_surface_override_material_count():
				wears.append(m.get_surface_override_material(i))
				wears.append(m.get_active_material(i))
		out[[m.get_instance_id(), "wears"]] = wears
		for w: Variant in wears:
			if w is StandardMaterial3D:
				out[[w.get_instance_id(), "is"]] = [w.albedo_texture, w.texture_filter, w.uv1_triplanar, w.uv1_scale, w.normal_enabled, w.roughness_texture, w.emission_texture, w.emission_operator]
				if w.albedo_texture is GradientTexture2D:
					out[[w.albedo_texture.get_instance_id(), "size"]] = [w.albedo_texture.width, w.albedo_texture.height]
	for d: Node in root.find_children("*", "Decal", true, false):
		out[[d.get_instance_id(), "shows"]] = [d.texture_albedo, d.texture_normal, d.texture_orm, d.texture_emission]
	for c: Node in root.find_children("*", "Control", true, false):
		var row := [c.theme, c.texture_filter, c.scale]
		for f: StringName in PixelMenus.FONTS:
			row.append_array([c.has_theme_font_override(f), c.get_theme_font(f), c.has_theme_font_size_override(f + "_size"), c.get_theme_font_size(f + "_size")])
		for b: StringName in PixelMenus.BOXES:
			row.append_array([c.has_theme_stylebox_override(b), c.get_theme_stylebox(b)])
		for i: StringName in PixelMenus.ICONS:
			row.append_array([c.has_theme_icon_override(i), c.get_theme_icon(i)])
		out[[c.get_instance_id(), "is written"]] = row
	for l: Node in root.find_children("*", "CanvasLayer", true, false):
		out[[l.get_instance_id(), "is drawn on"]] = [l.get_viewport() if l.custom_viewport == null else l.custom_viewport]
	out[["the screen", "units"]] = [root.content_scale_size]
	out[["the game", "writes with"]] = [ThemeDB.fallback_font]
	return out


func _not_the_same(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k: Array in a:
		if b.has(k) and a[k] != b[k]:
			var o: Object = instance_from_id(k[0]) if k[0] is int else null
			out.append("%s %s" % [str(root.get_path_to(o)) if o is Node else str(o) if o != null else k[0], k[1]])
	return out


func _switch_checks() -> void:
	var px = _pixels()
	var f = await _his_fight()
	await _hold_weapon(_p(), Weapons.slot_of(&"sword"))
	_lab("pixel_look", false)
	await _frames(20)
	_check("pixels: switched off, the Blade's fight has none", not PixelLook.on and not PixelHud.on and px.world.sets.size() > 0)
	paused = true   # (nothing but the switch changes anything)
	for i in 3:
		await process_frame
	var before := _all_there_is()
	_lab("pixel_look", true)
	for i in 3:
		await process_frame
	var during := _all_there_is()
	var changed := _not_the_same(before, during)
	var worn := func(what: String) -> int: return changed.filter(func(s: String) -> bool: return s.ends_with(what)).size()
	_check_all("pixels: switched on in the middle of it, the world, the HUD and the menus have it at once",
		{"it's on": PixelLook.on and PixelHud.on, "the world": worn.call("wears") > 30, "plain materials": worn.call(" is") > 3, "words and boxes": worn.call("is written") > 40, "the HUD is drawn small": worn.call("is drawn on") >= 2,
			"him": not PixelMenus._layer_of(f) and f.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.get_active_material(0) is ShaderMaterial and (m.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"view_at") != null if m.mesh != null and m.mesh.get_surface_count() > 0 else false)},
		{"changed": changed.size(), "worn": worn.call("wears")})
	_lab("pixel_look", false)
	for i in 4:
		await process_frame
	var left := _not_the_same(before, _all_there_is())
	_check("pixels: switched off again, every single thing is as it was", not PixelLook.on and left.is_empty() and before.size() > 300, [before.size(), left.slice(0, 8)])
	paused = false
	# what comes while it's on gets it too, and gives it back
	_lab("pixel_look", true)
	await _frames(3)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	var plain := StandardMaterial3D.new()
	box.material_override = plain
	root.add_child(box)
	var bare := StandardMaterial3D.new().duplicate() as StandardMaterial3D
	await _frames(3)
	var got := plain.albedo_texture != null and plain.texture_filter != bare.texture_filter
	_lab("pixel_look", false)
	await _frames(3)
	_check("pixels: a thing that comes in the middle of it gets it, and gives it back", got and plain.albedo_texture == null and plain.texture_filter == bare.texture_filter and plain.uv1_scale == bare.uv1_scale and not plain.uv1_triplanar, [got, plain.albedo_texture])
	box.queue_free()


func _place_checks() -> void:
	var painted := []
	for path: String in _files_in("res://resources/modes", ".tres", 10):
		var info := load(path) as ModeInfo
		if info != null and info.painted != "":
			painted.append(info.id)
			if not load(info.painted) is PaintedSet:
				_check("pixels: what a place says is painted for it is there", false, path)
	painted.sort()
	_check("pixels: painted so far are the Blade's three fights and three of the Pit's", painted == [17, 18, 20, 29, 30, 31], painted)
	await _mode_back(20)
	_check("pixels: a place that isn't painted looks as it always did", not PixelLook.on and _pixels().pixel_look and not PixelHud.on)
	var off := []   # (the frames it was off where it should be on)
	var f = await _his_fight()
	var started := PixelLook.on
	var arena = get_first_node_in_group("run").fight
	var loose = arena.get_node("LooseFloor")
	var halls_floor: Array = arena.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.find_parent("LooseFloor") == null and PixelLook.own(m.material_override) == loose.floor_look.look())
	Fx.blood.clear()
	for i in 20:
		Fx.blood.mark(loose.global_position + Vector3(i - 10, 0, 5), Vector3.UP, Vector3.RIGHT, 0.1, 0.0, Color.DARK_RED)
	var lay: int = Fx.blood._where.size()
	var fall := {"the old floor is gone": false, "the blood is on the floor": false, "deep": 0.0}
	var count := func() -> void:
		if not PixelLook.on and get_first_node_in_group("run") != null:   # (between two tries there's a moment with no place at all, in the dark)
			off.append(Engine.get_process_frames())
	process_frame.connect(count)
	for part: float in [0.6667, 0.3333]:   # (into the next phase)
		var was: int = f.phase
		f.health.health = f.health.max_health * part + 2.0
		f.take_hit(20.0, f.global_position + Vector3.UP * 1.4)
		f.brain_on = true
		await _until(func() -> bool:
			if is_instance_valid(loose) and loose.is_inside_tree() and loose.falling:
				var down: float = loose.global_position.y - loose.top().y
				if down > 1.0 and fall.deep < 1.0:
					fall["the old floor is gone"] = halls_floor.size() > 5 and not halls_floor.any(func(m: MeshInstance3D) -> bool: return m.visible)
					fall["the blood is on the floor"] = absf(Fx.blood._sunk() - down) < 1.0 and Fx.blood._sunk() > 0.5
				fall.deep = maxf(fall.deep, down)
			return f.phase > was, 900)
		f.brain_on = false
		if part > 0.5:
			await _frames(3)
			_check_all("pixels: his floor falls with the blood on it, and it lies on the next floor as it did", {"the old floor is gone": fall["the old floor is gone"], "the blood is on the floor": fall["the blood is on the floor"],
				"it fell": fall.deep > 5.0, "it lies again": Fx.blood._sunk() == 0.0, "none got lost": lay == 20 and Fx.blood._where.size() >= lay}, {"halls floor": halls_floor.size(), "deep": fall.deep})
	var reached: int = f.phase
	var run = get_first_node_in_group("run")
	var first: int = run.get_instance_id()
	run.restart()
	var again := await _another(first)
	process_frame.disconnect(count)
	_check("pixels: on from the first frame of his fight through all three phases and a new try", started and reached == 3 and again and off.is_empty(), [started, reached, again, Engine.get_process_frames(), off])
	await _mode_back(20)
	_check("pixels: gone when you leave", not PixelLook.on and not PixelHud.on and ThemeDB.fallback_font != PixelHud.STRONG)


func _blood_checks() -> void:
	var px = _pixels()
	var f = await _his_fight()
	var player = _p()
	await _hold_weapon(player, Weapons.slot_of(&"sword"))
	var marks := func() -> int: return px.wounds.sheets.reduce(func(n: int, s: WoundSheet) -> int: return n + s.many, 0)
	_check("pixels: a new try starts clean", marks.call() == 0 and px.wounds.sword == 0.0 and not px.wounds._pieces.is_empty(), [marks.call(), px.wounds.sword])
	# he's stopped in the middle of fighting: standing there with nothing to do he'd parry every cut
	f.brain_on = true
	f.notice()
	await _frames(120)
	await _until(func() -> bool: return f.situation == &"fight", 600)
	for n: Node in [f, f.get_node("Body/Rig")]:
		n.set_process(false)
		n.set_physics_process(false)
	var cut_him := func(times: int) -> int:
		var landed := 0
		for i in times:
			f.health.health = f.health.max_health
			_put(player, f.global_position + Vector3(0, 0.1, 1.6))
			await _frames(6)
			_aim_at(player, f.global_position + Vector3.UP * 1.3)
			player.sword.swing.step = 0
			player.sword.since_end = 99.0
			player.sword.slash()
			await _frames(34)
			landed += int(f.health.health < f.health.max_health)
		return landed
	var hits: int = await cut_him.call(6)
	var after: int = marks.call()
	var black := func() -> int:   # (the slit of an open wound: a scratch has none)
		var n := 0
		for s: WoundSheet in px.wounds.sheets:
			n += s._image.get_data().count(WoundSheet.THICK)
		return n
	_check("pixels: your cuts scratch him while he's on his guard, and your sword and hand get bloody", hits == 6 and after >= hits * 3 and black.call() == 0 and px.wounds.sword > 0.0 and px.wounds.hands.r > 0.0, [hits, after, black.call(), px.wounds.sword, px.wounds.hands])
	var red_sword: float = px.wounds.sword
	f.situation = &"broken"   # (he lies open)
	var deep: int = await cut_him.call(3)
	f.situation = &"fight"
	_check("pixels: once he's open they cut him open, and more of it gets on your sword", deep == 3 and black.call() > 10 and marks.call() > after and px.wounds.sword - red_sword > 0.03, [deep, black.call(), after, marks.call(), red_sword, px.wounds.sword])
	after = marks.call()
	var arc: Node = player.sword.find_child("Trail", true, false)
	_check("pixels: your sword's arc is drawn in front of the world, as the sword is", arc != null and arc.get_property_list().any(func(p: Dictionary) -> bool: return p.name == "instance_shader_parameters/in_front") and arc.get_instance_shader_parameter(&"in_front") < 1.0, [arc])   # (it's only listed when what it wears knows it)
	var on_floor := func() -> bool: return (Fx.blood._marks.material_override as ShaderMaterial).get_shader_parameter(&"whole_try_ones") != false
	var landed: int = Fx.blood._where.size()
	WeaponModel.set_in_front(false, _p().get_tree())
	_lab("pixel_look", false)
	await _frames(3)
	var hidden: bool = not on_floor.call()
	_check("pixels: \"weapon in front\" switched while it's on, the sword's arc goes by it when it's off", not ((arc as MeshInstance3D).material_override as StandardMaterial3D).use_z_clip_scale)
	WeaponModel.set_in_front(true, _p().get_tree())
	_lab("pixel_look", true)
	await _frames(3)
	_check("pixels: the look off and on again, his wounds are still there", marks.call() >= after and px.wounds.sword > 0.0, [after, marks.call()])
	_check("pixels: the blood on the floor goes with the look, and comes back with it", landed > 20 and hidden and on_floor.call() and Fx.blood._where.size() >= landed, [landed, hidden, on_floor.call(), Fx.blood._where.size()])
	_lab("pixel_blood", false)
	var shown: bool = px.wounds._pieces.keys().filter(func(m: ShaderMaterial) -> bool: return px.wounds._pieces[m].sheet != null).any(func(m: ShaderMaterial) -> bool: return (m.get_shader_parameter(&"wounds") as Texture2D).get_width() > 4)
	var still: int = marks.call()
	var more: int = await cut_him.call(3)
	_check("pixels: blood switched off, none shows and none comes", not shown and not PixelLook.bleeds() and more > 0 and marks.call() == still, [shown, more, still, marks.call()])
	_lab("pixel_blood", true)
	var run = get_first_node_in_group("run")
	var first: int = run.get_instance_id()
	var stood: Vector3 = player.global_position
	run.restart()
	Fx.bleed(stood + Vector3.UP, Vector3.DOWN, 20, 3.0, Color.DARK_RED)   # (a hit that lands while the screen goes black)
	var hit_late: int = Fx.blood.flying()
	_check("pixels: the next try is clean again", hit_late > 0 and await _another(first) and marks.call() == 0 and px.wounds.sword == 0.0 and Fx.blood.flying() == 0 and Fx.blood._where.is_empty(), [hit_late, marks.call(), px.wounds.sword, Fx.blood.flying(), Fx.blood._where.size()])
	# how bloody he is has an end
	f = await _his_fight()
	var hide: MeshInstance3D = px.wounds._worn_by(f)[0][0]
	px.wounds._marked(f, hide, px.wounds._worn_by(f)[0][1])
	var sheet: WoundSheet = px.wounds.sheets[-1]
	sheet.most_red = 0.45
	var side: Rect2i = px.wounds._pieces.values().filter(func(p) -> bool: return p.sheet == sheet)[0].box[0]
	var one: int = 0
	for y in range(side.position.y, side.end.y):
		for x in range(side.position.x, side.end.x):
			if not sheet.full(side):
				sheet.put(Vector2i(x, y), WoundSheet.THIN, side)
				one += 1
	_check("pixels: a side of him is only ever so red", sheet.full(side) and one > 10 and one < side.get_area(), [one, side.get_area()])
	px.wounds.clean()


# What of these still looks smooth: not painted, no pixels of its own, and none given to it.
func _smooth(of: Node) -> Array:
	var out := {}
	for m: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree() or m is EdgeLight or m.get_parent() is ParryGlint:
			continue
		for i in m.mesh.get_surface_count():
			var what := m.get_active_material(i)
			if what is ShaderMaterial and not (what as ShaderMaterial).shader.resource_path.contains("/painted/") and not (what as ShaderMaterial).shader.code.contains("pixel_look"):
				out[(what as ShaderMaterial).shader.resource_path.get_file()] = m.name
			elif what is BaseMaterial3D and not (what as BaseMaterial3D).texture_filter in [BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS]:
				out[what.resource_path.get_file() if what.resource_path != "" else str(what)] = m.name
	return out.keys().map(func(k: String) -> String: return "%s (%s)" % [k, out[k]])


# Which of its pieces wear a picture painted for them, and which any painted meat.
func _painted_pieces(of: Node, how := &"view_at") -> Array:
	return of.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
		var look := m.get_active_material(0) as ShaderMaterial if m.mesh != null and m.mesh.get_surface_count() > 0 else null
		return look != null and look.shader.resource_path.contains("/painted/") and (how == &"" or look.get_shader_parameter(how) != null))


func _wounded(f) -> int:
	var px = _pixels()
	return px.wounds._of.get(f.get_instance_id(), {}).values().reduce(func(n: int, his: Array) -> int: return n + his.reduce(func(k: int, one: Array) -> int: return k + one[0].many, 0), 0)


func _pit_checks() -> void:
	var px = _pixels()
	for mode: int in PIT:
		var f = await _his_fight(mode)
		await _frames(4)
		var arena = get_first_node_in_group("run").fight
		var pieces: Array = _painted_pieces(f)
		var meat: Array = f.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null and m.mesh.resource_path.contains("/models/") and not m.mesh.resource_path.contains("/eyes"))
		var smooth := _smooth(arena)
		_check("pixels: the Pit with %s in it: nothing in it is smooth, every piece of it has its own picture" % PIT[mode], PixelLook.on and smooth.is_empty() and pieces.size() == meat.size() and meat.size() >= 8, [PixelLook.on, smooth, pieces.size(), meat.size()])
		# wounds: only on who was hit, where it was hit
		var alike := {}   # (a painted material -> who wears it)
		for m: MeshInstance3D in pieces:
			alike.get_or_add(m.get_active_material(0), []).append(m)
		var hit: MeshInstance3D = pieces[0]
		for twins: Array in alike.values():
			if twins.size() > 1 and twins[0].mesh.get_aabb().get_longest_axis_size() > Wounds.SMALL:
				hit = twins[0]
		var was := hit.get_active_material(0)
		var own: Material = PixelLook.own(was)
		px.wounds._marked(f, hit, px.wounds._pieces[was])
		var copy := hit.get_active_material(0) as ShaderMaterial
		var twins_clean: bool = alike[was].all(func(m: MeshInstance3D) -> bool: return m == hit or m.get_active_material(0) == was)
		_check("pixels: %s hit on one piece: only that one has a wound sheet of its own, what else is painted like it stays clean" % PIT[mode], copy != was and twins_clean and (was as ShaderMaterial).get_shader_parameter(&"wounds") == null and copy.get_shader_parameter(&"wounds") is ImageTexture
			and PixelLook.own(copy) == own and (mode != 20 or alike[was].size() > 1), [copy != was, twins_clean, alike[was].size(), (was as ShaderMaterial).get_shader_parameter(&"wounds")])
		if mode == 20:
			var twin: MeshInstance3D = alike[was].filter(func(m: MeshInstance3D) -> bool: return m != hit)[0]
			px.wounds._marked(f, twin, px.wounds._pieces[was])
			_check("pixels: two of the family painted alike: each has its own wounds", twin.get_active_material(0) != copy and twin.get_active_material(0).get_shader_parameter(&"wounds") != copy.get_shader_parameter(&"wounds"))
		_lab("pixel_look", false)
		await _frames(2)
		var bare := hit.get_active_material(0) == own and _painted_pieces(root, &"").is_empty()
		_lab("pixel_look", true)
		await _frames(2)
		_check("pixels: %s, the look off and on again: all of it as it was, then its wounds are back" % PIT[mode], bare and hit.get_active_material(0) == copy, [bare, _painted_pieces(root, &"").size()])
		# nobody here has a move you can only dodge: he's made to burn, in a moment that stands still
		paused = true
		f.feel.danger()
		for i in 3:
			await process_frame
		var burns := _burns(f, pieces)
		paused = false
		_check("pixels: %s burns red in its own drawing" % PIT[mode], burns == [0, pieces.size()], [burns, pieces.size()])
	await _dead_checks()
	# the Pit's other fights: not painted yet, so nothing of them is
	var other = await _his_fight(22)
	_check("pixels: a fight in the Pit whose enemy isn't painted yet has the Pit as it always was", not PixelLook.on and _painted_pieces(root, &"").is_empty() and other != null, [PixelLook.on, _painted_pieces(root, &"").size()])


# Rawhide's dead body is one you can go on hitting: all that comes out of it is painted too. And the two that come after him are clean.
func _dead_checks() -> void:
	var f = await _his_fight(17)
	var player = _p()
	await _hold_weapon(player, Weapons.slot_of(&"sword"))
	for i in 3:
		f.health.health = f.health.max_health
		_put(player, f.global_position + Vector3(0, 0.1, 2.2))
		await _frames(4)
		_aim_at(player, f.global_position + Vector3.UP * 1.3)
		player.sword.swing.step = 0
		player.sword.since_end = 99.0
		player.sword.slash()
		await _frames(30)
	var cut_open := _wounded(f)
	f.health.health = 0.05
	f.take_hit(10.0, f.global_position + Vector3.UP * 1.4)
	var all: Array = load("res://scripts/fx/dead/dead_bodies.gd").all
	await _until(func() -> bool: return not all.is_empty(), 90)
	await _frames(50)
	_check("pixels: Rawhide dead, his body lies there", not all.is_empty(), all.size())
	if all.is_empty():
		return
	var b = all.back()
	var with_wounds: int = _painted_pieces(b).filter(func(m: MeshInstance3D) -> bool: return m.get_active_material(0).get_shader_parameter(&"wounds") is ImageTexture).size()
	var whole: Array = [_painted_pieces(b).size(), _smooth(b)]
	# the sword goes through it, a piece comes off, it gets a hole, then it's opened up: each half as the half it is
	for i in 4:
		if b.pieces.any(func(p) -> bool: return p.called in ["Chest", "Waist"] and not p.cuts.is_empty()):
			break
		var lies: Vector3 = b.first.middle()
		_put(player, Vector3(lies.x, lies.y + 0.4, lies.z) + Vector3(1.6, 0, 0).rotated(Vector3.UP, i * 1.6))
		await _frames(3)
		_aim_at(player, lies)
		player.sword.swing.step = i % 2
		player.sword.since_end = 99.0
		player.sword.slash()
		await _frames(30)
	b._comes_off(b.pieces.filter(func(p) -> bool: return p.on != null)[0])
	b._hole(b.first, b.first.middle() + Vector3.UP, Vector3.UP)
	b.open_up(Vector3.UP)
	await _until(func() -> bool: return not b._guts.is_empty() and b._opening.is_empty(), 240)
	await _frames(4)
	var trunk: Array = b.pieces.filter(func(p) -> bool: return p.called in ["Chest", "Waist"] and not p.skins.is_empty())
	var halves: int = trunk.filter(func(p) -> bool: return not p.cuts.is_empty()).size()
	var opened: Array = trunk.filter(func(p) -> bool: return p.skins[0].get_active_material(0).resource_name.begins_with("open_"))   # (the open one may have nothing on one side of the cut: that half stays shut)
	var gore: Array = _painted_pieces(b, &"").filter(func(m: MeshInstance3D) -> bool: return m.mesh.resource_path.contains("/gore/") and m.get_active_material(0).shader.resource_path.contains("loose_meat"))
	_check_all("pixels: his dead body keeps his painting and his wounds, and what comes out of it is painted", {"cut": cut_open > 20, "painted": whole[0] > 15 and whole[1].is_empty(), "wounds": with_wounds > 0, "cut in half": halves >= 2, "opened": opened.size() >= trunk.size() - 1 and trunk.size() >= 3, "gore": gore.size() >= 6, "nothing smooth": _smooth(b).is_empty()},
		{"cut": cut_open, "whole": whole, "with wounds": with_wounds, "halves": halves, "opened": trunk.map(func(p) -> String: return "%s %d cuts, %s" % [p.called, p.cuts.size(), p.skins[0].get_active_material(0).resource_name]), "gore": gore.size(), "smooth": _smooth(b)})
	_lab("pixel_look", false)
	await _frames(2)
	_check("pixels: the look off, his dead body is as it always was", _painted_pieces(b, &"").is_empty() and b.find_children("*", "MeshInstance3D", true, false).size() > 20, _painted_pieces(b, &"").map(func(m: MeshInstance3D) -> String: return m.mesh.resource_path))
	_lab("pixel_look", true)
	var arena = get_first_node_in_group("run").fight
	await _until(func() -> bool: return arena.all_fighters().filter(func(x) -> bool: return not x.health.is_dead).size() == 2, 900)
	await _frames(4)
	var next: Array = arena.all_fighters().filter(func(x) -> bool: return not x.health.is_dead)
	_check("pixels: the two that come after him have none of his wounds", next.size() == 2 and next.all(func(x) -> bool: return _painted_pieces(x).size() > 15 and _painted_pieces(x).all(func(m: MeshInstance3D) -> bool: return m.get_active_material(0).get_shader_parameter(&"wounds") == null)), next.size())


# Spots all over this piece: is a wound there drawn where the shader draws that spot? It goes by how the surface looks rounded, not by its flat triangles.
# [spots tried, right ones, how many would be wrong by the flat triangles]
func _spots(f, m: MeshInstance3D, part, dice: RandomNumberGenerator) -> Array:
	var px = _pixels()
	var a := m.mesh.surface_get_arrays(0)
	var solid: TriangleMesh = px.wounds._solid[m.mesh].mesh
	var out := [0, 0, 0]
	for go in 60:
		var t := dice.randi_range(0, a[Mesh.ARRAY_INDEX].size() / 3 - 1)
		var c := [a[Mesh.ARRAY_INDEX][t * 3], a[Mesh.ARRAY_INDEX][t * 3 + 1], a[Mesh.ARRAY_INDEX][t * 3 + 2]]
		var share := Vector3(dice.randf_range(0.1, 1.0), dice.randf_range(0.1, 1.0), dice.randf_range(0.1, 1.0))
		share /= share.x + share.y + share.z
		var at: Vector3 = a[Mesh.ARRAY_VERTEX][c[0]] * share.x + a[Mesh.ARRAY_VERTEX][c[1]] * share.y + a[Mesh.ARRAY_VERTEX][c[2]] * share.z
		var n: Vector3 = (a[Mesh.ARRAY_NORMAL][c[0]] * share.x + a[Mesh.ARRAY_NORMAL][c[1]] * share.y + a[Mesh.ARRAY_NORMAL][c[2]] * share.z).normalized()
		var here := solid.intersect_ray(at + n * 0.01, -n)
		if here.is_empty() or here["face_index"] != t:   # (something of itself in the way)
			continue
		out[0] += 1
		var side := _side_of(n)
		out[2] += int(_side_of(here["normal"]) != side)
		var spot = px.wounds._meets(f, [[m, part]], m.global_transform * (at + n * 0.01), (m.global_basis * -n).normalized())
		var flat: Vector2 = [Vector2(at.x, at.y), Vector2(at.x, at.y), Vector2(at.z, at.y), Vector2(at.z, at.y), Vector2(at.x, at.z), Vector2(at.x, at.z)][side]
		var pixel := Vector2(part.at[side].x, part.at[side].y) + flat * Vector2(part.a_metre, -part.a_metre)
		out[1] += int(spot != null and spot.box == part.box[side] and (Vector2(spot.pixel) + Vector2.ONE * 0.5).distance_to(pixel) < 0.8)
	return out


# The side of the sheet the shader takes (body.gdshaderinc, along 3): front, back, left, right, top, under.
func _side_of(n: Vector3) -> int:
	var big := n.abs()
	if big.y > maxf(big.x, big.z):
		return 4 if n.y > 0.0 else 5
	if big.x > big.z:
		return 2 if n.x < 0.0 else 3
	return 0 if n.z < 0.0 else 1


func _has_wounds(m: MeshInstance3D) -> bool:
	return m.get_active_material(0).get_shader_parameter(&"wounds") is ImageTexture


# (a weapon in its hands doesn't bleed)
func _bleeds(m: MeshInstance3D) -> bool:
	return m.get_active_material(0).resource_name != "blade"


# The same fight again, he stands still, and every piece of him that can be has a wound sheet of its own.
func _marked_again():
	var run = get_first_node_in_group("run")
	var before: int = run.get_instance_id()
	run.restart()
	await _another(before)
	var f = get_first_node_in_group("run").fight.all_fighters()[0]
	await _until(func() -> bool: return f.is_visible_in_tree() and f.can_process(), 400)
	f.brain_on = false
	f.cancel_move()
	_p().invulnerable = true
	await _frames(4)
	for one: Array in _pixels().wounds._worn_by(f):
		_pixels().wounds._marked(f, one[0], one[1])
	return f


# One shot from in front, into the first piece of it (the biggest first) that such a shot hits; how much of it is wounded then.
func _shot(f, damage: float) -> int:
	var worn: Array = _pixels().wounds._worn_by(f)
	worn.sort_custom(func(a: Array, b: Array) -> bool: return a[0].mesh.get_aabb().get_volume() > b[0].mesh.get_aabb().get_volume())
	for one: Array in worn:
		var at: Vector3 = one[0].global_transform * one[0].mesh.get_aabb().get_center()
		var was: float = f.health.health
		_fire_bullet(_p(), at - f.global_basis.z * 5.0, f.global_basis.z, damage)
		await _frames(2)
		if f.health.health < was and _wounded(f) > 0:
			break
	return _wounded(f)


# He stands as a statue, or not any more.
func _still(f, yes: bool) -> void:
	for n: Node in [f, f.get_node("Body/Rig")]:
		n.set_process(not yes)
		n.set_physics_process(not yes)


func _wound_checks() -> void:
	var px = _pixels()
	var fx = root.get_node("Fx")
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for mode: int in PIT:
		var f = await _his_fight(mode)
		await _frames(4)
		# a stronger hit, and the same hit on one that takes less of it for a normal one
		f.health.max_health = 500.0
		f.health.health = 500.0
		var look: WoundLook = f.def.wounds
		var normal := look.normal_hit
		var sizes := []
		_still(f, true)
		for most: float in [40.0, normal]:
			look.normal_hit = most
			px.wounds.clean()
			px.wounds._dice.seed = 3
			sizes.append(await _shot(f, normal))
		look.normal_hit = normal
		_check("pixels: %s shot: it has a hole, and a bigger one the more of a hit that is for it (Normal Hit)" % PIT[mode], sizes[0] > 0 and sizes[1] > sizes[0], sizes)
		var tried := [0, 0, 0]
		for one: Array in px.wounds._worn_by(f):
			var got := _spots(f, one[0], one[1], dice)
			for i in 3:
				tried[i] += got[i]
		_check("pixels: %s, spots all over: a wound is drawn where it was hit" % PIT[mode], tried[0] > 200 and tried[1] >= tried[0] * 0.995 and tried[2] > tried[0] * 0.03, {"tried": tried[0], "right": tried[1], "wrong by its flat triangles": tried[2]})
		var pieces: int = _painted_pieces(f).size()
		_still(f, false)
		f.health.health = 0.05
		if mode == 17:   # (his body stays: _dead_checks has it with the look on)
			await _off_and_on(f, pieces)
			continue
		fx.clear()
		await _frames(2)
		await _shot(f, 10.0)
		await _until(func() -> bool: return f.health.is_dead and fx.kills.pieces.any(func(p) -> bool: return is_instance_valid(p)), 200)
		await _frames(2)
		var bits: Array = fx.kills.pieces.filter(func(p) -> bool: return is_instance_valid(p)).reduce(func(all: Array, p: Node) -> Array: return all + _painted_pieces(p), [])
		_check("pixels: %s shot dead, it bursts into pieces that still have their wounds" % PIT[mode], bits.size() == pieces and pieces >= 8 and bits.filter(_bleeds).all(_has_wounds), [pieces, bits.size(), bits.filter(_has_wounds).size()])
		if mode == 18:
			f = await _marked_again()
			await _through_his_blade(f)
			f.health.health = 0.05
			await _off_and_on(f, _painted_pieces(f).size())
	# a try after a try: what the ones before left behind goes
	var held := []
	for go in 4:
		await _marked_again()
		held.append([px.wounds.sheets.size(), px.wounds._pieces.size(), px.wounds._of.size(), px.world._own_of.size()])
	_check("pixels: try after try the wounds of the one before are let go of", held[0][0] > 0 and held[3] == held[1], held)


# A shot at the Headsman with his blade in its way goes through it in the game: the hole is in him, not in the blade.
func _through_his_blade(f) -> void:
	var px = _pixels()
	var called := func(n: String) -> MeshInstance3D: return f.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null and m.mesh.resource_path.ends_with("/headsman/%s.res" % n))[0]
	var blade: MeshInstance3D = called.call("blade")
	var solid := blade.mesh.generate_triangle_mesh()
	var way := Vector3.ZERO
	var at := Vector3.ZERO
	var back := blade.global_transform.affine_inverse()
	for i in 400:   # (a line that meets the blade less than a metre before it meets him)
		var a := TAU * (i % 40) / 40.0
		var d := Vector3(cos(a), -0.1 * (i / 40), sin(a)).normalized()
		for one: Array in px.wounds._worn_by(f):
			var there: Vector3 = one[0].global_transform * one[0].mesh.get_aabb().get_center()
			var on_him = px.wounds._meets(f, [one], there - d * 2.0, d)
			var on_blade := solid.intersect_ray(back * (there - d * 0.9), (back.basis * d).normalized())
			if on_him != null and not on_blade.is_empty() and (blade.global_transform * on_blade["position"]).distance_to(there) < 0.8:
				way = d
				at = there
				break
		if way != Vector3.ZERO:
			break
	px.wounds.clean()
	var h := HitInfo.make(5.0, way, "test")
	h.kind = &"bullet"
	h.at = at
	var was: float = f.health.health
	f.receive_hit(h)
	await _frames(2)
	_check("pixels: a shot through the Headsman's blade: the hole is in him, his blade has none", way != Vector3.ZERO and f.health.health < was and _wounded(f) > 0 and not _has_wounds(blade), [way, at, was, f.health.health, _wounded(f), _has_wounds(blade)])


# Wounded all over, the look goes off, the sword kills it, a body that can be is opened up, the look comes on: it's all as if it had been on.
func _off_and_on(f, pieces: int) -> void:
	var fx = root.get_node("Fx")
	var player = _p()
	fx.clear()
	await _hold_weapon(player, Weapons.slot_of(&"sword"))
	_lab("pixel_look", false)
	await _frames(3)
	var stays: bool = f.feel.kill_look().body != null
	var who: String = PIT[17 if stays else 18]
	var meat: Array = f.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null and m.mesh.resource_path.contains("/models/")).map(func(m: MeshInstance3D) -> Material: return m.get_active_material(0))
	for i in 4:
		if f.health.is_dead:
			break
		_put(player, f.global_position - f.global_basis.z * 2.2 + Vector3.UP * 0.1)
		await _frames(4)
		_aim_at(player, f.global_position + Vector3.UP * 1.3)
		player.sword.swing.step = 0
		player.sword.since_end = 99.0
		player.sword.slash()
		await _until(func() -> bool: return f.health.is_dead, 30)
	var dead: bool = f.health.is_dead
	var all: Array = load("res://scripts/fx/dead/dead_bodies.gd").all
	var in_two := false
	if stays:
		await _until(func() -> bool: return not all.is_empty(), 90)
		await _frames(20)
		var b = all.back()
		in_two = b.pieces.any(func(p) -> bool: return not p.cuts.is_empty())
		b.open_up(Vector3.UP)
		await _until(func() -> bool: return not b._guts.is_empty() and b._opening.is_empty(), 240)
		await _frames(2)
	else:
		var a_half := func(m: MeshInstance3D) -> bool: return m.mesh is ArrayMesh and m.mesh.resource_path == "" and m.get_active_material(0) in meat
		in_two = await _until(func() -> bool: return fx.find_children("*", "MeshInstance3D", true, false).any(a_half), 90)
		await _frames(3)
	var none := _painted_pieces(fx, &"").is_empty()
	_lab("pixel_look", true)
	await _frames(2)
	var got: Array = _painted_pieces(fx)
	var bare: Array = got.filter(func(m: MeshInstance3D) -> bool: return _bleeds(m) and not _has_wounds(m) and not m.get_active_material(0).resource_name.begins_with("open_"))
	var opened: int = got.filter(func(m: MeshInstance3D) -> bool: return m.get_active_material(0).resource_name.begins_with("open_")).size()
	_check_all("pixels: the look off, %s killed with the sword, the look on again: the body is painted as it was, with its wounds" % who, {"dead": dead, "cut in two": in_two, "none of it while it's off": none, "all there": got.size() >= pieces, "wounds": bare.is_empty(),
		"opened": opened >= 2 or not stays, "nothing smooth": _smooth(fx).is_empty()}, {"pieces": pieces, "painted": got.size(), "without wounds": bare.map(func(m: MeshInstance3D) -> String: return "%s %s" % [m.mesh.resource_path.get_file(), m.get_active_material(0).resource_name]), "opened": opened, "smooth": _smooth(fx)})


# How he burns now: how many of his pieces have the plain red light over them, and how many turn red in their own drawing.
func _burns(f, pieces: Array) -> Array:
	return [pieces.filter(func(m: MeshInstance3D) -> bool: return m.material_overlay == f.feel._burn_mat).size(),
		pieces.filter(func(m: MeshInstance3D) -> bool:
			var red: Variant = m.get_instance_shader_parameter(&"red")
			return red != null and red > 0.8).size()]


# He starts a move you can only dodge.
func _burn_him(f) -> bool:
	for m: MoveDef in f.def.moves:
		if m == null or not m.is_attack():
			continue
		f.force_move(m.id)
		await _until(func() -> bool: return not f.legs.waits, 60)
		await _frames(3)
		if f.feel.burning():
			return true
		f.cancel_move()
	return false


func _red_checks() -> void:
	var f = await _his_fight()
	var pieces: Array = f.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh is ArrayMesh)
	var all := pieces.size()
	var calm := _burns(f, pieces)
	var burning := await _burn_him(f)
	var burns := _burns(f, pieces)
	_check("pixels: winding up what you can only dodge, all of him goes red in his own drawing, no plain light over it", burning and all >= 15 and calm == [0, 0] and burns == [0, all], [burning, all, calm, burns])
	paused = true   # (the switches in the Lab, in the middle of it)
	_lab("painted_red", false)
	for i in 2:
		await process_frame
	var plain := _burns(f, pieces)
	_lab("painted_red", true)
	for i in 2:
		await process_frame
	var drawn := _burns(f, pieces)
	_lab("pixel_look", false)
	for i in 2:
		await process_frame
	var old: int = _burns(f, pieces)[0]
	_lab("pixel_look", true)
	for i in 2:
		await process_frame
	paused = false
	_check("pixels: never without the red: each switch turned in the middle of it, he burns the other way at once", plain == [all, 0] and drawn == [0, all] and old == all and _burns(f, pieces) == [0, all], [plain, drawn, old, _burns(f, pieces)])
	f.feel.hit_it(5.0, Vector3.FORWARD)   # (you hit him meanwhile: your flash, then he burns on)
	var flash: bool = pieces[0].material_overlay == f.feel._flash_mat
	await _until(func() -> bool: return f.feel._tween == null or not f.feel._tween.is_running(), 60)
	await _frames(2)
	var on := _burns(f, pieces)
	var still: bool = f.feel.burning()
	f.cancel_move()
	await _frames(4)
	_check("pixels: hit while he burns, he flashes and burns on; the move over, the red is over", flash and still and on == [0, all] and not f.feel.burning() and _burns(f, pieces) == [0, 0], [flash, still, on, _burns(f, pieces)])
	# not one frame longer than he says so, and in the colour and as strongly as it's set in the Lab
	var late := [0, 0]   # (how often it was looked at after he stopped, how often he was still red)
	await _burn_him(f)
	var look := func() -> void:
		if not f.feel.burning():
			late[0] += 1
			late[1] += int(float(pieces[0].get_instance_shader_parameter(&"red")) > 0.0)
	process_frame.connect(look)
	f.cancel_move()
	await _frames(6)
	process_frame.disconnect(look)
	_check("pixels: the red goes out in the very frame he stops burning", late[0] >= 4 and late[1] == 0, late)
	var lab := root.get_node("Lab")
	var before := [pieces[0].get_instance_shader_parameter(&"red_colour"), 0.0]
	var strong := []
	for strength: float in [0.55, 1.0]:
		lab.set_value("Attack colors", "burn", strength)
		await _burn_him(f)
		await _frames(30)   # (past the flare at the start)
		strong.append(float(pieces[0].get_instance_shader_parameter(&"red")))
		f.cancel_move()
		await _frames(4)
	lab.set_value("Attack colors", "burn", null)
	lab.set_value("Attack colors", "only_dodge", Color(1.0, 0.7, 0.0))
	await _burn_him(f)
	var other: Vector3 = pieces[0].get_instance_shader_parameter(&"red_colour")
	var strips := _strips()
	var theirs: Array = [strips[0]._mat.get_shader_parameter(&"red") > 0.8, strips[0]._mat.get_shader_parameter(&"red_colour")] if not strips.is_empty() else []
	lab.set_value("Attack colors", "only_dodge", null)
	f.cancel_move()
	await _frames(4)
	_check("pixels: Body Burn Strength and Only Dodge Color reach his own red too, and his strips'", strong[0] > 0.8 and strong[1] > strong[0] + 0.4 and before[0].y < 0.01 and other.y > 0.3 and theirs == [true, other]
		and pieces[0].get_instance_shader_parameter(&"red_colour") == before[0], [strong, before, other, theirs])


func _strips() -> Array:
	return get_nodes_in_group("hide_strips").filter(func(s: Node) -> bool: return not s.is_queued_for_deletion())


# How red his strips are now, and how many of them can show it.
func _strips_burn(s: HideStrips) -> Array:
	return [s._mat.get_shader_parameter(&"red") > 0.8, Array(s._mat.get_shader_parameter(&"kinds")).filter(func(k: Vector3) -> bool: return k.z > 0.5).size()]


func _strip_checks() -> void:
	var f = await _his_fight()
	await _frames(20)
	var all := _strips()
	_check("pixels: five strips of hide hang on the Blade", all.size() == 1 and all[0].who == f and all[0].hanging() == 5 and all[0].visible, [all.size(), all[0].hanging() if not all.is_empty() else 0])
	if all.is_empty():
		return
	var s: HideStrips = all[0]
	# he goes fast one way and another (29 metres a second, so what you see of him is half a metre behind where he is): they come along, never stretch, never go through the floor, never in front of him
	var from: Vector3 = f.global_position
	var worst := {"stretched": 0.0, "off him": 0.0, "under the floor": 0.0, "in front": 0.0}
	for i in 180:   # (then he stands, and they hang down to the floor)
		if i < 90:
			f.global_position = from + Vector3(sin(i * 0.12) * 4.0, 0, cos(i * 0.12) * 4.0 - 4.0)
		await _frames(1)
		var back: Vector3 = (f.global_basis.z * Vector3(1, 0, 1)).normalized()
		for k in 5:
			var step: float = s._strips[k].long / 7.0
			for p in range(1, 8):
				var at: Vector3 = s._p[k * 8 + p]
				worst["stretched"] = maxf(worst["stretched"], absf(at.distance_to(s._p[k * 8 + p - 1]) - step))
				worst["under the floor"] = maxf(worst["under the floor"], f.global_position.y - at.y)
				worst["in front"] = maxf(worst["in front"], -(at - s._p[k * 8]).dot(back))
			worst["off him"] = maxf(worst["off him"], s._p[k * 8].distance_to(s._strips[k].mark.global_position))
	_check("pixels: his strips fly behind him as he moves: on him, as long as ever, over the floor, never in front of him",
		worst["stretched"] < 0.08 and worst["off him"] < 0.55 and worst["under the floor"] <= 0.0 and worst["in front"] < 0.4, worst)
	# red with him, and with the new red off too: they have no other
	var calm := _strips_burn(s)
	var burning := await _burn_him(f)
	var red := _strips_burn(s)
	_lab("painted_red", false)
	await _frames(2)
	var red_too := _strips_burn(s)
	_lab("painted_red", true)
	f.cancel_move()
	await _frames(4)
	_check("pixels: his strips burn red with him, whichever red he has, and stop with him", burning and calm == [false, 5] and red == [true, 5] and red_too == [true, 5] and _strips_burn(s) == [false, 5], [calm, red, red_too, _strips_burn(s)])
	f.feel.mark_glow(Color(1.0, 0.45, 0.1, 0.7))   # (on fire, with a glow set for that: reddish, and nothing to dodge)
	await _frames(2)
	var lit: Color = s._mat.get_shader_parameter(&"glow")
	var not_red: bool = not _strips_burn(s)[0]
	f.feel.mark_glow(Color(1.0, 0.45, 0.1, 0.0))
	await _frames(2)
	_check("pixels: another light on him lies on his strips as it is, however reddish: only burning makes them burn", not_red and lit.is_equal_approx(Color(1.0, 0.45, 0.1, 0.7)) and s._mat.get_shader_parameter(&"glow").a == 0.0, [not_red, lit])
	# between two phases his body hangs in the air and goes down with the floor: they come down with him
	f.global_position.y += 3.0
	await _frames(2)
	var in_the_air: bool = f.in_air()
	f.steps_out()   # (as both his phase changes begin)
	var longest := 0.0
	var low: float = f.global_position.y
	for i in 40:
		low -= 0.25
		f.global_position.y = low
		await _frames(1)
		for k in 5:
			for p in range(1, 8):
				longest = maxf(longest, absf(s._p[k * 8 + p].distance_to(s._p[k * 8 + p - 1]) - s._strips[k].long / 7.0))
	var down: float = from.y - f.global_position.y
	f.global_position = from
	f.comes_back()
	f.brain_on = false
	await _frames(10)
	_check("pixels: caught in the air between two phases he goes down with the floor, and his strips with him, none stretched", in_the_air and down > 6.0 and longest < 0.3, [in_the_air, down, longest])
	# the switches
	var seen := []
	for turn: Array in [["strips_of_hide", false], ["strips_of_hide", true], ["pixel_look", false], ["pixel_look", true]]:
		_lab(turn[0], turn[1])
		await _frames(2)
		seen.append([_strips().size(), s.visible])
	_check("pixels: his strips go and come back with their own switch and with the look's, and are never there twice", seen == [[1, false], [1, true], [1, false], [1, true]], seen)
	# through the fall they stay on him; in phase 3 they fall off with his hide
	f.health.health = f.health.max_health * 0.6667 + 2.0
	f.take_hit(20.0, f.global_position + Vector3.UP * 1.4)
	f.brain_on = true
	await _until(func() -> bool: return f.phase == 2, 900)
	f.brain_on = false
	await _frames(20)
	var after_fall := [f.phase, is_instance_valid(s) and s.visible, s.hanging() if is_instance_valid(s) else 0]
	f.health.health = f.health.max_health * 0.3333 + 2.0
	f.take_hit(20.0, f.global_position + Vector3.UP * 1.4)
	f.brain_on = true
	await _until(func() -> bool: return s.hanging() == 0, 600)
	var fell: int = s.hanging()
	await _until(func() -> bool: return f.phase == 3, 900)
	f.brain_on = false
	f.cancel_move()
	await _frames(240)
	var highest := 0.0
	for p: Vector3 in s._p:
		highest = maxf(highest, p.y - f.global_position.y)
	_check("pixels: his strips stay on him when the floor falls, and in phase 3 they come off with his hide and lie on the floor", after_fall == [2, true, 5] and fell == 0 and f.phase == 3 and s.visible and highest < 0.3, [after_fall, fell, f.phase, s.visible, highest])
	f.global_position += Vector3(12.0, 0, 0)   # (he goes on elsewhere; Godot draws only what's inside this box)
	await _frames(3)
	var box: AABB = s.global_transform * s.custom_aabb
	var out := Array(s._p).filter(func(p: Vector3) -> bool: return not box.has_point(p)).size()
	_check("pixels: what lies on the floor stays to be seen however far he goes", out == 0 and s._p[0].distance_to(f.global_position) > 8.0, [out, s._p[0].distance_to(f.global_position)])
	var burns_3 := await _burn_him(f)
	_check("pixels: he burns in phase 3, and what lies on the floor doesn't", burns_3 and _strips_burn(s)[1] == 0, [burns_3, _strips_burn(s)])
	f.cancel_move()
	# you died and go again, in the same place: his own ones, whole, and none of the old ones on the floor
	var run = get_first_node_in_group("run")
	run.fight.retry()
	await _frames(5)
	var retried := _strips()
	_check("pixels: tried again after a death, he has all his strips and the old ones are gone from the floor", retried.size() == 1 and retried[0] != s and retried[0].hanging() == 5 and retried[0].who == run.fight.all_fighters()[0],
		[retried.size(), retried.map(func(x: HideStrips) -> int: return x.hanging())])
	# the shedding with "Hide Falls Off" off: his hide is gone at once, and so are they
	await _countdown_over()
	f = run.fight.all_fighters()[0]
	await _until(func() -> bool: return f.is_visible_in_tree() and f.can_process(), 400)
	f.brain_on = false
	f.skip_to_phase(2)
	await _frames(10)
	var sheds: ShedDef = f.def.phases.filter(func(p: PhaseDef) -> bool: return p != null and p.sheds != null)[0].sheds
	sheds.hide_falls = false
	var hung: int = retried[0].hanging()
	f.health.health = f.health.max_health * 0.3333 + 2.0
	f.take_hit(20.0, f.global_position + Vector3.UP * 1.4)
	f.brain_on = true
	var part := [0, 0]   # (the frames in which some are gone and some still hang, and in how many of them one that's gone was still drawn)
	await _until(func() -> bool:
		var shown: Array = Array(retried[0]._mat.get_shader_parameter(&"kinds")).filter(func(k: Vector3) -> bool: return k.x > 0.0)
		if retried[0].visible and retried[0].hanging() in [1, 2, 3, 4]:
			part[0] += 1
			part[1] += int(shown.size() != retried[0].hanging())
		return retried[0].hanging() == 0, 600)
	await _frames(3)
	sheds.hide_falls = true
	_check("pixels: with Hide Falls Off switched off, each of his strips is gone at once with the hide it hung from", hung == 5 and part[0] > 0 and part[1] == 0 and retried[0].hanging() == 0 and not retried[0].visible,
		[hung, part, retried[0].hanging(), retried[0].visible])
	# the whole place anew; with the switch off none; straight into the dark: he never had any
	var first: int = run.get_instance_id()
	var id: int = retried[0].get_instance_id() if not retried.is_empty() else 0
	run.restart()
	var again := await _another(first)
	await _until(func() -> bool: return not _strips().is_empty(), 60)
	var anew := [_strips().size(), _strips()[0].hanging() if not _strips().is_empty() else 0, not is_instance_id_valid(id)]
	_lab("strips_of_hide", false)
	run = get_first_node_in_group("run")
	first = run.get_instance_id()
	run.restart()
	await _another(first)
	await _frames(30)
	var none := _strips().size()
	_lab("strips_of_hide", true)
	await _frames(3)
	var back_again := _strips().size()
	await _his_fight(31)
	await _frames(30)
	var in_the_dark := _strips().map(func(x: HideStrips) -> Array: return [x.hanging(), x.visible])
	get_first_node_in_group("run").fight.retry()   # (you died there and go again)
	await _frames(20)
	var dark_again := _strips().map(func(x: HideStrips) -> Array: return [x.hanging(), x.visible])
	_check("pixels: practising phase 3 again and again, he never drops strips he doesn't have", dark_again == [[0, false]], dark_again)
	_check("pixels: a new try, and he has all his strips; switched off, none; practising phase 3, he has lost them already",
		again and anew == [1, 5, true] and none == 0 and back_again == 1 and in_the_dark == [[0, false]],
		[again, anew, none, back_again, in_the_dark])
	await _mode_back(20)
	_check("pixels: no strips anywhere else", _strips().is_empty(), _strips().size())


func _hud_checks() -> void:
	_check("pixels: off, words are written as they always were", PixelHud.text(18) == 18 and PixelHud.sign_of("SAVAGE", PixelHud.RANK) == "SAVAGE" and PixelHud.bigger == 1.0)
	await _his_fight()
	var hud = _hud()
	var cross := root.find_child("Crosshair", true, false) as Control
	var own_units: Vector2i = _pixels().hud._own_units
	var window := Vector2(root.size)
	var dot: float = window.y / _pixels().hud.small.size.y
	_check("pixels: a pixel of the HUD is a whole number of the screen's", absf(dot - roundf(dot)) < 0.01 and dot >= 1.0, [window, _pixels().hud.small.size])
	# the crosshair measures its real spread by its own height: it must have the screen in the game's own units
	var own := window / minf(window.x / own_units.x, window.y / own_units.y)
	_check("pixels: the crosshair has the screen as big as it always has", hud != null and cross != null and absf(cross.size.y - own.y) < 0.6 and absf(cross.size.x - own.x) < 0.6, [cross.size, own])
	_check("pixels: any size a word asks for becomes one with whole pixels", [8, 16, 18, 30, 40].all(func(px: int) -> bool: return PixelHud.text(px) % PixelHud.TEXT == 0 and PixelHud.text(px) > 0), [8, 16, 18, 30, 40].map(PixelHud.text))
	for f: FontFile in [PixelHud.STRONG, PixelHud.THIN]:
		# every gap between two letters is whole pixels at both sizes they're shown in, or letters touch
		var uneven := []
		for a in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
			var wide := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelHud.DRAWN).x
			if absf(wide - roundf(wide)) > 0.001 or wide < 2.0:
				uneven.append(a)
		_check("pixels: every letter is a whole number of pixels wide, and there", uneven.is_empty() and Array("aAzZ09%/.:-".split("")).all(func(c: String) -> bool: return f.has_char(c.unicode_at(0))), [f.resource_path, uneven])
	var words := PixelHud.sign_of("SAVAGE", PixelHud.WORD)
	_check("pixels: the finer signs have a font of their own, and a sign it doesn't have stays", words != "SAVAGE" and words.length() == 6 and Array(words.split("")).all(func(c: String) -> bool: return PixelHud.SIGNS.has_char(c.unicode_at(0))) and PixelHud.sign_of("é", PixelHud.WORD) == "é", words.to_utf32_buffer().size())
	# what you change while it's on is still so when it's off, and what moved is back in its place
	var gauges := hud.get_node("Gauges") as CrosshairGauges
	var its_size := gauges.gauge_size
	gauges.gauge_size = 2.0
	var label := root.find_child("Practice", true, false) as Label
	_lab("pixel_look", false)
	await _frames(4)
	_check("pixels: off, the rings are as big as you set them, and the boss bar's words end where it ends", gauges.scale == Vector2.ONE * 2.0 and label != null and label.offset_right == 0.0 and label.offset_left == 0.0, [gauges.scale, label.offset_right])
	gauges.gauge_size = its_size
	_lab("pixel_look", true)
	await _frames(4)
	# a screen with fewer units from top to bottom: the settings' list gives way
	var list := root.find_child("SettingsPage", true, false).get_node("Scroll") as Control
	var first_page := root.find_child("PauseMenu", true, false).get_node("Center/Pages") as Control
	var was_size := root.size
	var fits := {}
	var lists := []
	var highest := 0.0
	var lowest := INF
	Pause.set_open(true)
	var recordings := first_page.get_node("Main/Recordings") as Control   # (there when your fights are recorded, as they are while you play: the page is that much higher)
	var shown := recordings.visible
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2560, 1377), Vector2i(1600, 900)]:
		root.size = size
		recordings.visible = true
		for i in 4:
			await process_frame
		lists.append(list.custom_minimum_size.y)
		highest = maxf(highest, first_page.get_combined_minimum_size().y)
		lowest = minf(lowest, first_page.get_combined_minimum_size().y)
		var stamp := root.find_child("PauseMenu", true, false).get_node("Stamp") as Control   # (which build it is, at the bottom: the page ends over it. A line of letters has 6 of air over it)
		fits["%s: the first page" % size] = first_page.is_visible_in_tree() and first_page.get_global_rect().end.y <= stamp.get_global_rect().position.y + 6.0
		Pause.show_settings(true)
		for i in 3:
			await process_frame
		fits["%s: the settings" % size] = list.is_visible_in_tree() and first_page.get_combined_minimum_size().y <= root.content_scale_size.y
		Pause.show_settings(false)
	recordings.visible = shown
	root.size = was_size
	Pause.set_open(false)
	await _frames(3)
	_check_all("pixels: on a lower screen every page of the pause menu still fits", fits, {"the settings' list": lists, "the first page": [highest, lowest]})
	_check("pixels: the settings' list is the one that gives way", lists[0] > lists[1] and lists[1] > lists[3], lists)
	# you died: the crosshair doesn't shine through the words
	var end := root.find_child("FightEnd", true, false) as FightEnd
	var player = _p()
	player.invulnerable = false
	player.take_hit(100000.0, Vector3.FORWARD, "test")
	var covered := await _until(func() -> bool: return end.covers() > 0.99, 400)
	await _frames(2)
	_check("pixels: no crosshair over the words when you're dead", covered and _pixels().hud._cross.modulate.a < 0.02, [end.covers(), _pixels().hud._cross.modulate.a])
	await _mode_back(20)
	_check("pixels: out of there, the screen has its own units again", root.content_scale_size == own_units, [root.content_scale_size, own_units])


func _file_checks() -> void:
	var things := 0
	for path: String in _files_in("res://resources/pixels", ".tres", 2):
		var painted := load(path) as PaintedSet
		var wrong := []
		var seen := {}
		for t: Painted in painted.things:
			things += 1
			var look := t.look as ShaderMaterial
			var why := ""
			if t.own == null or look == null or look.shader == null:
				why = "something of it is missing"
			elif seen.has([t.own, t.on_shape]):
				why = "painted twice"
			else:
				for u: Dictionary in look.shader.get_shader_uniform_list():
					if u.name == "picture" and look.get_shader_parameter(&"picture") == null:
						why = "no picture"
			seen[[t.own, t.on_shape]] = true
			if why != "":
				wrong.append("%s: %s" % [t.own.resource_path if t.own != null else "?", why])
		_check("pixels: everything in %s is whole" % path.get_file(), wrong.is_empty() and painted.things.size() > 10, wrong)
	var pictures := _files_in("res://assets/textures/painted", ".png", 5)
	var used := "".join((Array(_files_in("res://resources/pixels", ".tres", 2)) + Array(_files_in("res://assets/materials", ".tres", 20))).map(func(p: String) -> String: return FileAccess.get_file_as_string(p)))
	var code := "".join(Array(_files_in("res://scripts", ".gd", 100)).map(func(p: String) -> String: return FileAccess.get_file_as_string(p)))
	var packed := Array(pictures).filter(func(p: String) -> bool: return not FileAccess.get_file_as_string(p + ".import").contains("detect_3d/compress_to=0"))
	_check("pixels: Godot leaves the painted pictures as they were painted (their import: Detect 3D off, or the editor squeezes them)", packed.is_empty(), packed)
	_check("pixels: no painted picture that nothing shows", Array(pictures).filter(func(p: String) -> bool: return not used.contains(p) and not code.contains(p)).is_empty(), Array(pictures).filter(func(p: String) -> bool: return not used.contains(p) and not code.contains(p)))
