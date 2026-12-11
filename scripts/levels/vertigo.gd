class_name VertigoLevel
extends HubLevel
## VERTIGO: a tall city to roam, 180 x 176 m across, ~60 m of
## sky. The higher you go, the stranger it gets, everywhere on the map:
##   0 - 15 m   CITY        streets, solid buildings, balconies to climb, bridges at 15 m
##   15 - 28 m  SCAFFOLDING orange steel frames and cranes rising out of the rooftops
##   28 m +     SKY         pale floating platforms and purple hook anchors in open air
## The four corners each test one way of getting around:
##   NE  ANCHORS   slim towers, steel tops, swing bars and hook cubes high up
##   NW  UPDRAFTS  low terraces, air columns in the streets, a floating spiral
##   SW  CANYONS   tall blocks with narrow streets: roof-hop and wallrun
##   SE  FOUNDRY   open steel frames to climb inside, two cranes, molten steel in the streets
## Its districts, each built around a move:
##   FOUNDRY (SE)      molten steel: islands, a wallrun wall, grapple posts, turrets to parry
##   THE DIG (east)    a 6 m pit, wallrun walls along it, chargers waiting
##   OFFICES (west)    rooms, doors, slide vents, skylights to slam through
##   THE ALLEY (north) 176 m straight, chargers come down it in a line
##   low cover round the plaza and streets, a water tower to blast-jump up, and set pieces:
##   fixed fights in each district (SetPieces in the scene), next to the enemies that wander in.
## The centre is a plaza with the spire (ledges spiral to the top). Hidden: a room inside
## the spire's base, a sewer, a hollow tower, an island in the sky. Two sealed doors wait
## there for bosses that don't exist yet.
## By the spawn: the Real Estate Consultant, in his booth (the first NPC; see Consultant).
## Behind the spawn, through the arch in the south wall: the leprechaun park (see LeprechaunPark).
## Across the street from the Consultant: the arcade, a machine that plays THREE LEMONS on your coins (see ArcadeCabinet).
## Rules: no fall damage, an updraft never far away (never stranded), at least two ways up
## every climb. Heights follow the player: jump + grab 3.2 m, double jump + grab 4.5 m.

## Built in the editor: scenes/levels/vertigo.tscn (City: the pieces by district; Updrafts,
## FoundryLava, Lights, Arcade, Doors, EnemySpots, SetPieces (Odd: the ten in strange places),
## EnemyJumps, the Consultant, the Park: scenes/levels/park.tscn). This script adds what isn't
## placed: the leprechauns (LeprechaunPark), the model city, the haze, the encounters.

const CITY_TOP := 15.0     ## buildings are solid up to here; steel frames above
const STORY := 3.0         ## balconies and steel floors are this far apart (jump + grab)
const BRIDGE_Y := 15.0
## Holes in the street down into the sewer (x, z, width, depth; all in one row, z 61-65). The first two are dark drops
## in, the last two have an updraft that carries you back out.
const SEWER_HOLES := [Rect2(-43, 61, 4, 4), Rect2(39, 61, 4, 4), Rect2(-14, 61, 4, 4), Rect2(10, 61, 4, 4)]
## The districts (x, z, width, depth):
const FOUNDRY := Rect2(24, 24, 66, 64)    ## SE: the streets under the steel frames are molten steel
const PIT := Rect2(28, -14, 56, 28)       ## the east main street: a construction pit, floor 6 m down
const PIT_FLOOR := -6.0
const OFFICES := Rect2(-84, -16, 56, 32)  ## the west main street: an office block (rooms, vents, skylights), inside its walls
const OFFICE_H := 5.0                     ## its walls; the roof is 0.5 m on top
const ALLEY := Rect2(-88, -88, 176, 6)    ## along the north wall, end to end: the long alley
const ALLEY_Z := -85.0                    ## the alley's middle line (kept clear end to end: a straight shot)
const TOWER := Vector3(0, 0, -72)         ## the water tower in the north street: blast-jump (or grapple) up
const TOWER_TOP := 6.5
const PARK_GATE := Rect2(-10, 88, 20, 1)   ## the arch in the south wall, behind the spawn: through it, the leprechaun park
const PARK_GATE_H := 9.0
const PARK_WALL_H := 12.0   ## the south wall over the park is only this tall (the arch and a lintel): from up high in the city you can drop over it into the park
## The arcade (x, z, width, depth), by the spawn, its doorway on the street (east). Room inside
## for more machines along its north and south walls.
const ARCADE := Rect2(-22, 66, 9, 12)   # (its back wall against the canyon tower)
const ARCADE_H := 4.6

var updrafts: Array[Updraft] = []
## Where enemies may appear (the encounter director picks): {pos, slot, district}. Slots:
## "ground" (street), "roof" (a rooftop or frame top), "air" (open sky, for floaters).
var spawn_points: Array[Dictionary] = []
var encounters: Encounters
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
	encounters = Encounters.new()
	encounters.name = "Encounters"
	# (it takes the placed enemy spots and set pieces itself)
	add_child(encounters)


# ---------------------------------------------------------------- what isn't placed

## (The placed pieces are in by now: Greybox takes them first.)
func _build() -> void:
	wants_nav = true   # enemies walk round buildings and jump links up to the roofs
	_park()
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


## The middle of each room under a skylight (A-north, A-south, B-north, B-south, D-north, D-south).
static func office_rooms() -> Array[Vector2]:
	return [Vector2(-77, -8), Vector2(-77, 8), Vector2(-63, -8), Vector2(-63, 8), Vector2(-35, -8), Vector2(-35, 8)]


# ---------------------------------------------------------------- where enemies go

## Is p inside (or within `margin` of) any of the level's boxes? Rotated ones (ramps,
## beams) count by their bounding box.
func inside_solid(p: Vector3, margin := 0.0) -> bool:
	for part: Dictionary in parts:
		var xf: Transform3D = part["xf"]
		var s: Vector3 = part["size"]
		var b := xf.basis
		var ext := (b.x * s.x * 0.5).abs() + (b.y * s.y * 0.5).abs() + (b.z * s.z * 0.5).abs()   # half-size of its bounding box
		var d := (p - xf.origin).abs() - ext
		if d.x < margin and d.y < margin and d.z < margin:
			return true
	return false


## Where a player can come back after dying online (NetDeath picks): the street and rooftop
## spots enemies use (already clear of lava, doors and walls), not the ones up in the air.
func respawn_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sp: Dictionary in spawn_points:
		if sp["slot"] != "air":
			out.append(sp["pos"])
	return out


## Which part of the map a point is in: pit / offices / alley (the districts), the
## corners ne / nw / sw / foundry (SE), or "plaza" (the main streets and the middle).
static func district_of(p: Vector3) -> String:
	if PIT.grow(1.0).has_point(Vector2(p.x, p.z)):
		return "pit"
	if OFFICES.grow(1.5).has_point(Vector2(p.x, p.z)):
		return "offices"
	if p.z < ALLEY.end.y:
		return "alley"
	if absf(p.x) < 22.0 or absf(p.z) < 22.0:
		return "plaza"
	if p.x > 0.0 and p.z > 0.0:
		return "foundry"
	return ("n" if p.z < 0.0 else "s") + ("e" if p.x > 0.0 else "w")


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
