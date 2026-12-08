class_name LeprechaunPark
extends Node3D
## VERTIGO's park: an open, walled lawn south of the spawn, through the arch in the city's
## south wall. Trees, hedges, fences, a fountain, a statue (a man on a horse), a red-roofed
## gazebo, swings, a pond with ducks, a hill, benches, picnic blankets, pigeons, a rainbow.
## And the leprechauns (see Leprechaun): knee-high, every one different, all of them after
## you. Design: dialogue/leprechaun_park.md. Lines: dialogue/leprechauns.dialogue.
##
## The park runs the shared parts:
##   heat      you said maybe: the whole park gets worked up (more of them come, faster)
##   the catch enough of them on your legs at once: the screen goes green, giggling, you
##             wake on a bench, there's a new white splatter somewhere, the count goes up
##   barks     one line at a time across the park, fetched from the dialogue
##   memory    the count, the splatters and what each one remembers are saved

signal caught(count: int)

const ID := "leprechauns"
const DIALOGUE_PATH := "res://dialogue/leprechauns.dialogue"
const AREA := Rect2(-36, 89, 72, 72)       ## the park's lawn (x, z): inside its walls
const CENTER := Vector3(0, 0, 125)         ## the statue
const GATE := Rect2(-10, 88, 20, 1)        ## the arch in the city's south wall
const POND := Rect2(10, 132, 18, 16)
const POND_WATER_Y := -0.25
const HILL := Vector3(-19, 0, 146)         ## centre; base radius 11, 4 m tall
const HILL_R := 11.0
const HILL_H := 4.0
const FOUNTAIN := Vector3(-18, 0, 104)
const GAZEBO := Vector3(19, 0, 106)
const SWINGS := Vector3(-26, 0, 116)
const NAMES := ["Seamus", "Paddy", "Fergus", "Declan", "Finn", "Colm", "Ronan", "Eamon", "Cormac",
	"Niall", "Darragh", "Ciaran", "Dermot", "Oisin", "Padraig", "Tadhg", "Lorcan", "Brendan"]
## Who's who (by place in NAMES): 7 bold, 4 shy, 3 grumpy, 4 drunk.
const KIND_OF := ["bold", "bold", "drunk", "shy", "bold", "grumpy", "bold", "shy", "drunk", "bold",
	"grumpy", "shy", "bold", "drunk", "grumpy", "shy", "bold", "drunk"]

@export_group("Noticing you")
@export var notice_range := 14.0      ## they notice you within this many metres
@export var lose_range := 26.0        ## ...and lose interest past this (or when you leave the park)
@export var bold_speed := 3.4         ## how fast a bold one waddles after you, in m/s (shy, grumpy and drunk ones are a bit slower)
@export var rush_heat := 3.0          ## after this many "maybe"s the whole park rushes you
@export var rush_mult := 1.6          ## ...this much faster
@export var heat_fade := 45.0         ## seconds for one "maybe" to wear off

@export_group("The catch")
@export var still_speed := 3.0        ## moving slower than this (m/s) counts as standing still: they can grab your legs
@export var grab_range := 0.9         ## how close one has to be to grab, in metres
@export var grab_delay := 0.5         ## seconds close to you (and you slow) before it grabs on
@export var pile_size := 4            ## this many on your legs at once and you're caught
@export var hold_slow := 0.2          ## each one on your legs takes this much of your speed (0.2 = 20%)
@export var kick_time := 2.5          ## seconds a kicked-off one waits before it can grab again (jump or dash to kick one off)
@export var fade_time := 2.4          ## how long the green-out lasts when you're caught, in seconds

@export_group("Hits and lines")
@export var pop_time := 6.0           ## seconds a popped one is gone before it comes back
@export var bark_every := 9.0         ## each one says something at most this often (seconds, a bit random)
@export var bark_gap := 1.6           ## at least this many seconds between two lines anywhere in the park
@export var snub_time := 40.0         ## after you say no, that one leaves you alone this long
@export var max_splatters := 60       ## the most white splatters kept in the park (the count keeps going)

var level: Node                        ## the VertigoLevel that builds us (level geometry goes there)
var player: Node3D
var heat := 0.0
var caught_count := 0
var splats: Array = []                 ## [[x, y, z, nx, ny, nz, spin, size, variant], ...]
var leps: Array[Leprechaun] = []
var grabbers: Array[Leprechaun] = []
var benches: Array = []                ## [{pos, yaw, f}] (seat centre on the ground, yaw, facing)
var spots: Array = []                  ## activity spots {act, pos, yaw, exit}
var dialogue: DialogueResource
var heart_mat: StandardMaterial3D
var heart_ball: SphereMesh
var heart_tip: CylinderMesh
var catching := false
var swings: Array = []                 ## [{pivot: Node3D, seat: Node3D, lep}]
var was_inside := false

var _props: Node3D
var _last_bark := -99.0
var _event_cd := {}
var _sign_count: Label3D
var _overlay: CanvasLayer
var _green: ColorRect
var _caught_label: Label
var _splat_nodes: Array[Decal] = []
var _ducks: Array = []
var _pigeons: Array = []
var _talker: Leprechaun
var _t := 0.0
var _splat_check := 0.0

static var _splat_tex: Array[ImageTexture] = []


## Build everything (called by VERTIGO's _build, so the solid parts make it into the navmesh).
func build(lvl: Node) -> void:
	level = lvl
	position = CENTER
	_props = Node3D.new()
	_props.name = "Props"
	_props.position = -CENTER   # props use world coordinates
	add_child(_props)
	add_to_group("leprechaun_park")
	add_to_group("quiet_zones")
	dialogue = load(DIALOGUE_PATH) as DialogueResource
	heart_mat = StandardMaterial3D.new()
	heart_mat.albedo_color = Color(1.0, 0.35, 0.6)
	heart_mat.emission_enabled = true
	heart_mat.emission = Color(1.0, 0.3, 0.55)
	heart_mat.emission_energy_multiplier = 0.6
	heart_ball = SphereMesh.new()
	heart_ball.radius = 0.06
	heart_ball.height = 0.12
	heart_tip = CylinderMesh.new()
	heart_tip.top_radius = 0.0
	heart_tip.bottom_radius = 0.1
	heart_tip.height = 0.1
	_mats()
	_ground()
	_walls()
	_paths()
	_statue()
	_fountain()
	_gazebo()
	_pond()
	_hill()
	_swings()
	_benches()
	_picnics()
	_fences()
	_hedges()
	_trees()
	_lamps()
	_flowers()
	_rainbow()
	_sign()
	_birds()
	_spots()
	_load()
	_leprechauns()
	_show_splats()


var quiet_radius: float:   ## no enemy is sent in at the park or right by its gate (Encounters reads it)
	get:
		return 40.0


# ---------------------------------------------------------------- materials

var grass: StandardMaterial3D
var path_mat: StandardMaterial3D
var stone: StandardMaterial3D
var wood: StandardMaterial3D
var white_wood: StandardMaterial3D
var hedge: StandardMaterial3D
var water: StandardMaterial3D
var bark_mat: StandardMaterial3D
var roof_red: StandardMaterial3D
var iron: StandardMaterial3D


func _mats() -> void:
	grass = _tex_mat(Color(0.36, 0.72, 0.3), Color(0.25, 0.58, 0.22), 0.4)
	path_mat = _tex_mat(Color(0.86, 0.78, 0.6), Color(0.74, 0.66, 0.5), 1.2)
	stone = _tex_mat(Color(0.78, 0.78, 0.76), Color(0.62, 0.62, 0.62), 1.6)
	hedge = _tex_mat(Color(0.18, 0.5, 0.2), Color(0.1, 0.36, 0.14), 1.0)
	wood = _plain(Color(0.55, 0.36, 0.2))
	white_wood = _plain(Color(0.97, 0.96, 0.92))
	bark_mat = _plain(Color(0.42, 0.29, 0.18))
	roof_red = _plain(Color(0.8, 0.18, 0.15))
	iron = _plain(Color(0.12, 0.2, 0.14), 0.5)
	water = StandardMaterial3D.new()
	water.albedo_color = Color(0.3, 0.62, 0.85, 0.78)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.metallic = 0.25


