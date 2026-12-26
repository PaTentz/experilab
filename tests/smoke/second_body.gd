extends "res://tests/helpers/suite.gd"
## Keres, who you play (docs/design/second_body_talk.md), in third person: the hunter is picked in the Lab instead of her; she does all he does, and her hair moves by itself.

const PLACE := 40   # resources/modes/third_person.tres: its own small place, always from behind
const OPEN := Vector3(0, 0.1, 40)   # room all round in that place


func sections() -> Array:
	return [
		section("secondbody", "Third person, another body: picked in the Lab and back, nothing left of the one before, her own shape and poses", func() -> void: await _body_checks()).on_main(),
		section("secondmoves", "Third person, another body: every movement works with her too, those switched off now as well, and a cut hits when his does", func() -> void: await _move_checks()).on_main(),
		section("secondsoft", "Third person, another body: moves of her own for the settings where speed isn't yours at once (braking, turning round, walking, up and down), and her hands", func() -> void: await _soft_checks()),
		section("secondmore", "Third person, another body: hit in the air, turned round in it, dragged by the hook, off an edge in a slide, in water, Sprint Mode's walk, sparks as she brakes; the same with more pictures than steps", func() -> void: await _more_checks()),
		section("secondalive", "Third person, another body: a hit goes through her, her sword arm and her guard move as she runs, a slash all round spins her, nothing of her turns over, a foot at a time; in first person your hand stays in view", func() -> void: await _alive_checks()).on_main(),
		section("secondarms", "Third person, another body: her arms go round her shoulders: never folded up, no elbow thrown out over its hand, her wrists straight; running, her free arm swings against her legs and her sword arm hangs with the blade still behind her; at 180 pictures a second nothing of them jumps", func() -> void: await _arm_checks()).on_main(),
		section("secondhair", "Third person, her hair: hangs at rest, trails, settles, stays out of her, the same at any frame rate", func() -> void: await _hair_checks()),
	]


func _into_place():
	await _switch_mode(PLACE)
	var third = root.find_child("ThirdPerson", true, false)
	await _until(func() -> bool: return third != null and third.on, 60)
	var p = _p()
	p.buttons.always_read = true   # (no mouse is caught in a test)
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	_put(p, OPEN)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	await _frames(25)
	return third


func _press_f5() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F5
	key.keycode = KEY_F5
	key.pressed = true
	root.push_input(key)
	await _frames(3)


# ---------------------------------------------------------------- the body

## Every mesh he's made of: his body, his hands, his coat (what he carries is the player's, whoever he plays: the weapon, the hook's launcher).
func _shapes(him) -> Array:
	var out: Array = []
	for m: Node in him.find_children("*", "MeshInstance3D", true, false):
		if not him.held.is_ancestor_of(m) and not him.launcher.is_ancestor_of(m) and m != him.launcher and (m as MeshInstance3D).mesh != null:
			out.append((m as MeshInstance3D).mesh)
	return out


func _body_checks() -> void:
	var third = await _into_place()
	var p = _p()
	var loose := func() -> Array:   # (from behind her your first-person arms aren't drawn, whoever you've become)
		return p.looks.get_node("Arms").find_children("*", "GeometryInstance3D", true, false).filter(func(g: Node) -> bool: return g.layers != third.UNSEEN)
	_p().looks.who = PlayerBody.HUNTER
	var at_once: Array = loose.call()   # (the Lab has the game stopped: not a frame later)
	await _frames(20)
	var hunter = third.body.him
	var stray := {"him, at once": at_once, "him": loose.call()}
	var his: Array = _shapes(hunter)
	var plain: bool = third.body.who == 0 and hunter.get_script() == load("res://scripts/third_person/third_person_figure.gd") and hunter.soft().is_empty()
	_p().looks.who = PlayerBody.KERES
	stray["her, at once"] = loose.call()
	await _frames(20)
	var her = third.body.him
	var hers: Array = _shapes(her)
	stray["her"] = loose.call()
	await _press_f5()
	var drawn: int = loose.call().size()
	await _press_f5()
	_check_all("another body: picked while you look from behind, no first-person arm of the new one hangs in the picture; in first person they're all there",
		{"none": stray.values().all(func(a: Array) -> bool: return a.is_empty()), "all there": drawn == p.looks.get_node("Arms").find_children("*", "GeometryInstance3D", true, false).size() and drawn > 10}, {"seen": stray, "in first person": drawn})
	var sword: Array = her.held.get_children().filter(func(n: Node) -> bool: return n is SwordModel and n.visible)
	_check_all("another body: him picked in the Lab, then back to her, and she's there at once with the sword in her hand, he's gone", {"him": plain, "her": her is KeresFigure and her.visible,
		"he's gone": not is_instance_valid(hunter), "one body": third.body.find_children("*", "ThirdPersonFigure", false, false).size() == 1, "sword": sword.size() == 1,
		"as high as your eyes": absf(her.size - p.eye_stand / WholeBody.EYES) < 0.001}, {"shapes": [his.size(), hers.size()], "swords": sword.size()})
	_check("another body: nothing you see on her is made from a shape of his", hers.size() >= 5 and hers.all(func(m: Mesh) -> bool: return not his.has(m)), [his.size(), hers.size(),
		hers.filter(func(m: Mesh) -> bool: return his.has(m)).map(func(m: Mesh) -> String: return m.resource_path)])
	# Her poses are her own; one she doesn't have is his.
	var folder := DirAccess.get_files_at("res://resources/third_person/keres/poses")
	var known := DirAccess.get_files_at("res://resources/third_person/poses")
	var strays: Array = Array(folder).filter(func(f: String) -> bool: return not known.has(f) and not KeresFigure.MORE.has(StringName(f.get_basename())))
	var figure = load("res://scenes/third_person/third_person_figure.tscn").instantiate()
	root.add_child(figure)
	var same: Array = known.duplicate()
	same = same.filter(func(f: String) -> bool: return folder.has(f) and her._pose[StringName(f.get_basename())] == figure._pose[StringName(f.get_basename())])
	_check_all("another body: she stands and moves her own way, and he keeps his poses", {"no stray files": strays.is_empty(), "only lying down is his": Array(known).filter(func(f: String) -> bool: return not folder.has(f)) == ["down.tres"], "none the same as his": same.is_empty(),
		"every one he has": figure._pose.keys().all(func(n: StringName) -> bool: return her._pose.has(n)), "his are his": figure._pose[&"ready"] == (load("res://resources/third_person/poses/ready.tres") as BodyPose).parts()},
		{"strays": strays, "hers": folder.size(), "same": same})
	figure.queue_free()
	# She's drawn like him: in his light only, with a shadow; near the camera she goes see-through with all that hangs on her.
	var soft: Array = her.soft()
	_check_all("another body: her hair and cloth are lit, shaded and faded with her", {"two": soft.size() == 2, "her light": soft.all(func(s) -> bool: return s.layers & ThirdPersonLight.ONLY_HIM != 0),
		"seen": soft.all(func(s) -> bool: return s.is_visible_in_tree() and s.mesh != null)})
	third.body.see_through = 0.6
	third.body._fade()
	var faded: bool = soft.all(func(s) -> bool: return absf(s.transparency - 0.6) < 0.01)
	var plates: Array = her.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.is_visible_in_tree() and m.material_override == null and m.mesh != null and m.mesh.get_surface_count() > 0 and m.mesh.surface_get_material(0) == load("res://assets/materials/keres/body.tres"))
	# (See-through she's drawn after the comic's last pass: her black outline would cover all of her unless she's written into the depth, and her paint has to be lit without it.)
	var painted := [&"body", &"hair", &"sash"].all(func(n: StringName) -> bool:
		var shader: Shader = load("res://assets/shaders/comic/keres/%s.gdshader" % n)
		var all: String = shader.code + (FileAccess.get_file_as_string("res://assets/shaders/comic/keres/body.gdshaderinc") if n == &"body" else "")
		return shader.code.contains("depth_draw_always") and all.contains("by_itself(") and shader.get_shader_uniform_list().size() > 0)
	var arms_skin: Shader = (load("res://assets/materials/keres/your_arms.tres") as ShaderMaterial).shader   # (your own arms: with it they'd cut a piece out of every splash behind them)
	painted = painted and not arms_skin.code.contains("render_mode cull_disabled, ambient_light_disabled, depth_draw_always") and arms_skin.get_shader_uniform_list().size() == (load("res://assets/shaders/comic/keres/body.gdshader") as Shader).get_shader_uniform_list().size()
	var told_so: bool = soft.all(func(s) -> bool: return absf(float(s.get_instance_shader_parameter(&"fading")) - 0.6) < 0.01)
	var no_insides: bool = plates.size() >= 3 and plates.all(func(m: Node) -> bool: return m.get_instance_shader_parameter(&"fading") > 0.0)
	root.get_node("Look").comic.comic_look = false   # (no last pass then: her paint stays as it is)
	await _frames(2)
	third.body.see_through = 0.6
	third.body._fade()
	var undrawn: bool = soft.all(func(s) -> bool: return absf(float(s.get_instance_shader_parameter(&"fading")) + 0.6) < 0.01)
	root.get_node("Look").comic.comic_look = true
	await _frames(2)
	third.body.see_through = 0.0
	third.body._fade()
	_check_all("another body: very near the camera her hair goes see-through with her, and comes back", {"her hair": faded and soft.all(func(s) -> bool: return s.transparency < 0.01),
		"it keeps its colour": painted and told_so, "and with the comic look off": undrawn,
		"never the insides of her armour": no_insides and plates.all(func(m: Node) -> bool: return not m.get_instance_shader_parameter(&"fading"))}, {"plates": plates.size()})
	_drawn_once_checks(her, soft)
	await _ghost_checks(p, third)
	# A dash leaves her shape behind, hair and all; back to him, and the next one leaves his.
	var left: int = third.body.left_behind.left
	await _dash_once(p)
	var with_hair: bool = third.body.left_behind._ghosts.size() > 0 and third.body.left_behind._ghosts.all(func(g) -> bool: return g.soft.size() == 2)
	var left_hers: int = third.body.left_behind.left - left
	_shape_checks(third.body, soft)
	var drawn_hers: bool = her.ghost_look != null and third.body.left_behind._ghosts.all(func(g) -> bool:
		return g.skin == her.ghost_look and Vector3(g.parts[0].get_instance_shader_parameter(&"going")).dot(-p.global_basis.z) > 0.9)
	var her_arc: Shader = her.arc_shader
	var arc_hers: Shader = await _arc_of_a_cut(p, third)
	_p().looks.who = PlayerBody.HUNTER
	await _frames(20)
	var back = third.body.him
	var none: bool = third.body.left_behind._ghosts.is_empty()
	left = third.body.left_behind.left
	await _dash_once(p)
	_check_all("another body: a dash leaves her shape behind with her hair; back to him in the Lab, and it's his again", {"she left some": left_hers > 0, "with hair": with_hair, "he's back": back.get_script() == load("res://scripts/third_person/third_person_figure.gd"),
		"none of hers stay": none, "hers are drawn, along the dash": drawn_hers, "his glow": third.body.left_behind._ghosts.all(func(g) -> bool: return g.skin.shader == ThirdPersonGhosts.SHADER), "he left some": third.body.left_behind.left > left, "without hair": third.body.left_behind._ghosts.all(func(g) -> bool: return g.soft.is_empty()), "his shapes": _shapes(back).size() == his.size()},
		{"left": left_hers})
	var arc_his: Shader = await _arc_of_a_cut(p, third)
	_check_all("another body: the arc of her cut is the drawn one, his the glowing one", {"hers": arc_hers != null and arc_hers == her_arc, "his": arc_his == ThirdPersonArc.SHADER}, {"hers": arc_hers, "his": arc_his})
	_p().looks.who = PlayerBody.KERES


## What the arc of a cut is drawn with (null: there was none).
func _arc_of_a_cut(p, third) -> Shader:
	_put(p, OPEN)
	await _frames(30)
	var before: int = third.body.arcs.drawn
	Input.action_press("fire")
	await _frames(4)
	Input.action_release("fire")
	var newest: ThirdPersonArc.One = null
	for i in 40:
		await _frames(1)
		if third.body.arcs.drawn > before:
			for a: ThirdPersonArc.One in third.body.arcs._arcs:
				if newest == null or a.time < newest.time:
					newest = a
			break
	await _frames(40)
	return newest.skin.shader if newest != null else null


## Their MAIN may give one dash that takes its time to come back: every dash here has its own.
func _one_dash(p) -> void:
	p.dash.charges = maxf(p.dash.charges, 1.0)


## The shapes a dash leaves are put together piece by piece (Node.duplicate() waits for the renderer): nothing of her is missing in them. And her hair is a new picture each time:
## the last one may still be on its way to the graphics card, that another processor core feeds.
func _shape_checks(body, soft: Array) -> void:
	var her = body.him
	var hers: Array = her.bones.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	hers.append_array([her.tails, her.flaps[0], her.flaps[1], her.strips])
	var off := []
	for g in body.left_behind._ghosts:
		if g.parts.size() != hers.size() + 1 or g.bones.get_bone_count() != her.bones.get_bone_count():
			off.append([g.parts.size(), g.bones.get_bone_count()])
			continue
		for i in her.bones.get_bone_count():
			if g.bones.get_bone_name(i) != her.bones.get_bone_name(i) or g.bones.get_bone_parent(i) != her.bones.get_bone_parent(i) or not g.bones.get_bone_rest(i).is_equal_approx(her.bones.get_bone_rest(i)):
				off.append(her.bones.get_bone_name(i))
		for i in hers.size():
			var its: MeshInstance3D = g.parts[i]
			var same_paint: bool = its.material_override == (g.skin if i < hers.size() - 4 else hers[i].material_override)
			if its.mesh != hers[i].mesh or not same_paint or its.layers != hers[i].layers or its.extra_cull_margin != hers[i].extra_cull_margin or (i < hers.size() - 4 and its.get_node_or_null(its.skeleton) != g.bones):
				off.append(hers[i].name)
			for told in RenderingServer.instance_geometry_get_shader_parameter_list(hers[i].get_instance()):
				if not String(told.name) in ["left", "going", "fading", "blow", "leg", "ground"] and its.get_instance_shader_parameter(told.name) != hers[i].get_instance_shader_parameter(told.name):
					off.append([hers[i].name, told.name])
	_check("another body: every piece of her is in the shapes her dash leaves, on the same bones and in the same paint", body.left_behind._ghosts.size() > 0 and hers.size() >= 5 and off.is_empty(), [body.left_behind._ghosts.size(), hers.size(), off])
	var pictures: Array = soft.map(func(s) -> Image: return s._picture)
	body._process(1.0 / 60.0)
	for s in soft:
		s.finish()
	_check("another body: her hair is drawn from a new picture each time, never over the one that's on its way to the graphics card", range(soft.size()).all(func(i: int) -> bool: return soft[i]._picture != pictures[i] and soft[i]._picture.get_size() == pictures[i].get_size()), soft.size())


func _dash_once(p) -> void:
	_put(p, OPEN)
	_one_dash(p)
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(6)
	Input.action_press("dash")
	await _frames(12)
	Input.action_release("dash")
	Input.action_release("move_forward")
	await _frames(4)


# ---------------------------------------------------------------- her moves

