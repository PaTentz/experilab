class_name VertigoLevel
extends HubLevel
## VERTIGO, the main place: a tall city to roam, 180 x 176 m across, ~60 m of sky
## (scenes/levels/vertigo/vertigo.tscn). The higher you go, the stranger it gets, everywhere on the map:
##   0 - 15 m   CITY        streets, solid buildings, balconies to climb, bridges at 15 m
##   15 - 28 m  SCAFFOLDING orange steel frames and cranes rising out of the rooftops
##   28 m +     SKY         pale floating platforms and purple hook anchors in open air
## The four corners each test one way of getting around:
##   NE  ANCHORS   slim towers, steel tops, swing bars and hook cubes high up
##   NW  UPDRAFTS  low terraces, air columns in the streets, a floating spiral
##   SW  CANYONS   tall blocks with narrow streets: roof-hop and wallrun
##   SE  FOUNDRY   open steel frames to climb inside, two cranes, molten steel in the streets
## Between them:
##   THE DIG (east)     a 6 m pit, wallrun walls along it
##   OFFICES (west)     rooms, doors, slide vents, skylights to slam through
##   THE ALLEY (north)  176 m straight
##   THE PLAZA          the spire (ledges spiral to the top), low cover, a water tower to blast-jump up
## Hidden: a room in the spire's base with a model of the whole city, a sewer, a hollow tower, an island in the sky.
## Two doors are open (THE BLADE, THE PIT); the sealed ones wait for bosses that don't exist yet.
## By the spawn: the Consultant in his booth, the arcade across the street from him, and behind
## you, through the arch in the south wall, the leprechaun park.
## Rules: no fall damage, an updraft never far away (never stranded), at least two ways up
## every climb. Heights follow the player: jump + grab 3.2 m, double jump + grab 4.5 m.
##
## Everything is placed in the scene. This script adds what can't be: the leprechauns
## (LeprechaunPark), the city's skin (CityLook), the model city (built from the placed pieces, so
## it always matches), the haze (the Lab's fog), and the time you spend at each height for the
## recordings. No enemies live here for now: the EnemySpots are where online players come back.

const FLOOR := preload("res://assets/materials/grid_floor.tres")   ## the street's material (the model city leaves it out)
const CITY_TOP := 15.0     ## buildings are solid up to here; steel frames above (the recordings' height bands)

var updrafts: Array[Updraft] = []
## Its EnemySpots: {pos, slot, district}. Slots: "ground" (street), "roof" (a rooftop or frame
## top), "air" (open sky, for flyers).
var spawn_points: Array[Dictionary] = []
var park: LeprechaunPark

## Time spent per height band this visit, for the run recordings (see _physics_process).
var layer_time := {"street": 0.0, "city": 0.0, "scaffold": 0.0, "sky": 0.0, "air": 0.0}
var _layer_log_t := 0.0
var _player: Player


func _ready() -> void:
	add_to_group("respawn_spots")   # (online, players who die here come back at one of these: NetDeath)
	super._ready()
	_miniature()
	Look.use_fog(self)   # the haze (Lab > Look > Fog)


# ---------------------------------------------------------------- what isn't placed

## (The placed pieces are in by now: Level takes them first.)
func _build() -> void:
	_park()
	for c: CityLook in find_children("*", "CityLook", true, false):
		c.cover(self)
	for u: Updraft in find_children("*", "Updraft", true, false):
		updrafts.append(u)
	for s: EnemySpot in find_children("*", "EnemySpot", true, false):
		if s.kind == "":   # (the spots enemies are sent to; set pieces wait at the others)
			spawn_points.append(s.as_point())


## The leprechauns, in the park through the arch behind the spawn (the place itself is the
## placed Park). See LeprechaunPark.
func _park() -> void:
	park = LeprechaunPark.new()
	park.name = "LeprechaunPark"
	add_child(park)
	park.build(self)


# ---------------------------------------------------------------- where players come back

## Where a player can come back after dying online (NetDeath picks): the EnemySpots on the streets
## and rooftops (clear of lava, doors and walls), not the ones up in the air.
func respawn_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sp: Dictionary in spawn_points:
		if sp["slot"] != "air":
			out.append(sp["pos"])
	return out