## A world-mapped material with a soft two-tone noise (grass, gravel, stone, leaves).
func _tex_mat(a: Color, b: Color, scale: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var nt := NoiseTexture2D.new()
	nt.noise = noise
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var g := Gradient.new()
	g.set_color(0, b)
	g.set_color(1, a)
	nt.color_ramp = g
	var m := StandardMaterial3D.new()
	m.albedo_texture = nt
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale * 0.25
	m.roughness = 0.9
	m.set_meta("mini_color", a.lerp(b, 0.4))   # VERTIGO's miniature draws it this colour
	return m


func _plain(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


# ---------------------------------------------------------------- the ground and walls

func _ground() -> void:
	level.slab(AREA, -1, 0, [POND], grass)
	level.block(POND.position.x, -1.2, POND.position.y, POND.end.x, -0.9, POND.end.y, stone)   # the pond's floor


## The edge: a low stone wall behind the tall hedges, and above it an unseen wall as
## tall as the city's (nothing to climb out over), so the park is open to the sky.
func _walls() -> void:
	var x0 := AREA.position.x
	var x1 := AREA.end.x
	var z0 := AREA.position.y
	var z1 := AREA.end.y
	level.block(x0 - 1, -1, z0, x0, 1.4, z1 + 1, stone)
	level.block(x1, -1, z0, x1 + 1, 1.4, z1 + 1, stone)
	level.block(x0 - 1, -1, z1, x1 + 1, 1.4, z1 + 1, stone)
	for b: AABB in [AABB(Vector3(x0 - 1, 1.4, z0), Vector3(1, 68.6, z1 - z0 + 1)), AABB(Vector3(x1, 1.4, z0), Vector3(1, 68.6, z1 - z0 + 1)),
			AABB(Vector3(x0 - 1, 1.4, z1), Vector3(x1 - x0 + 2, 68.6, 1))]:
		level.solid(_box_shape(b.size), Transform3D(Basis(), b.get_center()))


func _hedges() -> void:
	var x0 := AREA.position.x
	var x1 := AREA.end.x
	var z0 := AREA.position.y
	var z1 := AREA.end.y
	level.block(x0, 0, z0, x0 + 1.2, 3.4, z1, hedge)
	level.block(x1 - 1.2, 0, z0, x1, 3.4, z1, hedge)
	level.block(x0 + 1.2, 0, z1 - 1.2, x1 - 1.2, 3.4, z1, hedge)
	level.block(x0 + 1.2, 0, z0, GATE.position.x, 3.4, z0 + 1.2, hedge)   # along the city wall, either side of the arch
	level.block(GATE.end.x, 0, z0, x1 - 1.2, 3.4, z0 + 1.2, hedge)
	# Low hedges lining the way in.
	for side: float in [-1.0, 1.0]:
		level.block(side * 3.4 - 0.5, 0, 91.5, side * 3.4 + 0.5, 0.9, 97.5, hedge)


# ---------------------------------------------------------------- paths (looks only)

func _paths() -> void:
	_path(Vector3(0, 0, 89), Vector3(0, 0, 116), 4.0)                 # in from the arch
	_path(Vector3(0, 0, 134), Vector3(0, 0, 158), 3.0)                # on to the back benches
	_path(Vector3(-34, 0, 125), Vector3(-9, 0, 125), 3.0)             # west
	_path(Vector3(9, 0, 125), Vector3(34, 0, 125), 3.0)               # east
	_path(Vector3(-1.5, 0, 101), FOUNTAIN + Vector3(3.6, 0, 0.5), 2.5)
	_path(Vector3(1.5, 0, 101), GAZEBO + Vector3(-4.6, 0, 0.5), 2.5)
	_path(Vector3(0, 0, 150), Vector3(-9, 0, 146), 2.0)               # to the hill
	# The ring round the statue.
	var ring := _mesh_at(_props, _cyl(9.2, 9.2, 0.02, 48), CENTER + Vector3.UP * 0.012, path_mat)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lawn := _mesh_at(_props, _cyl(6.8, 6.8, 0.02, 48), CENTER + Vector3.UP * 0.02, grass)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _path(a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.02, d.length())
	mi.mesh = bm
	mi.material_override = path_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props.add_child(mi)
	mi.global_position = (a + b) * 0.5 + Vector3.UP * 0.011
	mi.rotation.y = atan2(d.x, d.z)


# ---------------------------------------------------------------- the statue: a man on a horse

func _statue() -> void:
	var c := CENTER
	level.block(c.x - 1.8, 0, c.z - 2.6, c.x + 1.8, 1.6, c.z + 2.6, stone)   # plinth
	level.solid(_box_shape(Vector3(1.0, 1.7, 2.6)), Transform3D(Basis(), c + Vector3.UP * 2.45))   # the horse, roughly (solid; it draws itself)
	var bronze := _plain(Color(0.42, 0.55, 0.45), 0.45)   # old green bronze
	bronze.metallic = 0.5
	var s := Node3D.new()
	_props.add_child(s)
	s.global_position = c + Vector3.UP * 1.6
	_box(s, Vector3(0.9, 0.9, 2.3), Vector3(0, 1.45, 0), bronze)                 # body
	for p: Vector3 in [Vector3(-0.3, 0.5, -0.85), Vector3(0.3, 0.5, -0.85), Vector3(-0.3, 0.5, 0.85), Vector3(0.3, 0.6, 0.85)]:
		_box(s, Vector3(0.22, 1.0, 0.22), p, bronze)                              # legs
	var neck := _box(s, Vector3(0.45, 1.1, 0.5), Vector3(0, 2.05, -1.15), bronze)
	neck.rotation.x = 0.5
	var head := _box(s, Vector3(0.38, 0.42, 0.85), Vector3(0, 2.55, -1.6), bronze)
	head.rotation.x = 0.35
	var tail := _box(s, Vector3(0.14, 0.9, 0.14), Vector3(0, 1.3, 1.3), bronze)
	tail.rotation.x = -0.4
	_box(s, Vector3(0.55, 0.85, 0.4), Vector3(0, 2.3, 0.1), bronze)                # rider
	_mesh_at(s, _sphere(0.2), Vector3(0, 2.92, 0.05), bronze, true)
	_mesh_at(s, _cyl(0.24, 0.24, 0.08, 12), Vector3(0, 3.1, 0.05), bronze, true)   # hat brim
	_mesh_at(s, _cyl(0.14, 0.15, 0.22, 12), Vector3(0, 3.24, 0.05), bronze, true)
	var arm := _box(s, Vector3(0.14, 0.75, 0.14), Vector3(0.38, 2.7, -0.2), bronze)  # pointing ahead
	arm.rotation.x = 1.2


# ---------------------------------------------------------------- the fountain

func _fountain() -> void:
	var c := FOUNTAIN
	level.solid(_cyl_shape(3.2, 0.6), Transform3D(Basis(), c + Vector3.UP * 0.3))
	_mesh_at(_props, _cyl(3.2, 3.3, 0.6, 32), c + Vector3.UP * 0.3, stone, true)
	_mesh_at(_props, _cyl(2.9, 2.9, 0.02, 32), c + Vector3.UP * 0.5, water)
	level.solid(_cyl_shape(0.4, 1.7), Transform3D(Basis(), c + Vector3.UP * 1.45))
	_mesh_at(_props, _cyl(0.32, 0.45, 1.5, 16), c + Vector3.UP * 1.35, stone, true)
	_mesh_at(_props, _cyl(1.2, 0.6, 0.3, 24), c + Vector3.UP * 2.1, stone, true)
	_mesh_at(_props, _cyl(1.1, 1.1, 0.02, 24), c + Vector3.UP * 2.23, water)
	_mesh_at(_props, _cyl(0.12, 0.18, 0.6, 12), c + Vector3.UP * 2.5, stone, true)
	_mesh_at(_props, _sphere(0.2), c + Vector3.UP * 2.85, stone, true)
	var spray := CPUParticles3D.new()
	spray.amount = 90
	spray.lifetime = 1.1
	spray.direction = Vector3.UP
	spray.spread = 25.0
	spray.initial_velocity_min = 2.2
	spray.initial_velocity_max = 3.0
	spray.gravity = Vector3(0, -6.5, 0)
	spray.scale_amount_min = 0.5
	spray.scale_amount_max = 1.0
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.1
	drop.radial_segments = 6
	drop.rings = 3
	spray.mesh = drop
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.9, 1.0, 0.8)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.05
	spray.material_override = dm
	_props.add_child(spray)
	spray.global_position = c + Vector3.UP * 3.0


# ---------------------------------------------------------------- the gazebo (the bandstand)

func _gazebo() -> void:
	var c := GAZEBO
	level.solid(_cyl_shape(4.6, 0.25), Transform3D(Basis(), c + Vector3.UP * 0.125))
	var floor_mi := _mesh_at(_props, _cyl(4.6, 4.7, 0.25, 8), c + Vector3.UP * 0.125, white_wood, true)
	floor_mi.rotation.y = PI / 8.0
	for i in 8:
		var a := TAU * i / 8.0
		var p := c + Vector3(sin(a), 0, cos(a)) * 4.2
		level.solid(_box_shape(Vector3(0.22, 3.0, 0.22)), Transform3D(Basis(), p + Vector3.UP * 1.75))
		_mesh_at(_props, _cyl(0.11, 0.13, 3.0, 8), p + Vector3.UP * 1.75, white_wood, true)
		# Railings between the posts, except the side facing the path (west) to walk in.
		if i in [5, 6]:
			continue
		var b := TAU * (i + 0.5) / 8.0
		var mid := c + Vector3(sin(b), 0, cos(b)) * 4.05
		var rail := _box(_props, Vector3(3.2, 0.08, 0.08), Vector3.ZERO, white_wood)
		rail.global_position = mid + Vector3.UP * 1.0
		rail.rotation.y = b + PI * 0.5
		var low := _box(_props, Vector3(3.2, 0.06, 0.06), Vector3.ZERO, white_wood)
		low.global_position = mid + Vector3.UP * 0.55
		low.rotation.y = b + PI * 0.5
		level.solid(_box_shape(Vector3(3.2, 1.0, 0.15)), Transform3D(Basis(Vector3.UP, b + PI * 0.5), mid + Vector3.UP * 0.75))
	var roof := _cyl(0.0, 5.6, 2.2, 8)
	var roof_mi := _mesh_at(_props, roof, c + Vector3.UP * 4.35, roof_red, true)
	roof_mi.rotation.y = PI / 8.0
	var cs := level.solid(roof.create_convex_shape(), Transform3D(Basis(Vector3.UP, PI / 8.0), c + Vector3.UP * 4.35)) as CollisionShape3D
	cs.name = "GazeboRoof"
	var eave := _mesh_at(_props, _cyl(5.65, 5.65, 0.15, 8), c + Vector3.UP * 3.3, white_wood, true)
	eave.rotation.y = PI / 8.0
	_mesh_at(_props, _sphere(0.25), c + Vector3.UP * 5.5, _plain(Color(1.0, 0.82, 0.3), 0.3), true)


# ---------------------------------------------------------------- the pond, with ducks

func _pond() -> void:
	var p := POND
	var t := 0.12
	level.block(p.position.x - 0.6, 0, p.position.y - 0.6, p.end.x + 0.6, t, p.position.y, stone)
	level.block(p.position.x - 0.6, 0, p.end.y, p.end.x + 0.6, t, p.end.y + 0.6, stone)
	level.block(p.position.x - 0.6, 0, p.position.y, p.position.x, t, p.end.y, stone)
	level.block(p.end.x, 0, p.position.y, p.end.x + 0.6, t, p.end.y, stone)
	var plane := PlaneMesh.new()
	plane.size = p.size
	var w := _mesh_at(_props, plane, Vector3(p.get_center().x, POND_WATER_Y, p.get_center().y), water)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lily pads
	var pad_mat := _plain(Color(0.25, 0.6, 0.25))
	for i in 7:
		var at := Vector3(p.position.x + 1.5 + fmod(i * 7.3, p.size.x - 3.0), POND_WATER_Y + 0.01, p.position.y + 1.5 + fmod(i * 4.9, p.size.y - 3.0))
		_mesh_at(_props, _cyl(0.4 + 0.1 * (i % 3), 0.4, 0.02, 10), at, pad_mat)


# ---------------------------------------------------------------- the hill (a grassy cap)

func _hill() -> void:
	# A slice off the top of a big sphere: 11 m across the base, 4 m tall.
	var r := (HILL_R * HILL_R + HILL_H * HILL_H) / (2.0 * HILL_H)
	var center := HILL + Vector3.UP * (HILL_H - r)
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 48
	sm.rings = 32
	var mi := _mesh_at(_props, sm, center, grass, true)
	mi.name = "Hill"
	var pts := PackedVector3Array()
	for ring in 9:
		var y := HILL_H * float(ring) / 8.0
		var rr := sqrt(maxf(r * r - (y - (HILL_H - r)) * (y - (HILL_H - r)), 0.0))
		for k in 24:
			var a := TAU * k / 24.0
			pts.append(Vector3(sin(a) * rr, y - 0.02, cos(a) * rr))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	level.solid(shape, Transform3D(Basis(), HILL))


## Ground height at a point (the hill bulges; everywhere else 0).
func ground_y(x: float, z: float) -> float:
	var d := Vector2(x - HILL.x, z - HILL.z).length()
	if d >= HILL_R:
		return 0.0
	var r := (HILL_R * HILL_R + HILL_H * HILL_H) / (2.0 * HILL_H)
	return sqrt(r * r - d * d) - (r - HILL_H)


# ---------------------------------------------------------------- swings

func _swings() -> void:
	var c := SWINGS
	var top := 2.7
	for x: float in [-4.0, 4.0]:
		for z: float in [-0.9, 0.9]:
			var post := _box(_props, Vector3(0.14, 3.0, 0.14), Vector3.ZERO, iron)
			post.global_position = c + Vector3(x, 1.35, z * 0.55)
			post.rotation.x = -z * 0.35
		level.solid(_box_shape(Vector3(0.3, 2.8, 1.6)), Transform3D(Basis(), c + Vector3(x, 1.4, 0)))
	var bar := _box(_props, Vector3(8.2, 0.14, 0.14), Vector3.ZERO, iron)
	bar.global_position = c + Vector3.UP * top
	var seat_mat := _plain(Color(0.85, 0.25, 0.2))
	for x: float in [-2.5, 0.0, 2.5]:
		var pivot := Node3D.new()
		_props.add_child(pivot)
		pivot.global_position = c + Vector3(x, top, 0)
		for side: float in [-0.25, 0.25]:
			var chain := _box(pivot, Vector3(0.03, top - 0.55, 0.03), Vector3(side, -(top - 0.55) * 0.5, 0), iron)
			chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var seat := _box(pivot, Vector3(0.6, 0.05, 0.25), Vector3(0, -(top - 0.55), 0), seat_mat)
		swings.append({"pivot": pivot, "seat": seat, "lep": null})


# ---------------------------------------------------------------- benches

func _benches() -> void:
	var list: Array = [
		[Vector3(-4.2, 0, 101), Vector3.RIGHT], [Vector3(4.2, 0, 108), Vector3.LEFT], [Vector3(-4.2, 0, 112), Vector3.RIGHT],
		[FOUNTAIN + Vector3(5.5, 0, -3.0), Vector3(-1, 0, 0.5)], [Vector3(8.0, 0, 140), Vector3.RIGHT],
		[Vector3(-4, 0, 158.4), Vector3.FORWARD], [Vector3(4, 0, 158.4), Vector3.FORWARD],
		[Vector3(-14, 0, 122.6), Vector3.BACK], [Vector3(14, 0, 127.4), Vector3.FORWARD]]
	for a in [0.785, 2.356, 3.927, 5.498]:   # round the statue, facing it
		var out := Vector3(sin(a), 0, cos(a))
		list.append([CENTER + out * 10.4, -out])
	for b: Array in list:
		var f: Vector3 = (b[1] as Vector3).normalized()
		var yaw := atan2(-f.x, -f.z)
		var pos: Vector3 = b[0]
		var basis := Basis(Vector3.UP, yaw)
		level.turned_block(pos + Vector3.UP * 0.22 + basis * Vector3(0, 0, 0.05), Vector3(1.8, 0.44, 0.5), yaw, wood)   # seat (solid)
		level.turned_block(pos + Vector3.UP * 0.75 + basis * Vector3(0, 0, 0.27), Vector3(1.8, 0.5, 0.08), yaw, wood)   # back
		for x: float in [-0.8, 0.8]:
			var leg := _box(_props, Vector3(0.08, 0.95, 0.5), Vector3.ZERO, iron)
			leg.global_position = pos + basis * Vector3(x, 0.47, 0.08)
			leg.rotation.y = yaw
		benches.append({"pos": pos, "yaw": yaw, "f": f})


# ---------------------------------------------------------------- picnic blankets

var picnic_spots: Array = []

func _picnics() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, Color(0.85, 0.15, 0.15) if (x + y) % 2 == 0 else Color(0.97, 0.95, 0.9))
	var tex := ImageTexture.create_from_image(img)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = tex
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cloth.roughness = 1.0
	for p: Array in [[Vector3(-4, 0, 141), 0.3, 3], [Vector3(8, 0, 154), -0.4, 2], [Vector3(-28, 0, 132), 0.0, 0]]:
		var at: Vector3 = p[0]
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.6, 2.0)
		var mi := _mesh_at(_props, plane, at + Vector3.UP * 0.02, cloth)
		mi.rotation.y = p[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var basket := _box(_props, Vector3(0.45, 0.3, 0.32), Vector3.ZERO, _plain(Color(0.7, 0.5, 0.25)))
		basket.global_position = at + Vector3(0.2, 0.15, 0.1)
		basket.rotation.y = p[1]
		for i in int(p[2]):
			var a := float(p[1]) + PI * 0.5 + TAU * i / maxf(float(p[2]), 1.0)
			var o := Vector3(sin(a), 0, cos(a)) * 0.85
			picnic_spots.append({"act": "picnic", "pos": at + o, "yaw": atan2(o.x, o.z)})


# ---------------------------------------------------------------- fences (white pickets)

func _fences() -> void:
	var runs: Array = []
	# Round the swings, open on the east (toward the path).
	var s := SWINGS
	runs.append([s + Vector3(5.5, 0, -4), s + Vector3(-5.5, 0, -4)])
	runs.append([s + Vector3(-5.5, 0, -4), s + Vector3(-5.5, 0, 4)])
	runs.append([s + Vector3(-5.5, 0, 4), s + Vector3(5.5, 0, 4)])
	runs.append([s + Vector3(5.5, 0, 4), s + Vector3(5.5, 0, 1.8)])
	runs.append([s + Vector3(5.5, 0, -1.8), s + Vector3(5.5, 0, -4)])
	# Along the pond's south and east sides (the north and west stay open for fishing).
	runs.append([Vector3(POND.position.x - 1.4, 0, POND.end.y + 1.4), Vector3(POND.end.x + 1.4, 0, POND.end.y + 1.4)])
	runs.append([Vector3(POND.end.x + 1.4, 0, POND.end.y + 1.4), Vector3(POND.end.x + 1.4, 0, POND.position.y - 1.4)])
	# Either side of the way in, past the low hedges.
	for side: float in [-1.0, 1.0]:
		runs.append([Vector3(side * 3.4, 0, 98.5), Vector3(side * 3.4, 0, 99.8)])
		runs.append([Vector3(side * 9.5, 0, 90.4), Vector3(side * 5.0, 0, 90.4)])
	var picket := BoxMesh.new()
	picket.size = Vector3(0.09, 0.95, 0.04)
	var rail := BoxMesh.new()
	rail.size = Vector3(1, 0.07, 0.03)
	var xfs: Array[Transform3D] = []
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var d := b - a
		var n := maxi(int(d.length() / 0.22), 1)
		var yaw := atan2(d.x, d.z) + PI * 0.5
		for i in n + 1:
			var p := a + d * (float(i) / n)
			xfs.append(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.47))
		for h: float in [0.3, 0.72]:
			var mi := MeshInstance3D.new()
			mi.mesh = rail
			mi.material_override = white_wood
			_props.add_child(mi)
			mi.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(d.length(), 1, 1)), (a + b) * 0.5 + Vector3.UP * h)
		level.solid(_box_shape(Vector3(d.length(), 1.0, 0.12)), Transform3D(Basis(Vector3.UP, yaw), (a + b) * 0.5 + Vector3.UP * 0.5))
	_multi(picket, white_wood, xfs)


