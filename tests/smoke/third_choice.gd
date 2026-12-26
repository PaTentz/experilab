extends "res://tests/helpers/suite.gd"
## Third person as a choice for the whole game (scripts/third_person/): where it's switched, that it's kept, and what fights need from it.

const PLACE := 40   # resources/modes/third_person.tres: its own small place, always from behind him
const VERTIGO := 7
const OPEN := Vector3(0, 0.1, 40)   # room all round in that place


func sections() -> Array:
	return [
		section("thirdchoice", "Third person: F5, the pause menu and the Lab switch the same thing, and it's kept from place to place", func() -> void: await _choice_checks()),
		section("thirdfight", "Third person: enemies don't push the camera, the ring marks what his guard misses, he shows what hits him", func() -> void: await _fight_checks()).on_main(),
		section("thirdguns", "Third person: his gun points at the crosshair, flashes and shoots from its barrel; first person is as it was", func() -> void: await _gun_checks()).on_main(),
		section("thirdplaces", "Third person: a door behind him doesn't hide him, what people say can be read from there", func() -> void: await _place_checks()),
	]


func _third():
	return root.find_child("ThirdPerson", true, false)


func _press_f5() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F5
	key.keycode = KEY_F5
	key.pressed = true
	root.push_input(key)
	await _frames(3)


## Into its own place with the sword in hand, on open floor. Returns the ThirdPerson.
func _into_place():
	await _switch_mode(PLACE)
	var third = _third()
	await _until(func() -> bool: return third != null and third.on, 60)
	var p = _p()
	p.buttons.always_read = true   # (no mouse is caught in a test)
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	_put(p, OPEN)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	await _frames(25)
	return third


func _play_as(who: int, third) -> void:
	_p().looks.who = who
	await _frames(20)
	_check("third person: from here on you're %s" % ["the hunter", "Keres"][who], (third.body.him is KeresFigure) == (who == PlayerBody.KERES))


# ---------------------------------------------------------------- the choice

func _choice_checks() -> void:
	var lab = root.get_node("Lab")
	var settings = root.get_node("Settings")
	await _switch_mode(VERTIGO)
	var third = _third()
	var p = _p()
	await _until(func() -> bool: return third != null and third.player == p, 60)
	_check_all("third person: the game starts through your own eyes", {"it's there": third != null and third.player == p, "off": not third.on, "your own camera draws": root.get_camera_3d() == p.camera,
		"he isn't": not third.body.visible})
	var said := func(on: bool) -> bool: return third.on == on and third.third_person == on and (root.get_camera_3d() == third.view) == on and bool(settings.get_value("third_person")) == on
	await _press_f5()
	var f5: bool = said.call(true)
	settings.set_value("third_person", 0)
	await _frames(2)
	var menu_off: bool = said.call(false)
	settings.set_value("third_person", 1)
	await _frames(2)
	var menu_on: bool = said.call(true)
	lab.set_value("Third person", "third_person", false)
	await _frames(2)
	var lab_off: bool = third.on == false and root.get_camera_3d() == p.camera and not bool(settings.get_value("third_person"))
	lab.set_value("Third person", "third_person", null)
	await _press_f5()
	var after_lab: bool = said.call(true)
	_check_all("third person: F5, the pause menu and the Lab switch the same thing, the last one counts", {"F5": f5, "menu: off": menu_off, "menu: on": menu_on, "Lab: off": lab_off,
		"F5 after the Lab": after_lab})
	# The Lab's row shows what's on, so one click turns it over; its Undo brings your pick back.
	var row: Array = [lab.shown_value("Third person", "third_person"), lab.current_value("Third person", "third_person")]
	lab.set_value("Third person", "third_person", false)
	var clicked: bool = third.on
	lab.undo()
	await _frames(2)
	_check_all("third person: picked with F5, the Lab's switch shows it on; one click there and it's off; Undo brings your pick back", {"shown on, its own number off": row == [true, false], "one click": not clicked,
		"Undo": said.call(true) and settings.picked("third_person")}, {"row": row})
	# In the pause menu nothing moves: the picture is put right at once, and F5 is left alone.
	paused = true
	settings.set_value("third_person", 0)
	var out_now: bool = root.get_camera_3d() == p.camera
	settings.set_value("third_person", 1)
	var away: float = third.view.global_position.distance_to(p.global_position + Vector3.UP * 1.6)
	var in_now: bool = root.get_camera_3d() == third.view and away > 0.5 and away < third.view.distance + 1.5
	await _press_f5()
	var left_alone: bool = third.on
	paused = false
	await _frames(3)
	_check_all("third person: switched in the pause menu, the picture behind it is right at once", {"out": out_now, "in": in_now, "F5 does nothing there": left_alone}, {"metres from him": away})
	p.respawn()
	await _frames(5)
	var after_respawn: bool = third.on and root.get_camera_3d() == third.view
	await _switch_mode(27)   # (another place)
	third = _third()
	await _until(func() -> bool: return third.on, 60)
	_check_all("third person: it's kept when you die and from place to place", {"back at the start": after_respawn, "another place": third.on and root.get_camera_3d() == third.view and third.player == _p()})
	await _press_f5()
	var hands: Array = get_nodes_in_group(WeaponModel.IN_FRONT).filter(func(n: Node) -> bool: return n is GeometryInstance3D and _p().is_ancestor_of(n))
	_check_all("third person: back in first person nothing of it is left", {"your own camera draws": root.get_camera_3d() == _p().camera, "he is gone": not third.body.visible,
		"your hands are drawn": hands.size() > 5 and hands.all(func(g: Node) -> bool: return g.layers != 1 << 19)}, {"hands": hands.size()})
	settings.reset()
	await _mode_back()
	_check("third person: a place that starts from behind him leaves your pick alone", not _third().on and not bool(settings.get_value("third_person")))
	await _switch_mode(PLACE)
	third = _third()
	await _until(func() -> bool: return third.on, 60)
	var met: bool = third.on and not third.third_person and lab.needs_met("Third person", "distance")
	settings.set_value("third_person", 0)
	await _frames(2)
	_check_all("third person: in that place the Lab has the camera's settings, and picking first person in the menu gives it", {"its settings are there": met, "first person": not third.on and root.get_camera_3d() == _p().camera})
	settings.reset()
	await _mode_back()