## Every movement there is, those the owner has switched off too (each is switched on only here): [where, the way she faces, how far she looks up, what is switched on, the keys: [frame, key, down]], and what says that it happened.
const MOVES := {
	"double jump": [Vector3(0, 0.1, 30), 0.0, 0.0, ["double_jump:double_jump"], [[1, "move_forward", 1], [12, "jump", 1], [18, "jump", 0], [40, "jump", 1], [48, "jump", 0]]],
	"wall run, wall on her left": [Vector3(-34, 0.1, 22), 0.35, 0.0, ["wallrun:wallrun_enabled"], [[1, "move_forward", 1], [7, "jump", 1]]],
	"wall run, wall on her right": [Vector3(-31, 0.1, 14), -0.35, 0.0, ["wallrun:wallrun_enabled"], [[1, "move_forward", 1], [7, "jump", 1]]],
	"climb a ledge": [Vector3(14, 0.1, 36), 0.0, 0.0, ["mantle:mantle_enabled", "mantle:mantle_from_ground"], [[1, "move_forward", 1]]],
	"dash cut": [Vector3(3, 0.1, 40), 0.0, 0.0, ["sword:dash_slash", "dash:dash_only:off"], [[1, "move_forward", 1], [12, "dash", 1], [15, "fire", 1], [18, "dash", 0], [18, "fire", 0]]],
	"slide sweep": [Vector3(3, 0.1, 40), 0.0, 0.0, ["sword:slide_sweep"], [[1, "move_forward", 1], [12, "slide", 1], [30, "fire", 1], [33, "fire", 0]]],
	"plunge": [Vector3(0, 14, -14), 0.0, -1.35, ["sword:plunge"], [[3, "fire", 1], [9, "fire", 0]]],
	"hook strike": [Vector3(0, 0.1, 36), 0.0, 0.0, ["sword:grapple_strike"], [[1, "grapple", 1], [4, "grapple", 0], [16, "fire", 1], [19, "fire", 0], [30, "fire", 1], [33, "fire", 0]]],
	"hanging on the hook": [Vector3(0, 0.1, 14), 0.0, 0.62, ["grapple:hold_to_hang"], [[1, "grapple", 1], [80, "grapple", 0]]],
}


func _move_checks() -> void:
	var third = await _into_place()
	var p = _p()
	var hits := {}
	for who: int in [0, 1]:
		_p().looks.who = who
		await _frames(20)
		hits[who] = await _cut_lands(p)
	_check("another body: her cut hits the moment his does", hits[0] > 0 and hits[0] == hits[1], hits)
	var her = third.body.him
	var cuts := func() -> bool: return third.body._state.act == "swing" and third.body._state.act_t < third.body._state.act_length
	for what: String in MOVES:
		var m: Array = MOVES[what]
		var was := []
		for w: String in m[3]:
			var o: Object = p.sword.st if w.begins_with("sword:") else p.get(w.get_slice(":", 0))
			var key := w.get_slice(":", 1)
			was.append([o, key, o.get(key)])
			o.set(key, not w.ends_with(":off"))
		_put(p, m[0])
		_one_dash(p)
		p.rotation.y = m[1]
		p.head.rotation.x = m[2]
		var enemy: Node3D = _spawn_fighter(m[0] + Vector3(0, -0.1, -10), {"max_health": 5000.0}, "res://scenes/enemies/hasp.tscn") if what == "hook strike" else null   # (a real one: the hook takes the practice dummies for walls)
		var seen := {"it": 0}
		var special := func(kind: String) -> void: seen[kind] = true
		var again := func() -> void: seen["again"] = true
		p.sword.special.connect(special)
		p.double_jumped.connect(again)
		await _frames(3 if m[0].y > 1.0 else 25)
		var keys: Array = m[4].duplicate()
		var worst := {"taller or longer": 0.0}
		var whole := true
		for f in 110:
			while not keys.is_empty() and keys[0][0] <= f:
				if keys[0][2]: Input.action_press(keys[0][1])
				else: Input.action_release(keys[0][1])
				keys.pop_front()
			await _frames(1)
			seen.it += int({"double jump": seen.has("again") and her.flipping(), "climb a ledge": p.mantle.active(), "dash cut": seen.has("dash") and cuts.call(),
				"slide sweep": seen.has("sweep") and cuts.call(), "plunge": third.body._state.dives, "hook strike": seen.has("grapple") and cuts.call(), "hanging on the hook": p.grapple.active() and third.body._state.pulled}.get(what, p.wallrun.active() and third.body._state.wall != 0.0))
			var figure: Transform3D = her.figure.global_transform
			whole = whole and figure.is_finite() and (her._head as Transform3D).is_finite() and (her._hand_at[0] as Transform3D).is_finite() and (her._hand_at[1] as Transform3D).is_finite()
			worst["taller or longer"] = maxf(worst["taller or longer"], maxf(absf(her.stretch.x), absf(her.stretch.y)))
		for k: String in ["move_forward", "jump", "dash", "slide", "fire", "grapple"]:
			Input.action_release(k)
		p.sword.special.disconnect(special)
		p.double_jumped.disconnect(again)
		for w: Array in was:
			w[0].set(w[1], w[2])
		if enemy != null:
			enemy.queue_free()
		p.head.rotation.x = 0.0
		p.rotation.y = 0.0
		await _until(func() -> bool: return p.is_on_floor() and not p.slam.active(), 120)
		_check_all("another body: %s, with her" % what, {"it happened": seen.it > 2, "she's whole": whole, "not stretched out of shape": worst["taller or longer"] <= KeresFigure.MOST},
			{"seen": seen, "worst": worst})
	await _shot_checks(p, third)
	await _small_checks(p, third)
	her = third.body.him
	# Switched off in the Lab, she neither squashes nor spins.
	var lively := [her.liveliness, her.spins]
	her.liveliness = 0.0
	her.spins = false
	_put(p, Vector3(0, 9, 40))
	var most := 0.0
	var before: int = her.flips
	await _until(func() -> bool: return not p.is_on_floor(), 20)
	var landed := await _until(func() -> bool: return p.is_on_floor(), 120)
	for i in 40:
		most = maxf(most, maxf(absf(her.stretch.x), absf(her.stretch.y)))
		await _frames(1)
	her.liveliness = lively[0]
	her.spins = lively[1]
	_put(p, Vector3(0, 9, 40))
	await _until(func() -> bool: return not p.is_on_floor(), 20)
	await _until(func() -> bool: return p.is_on_floor(), 120)
	var livelier := 0.0
	for i in 40:
		livelier = maxf(livelier, absf(her.stretch.x))
		await _frames(1)
	_check_all("another body: how lively she is can be turned down to nothing", {"she landed": landed, "stiff at 0": most < 0.001, "no turn": her.flips == before, "she squashes as she is": livelier > 0.03}, {"at 0": most, "as she is": livelier})
	_p().looks.who = PlayerBody.KERES
	await _mode_back()


## The comic look draws everything the game has anew; she is drawn already, and is never painted twice.
func _drawn_once_checks(her, soft: Array) -> void:
	var seen := {}   # her shaders -> who wears them
	var arms := []
	for m: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
		for i in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var its := m.get_active_material(i) as ShaderMaterial
			if its != null and its.resource_path.contains("/keres/"):
				seen[its.shader] = m.name
	for s in soft:
		seen[(s.material_override as ShaderMaterial).shader] = s.name
	for look: ShaderMaterial in [her.ghost_look] + her.ghost_soft_looks:
		seen[look.shader] = "a dash"
	seen[her.arc_shader] = "a cut"
	for arm: BodyArm in [_p().looks.weapon_arm, _p().looks.punch_arm, _p().looks.hook_arm]:
		for m: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null and m.mesh.resource_path.contains("/keres/"):
				arms.append(m.get_active_material(0).resource_path)
	var world = root.get_node("Look").comic.world
	var again: Array = seen.keys().filter(func(s: Shader) -> bool: return world._worn.has(s) or not s.resource_path.begins_with(ComicWorld.OURS) or s.code.replace("\r", "") != FileAccess.get_file_as_string(s.resource_path).replace("\r", ""))
	_check_all("another body: the comic look leaves her as she's drawn, and in first person her arms have lighter paint", {"it's on": ComicLook.on and world._worn.size() > 3, "all of her": seen.size() == 6, "never twice": again.is_empty(),
		"her arms": arms.size() >= 12 and arms.all(func(a: String) -> bool: return a == "res://assets/materials/keres/your_arms.tres")},
		{"seen": seen.size(), "dressed": world._worn.size(), "again": again.map(func(s: Shader) -> String: return s.resource_path), "arms": arms.size()})


## What a dash leaves behind is solid: straight ahead it would stand between her and the camera. There it isn't drawn; dashing sideways it is.
func _ghost_checks(p, third) -> void:
	var seen := {}
	var swords := [0, 0]   # in her shapes: all, and painted as something else than the shape
	for key: String in ["move_forward", "move_right"]:
		_put(p, OPEN)
		_one_dash(p)
		await _frames(20)
		var in_front := 0.0
		var beside := 0.0
		var before: int = third.body.left_behind.left
		Input.action_press(key)
		await _frames(6)
		Input.action_press("dash")
		for i in 16:
			await process_frame
			var cam: Vector3 = root.get_camera_3d().global_position
			var her: Vector3 = third.body.him.global_position + Vector3.UP
			for g in third.body.left_behind._ghosts:
				if not g.node.visible:
					continue
				swords[0] += int(g.blade.visible)
				swords[1] += int(g.blade.visible and g.blade.material_override != g.skin)
				var it: Vector3 = g.node.global_position + Vector3.UP
				var off := it.distance_to(Geometry3D.get_closest_point_to_segment(it, cam, her))
				var drawn: float = g.parts[0].get_instance_shader_parameter(&"left")
				if off < 0.4 and it.distance_to(her) > 0.8:
					in_front = maxf(in_front, drawn)
				elif off > 1.5:
					beside = maxf(beside, drawn)
		Input.action_release("dash")
		Input.action_release(key)
		seen[key] = {"left": third.body.left_behind.left - before, "in front of her": snappedf(in_front, 0.01), "beside her": snappedf(beside, 0.01)}
		await _frames(30)
	_check_all("another body: the shapes a dash leaves never stand in front of her", {"straight on": seen["move_forward"]["left"] >= 3 and seen["move_forward"]["in front of her"] < 0.05,
		"sideways you see them": seen["move_right"]["left"] >= 3 and seen["move_right"]["beside her"] > 0.5}, seen)
	_check("another body: the sword in those shapes is drawn like the rest of them, with the comic on", ComicLook.on and swords[0] > 5 and swords[1] == 0, swords)


## A shot goes through all of her (the hunter's body stays as it is), more of it the heavier it is, and where the gun points doesn't change by it.
func _shot_checks(p, third) -> void:
	p.arsenal.set_weapon(Weapons.slot_of(&"pistol"))
	_put(p, OPEN)
	await _frames(70)
	var her = third.body.him
	var moved := []
	for hard: float in [-1.0, 0.3, 1.0]:   # (the first with the button)
		await _frames(50)
		her._since_shot = 0.0   # (up already: from down at her side her chest turns with it as well, `_cannon_checks`)
		her._gun_up = 1.0
		await _frames(20)
		var chest: Basis = her._chest.basis
		var hand: Vector3 = her._hand_at[1].origin
		var aim: Vector3 = her.held.global_basis.z.normalized()
		if hard < 0.0:
			Input.action_press("fire")
		else:
			her.shot(hard)
		var most := [0.0, 0.0, 0.0, 0.0]
		for i in 24:
			await _frames(1)
			var now: Vector3 = her.held.global_basis.z.normalized()
			most[0] = maxf(most[0], rad_to_deg((chest.inverse() * her._chest.basis).get_rotation_quaternion().get_angle()))
			most[1] = maxf(most[1], hand.distance_to(her._hand_at[1].origin))
			most[2] = maxf(most[2], rad_to_deg(absf(Vector2(aim.x, aim.z).angle_to(Vector2(now.x, now.z)))))   # (to the side: up and back down is its kick)
			most[3] = rad_to_deg(aim.angle_to(now))
		Input.action_release("fire")
		moved.append(most)
	_check_all("another body: a shot goes through all of her, a charged one more, and her gun stays on what you aim at", {"she feels it": moved[0][0] > 5.0 and moved[0][1] > 0.06,
		"more of it": moved[2][0] > moved[1][0] * 1.7, "her chest doesn't move the gun": moved.all(func(m: Array) -> bool: return m[2] < 0.5), "it comes back to it": moved.all(func(m: Array) -> bool: return m[3] < 1.0)}, {"chest (degrees), free hand (m), gun to the side, off in the end (degrees)": moved})
	# Played as someone else with a gun in the hand: your shots don't look for the one in her hand any more.
	var had: bool = p.gun.view.outside != null
	third.body.who = 0
	var none: bool = p.gun.view.outside == null
	await _frames(5)
	var his: bool = p.gun.view.outside != null and third.body.him.is_ancestor_of(p.gun.view.outside)
	third.body.who = 1
	await _frames(5)
	_check("another body: picked with a gun in the hand, the shots come out of the one in the new hand", had and none and his and third.body.him.is_ancestor_of(p.gun.view.outside), [had, none, his])
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	await _frames(40)


func _small_checks(p, third) -> void:
	var her = third.body.him
	# Left standing she stands tall, ready to fight and at rest: her legs nearly straight, her feet close under her.
	# Her arms hang long at her sides, no gorilla arms: the elbows near under the shoulders.
	var stood := []
	var arms := []
	for at: float in [1.0, KeresFigure.CALM_AFTER + 0.4]:   # (before she plays with the sword)
		_put(p, OPEN)
		await _frames(30)
		third.body._state.busy = at
		await _frames(60)
		var hips: float = her._now[BodyPose.HIPS_AT].y
		stood.append([hips, absf(her._foot[0].x - her._foot[1].x), absf(her._foot[0].z - her._foot[1].z)])
		for upper: int in [4, 6]:   # (her right arm, her left one)
			var arm: Vector3 = her.bones.get_bone_global_pose(upper + 1).origin - her.bones.get_bone_global_pose(upper).origin
			arms.append(snappedf(absf(arm.x) / arm.length(), 0.01))
	_check("another body: she stands tall, no crouch and no legs apart", stood.all(func(v: Array) -> bool: return v[0] > 0.98 and v[1] < 0.36 and v[2] < 0.36), {"hips up, feet apart (sideways, ahead)": stood})
	_check("another body: her arms hang at her sides, the elbows not out", arms.size() == 4 and arms.max() < 0.55, {"how far out each upper arm goes (0 = straight down, 1 = level)": arms})
	# Every jump stretches her, however like the last one it is.
	var stretched := []
	for i in 3:
		_put(p, OPEN)
		await _frames(45)
		Input.action_press("jump")
		var most := 0.0
		for f in 20:
			await _frames(1)
			most = maxf(most, her.stretch.x)
		Input.action_release("jump")
		stretched.append(most)
		await _until(func() -> bool: return p.is_on_floor(), 120)
	_check("another body: every jump stretches her, the next one as much as the first", stretched.min() > 0.05 and stretched.max() - stretched.min() < 0.02, stretched)
	# Off in the middle of turning the sword over at rest: it goes back into the run from where it is, it doesn't jump there.
	var jumped := []
	for at: float in [-1.0, 0.6]:   # (first: she sets off with the sword at rest)
		_put(p, OPEN)
		await _frames(30)
		third.body._state.busy = KeresFigure.CALM_AFTER + 1.6 + at if at > 0.0 else 0.0
		await _frames(1)
		var played: float = her._plays
		var was: Quaternion = her._blade_at.basis.get_rotation_quaternion()
		var most := 0.0
		Input.action_press("move_forward")
		for f in 24:
			await _frames(1)
			var now: Quaternion = her._blade_at.basis.get_rotation_quaternion()
			most = maxf(most, rad_to_deg(was.angle_to(now)))
			was = now
		Input.action_release("move_forward")
		jumped.append([played, most, her._plays])
		await _frames(30)
	_check_all("another body: she sets off while she turns the sword over in her hand, and it glides back", {"she was turning it": jumped[1][0] > 0.2 and jumped[1][0] < 1.1, "she ran": jumped[1][2] < 0.0,
		"it doesn't jump": jumped[1][1] < 60.0}, {"[seconds into it, most degrees in a frame, after]": jumped})
	# Her hand is on the edge as she climbs, the one made for that side.
	var open: Mesh = (her.get_node("Figure/HandL/Open/Mesh") as MeshInstance3D).mesh
	_check("another body: her open left hand is a left one", open == load("res://assets/models/keres/hand_open_l.res") and (her.get_node("Figure/HandL/Open/Mesh") as Node3D).global_basis.determinant() > 0.0, open.resource_path)
	var mantle: Object = p.mantle
	var on := [mantle.mantle_enabled, mantle.mantle_from_ground]
	mantle.mantle_enabled = true
	mantle.mantle_from_ground = true
	_put(p, Vector3(14, 0.1, 36))
	await _frames(25)
	Input.action_press("move_forward")
	var climbed := await _until(func() -> bool: return mantle.active(), 90)
	var nearest := INF
	while mantle.active():
		if her._hand_for[1] == &"edge":
			var hand: Vector3 = her.figure.global_transform * (her._hand_at[1] as Transform3D).origin
			nearest = minf(nearest, absf(hand.y - 1.4) + absf(hand.z - 31.5) + her.falls_short[1])
		await _frames(1)
	Input.action_release("move_forward")
	mantle.mantle_enabled = on[0]
	mantle.mantle_from_ground = on[1]
	_check("another body: she climbs a ledge with her hand on its edge", climbed and nearest < 0.12, nearest)
	await _until(func() -> bool: return p.is_on_floor(), 60)