# ---------------------------------------------------------------- trees

const TREES := [
	# inside the park
	[-10, 110], [10, 115], [-27, 103], [27, 96], [-12, 134], [30, 129], [-30, 128], [4, 140],
	[14, 152], [-8, 119], [12, 119], [-22, 96], [24, 117], [-2, 150], [26, 156], [-32, 112]]


func _trees() -> void:
	var list: Array = TREES.duplicate()
	var z := 95.0
	while z < 158.0:   # a row along each side wall
		list.append([-33.5, z])
		list.append([33.5, z + 3.5])
		z += 8.0
	var x := -28.0
	while x <= 28.0:   # and along the back
		list.append([x, 158.5])
		x += 8.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var trunk_xf: Array[Transform3D] = []
	var leaf_xf: Array[Transform3D] = []
	var leaf_col: Array[Color] = []
	var greens := [Color(0.2, 0.55, 0.22), Color(0.28, 0.65, 0.25), Color(0.16, 0.46, 0.2), Color(0.35, 0.68, 0.3)]
	for t: Array in list:
		var base := Vector3(t[0], 0, t[1])
		var h := rng.randf_range(3.0, 4.6)
		var r := rng.randf_range(0.22, 0.36)
		trunk_xf.append(Transform3D(Basis().scaled(Vector3(r, h, r)), base + Vector3.UP * h * 0.5))
		level.solid(_cyl_shape(r, h), Transform3D(Basis(), base + Vector3.UP * h * 0.5))
		var big := rng.randf_range(1.9, 2.7)
		level.solid(_sphere_shape(big * 0.85), Transform3D(Basis(), base + Vector3.UP * (h + big * 0.5)))   # the crown: stand on it, hook it
		for k in 4:
			var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.9), rng.randf_range(-1, 1)) * big * 0.55
			var s := big * rng.randf_range(0.65, 1.0)
			leaf_xf.append(Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), base + Vector3.UP * (h + big * 0.5) + o))
			leaf_col.append(greens[rng.randi() % greens.size()])
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.75
	trunk.bottom_radius = 1.0
	trunk.height = 1.0
	trunk.radial_segments = 10
	_multi(trunk, bark_mat, trunk_xf)
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 14
	leaf.rings = 8
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.vertex_color_is_srgb = true   # the colours below are picked by eye (sRGB)
	lm.roughness = 0.95
	_multi(leaf, lm, leaf_xf, leaf_col)


