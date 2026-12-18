extends Node
## Cartoon look, tuned from the Lab's "Look" tab (both off by default):
##   Outline - ink lines on silhouettes and creases (a screen-space pass on the camera,
##             assets/shaders/outline.gdshader)
##   Toon    - banded light and hard highlights on every lit material (StandardMaterial3D
##             diffuse/specular "toon" modes), including things spawned mid-fight
##   Fog     - VERTIGO's haze: far things fade, low things fade more (Look.use_fog)
##   Lava    - the one lava material (assets/shaders/lava.gdshader) every lava surface uses:
##             VERTIGO's foundry, lava in levels (on by default)
##   City    - VERTIGO's corner that looks like a city, or its colored squares (CityLook)

const OUTLINE_SHADER := preload("res://assets/shaders/outline.gdshader")

@export_group("Outline")
@export var outline := false:   ## draws dark outlines around shapes, like a cartoon
	set(v):
		outline = v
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
		_apply_toon_all()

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
@export var fog_color := Color(0.82, 0.84, 1.0):   ## the haze's colour where the place has no world sky of its own (one with a sky uses its haze colour, Lab > Sky)
	set(v):
		fog_color = v
		_apply_fog()

@export_group("City look (VERTIGO)")
@export var city_look := true:   ## VERTIGO's southwest corner drawn as a city: strange buildings, glass outer walls, signs and what floats outside (off: the colored squares, as it was). Only the look: nothing moves or changes size
	set(v):
		city_look = v
		city_look_changed.emit()

var _fog_env: Environment   ## the fogged level's own copy of its environment (other levels keep theirs clear)
var _fog_node: WorldEnvironment   ## the node using it: once that is gone (the level left), so is the haze

## The lava look switched or changed (lava surfaces swap their material / embers).
signal lava_look_changed

## The city look switched on or off (CityLook).
signal city_look_changed

const LAVA_SHADER := preload("res://assets/shaders/lava.gdshader")
var _lava_mat: ShaderMaterial
var _lava_flat: StandardMaterial3D

var _mat: ShaderMaterial
var _quad: MeshInstance3D
var _original := {}     ## StandardMaterial3D -> [diffuse_mode, specular_mode] before toon


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = OUTLINE_SHADER
	_mat.render_priority = 100   # after every other transparent thing
	for p: String in ["thickness", "line_color", "depth_sensitivity", "normal_sensitivity", "fade_start", "fade_end"]:
		_param(p, get(p))
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	_sync_outline()


## Keep the outline quad on whatever camera is rendering (scenes reload on restart).
func _sync_outline() -> void:
	if _mat == null:
		return
	if _quad == null or not is_instance_valid(_quad):   # freed along with the last scene's camera
		_quad = MeshInstance3D.new()
		_quad.name = "OutlinePass"
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_quad.mesh = q
		_quad.material_override = _mat
		_quad.extra_cull_margin = 16384.0
		_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if not outline or cam == null:
		if _quad.get_parent() != null:
			_quad.get_parent().remove_child(_quad)
		return
	if _quad.get_parent() != cam:
		if _quad.get_parent() != null:
			_quad.get_parent().remove_child(_quad)
		cam.add_child(_quad)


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
	return _lava_mat if lava_shader else _lava_flat


func _lava_param(p: String, v: Variant) -> void:
	if _lava_mat != null:
		_lava_mat.set_shader_parameter(p, v)


## A level asks for the haze (VERTIGO's _ready). Its WorldEnvironment gets its own copy of
## the environment (the shared .tres stays untouched), which the Fog knobs then drive.
## When the level leaves (modes switch inside the same main scene, so the WorldEnvironment
## stays), the original environment goes back. Returns the copy (null: no WorldEnvironment).
func use_fog(level: Node) -> Environment:
	_fog_env = Skies.env_for(level)   # (the place's own copy: Skies puts the original back when it leaves)
	if _fog_env == null:
		return null
	_fog_node = _fog_env_holder()
	_apply_fog()
	level.tree_exiting.connect(func() -> void:
		_fog_env = null
		_fog_node = null, CONNECT_ONE_SHOT)
	return _fog_env


func _fog_env_holder() -> WorldEnvironment:
	for n: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if (n as WorldEnvironment).environment == _fog_env:
			return n
	return null


## The haze VERTIGO uses right now (null elsewhere, or once VERTIGO is gone).
func fog_env() -> Environment:
	return _fog_env if is_instance_valid(_fog_node) and _fog_node.environment == _fog_env else null


func _apply_fog() -> void:
	var e := fog_env()
	if e == null:
		return
	e.fog_enabled = fog
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_density = fog_density
	e.fog_light_color = Skies.haze_color() if Skies.active() else fog_color   # (a world's sky brings its own haze colour)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.0
	e.fog_sky_affect = 0.0          # the sky stays clear; things in front of it fade into it
	e.fog_aerial_perspective = 0.0
	e.fog_height = fog_height
	e.fog_height_density = fog_low


func outline_active() -> bool:
	return _quad != null and is_instance_valid(_quad) and _quad.is_inside_tree()


func _param(p: String, v: Variant) -> void:
	if _mat != null:
		_mat.set_shader_parameter(p, v)


func _exit_tree() -> void:
	if _quad != null and is_instance_valid(_quad) and not _quad.is_inside_tree():
		_quad.free()


# ---------------------------------------------------------------- toon

func _on_node_added(n: Node) -> void:
	if toon and n is GeometryInstance3D:
		_toon_node.call_deferred(n)   # materials are often set right after add_child


func _apply_toon_all() -> void:
	if not is_inside_tree():
		return
	if toon:
		_toon_tree(get_tree().root)
	else:
		for m: StandardMaterial3D in _original:
			if is_instance_valid(m):
				m.diffuse_mode = _original[m][0]
				m.specular_mode = _original[m][1]
		_original.clear()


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


## How many materials are toon-shaded right now (tests).
func toon_count() -> int:
	return _original.size()


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Look"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
