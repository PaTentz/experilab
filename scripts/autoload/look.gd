extends Node
## Looks laid over the whole game, switched and tuned in the Lab (World > Look). What each group is:
##   Outline - off: ink lines on silhouettes and creases (a pass over the screen, on the camera:
##             assets/shaders/outline.gdshader)
##   Toon    - off: banded light and hard highlights on every lit material (StandardMaterial3D's own
##             "toon" modes), things spawned in the middle of a fight too
##   Lava    - the one lava material every lava surface uses (assets/shaders/lava.gdshader, or the old
##             flat orange): VERTIGO's foundry, lava in levels
##   Fog     - VERTIGO's haze: far things fade, low things fade more. It's put on the place's own copy
##             of the environment, which Skies keeps; the sky up now gives its colour
##   Pixels  - a section of its own (World > Pixel look): PixelLook, docs/pixel_look.md
##   Comic   - a section of its own (World > Comic look): ComicLook, docs/comic_look.md
##   City    - VERTIGO's corner that looks like a city, or its colored squares (CityLook)

signal lava_look_changed   ## the lava look switched (lava surfaces swap their material and embers)
signal city_look_changed   ## the city look switched (CityLook)

const OUTLINE_SHADER := preload("res://assets/shaders/outline.gdshader")
const LAVA_SHADER := preload("res://assets/shaders/lava.gdshader")

@export_group("Outline")
@export var outline := false:   ## draws dark outlines around shapes, like a cartoon
	set(v):
		outline = v
		set_process(v)
		_sync_outline()
@export_range(0.5, 5.0) var thickness := 2.0:            ## how thick the outlines are, in pixels (at 1080p)
	set(v):
		thickness = v
		_param("thickness", v)
@export var line_color := Color(0.13, 0.07, 0.2):   ## the colour of the outlines
	set(v):
		line_color = v
		_param("line_color", v)
@export_range(0.02, 2.0) var depth_sensitivity := 0.25:  ## how easily outlines appear around the edges of objects (lower = more lines)
	set(v):
		depth_sensitivity = v
		_param("depth_sensitivity", v)
@export_range(0.05, 1.5) var normal_sensitivity := 0.5:  ## how easily lines appear on corners and creases (lower = more lines)
	set(v):
		normal_sensitivity = v
		_param("normal_sensitivity", v)
@export_range(5.0, 200.0) var fade_start := 40.0:        ## corner lines start thinning out beyond this many metres
	set(v):
		fade_start = v
		_param("fade_start", v)
@export_range(10.0, 300.0) var fade_end := 110.0:   ## corner lines are gone beyond this many metres
	set(v):
		fade_end = v
		_param("fade_end", v)

@export_group("Toon shading")
@export var toon := false:                                ## cartoon lighting: light in flat bands with hard highlights
	set(v):
		toon = v
		_sync_toon()

@export_group("Lava")
@export var lava_shader := true:   ## lava drawn so it reads as "this hurts": molten, churning, crust plates; warning tiles crack open and glow before they burn (off: the old flat orange)
	set(v):
		lava_shader = v
		lava_look_changed.emit()
@export_range(0.5, 8.0) var lava_plate_size := 2.4:   ## how big the crust plates and cracks are, in metres (bigger = calmer, chunkier lava)
	set(v):
		lava_plate_size = v
		_lava_param("plate_size", v)
@export_range(0.0, 2.0) var lava_flow := 0.35:   ## how fast molten lava churns (0 = frozen still)
	set(v):
		lava_flow = v
		_lava_param("flow_speed", v)
@export_range(0.2, 3.0) var lava_glow := 1.0:   ## how bright lava glows (higher = more blinding, more bloom)
	set(v):
		lava_glow = v
		_lava_param("glow", v)
@export var lava_embers := true:   ## sparks drift up off big lava fields (VERTIGO's foundry)
	set(v):
		lava_embers = v
		lava_look_changed.emit()

@export_group("Fog (VERTIGO)")
@export var fog := true:   ## VERTIGO only: a light haze, so far things fade into the sky and the streets look deep below you from up high (off: everything sharp to the horizon)
	set(v):
		fog = v
		_apply_fog()
@export_range(0.0, 0.03, 0.0005) var fog_density := 0.0025:   ## how thick the haze is (0.0025: things 100 m away are a fifth faded, so the street below the sky layer looks deep; higher = shorter view)
	set(v):
		fog_density = v
		_apply_fog()