# ---------------------------------------------------------------- lamps, flowers, grass

func _lamps() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.9, 0.6)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.8, 0.45)
	glow.emission_energy_multiplier = 1.5
	for p: Vector3 in [Vector3(-2.8, 0, 104), Vector3(2.8, 0, 104), Vector3(-2.8, 0, 113), Vector3(2.8, 0, 113),
			Vector3(-20, 0, 127.2), Vector3(20, 0, 122.8), Vector3(-2.2, 0, 140), Vector3(2.2, 0, 152)]:
		_mesh_at(_props, _cyl(0.06, 0.09, 3.2, 8), p + Vector3.UP * 1.6, iron, true)
		_mesh_at(_props, _cyl(0.22, 0.15, 0.35, 6), p + Vector3.UP * 3.35, glow)
		_mesh_at(_props, _cyl(0.0, 0.28, 0.2, 6), p + Vector3.UP * 3.62, iron, true)
		level.solid(_cyl_shape(0.12, 3.2), Transform3D(Basis(), p + Vector3.UP * 1.6))


func _flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var stems: Array[Transform3D] = []
	var colors := [Color(1.0, 0.4, 0.55), Color(1.0, 0.9, 0.3), Color(0.75, 0.5, 1.0), Color(1, 1, 1), Color(1.0, 0.55, 0.2)]
	var beds: Array = []   # [centre, radius, count]
	beds.append([CENTER, 6.2, 160])
	beds.append([FOUNTAIN, 4.6, 60])
	beds.append([Vector3(-6.5, 0, 94), 2.0, 30])
	beds.append([Vector3(6.5, 0, 95.5), 2.0, 30])
	beds.append([GAZEBO + Vector3(0, 0, -6.2), 2.2, 30])
	for bed: Array in beds:
		for i in int(bed[2]):
			var a := rng.randf() * TAU
			var d: float = sqrt(rng.randf()) * float(bed[1])
			var p: Vector3 = bed[0] + Vector3(sin(a), 0, cos(a)) * d
			if p.distance_to(CENTER) < 2.8 or (bed[0] == FOUNTAIN and p.distance_to(FOUNTAIN) < 3.5):
				continue
			var s := rng.randf_range(0.06, 0.1)
			var h := 0.14 + rng.randf() * 0.12
			xfs.append(Transform3D(Basis().scaled(Vector3.ONE * s), p + Vector3.UP * h))
			stems.append(Transform3D(Basis.from_scale(Vector3(0.012, h, 0.012)), p + Vector3.UP * h * 0.5))
			cols.append(colors[rng.randi() % colors.size()])
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.vertex_color_is_srgb = true   # the colours below are picked by eye (sRGB)
	fm.roughness = 0.7
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 6
	ball.rings = 3
	_multi(ball, fm, xfs, cols)
	var stem := CylinderMesh.new()
	stem.top_radius = 1.0
	stem.bottom_radius = 1.0
	stem.height = 1.0
	stem.radial_segments = 4
	stem.rings = 1
	var stem_mmi := _multi(stem, _plain(Color(0.2, 0.5, 0.18)), stems)
	stem_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Tufts of grass over the lawn (not on paths, the pond or the hill's steep sides).
	var tufts: Array[Transform3D] = []
	var tc: Array[Color] = []
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 1.0
	blade.height = 1.0
	blade.radial_segments = 4
	for i in 2200:
		var p := Vector3(rng.randf_range(AREA.position.x + 1.5, AREA.end.x - 1.5), 0, rng.randf_range(AREA.position.y + 1.5, AREA.end.y - 1.5))
		if absf(p.x) < 2.6 or absf(p.z - 125.0) < 2.0 or POND.grow(1.0).has_point(Vector2(p.x, p.z)) or p.distance_to(CENTER) < 9.5 \
				or p.distance_to(FOUNTAIN) < 3.6 or p.distance_to(GAZEBO) < 5.0:
			continue
		p.y = ground_y(p.x, p.z)
		var s := rng.randf_range(0.05, 0.09)
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(s, s * 3.5, s)), p + Vector3.UP * s * 1.6))
		tc.append(Color(0.22, 0.55, 0.2).lerp(Color(0.36, 0.66, 0.26), rng.randf()))
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true   # the colours below are picked by eye (sRGB)
	gm.roughness = 1.0
	var mmi := _multi(blade, gm, tufts, tc)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A rainbow over the park: seven bands of a huge ring standing up, its feet in the walls.