# ---------------------------------------------------------------- fights

func _fight_checks() -> void:
	var third = await _into_place()
	var p = _p()
	await _enemy_behind(third, p)
	await _ring_checks(third, p)
	for who: int in [PlayerBody.HUNTER, PlayerBody.KERES]:
		await _play_as(who, third)
		await _hit_checks(third, p)
		await _blade_checks(third, p)
		await _dead_in_the_air(third, p)
		await _dead_in_a_slide(third, p)
	_p().looks.who = PlayerBody.KERES
	await _post_behind(third, p)
	root.get_node("Settings").reset()
	await _mode_back()


## An enemy between the camera and her: it's no wall, it goes see-through, and it's solid again once it's out of the way. In the comic (it's in a picture of its own, laid thinly over
## yours) and without it (each of its pieces goes see-through).
func _enemy_behind(third, p) -> void:
	for comic: bool in [true, false]:
		root.get_node("Look").comic.comic_look = comic
		await _frames(3)
		await _one_behind(third, p, comic)
		await _many_layers_behind(third, p, comic)
	root.get_node("Look").comic.comic_look = true
	await _frames(3)
	await _in_the_picture(third, p)


const BEHIND := Vector3(0.65, 0.05, 2.0)   # between the camera and her

func _stays(f, at: Vector3, frames: int, each := Callable()) -> void:
	for i in frames:
		f.global_position = at
		f.velocity = Vector3.ZERO
		await _frames(1)
		if each.is_valid():
			each.call()


## How much of this one you see through now, 0..1: what its picture is laid over yours with, or what its pieces say.
func _seen_through(third, f) -> float:
	var s = third.view.see_through
	if not s.fading.has(f):
		return 0.0
	if ComicLook.on:
		return 1.0 - s.picture._over.get_shader_parameter(&"shows")[s.fading.keys().find(f)] if s.picture.showing else 0.0
	return s._parts[f].keys().map(func(g: GeometryInstance3D) -> float: return g.transparency).min()


func _held(third, f) -> Array:
	var parts: Dictionary = third.view.see_through._parts.get(f, {})
	return parts.keys().filter(func(g: Variant) -> bool: return parts[g] is SeeThroughPiece)


## What the renderer was told of the pieces of this one: each a SeeThroughPiece.
func _pieces(third, f) -> Array:
	return _held(third, f).map(func(g: Variant) -> SeeThroughPiece: return third.view.see_through._parts[f][g])


func _one_behind(third, p, comic: bool) -> void:
	var how := "in the comic" if comic else "without the comic"
	var free: float = third.view._out
	var f = _spawn_fighter(p.global_position + Vector3(0.65, 0.1, 2.0))
	var solid: Array = []
	for g: Node in f.find_children("*", "GeometryInstance3D", true, false):
		solid.append([g, g.transparency])
	var glint := EdgeLight.new()   # (an attack you can parry: its light stays as bright as ever)
	f.add_child(glint)
	var least := [INF]
	await _stays(f, p.global_position + BEHIND, 30, func() -> void: least[0] = minf(least[0], third.view._out))
	var through := _seen_through(third, f)
	var held := _held(third, f)
	var pieces := _pieces(third, f)
	var masks := pieces.map(func(e: SeeThroughPiece) -> int: return e.on)
	var shadows := pieces.filter(func(e: SeeThroughPiece) -> bool: return e.shadow.is_valid()).size()
	var throws := held.filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).size()
	var bright: bool = is_zero_approx(glint.transparency) and not held.has(glint)
	var drawn: bool = held.size() == solid.size() and solid.all(func(g: Array) -> bool: return is_equal_approx(g[0].transparency, g[1])) if comic else held.is_empty()
	glint.queue_free()
	f.global_position = p.global_position + Vector3(0.0, 0.05, -7.0)
	await _frames(25)
	var as_it_was := func() -> bool: return solid.all(func(g: Array) -> bool: return is_equal_approx(g[0].transparency, g[1])) and _held(third, f).is_empty() and _seen_through(third, f) == 0.0 \
			and (not comic or third.view.see_through.picture.render_target_update_mode == SubViewport.UPDATE_DISABLED and not third.view.see_through.picture._over_it.visible)
	var back: bool = as_it_was.call()
	if comic:
		_check_all("third person, its picture: the renderer has it in there and not in yours, its shadow stays in yours, and all that ends with it", {"in there": masks.size() == solid.size() and masks.all(func(on: int) -> bool: return on & Layers.SEEN_THROUGH != 0 and on & third.view.cull_mask == 0),
			"its shadow in yours": shadows == throws and throws > 0, "in yours again": pieces.all(func(e: SeeThroughPiece) -> bool: return e.on == e.of.layers and e.on & third.view.cull_mask != 0), "no shadow twice": not pieces.any(func(e: SeeThroughPiece) -> bool: return e.shadow.is_valid())},
			{"layers": masks, "shadows": [shadows, throws]})
	_check_all("third person, %s: an enemy between the camera and her doesn't push it, and goes see-through till it's away" % how, {"the camera stayed": least[0] > free - 0.05, "see-through": absf(through - third.view.enemy_see_through) < 0.01,
		"drawn as it always is" if comic else "each piece by itself": drawn, "but not the light on its blow": bright, "solid again": back}, {"metres back": [free, least[0]], "see-through": through, "in its picture": [held.size(), solid.size()]})
	await _stays(f, p.global_position + BEHIND, 20)
	var was := _seen_through(third, f)
	await _press_f5()
	_check("third person, %s: to first person with an enemy in the way, it's solid" % how, was > 0.6 and as_it_was.call(), was)
	await _press_f5()
	f.queue_free()
	await _frames(3)