## Physics frames from the key till a cut hits the dummy in front (0: it never did).
func _cut_lands(p) -> int:
	var dummy: Node3D = null
	for e: Node in get_nodes_in_group("enemies"):
		if e is Node3D and (dummy == null or (e as Node3D).global_position.distance_to(OPEN) < dummy.global_position.distance_to(OPEN)):
			dummy = e
	if dummy == null:
		return 0
	_put(p, Vector3(dummy.global_position.x, 0.1, dummy.global_position.z + 2.2))
	p.rotation.y = 0.0
	await _frames(40)
	var hit := [0]
	var on := func(_r) -> void: hit[0] = maxi(hit[0], 1)
	p.sword.slashed.connect(on)
	Input.action_press("fire")
	var n := 0
	while hit[0] == 0 and n < 60:
		n += 1
		await _frames(1)
		if n == 3:
			Input.action_release("fire")
	Input.action_release("fire")
	p.sword.slashed.disconnect(on)
	await _frames(40)
	return n if hit[0] > 0 else 0


# ---------------------------------------------------------------- moves you only see with other settings than now

## Those things set, given back at the end: [[object, name, value]].
func _set_for_now(what: Array) -> Array:
	var was := what.map(func(w: Array) -> Array: return [w[0], w[1], w[0].get(w[1])])
	for w: Array in what:
		w[0].set(w[1], w[2])
	return was


## She runs, then the keys change (`then`: the one held from there on, "" = none). What the figure did each frame after that: [speed, how far the way it goes is off from
## the way it faces (degrees), hips up, its feet step, how far the two feet moved over the floor in that frame (m)].
func _runs_then(p, third, then: String, frames: int) -> Array:
	var him = third.body.him
	_put(p, OPEN)
	p.rotation.y = 0.0
	await _frames(30)
	Input.action_press("move_forward")
	await _frames(50)
	Input.action_release("move_forward")
	if then != "":
		Input.action_press(then)
	var out := []
	for i in frames:
		await _frames(1)
		var flat := Vector3(p.velocity.x, 0.0, p.velocity.z)
		var off := rad_to_deg(flat.angle_to(-him.global_basis.z)) if flat.length() > 0.5 else 0.0
		out.append([flat.length(), off, him._now[BodyPose.HIPS_AT].y, him._steps, him._foot[0].z - him._foot[1].z])
	if then != "":
		Input.action_release(then)
	await _frames(30)
	return out


func _soft_checks() -> void:
	var third = await _into_place()
	var p = _p()
	_p().looks.who = PlayerBody.KERES
	await _frames(20)
	var her = third.body.him
	var soft := [[p, "instant_ground", false], [p, "run_speed", 10.0], [p, "ground_accel", 20.0], [p, "ground_decel", 14.0]]
	# Let go of the keys she slides on: braced and low, no steps, till she stands.
	var was := _set_for_now(soft)
	var stops := await _runs_then(p, third, "", 90)
	var slides: Array = stops.slice(12).filter(func(v: Array) -> bool: return v[0] > 1.5)
	_check_all("another body: with a soft stop she brakes: she slides on braced and low, her feet planted, then stands up", {"she does slide on": slides.size() > 15, "no steps": slides.all(func(v: Array) -> bool: return v[3] < 0.05),
		"low": slides.all(func(v: Array) -> bool: return v[2] < 0.72), "one foot far ahead": slides.all(func(v: Array) -> bool: return v[4] > 0.6), "she stands again": stops[-1][0] < 0.1 and stops[-1][2] > 0.95},
		{"frames": slides.size(), "hips": [slides[0][2], stops[-1][2]], "feet apart": slides[0][4]})
	# Keys right against her run: she's round at once and slides on backwards, then runs off.
	var turns := await _runs_then(p, third, "move_back", 70)
	var backwards: Array = turns.filter(func(v: Array) -> bool: return v[0] > 1.5 and v[1] > 150.0)
	_check_all("another body: turning right round with a soft start she whips round, slides on backwards low on one hand, and runs off", {"backwards for a while": backwards.size() > 8, "no steps": backwards.slice(8).all(func(v: Array) -> bool: return v[3] < 0.05),
		"low": backwards.slice(8).all(func(v: Array) -> bool: return v[2] < 0.72), "off she goes": turns[-1][0] > 6.0 and turns[-1][1] < 10.0 and turns[-1][3] > 0.9}, {"frames": backwards.size(), "at the end": turns[-1]})
	# The hunter goes on as he did: he runs the way he goes.
	_p().looks.who = PlayerBody.HUNTER
	await _frames(10)
	var his := await _runs_then(p, third, "move_back", 70)
	_check_all("another body: the hunter's braking and turning stay as they were", {"he keeps stepping": his.slice(5, 20).all(func(v: Array) -> bool: return v[3] > 0.9 and v[1] < 20.0)}, {"his": his.slice(5, 8)})
	_p().looks.who = PlayerBody.KERES
	await _frames(10)
	her = third.body.him
	# All her speed at once (as it's set now): none of that, however she goes.
	p.instant_ground = true
	var slipped := [0]
	for then: String in ["", "move_back", "move_right"]:
		_put(p, OPEN)
		await _frames(20)
		Input.action_press("move_forward")
		await _frames(30)
		Input.action_release("move_forward")
		if then != "":
			Input.action_press(then)
		for i in 30:
			await _frames(1)
			slipped[0] += int(her._slips)
		if then != "":
			Input.action_release(then)
	_check("another body: with all her speed at once she never slides on", slipped[0] == 0, slipped)
	# Slow, she walks: tall, her hips rolling with her steps, long slow strides.
	var tall := []
	for speed: float in [2.5, 10.0]:
		p.run_speed = speed
		_put(p, OPEN)
		await _frames(30)
		Input.action_press("move_forward")
		await _frames(40)
		var low := INF
		var roll := [INF, -INF]
		for i in 50:
			await _frames(1)
			low = minf(low, her._now[BodyPose.HIPS_AT].y)
			roll = [minf(roll[0], her._now[BodyPose.HIPS].z), maxf(roll[1], her._now[BodyPose.HIPS].z)]
		Input.action_release("move_forward")
		tall.append([low, rad_to_deg(roll[1] - roll[0]), her._walk])
		await _frames(20)
	_check_all("another body: slow enough she walks, tall and from the hips, and at her run she runs", {"she walks": tall[0][2] > 0.95 and tall[1][2] < 0.01, "tall": tall[0][0] > 0.92 and tall[1][0] < 0.9, "her hips roll": tall[0][1] > 6.0 and tall[1][1] < 3.0},
		{"[lowest hips, how far they roll (degrees), walking]": tall})
	_set_for_now(was)
	await _up_and_down_checks(p, third)
	await _hand_checks(p, third)
	await _empty_hand_checks(p, third)
	_p().looks.who = PlayerBody.KERES
	await _mode_back()


## What can happen to her on top of that.
func _more_checks() -> void:
	var third = await _into_place()
	var p = _p()
	_p().looks.who = PlayerBody.KERES
	await _frames(20)
	var her = third.body.him
	await _more_pictures(p, her)
	await _braking_checks(p, third, her)
	await _air_checks(p, her)
	await _chain_and_edge_checks(p, her)
	await _water_checks(p, her)
	_p().looks.who = PlayerBody.KERES
	await _mode_back()


func _flat_of(p) -> Vector3:
	return Vector3(p.velocity.x, 0.0, p.velocity.z)


## Three pictures for every step of the game (180 against 60), a key pressed or let go between two steps: her speed answers only at the next one.
func _more_pictures(p, her) -> void:
	var ticks := Engine.physics_ticks_per_second
	var seen := {}
	for soft: bool in [false, true]:
		var was := _set_for_now([[p, "instant_ground", not soft], [p, "run_speed", 10.0], [p, "ground_accel", 20.0], [p, "ground_decel", 14.0]])
		_put(p, OPEN)
		p.rotation.y = 0.0
		await _frames(30)
		Engine.physics_ticks_per_second = 20
		await _frames(4)
		var slid := 0
		var digs := 0.0
		var fast := 0
		var late := 0
		for turn in 12:
			Input.action_release(["move_back", "move_forward"][turn % 2])
			Input.action_press(["move_forward", "move_back"][turn % 2])
			for i in 14 + turn % 3:   # (not always at the same moment between two steps)
				await process_frame
				slid += int(her._slips)
				digs = maxf(digs, her._digs)
				fast += int(p.velocity.length() > 8.0)
				late += int(p.velocity.dot(p.keys_way()) < 0.0)
		Input.action_release("move_back")
		Engine.physics_ticks_per_second = ticks
		seen[soft] = {"slid on": slid, "leaned into it": digs, "fast": fast, "keys ahead of her speed": late}
		_set_for_now(was)
		await _frames(30)
	_check_all("another body: with more pictures than steps she never brakes or leans for a speed that is hers at once, and does for a soft one", {"never at once": seen[false]["slid on"] == 0 and seen[false]["leaned into it"] < 0.05, "it was fast": seen[false]["fast"] > 60,
		"the keys were ahead": seen[false]["keys ahead of her speed"] > 3, "soft she does": seen[true]["slid on"] > 5 and seen[true]["leaned into it"] > 0.5}, seen)


func _braking_checks(p, third, her) -> void:
	var was := _set_for_now([[p, "instant_ground", false], [p, "run_speed", 10.0], [p, "ground_accel", 20.0], [p, "ground_decel", 14.0]])
	# Braking, the sword drags over the floor: sparks. A hit in the middle of it takes her first, then she slides on.
	for hit: bool in [false, true]:
		_put(p, OPEN)
		p.rotation.y = 0.0
		await _frames(30)
		Input.action_press("move_forward")
		await _frames(50)
		Input.action_release("move_forward")
		var sparks := 0
		var over_her := 0
		var both := 0
		var bent := 0.0
		var back := -INF
		for i in 40:
			await _frames(1)
			if hit and i == 14:
				p.invulnerable = false
				bent = her._now[BodyPose.CHEST].x
				p.take_hit(20.0, Vector3.BACK, "test melee")
			sparks += int(her._slips and third.body._drag_wait > 0.02)
			if hit and i > 14 and her._thrown < 0.1:
				over_her += 1
				both += int(her._slips)
			if hit and i > 14 and i < 30:
				back = maxf(back, her._now[BodyPose.CHEST].x)
		p.health = p.max_health
		if hit:
			_check("another body: hit while she brakes, the blow has her first", over_her > 2 and both == 0 and back > bent + 0.25, {"frames the blow has her": over_her, "braking in them": both, "chest, before and thrown back (radians)": [bent, back]})
		else:
			_check("another body: her sword sparks along the floor as she brakes", sparks > 3, sparks)
		await _frames(40)
	# Thrown straight sideways she keeps the stance she began in, whichever way she wobbles.
	_put(p, OPEN)
	await _frames(20)
	var stances := 0
	var slips := 0
	var before: bool = her._slips_back
	for i in 24:
		p.velocity = Vector3(9.0, 0.0, 0.0).rotated(Vector3.UP, 0.12 * sin(i * 2.0))
		await _frames(1)
		if her._slips and slips > 0:
			stances += int(her._slips_back != before)
		slips += int(her._slips)
		before = her._slips_back
	_check("another body: sliding on sideways she doesn't swap her feet back and forth", slips > 15 and stances == 0, {"sliding": slips, "swaps": stances})
	await _frames(40)
	_set_for_now(was)
	# Sprint Mode: what isn't the sprint is a walk, though a fast one.
	was = _set_for_now([[p, "sprint_mode", true]])
	var walks := {}
	for sprints: bool in [false, true]:
		_put(p, OPEN)
		await _frames(20)
		Input.action_press("move_forward")
		if sprints:
			Input.action_press("sprint")
		await _frames(50)
		walks[sprints] = [her._walk, _flat_of(p).length()]
		Input.action_release("move_forward")
		Input.action_release("sprint")
		await _frames(20)
	_set_for_now(was)
	_check("another body: with Sprint Mode on she walks fast, and runs only when she sprints", walks[false][0] > 0.4 and walks[true][0] < 0.05 and walks[true][1] > walks[false][1] + 2.0, {"[walking, m/s]": walks})
	# Round a bend she lies into it, running and in the air.
	var bends := {}
	for high: float in [0.0, 14.0]:
		_put(p, OPEN + Vector3.UP * high)
		await _frames(4 if high > 0.0 else 20)
		Input.action_press("move_forward")
		p.velocity.z = -12.0
		await _frames(16)
		var part: int = BodyPose.TILT if high > 0.0 else BodyPose.CHEST
		var straight: float = her._now[part].z
		for i in 16:
			p.rotation.y += 0.07
			await _frames(1)
		bends[high] = [rad_to_deg(her._now[part].z - straight), p.is_on_floor()]
		Input.action_release("move_forward")
		p.rotation.y = 0.0
		await _until(func() -> bool: return p.is_on_floor(), 200)
	_check("another body: she lies into a bend, running and in the air", bends[0.0][0] > 6.0 and bends[0.0][1] and bends[14.0][0] > 6.0 and not bends[14.0][1], {"[degrees, on the floor]": bends})
	await _frames(20)