func _rainbow() -> void:
	var colors := [Color(1, 0.2, 0.2), Color(1, 0.55, 0.15), Color(1, 0.9, 0.2), Color(0.3, 0.85, 0.3),
		Color(0.25, 0.6, 1.0), Color(0.35, 0.3, 0.85), Color(0.65, 0.35, 0.9)]
	for i in colors.size():
		var t := TorusMesh.new()
		var r := 46.0 - i * 1.1
		t.inner_radius = r - 1.1
		t.outer_radius = r
		t.rings = 96
		t.ring_segments = 4
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(colors[i], 0.4)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := _mesh_at(_props, t, Vector3(0, -6, 150), m)
		mi.rotation.x = PI * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- the count, at the gate

func _sign() -> void:
	var at := Vector3(6.2, 0, 93.0)
	_mesh_at(_props, _cyl(0.07, 0.07, 1.6, 8), at + Vector3.UP * 0.8, wood, true)
	var board := _box(_props, Vector3(1.5, 0.75, 0.08), Vector3.ZERO, _plain(Color(0.1, 0.38, 0.18)))
	board.global_position = at + Vector3.UP * 1.75
	level.solid(_box_shape(Vector3(1.5, 2.2, 0.15)), Transform3D(Basis(), at + Vector3.UP * 1.1))
	var title := Label3D.new()
	title.text = "TIMES CAUGHT"
	title.font_size = 40
	title.pixel_size = 0.005
	title.modulate = UiStyle.GOLD
	title.outline_size = 0
	_props.add_child(title)
	title.global_position = at + Vector3(0, 1.93, -0.05)
	title.rotation.y = PI   # faces you as you come in from the city
	_sign_count = Label3D.new()
	_sign_count.font_size = 72
	_sign_count.pixel_size = 0.005
	_sign_count.outline_size = 0
	_props.add_child(_sign_count)
	_sign_count.global_position = at + Vector3(0, 1.62, -0.05)
	_sign_count.rotation.y = PI


func _show_count() -> void:
	if _sign_count != null:
		_sign_count.text = str(caught_count)


# ---------------------------------------------------------------- ducks and pigeons

func _birds() -> void:
	var white := _plain(Color(0.97, 0.97, 0.95))
	var brown := _plain(Color(0.55, 0.4, 0.25))
	var green_head := _plain(Color(0.1, 0.45, 0.25), 0.4)
	var beak := _plain(Color(1.0, 0.6, 0.1))
	for i in 4:
		var d := Node3D.new()
		_props.add_child(d)
		var body_m := white if i % 2 == 0 else brown
		_mesh_at(d, _sphere(1.0), Vector3(0, 0.08, 0), body_m).scale = Vector3(0.16, 0.1, 0.24)
		_mesh_at(d, _sphere(1.0), Vector3(0, 0.22, -0.16), white if i % 2 == 0 else green_head).scale = Vector3.ONE * 0.08
		_mesh_at(d, _box_mesh(Vector3(0.06, 0.025, 0.08)), Vector3(0, 0.21, -0.26), beak)
		d.global_position = Vector3(POND.position.x + 3 + i * 3.5, POND_WATER_Y, POND.position.y + 4 + (i % 2) * 6)
		_ducks.append({"node": d, "to": d.global_position, "t": 0.0})
	var grey := _plain(Color(0.55, 0.57, 0.62))
	for i in 7:
		var b := Node3D.new()
		_props.add_child(b)
		_mesh_at(b, _sphere(1.0), Vector3(0, 0.07, 0), grey).scale = Vector3(0.07, 0.07, 0.11)
		_mesh_at(b, _sphere(1.0), Vector3(0, 0.14, -0.08), _plain(Color(0.35, 0.45, 0.5))).scale = Vector3.ONE * 0.045
		var a := TAU * i / 7.0 + 0.3
		var home_p := CENTER + Vector3(sin(a), 0, cos(a)) * (7.6 + (i % 3) * 0.4)
		b.global_position = home_p
		_pigeons.append({"node": b, "home": home_p, "fly": 0.0, "peck": randf() * 3.0})