## One of many layers (hide over ribs over guts): all of them together are as see-through as the setting says, so you still see her behind it.
func _many_layers_behind(third, p, comic: bool) -> void:
	var f = _spawn_fighter(p.global_position + Vector3(0.65, 0.1, 2.0))
	var plates: Array[MeshInstance3D] = []
	for i in 6:
		var plate := MeshInstance3D.new()
		plate.mesh = BoxMesh.new()
		(plate.mesh as BoxMesh).size = Vector3(4.0, 4.0, 0.02)
		f.add_child(plate)
		plate.position = Vector3(0.0, 1.5, 0.1 * i - 0.25)
		plates.append(plate)
	await _stays(f, p.global_position + BEHIND, 30)
	var from: Vector3 = third.view.global_position
	var him: Vector3 = p.global_position + Vector3.UP * 1.5
	var between := plates.filter(func(g: MeshInstance3D) -> bool: return (g.global_transform * g.get_aabb()).intersects_segment(from, him) != null)
	var set_to: float = third.view.enemy_see_through
	var left := 1.0
	for g: MeshInstance3D in between:
		left *= g.transparency
	var held := _held(third, f)
	var right: bool = absf(_seen_through(third, f) - set_to) < 0.01 and between.all(func(g: MeshInstance3D) -> bool: return held.has(g)) if comic else left > set_to - 0.01 and between[0].transparency < 1.0
	_check("third person, %s: an enemy of many layers doesn't add up to a wall in front of her" % ("in the comic" if comic else "without the comic"), between.size() == 6 and right, [between.size(), left, _seen_through(third, f), set_to])
	f.queue_free()
	await _frames(3)


