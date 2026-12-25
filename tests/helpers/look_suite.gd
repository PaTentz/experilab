extends "res://tests/helpers/fight_suite.gd"
## LookSuite: a suite about a look of the whole game (the pixels, the comic): a fight to look at, and all a look can touch, written down to compare.

const BLADE := 29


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


# Everything a look can touch: what each thing in the world wears and how its materials are, how every word and box is written.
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
