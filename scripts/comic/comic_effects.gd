class_name ComicEffects
extends RefCounted
## Slashes, sparks, glints, the health that flies to you, blood on the ground, the HUD's bars and letters, in the comic (ComicLook). In the game they fade by going see-through; here
## they stay solid and their shapes shrink: just before each picture, what the game says is left of one goes to its shader (before_picture()).

const LOOKS := "res://assets/materials/comic/effects/"
const HUD := "res://assets/materials/comic/hud.tres"
const POOLS := "res://assets/textures/comic/blood/"      ## the shape of each pool of the game (tools/comic/pools.gd)
const SOLID := 0.0005                                    ## what we set as "how see-through": anything else in there is the game's word
const INKED := {"slash": ComicWorld.Whose.YOURS, "his_slash": ComicWorld.Whose.ENEMY, "shard_ink": ComicWorld.Whose.FLIES, "health_ink": ComicWorld.Whose.FLIES,
	"splash": ComicWorld.Whose.FLIES, "spray": ComicWorld.Whose.FLIES}   ## what draws its own black line (the last pass sees nothing of what's see-through): as thick as whose
const STAR := 1.1                                        ## the black star behind a parry glint, how much bigger than it

const DUST := "res://scenes/fx/land_dust.tscn"             ## what you throw up as you land...
const DRAWN_DUST := "res://scenes/fx/land_dust_drawn.tscn"   ## ...and what it is in the comic: all of this of it
const DUST_IS: Array[StringName] = [&"mesh", &"amount", &"lifetime", &"explosiveness", &"emission_sphere_radius", &"direction", &"spread", &"flatness", &"gravity", &"initial_velocity_min",
	&"initial_velocity_max", &"damping_max", &"damping_min", &"scale_amount_min", &"scale_amount_max", &"scale_amount_curve"]   # (damping: the most first. Godot raises it to the least)

var world: ComicWorld
var lines: Array[float] = [1.0, 1.0, 1.0, 1.0]   ## how thick the black line is, for each ComicWorld.Whose (ComicLook)
var _health: Array[WeakRef] = []    # the pieces of health
var _sparks: Array[WeakRef] = []
var _trails: Array[WeakRef] = []    # an enemy's slashes
var _fades: Array[WeakRef] = []     # what the game fades by making it see-through
var _stars: Array[WeakRef] = []
var _laid: Array[WeakRef] = []      # the pools of blood: what draws each
var _pools := {}                    # a pool's picture -> the material it's drawn with
var _box := BoxMesh.new()
var _looks := {}                    # what was read, by its name (kept: the next spark would wait for the disk, and INKED be as thick as always)
var _others_inked := []             # what else draws its own black line: [a weakref to it, whose]


## Is this one of ours? (Then nothing else is done to it.)
func fit(g: GeometryInstance3D) -> bool:
	if g is ShedStrip:   # (it puts it on as it starts to fall)
		world.soft(g, &"look", _look("../blade/strip"))
		world.soft(g, &"material_override", _look("../blade/strip"))
		return true
	if g is EdgeLight:
		world.soft(g, &"material_override", _look("edge"))
		return true
	if g is BladeTrail or g.name == &"Trail":
		var up: Node = g
		while up != null and not up is Camera3D:
			up = up.get_parent()
		var yours := up != null   # (in your own view)
		world.soft(g, &"material_override", _look("slash" if yours else "his_slash"))
		if not yours:
			_add(_trails, g)
		return true
	if g is CPUParticles3D and g.scene_file_path == DUST:
		var drawn: Node = (BackgroundReader.here(DRAWN_DUST) as PackedScene).instantiate()
		for what in DUST_IS:
			world.soft(g, what, drawn.get(what))
		drawn.free()
		return true
	var over := g as GPUParticles3D
	if over != null and _are_sparks(over):
		world.soft(g, &"material_override", _look("shard"))
		_add(_sparks, g)
		return true
	var m := g as MeshInstance3D
	if m == null:
		return false
	var p := m.get_parent()
	if p is ParryGlint:
		_star_behind(p as ParryGlint)
		return true
	if m.mesh is ImmediateMesh and p is Shed:
		world.soft(m, &"material_override", _look("../blade/drunk_light"))
		return true
	if m.mesh is QuadMesh and p is SunkBody:
		world.soft(m, &"material_override", _look("../blade/blot"))
		return true
	if p is RipShard:
		world.soft(m, &"material_override", _look("health"))
		_add(_health, m)
		return true
	if m.material_override is ShaderMaterial and (m.material_override as ShaderMaterial).shader != null \
			and (m.material_override as ShaderMaterial).shader.resource_path.get_file().get_basename() in ["soft_glow", "soft_bullet"]:
		_add(_fades, m)
		if m.name == &"Flash":   # (out of your gun: gold, so white stays for "parry now")
			m.set_instance_shader_parameter(&"st_warm", 1.0)
		_line_round(m)
	return false