## In the air: a hit throws her backwards from it, and your keys against the way she flies turn her round once.
func _air_checks(p, her) -> void:
	var out := {}
	for from: float in [0.0, PI * 0.5]:
		_put(p, OPEN + Vector3.UP * 14.0)
		p.rotation.y = 0.0
		await _frames(12)
		p.invulnerable = false
		var way := Basis(Vector3.UP, from) * Vector3.BACK   # (it flies this way: it came from the other side)
		p.take_hit(20.0, way, "test melee")
		var folded := 0.0
		var off := 180.0
		var flew := 0.0
		for i in 14:
			await _frames(1)
			folded = maxf(folded, minf(her._now[BodyPose.FOOT_R].y, her._now[BodyPose.FOOT_L].y))
			flew = maxf(flew, _flat_of(p).length())
			if i == 13:
				off = rad_to_deg((-her.global_basis.z).angle_to(-way))
		var in_air: bool = not p.is_on_floor()
		p.health = p.max_health
		out[from] = {"legs folded up": folded, "off from it (degrees)": off, "in the air": in_air, "flew": flew}
		await _until(func() -> bool: return p.is_on_floor(), 200)
		await _frames(30)
	_check_all("another body: a hit in the air folds her over it and carries her off backwards, looking at where it came from", {"in the air": out.values().all(func(v: Dictionary) -> bool: return v["in the air"] and v["flew"] > 1.5),
		"folded": out.values().all(func(v: Dictionary) -> bool: return v["legs folded up"] > 0.15), "looking at it": out.values().all(func(v: Dictionary) -> bool: return v["off from it (degrees)"] < 35.0)}, out)
	# Forward, then back and to the right: round to that at once, and never back again on the way.
	_put(p, OPEN + Vector3.UP * 14.0)
	p.rotation.y = 0.0
	var was := _set_for_now([[p, "instant_air", false], [p, "air_brake", 63.0]])   # (she flies on against your keys for a while)
	p.velocity = Vector3(0.0, 0.0, -12.0)
	Input.action_press("move_forward")
	await _frames(12)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	Input.action_press("move_right")
	var keys := Vector3(1.0, 0.0, 1.0).normalized()
	var offs := []
	var against := 0
	for i in 40:
		await _frames(1)
		if p.is_on_floor():
			break
		against += int(_flat_of(p).dot(keys) < 0.0)
		offs.append(rad_to_deg((-her.global_basis.z).angle_to(keys)))
	Input.action_release("move_back")
	Input.action_release("move_right")
	_set_for_now(was)
	var swings := 0.0
	for i in range(1, offs.size()):
		swings = maxf(swings, offs[i] - offs[i - 1])
	_check("another body: pushed back in the air she turns round to it once, and doesn't swing on the way", offs.size() > 20 and against > 5 and offs[0] > 60.0 and offs[-1] < 15.0 and swings < 3.0, {"flew on against it (frames)": against, "off from your keys (degrees)": [offs[0], offs[mini(12, offs.size() - 1)], offs[-1]], "most back in a frame": swings})
	await _until(func() -> bool: return p.is_on_floor(), 200)
	await _frames(20)


func _chain_and_edge_checks(p, her) -> void:
	# The hook takes her along the floor: slow, she steps after it leaning back; fast, her heels dig in. (She's told what a hook would tell her: where it really has hold of something, it lifts her.)
	var seen := {}
	for speed: float in [3.0, 9.0]:
		_put(p, OPEN)
		await _frames(20)
		var d = ThirdPersonFigure.Doing.new()
		d.on_floor = true
		d.pulled = true
		d.rope = her.global_position + Vector3(0.0, 1.6, -12.0)
		d.velocity = Vector3(0.0, 0.0, -speed)
		root.find_child("ThirdPerson", true, false).body.set_process(false)
		var strides := [INF, -INF]
		for i in 90:
			her.stand(d, 1.0 / 60.0)
			her.reach(1.0 / 60.0)
			if i > 40:
				strides = [minf(strides[0], her._foot[0].z), maxf(strides[1], her._foot[0].z)]
		seen[speed] = {"stepping": her._steps, "chest leans back": her._now[BodyPose.CHEST].x, "her foot goes": strides[1] - strides[0]}
		root.find_child("ThirdPerson", true, false).body.set_process(true)
		her.fresh()
	_check_all("another body: dragged along the floor by the hook she leans back against it, steps after it slowly, and digs her heels in when it's fast", {"steps": seen[3.0]["stepping"] > 0.9 and seen[3.0]["her foot goes"] > 0.2, "digs in": seen[9.0]["stepping"] < 0.05,
		"leans back": seen.values().all(func(v: Dictionary) -> bool: return v["chest leans back"] > 0.05)}, seen)
	# Sliding off an edge she isn't sitting on the floor any more.
	var board := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6.0, 0.5, 6.0)
	board.add_child(shape)
	board.collision_layer = 1
	root.add_child(board)
	board.global_position = OPEN + Vector3.UP * 16.0
	_put(p, OPEN + Vector3.UP * 16.4)
	p.rotation.y = 0.0
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(4)
	Input.action_press("slide")
	var on_it := INF
	var off_it := -INF
	var gone := 0
	for i in 60:
		await _frames(1)
		if p.slide.active() and p.is_on_floor():
			on_it = minf(on_it, her._now[BodyPose.HIPS_AT].y)
		elif not p.is_on_floor():
			gone += 1
			if gone < 40:
				off_it = maxf(off_it, her._now[BodyPose.HIPS_AT].y)
	Input.action_release("slide")
	Input.action_release("move_forward")
	board.queue_free()
	_check("another body: slid off an edge, she lets her legs down", on_it < 0.6 and gone > 20 and off_it > on_it + 0.25, {"hips on the board": on_it, "off it": off_it, "frames off it": gone})
	await _until(func() -> bool: return p.is_on_floor(), 200)
	await _frames(20)


## In water: going somewhere she lies along the way she goes, head first, her hair afloat behind her; staying, she's upright and treads.
func _water_checks(p, her) -> void:
	var pool = (load("res://scenes/level_kit/liquids/water.tscn") as PackedScene).instantiate()
	root.add_child(pool)
	pool.global_position = OPEN
	var there: Array[Rect2] = [Rect2(-10, -30, 20, 40)]
	pool.rects = there
	pool.top = 6.0
	pool.depth = 6.0
	await _frames(4)
	_put(p, OPEN + Vector3.UP * 4.0)
	p.rotation.y = 0.0
	await _frames(70)
	var swam: bool = p.swim.swimming()
	var up := func() -> float: return rad_to_deg((her.figure.global_basis * Basis.from_euler(Vector3.ZERO)).y.angle_to(Vector3.UP))
	var stays: float = up.call()
	var feet := [INF, -INF]
	for i in 90:
		await _frames(1)
		feet = [minf(feet[0], her._now[BodyPose.FOOT_R].z), maxf(feet[1], her._now[BodyPose.FOOT_R].z)]
	Input.action_press("move_forward")
	await _frames(60)
	var goes: float = up.call()
	var fast: float = p.velocity.length()
	var ends := Vector3.ZERO
	her.hair.finish()
	var per: int = her.hair.strands.per
	for i in range(per - 1, her.hair._at.size(), per):
		ends += her.hair._at[i]
	ends = ends / (her.hair._at.size() / float(per)) - her.hair.global_position
	Input.action_release("move_forward")
	pool.queue_free()
	_check_all("another body: in water she swims head first the way she goes, her hair out behind her, and treads where she stays", {"she swam": swam and fast > 3.0, "upright": stays < 25.0, "her feet tread": feet[1] - feet[0] > 0.2, "level": goes > 60.0, "hair behind her": ends.z > 0.12},
		{"lies (degrees)": [stays, goes], "foot goes": feet[1] - feet[0], "m/s": fast, "ends of her hair from her neck": ends})
	await _frames(20)


## Dashing where you look, and up a wall: all of her points the way she goes.
func _up_and_down_checks(p, third) -> void:
	var her = third.body.him
	var was := _set_for_now([[p.dash, "dash_where_you_look", true], [p.dash, "dash_time", 0.3]])
	var tilts := {}
	for look: float in [0.7, 0.0, -0.7]:
		_put(p, Vector3(0, 9, 30))
		_one_dash(p)
		p.head.rotation.x = look
		await _frames(6)
		Input.action_press("move_forward")
		Input.action_press("dash")
		var most := 0.0
		var climbs := 0.0
		for i in 16:
			await _frames(1)
			if p.is_dashing() and absf(her._now[BodyPose.TILT].x) > absf(most):
				most = her._now[BodyPose.TILT].x
				climbs = p.velocity.y
		Input.action_release("dash")
		Input.action_release("move_forward")
		tilts[look] = [rad_to_deg(most), climbs]
		await _until(func() -> bool: return p.is_on_floor(), 120)
	p.head.rotation.x = 0.0
	_set_for_now(was)
	_check_all("another body: a dash up or down takes all of her along, a flat one leaves her level", {"up": tilts[0.7][1] > 3.0 and tilts[0.7][0] > 15.0, "down": tilts[-0.7][1] < -3.0 and tilts[-0.7][0] < -15.0, "flat": absf(tilts[0.0][0]) < 8.0},
		{"[degrees, m/s up]": tilts})
	was = _set_for_now([[p.wallrun, "wallrun_enabled", true], [p, "jump_height", 3.0]])
	var on_wall := {}
	for look: float in [0.7, 0.0]:
		_put(p, Vector3(-34, 0.1, 22))
		p.rotation.y = 0.35
		p.head.rotation.x = look
		await _frames(20)
		Input.action_press("move_forward")
		await _frames(6)
		Input.action_press("jump")
		await _frames(8)
		Input.action_release("jump")
		var seen := [0, 0.0, 0.0]
		for i in 60:
			await _frames(1)
			if p.wallrun.active() and i > 25:
				seen = [seen[0] + 1, rad_to_deg(her._now[BodyPose.TILT].x), p.velocity.y]
		Input.action_release("move_forward")
		on_wall[look] = seen
		await _until(func() -> bool: return p.is_on_floor(), 120)
	p.head.rotation.x = 0.0
	p.rotation.y = 0.0
	_set_for_now(was)
	_check_all("another body: up a wall she runs the way she goes", {"on the wall": on_wall[0.7][0] > 5, "up it": on_wall[0.7][2] > 3.0, "she tilts back": on_wall[0.7][1] > 12.0, "along it she doesn't": on_wall[0.0][0] > 0 and absf(on_wall[0.0][1]) < 12.0},
		{"[frames, degrees, m/s up]": on_wall})


## Her hands can be bigger than her arms ask for: only hers, and what she holds stays in them.
func _hand_checks(p, third) -> void:
	var seen := {}
	var usual: float = p.looks.hand_size
	for size: float in [1.0, 2.0]:
		p.looks.hand_size = size
		_put(p, OPEN)
		await _frames(60)
		var her = third.body.him
		var hand: Node3D = her._shown[0][1]
		var grip := hand.get_node("Grip") as Node3D
		var fore: Vector3 = her.bones.get_bone_global_pose(5).origin - her.bones.get_bone_global_pose(4).origin
		seen[size] = {"hand": hand.basis.get_scale().x, "left": (her._shown[1][1] as Node3D).basis.get_scale().x, "off what she holds": (her.figure.global_transform * her._hand_at[0]).origin.distance_to(hand.to_global(grip.position / size)),
			"elbow out": absf(fore.x) / fore.length()}
	p.looks.hand_size = usual
	await _frames(5)
	var one: Dictionary = seen[1.0]
	var two: Dictionary = seen[2.0]
	_check_all("another body: her hands get as big as they're set, and what she holds stays in them", {"twice as big": absf(two["hand"] / one["hand"] - 2.0) < 0.02 and absf(two["left"] / one["left"] - 2.0) < 0.02,
		"still in her hand": absf(two["off what she holds"] - one["off what she holds"]) < 0.02, "her elbow stays in": two["elbow out"] < 0.55, "bigger than plain now": usual > 1.2}, seen)


## Her left hand is empty: the hook's launcher is only in it while the hook is out, and nowhere on her else.
func _empty_hand_checks(p, third) -> void:
	var her = third.body.him
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	_put(p, HOOK_AT)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.62
	await _frames(60)
	var before: Array = [her.launcher.visible, her._shown[1][0]]
	var biggest := 0.0
	var gripped := 0.0
	var came := -1
	var reached := false
	var chained := 0
	var short := -INF   # how far before her launcher the chain ended, at worst
	Input.action_press("grapple")
	for i in 40:
		await _frames(1)
		reached = reached or p.grapple.is_busy()
		if p.grapple.gear.chain.visible:
			chained += 1
			short = maxf(short, _chain_ends_short(p.grapple.gear, her.rope_from()))
		if her.launcher.visible:
			came = i if came < 0 else came
			biggest = maxf(biggest, her.launcher_there)
			gripped = maxf(gripped, (her.launcher.get_node("Hand") as Node3D).global_position.distance_to(her.hand_at(1)))
	var there: Array = [her.launcher.visible, her.launcher_there]
	var smokes: Array = [her.launcher, p.grapple.gear.launcher].map(func(l: Node) -> int: return l.find_children("*", "GPUParticles3D", true, false).size())
	_check("another body: the launcher in her hand has no smoke of its own to wake up at every throw (that waits for the picture); the one in your own view keeps its smoke", smokes == [0, 2], smokes)
	Input.action_release("grapple")
	p.grapple.release()
	var gone := -1
	var free := 0   # frames since the hook came back
	for i in 120:
		await _frames(1)
		free = free + 1 if not p.grapple.is_busy() else 0
		if gone < 0 and not her.launcher.visible:
			gone = free
	await _until(func() -> bool: return p.is_on_floor(), 240)
	# (hidden, it hangs nowhere: a punch and a ledge put it on her hip before)
	p.fist.punch()
	await _frames(4)
	var punching: bool = her.launcher.visible
	p.head.rotation.x = 0.0
	await _frames(60)
	_check_all("another body: her left hand is empty; the hook's launcher comes into it as she throws the hook, and goes when it's back", {"nothing in it": before[0] == false and before[1] == &"open", "she threw it": reached, "it's there at once": came >= 0 and came <= 3,
		"all of it": there[0] and absf(there[1] - 1.0) < 0.01, "a little too big first": biggest > 1.03 and biggest < 1.4, "in her hand": gripped < 0.12, "gone soon after": gone > 3 and gone < 30, "not on her hip in a punch": not punching, "empty again": her._shown[1][0] != &"wide" and not her.launcher.visible,
		"the chain comes out of it, always": chained > 20 and short <= 0.0},
		{"chain ends short by": short, "with a chain": chained, "before": before, "came after": came, "biggest": biggest, "off her hand": gripped, "gone after": gone, "now": her._shown[1][0]})

const HOOK_AT := Vector3(0, 0.1, 14)   ## (something overhead to hook there)


## How far from `mouth` the last link of the hook's chain ends (as hook_chain.gdshader lays them: from the claw back to you). 0 or less: it reaches it.
func _chain_ends_short(gear, mouth: Vector3) -> float:
	var skin := gear.chain.material_override as ShaderMaterial
	var from: Vector3 = skin.get_shader_parameter("from")
	var grow: float = skin.get_shader_parameter("grow")
	var k: float = skin.get_shader_parameter("near_pitch") / grow
	var links: int = gear.chain.multimesh.visible_instance_count
	return (from.distance_to(skin.get_shader_parameter("to")) + k) * pow(1.0 - grow, links) - k + from.distance_to(mouth)


# ---------------------------------------------------------------- her arms ("the arms, elbows and shoulders, what is that movement", 2026-12-26)