# ---------------------------------------------------------------- the model city

## In the spire's base room: the whole city at 1/40 scale on a pedestal, doors marked in
## their colours. Built from the level's own boxes, so it always matches the level.
func _miniature() -> void:
	const S := 1.0 / 40.0
	var at := Transform3D(Basis().scaled(Vector3.ONE * S), Vector3(0, 0.9, 0))
	var looks := {}
	var tools := {}
	var shapes := {}
	for p: Dictionary in parts:
		var size: Vector3 = p["size"]
		if p["mat"] == FLOOR or size.y >= 60.0:
			continue   # street and outer walls: the pedestal is the street
		var mat: Material = p["mat"]
		if not looks.has(mat):
			var m := StandardMaterial3D.new()
			m.albedo_color = mat.get_meta("mini_color", (mat as StandardMaterial3D).albedo_color if mat is StandardMaterial3D else Color(0.78, 0.8, 0.86))   # textured looks say what colour they are
			looks[mat] = m
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		if not shapes.has(size):
			var bm := BoxMesh.new()
			bm.size = size
			shapes[size] = bm
		(tools[mat] as SurfaceTool).append_from(shapes[size], 0, at * (p["xf"] as Transform3D))
	# The liquids (lava, the pond), as thin slabs in their colour (they aren't part of the boxes).
	var inv := global_transform.affine_inverse()
	for pool: Liquid in liquids:
		var look_of := StandardMaterial3D.new()
		if pool.kind.material == null or pool.kind.hurts():   # (lava: glowing orange)
			look_of.albedo_color = Color(1.0, 0.4, 0.08)
			look_of.emission_enabled = true
			look_of.emission = Color(1.0, 0.35, 0.05)
		else:
			look_of.albedo_color = Color(pool.kind.under_color, 1.0).lightened(0.25)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rel := inv * pool.global_transform
		for r in pool.rects:
			var bm := BoxMesh.new()
			bm.size = Vector3(r.size.x, 0.4, r.size.y)
			st.append_from(bm, 0, at * rel * Transform3D(Basis(), Vector3(r.get_center().x, pool.top + 0.2, r.get_center().y)))
		looks[look_of] = look_of
		tools[look_of] = st
	var model := Node3D.new()
	model.name = "ModelCity"
	add_child(model)
	for mat: Material in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[mat] as SurfaceTool).commit()
		mi.material_override = looks[mat]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(mi)
	var spots := door_spots()
	for m in Modes.LIST:
		if spots.has(m.key):
			var dot := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.06
			sm.height = 0.12
			dot.mesh = sm
			var dm := StandardMaterial3D.new()
			dm.albedo_color = m.door_color
			dm.emission_enabled = true
			dm.emission = m.door_color
			dm.emission_energy_multiplier = 2.0
			dot.material_override = dm
			dot.position = at * ((spots[m.key] as Array)[0] as Vector3) + Vector3.UP * 0.08
			model.add_child(dot)


# ---------------------------------------------------------------- recordings

## Which height band a point is in: street, city (rooftops), scaffold, sky.
static func layer_of(y: float) -> String:
	if y < 2.0:
		return "street"
	if y < CITY_TOP + 0.5:
		return "city"
	if y < 28.0:
		return "scaffold"
	return "sky"


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player == null:
			return
	var body := _player as CharacterBody3D
	if body != null and not body.is_on_floor():
		layer_time["air"] += delta
	var band := layer_of(_player.global_position.y)
	layer_time[band] += delta
	_layer_log_t += delta
	if _layer_log_t >= 30.0:
		_log_layers()


## Seconds per height band since the last entry (then starts counting again).
func _log_layers() -> void:
	if _layer_log_t <= 0.5:
		return
	var out := {}
	for k: String in layer_time:
		out[k] = snappedf(layer_time[k], 0.1)
		layer_time[k] = 0.0
	_layer_log_t = 0.0
	Telemetry.log_event("layers", out)


func _exit_tree() -> void:
	_log_layers()