## The picture of those you see through (SeeThroughPicture): who is in it, that it's lit and drawn as everything else, and that nothing is ever left in it.
func _in_the_picture(third, p) -> void:
	var s = third.view.see_through
	var at: Vector3 = p.global_position + BEHIND
	var f = _spawn_fighter(at)
	var glass := MeshInstance3D.new()   # (see-through by itself: no last pass ever draws that)
	glass.mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.material_override = m
	f.add_child(glass)
	await _stays(f, at, 20)
	var all: Array = f.find_children("*", "GeometryInstance3D", true, false)
	_check("third person, its picture: all of it is in it but what's see-through by itself, and that goes see-through by itself", _held(third, f).size() == all.size() - 1 and all.size() > 1 and not _held(third, f).has(glass)
		and is_equal_approx(glass.transparency, third.view.enemy_see_through), [all.size(), _held(third, f).size(), glass.transparency])
	# As dark, with lines as thick, and burning red as over the whole picture.
	var look = root.get_node("Look").comic
	var thick: float = look.comic_line_enemies
	look.comic_line_enemies = 2.0
	var air: Environment = third.view.get_world_3d().environment
	var density := air.fog_height_density
	air.fog_height_density = 0.0123   # (nobody else changes this one)
	await _stays(f, at, 2)
	var last: ShaderMaterial = ComicLook.last_pass()
	var told: Array = s.picture._says.filter(func(what: StringName) -> bool: return s.picture._alone.get_shader_parameter(what) != last.get_shader_parameter(what))
	var its_air: Environment = s.picture._eye.environment
	_check_all("third person, its picture: drawn with the place's own last pass and light", {"told the same": told.is_empty() and s.picture._says.size() > 12, "the line": s.picture._alone.get_shader_parameter(&"lines").y == 2.0,
		"the light and fog of the place": is_equal_approx(its_air.fog_height_density, 0.0123) and SeeThroughPicture.OF_THE_PLACE.all(func(what: StringName) -> bool: return its_air.get(what) == air.get(what)), "no glow twice": not its_air.glow_enabled and not its_air.adjustment_enabled and its_air.tonemap_mode == Environment.TONE_MAPPER_LINEAR,
		"as big as yours": s.picture.size == Vector2i(Vector2(root.size) * root.scaling_3d_scale)}, {"not told": told})
	look.comic_line_enemies = thick
	air.fog_height_density = density
	# Lamps count only for a camera that sees their layer. This one sees no other thing of the place, and the one behind her doesn't see who is in here.
	var lamp := OmniLight3D.new()
	root.add_child(lamp)
	await _stays(f, at, 2)
	var lamps := root.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return not l.is_in_group(&"sun"))
	_check_all("third person, its picture: every lamp falls on them, and nobody is drawn twice", {"lamps": lamps.size() > 1 and lamps.all(func(l: Light3D) -> bool: return l.layers & Layers.SEEN_THROUGH != 0),
		"only they are in it": s.picture._eye.cull_mask == Layers.SEEN_THROUGH, "the camera behind her leaves them out": third.view.cull_mask & (Layers.SEEN_THROUGH | Layers.BOSS_LIGHT) == 0}, {"lamps": lamps.size()})
	lamp.queue_free()
	await _what_falls_on_them(third, p, f, at)
	await _what_lies_over(third, f, at)
	# Neon, beams of light: what's behind them is under their picture, what's in front is over it. They're drawn from far to near.
	var sheet: MeshInstance3D = s.picture._over_it
	var off: float = third.view.global_position.distance_to(sheet.global_position)
	_check("third person, its picture: a light behind them doesn't shine through at once", s.picture._over.render_priority == 0 and not sheet.sorting_use_aabb_center and off > 0.5 and off < third.view.global_position.distance_to(p.global_position), off)
	# It grows something new meanwhile; something is cut out of it.
	var hand := MeshInstance3D.new()
	hand.mesh = BoxMesh.new()
	f.add_child(hand)
	await _stays(f, at, ThirdPersonSeeThrough.LOOKS_AGAIN + 1)
	var copy: MeshInstance3D = hand.duplicate()
	_check("third person, its picture: a piece it grows meanwhile comes into it, a copy of a piece is in yours", _held(third, f).has(hand) and copy.layers == Layers.WORLD, [_held(third, f).has(hand), copy.layers])
	copy.free()
	hand.reparent(root)
	await _stays(f, at, ThirdPersonSeeThrough.LOOKS_AGAIN + 1)
	_check("third person, its picture: a piece that comes off it is a thing of its own at once", not _held(third, f).has(hand) and _held(third, f).size() > 0, _held(third, f).size())
	hand.reparent(f)
	await _stays(f, at, ThirdPersonSeeThrough.LOOKS_AGAIN + 1)
	# The comic is switched off and on with it in the way.
	look.comic_look = false
	await _stays(f, at, 20)
	var none := [_held(third, f).size(), hand.transparency, s.picture.showing]
	look.comic_look = true
	await _stays(f, at, 20)
	_check("third person, its picture: the comic switched off and on with an enemy in the way", none[0] == 0 and none[1] > 0.5 and not none[2] and _held(third, f).has(hand) and hand.transparency == 0.0 and s.picture.showing,
		[none, _held(third, f).size(), hand.transparency])
	# ...and in the Lab, where no time passes: it stays as see-through as it was.
	var lab = root.get_node("Lab")
	lab.open()
	await _frames(3)
	var stopped := paused
	look.comic_look = false
	await _frames(4)
	var without := _seen_through(third, f)
	look.comic_look = true
	await _frames(4)
	var with := _seen_through(third, f)
	lab.close()
	await _frames(2)
	_check("third person, its picture: the comic switched in the Lab while the game stands still, it's still see-through", stopped and absf(without - third.view.enemy_see_through) < 0.01 and absf(with - third.view.enemy_see_through) < 0.01, [stopped, without, with])
	await _stays(f, at, 20)
	# It dies: its body is hidden, what's left of it is another thing. No shadow of it stays on the floor.
	var body := f.get_node("Body") as Node3D
	var pieces := _pieces(third, f).filter(func(e: SeeThroughPiece) -> bool: return body.is_ancestor_of(e.of) and e.shadow.is_valid())
	var threw := pieces.map(func(e: SeeThroughPiece) -> bool: return e.throws)
	body.visible = false
	await _stays(f, at, 2)
	var throws := pieces.map(func(e: SeeThroughPiece) -> bool: return e.throws)
	body.visible = true
	await _stays(f, at, 2)
	_check("third person, its picture: its body is hidden (it died), and so is its shadow", threw.has(true) and not threw.has(false) and not throws.has(true) and not pieces.is_empty() and pieces.all(func(e: SeeThroughPiece) -> bool: return e.throws), [threw, throws])
	# It's gone, a piece of it lies about.
	hand.reparent(root)
	glass.reparent(root)
	f.queue_free()
	await _frames(3)
	_check("third person, its picture: it's gone, and what's left of it is solid and in nobody's picture", s.fading.is_empty() and s._parts.is_empty() and not s.picture.showing and hand.transparency == 0.0 and glass.transparency == 0.0,
		[s.fading.size(), hand.transparency, glass.transparency])
	hand.queue_free()
	glass.queue_free()
	await _frames(2)


