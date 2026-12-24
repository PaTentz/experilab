extends "res://tests/helpers/fight_suite.gd"
## The pixel look (PixelLook, docs/pixel_look.md): where it's on, that all of it goes back when it's off, the blood that stays, the HUD's letters.

const BLADE := 29


func sections() -> Array:
	return [
		section("pixellook", "The pixel look: on in the Blade's fight, and switched off every last thing is as it was", func() -> void: await _switch_checks()),
		section("pixelplaces", "The pixel look: only in places painted for it, through every phase, a new try and leaving", func() -> void: await _place_checks()).on_main(),
		section("pixelblood", "The pixel look: who you cut bleeds and it stays, till the next try", func() -> void: await _blood_checks()).on_main(),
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
	_check("pixels: only the Blade's three fights are painted so far", painted == [29, 30, 31], painted)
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
	_check("pixels: a new try starts clean", marks.call() == 0 and px.wounds.sword == 0.0 and not px.wounds.sheets.is_empty(), [marks.call(), px.wounds.sword])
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
	var shown: bool = px.wounds._pieces.keys().any(func(m: ShaderMaterial) -> bool: return (m.get_shader_parameter(&"wounds") as Texture2D).get_width() > 4)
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
	for s: WoundSheet in px.wounds.sheets:
		s.most_red = 0.45
	var sheet: WoundSheet = px.wounds.sheets[0]
	var side: Rect2i = px.wounds._pieces.values().filter(func(p) -> bool: return p.sheet == sheet)[0].box[0]
	var one: int = 0
	for y in range(side.position.y, side.end.y):
		for x in range(side.position.x, side.end.x):
			if not sheet.full(side):
				sheet.put(Vector2i(x, y), WoundSheet.THIN, side)
				one += 1
	_check("pixels: a side of him is only ever so red", sheet.full(side) and one > 10 and one < side.get_area(), [one, side.get_area()])
	px.wounds.clean()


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
	var used := "".join(Array(_files_in("res://resources/pixels", ".tres", 2)).map(func(p: String) -> String: return FileAccess.get_file_as_string(p)))
	var code := "".join(Array(_files_in("res://scripts", ".gd", 100)).map(func(p: String) -> String: return FileAccess.get_file_as_string(p)))
	_check("pixels: no painted picture that nothing shows", Array(pictures).filter(func(p: String) -> bool: return not used.contains(p) and not code.contains(p)).is_empty(), Array(pictures).filter(func(p: String) -> bool: return not used.contains(p) and not code.contains(p)))