## How her arms are now, right and left: [her hand from her shoulder (m), her elbow over her shoulder (m), her elbow over her hand (m), her elbow's bend (degrees),
## how far out her upper arm goes (0..1), how far ahead of her (-1..1), her wrist past what a wrist does (degrees), her hand off the line of her forearm (degrees), nothing in it].
func _arms_now(her) -> Array:
	var out := []
	var up: Vector3 = her.figure.global_basis.orthonormalized().inverse() * Vector3.UP
	var chest: Basis = her._chest.basis.inverse()
	for i in 2:
		var shoulder: Vector3 = her.bones.get_bone_global_pose(4 + i * 2).origin
		var elbow: Vector3 = her.bones.get_bone_global_pose(5 + i * 2).origin
		var hand: Node3D = her._shown[i][1]
		var upper := (elbow - shoulder).normalized()
		var fore: Vector3 = (hand.transform.origin - elbow).normalized()
		out.append([shoulder.distance_to(hand.transform.origin), (elbow - shoulder).dot(up), (elbow - hand.transform.origin).dot(up), rad_to_deg(upper.angle_to(fore)),
			(chest * upper).x * (1.0 if i == 0 else -1.0), -upper.z, her.bend_over[i], rad_to_deg(fore.angle_to(-hand.transform.basis.y)), her._hand_for[i] == &"idle"])
	return out


func _arm_checks() -> void:
	var third = await _into_place()
	var p = _p()
	var her = third.body.him
	await _hold_weapon(p, Weapons.slot_of(&"sword"))
	var plays := {   # [her keys, how many frames, from which one it counts, whether she does it]
		"runs": [[[0, "move_forward", true]], 90, 20, func() -> bool: return her._steps > 0.9],
		"cuts": [[[0, "fire", true], [3, "fire", false], [18, "fire", true], [21, "fire", false], [36, "fire", true], [39, "fire", false]], 80, 0, func() -> bool: return third.body._state.act == "swing"],
		"cuts running": [[[0, "move_forward", true], [30, "fire", true], [33, "fire", false], [50, "fire", true], [53, "fire", false]], 90, 20, func() -> bool: return third.body._state.act == "swing" and her._steps > 0.5],
		"guards": [[[0, "aim", true], [40, "aim", false]], 70, 0, func() -> bool: return third.body._state.guard],
		"jumps": [[[0, "move_forward", true], [30, "jump", true], [50, "jump", false]], 80, 20, func() -> bool: return not p.is_on_floor()],
		"slides": [[[0, "move_forward", true], [30, "slide", true], [70, "slide", false]], 90, 20, func() -> bool: return p.sliding],
	}
	var told := {}
	var swings := [[], []]   # her free upper arm ahead, her left foot ahead
	for what: String in plays:
		var t := {"did": 0, "arms": 0, "folded": 0, "thrown out": 0, "wrist": 0, "free": 0, "droops": 0.0}
		var one: Array = plays[what]
		await _plays(p, OPEN, one[0], one[1], func(f: int) -> void:
			if f < one[2]:
				return
			t.did += int(one[3].call())
			var two := _arms_now(her)
			for i in 2:
				var a: Array = two[i]
				t.arms += 1
				t.folded += int(a[0] < 0.26)
				t["thrown out"] += int(a[1] > 0.02 and a[2] > 0.05 and a[3] > 40.0 and a[4] > 0.3)
				t.wrist += int(a[6] > 5.0)
				if a[8]:
					t.free += 1
					t.droops = maxf(t.droops, a[7])
			if what == "runs":
				swings[0].append(two[1][5])
				swings[1].append(-(her._foot[0] - her._foot[1]).z))
		told[what] = t
	var share := func(k: String) -> float: return told.values().map(func(t: Dictionary) -> float: return float(t[k]) / t.arms).max()
	_check_all("another body: her arms never fold up, no elbow is thrown out over its hand, and her wrists bend only as far as a wrist does", {"she did it all": told.values().all(func(t: Dictionary) -> bool: return t.did > 8),
		"not folded": share.call("folded") < 0.06, "elbows down": share.call("thrown out") < 0.08, "wrists": share.call("wrist") < 0.12}, told)
	_check_all("another body: a hand with nothing in it goes on from its forearm, it doesn't hang off it", {"it was free": told.values().all(func(t: Dictionary) -> bool: return t.free > 20),
		"goes on": told.values().all(func(t: Dictionary) -> bool: return t.droops < 36.0)}, told)
	var ahead: Array = swings[0]
	var with_leg := 0   # (her left arm goes ahead with her right foot)
	for i in ahead.size():
		with_leg += int(signf(ahead[i] - (ahead.max() + ahead.min()) * 0.5) == signf(swings[1][i]))
	_check_all("another body: running, her free arm swings from the shoulder, well ahead and well back, against her legs", {"ahead": ahead.max() > 0.35, "back": ahead.min() < -0.35, "against her legs": with_leg > ahead.size() * 0.75},
		{"upper arm (1 = straight ahead)": [ahead.min(), ahead.max()], "with the other leg": [with_leg, ahead.size()]})
	await _sword_arm_checks(p, third, her)
	await _arm_jump_checks(p, third, her)
	await _scarecrow_checks(p, third, her)
	await _cannon_checks(p, third, her)
	await _solid_again(third)
	await _mode_back()


## An arm that does nothing is never held out straight at the height of her shoulder: neither one with an empty hand, nor the one the sword just hangs in.
func _scarecrow_checks(p, third, her) -> void:
	var plays := {   # [from, her keys, how many frames, hit in this one, whether she does it]
		"jumps": [OPEN, [[0, "move_forward", true], [20, "jump", true], [30, "jump", false]], 75, -1, func() -> bool: return not p.is_on_floor()],
		"falls": [HIGH, [], 60, -1, func() -> bool: return not p.is_on_floor()],
		"is hit running": [OPEN, [[0, "move_forward", true]], 60, 25, func() -> bool: return her._shaken() > 0.0],
		"slashes in the air": [OPEN, [[0, "move_forward", true], [20, "jump", true], [30, "jump", false], [40, "fire", true], [43, "fire", false]], 75, -1, func() -> bool: return third.body._state.act == "swing" and not p.is_on_floor()],
	}
	var told := {}
	for what: String in plays:
		var one: Array = plays[what]
		var t := {"did": 0, "arms": 0, "scarecrow": 0}
		await _plays(p, one[0], one[1], one[2], func(f: int) -> void:
			if f == one[3]:
				_is_hit(p)
			if not one[4].call():
				return
			t.did += 1
			var s = third.body._state
			var two := _arms_now(her)
			for i in 2:
				if i == 0 and s.act == "swing" and s.act_t < s.act_length:
					continue
				var a: Array = two[i]
				t.arms += 1
				t.scarecrow += int(a[3] < 65.0 and a[1] - a[2] > -0.2 and a[4] > 0.4))   # (hers were bent 45 degrees out there, now 80 and more)
		told[what] = t
	_check_all("another body: an arm that does nothing is never held out straight at the height of her shoulder, like a scarecrow's", {"she did it all": told.values().all(func(t: Dictionary) -> bool: return t.did > 8),
		"bent, or hanging": told.values().all(func(t: Dictionary) -> bool: return t.scarecrow <= t.arms * 0.1)}, told)
	# Coming down in a slam her sword arm is up, the other isn't, and from behind you see the blade.
	var slam := {"did": 0, "sword hand": 9.0, "other hand": -9.0, "seen": 180.0}
	await _plays(p, HIGH + Vector3.UP * 6.0, [[6, "slide", true], [10, "slide", false]], 60, func(_f: int) -> void:
		if not p.slam.active() or p.is_on_floor():
			return
		slam.did += 1
		if slam.did < 10:   # (on her way there)
			return
		var two := _arms_now(her)
		slam["sword hand"] = minf(slam["sword hand"], two[0][1] - two[0][2])
		slam["other hand"] = maxf(slam["other hand"], two[1][1] - two[1][2])
		var blade: Vector3 = her.held.global_basis.y.normalized()
		var sees: Vector3 = (her.held.global_position - root.get_camera_3d().global_position).normalized()
		slam.seen = minf(slam.seen, rad_to_deg(asin(clampf(blade.cross(sees).length(), 0.0, 1.0)))))
	_check_all("another body: in a slam she has the sword up over her, where you see it, and her other hand down", {"she slammed": slam.did > 14, "sword up": slam["sword hand"] > 0.15, "the other down": slam["other hand"] < 0.0, "you see the blade": slam.seen > 30.0}, slam)
	# Hit as she stands, she's thrown back on her feet: she doesn't turn her back on it.
	var hit := {"thrown": 0, "turned": 0.0}
	var glides := _set_for_now([[p, "instant_ground", false], [p, "ground_decel", 14.0]])   # (at their own she stops within a picture)
	await _plays(p, OPEN, [], 100, func(f: int) -> void:
		if f in [3, 50]:   # (a hard one, from ahead and then from ahead of her left)
			p.invulnerable = false
			p.take_hit(25.0, -Vector3.FORWARD.rotated(Vector3.UP, 0.8 if f == 50 else 0.0), "test melee")
			p.health = p.max_health
		hit.thrown += int(f > 3 and third.body._state.on_floor and _flat_of(p).length() > 1.5)
		hit.turned = maxf(hit.turned, rad_to_deg((-her.global_basis.z).angle_to(Vector3.FORWARD))))
	_set_for_now(glides)
	_check_all("another body: hit as she stands she keeps her face to it", {"it threw her": hit.thrown > 8, "not turned away": hit.turned < 35.0}, hit)


## The hand cannon: down by her side as she goes, up at the crosshair in the very picture of a shot, down again.
func _cannon_checks(p, third, her) -> void:
	await _hold_weapon(p, Weapons.slot_of(&"pistol"))
	var usual: CarryPose = her._carry
	var c := {"pictures": 0, "ran": 0, "elbow over shoulder": -9.0, "as she runs on": -9.0, "hand under shoulder": 9.0, "wrist": 0.0, "hand": [], "with her steps": []}
	await _plays(p, OPEN, [[20, "move_forward", true]], 100, func(f: int) -> void:
		var a: Array = _arms_now(her)[0]
		c.pictures += 1
		c.ran += int(her._steps > 0.9)
		c["elbow over shoulder"] = maxf(c["elbow over shoulder"], a[1])
		c["hand under shoulder"] = minf(c["hand under shoulder"], a[2] - a[1])
		c.wrist = maxf(c.wrist, a[6])
		if her._steps > 0.9 and f > 60:   # (setting off she leans far ahead for a moment, and both her elbows come up behind her)
			c["as she runs on"] = maxf(c["as she runs on"], a[1])
			c.hand.append(a[1] - a[2])
			c["with her steps"].append(her._pumps[0]))
	c.hand = c.hand.max() - c.hand.min()
	var share: Array = c["with her steps"]
	c["with her steps"] = [share.min(), share.max(), usual.low_swings]
	_check_all("another body: she carries the hand cannon down by her side, and running that arm swings", {"she ran": c.ran > 30, "elbow never over her shoulder": c["elbow over shoulder"] < 0.0, "elbow down": c["as she runs on"] < -0.07, "hand down": c["hand under shoulder"] > 0.12,
		"her wrist can": c.wrist < 6.0, "it swings": c.hand > 0.15, "as far as the carry file says": absf(share.min() - usual.low_swings) < 0.02 and absf(share.max() - usual.low_swings) < 0.02}, c)
	# A shot, as she runs each way: how far off the crosshair the gun points to the side, and how far up. In the picture the shot is in, and when the kick is over.
	var shots := {}
	for go: String in ["", "move_forward", "move_left", "move_right", "move_back"]:
		var s := {"was down": 0.0, "at once": [], "raised": 0.0, "hand": -9.0, "then": 0.0, "bend": 180.0, "down again": 1.0, "speed": 99.0}
		_put(p, OPEN + Vector3(0, 0, -18.0) if go == "move_back" else OPEN)   # (a wall is close behind there)
		p.rotation.y = 0.0
		if go != "":
			Input.action_press(go)
		await _frames(45)
		s["was down"] = her._gun_up
		var off := func() -> Vector2:
			var to: Vector3 = (third.view.aims_at - her._model.muzzle().global_position).normalized()
			var way: Vector3 = -her.held.global_basis.z.normalized()
			return Vector2(rad_to_deg(Vector2(way.x, way.z).angle_to(Vector2(to.x, to.z))), rad_to_deg(asin(way.y) - asin(to.y)))
		Input.action_press("fire")
		await _until(func() -> bool: return third.body._flash.visible, 30)
		Input.action_release("fire")
		var first: Vector2 = off.call()
		s["at once"] = [snappedf(first.x, 0.1), snappedf(first.y, 0.1), her._gun_up]
		for i in 30:
			await _frames(1)
			s.raised = maxf(s.raised, off.call().y)
			s.hand = maxf(s.hand, _arm_now(her, 0)[2].y)
			s.speed = minf(s.speed, _flat_of(p).length())
			if i == 29:   # (how far the kick threw her hand up: from where it points)
				s.hand -= _arm_now(her, 0)[2].y
			if i >= 24:
				s.then = maxf(s.then, off.call().length())
				s.bend = minf(s.bend, _arms_now(her)[0][3])
		await _frames(70)
		s["down again"] = her._gun_up
		if go != "":
			Input.action_release(go)
		shots[go if go != "" else "standing"] = s
	var all := shots.values()
	var ran := shots.keys().all(func(go: String) -> bool: return go == "standing" or shots[go].speed > 5.0)
	_check_all("another body: a shot has the hand cannon up at the crosshair in its very picture, whichever way she runs; it kicks her arm up, and goes down by her side again", {
		"she ran": ran, "it was down": all.all(func(s: Dictionary) -> bool: return s["was down"] == 0.0), "up at once": all.all(func(s: Dictionary) -> bool: return s["at once"][2] == 1.0 and absf(s["at once"][0]) < 8.0 and s["at once"][1] > -4.0 and s["at once"][1] < 30.0),
		"it kicks": all.all(func(s: Dictionary) -> bool: return s.raised > 20.0), "all of her arm": all.all(func(s: Dictionary) -> bool: return s.hand > 0.12), "then at it": all.all(func(s: Dictionary) -> bool: return s.then < 4.0),
		"a long arm": all.all(func(s: Dictionary) -> bool: return s.bend < 50.0), "down again": all.all(func(s: Dictionary) -> bool: return s["down again"] == 0.0)}, shots)
	await _cannon_at_once_checks(p, third, her)
	# It's up as long as she charges a shot, and the numbers are the carry file's.
	_put(p, OPEN)
	await _frames(30)
	var charged := {"up": 0, "pictures": 0}
	Input.action_press("aim")
	for i in 40:
		await _frames(1)
		if i > 8 and p.gun.second_charge + p.gun.charge > 0.0:
			charged.pictures += 1
			charged.up += int(her._gun_up == 1.0)
	Input.action_release("aim")
	await _frames(90)
	var own: CarryPose = usual.duplicate()
	own.stays_up = 0.0
	own.goes_down = 0.0
	her._carry = own
	her.shot(0.3)
	charged["the shot"] = her._gun_up
	await _frames(12)
	charged["none of it"] = her._gun_up
	her._carry = usual
	await _frames(100)
	_check_all("another body: charging a shot keeps the hand cannon up, and how long it stays up is the carry file's", {"she charged": charged.pictures > 15, "up": charged.up == charged.pictures, "at 0 it's down at once": charged["the shot"] == 1.0 and charged["none of it"] == 0.0}, charged)
	# Hit with it down, it doesn't hang there as if nothing had been.
	var flung := {"most": 0.0, "up": 0.0}
	await _plays(p, OPEN, [], 40, func(f: int) -> void:
		var at: Vector3 = her._chest.basis.inverse() * ((her._shown[0][1] as Node3D).transform.origin - her.bones.get_bone_global_pose(4).origin)   # (seen from her chest: that leans back by itself)
		if f == 5:
			flung.was = at
			_is_hit(p)
		elif f > 5 and f < 20:
			flung.most = maxf(flung.most, at.distance_to(flung.was))
			flung.up = maxf(flung.up, her._gun_up))
	_check_all("another body: a hit flings the arm the hand cannon hangs in", {"it hung": flung.up == 0.0, "flung": flung.most > 0.12}, flung)
	her.shot(0.3)
	var up: float = her._gun_up
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	await _frames(3)
	_check("another body: the sword taken up right after a shot, nothing of the gun is left in her arm", up == 1.0 and her._gun_up == 0.0, [up, her._gun_up])
	await _hold_weapon(p, Weapons.slot_of(&"sword"))