static func _are_sparks(g: GPUParticles3D) -> bool:
	var how := g.process_material as ShaderMaterial
	if how == null or how.shader == null or not how.shader.resource_path.ends_with("/sparks.gdshader") or g.draw_pass_1 == null or g.draw_pass_1.get_surface_count() == 0:
		return false
	var m := g.draw_pass_1.surface_get_material(0) as StandardMaterial3D
	return m != null and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED


## Something flat: the HUD, or blood on the ground.
func fit_flat(n: Node) -> void:
	if n is Decal:
		var d := n as Decal
		if d.texture_albedo in Blood.POOLS or d.texture_albedo in Blood.SPLASHES:
			_lies(d)
	elif _on_hud(n):
		world.soft(n, &"material", BackgroundReader.here(HUD))


# Bars, boxes and letters; what you aim with and what warns you stays as sharp as it is.
static func _on_hud(n: Node) -> bool:
	if n is HudPanel or n is StyleMeterHud:
		return true
	while n != null:
		if n is BossBar:
			return true
		n = n.get_parent()
	return false


# A pool the game lays on the ground: the last pass would read it as shadow, so here it's drawn after that, as the drops are, and the game's own shows nothing.
func _lies(d: Decal) -> void:
	if d.has_node(^"ComicPool"):
		return
	world.soft(d, &"cull_mask", 0)
	var of := d.texture_albedo
	if not _pools.has(of):
		var look := _look("pool").duplicate() as ShaderMaterial
		look.set_shader_parameter(&"shape", BackgroundReader.now(_drawn_pool(of)))
		_pools[of] = look
	var m := MeshInstance3D.new()
	m.name = "ComicPool"
	m.mesh = _box
	m.scale = d.size.max(Vector3.ONE * 0.01)
	m.material_override = _pools[of]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(m)
	var is_ := d.modulate.srgb_to_linear()
	m.set_instance_shader_parameter(&"whose", Vector3(is_.r, is_.g, is_.b))
	_laid.append(weakref(m))


# White on white would be lost.
func _star_behind(glint: ParryGlint) -> void:
	if glint.has_node(^"ComicStar"):
		return
	var q := QuadMesh.new()
	q.size = Vector2.ONE * glint.size * STAR
	var b := MeshInstance3D.new()
	b.name = "ComicStar"
	b.mesh = q
	b.material_override = _look("burst")
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.add_child(b)
	_stars.append(weakref(b))


func _look(name: String) -> ShaderMaterial:
	if not _looks.has(name):
		_looks[name] = BackgroundReader.now((LOOKS + name + ".tres").simplify_path())
	return _looks[name]


## All of these are read ahead: the first glint, the first pool of blood don't wait for the disk.
func warm() -> void:
	for f in ResourceLoader.list_directory(LOOKS):
		if f.ends_with(".tres"):
			BackgroundReader.ask(LOOKS + f)
	for pool: Texture2D in Blood.POOLS + Blood.SPLASHES:
		BackgroundReader.ask(_drawn_pool(pool))
	BackgroundReader.ask(DRAWN_DUST)