@export_range(0.0, 0.3, 0.005) var fog_low := 0.0:   ## extra haze on everything below fog_height, near or far (it goes by height, not distance: standing down there you are in it too; 0 = none)
	set(v):
		fog_low = v
		_apply_fog()
@export_range(-10.0, 40.0) var fog_height := 0.0:   ## the height (m) below which fog_low's extra haze starts (the street is 0, the dig -6, roofs up to 15, the sky layer 28+)
	set(v):
		fog_height = v
		_apply_fog()
@export var fog_own_color := false:   ## off: the haze has the colour of the sky that's up. On: the colour below
	set(v):
		fog_own_color = v
		_apply_fog()
@export var fog_color := Color(0.82, 0.84, 1.0):   ## the haze's colour, with Fog Own Color on or World Skies off
	set(v):
		fog_color = v
		_apply_fog()

@export_group("City look (VERTIGO)")
@export var city_look := true:   ## VERTIGO's southwest corner drawn as a city: strange buildings, glass outer walls, signs and what floats outside (off: the colored squares, as it was). Only the look: nothing moves or changes size
	set(v):
		city_look = v
		city_look_changed.emit()

@export_group("The park")
@export var new_park := true         ## the leprechaun park drawn anew: real trees, grass that bends in the wind, wild leprechauns, and the Consultant in his booth (off: the simple shapes, as it was). Changes the next time you come into VERTIGO
@export_range(0.0, 2.0, 0.05) var park_wind := 1.0   ## how hard the wind blows through the park's grass and trees. It gets stronger by itself in an aurora storm and in lightning (0 = nothing moves, more = everything bends)

var lab_section := "Look"   ## its section in the Lab (F1)
var lab_tab := "World"      ## the Lab tab that section sits in

var pixels := PixelLook.new()   ## the pixel look: a section of its own (docs/pixel_look.md)
var comic := ComicLook.new()    ## the drawn comic: a section of its own (docs/comic_look.md)

var _outline_mat: ShaderMaterial
var _quad: MeshInstance3D   ## what draws the outline, on the camera (freed with it: a restart loads a new one)
var _original := {}         ## StandardMaterial3D -> [diffuse_mode, specular_mode] before toon
var _lava_mat: ShaderMaterial
var _lava_flat: StandardMaterial3D
var _fog_env: Environment   ## the environment of the place that asked for the haze (other places keep theirs clear)


func _init() -> void:
	LabKnobs.join(self)


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := {}
	var of_switch := {
		outline = ["thickness", "line_color", "depth_sensitivity", "normal_sensitivity", "fade_start", "fade_end"],
		lava_shader = ["lava_plate_size", "lava_flow", "lava_glow"],
		fog = ["fog_density", "fog_low"],
		new_park = ["park_wind"],
	}
	for switch: String in of_switch:
		for setting: String in of_switch[switch]:
			out[setting] = {switch: [true]}
	out["fog_height"] = {fog = [true], fog_low = [LabKnobs.SOME]}
	out["fog_own_color"] = {"fog": [true], "Sky/enabled": [true]}
	out["fog_color"] = {"fog": [true], LabKnobs.ANY: [{"fog_own_color": [true]}, {"Sky/enabled": [false]}]}
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pixels)
	add_child(comic)
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.render_priority = 100   # after every other transparent thing
	for p: String in ["thickness", "line_color", "depth_sensitivity", "normal_sensitivity", "fade_start", "fade_end"]:
		_param(p, get(p))
	set_process(outline)
	_sync_toon()
	Skies.changed.connect(_apply_fog)


# (Only while the outline is on: it follows whatever camera draws the game.)
func _process(_delta: float) -> void:
	_sync_outline()


func _exit_tree() -> void:
	if is_instance_valid(_quad) and not _quad.is_inside_tree():
		_quad.free()


# ---------------------------------------------------------------- outline

func outline_active() -> bool:
	return is_instance_valid(_quad) and _quad.is_inside_tree()


# On the camera that draws the game now; off: on none.
func _sync_outline() -> void:
	if _outline_mat == null:   # (before _ready)
		return
	var cam := get_viewport().get_camera_3d() if outline and is_inside_tree() else null
	var now_on := _quad.get_parent() if is_instance_valid(_quad) else null
	if now_on == cam:
		return
	if now_on != null:
		now_on.remove_child(_quad)
	if cam != null:
		if not is_instance_valid(_quad):
			_quad = _make_quad()
		cam.add_child(_quad)


