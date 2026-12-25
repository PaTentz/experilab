class_name ComicEffects
extends RefCounted
## Slashes, sparks, glints, the health that flies to you, blood on the ground, the HUD's bars and letters, in the comic (ComicLook). In the game they fade by going see-through; here
## they stay solid and their shapes shrink: just before each picture, what the game says is left of one goes to its shader (before_picture()).

const LOOKS := "res://assets/materials/comic/effects/"
const HUD := "res://assets/materials/comic/hud.tres"
const POOLS := "res://assets/textures/comic/blood/"      ## each pool of the game again as light: as red in the dark as in the light
const SOLID := 0.0005                                    ## what we set as "how see-through": anything else in there is the game's word
const RED := 1.0                                         ## how red a pool of blood is
const STAR := 1.1                                        ## the black star behind a parry glint, how much bigger than it

var world: ComicWorld
var _health: Array[WeakRef] = []    # the pieces of health
var _sparks: Array[WeakRef] = []
var _trails: Array[WeakRef] = []    # an enemy's slashes
var _fades: Array[WeakRef] = []     # what the game fades by making it see-through
var _stars: Array[WeakRef] = []
var _pools := {}                    # a pool's picture -> as light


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
			_trails.append(weakref(g))
		return true
	var over := g as GPUParticles3D
	if over != null and _are_sparks(over):
		world.soft(g, &"material_override", _look("shard"))
		_sparks.append(weakref(g))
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
		_health.append(weakref(m))
		return true
	if m.material_override is ShaderMaterial and (m.material_override as ShaderMaterial).shader != null \
			and (m.material_override as ShaderMaterial).shader.resource_path.get_file().get_basename() in ["soft_glow", "soft_bullet"]:
		_fades.append(weakref(m))
		if m.name == &"Flash":   # (out of your gun: gold, so white stays for "parry now")
			m.set_instance_shader_parameter(&"st_warm", 1.0)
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
			world.soft(d, &"texture_emission", _pool(d.texture_albedo))
			world.soft(d, &"emission_energy", RED)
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


func _pool(of: Texture2D) -> Texture2D:
	if not _pools.has(of):
		_pools[of] = BackgroundReader.here(POOLS + of.resource_path.get_file().get_basename() + ".png")
	return _pools[of]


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
	return BackgroundReader.here((LOOKS + name + ".tres").simplify_path()) as ShaderMaterial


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
	for l: Array[WeakRef] in [_health, _sparks, _trails, _fades, _stars]:
		_there(l)


func leave() -> void:
	for b in _there(_stars):
		(b as Node).queue_free()
	for l: Array[WeakRef] in [_health, _sparks, _trails, _fades, _stars]:
		l.clear()