static func _drawn_pool(of: Texture2D) -> String:
	return POOLS + of.resource_path.get_file().get_basename() + ".png"


## How thick the black line is that these draw round themselves.
func draw_lines(as_thick: Array[float]) -> void:
	lines = as_thick
	for name: String in INKED:
		_look(name).set_shader_parameter(&"line", lines[INKED[name]])
	_others_inked = _others_inked.filter(func(e: Array) -> bool: return (e[0] as WeakRef).get_ref() != null)
	for e: Array in _others_inked:
		((e[0] as WeakRef).get_ref() as ShaderMaterial).set_shader_parameter(&"line", lines[e[1]])
	for m in _there(_fades):
		_line_round(m as GeometryInstance3D)


## This one draws its own black line too, and it's `whose` (ComicWorld).
func inks(m: ShaderMaterial, whose: ComicWorld.Whose) -> void:
	if INKED.keys().any(func(name: String) -> bool: return _looks.get(name) == m):
		return
	if not _others_inked.any(func(e: Array) -> bool: return (e[0] as WeakRef).get_ref() == m):
		_others_inked.append([weakref(m), whose])
	m.set_shader_parameter(&"line", lines[whose])


# A shot, a flash: what flies; the flash out of your gun is yours.
func _line_round(g: GeometryInstance3D) -> void:
	g.set_instance_shader_parameter(&"st_line", lines[ComicWorld.Whose.YOURS if g.name == &"Flash" else ComicWorld.Whose.FLIES])


func before_picture() -> void:
	for p in _there(_health):
		var m := (p as MeshInstance3D).mesh
		if m != null and m.surface_get_material(0) is StandardMaterial3D:
			(p as MeshInstance3D).set_instance_shader_parameter(&"st_left", (m.surface_get_material(0) as StandardMaterial3D).albedo_color.a)
	for g in _there(_sparks):
		(g as GeometryInstance3D).transparency = 0.0
	for g in _there(_trails):   # (while he burns red the game lays that over the whole sheet, over what's meant to be nothing too. It is red by itself)
		if (g as GeometryInstance3D).material_overlay != null:
			(g as GeometryInstance3D).material_overlay = null
	for n in _there(_fades):
		var g := n as GeometryInstance3D
		if not is_equal_approx(g.transparency, SOLID):
			g.set_instance_shader_parameter(&"st_left", 1.0 - g.transparency)
			g.transparency = SOLID


	for m in _there(_laid):   # (it grows, and at its end it goes)
		var d := (m as Node).get_parent() as Decal
		(m as Node3D).scale = d.size.max(Vector3.ONE * 0.01)
		(m as GeometryInstance3D).set_instance_shader_parameter(&"there", clampf(d.modulate.a / maxf(Fx.effects_opacity, 0.01), 0.0, 1.0))


# (it may be looked at again: another place, another gun's flash)
static func _add(to: Array[WeakRef], n: Node) -> void:
	if not to.any(func(w: WeakRef) -> bool: return w.get_ref() == n):
		to.append(weakref(n))


# The ones that are still there; the others are forgotten.
static func _there(l: Array[WeakRef]) -> Array[Object]:
	var out: Array[Object] = []
	for i in range(l.size() - 1, -1, -1):
		var o: Object = l[i].get_ref()
		if o == null:
			l.remove_at(i)
		else:
			out.append(o)
	return out


func new_place() -> void:
	for l: Array[WeakRef] in [_health, _sparks, _trails, _fades, _stars, _laid]:
		_there(l)


func leave() -> void:
	for b in _there(_stars) + _there(_laid):
		(b as Node).queue_free()
	for l: Array[WeakRef] in [_health, _sparks, _trails, _fades, _stars, _laid]:
		l.clear()
	for e: Array in _others_inked:   # (the drops of a Big Mouth wear theirs without the comic too)
		var m := (e[0] as WeakRef).get_ref() as ShaderMaterial
		if m != null:
			m.set_shader_parameter(&"line", 1.0)
	_others_inked.clear()