## What else could catch her with it down, or make it jump.
func _cannon_at_once_checks(p, third, her) -> void:
	# The bullet itself leaves from the gun held up: out of an arm that hung down, and right after taking it up in place of the sword.
	var left := {}
	for taken_up: bool in [false, true]:
		_put(p, OPEN)
		p.rotation.y = 0.0
		await _frames(60)
		if taken_up:
			await _hold_weapon(p, Weapons.slot_of(&"sword"))
			p.arsenal.switch_to(Weapons.slot_of(&"pistol"))
		var was := {"down": her._gun_up == 0.0 or taken_up, "from": Vector3.ZERO, "swapped": 9.0}
		var sees := func(_a, _b, _c, _d) -> void:
			was["from"] = p.gun.view.muzzle_at() - p.global_position
		p.gun.shot.connect(sees)
		Input.action_press("fire")
		await _until(func() -> bool:
			was.swapped = her._swapped if was["from"] == Vector3.ZERO else was.swapped
			return third.body._flash.visible, 60)
		Input.action_release("fire")
		p.gun.shot.disconnect(sees)
		var way: Vector3 = -her.held.global_basis.z.normalized()
		was["points up"] = rad_to_deg(asin(way.y))
		await _frames(28)
		was["off"] = (was["from"] as Vector3).distance_to(p.gun.view.muzzle_at() - p.global_position)
		left["taken up just now" if taken_up else "from down"] = was
		await _frames(80)
	_check_all("another body: the bullet leaves the hand cannon where she holds it up, not down by her leg, also when she has just taken it up", {"it was down": left.values().all(func(w: Dictionary) -> bool: return w.down),
		"just taken up": left["taken up just now"].swapped < 0.16, "from up there": left.values().all(func(w: Dictionary) -> bool: return w.off < 0.2), "pointing ahead": left.values().all(func(w: Dictionary) -> bool: return w["points up"] > -4.0 and w["points up"] < 30.0)}, left)
	# A second shot, or a punch, while the first still throws it up: it never drops from one picture to the next.
	Engine.time_scale = 1.0 / SHARP
	var drops := {}
	for what: String in ["a shot", "a punch"]:
		_put(p, OPEN)
		await _frames(60 * SHARP)
		var d := {"kick": 0.0, "drop": 0.0, "did": false}
		her.shot(0.3)
		await _frames(1)
		var was := rad_to_deg(asin(-her.held.global_basis.z.normalized().y))
		for i in 40:
			if i == 8:
				d.kick = her._kicks()
				if what == "a shot":
					her.shot(0.3)
				else:
					third.body._act("punch")
			await _frames(1)
			d.did = d.did or i > 8 and (what == "a shot" and her._since_kick < 0.03 or third.body._state.act == "punch")
			var now := rad_to_deg(asin(-her.held.global_basis.z.normalized().y))
			d.drop = maxf(d.drop, was - now)
			was = now
		drops[what] = d
	Engine.time_scale = 1.0
	_check_all("another body: a second shot or a punch while a shot still throws the hand cannon up doesn't make it drop for a picture", {"it was thrown up": drops.values().all(func(d: Dictionary) -> bool: return d.kick > 0.3 and d.did),
		"no drop": drops.values().all(func(d: Dictionary) -> bool: return d.drop < 4.0)}, drops)
	# A look out of her own eyes and back, right after a shot: it hangs, that shot is long gone.
	her.shot(0.3)
	var up: float = her._gun_up
	third.show_from_behind(false)
	await _frames(20)
	third.show_from_behind(true)
	await _frames(3)
	_check("another body: seen from behind again the hand cannon hangs, whatever she shot before", up == 1.0 and her._gun_up == 0.0, [up, her._gun_up])
	# Two hands on a gun are two hands also while she isn't drawn (the camera right up against her); nothing else than what says so hangs by her side.
	await _hold_weapon(p, Weapons.slot_of(&"rifle"))
	her.visible = false
	var two: bool = her._two_hands() and not her._one_handed_gun()
	her.visible = true
	var hang := PackedStringArray()
	for f in ["blade", "bow", "long_sight", "one_hand", "swung", "two_hands"]:
		if (load("res://resources/player/carry/%s.tres" % f) as CarryPose).hangs:
			hang.append(f)
	_check_all("another body: only a gun for one hand hangs by her side, and a rifle never does because she isn't drawn", {"two hands": two, "only that": hang == PackedStringArray(["one_hand"])}, {"hang": hang})
	await _hold_weapon(p, Weapons.slot_of(&"pistol"))
	await _frames(20)


const SHARP := 3   # pictures for every one a test has: 180 a second

## Her arm and the blade in this picture, her standing upright: [way to her elbow, way of the blade, her hand from her shoulder (m), way of her hand].
func _arm_now(her, i: int) -> Array:
	var up: Basis = her.global_basis.orthonormalized().inverse() * her.figure.global_basis.orthonormalized()
	var shoulder: Vector3 = her.bones.get_bone_global_pose(4 + i * 2).origin
	var hand: Transform3D = (her._shown[i][1] as Node3D).transform
	return [up * (her.bones.get_bone_global_pose(5 + i * 2).origin - shoulder).normalized(), (up * her.held.transform.basis.y).normalized(), up * (hand.origin - shoulder), (up * hand.basis.y).normalized()]


## Degrees between the two that are furthest apart.
func _widest(ways: Array) -> float:
	var most := 0.0
	for i in ways.size():
		for j in range(i + 1, ways.size()):
			most = maxf(most, (ways[i] as Vector3).angle_to(ways[j]))
	return rad_to_deg(most)


## Running, her chest turns with every step, and the arm with the sword doesn't: it hangs down behind her, the blade lies still. Held either way round.
func _sword_arm_checks(p, third, her) -> void:
	var seen := {}
	for grip: int in [BladeStats.HandGrip.REVERSE, BladeStats.HandGrip.NORMAL]:
		var was := _set_for_now([[p.sword.st, "hand_grip", grip]])
		Engine.time_scale = 1.0 / SHARP
		var t := {"ran": 0, "elbow up": -9.0, "blade": [], "arm": [], "chest": [], "left out": []}
		await _plays(p, OPEN, [[0, "move_forward", true]], 100 * SHARP, func(f: int) -> void:
			if f < 60 * SHARP:
				return
			t.ran += int(her._steps > 0.9)
			var a := _arm_now(her, 0)
			t["elbow up"] = maxf(t["elbow up"], a[0].y)
			if f % SHARP == 0:
				t.arm.append(a[0])
				t.blade.append(a[1])
				t.chest.append(her.global_basis.orthonormalized().inverse() * her.figure.global_basis.orthonormalized() * her._chest.basis.z)
			t["left out"].append(_arms_now(her)[1][4]))
		Engine.time_scale = 1.0
		_set_for_now(was)
		seen["reverse" if grip == BladeStats.HandGrip.REVERSE else "normal"] = {"ran": t.ran, "elbow up": t["elbow up"], "blade swings": _widest(t.blade), "arm swings": _widest(t.arm), "chest swings": _widest(t.chest),
			"left elbow goes out": t["left out"].max() - t["left out"].min()}
	var all := seen.values()
	_check_all("another body: running with the sword her arm hangs by her side and the blade lies still behind her, whichever way round she holds it, while her chest turns with her steps", {
		"she ran": all.all(func(s: Dictionary) -> bool: return s.ran > 30 * SHARP), "her chest turned": all.all(func(s: Dictionary) -> bool: return s["chest swings"] > 20.0),
		"elbow down": all.all(func(s: Dictionary) -> bool: return s["elbow up"] < -0.15), "arm": all.all(func(s: Dictionary) -> bool: return s["arm swings"] < 30.0),
		"blade": seen.reverse["blade swings"] < 20.0 and seen.normal["blade swings"] < 38.0}, seen)   # (going along with her chest it is 34 and 51)
	_check_all("another body: running, her left elbow stays by her side, it doesn't flick out with every step", {"she ran": seen.reverse.ran > 30 * SHARP, "by her side": seen.reverse["left elbow goes out"] < 0.26}, seen)


## 180 pictures a second, as they play. What a hand, an elbow or the blade does from one picture to the next is never a jump.
func _arm_jump_checks(p, third, her) -> void:
	Engine.time_scale = 1.0 / SHARP
	var go := func(from: Vector3, keys: Array, frames: int, each: Callable) -> void:   # (frames as a test counts them)
		await _plays(p, from, keys.map(func(k: Array) -> Array: return [k[0] * SHARP, k[1], k[2]]), frames * SHARP, each)
	# Killed in the air her sword hand doesn't leave its way.
	var hand := [Vector3.ZERO, 0.0, 0]
	_put(p, HIGH)
	await _frames(40 * SHARP)
	hand[0] = _arm_now(her, 0)[2]
	p.health = 0.0
	for f in 12:
		await _frames(1)
		var at: Vector3 = _arm_now(her, 0)[2]
		hand[1] = maxf(hand[1], at.distance_to(hand[0]))
		hand[0] = at
		hand[2] += int(third.body._state.dead and not third.body._state.on_floor)
	p.health = p.max_health
	_check_all("another body: killed in the air her sword hand goes on from where it was", {"she was dead in the air": hand[2] > 6, "no jump": hand[1] < 0.06}, {"furthest in one picture (m)": hand[1], "pictures": hand[2]})
	# Out of the guard into a dash the blade goes round one way.
	var spins := {"blade": 0.0, "was": Vector3.ZERO, "dashed": 0, "turned": 0, "guard": 0}
	await go.call(OPEN, [[0, "aim", true], [40, "aim", false], [40, "move_forward", true], [41, "dash", true], [46, "dash", false]], 60, func(f: int) -> void:
		var b: Vector3 = _arm_now(her, 0)[1]
		if f > 30 * SHARP:
			spins.guard += int(third.body._state.guard)
			spins.dashed += int(third.body._state.dash > 0.5)
			spins.turned += int(her._spin.turning())
			spins.blade = maxf(spins.blade, rad_to_deg(b.angle_to(spins.was)))
		spins.was = b)
	_check_all("another body: out of the guard into a dash the blade goes round one way, it never jumps to the other side", {"guarded, dashed, it went round": spins.guard > 5 and spins.dashed > 5 and spins.turned > 5, "no jump": spins.blade < 30.0}, spins)
	# Up into the guard, as she runs and as she stands: her hand takes the handle the other way round (Hand Grip: reverse), and goes there from where it was.
	var fist := {"most": 0.0, "was": Vector3.ZERO, "swapped": 0, "for": &""}
	var grip := _set_for_now([[p.sword.st, "hand_grip", BladeStats.HandGrip.REVERSE], [p.sword.st, "guard_look", BladeStats.GuardLook.SPIN]])
	for runs: bool in [true, false]:
		await go.call(OPEN, [[0, "move_forward", runs], [40, "aim", true], [60, "aim", false]], 70, func(f: int) -> void:
			var y: Vector3 = _arm_now(her, 0)[3]
			if f > 35 * SHARP:
				if her._hand_for[0] != fist["for"]:
					fist.swapped += 1
					fist.most = maxf(fist.most, rad_to_deg(y.angle_to(fist.was)))
			fist["for"] = her._hand_for[0]
			fist.was = y)
	_set_for_now(grip)
	_check_all("another body: taking the handle the other way round for the guard, and back, her hand doesn't jump", {"it took it round": fist.swapped >= 4, "no jump": fist.most < 25.0}, fist)
	# The hook thrown straight up from a run: her hand goes round her shoulder, her arm no longer swings with her steps, and thrown again it goes on from where it is.
	var hook := {"near": 9.0, "out": 0, "swings": 1.0, "swung": 0.0, "was": Vector3.ZERO, "jump": 0.0, "throws": 0, "rope": false}
	p.head.rotation.x = 1.35
	var throws := func(f: int) -> void:
		var rope: bool = third.body._state.rope is Vector3
		var at: Vector3 = _arm_now(her, 1)[2]
		hook.throws += int(rope and not hook.rope)
		hook.rope = rope
		if f == 0:   # (she has just been put there)
			hook.was = at
		if her._hand_for[1] == &"launcher":
			hook.out += 1
			hook.near = minf(hook.near, at.length())
			hook.swings = her._pumps[1]
			hook.jump = maxf(hook.jump, at.distance_to(hook.was))
		else:
			hook.swung = maxf(hook.swung, her._pumps[1])
		hook.was = at
	await go.call(OPEN, [[0, "move_forward", true], [30, "grapple", true], [60, "grapple", false]], 62, throws)
	var from_run := hook.duplicate()
	for throw in 3:
		await go.call(OPEN, [[0, "grapple", true], [2, "grapple", false], [9 + throw, "grapple", true], [40, "grapple", false]], 42, throws)
	p.head.rotation.x = 0.0
	_check_all("another body: the hook thrown up, her hand goes round her shoulder and never through it, also when she throws again", {"thrown": hook.throws >= 3 and hook.out > 20 * SHARP, "round it": hook.near > 0.16, "no jump": hook.jump < 0.14}, hook)
	_check_all("another body: a hand that takes the launcher in a run stops swinging with her steps", {"it swung": from_run.swung > 0.8, "it was out long enough": from_run.out > 12 * SHARP, "it stopped": from_run.swings < 0.1}, from_run)
	Engine.time_scale = 1.0
	await _frames(20)


## The camera was close and went back: she's solid again, all of it (a rest of the fade would leave her in the see-through paint, darker).
func _solid_again(third) -> void:
	var body = third.body
	var seen := []
	for much: float in [0.5, 0.003, 0.0]:
		body.see_through = much
		body._fade()
		seen.append([body._faded.size(), body._faded.map(func(g: GeometryInstance3D) -> float: return maxf(g.transparency, float(g.get_instance_shader_parameter(&"fading")))).max()])
	_check_all("another body: once the camera is far enough again nothing of her is still see-through", {"she faded": seen[0][0] > 5 and seen[0][1] > 0.4, "all solid": seen[2][1] == 0.0}, {"parts, and the most see-through one": seen})


# ---------------------------------------------------------------- nothing about her is stiff or broken ("Fix them", 2026-12-25)

const KEYS: Array[String] = ["move_forward", "jump", "dash", "slide", "fire", "grapple", "aim", "melee"]
const HIGH := OPEN + Vector3.UP * 14.0

## She stands at `from`, then these keys: [[frame, key, down], ...]. `each` is called after every frame with its number.
func _plays(p, from: Vector3, keys: Array, frames: int, each: Callable) -> void:
	_put(p, from)
	_one_dash(p)
	p.rotation.y = 0.0
	await _frames(40 if from.y < 1.0 else 2)
	for f in frames:
		for k: Array in keys:
			if k[0] == f:
				if k[2]: Input.action_press(k[1])
				else: Input.action_release(k[1])
		await _frames(1)
		each.call(f)
	for k in KEYS:
		Input.action_release(k)
	await _until(func() -> bool: return p.is_on_floor() and not p.slam.active() and not p.sliding, 200)
	await _frames(20)


func _is_hit(p, from := Vector3.FORWARD) -> void:
	p.invulnerable = false
	p.take_hit(10.0, -from, "test melee")
	p.health = p.max_health