func _tick_birds(delta: float) -> void:
	for d: Dictionary in _ducks:
		var n: Node3D = d["node"]
		d["t"] = float(d["t"]) - delta
		if float(d["t"]) <= 0.0:
			d["t"] = randf_range(4.0, 9.0)
			d["to"] = Vector3(randf_range(POND.position.x + 1.2, POND.end.x - 1.2), POND_WATER_Y, randf_range(POND.position.y + 1.2, POND.end.y - 1.2))
		var to: Vector3 = d["to"] - n.global_position
		to.y = 0.0
		if to.length() > 0.2:
			n.global_position += to.normalized() * 0.5 * delta
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-2.0 * delta))
		n.global_position.y = POND_WATER_Y + sin(_t * 2.0 + n.global_position.x) * 0.015
	var fast: bool = player != null and player_speed() > 5.0
	for p: Dictionary in _pigeons:
		var n: Node3D = p["node"]
		var home_p: Vector3 = p["home"]
		if float(p["fly"]) > 0.0:   # flushed: up into the trees, back after a while
			p["fly"] = float(p["fly"]) - delta
			var up := home_p + Vector3(0, 9.0, 0) + (home_p - CENTER).normalized() * 6.0
			n.global_position = n.global_position.lerp(up if float(p["fly"]) > 2.0 else home_p, 1.0 - exp(-1.5 * delta))
			continue
		if fast and player.global_position.distance_to(n.global_position) < 4.0:
			p["fly"] = randf_range(8.0, 12.0)
			continue
		p["peck"] = float(p["peck"]) - delta
		if float(p["peck"]) <= 0.0:
			p["peck"] = randf_range(0.6, 2.5)
			n.rotation.y = randf() * TAU
		n.rotation.x = 0.5 if fmod(float(p["peck"]), 0.6) < 0.12 else 0.0


# ---------------------------------------------------------------- activity spots

func _spots() -> void:
	spots.clear()
	spots.append_array(picnic_spots)
	for x: float in [13.0, 19.0, 25.0]:   # fishing off the pond's north rim, facing the water
		spots.append({"act": "fish", "pos": Vector3(x, 0, POND.position.y - 1.0), "yaw": PI})
	for z: float in [137.0, 143.0]:
		spots.append({"act": "fish", "pos": Vector3(POND.position.x - 1.0, 0, z), "yaw": -PI * 0.5})
	for i in 4:   # the jig, in a ring on the gazebo floor
		var a := TAU * i / 4.0
		var p := GAZEBO + Vector3(sin(a), 0, cos(a)) * 1.6 + Vector3.UP * 0.25
		spots.append({"act": "jig", "pos": p, "yaw": atan2(sin(a), cos(a)), "exit": GAZEBO + Vector3(-5.6, 0, 0.5)})
	for i in swings.size():
		var seat: Node3D = swings[i]["seat"]
		spots.append({"act": "swing", "pos": seat.global_position + Vector3.UP * 0.03, "yaw": 0.0, "exit": seat.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -1.2), "swing": i})
	for i in [0, 5, 9]:   # naps along three benches
		var b: Dictionary = benches[i]
		var f: Vector3 = b["f"]
		spots.append({"act": "nap", "pos": b["pos"] + Vector3.UP * 0.45, "yaw": float(b["yaw"]) + PI * 0.5, "exit": b["pos"] + f * 0.9})
	for p: Vector3 in [Vector3(-8, 0, 103), Vector3(8, 0, 130), Vector3(-14, 0, 128), Vector3(22, 0, 150), Vector3(-26, 0, 150)]:
		spots.append({"act": "wander", "pos": Vector3(p.x, ground_y(p.x, p.z), p.z), "yaw": 0.0})   # (-26, 150) is up on the hill


# ---------------------------------------------------------------- the leprechauns

func _leprechauns() -> void:
	var saved: Dictionary = Progress.npc(ID).get("leps", {})
	var order := ["picnic", "fish", "jig", "wander", "swing", "nap", "picnic", "fish", "jig", "wander",
		"picnic", "fish", "swing", "jig", "nap", "wander", "picnic", "wander"]
	var used := {}
	for i in NAMES.size():
		var lep := Leprechaun.new()
		lep.name = "Leprechaun_" + NAMES[i]
		lep.park = self
		lep.mind.name = NAMES[i]
		lep.mind.kind = KIND_OF[i]
		lep.mind.from_dict(saved.get(NAMES[i], {}))
		lep.grab_slot = i
		lep.home = _free_spot(order[i], used)
		_props.add_child(lep)
		lep.dress(hash(NAMES[i]))
		lep.global_position = lep.home["pos"]
		lep.rotation.y = lep.home["yaw"]
		lep._sit_down()
		lep.cue.connect(func(c: StringName) -> void: Sfx.play(String(c), lep.global_position + Vector3.UP * 0.4))
		leps.append(lep)
		if lep.home.has("swing"):
			swings[int(lep.home["swing"])]["lep"] = lep


func _free_spot(act: String, used: Dictionary) -> Dictionary:
	for s: Dictionary in spots:
		if s["act"] == act and not used.has(s):
			used[s] = true
			return s
	for s: Dictionary in spots:   # none of that kind left: wander
		if s["act"] == "wander":
			return s
	return spots[0]


## Where a popped one comes back: its own spot.
func respawn_spot(lep: Leprechaun) -> Dictionary:
	return lep.home


# ---------------------------------------------------------------- running it

func _ready() -> void:
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
		if player == null:
			return
		_hook_player()
	heat = maxf(heat - delta / maxf(heat_fade, 1.0), 0.0)
	var inside_now := inside(player.global_position)
	if inside_now != was_inside:
		_crossed(inside_now)
		was_inside = inside_now
	# Your legs: each one on them slows you; enough of them and you're caught.
	if not catching:
		if not grabbers.is_empty() and not inside_now:
			for g: Leprechaun in grabbers.duplicate():
				let_go(g)
		player.set("held_mult", maxf(1.0 - hold_slow * grabbers.size(), 0.1) if not grabbers.is_empty() else 1.0)
		if grabbers.size() >= pile_size:
			_catch()
	_tick_birds(delta)
	_tick_swings()
	_splat_check -= delta
	if _splat_check <= 0.0 and inside_now:
		_splat_check = 2.0
		_near_splat()


func _tick_swings() -> void:
	for s: Dictionary in swings:
		var lep: Leprechaun = s["lep"]
		var pivot: Node3D = s["pivot"]
		var busy := lep != null and lep.state == "act" and lep.home.has("swing")
		pivot.rotation.x = lerpf(pivot.rotation.x, sin(_t * 2.2 + pivot.global_position.x) * 0.55 if busy else 0.0, 0.1)
		if busy:
			var seat: Node3D = s["seat"]
			lep.global_position = seat.global_position + Vector3.UP * 0.03
			lep.rotation = Vector3(pivot.rotation.x, 0.0, 0.0)
		elif lep != null and lep.state != "act":
			lep.rotation.x = 0.0


func inside(p: Vector3) -> bool:
	return AREA.has_point(Vector2(p.x, p.z))


## A point inside the park, on dry land (out of the pond: pushed to its nearest side).
func clamp_in(p: Vector3) -> Vector3:
	var q := Vector3(clampf(p.x, AREA.position.x + 1.8, AREA.end.x - 1.8), p.y, clampf(p.z, AREA.position.y + 1.8, AREA.end.y - 1.8))
	var wet := POND.grow(1.0)
	if wet.has_point(Vector2(q.x, q.z)):
		var sides := [q.x - wet.position.x, wet.end.x - q.x, q.z - wet.position.y, wet.end.y - q.z]
		match sides.find(sides.min()):
			0: q.x = wet.position.x - 0.1
			1: q.x = wet.end.x + 0.1
			2: q.z = wet.position.y - 0.1
			_: q.z = wet.end.y + 0.1
	return q


## In the pond (fell or hopped in)?
func in_pond(p: Vector3) -> bool:
	return p.y < -0.3 and POND.grow(0.2).has_point(Vector2(p.x, p.z))