## A light throws only the shadows of what a camera sees, and theirs sees nothing of the place: each piece of them gets only the lights nothing solid stands in front of.
func _what_falls_on_them(third, p, f, at: Vector3) -> void:
	var lights: SeeThroughLights = third.view.see_through.picture.lights
	var sun := get_first_node_in_group(&"sun") as DirectionalLight3D
	var lamp := OmniLight3D.new()
	lamp.shadow_enabled = true
	lamp.omni_range = 20.0
	root.add_child(lamp)
	var middle := at + Vector3.UP
	lamp.global_position = middle + third.view.global_basis.x * 6.0 + Vector3.UP
	var before := [4294967295, lamp.light_cull_mask]
	var holder := _block(lamp.global_position, 1.0)   # (the lamp is in something solid, as in a lantern: it shines out of it)
	var stood := sun.global_basis
	var high := func() -> void: sun.global_basis = Basis.looking_at(Vector3(-0.1, -1.0, -0.1))   # (the sky turns it another way each time, and the place has walls)
	high.call()
	# How many of its pieces each of the two falls on: none, some or all of them.
	var falls := func(l: Light3D) -> String:
		var on := _pieces(third, f).map(func(e: SeeThroughPiece) -> bool: return e.on & l.light_cull_mask != 0)
		return "none" if not on.has(true) else "some" if on.has(false) else "all"
	await _stays(f, at, SeeThroughLights.LOOKS_AGAIN + 5, high)
	var chosen := lights.lights.has(sun) and lights.lights.has(lamp)
	var free := [falls.call(sun), falls.call(lamp)]
	var to_the_sun := sun.global_basis.z.normalized()
	var top: GeometryInstance3D = null
	for g: GeometryInstance3D in _held(third, f):
		if top == null or (g.global_transform * g.get_aabb()).get_center().y > (top.global_transform * top.get_aabb()).get_center().y:
			top = g
	var hat := _block((top.global_transform * top.get_aabb()).get_center() + to_the_sun * 3.0, 0.2)
	await _stays(f, at, 6, high)
	var in_part: String = falls.call(sun)
	hat.queue_free()
	var roof := _block(middle + to_the_sun * 6.0, 3.0)
	var wall := _block(middle.lerp(lamp.global_position, 0.5), 2.5)
	await _stays(f, at, 6, high)
	var shut := [falls.call(sun), falls.call(lamp)]
	var yours := sun.light_cull_mask & Layers.WORLD != 0 and lamp.light_cull_mask & Layers.WORLD != 0
	# Solid, but nobody sees it and it throws no shadow (the lid over the Blade's shaft): light goes through.
	wall.queue_free()
	var lid := _block(middle.lerp(lamp.global_position, 0.5), 2.5)
	lid.set_meta(Layers.NO_SHADOW, true)
	await _stays(f, at, 6, high)
	var through_it: String = falls.call(lamp)
	lid.queue_free()
	# Another lamp comes nearer than the first: that one keeps its layer.
	var its_layer := lamp.light_cull_mask
	var nearer := OmniLight3D.new()
	nearer.shadow_enabled = true
	nearer.omni_range = 20.0
	root.add_child(nearer)
	nearer.global_position = middle - third.view.global_basis.x * 3.0 + Vector3.UP
	await _stays(f, at, SeeThroughLights.LOOKS_AGAIN + 5, high)
	var kept := lights.lights.has(nearer) and lamp.light_cull_mask == its_layer and nearer.light_cull_mask != its_layer
	nearer.queue_free()
	sun.shadow_enabled = false   # (it throws none at all: then it's on them wherever they are)
	await _stays(f, at, 6, high)
	var bare: String = falls.call(sun)
	sun.shadow_enabled = true
	roof.queue_free()
	await _stays(f, at, SeeThroughLights.LOOKS_AGAIN + 5, high)
	var again := [falls.call(sun), falls.call(lamp)]
	_check_all("third person, its picture: under a roof there's no sun on it and behind a wall no lamp, as in yours", {"both throw shadows": chosen, "in the open": free == ["all", "all"], "its head alone in the shade": in_part == "some",
		"under a roof, behind a wall": shut == ["none", "none"], "through what throws no shadow": through_it == "all", "a lamp keeps its layer": kept, "no shadows, no roof": bare == "all", "in the open again": again == ["all", "all"], "yours has them all along": yours}, {"free": free, "in part": in_part, "shut": shut, "bare": bare, "again": again})
	sun.global_basis = stood
	await _stays(f, p.global_position + Vector3(0.0, 0.05, -7.0), 25)
	_check("third person, its picture: nobody in it, every light is as it was", lights.lights.is_empty() and [sun.light_cull_mask, lamp.light_cull_mask] == before, [lights.lights.size(), sun.light_cull_mask, lamp.light_cull_mask])
	lamp.queue_free()
	holder.queue_free()
	await _stays(f, at, 25)