func _make_quad() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := MeshInstance3D.new()
	m.name = "OutlinePass"
	m.mesh = q
	m.material_override = _outline_mat
	m.extra_cull_margin = 16384.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _param(p: String, v: Variant) -> void:
	if _outline_mat != null:
		_outline_mat.set_shader_parameter(p, v)


# ---------------------------------------------------------------- lava

## The one lava material every lava surface uses (the shader, or the old flat orange when
## the Lab's lava_shader is off). Each surface sets its own `heat` (see lava.gdshader).
func lava_material() -> Material:
	if _lava_mat == null:
		_lava_mat = ShaderMaterial.new()
		_lava_mat.shader = LAVA_SHADER
		for p: Array in [["plate_size", lava_plate_size], ["flow_speed", lava_flow], ["glow", lava_glow]]:
			_lava_mat.set_shader_parameter(p[0], p[1])
		_lava_flat = StandardMaterial3D.new()
		_lava_flat.albedo_color = Color(1.0, 0.35, 0.08)
		_lava_flat.emission_enabled = true
		_lava_flat.emission = Color(1.0, 0.3, 0.05)
		_lava_flat.emission_energy_multiplier = 1.4
	return _lava_mat as Material if lava_shader else _lava_flat as Material


func _lava_param(p: String, v: Variant) -> void:
	if _lava_mat != null:
		_lava_mat.set_shader_parameter(p, v)


# ---------------------------------------------------------------- the haze

## A place asks for the haze (VERTIGO's _ready): the Fog knobs then drive its own copy of the environment (Skies.env_for: the
## shared one stays as it is, and goes back when the place leaves). Returns the copy (null: no WorldEnvironment).
func use_fog(level: Node) -> Environment:
	_fog_env = Skies.env_for(level)
	_apply_fog()
	return _fog_env


## The haze VERTIGO uses right now (null elsewhere, or once VERTIGO is gone).
func fog_env() -> Environment:
	return _fog_env if _fog_env != null and Skies.env_now() == _fog_env else null


## The haze of the place you're in has its own colour, not the sky's (Skies leaves it alone).
func fog_is_own_color() -> bool:
	return fog_own_color and fog_env() != null


func _apply_fog() -> void:
	var e := fog_env()
	if e == null:
		return
	e.fog_enabled = fog
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_density = fog_density
	e.fog_light_color = Skies.haze_color() if Skies.active() and not fog_own_color else fog_color   # (a world's sky brings its own haze colour)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.0
	e.fog_sky_affect = 0.0          # the sky stays clear; things in front of it fade into it
	e.fog_aerial_perspective = 0.0
	e.fog_height = fog_height
	e.fog_height_density = fog_low


# ---------------------------------------------------------------- toon

## How many materials are toon-shaded right now (tests).
func toon_count() -> int:
	return _original.size()


# Everything there is, and (while it's on) everything that comes.
func _sync_toon() -> void:
	if not is_inside_tree():
		return
	var added := get_tree().node_added
	if toon:
		if not added.is_connected(_on_node_added):
			added.connect(_on_node_added)
		_toon_tree(get_tree().root)
		return
	if added.is_connected(_on_node_added):
		added.disconnect(_on_node_added)
	for m: StandardMaterial3D in _original:
		if is_instance_valid(m):
			m.diffuse_mode = _original[m][0]
			m.specular_mode = _original[m][1]
	_original.clear()


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_toon_node.call_deferred(n)   # materials are often set right after add_child


func _toon_tree(n: Node) -> void:
	if n is GeometryInstance3D:
		_toon_node(n)
	for c in n.get_children():
		_toon_tree(c)


func _toon_node(n: Variant) -> void:   # Variant: short-lived effects can be freed before the deferred call
	if not is_instance_valid(n) or not toon:
		return
	var g := n as GeometryInstance3D
	_toon_mat(g.material_override)
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			_toon_mat(mi.get_surface_override_material(i))
			_toon_mat(mi.mesh.surface_get_material(i))
	var csg := n as CSGShape3D
	if csg != null and csg.get("material") != null:
		_toon_mat(csg.get("material"))


func _toon_mat(m: Material) -> void:
	var s := m as StandardMaterial3D
	if s == null or s.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or _original.has(s):
		return
	_original[s] = [s.diffuse_mode, s.specular_mode]
	s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	s.specular_mode = BaseMaterial3D.SPECULAR_TOON