## Where followers wait when you've left the park: spread along the inside of the arch.
func gate_point(slot: int) -> Vector3:
	return Vector3(-7.0 + float(slot % 8) * 2.0, 0, AREA.position.y + 2.2 + float(slot / 8) * 1.2)


## How many "maybe"s are still warm. Heat wears off smoothly; each one counts until it's fully gone.
func maybes() -> int:
	return ceili(heat - 0.001)


func nav_ready() -> bool:
	return level != null and bool(level.get("nav_ready"))


func player_speed() -> float:
	if player == null:
		return 0.0
	var v: Vector3 = player.get("velocity")
	return Vector2(v.x, v.z).length()


func _hook_player() -> void:
	for l: Leprechaun in leps:
		(player as PhysicsBody3D).add_collision_exception_with(l)   # you walk through them (they're shin-high)
	player.connect("jumped", _kick_one)
	player.connect("dashed", _kick_one)
	player.connect("dashed", func() -> void: _event("b_dash"))
	var hook: Node = player.get("grapple")
	if hook != null:
		hook.connect("attached", func(_d: float) -> void: _event("b_grapple"))
	var belt: Node = player.get("throwables")
	if belt != null:
		belt.connect("blasted", func(at: Vector3, _h: int) -> void:
			if inside(at):
				_event("b_blast"))
	var gun: Node = player.get("gun")
	if gun != null:
		gun.connect("swapped", func(w: int) -> void:
			if w == 3:
				_event("b_sword")
			elif w == 1:
				_event("b_shotgun"))


## You walked in or out of the park.
func _crossed(now_inside: bool) -> void:
	Telemetry.log_event("park_enter" if now_inside else "park_leave", {"caught": caught_count, "heat": snappedf(heat, 0.1)})
	if now_inside:
		var near := _nearest(player.global_position, 30.0)
		if near != null:
			bark(near, "b_boss" if randf() < 0.3 and not Progress.beaten.is_empty() else "b_enter", true)
	else:
		for l: Leprechaun in leps:
			if l.state == "follow":
				bark(l, "b_leave", true)
				break


# ---------------------------------------------------------------- your legs

func try_grab(lep: Leprechaun) -> void:
	if catching or grabbers.has(lep) or grabbers.size() >= 6:
		return
	grabbers.append(lep)
	lep.start_grab(grabbers.size() - 1)
	if grabbers.size() == 1 or randf() < 0.4:
		bark(lep, "b_grab", true)
	Telemetry.log_event("lep_grab", {"name": lep.mind.name, "on": grabbers.size()})


func let_go(lep: Leprechaun) -> void:
	grabbers.erase(lep)
	lep.release()


## Jumped or dashed: the newest one on your legs flies off.
func _kick_one() -> void:
	if grabbers.is_empty() or catching:
		return
	var lep: Leprechaun = grabbers.pop_back()
	lep.kicked(player.global_position)


# ---------------------------------------------------------------- the catch

func _catch() -> void:
	catching = true
	caught_count += 1
	Telemetry.log_event("caught", {"count": caught_count, "on": grabbers.size()})
	_build_overlay()
	player.set("held_mult", 0.0)
	_caught_label.text = "caught  x%d" % caught_count
	var tw := create_tween()
	tw.tween_property(_green, "color:a", 1.0, 0.45)
	tw.parallel().tween_property(_caught_label, "modulate:a", 1.0, 0.45)
	tw.tween_callback(_while_green)
	tw.tween_interval(maxf(fade_time - 0.9, 0.2))
	tw.tween_property(_green, "color:a", 0.0, 0.45)
	tw.parallel().tween_property(_caught_label, "modulate:a", 0.0, 0.45)
	tw.tween_callback(_after_catch)
	for i in 4:   # giggling over the green
		get_tree().create_timer(0.2 + i * 0.35).timeout.connect(func() -> void: Sfx.play("giggle", null, 0.9, randf_range(0.85, 1.3)))
	caught.emit(caught_count)


## Under the green: everyone lets go, you're on a bench, there's a new splatter.
func _while_green() -> void:
	for g: Leprechaun in grabbers.duplicate():
		let_go(g)
	grabbers.clear()
	heat = 0.0
	for l: Leprechaun in leps:
		if l.state != "popped":
			l.release()
	var b: Dictionary = benches[randi() % benches.size()]
	var f: Vector3 = b["f"]
	var p: Vector3 = b["pos"] + f * 0.9 + Vector3.UP * 0.1
	if player.has_method("teleport_to"):
		player.call("teleport_to", p)
	else:
		player.global_position = p
		player.set("velocity", Vector3.ZERO)
		player.reset_physics_interpolation()
	player.rotation.y = atan2(-f.x, -f.z)
	add_splat()
	_save()


func _after_catch() -> void:
	catching = false
	player.set("held_mult", 1.0)
	var near := _nearest(player.global_position, 25.0)
	if near != null:
		bark(near, "b_wake", true)


func _build_overlay() -> void:
	if _overlay != null:
		return
	_overlay = CanvasLayer.new()
	_overlay.layer = 80
	add_child(_overlay)
	_green = ColorRect.new()
	_green.color = Color(0.12, 0.62, 0.22, 0.0)
	_green.set_anchors_preset(Control.PRESET_FULL_RECT)
	_green.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_green)
	_caught_label = Label.new()
	_caught_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caught_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caught_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caught_label.add_theme_font_size_override("font_size", 56)
	_caught_label.add_theme_color_override("font_outline_color", Color(0.02, 0.2, 0.06))
	_caught_label.add_theme_constant_override("outline_size", 12)
	_caught_label.modulate.a = 0.0
	_overlay.add_child(_caught_label)


# ---------------------------------------------------------------- splatters

## A new white splatter somewhere in the park (dropped from above onto whatever's there:
## grass, a bench, the statue, the gazebo roof, a tree).
func add_splat() -> void:
	var space := get_world_3d().direct_space_state
	for attempt in 12:
		var x := randf_range(AREA.position.x + 3.0, AREA.end.x - 3.0)
		var z := randf_range(AREA.position.y + 3.0, AREA.end.y - 3.0)
		if POND.grow(0.5).has_point(Vector2(x, z)):
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -2, z))
		q.collision_mask = 1
		var ex: Array[RID] = []
		for l: Leprechaun in leps:
			ex.append(l.get_rid())
		if player != null:
			ex.append((player as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var p: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		var s := [p.x, p.y, p.z, n.x, n.y, n.z, randf() * TAU, randf_range(0.8, 1.7), randi() % 3]
		splats.append(s)
		while splats.size() > max_splatters:
			splats.remove_at(0)
		_show_splats()
		return


func _show_splats() -> void:
	for d: Decal in _splat_nodes:
		d.queue_free()
	_splat_nodes.clear()
	if splats.is_empty():
		return
	_make_splat_textures()
	for s: Array in splats:
		var d := Decal.new()
		var n := Vector3(s[3], s[4], s[5]).normalized()
		var size := float(s[7])
		d.size = Vector3(size, 0.6, size)
		d.texture_albedo = _splat_tex[int(s[8]) % _splat_tex.size()]
		d.modulate = Color(0.98, 0.97, 0.93)
		d.albedo_mix = 1.0
		d.normal_fade = 0.3
		d.cull_mask = 1
		_props.add_child(d)
		var up := n
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var fwd := side.cross(up).normalized()
		var basis := Basis(side, up, fwd).rotated(up, float(s[6]))
		d.global_transform = Transform3D(basis, Vector3(s[0], s[1], s[2]))
		_splat_nodes.append(d)


## Three splat shapes, drawn once: a blob, drips running off it, droplets round it.
static func _make_splat_textures() -> void:
	if not _splat_tex.is_empty():
		return
	for v in 3:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + v
		var blobs: Array = [[64.0, 64.0, 26.0 + v * 3.0]]
		for i in 7 + v * 2:   # lumps round the main blob
			var a := rng.randf() * TAU
			var d := rng.randf_range(12.0, 30.0)
			blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, rng.randf_range(6.0, 13.0)])
		for i in 3 + v:   # drips: a run of shrinking blobs outward
			var a := rng.randf() * TAU
			var r := 9.0
			for k in 8:
				var d := 26.0 + k * 4.5
				blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, r])
				r *= 0.82
		for i in 10:   # droplets
			var a := rng.randf() * TAU
			var d := rng.randf_range(38.0, 58.0)
			blobs.append([64.0 + cos(a) * d, 64.0 + sin(a) * d, rng.randf_range(1.5, 3.5)])
		var cover := PackedFloat32Array()   # how solid each pixel is (only each blob's own square is visited)
		cover.resize(n * n)
		for b: Array in blobs:
			var bx := float(b[0])
			var by := float(b[1])
			var br := float(b[2])
			for y in range(maxi(int(by - br), 0), mini(int(by + br) + 1, n)):
				for x in range(maxi(int(bx - br), 0), mini(int(bx + br) + 1, n)):
					var dd := Vector2(x - bx, y - by).length() / br
					cover[y * n + x] = maxf(cover[y * n + x], clampf((1.0 - dd) * 3.0, 0.0, 1.0))
		for y in n:
			for x in n:
				var c := cover[y * n + x]
				if c > 0.0:
					var shine := clampf(1.0 - Vector2(x - 56.0, y - 56.0).length() / 30.0, 0.0, 1.0) * 0.08
					img.set_pixel(x, y, Color(0.95 + shine, 0.95 + shine, 0.92 + shine, c * 0.95))
		img.generate_mipmaps()
		_splat_tex.append(ImageTexture.create_from_image(img))