func _block(at: Vector3, size: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	var its := CollisionShape3D.new()
	its.shape = BoxShape3D.new()
	(its.shape as BoxShape3D).size = Vector3.ONE * size
	b.add_child(its)
	root.add_child(b)
	b.global_position = at
	return b


## The white of a hit, the red of "only dodge", a condition's glow: what isn't drawn by hand has it lying over it, and its picture lays it on too.
func _what_lies_over(third, f, at: Vector3) -> void:
	var over := func() -> Vector4: return third.view.see_through.picture._over.get_shader_parameter(&"over")[third.view.see_through.fading.keys().find(f)]
	var bare: Vector4 = over.call()
	f.feel.mark_glow(Color(0.0, 1.0, 0.0, 0.6))
	await _stays(f, at, 2)
	var glows: Vector4 = over.call()
	f.feel.mark_glow(Color(0.0, 1.0, 0.0, 0.0))
	await _stays(f, at, 2)
	var gone: Vector4 = over.call()
	_check("third person, its picture: what lies over its paint (a hit, a glow) lies over it there too", bare.w == 0.0 and glows.is_equal_approx(Vector4(0.0, 1.0, 0.0, 0.6)) and gone.w == 0.0, [bare, glows, gone])


## You see what's beside him, but his guard isn't there: the ring marks an attack from there. In front of him, or in first person when you see it, it doesn't.
func _ring_checks(third, p) -> void:
	p.invulnerable = true
	var f = _spawn_fighter(p.global_position + Vector3(0, 0.1, -3))
	f.target = p
	f.notice()
	f.brain_on = false
	await _frames(5)
	var ring = get_first_node_in_group("hud").threat_ring
	var got := {}
	for row: Array in [["in front", Vector3(0, 0.05, -2.6), true], ["beside him", Vector3(-1.3, 0.05, 0.25), true], ["in front, first person", Vector3(0, 0.05, -2.6), false]]:
		if third.on != row[2]:
			await _press_f5()
		f.cancel_move()
		await _until(func() -> bool: return f.move == null, 60)
		f.global_position = p.global_position + row[1]
		f.velocity = Vector3.ZERO
		await _frames(2)
		f.force_move(&"swipe")
		await _frames(3)
		var marks: Array = ring.marks.values().filter(func(m) -> bool: return m.want and m.attack)
		got[row[0]] = {"attacks": f.move != null, "seen": UiStyle.in_view(p.screen_camera(), ring.spot(f), ring.size, 24.0), "marks": marks.size(), "side": roundi(rad_to_deg(ring.angle_of(marks[0].dir))) if marks.size() > 0 else 0}
	f.cancel_move()
	f.queue_free()
	await _frames(3)
	if not third.on:
		await _press_f5()
	p.invulnerable = false
	var beside: Dictionary = got["beside him"]
	_check_all("third person: the ring marks an attack you see where his guard doesn't reach, not one in front of him", {"all attacked": got.values().all(func(g: Dictionary) -> bool: return g["attacks"]),
		"you saw them all": got.values().all(func(g: Dictionary) -> bool: return g["seen"]), "beside him: a mark there": beside["marks"] == 1 and absi(beside["side"] + 101) < 25,
		"in front: none": got["in front"]["marks"] == 0, "first person: none": got["in front, first person"]["marks"] == 0}, got)


func _hit(p, from: Vector3, amount: float) -> void:
	p.receive_hit(HitInfo.make(amount, -from, "test melee", 0, PackedStringArray(["melee"])))


## A hit throws him the way it went, harder the more it took; set to 0 nothing does; a burn ticking doesn't either.
func _hit_checks(third, p) -> void:
	var body = third.body
	var him = body.him
	p.conditions.clear()
	var lean := func(from: Vector3, amount: float) -> Vector3:
		_put(p, OPEN)
		p.health = p.max_health
		await _hitstop_over()
		await _frames(45)
		var at: Vector3 = him._now[BodyPose.CHEST]
		_hit(p, from, amount)
		var most := Vector3.ZERO
		for i in 12:
			await process_frame
			var off: Vector3 = him._now[BodyPose.CHEST] - at
			if off.length() > most.length():
				most = off
		return most
	var before: int = body.knocks
	var front: Vector3 = await lean.call(Vector3.FORWARD, 25.0)
	var behind: Vector3 = await lean.call(Vector3.BACK, 25.0)
	var small: Vector3 = await lean.call(Vector3.FORWARD, 8.0)
	var knocks: int = body.knocks - before
	body.flinch = 0.0
	var none: Vector3 = await lean.call(Vector3.FORWARD, 25.0)
	body.flinch = 1.0
	_check_all("third person: a hit throws him the way it went, harder the more it took", {"three hits": knocks == 3, "from the front: back": front.x > 0.15, "from behind: forward": behind.x < -0.15,
		"a small one less": small.length() < front.length() * 0.8, "set to 0: nothing": absf(none.x) < front.x * 0.25}, {"front": front, "behind": behind, "small": small, "set to 0": none})
	_put(p, OPEN)
	p.health = p.max_health
	await _hitstop_over()
	await _frames(45)
	# A hit lifts him a hand's breadth: he doesn't jump into the pose of a fall and back.
	_hit(p, Vector3.FORWARD, 25.0)
	var lifted := 0
	var floats := 0
	for i in 20:
		await process_frame
		lifted += int(not p.is_on_floor())
		floats += int(not body._state.on_floor)
	_check("third person: the small hop of a hit keeps his feet down", lifted > 3 and floats == 0, {"frames off the floor": lifted, "as in the air": floats})
	_put(p, OPEN)
	p.health = p.max_health
	await _hitstop_over()
	await _frames(20)


## What knocks your own blade about (a block, a perfect one, a broken guard, a wall) shows on his; a cut that's stopped, stops its arc.
func _blade_checks(third, p) -> void:
	var body = third.body
	var him = body.him
	var g = p.sword.guard
	var got := {}
	for what: String in ["block", "perfect", "broken"]:
		_put(p, OPEN)
		p.health = p.max_health
		await _hitstop_over()
		await _until(func() -> bool: return not g.broken() and g._lowered > 0.8, 200)
		g.meter = p.sword.st.guard_meter
		Input.action_press("aim")
		await _until(func() -> bool: return g.up, 30)
		if what != "perfect":
			await _until(func() -> bool: return not g.perfect(), 60)
			await _frames(10)
		if what == "broken":
			g.meter = 3.0
		var before: int = body.knocks
		var at: Transform3D = him._blade_at
		var arm: Vector3 = him._now[BodyPose.LEFT_AT]
		_hit(p, Vector3.FORWARD, 20.0)
		await _frames(2)
		var goal: Vector3 = him._pose[&"parry"][BodyPose.LEFT_AT]
		var near: float = him._now[BodyPose.LEFT_AT].distance_to(goal) / maxf(arm.distance_to(goal), 0.01)
		var far := 0.0
		var showed := false
		for i in 25:
			await process_frame
			far = maxf(far, rad_to_deg(him._blade_at.basis.y.angle_to(at.basis.y)) + him._blade_at.origin.distance_to(at.origin) * 100.0)
			showed = showed or body._state.broken > 0.5
		got[what] = {"knocks": body.knocks - before, "moved": far, "staggers": showed, "hurt": p.health < p.max_health, "far from the parry": near}
		Input.action_release("aim")
		await _frames(5)
	_check_all("third person: a block, a perfect one and a broken guard show on him, each its own way", {"his blade was knocked": got.values().all(func(r: Dictionary) -> bool: return r["moved"] > 8.0), "once each": got.values().all(func(r: Dictionary) -> bool: return r["knocks"] == 1), "only the broken one staggers him": got["broken"]["staggers"] and not got["block"]["staggers"] and not got["perfect"]["staggers"],
		"the perfect one took nothing": not got["perfect"]["hurt"], "it's a pose of its own, there at once": got["perfect"]["far from the parry"] < 0.5 and got["block"]["far from the parry"] > 0.7}, got)
	await _until(func() -> bool: return not g.broken(), 200)
	# A cut into a wall: thrown back, its arc goes no further.
	_put(p, Vector3(0, 0.1, 49.3))
	p.rotation.y = PI
	p.health = p.max_health
	await _hitstop_over()
	await _frames(45)
	var walls := [0]
	var clang := func() -> void: walls[0] += 1
	p.sword.clanged.connect(clang)
	var knocks: int = body.knocks
	Input.action_press("fire")
	await _until(func() -> bool: return walls[0] > 0, 40)
	Input.action_release("fire")
	await _frames(2)
	p.sword.clanged.disconnect(clang)
	var cut: bool = body.arcs._arcs.any(func(a) -> bool: return a.node.visible and a.stopped >= 0.0)
	_check_all("third person: a cut that hits a wall bounces back on him, and its arc stops there", {"it hit the wall": walls[0] == 1, "it threw him": body.knocks == knocks + 1, "the arc is cut short": cut}, {"knocks": body.knocks - knocks})
	p.rotation.y = 0.0
	_put(p, OPEN)
	await _frames(20)


## Killed in the air you're held there, and he falls to the floor. Alive again, he's back with you.
func _dead_in_the_air(third, p) -> void:
	var body = third.body
	_put(p, OPEN + Vector3.UP * 6.0)
	await _frames(2)
	p.health = 0.0
	p.process_mode = Node.PROCESS_MODE_DISABLED   # (as FightArena holds you)
	var high: float = p.global_position.y - OPEN.y
	var down := await _until(func() -> bool: return body.fell > high - 0.3 and body._state.on_floor, 120)
	await _frames(3)
	var fell: float = body.fell
	var low: float = body.global_position.y
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.health = p.max_health
	_put(p, OPEN)
	await _frames(5)
	_check_all("third person: killed in the air he falls to the floor", {"he was high up": high > 4.0, "he came down": down and absf(low) < 0.25 and absf(fell - high) < 0.3, "alive he's with you": body.fell == 0.0},
		{"metres up": high, "metres he fell": fell, "he lies at": low})


## Killed in the middle of a slide with the hook out: he goes down like any other time (no sparks, no chain), and the picture doesn't jump.
func _dead_in_a_slide(third, p) -> void:
	var body = third.body
	_put(p, Vector3(0, 0.1, 47.0))   # (a wall close ahead: his eyes are turned far to what's under the crosshair)
	p.rotation.y = PI
	await _frames(40)
	var look: Basis = third.view.global_basis
	var wide: float = third.view.fov
	var eyes_off: float = rad_to_deg((-p.camera.global_basis.z).angle_to(-look.z))
	p.health = 0.0
	p.sliding = true
	p.velocity = Vector3(0, 0, 9)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var turned := 0.0
	var wider := 0.0
	for i in 20:
		await process_frame
		turned = maxf(turned, rad_to_deg(look.get_rotation_quaternion().angle_to(third.view.global_basis.get_rotation_quaternion())))
		wider = maxf(wider, absf(third.view.fov - wide))
	var out: Dictionary = {"slides": body._state.sliding, "rope": body._state.rope, "dead": body._state.dead}
	p.sliding = false
	p.velocity = Vector3.ZERO
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.health = p.max_health
	p.rotation.y = 0.0
	_put(p, OPEN)
	await _frames(5)
	_check_all("third person: killed in a slide he goes down, and the picture stays where it was", {"his eyes were turned away from the view": eyes_off > 2.0, "it didn't turn": turned < 0.5, "nor widen": wider < 0.5,
		"he's out of the slide": out["dead"] and not out["slides"] and out["rope"] == null}, {"degrees": [eyes_off, turned, wider]})


## A thin post at the edge of the camera's way: standing still, it finds a place and stays there. (It went in and out for ever.)
func _post_behind(third, p) -> void:
	var post := StaticBody3D.new()
	post.collision_layer = Layers.SOLID
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.1
	tube.height = 6.0
	shape.shape = tube
	post.add_child(shape)
	root.add_child(post)
	var worst := 0.0
	var held := false
	for beside: float in [0.85, 0.93, 0.96, 0.99]:
		_put(p, OPEN)
		post.global_position = OPEN + Vector3(beside, 2.0, 2.9)
		third.view.fresh()
		await _frames(110)
		var least := INF
		var most := 0.0
		for i in 100:
			await process_frame
			least = minf(least, third.view._out)
			most = maxf(most, third.view._out)
		worst = maxf(worst, most - least)
		held = held or third.view._room < 0.95
	post.queue_free()
	await _frames(2)
	_check_all("third person: standing still with a post behind his shoulder, the camera stays still", {"the post was in its way": held, "still": worst < 0.05}, {"metres in and out": worst})


# ---------------------------------------------------------------- guns

func _gun_checks() -> void:
	var third = await _into_place()
	var p = _p()
	var body = third.body
	var view = p.gun.view
	await _hold_weapon(p, Weapons.slot_of(&"rifle"))
	await _frames(20)
	var worst := 0.0
	var ran := 0.0
	for go: String in ["", "move_left", "move_right", "move_back"]:
		_put(p, OPEN)
		if go != "":
			Input.action_press(go)
		await _frames(25)
		for i in 10:
			await process_frame
			var muzzle: Node3D = body._held().muzzle()
			var to: Vector3 = third.view.aims_at - muzzle.global_position
			worst = maxf(worst, rad_to_deg((-body.him.held.global_basis.z.normalized()).angle_to(to)))
			ran = maxf(ran, Vector2(p.velocity.x, p.velocity.z).length())
		if go != "":
			Input.action_release(go)
	_check_all("third person: a gun in both hands points at what's under the crosshair, whichever way he runs", {"he ran": ran > 5.0, "at it": worst < 6.0}, {"degrees off at worst": worst})
	await _hold_weapon(p, Weapons.slot_of(&"pistol"))   # (one in one hand hangs by Keres' side till she shoots: `secondarms`)
	_put(p, OPEN)
	await _frames(20)
	var at: Vector3 = body._held().muzzle().global_position
	var said: Vector3 = view.muzzle_at()
	Input.action_press("fire")
	var fired := await _until(func() -> bool: return body._flash.visible, 30)
	Input.action_release("fire")
	var flash: float = body._flash.global_position.distance_to(body._held().muzzle().global_position)
	var lit: float = view.flash_light.global_position.distance_to(body._held().muzzle().global_position)
	_check_all("third person: a shot flashes at his gun and leaves its barrel", {"streaks start there": said.distance_to(at) < 0.05 and at.distance_to(view.muzzle.global_position) > 0.2, "it flashed": fired,
		"at the barrel": flash < 0.05 and lit < 0.05}, {"metres off": [said.distance_to(at), flash, lit]})
	await _frames(30)
	await _press_f5()
	_check_all("third person: back in first person your own gun flashes and shoots from its own barrel", {"its own": view.muzzle_at().is_equal_approx(view.muzzle.global_position) and view.barrel() == null,
		"its light too": view.flash_light.position.is_zero_approx()})
	await _scope_checks(third, p)
	root.get_node("Settings").reset()
	await _mode_back()


## The sniper's scope is his own eyes: the shot comes from your own barrel, and switching while it's up turns you nowhere.
func _scope_checks(third, p) -> void:
	await _hold_weapon(p, Weapons.slot_of(&"sniper"))
	_put(p, OPEN)
	p.rotation.y = 0.6
	p.head.rotation.x = 0.1
	await _frames(20)
	Input.action_press("aim")
	var up := await _until(func() -> bool: return p.gun.scoped(), 120)
	await _press_f5()   # (first person till here: third person, looking through the scope)
	var turned := absf(angle_difference(p.rotation.y, 0.6)) + absf(p.head.rotation.x - 0.1)
	var through: bool = third.on and third.through_scope and root.get_camera_3d() == p.camera and not third.body.visible
	Input.action_release("aim")
	await _until(func() -> bool: return not p.gun.scoped(), 120)
	await _frames(3)
	var behind: bool = not third.through_scope and root.get_camera_3d() == third.view and third.body.visible
	Input.action_press("aim")
	await _until(func() -> bool: return p.gun.scoped(), 120)
	await _frames(2)
	var own: bool = third.through_scope and p.gun.view.outside == null and p.gun.view.muzzle_at().is_equal_approx(p.gun.view.muzzle.global_position)
	Input.action_release("aim")
	await _until(func() -> bool: return not p.gun.scoped(), 120)
	_check_all("third person: a scope is his own eyes, out of his own barrel, and switching with it up turns you nowhere", {"scoped": up, "through it": through, "turned nowhere": turned < 0.01,
		"down: behind him": behind, "his own barrel": own}, {"turned": turned})
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0


# ---------------------------------------------------------------- places

## Out of a door with your back to it: its frame and window would fill the picture. What people say shows as near as in first person.
func _place_checks() -> void:
	await _switch_mode(VERTIGO)
	var p = _p()
	var third = _third()
	await _until(func() -> bool: return third.player == p, 60)
	root.get_node("Settings").set_value("third_person", 1)
	await _frames(3)
	var door = get_first_node_in_group(Portal.GROUP)
	var shown := func() -> int: return door.pieces().filter(func(g: Node) -> bool: return g.visible).size()
	var before: int = shown.call()
	var out: Vector3 = door.global_basis.z.normalized()
	p.rotation.y = atan2(-out.x, -out.z)
	_put(p, door.global_position + out * door.exit_distance + Vector3.UP * 0.1)
	third.view.fresh()
	await _frames(10)
	var behind: float = door.to_local(third.view.global_position).z
	var hidden: int = shown.call()
	p.rotation.y += PI * 0.5
	await _frames(30)
	var again: int = shown.call()
	p.rotation.y -= PI * 0.5
	await _frames(10)
	await _press_f5()
	_check_all("third person: a door between the camera and him isn't drawn, and it's back after", {"it was between them": behind < 0.0, "not drawn": hidden == 0 and before > 2, "you turn: it's back": again == before,
		"first person: it's back": shown.call() == before}, {"pieces": [before, hidden, again], "the camera behind it": behind})
	var lines: Array = get_nodes_in_group(SpeechBubble.UP_CLOSE)
	_check("third person: the names over people's heads are found, to be read from where the camera is", lines.size() >= 1, lines.size())
	root.get_node("Settings").reset()
	await _mode_back()