func _alive_checks() -> void:
	var third = await _into_place()
	var p = _p()
	var her = third.body.him
	await _hold_weapon(p, Weapons.slot_of(&"sword"))
	await _hold_checks(p, third, her)
	await _hit_checks(p, third, her)
	await _loose_checks(p, third, her)
	await _spin_checks(p, third, her)
	await _turn_over_checks(p, third, her)
	await _feet_checks(p, third, her)
	await _at_once_checks(p, third, her)
	await _mode_back()


# The sword is in her hand all through the guard, a slam ends in a blow, and a jump has more than one pose.
func _hold_checks(p, third, her) -> void:
	var g := {"guards": 0, "off": 0.0, "short": 0.0}
	await _plays(p, OPEN, [[0, "aim", true], [40, "aim", false]], 80, func(_f: int) -> void:
		g.guards += int(third.body._state.guard)
		var hand: Node3D = her._shown[0][1]
		g.off = maxf(g.off, her.held.global_position.distance_to(hand.to_global((hand.get_node("Grip") as Node3D).position / p.looks.hand_size)))
		g.short = maxf(g.short, her.falls_short[0]))
	_check_all("another body: up into the guard, in it and down again, the sword never leaves her hand", {"she guards": g.guards > 25, "in her hand": g.off < 0.02, "her arm gets there": g.short < 0.06}, g)
	var s := {"slams": 0, "tip": INF, "hips": INF, "feet": 0.0, "down": -1}
	await _plays(p, HIGH, [[8, "slide", true], [12, "slide", false]], 110, func(f: int) -> void:
		s.slams += int(p.slam.active())
		if s.slams > 0 and s.down < 0 and p.is_on_floor():
			s.down = f
		if s.down >= 0 and f < s.down + 16:
			s.tip = minf(s.tip, (her.figure.global_transform * her._blade_at * Vector3(0.0, 0.95, 0.0)).y - p.global_position.y)
			s.hips = minf(s.hips, her._now[BodyPose.HIPS_AT].y)
			s.feet = maxf(s.feet, her._foot[0].distance_to(her._foot[1])))
	_check_all("another body: a slam ends in a blow: she's down on wide legs, her sword in the floor", {"she slams": s.slams > 5 and s.down > 0, "sword down": s.tip < 0.25, "low": s.hips < 0.75, "wide": s.feet > 0.5}, s)
	var knees := {}
	var shapes := []
	for wait: int in [40, 46, 52, 58]:   # (off one foot, off the other)
		var j := {"up": PackedVector3Array(), "down": PackedVector3Array(), "knee": 0.0}
		await _plays(p, OPEN, [[0, "move_forward", true], [wait, "jump", true], [wait + 25, "jump", false]], wait + 75, func(f: int) -> void:
			if f < wait + 6 or p.is_on_floor():
				return
			if j.up.is_empty() and p.velocity.y > 0.0:
				j.up = her._now.duplicate()
				j.knee = her._now[BodyPose.FOOT_R].y - her._now[BodyPose.FOOT_L].y
			if p.velocity.y < -4.0:
				j.down = her._now.duplicate())
		knees[wait] = snappedf(j.knee, 0.01)
		if not j.up.is_empty() and not j.down.is_empty():
			shapes.append(range(BodyPose.PARTS).map(func(i: int) -> float: return (j.up[i] as Vector3).distance_to(j.down[i])).max())
	_check_all("another body: going up and coming down are two different poses, and the leg in front is the one that was", {"she jumped": shapes.size() == 4, "two poses": shapes.size() > 0 and shapes.min() > 0.25,
		"either leg": knees.values().min() < -0.08 and knees.values().max() > 0.08}, {"right foot over left, by when she jumps": knees, "apart": shapes})


# A hit goes through her whatever she does, and her speed stays hers. In first person it knocks what's in your hand.
func _hit_checks(p, third, her) -> void:
	var told := {}
	for what: String in ["standing", "running", "sliding"]:
		var h := {"was": Vector3.ZERO, "most": 0.0, "speed": [0.0, 0.0]}
		var keys := [] if what == "standing" else [[0, "move_forward", true]] if what == "running" else [[0, "move_forward", true], [30, "slide", true]]
		await _plays(p, OPEN, keys, 75, func(f: int) -> void:
			if f == 50:
				h.was = her._now[BodyPose.CHEST]
				h.speed[0] = _flat_of(p).length()
				h.did = p.sliding if what == "sliding" else p.is_on_floor()
				_is_hit(p)
			elif f > 50 and f < 62:
				h.most = maxf(h.most, rad_to_deg(her._now[BodyPose.CHEST].distance_to(h.was)))
				h.speed[1] = _flat_of(p).length())
		told[what] = h
	_check_all("another body: a hit throws her upper body back, standing, running and in a slide", {"she did": told.values().all(func(h: Dictionary) -> bool: return h.did) and told.running.speed[0] > 5.0,
		"thrown": told.values().all(func(h: Dictionary) -> bool: return h.most > 25.0)}, told)
	third.show_from_behind(false)
	await _frames(10)
	var moved := {}
	for slot: StringName in [&"sword", &"pistol"]:
		await _hold_weapon(p, Weapons.slot_of(slot))
		var held = p.sword.view if slot == &"sword" else p.gun.view
		var motion: HeldMotion = held._motion if slot == &"sword" else held.motion
		var knob: Object = p.sword.st if slot == &"sword" else held
		var usual: float = knob.hit_jolts
		for jolts: float in [usual, 0.0]:
			knob.hit_jolts = jolts
			_put(p, OPEN)
			await _frames(50)
			var was := motion.offset
			_is_hit(p)
			var most := 0.0
			for i in 12:
				await _frames(1)
				most = maxf(most, motion._hit_at.length())
			var left := 0.0
			for i in 60:
				await _frames(1)
			left = motion._hit_at.length()
			moved["%s at %.1f" % [slot, jolts]] = [snappedf(most, 0.001), snappedf(left, 0.0001), was]
		knob.hit_jolts = usual
	_check_all("first person: a hit from in front knocks the sword and the gun in your hand, and Hit Jolts at 0 it doesn't", {"both": moved.size() == 4, "it does": moved.values()[0][0] > 0.04 and moved.values()[2][0] > 0.04,
		"at 0 it doesn't": moved.values()[1][0] == 0.0 and moved.values()[3][0] == 0.0, "back in place": moved.values().all(func(m: Array) -> bool: return m[1] < 0.001)}, moved)
	await _hold_weapon(p, Weapons.slot_of(&"sword"))
	await _in_view_checks(p)
	await _only_looks_checks(p)
	third.show_from_behind(true)
	await _frames(10)


# After each slash of the row your hand and the handle stay in the picture (Hand Stays In View), and your arm off your health.
func _in_view_checks(p) -> void:
	var st: BladeStats = p.sword.st
	var cam: Camera3D = p.camera
	var usual := st.hand_stays_in_view
	var told := {}
	for stays: float in [usual, 1.0, 0.0]:
		st.hand_stays_in_view = stays
		var out := {}
		_put(p, OPEN)
		await _frames(60)
		for i in 54:   # (three slashes, 0.3 s apart)
			if i % 18 == 0: Input.action_press("fire")
			elif i % 18 == 3: Input.action_release("fire")
			await _frames(1)
			var swing: SwordSwing = p.sword.swing
			if swing != null and swing.time > swing.cuts_till() + 0.05 and swing.time < swing.length:
				var at: Vector3 = cam.global_transform.affine_inverse() * p.sword.view.pivot.global_position
				var tall: float = tan(deg_to_rad(cam.fov) * 0.5) * -at.z
				var size := cam.get_viewport().get_visible_rect().size
				var far := Vector2(absf(at.x) / (tall * size.x / size.y), absf(at.y) / tall) if at.z < 0.0 else Vector2(9, 9)
				var so_far: Array = out.get_or_add(swing.step, [0, Vector2.ZERO])
				so_far[0] += 1
				so_far[1] = (so_far[1] as Vector2).max(far.snapped(Vector2.ONE * 0.01))
		told[stays] = out
		await _frames(40)
	st.hand_stays_in_view = usual
	_check_all("first person: after each slash your hand stays in the picture, and Hand Stays In View at 1 it goes where the slash takes it", {"three slashes": told[usual].size() == 3 and told[1.0].size() == 3,
		"at 0 it's in the middle": told[0.0].size() == 3 and told[0.0].values().all(func(c: Array) -> bool: return c[1].x < 0.12 and c[1].y < 0.12),
		"in it": told[usual].values().all(func(c: Array) -> bool: return c[1].x < 0.95 and c[1].y < 0.95), "at 1 it left": told[1.0].values().any(func(c: Array) -> bool: return c[1].x > 1.0 or c[1].y > 1.0)}, told)


# How long a slash takes to get going (Far Windup) doesn't go by what is only for the eye; a hit on the way back to rest turns the sword by its jolt and no further.
func _only_looks_checks(p) -> void:
	var st: BladeStats = p.sword.st
	var view: SwordView = p.sword.view
	var was := _set_for_now([[st, "quick_cut", true], [st, "far_windup", 0.5]])
	var takes := []
	for from: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT]:
		_put(p, OPEN)
		await _frames(60)
		if from != Vector3.ZERO:
			_is_hit(p, from)
		await _frames(4)
		var off := view._motion._hit_at.length()
		Input.action_press("fire")
		await _frames(1)
		Input.action_release("fire")
		await _frames(1)
		takes.append([snappedf(p.sword.swing.windup, 0.0001), snappedf(off, 0.001)])
		await _frames(50)
	_check_all("first person: a hit that knocks your sword doesn't change when the slash after it lands", {"it was knocked": takes[0][1] < 0.001 and takes[1][1] > 0.03 and takes[2][1] > 0.03, "a way to go": takes[0][0] > 0.001,
		"the same": absf(takes[0][0] - takes[1][0]) < 0.0005 and absf(takes[0][0] - takes[2][0]) < 0.0005}, {"wind-up, knocked": takes})
	_set_for_now(was)
	var ways := []
	var jolt := [0.0]
	for hit: bool in [false, true]:
		var way: Array[Quaternion] = []
		await _plays(p, OPEN, [[20, "fire", true], [23, "fire", false]], 70, func(_f: int) -> void:
			if p.sword.swing.on() or p.sword.since_end >= st.recover_time:
				return
			if hit and way.is_empty():
				_is_hit(p, Vector3.RIGHT)
			way.append(view._plain.basis.get_rotation_quaternion())
			jolt[0] = maxf(jolt[0], view._motion._hit_tilt.length()))
		ways.append(way)
	var apart := 0.0
	for i in mini(ways[0].size(), ways[1].size()):
		apart = maxf(apart, (ways[0][i] as Quaternion).angle_to(ways[1][i]))
	_check_all("first person: a hit while the sword comes back to rest turns it by its jolt, it doesn't add up", {"on the way back": ways[0].size() > 6 and ways[1].size() > 6, "hit": jolt[0] > 0.2,
		"under it the same way back": apart < 0.05}, {"pictures": [ways[0].size(), ways[1].size()], "jolt": jolt[0], "apart": apart})


# Running she swings her sword arm, a guard sways with her steps, and on the hook her legs hang apart.
func _loose_checks(p, third, her) -> void:
	var seen := {}
	for what: String in ["sword arm", "guard"]:
		var r := {"from": Vector3.INF, "to": -Vector3.INF, "runs": 0}
		await _plays(p, OPEN + Vector3(0, 0, 20), [[0, "move_forward", true], [20, "aim", what == "guard"]], 90, func(f: int) -> void:
			if f < 50:
				return
			var at: Vector3 = her._chest.affine_inverse() * (her._hand_at[0] as Transform3D).origin
			r.from = (r.from as Vector3).min(at)
			r.to = (r.to as Vector3).max(at)
			r.runs += int(her._steps > 0.0 and third.body._state.guard == (what == "guard")))
		seen[what] = [r.runs, (r.to - r.from).length()]
	_check_all("another body: running, her sword arm swings with her, and her guard isn't a statue's", {"she ran": seen["sword arm"][0] > 30 and seen["guard"][0] > 30, "arm": seen["sword arm"][1] > 0.18, "guard": seen["guard"][1] > 0.05}, seen)
	var k := {"pulled": 0, "apart": 0.0}
	p.head.rotation.x = 0.62
	await _plays(p, Vector3(0, 0.1, 14), [[5, "grapple", true]], 60, func(_f: int) -> void:
		if third.body._state.pulled:
			k.pulled += 1
			var off: Vector3 = her._now[BodyPose.FOOT_R] - her._now[BodyPose.FOOT_L]
			k.apart = maxf(k.apart, Vector2(off.y, off.z).length()))
	p.head.rotation.x = 0.0
	_check_all("another body: the hook drags her with her legs apart, not glued together", {"dragged": k.pulled > 5, "apart": k.apart > 0.3}, k)


# A slash that goes all round her spins her with it when nothing holds her feet, and only then.
func _spin_checks(p, third, her) -> void:
	var was := _set_for_now([[p.sword.st, "cut_arc", 240.0]])
	var spun := {}
	for what: String in ["standing", "in the air", "sliding"]:
		var s := {"flips": her.flips, "cuts": 0}
		var keys := [[34, "fire", true], [37, "fire", false]]
		if what == "sliding": keys = [[0, "move_forward", true], [25, "slide", true]] + keys
		await _plays(p, HIGH if what == "in the air" else OPEN, keys, 60, func(_f: int) -> void:
			s.cuts += int(third.body._state.act == "swing" and third.body._state.act_t < third.body._state.act_length))
		spun[what] = [s.cuts, her.flips - s.flips]
	_set_for_now(was)
	_check_all("another body: a slash all round her spins her with it in the air and in a slide, never on her feet", {"she cut": spun.values().all(func(a: Array) -> bool: return a[0] > 3), "on her feet": spun.standing[1] == 0,
		"in the air": spun["in the air"][1] == 1, "in a slide": spun.sliding[1] == 1}, spun)


# No arm, leg or hand of hers is the other way round one picture later.
func _turn_over_checks(p, _third, her) -> void:
	var worst := {}
	var plays := {
		"guard": [OPEN, [[0, "aim", true], [30, "aim", false]]], "run, slide, stop": [OPEN, [[0, "move_forward", true], [30, "slide", true], [55, "slide", false], [58, "move_forward", false]]],
		"three cuts": [OPEN, [[0, "fire", true], [3, "fire", false], [18, "fire", true], [21, "fire", false], [36, "fire", true], [39, "fire", false]]], "a cut into the guard": [OPEN, [[0, "fire", true], [3, "fire", false], [12, "aim", true]]],
		"dash and jump": [OPEN, [[0, "move_forward", true], [25, "dash", true], [28, "dash", false], [45, "jump", true]]], "hook": [Vector3(0, 0.1, 14), [[5, "grapple", true], [40, "grapple", false]]], "slam": [HIGH, [[8, "slide", true], [12, "slide", false]]]}
	for what: String in plays:
		if what == "hook":
			p.head.rotation.x = 0.62
		var had := {}
		var most := [0.0, -1]
		await _plays(p, plays[what][0], plays[what][1], 85, func(f: int) -> void:
			for b: int in [4, 5, 6, 7, 8, 9, 12, 13]:
				var base: Basis = her._chest.basis if b < 8 else her._pelvis.basis
				var now: Basis = base.inverse() * her.bones.get_bone_global_pose(b).basis.orthonormalized()
				if had.has(b) and f > 0:
					var was: Basis = had[b]
					var turned := rad_to_deg((Basis(Quaternion(was.y, now.y)) * was).get_rotation_quaternion().angle_to(now.get_rotation_quaternion()))
					if turned > most[0]:
						most[0] = turned
						most[1] = b
				had[b] = now)
		p.head.rotation.x = 0.0
		worst[what] = most
	_check("another body: no part of an arm or a leg turns over from one picture to the next", worst.values().all(func(w: Array) -> bool: return w[0] > 0.5 and w[0] < 75.0), {"[most degrees in a frame, which bone]": worst})