func _near_splat() -> void:
	if _splat_nodes.is_empty() or _cooling("b_splat", 25.0):
		return
	for d: Decal in _splat_nodes:
		if d.global_position.distance_to(player.global_position) < 2.5:
			var near := _nearest(player.global_position, 10.0)
			if near != null:
				bark(near, "b_splat")
				_event_cd["b_splat"] = _t
			return


# ---------------------------------------------------------------- barks

## One line over a leprechaun's head (one at a time across the park, unless forced).
func bark(lep: Leprechaun, cue: String, force := false) -> void:
	if lep == null or not is_instance_valid(lep) or lep.state == "popped" or dialogue == null:
		return
	if not force and _t - _last_bark < bark_gap:
		return
	_last_bark = _t
	if cue == "chat":
		_chat(lep)
		return
	if cue == "b_legend" and randf() < 0.3:   # sometimes the count instead
		cue = "b_caught_0" if caught_count == 0 else ("b_caught_few" if caught_count < 20 else "b_caught_lots")
	lep.mind.caught_total = caught_count
	lep.mind.bosses = Progress.beaten.keys()
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, cue, [{"lep": lep.mind}])
	if l == null and cue == "b_boss":   # only bosses with no line of their own beaten: a plain hello
		l = await DialogueManager.get_next_dialogue_line(dialogue, "b_enter", [{"lep": lep.mind}])
	if l == null or not is_instance_valid(lep) or lep.state == "popped":
		return
	lep.show_line(l.text, 2.2 + l.text.length() * 0.045)


## A line said into the air where something just happened (a popped one's last words).
func bark_text(at: Vector3, cue: String, mind: LeprechaunMind) -> void:
	var near := _nearest(at, 6.0)
	if near != null:
		bark(near, cue, true)
	var _unused := mind


## Two of them talking to each other as you pass.
func _chat(a: Leprechaun) -> void:
	var b: Leprechaun = null
	var best := 6.0
	for l: Leprechaun in leps:
		if l != a and l.state not in ["popped", "grab"] and l.global_position.distance_to(a.global_position) < best:
			best = l.global_position.distance_to(a.global_position)
			b = l
	if b == null:   # nobody to talk to: a line of its own instead
		_last_bark = -99.0
		bark(a, "b_legend")
		return
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, "chat", [{"lep": a.mind}])
	if l == null:
		return
	var halves := l.text.split("||")
	a.show_line(halves[0].strip_edges(), 2.6)
	if halves.size() > 1 and is_instance_valid(b):
		await get_tree().create_timer(1.9).timeout
		if is_instance_valid(b) and b.state != "popped":
			b.show_line(halves[1].strip_edges(), 2.8)


## Something you did that they comment on (each kind at most every 8 s).
func _event(cue: String) -> void:
	if player == null or not inside(player.global_position) or _cooling(cue, 8.0):
		return
	var near := _nearest(player.global_position, 14.0)
	if near != null:
		_event_cd[cue] = _t
		bark(near, cue, true)


func _cooling(cue: String, gap: float) -> bool:
	return _t - float(_event_cd.get(cue, -99.0)) < gap


func _nearest(at: Vector3, within: float) -> Leprechaun:
	var best: Leprechaun = null
	var bd := within
	for l: Leprechaun in leps:
		if l.state in ["popped"] or l.talking:
			continue
		var d := l.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = l
	return best


## One got popped: a neighbour comments.
func on_popped(lep: Leprechaun) -> void:
	Telemetry.log_event("lep_pop", {"name": lep.mind.name})
	_save()
	for l: Leprechaun in leps:
		if l != lep and l.state != "popped" and l.global_position.distance_to(lep.global_position) < 10.0:
			get_tree().create_timer(0.8).timeout.connect(func() -> void: bark(l, "b_hit_other", true))
			return


# ---------------------------------------------------------------- talking

func talk_to(lep: Leprechaun) -> void:
	_talker = lep
	lep.talking = true
	lep.hide_line()
	lep.mind.begin()
	lep.mind.caught_total = caught_count
	lep.mind.bosses = Progress.beaten.keys()
	if not Talk.ended.is_connected(_on_talk_ended):
		Talk.ended.connect(_on_talk_ended)
	Telemetry.log_event("lep_talk", {"name": lep.mind.name, "kind": lep.mind.kind, "last": lep.mind.last})
	Talk.start(dialogue, "start", [{"lep": lep.mind}])


func _on_talk_ended(_walked_off: bool) -> void:
	var lep := _talker
	_talker = null
	if lep == null or not is_instance_valid(lep):
		return
	lep.talking = false
	var a := lep.mind.answer
	Telemetry.log_event("lep_answer", {"name": lep.mind.name, "answer": a})
	if a == "no":
		lep.snub_t = snub_time
		lep.noticed = false
		lep.state = "go"
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(lep):
				bark(lep, "b_no_sulk", true))
	elif a == "maybe":
		answer_maybe(lep)
	_save()


## "Maybe": the whole park hears it.
func answer_maybe(from: Leprechaun) -> void:
	heat += 1.0
	var shouted := 0
	for l: Leprechaun in leps:
		if l.state == "popped" or l.global_position.distance_to(from.global_position) > 35.0:
			continue
		l.noticed = true
		l.snub_t = 0.0
		l.heart()
		if l != from and shouted < 2:
			shouted += 1
			get_tree().create_timer(0.6 + shouted * 0.9).timeout.connect(func() -> void: bark(l, "b_maybe_shout", true))


# ---------------------------------------------------------------- saving

func _load() -> void:
	var d := Progress.npc(ID)
	caught_count = int(d.get("caught", 0))
	splats = (d.get("splats", []) as Array).duplicate(true)
	_show_count()


func _save() -> void:
	var minds := {}
	for l: Leprechaun in leps:
		minds[l.mind.name] = l.mind.to_dict()
	Progress.save_npc(ID, {"caught": caught_count, "splats": splats, "leps": minds})
	_show_count()


# ---------------------------------------------------------------- little builders

func _mesh_at(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if parent == _props:
		mi.global_position = at
	else:
		mi.position = at
	return mi


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	return _mesh_at(parent, _box_mesh(size), at, mat, true)


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _cyl_shape(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c


func _box_shape(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


## Many copies of one mesh in one draw (pickets, trunks, leaves, flowers, grass).
func _multi(mesh: Mesh, mat: Material, xfs: Array[Transform3D], colors: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	_props.add_child(mmi)
	mmi.global_transform = Transform3D.IDENTITY
	return mmi