# Out of a wide stance she steps a foot at a time; in a slide her boots lie on the floor, not in it.
func _feet_checks(p, third, her) -> void:
	var f := {"was": [], "both": 0, "one": 0, "wide": 0.0}
	await _plays(p, OPEN, [[0, "fire", true], [3, "fire", false], [18, "fire", true], [21, "fire", false], [36, "fire", true], [39, "fire", false]], 130, func(n: int) -> void:
		var s = third.body._state
		var now := [her._foot[0], her._foot[1]]
		if n > 36:
			f.wide = maxf(f.wide, now[0].distance_to(now[1]))
		if n > 40 and not (s.act == "swing" and s.act_t < s.act_length) and not (f.was as Array).is_empty():
			var goes := [0, 1].map(func(i: int) -> bool: return Vector2(now[i].x - f.was[i].x, now[i].z - f.was[i].z).length() * 60.0 > 0.5)
			f.both += int(goes[0] and goes[1])
			f.one += int(goes[0] != goes[1])
		f.was = now)
	_check_all("another body: out of a wide stance she steps a foot at a time", {"it was wide": f.wide > 0.6, "she stepped": f.one > 4, "one at a time": f.both <= 1}, f)
	var deep := {"slides": 0, "deepest": 0.0}
	await _plays(p, OPEN + Vector3(0, 0, 20), [[0, "move_forward", true], [30, "slide", true]], 75, func(n: int) -> void:
		if not p.sliding or n < 45:
			return
		deep.slides += 1
		for b: int in [10, 14]:
			var at: Transform3D = her.bones.global_transform * her.bones.get_bone_global_pose(b)
			for z: float in [0.05, -0.12]:   # (its heel, its ball)
				deep.deepest = maxf(deep.deepest, p.global_position.y - (at * (Vector3(0.0, -0.121, z) * 0.93)).y))
	_check_all("another body: in a slide her boots lie on the floor, not in it", {"she slides": deep.slides > 15, "on it": deep.deepest < 0.03}, deep)


# Put somewhere she stands there at once; killed she goes down on both legs; a block as she runs doesn't shake the blade loose; and a gun out of the guard sits right in her hand.
func _at_once_checks(p, third, her) -> void:
	var b := {"blocks": 0, "ends": 0, "jump": 0.0, "blade": false, "tip": Vector3.ZERO, "sways": 0.0}
	await _plays(p, OPEN + Vector3(0, 0, 24), [[0, "move_forward", true], [15, "aim", true]], 150, func(f: int) -> void:
		if f >= 40 and (f - 40) % 23 == 0:
			_is_hit(p, -p.global_basis.z)
		var tip: Vector3 = her._blade_at * Vector3(0.0, 0.95, 0.0)
		var knocked: bool = her._doing.blade != null
		b.blocks += int(knocked and not b.blade)
		if b.blade and not knocked:
			b.ends += 1
			b.jump = maxf(b.jump, tip.distance_to(b.tip))
		b.sways = maxf(b.sways, absf(her._sway) * her.guard_sways)
		b.blade = knocked
		b.tip = tip)
	_check_all("another body: a hit blocked as she runs ends without the blade jumping", {"blocked": b.blocks > 2 and b.ends > 2, "she sways": b.sways > 0.5, "no jump": b.jump < 0.05}, b)
	_put(p, OPEN)
	await _frames(40)
	var feet := her._foot.duplicate() as Array
	her._foot[0] = Vector3(0.3, 0.0, 0.9)
	her._foot[1] = Vector3(-0.3, 0.0, 0.9)
	third.body.fresh()
	await _frames(1)
	_check_all("another body: put somewhere, her feet are on the floor at once", {"she stands": feet[0].distance_to(her._foot[0]) < 0.1, "on it": her._lifts.max() < 0.005}, {"feet": [feet, her._foot], "lifts": her._lifts})
	var was := _set_for_now([[p.sword.st, "hand_grip", BladeStats.HandGrip.REVERSE], [p.sword.st, "guard_look", BladeStats.GuardLook.SPIN]])
	Input.action_press("aim")
	await _frames(30)
	var guards: bool = her._hand_for[0] == &"guard"
	p.arsenal.switch_to(Weapons.slot_of(&"pistol"))
	var off := 0.0
	var gun := 0
	for i in 30:
		await _frames(1)
		if her._path == null and her._hand_for[0] == &"held":
			gun += 1
			off = maxf(off, absf(her._other_way))
	Input.action_release("aim")
	_set_for_now(was)
	_check_all("another body: a gun taken out of the guard sits right in her hand", {"she guarded": guards, "then the gun": gun > 5, "never the wrong way round": off == 0.0}, {"guards": guards, "gun": gun, "off": off})
	await _hold_weapon(p, Weapons.slot_of(&"sword"))


# ---------------------------------------------------------------- the hair

## Her hair on its own, on a head that goes as `way` says (m/s at a time): how it hangs after each part.
class Head:
	var hair: FlowingStrands
	var neck := Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 0))
	var chest := Transform3D(Basis.IDENTITY, Vector3(0, 1.30, 0))
	var into := 0.0       ## how deep any of it was in her head or her back (0 = never)
	var into_back := 0.0  ## ...as many metres in her back, a moment after it flew into it
	var stretched := 0.0  ## how much longer than it is a strand ever was

	## `what`: "hair", or "sash" (the cloth at her hips), set as she has it.
	func _init(home: Node, what := "hair") -> void:
		var hers := (load("res://scenes/third_person/keres.tscn") as PackedScene).instantiate()
		hair = hers.get_node(what.capitalize())
		hers.remove_child(hair)
		hers.free()
		hair.owner = null
		home.add_child(hair)
		hair.flow(neck, chest, 0.0, true)
		hair.finish()

	func go(speed: Vector3, seconds: float, fps: int, turns := 0.0) -> void:
		for i in roundi(seconds * fps):
			neck.origin += speed / fps
			chest.origin += speed / fps
			neck.basis = neck.basis.rotated(Vector3.UP, turns / fps)
			chest.basis = neck.basis
			hair.flow(neck, chest, 1.0 / fps, false)
			hair.finish()
			_look()

	## A jump: up at 12 m/s, slowed by gravity, down again. How high the ends of her hair ever came, from her neck.
	func jump(fps: int) -> float:
		var up := 12.0
		var most := -INF
		for i in roundi(0.8 * fps):
			go(Vector3(0, up, -10), 1.0 / fps, fps)
			up -= 30.0 / fps
			most = maxf(most, ends().y)
		return most

	func _look() -> void:
		var s := hair.strands
		for i in s.points.size():
			if s.holds[i] > 0.3:
				continue
			var q := (neck.affine_inverse() * hair._at[i] - FlowingStrands.SKULL) / FlowingStrands.SKULL_WIDE
			into = maxf(into, 1.0 - q.length())
			q = chest.affine_inverse() * hair._at[i]
			if q.y > -0.25 and q.y < 0.05:
				into_back = maxf(into_back, (1.0 - Vector2(q.x / FlowingStrands.TRUNK.x, q.z / FlowingStrands.TRUNK.z).length()) * 0.14)
			if i % s.per > 0:
				stretched = maxf(stretched, hair._at[i].distance_to(hair._at[i - 1]) / hair._apart[i])

	## How steeply it hangs, all of it that hangs free: 90 = straight down, 0 = level (degrees).
	func hangs() -> float:
		var sum := 0.0
		var n := 0
		var s := hair.strands
		for i in s.points.size():
			if i % s.per > 2:
				var way := (hair._at[i] - hair._at[i - 1]).normalized()
				sum += rad_to_deg(asin(clampf(-way.y, -1.0, 1.0)))
				n += 1
		return sum / n

	## The middle of all the ends, from her neck.
	func ends() -> Vector3:
		var sum := Vector3.ZERO
		var per := hair.strands.per
		@warning_ignore("integer_division")
		var n := hair._at.size() / per
		for i in n:
			sum += hair._at[i * per + per - 1] - neck.origin
		return sum / n

	## How often the flat side of her locks turns over at once: [along one strand, more than 90 degrees from one point to the next beyond what the strand itself turns (a hairpin in it is left out: which way it turned there can't be told); between the two strands a lock lies on, against each other].
	func turned_over() -> Array:
		var per := hair.strands.per
		@warning_ignore("integer_division")
		var rows := hair.strands.points.size() / per
		var seen := [0, 0, 0]
		for s in rows:
			for i in range(2, per):
				var way := (hair._at[s * per + i] - hair._at[s * per + i - 1]).normalized()
				var before := (hair._at[s * per + i - 1] - hair._at[s * per + i - 2]).normalized()
				var side := _outer(s, i - 1)
				if before.dot(way) < -0.3:
					continue
				side = Quaternion(before, way) * side
				seen[0] += int(side.angle_to(_outer(s, i)) > deg_to_rad(90.0))
		var on: PackedFloat32Array = hair.strands.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		var pairs := {}
		for v in range(0, on.size(), 4):
			pairs[Vector2i(roundi(on[v]), roundi(on[v + 1]))] = true
		for two: Vector2i in pairs:
			for i in per:
				seen[1] += int(_outer(two.x, i).dot(_outer(two.y, i)) < -0.2)
				seen[2] += 1
		return seen

	func _outer(strand: int, i: int) -> Vector3:
		@warning_ignore("integer_division")
		var c := hair._picture.get_pixel(i, strand + hair.strands.points.size() / hair.strands.per)
		return Vector3(c.r, c.g, c.b)

	func fastest() -> float:
		var v := 0.0
		for g in hair._goes:
			v = maxf(v, g.length())
		return v


func _hair_checks() -> void:
	var told := {}
	for fps: int in [30, 60, 180]:
		var h := Head.new(root)
		h.go(Vector3.ZERO, 2.0, fps)
		var rest := h.ends()
		var still := h.fastest()
		h.go(Vector3(0, 0, -15), 1.0, fps)
		var run := h.ends()
		h.go(Vector3.ZERO, 0.12, fps)
		var stop := h.ends()
		h.go(Vector3.ZERO, 3.0, fps)
		var after := h.ends()
		h.go(Vector3(0, -30, 0), 0.8, fps)
		var fall := h.ends()
		h.go(Vector3.ZERO, 1.0, fps, TAU)
		told[fps] = [rest, run, stop, after, fall, still, h.into, h.stretched, h.into_back]
		h.hair.free()
	var t: Array = told[60]
	_check_all("her hair: it hangs down her back at rest and never quite stands still, trails behind her as she runs, swings on as she stops and sinks back", {
		"hangs": t[0].y < -0.35 and t[0].z > 0.05, "breathes": t[5] > 0.02 and t[5] < 2.0, "trails": t[1].z > t[0].z + 0.2, "not a flag": t[1].y < -0.05, "comes after": t[2].distance_to(t[0]) > 0.1,
		"sinks back": t[3].distance_to(t[0]) < 0.12, "lifts in a fall": t[4].y > t[0].y + 0.12}, {"told": t})
	_check_all("her hair: never in her head or her back, never longer than it is", {"head": told.values().all(func(a: Array) -> bool: return a[6] < 0.2), "back": told.values().all(func(a: Array) -> bool: return a[8] < 0.05),
		"length": told.values().all(func(a: Array) -> bool: return a[7] < 1.12)},
		{"told": told.values().map(func(a: Array) -> Array: return [a[6], a[7], a[8]])})
	var apart := 0.0
	for fps: int in [30, 180]:
		for i in 5:
			apart = maxf(apart, (told[fps][i] as Vector3).distance_to(t[i]))
	_check("her hair: it moves the same at 30, 60 and 180 frames a second", apart < 0.02, [apart, told])
	var cloth := {}
	for fps: int in [60, 180]:
		var c := Head.new(root, "sash")
		var rest := c.ends()
		c.go(Vector3(0, 0, -15), 0.7, fps)
		var run := c.ends()
		c.go(Vector3.ZERO, 0.12, fps)
		cloth[fps] = [rest, run, c.ends()]
		c.hair.free()
	_check_all("the cloth at her hips: it blows out behind her as she runs, the same at 60 and 180 frames a second", {"behind": cloth[60][1].z > cloth[60][0].z + 0.2,
		"same": range(3).all(func(i: int) -> bool: return cloth[60][i].distance_to(cloth[180][i]) < 0.03)}, cloth)
	# Her head bowed (she looks steeply down, or kneels dead): it hangs, it doesn't stand out behind her as it's combed.
	var bows := Head.new(root)
	bows.go(Vector3.ZERO, 1.0, 60)
	var stood := bows.hangs()
	bows.neck.basis = Basis(Vector3.RIGHT, deg_to_rad(-70.0))
	bows.go(Vector3.ZERO, 2.0, 60)
	_check("her hair: her head bowed, it hangs down", stood > 50.0 and bows.hangs() > 50.0, [stood, bows.hangs()])
	bows.hair.free()
	var highest := {}
	for fps: int in [30, 60, 180]:
		var jumps := Head.new(root)
		jumps.go(Vector3(0, 0, -10), 1.0, fps)
		highest[fps] = [jumps.ends().y, jumps.jump(fps)]
		jumps.hair.free()
	_check("her hair: a jump doesn't throw it up over her head", highest.values().all(func(a: Array) -> bool: return a[0] < 0.05 and a[1] < 0.10), highest)   # (running, it streams level with her neck; the top of her head is a quarter of a metre up)
	# Put somewhere else (a respawn, another place): it goes along at once, at rest.
	var h := Head.new(root)
	h.go(Vector3(0, 0, -15), 0.5, 60)
	h.neck.origin += Vector3(40, 3, 0)
	h.chest.origin += Vector3(40, 3, 0)
	h.hair.flow(h.neck, h.chest, 1.0 / 60.0, false)
	h.hair.finish()
	var far := 0.0
	for i in h.hair._at.size():
		far = maxf(far, h.hair._at[i].distance_to(h.neck * h.hair.strands.points[i]))
	var was: PackedVector3Array = h.hair._at.duplicate()
	h.hair.flow(h.neck, h.chest, 0.0, false)
	h.hair.finish()
	_check("her hair: put somewhere else she has it with her at once, and with the menu open it stands still", far < 0.1 and was == h.hair._at, far)
	h.hair.free()
	# Whichever way the wind comes from, its locks keep the same side out (turned over they show as holes and wedges in it).
	var winds := {}
	for wind: Vector3 in [Vector3(0, 0, -15), Vector3(0, 0, 15), Vector3(-15, 0, 0), Vector3(15, 0, 0), Vector3(0, -18, -10)]:
		h = Head.new(root)
		h.go(wind, 1.5, 60)
		winds[wind] = h.turned_over()
		h.hair.free()
	_check("her hair: its locks keep the same side out in every wind", winds.values().all(func(a: Array) -> bool: return a[0] == 0 and a[2] > 100 and a[1] < a[2] * 0.12), winds)
	# What it costs (the middle one of several goes: the computer may be busy with something else for a moment).
	h = Head.new(root)
	var goes: Array[float] = []
	for go in 9:
		var a := Time.get_ticks_usec()
		for i in 40:
			h.neck.origin.z -= 0.1
			h.hair.flow(h.neck, h.chest, 1.0 / 180.0, false)
		goes.append((Time.get_ticks_usec() - a) / 40000.0)
	goes.sort()
	_check("her hair: it costs well under a millisecond a frame", goes[4] < 1.0, goes)
	h.hair.free()
