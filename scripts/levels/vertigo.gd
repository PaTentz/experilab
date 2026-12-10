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
##   fixed fights in each district (see set_pieces), next to the enemies that wander in.
## The centre is a plaza with the spire (ledges spiral to the top). Hidden: a room inside
## the spire's base, a sewer, a hollow tower, an island in the sky. Two sealed doors wait
## there for bosses that don't exist yet.
## By the spawn: the Real Estate Consultant, in his booth (the first NPC; see Consultant).
## Behind the spawn, through the arch in the south wall: the leprechaun park (see LeprechaunPark).
## Across the street from the Consultant: the arcade, a machine that plays THREE LEMONS on your coins (see ArcadeCabinet).
## Rules: no fall damage, an updraft never far away (never stranded), at least two ways up
## every climb. Heights follow the player: jump + grab 3.2 m, double jump + grab 4.5 m.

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

var sky_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var updrafts: Array[Updraft] = []
## Where enemies may appear (the encounter director picks): {pos, slot, district}. Slots:
## "ground" (street), "roof" (a rooftop or frame top), "air" (open sky, for floaters).
var spawn_points: Array[Dictionary] = []
var encounters: Encounters
var park: LeprechaunPark
var _link_wants: Array = []          ## buildings to give a jump link once everything is built

## Time spent per height band this visit, for the run recordings (see _physics_process).
var layer_time := {"street": 0.0, "city": 0.0, "scaffold": 0.0, "sky": 0.0, "air": 0.0}
var _layer_log_t := 0.0
var _player: Player


func _ready() -> void:
	spawn = Vector3(0, 0.1, 82)   # south end of the main street, facing the spire (north)
	add_to_group("respawn_spots")   # (online, players who die here come back at one of these: NetDeath)
	shadow_distance = 160.0
	sky_mat = StandardMaterial3D.new()
	sky_mat.albedo_color = Color(0.84, 0.8, 1.0)
	sky_mat.emission_enabled = true
	sky_mat.emission = Color(0.6, 0.55, 1.0)
	sky_mat.emission_energy_multiplier = 0.15
	steel_mat = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.95, 0.52, 0.18)
	steel_mat.roughness = 0.6
	super._ready()
	_miniature()
	_consultant()
	Look.use_fog(self)   # the haze (Lab > Look > Fog)
	encounters = Encounters.new()
	encounters.name = "Encounters"
	encounters.points = spawn_points
	encounters.fixed.assign(set_pieces())
	add_child(encounters)


# ---------------------------------------------------------------- layout

func _build() -> void:
	wants_nav = true   # enemies walk round buildings and jump links up to the roofs
	_ground()
	for w: Array in [[-91, -89, 91, -88], [-91, -88, -90, 88], [90, -88, 91, 88]]:
		block(w[0], 0, w[1], w[2], 70, w[3], WALL)   # outer walls: taller than anything to climb
	# The south wall: full height either side of the park, low over it (with the arch), so you
	# can drop in from above; the park's own unseen walls close its other sides to the sky.
	var px := ParkGrounds.AREA.end.x + 1.0
	wall_x(88, 89, -91, -px, 70)
	wall_x(88, 89, -px, px, PARK_WALL_H, [[PARK_GATE.position.x, PARK_GATE.end.x, PARK_GATE_H]])
	wall_x(88, 89, px, 91, 70)
	_park()
	_bridges()
	_northeast()
	_northwest()
	_southwest()
	_southeast()
	_spire()
	_sky()
	_sewer()
	_hollow_tower()
	_foundry()
	_pit()
	_offices()
	_alley()
	_water_tower()
	_cover()
	# Recovery columns in the main streets, next to the bridges (the east one is in the
	# pit, the west one in the office block's atrium).
	_updraft(Vector3(0, 0, -46), 18.0)
	_updraft(Vector3(0, 0, 46), 18.0)
	_arcade()
	_make_links()
	_street_and_sky_spots()
	_district_spots()
	_drop_bad_spots()


## The leprechaun park, through the arch behind the spawn (built here so its trees,
## benches and walls are in the navmesh). See LeprechaunPark.
func _park() -> void:
	park = LeprechaunPark.new()
	park.name = "LeprechaunPark"
	add_child(park)
	park.build(self)


## The arcade by the spawn (where the street kiosk stood): a low hall, its doorway on the street,
## a mint ARCADE sign over it, dim purple light inside and one machine on the back wall, facing
## the door (THREE LEMONS). No enemy appears near it (the machine is a quiet zone).
func _arcade() -> void:
	var a := ARCADE
	var t := 0.4
	block(a.position.x, 0, a.position.y, a.end.x, ARCADE_H, a.position.y + t, BLOCK)       # north wall
	block(a.position.x, 0, a.end.y - t, a.end.x, ARCADE_H, a.end.y, BLOCK)                 # south wall
	block(a.position.x, 0, a.position.y, a.position.x + t, ARCADE_H, a.end.y, BLOCK)       # back wall (west)
	var door := Vector2(69.5, 74.5)   # the doorway (z), 3.4 m tall
	block(a.end.x - t, 0, a.position.y, a.end.x, ARCADE_H, door.x, BLOCK)
	block(a.end.x - t, 0, door.y, a.end.x, ARCADE_H, a.end.y, BLOCK)
	block(a.end.x - t, 3.4, door.x, a.end.x, ARCADE_H, door.y, BLOCK)
	block(a.position.x, ARCADE_H, a.position.y, a.end.x, ARCADE_H + 0.4, a.end.y, BLOCK)  # roof
	var carpet := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = a.size - Vector2(t, t) * 2.0
	carpet.mesh = pm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.13, 0.05, 0.2)
	cm.roughness = 1.0
	carpet.material_override = cm
	carpet.position = Vector3(a.get_center().x, 0.02, a.get_center().y)
	add_child(carpet)
	var board := Label3D.new()
	board.name = "ArcadeSign"
	board.text = "ARCADE"
	board.font_size = 160
	board.pixel_size = 0.006
	board.outline_size = 24
	board.modulate = Color(0.55, 1.0, 0.8)
	board.outline_modulate = Color(0.05, 0.3, 0.22)
	board.position = Vector3(a.end.x + 0.05, 4.0, (door.x + door.y) * 0.5)
	board.rotation.y = PI * 0.5
	add_child(board)
	for l: Array in [[Vector3(-18.5, 3.6, 69), Color(0.7, 0.35, 1.0)], [Vector3(-18.5, 3.6, 75), Color(0.35, 1.0, 0.75)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = 1.2
		o.omni_range = 7.0
		add_child(o)
	var slot := ArcadeCabinet.new().setup("res://prototypes/three_lemons/three_lemons.tscn", "three lemons", Color(1.0, 0.85, 0.2))
	slot.name = "ThreeLemons"
	slot.position = Vector3(a.position.x + t + 0.55, 0, (door.x + door.y) * 0.5)
	slot.rotation.y = PI * 0.5   # facing the door
	add_child(slot)


## The Real Estate Consultant's booth: across the street from the arcade, facing the
## street (west), the first thing you see from the spawn. No enemy appears near it.
func _consultant() -> void:
	var c := Consultant.new()
	c.name = "Consultant"
	c.position = Vector3(18, 0, 72)
	c.rotation.y = PI * 0.5
	add_child(c)


## The street (top y = 0), with the sewer holes and the pit left open, and the foundry's
## lava (it brings its own floor, so walkers go round it).
func _ground() -> void:
	slab(Rect2(-90, -88, 180, 176), -1, 0, SEWER_HOLES + [PIT, FOUNDRY])


## Bridges at 15 m over the four main streets, between the buildings at their ends.
func _bridges() -> void:
	block(-22, BRIDGE_Y - 0.4, -54, 22, BRIDGE_Y, -50, PLATFORM)   # north
	block(-22, BRIDGE_Y - 0.4, 50, 22, BRIDGE_Y, 54, PLATFORM)     # south
	block(50, BRIDGE_Y - 0.4, -22, 54, BRIDGE_Y, 22, PLATFORM)     # east
	block(-54, BRIDGE_Y - 0.4, -22, -50, BRIDGE_Y, 22, PLATFORM)   # west


## NE, anchors: slim towers with steel tops, swing bars between them, hook cubes above.
func _northeast() -> void:
	for t: Array in [[30, -30, 21], [74, -30, 24], [52, -52, 27], [74, -52, 30], [30, -74, 21], [52, -74, 18]]:
		tower(t[0], t[1], 5.0, t[2], WALL)
	tower(30, -52, 8.0, BRIDGE_Y, WALL, Vector3.FORWARD)   # bridge ends: balconies away from the bridge
	tower(52, -30, 8.0, BRIDGE_Y, WALL, Vector3.RIGHT)
	for b: Array in [[Vector3(30, 32, -30), Vector3(52, 32, -52)], [Vector3(52, 32, -52), Vector3(74, 32, -30)],
			[Vector3(52, 32, -52), Vector3(30, 32, -74)], [Vector3(52, 34, -52), Vector3(52, 34, -78)],
			[Vector3(30, 30, -30), Vector3(30, 30, -74)]]:
		beam(b[0], b[1])
	for c: Vector3 in [Vector3(41, 38, -41), Vector3(63, 40, -41), Vector3(41, 36, -63), Vector3(63, 42, -63),
			Vector3(30, 40, -52), Vector3(74, 44, -74), Vector3(52, 46, -30), Vector3(80, 38, -41)]:
		anchor(c)


## NW, updrafts: low terraces, air columns at the crossings, a floating spiral to MOLTO.
func _northwest() -> void:
	for t: Array in [[-30, -30, 6], [-74, -30, 9], [-52, -52, 12], [-74, -52, 15], [-30, -74, 9], [-52, -74, 12], [-74, -74, 18]]:
		tower(t[0], t[1], 8.0, t[2], BLOCK)
	tower(-30, -52, 8.0, BRIDGE_Y, BLOCK, Vector3.FORWARD)
	tower(-52, -30, 8.0, BRIDGE_Y, BLOCK, Vector3.LEFT)
	_updraft(Vector3(-41, 0, -41), 18.0)
	_updraft(Vector3(-63, 0, -41), 21.0)
	_updraft(Vector3(-41, 0, -63), 21.0)
	_updraft(Vector3(-63, 0, -63), 25.0)
	# The spiral: five floating platforms climbing round the far crossing, each with a
	# column up to the next one. The top one is a lookout over the city.
	var tops := [22.0, 26.0, 30.0, 34.0, 38.0]
	for i in tops.size():
		var p := spiral_point(i)
		var half := 4.5 if i == tops.size() - 1 else 3.5
		block(p.x - half, tops[i] - 0.6, p.z - half, p.x + half, tops[i], p.z + half, sky_mat)
		if i < tops.size() - 1:
			_updraft(Vector3(p.x, tops[i], p.z), tops[i + 1] - tops[i] + 3.0, 1.4)


## Centre of spiral platform i (0 = lowest).
func spiral_point(i: int) -> Vector3:
	var a := PI * 0.25 + i * TAU / 5.0
	return Vector3(-63 + 7.5 * sin(a), 0, -63 + 7.5 * cos(a))


## SW, canyons: full blocks, 6 m streets to wallrun, beams across at 10 m, GLOOP's ledge.
func _southwest() -> void:
	for t: Array in [[-30, 30, 12], [-74, 30, 15], [-52, 52, 15], [-74, 52, 12], [-52, 74, 12], [-74, 74, 18]]:
		tower(t[0], t[1], 8.0, t[2], WALL)
	tower(-52, 30, 8.0, BRIDGE_Y, WALL, Vector3.LEFT)
	tower(-30, 74, 8.0, 15, WALL, Vector3.BACK)   # balconies away from the kiosk
	tower(-30, 52, 8.0, BRIDGE_Y, WALL, Vector3.LEFT)   # its balconies face the canyon ledge
	for b: Array in [[Vector3(-38, 10, 41), Vector3(-66, 10, 41)], [Vector3(-41, 10, 22), Vector3(-41, 10, 82)],
			[Vector3(-63, 10, 22), Vector3(-63, 10, 82)], [Vector3(-38, 10, 63), Vector3(-82, 10, 63)]]:
		beam(b[0], b[1], 0.6)
	block(-44, 5.6, 48, -41, 6, 56, PLATFORM)   # a canyon ledge, across the street from a balcony


## SE, scaffold: open steel frames you climb inside, two cranes. PIQUE's door is in a cab.
func _southeast() -> void:
	for t: Array in [[30, 30, 9], [74, 30, 12], [52, 52, 18], [74, 52, 15], [30, 74, 6], [52, 74, 9], [74, 74, 6]]:
		frame(t[0], t[1], 8.0, 0.0, t[2])
	frame(30, 52, 8.0, 0.0, BRIDGE_Y)
	frame(52, 30, 8.0, 0.0, BRIDGE_Y)
	crane(63, 63, 30.0, Vector3.FORWARD, 40.0, 10.0)
	crane(41, 41, 20.0, Vector3.RIGHT, 38.0, 8.0)


## The spire in the plaza: a room in its base (hidden, slide in), ledges spiralling up the
## shaft to the crown at 40 m.
func _spire() -> void:
	# Base room: 14 x 14 inside, 3.8 high, entered by sliding through low vents.
	wall_x(7, 8, -8, 8, 3.8, [[-1.5, 1.5, 1.1]])   # south vent
	wall_x(-8, -7, -8, 8, 3.8)
	wall_z(-8, -7, -7, 7, 3.8)
	wall_z(7, 8, -7, 7, 3.8, [[-1.5, 1.5, 1.1]])   # east vent
	block(-8, 3.8, -8, 8, 4.2, 8, PLATFORM)
	block(-2.6, 0, -2.6, 2.6, 0.9, 2.6, BLOCK)     # pedestal for the model city
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.2, 0)
	lamp.omni_range = 10.0
	lamp.light_energy = 1.3
	lamp.light_color = Color(1.0, 0.85, 0.65)
	add_child(lamp)
	block(-7, 0, 8, -4, 2.2, 11)     # crates up to the room's roof (clear of the plaza updraft)
	block(-11, 0, -4, -8, 2.2, -1)
	block(-5, 4.2, -5, 5, 7.2, 5, PLATFORM)
	block(-3, 7.2, -3, 3, 40, 3, BLOCK)            # the shaft (its top is the crown)
	# Ledges round the shaft, one face after the next (S, E, N, W), 2.5 m apart.
	var y := 9.7
	var k := 0
	while y < 39.0:
		match k % 4:
			0: block(-2.5, y - 0.4, 3, 2.5, y, 6, PLATFORM)
			1: block(3, y - 0.4, -2.5, 6, y, 2.5, PLATFORM)
			2: block(-2.5, y - 0.4, -6, 2.5, y, -3, PLATFORM)
			3: block(-6, y - 0.4, -2.5, -3, y, 2.5, PLATFORM)
		y += 2.5
		k += 1
	_updraft(Vector3(0, 0, 12), 20.0)


## The sky: a ring of floating platforms round the spire, stepping stones over the canyons,
## and an island high above the spire with a sealed door on it.
func _sky() -> void:
	for i in 8:
		var a := PI / 8.0 + i * PI / 4.0
		var c := Vector3(36 * sin(a), 28.0 + 3.0 * (i % 2), 36 * cos(a))
		block(c.x - 3, c.y - 0.6, c.z - 3, c.x + 3, c.y, c.z + 3, sky_mat)
	for s: Vector3 in [Vector3(-41, 24, 41), Vector3(-63, 27, 41), Vector3(-63, 30, 63), Vector3(-41, 26, 63)]:
		block(s.x - 2.5, s.y - 0.6, s.z - 2.5, s.x + 2.5, s.y, s.z + 2.5, sky_mat)
	block(-6, 60, -6, 6, 62, 6, sky_mat)   # the island (grapple its edge from the crown)
	for c: Vector3 in [Vector3(-7, 61, -7), Vector3(7, 61, 7)]:
		anchor(c, 1.0)


## Under the south street: a tunnel between two dark holes, a side room with SHRIKE's door,
## and two glowing holes whose updrafts carry you back up.
func _sewer() -> void:
	block(-44, -7, 60, 44, -6, 66, FLOOR)
	block(-44, -6, 60, 44, -1, 61, WALL)
	block(-44, -6, 65, -5, -1, 66, WALL)   # south wall, open into the side room
	block(5, -6, 65, 44, -1, 66, WALL)
	block(-6, -7, 66, 6, -6, 74, FLOOR)
	block(-6, -6, 73, 6, -1, 74, WALL)
	block(-6, -6, 66, -5, -1, 73, WALL)
	block(5, -6, 66, 6, -1, 73, WALL)
	block(-44, -6, 61, -43, -1, 65, WALL)
	block(43, -6, 61, 44, -1, 65, WALL)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, -2.5, 70)
	lamp.omni_range = 9.0
	lamp.light_color = Color(0.6, 1.0, 0.7)
	add_child(lamp)
	for h: Rect2 in SEWER_HOLES.slice(2):
		_updraft(Vector3(h.get_center().x, -6, h.get_center().y), 9.0, 1.5)


## NE corner: a hollow tower, open at the top, with a low vent at its foot. An updraft
## inside carries you out of the top; a sealed door waits at the bottom.
func _hollow_tower() -> void:
	wall_z(68, 69, -80, -68, 27.0, [[-75.5, -72.5, 1.1]])   # west face, with the vent
	wall_z(79, 80, -80, -68, 27.0)
	wall_x(-80, -79, 69, 79, 27.0)
	wall_x(-69, -68, 69, 79, 27.0)
	_updraft(Vector3(74, 0, -72), 36.0)


# ---------------------------------------------------------------- the districts

## SE, the foundry: the streets under the steel frames are molten steel.
## Out of it: the frames' first floors (3 m: jump + grab), ingot stacks to hop between, two
## updrafts, the sewer hole (a drop out). A wallrun wall runs down the middle street with a
## landing island halfway and one at the end, by the crane up to PIQUE's cab. Grapple posts
## stand in the lava; turrets on the frames and stacks lob shots to parry.
func _foundry() -> void:
	lava(rects_minus(FOUNDRY, SEWER_HOLES), 12.0, 10.0)
	_updraft(Vector3(86, 0, 52), 18.0)
	_updraft(Vector3(52, 0, 85), 18.0)
	for s: Vector3 in [Vector3(41, 1.5, 30), Vector3(86, 1.5, 30), Vector3(30, 1.5, 85), Vector3(74, 1.5, 85), Vector3(86, 1.5, 74), Vector3(86, 1.5, 63), Vector3(41, 1.5, 85),
			Vector3(86, 1.5, 41), Vector3(63, 1.5, 85), Vector3(86, 1.5, 85)]:
		block(s.x - 2, 0, s.z - 2, s.x + 2, s.y, s.z + 2, steel_mat)   # ingot stacks
	# Wallrun down the middle street (x 63): wall, island, wall, island at the crane.
	block(62.6, 0, 26, 63.4, 8, 38, WALL)
	block(60.5, 0, 39, 65.5, 1.5, 44, steel_mat)
	block(62.6, 0, 45, 63.4, 8, 55, WALL)
	block(60.5, 0, 55.5, 65.5, 2.0, 61.9, steel_mat)   # up against the crane: its first step is a 1 m hop up
	post(41, 52, 14.0)
	post(30, 63, 14.0)
	post(63, 74, 14.0)


## The east main street, the dig: a 6 m construction pit. Two tall walls
## down its length to chain wallruns along (pillars to land on between them); fall in and
## chargers are waiting. Out: the ramp at the east end, or the updraft at the west end. A
## sniper perch on the north rim.
func _pit() -> void:
	var x0 := PIT.position.x
	var x1 := PIT.end.x
	var z0 := PIT.position.y
	var z1 := PIT.end.y
	block(x0, PIT_FLOOR - 1, z0, x1, PIT_FLOOR, z1, FLOOR)
	# Sides, under the street slabs (they stop at y -1: a wall face on a floor face flickers).
	block(x0 - 1, PIT_FLOOR - 1, z0 - 1, x1 + 1, -1, z0, WALL)
	block(x0 - 1, PIT_FLOOR - 1, z1, x1 + 1, -1, z1 + 1, WALL)
	block(x0 - 1, PIT_FLOOR - 1, z0, x0, -1, z1, WALL)
	block(x1, PIT_FLOOR - 1, z0, x1 + 1, -1, z1, WALL)
	block(34, PIT_FLOOR, -6.5, 78, 7, -5.5, WALL)
	block(34, PIT_FLOOR, 5.5, 78, 7, 6.5, WALL)
	block(49, PIT_FLOOR, -1.5, 52, 0, 1.5, PLATFORM)    # pillars between the walls
	block(63, PIT_FLOOR, -1.5, 66, 1, 1.5, PLATFORM)
	ramp(Vector3(56, PIT_FLOOR, 10), Vector3(x1, 0, 10), 5.0)
	_updraft(Vector3(40, PIT_FLOOR, 0), 24.0)
	block(62, 0, -21, 66, 4, -16, BLOCK)                # sniper perch, north rim
	jump_link(Vector3(70, PIT_FLOOR, -10), Vector3(70, 0, -18.5))   # chargers leap in and out
	jump_link(Vector3(31, PIT_FLOOR, 10), Vector3(31, 0, 18.5))


## The west main street, the office block: rooms joined by 3 m
## doors and 1 m slide vents, a roof with a skylight over every room (drop through and
## slam), and an open atrium in the middle whose updraft carries you out. Doors from the
## plaza and both side streets, a vent from the west; crates up to the roof at two corners.
## Rooms: A | B | atrium | D, west to east; A, B and D split north / south.
func _offices() -> void:
	var h := OFFICE_H
	var x0 := OFFICES.position.x
	var x1 := OFFICES.end.x
	var z0 := OFFICES.position.y
	var z1 := OFFICES.end.y
	wall_x(z0 - 1, z0, x0 - 1, x1 + 1, h, [[-81, -77, 3.0], [-51, -47, 3.0]])   # north: A-north, atrium
	wall_x(z1, z1 + 1, x0 - 1, x1 + 1, h, [[-67, -63, 3.0], [-51, -47, 3.0]])   # south: B-south, atrium
	wall_z(x0 - 1, x0, z0, z1, h, [[-12, -9, 1.0]])                            # west: a vent into A-north
	wall_z(x1, x1 + 1, z0, z1, h, [[-11, -7, 3.0], [7, 11, 3.0]])              # east, the plaza: D-north, D-south
	wall_z(-70.5, -69.5, z0, z1, h, [[-12, -9, 3.0], [5, 8, 1.0]])             # A | B
	wall_z(-56.5, -55.5, z0, z1, h, [[-7, -4, 1.0], [9, 12, 3.0]])             # B | atrium
	wall_z(-42.5, -41.5, z0, z1, h, [[-11, -8, 3.0], [3, 6, 1.0]])             # atrium | D
	wall_x(-0.5, 0.5, x0, -56.5, h, [[-80, -77, 3.0], [-64, -61, 1.0]])         # A-north | A-south, B-north | B-south
	wall_x(-0.5, 0.5, -41.5, x1, h, [[-37, -34, 1.0]])                         # D-north | D-south
	var lights: Array = []
	for c: Vector2 in office_rooms():
		lights.append(Rect2(c.x - 2, c.y - 2, 4, 4))
	slab(Rect2(x0 - 1, z0 - 1, -55.5 - (x0 - 1), z1 - z0 + 2), h, h + 0.5, lights, PLATFORM)   # roof over A and B
	slab(Rect2(-42.5, z0 - 1, x1 + 1 + 42.5, z1 - z0 + 2), h, h + 0.5, lights, PLATFORM)        # roof over D
	_updraft(Vector3(-46, 0, 0), 18.0)              # the atrium's column
	block(x1 + 1, 0, -2, x1 + 4, 2.6, 2, BLOCK)       # crates up to the roof: plaza side...
	block(x0 - 5, 0, 8, x0 - 1, 2.6, 12, BLOCK)       # ...and the west end


## The middle of each room under a skylight (A-north, A-south, B-north, B-south, D-north, D-south).
static func office_rooms() -> Array[Vector2]:
	return [Vector2(-77, -8), Vector2(-77, 8), Vector2(-63, -8), Vector2(-63, 8), Vector2(-35, -8), Vector2(-35, 8)]


## Along the north wall, end to end: the long alley. Pillars stand
## on either side, never on the middle line, so chargers coming down it line up for the
## rail. Snipers on a balcony at the east end (ramp up); a perch to snipe back from at the
## west end (2.6, 5.2, 9 m: jump, jump, double jump).
func _alley() -> void:
	var xs := [-70.0, -56.0, -42.0, -28.0, 28.0, 42.0, 56.0]
	for i in xs.size():
		var z := ALLEY_Z - 1.6 if i % 2 == 0 else ALLEY_Z + 1.6
		block(xs[i] - 0.8, 0, z - 0.8, xs[i] + 0.8, 5, z + 0.8, BLOCK)
	block(83, 0, -88, 90, 5, -81, BLOCK)                              # east balcony
	ramp(Vector3(74, 0, ALLEY_Z), Vector3(83, 5, ALLEY_Z), 3.0)
	block(-80, 0, -88, -77, 2.6, -85, PLATFORM)                       # west perch
	block(-83, 0, -88, -80, 5.2, -85, PLATFORM)
	block(-90, 0, -88, -83, 9.0, -82, BLOCK)


## The water tower in the north street: 6.5 m of sheer sides, too tall to jump and grab
## (4.5 m at best). Blast-jump up (shotgun, look down and fire; from the crate beside it one
## blast does, from the street two) or grapple its edge. A view down the street on top.
func _water_tower() -> void:
	block(TOWER.x - 3, 0, TOWER.z - 3, TOWER.x + 3, TOWER_TOP, TOWER.z + 3, BLOCK)
	block(TOWER.x + 4.5, 0, TOWER.z - 1.5, TOWER.x + 7.5, 1.2, TOWER.z + 1.5, BLOCK)   # the crate to blast from


## Low cover (1.2 m: crouch behind it, hop over it) round the plaza and down the north and
## south streets, clear of the spawn's view, the updrafts and the sewer holes.
func _cover() -> void:
	for c: Array in [[-16, 17, -10, 18], [10, 17, 16, 18], [-16, -18, -10, -17], [10, -18, 16, -17],
			[-15, -31, -9, -30], [8, -38, 14, -37], [-12, -60, -6, -59], [6, -66, 12, -65],
			[-15, 31, -9, 32], [9, 36, 15, 37], [-8, 56, -2, 57]]:
		block(c[0], 0, c[1], c[2], 1.2, c[3], BLOCK)


# ---------------------------------------------------------------- set pieces

## The fixed fights, each built round a move (Lab > Game > Encounters > set_pieces):
##   tower    two shield brutes at the water tower's foot in the north street (slam them off
##            its top), a floater; the plaza stays calm: the boss doors are there
##   alley    four chargers in a line at the east end (rail them), snipers on the east
##            balcony, a mortar on the west perch, a hunter pack, a brute in the middle
##   offices  a charger in every room, a mortar on the roof's far west end
##   pit      chargers on the floor, a sniper on the rim
##   foundry  floaters over the lava, turrets on the frames and stacks (parry their shots)
##   odd      ten in strange places (odd_spots): the water tower's top, both cranes, the spiral
##            lookout, a swing beam, the spire's hidden room, the sewer, the hollow tower, a bridge, the sky
## Nothing within the Consultant's quiet zone, nothing that sees the spawn or a door's exit.
func set_pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(kind: String, p: Vector3, extra := {}) -> void:
		var d := {"kind": kind, "pos": p}
		d.merge(extra)
		out.append(d)
	add.call("brute", Vector3(-7, 0, -64))   # north street, round the water tower
	add.call("brute", Vector3(7, 0, -62))
	add.call("floater", Vector3(-12, 9, -66))
	for i in 4:
		add.call("charger", Vector3(62 + i * 3.0, 0, ALLEY_Z + (0.6 if i % 2 == 0 else -0.6)))
	add.call("sniper", Vector3(86.5, 5, ALLEY_Z - 1.5))
	add.call("sniper", Vector3(86.5, 5, ALLEY_Z + 1.5))
	add.call("mortar", Vector3(-86.5, 9, ALLEY_Z))
	add.call("hunters", Vector3(-50, 0, ALLEY_Z))
	add.call("brute", Vector3(0, 0, ALLEY_Z))
	for c: Vector2 in office_rooms():
		add.call("charger", Vector3(c.x - 2.5, 0, c.y + 3.0 * signf(c.y)))
	add.call("mortar", Vector3(-78, OFFICE_H + 0.5, 13))
	add.call("charger", Vector3(31, PIT_FLOOR, -10))
	add.call("charger", Vector3(72, PIT_FLOOR, 0))
	add.call("sniper", Vector3(64, 4, -18.5), {"range": 40.0})   # covers the dig, not the plaza
	add.call("floater", Vector3(63, 10, 30))   # over the wallrun wall
	add.call("floater", Vector3(63, 9, 74))
	add.call("floater", Vector3(74, 9, 63))
	add.call("turret", Vector3(74, 6, 74), {"range": 35.0})    # on a frame's top
	add.call("turret", Vector3(86, 1.5, 30), {"range": 35.0})   # on an ingot stack
	add.call("turret", Vector3(74, 12, 30), {"range": 35.0})    # on a frame's top, over the pit's end
	out.append_array(odd_spots())
	return out


## Set pieces in strange places: someone is always where you didn't expect. Each only
## notices you close by (range), so they're surprises when you get there, not snipers on
## the whole city.
func odd_spots() -> Array[Dictionary]:
	var ring4 := Vector3(36 * sin(PI / 8.0 + PI), 28.0, 36 * cos(PI / 8.0 + PI))   # a floating sky platform north of the spire
	var look := spiral_point(4)
	var out: Array[Dictionary] = []
	for o: Array in [
			["sniper", Vector3(0, TOWER_TOP, -72), 35.0],          # on top of the water tower
			["sniper", Vector3(63, 35.0, 71.5), 9.0],              # on the big crane's counterweight (wakes only up there: PIQUE's cab is near)
			["mortar", Vector3(34.5, 25.0, 41), 25.0],             # on the small crane's counterweight (short of ARGOSY's door)
			["mortar", Vector3(look.x, 38.0, look.z), 35.0],       # on the spiral's lookout, 38 m up
			["sniper", Vector3(41, 32.5, -41), 35.0],              # balanced on a swing beam in the anchors
			["brute", Vector3(4.5, 0, -4.5), 8.0],                 # in the spire's hidden room, by the model city
			["hunters", Vector3(-35, -6, 63), 12.0],               # down in the sewer tunnel (past the spawn's quiet zone)
			["floater", Vector3(74, 14, -74), 10.0],               # inside the hollow tower, in its updraft
			["brute", Vector3(0, BRIDGE_Y, -52), 20.0],            # blocking the north bridge, 15 m up
			["brute", ring4, 15.0]]:                               # on a floating platform in the sky
		out.append({"kind": o[0], "pos": o[1], "range": o[2], "odd": true})
	return out


# ---------------------------------------------------------------- where enemies go

## Every roof gets a jump link from the street, on a side without balconies (an arc over
## them could clip one) whose street spot is open sky: nothing above it up to the roof.
func _make_links() -> void:
	for w: Array in _link_wants:
		var c: Vector3 = w[0]
		var half: float = w[1]
		var solid: float = w[2]
		var face: Vector3 = w[3]
		var side := Vector3(face.z, 0, -face.x)
		for dir: Vector3 in [side, -side, -face]:
			var street := c + dir * (half + 2.5)
			if _open_above(street, solid + 3.0):
				jump_link(street, c + dir * (half - 2.0) + Vector3.UP * solid)
				break


## Nothing solid over point p (within a body's width) up to height `top`.
func _open_above(p: Vector3, top: float) -> bool:
	for part: Dictionary in parts:
		var xf: Transform3D = part["xf"]
		if not xf.basis.is_equal_approx(Basis()):
			continue
		var s: Vector3 = part["size"]
		var lo := xf.origin - s * 0.5
		var hi := xf.origin + s * 0.5
		if hi.y > p.y + 0.5 and lo.y < top and p.x > lo.x - 0.8 and p.x < hi.x + 0.8 and p.z > lo.z - 0.8 and p.z < hi.z + 0.8:
			return false
	return true


## Street spots mid-block (not at the crossings, where the updrafts are) and on the main
## streets; sky spots over the crossings and the main streets.
func _street_and_sky_spots() -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for a: float in [41.0, 63.0]:
				for b: float in [30.0, 52.0, 74.0]:
					_spot(Vector3(sx * a, 0, sz * b), "ground")
					_spot(Vector3(sx * b, 0, sz * a), "ground")
			_spot(Vector3(sx * 14, 0, sz * 14), "ground")
			_spot(Vector3(sx * 41, 20, sz * 41), "air")
			_spot(Vector3(sx * 63, 30, sz * 41), "air")
			_spot(Vector3(sx * 41, 30, sz * 63), "air")
	for p: Vector3 in [Vector3(0, 0, -30), Vector3(0, 0, -62), Vector3(0, 0, 30)]:
		_spot(p, "ground")
	for p: Vector3 in [Vector3(0, 18, -35), Vector3(0, 18, 35), Vector3(35, 18, 0), Vector3(-35, 18, 0)]:
		_spot(p, "air")


## Spots in the districts: the pit's floor and its perch, the office
## rooms and roof, the alley and its two ends.
func _district_spots() -> void:
	var f := PIT_FLOOR
	for p: Vector3 in [Vector3(31, f, -10), Vector3(31, f, 10), Vector3(45, f, 0), Vector3(58, f, 0), Vector3(72, f, 0), Vector3(45, f, 10), Vector3(72, f, -10)]:
		_spot(p, "ground")
	_spot(Vector3(64, 4, -18.5), "roof")
	for c: Vector2 in office_rooms():
		_spot(Vector3(c.x + 2.5, 0, c.y - 4.0 * signf(c.y)), "ground")   # beside the skylight, not under it
	_spot(Vector3(-49, 0, -12), "ground")
	_spot(Vector3(-49, 0, 12), "ground")
	for p: Vector3 in [Vector3(-63, OFFICE_H + 0.5, -13), Vector3(-35, OFFICE_H + 0.5, 13), Vector3(-77, OFFICE_H + 0.5, 0)]:
		_spot(p, "roof")
	for x: float in [-65.0, -35.0, 0.0, 35.0, 65.0]:
		_spot(Vector3(x, 0, ALLEY_Z), "ground")
	_spot(Vector3(86.5, 5, ALLEY_Z), "roof")
	_spot(Vector3(-86.5, 9, ALLEY_Z), "roof")


## Drop spots nobody can stand in: on or by a door, in the lava (walkers), or inside
## something solid (a crane mast, a wall).
func _drop_bad_spots() -> void:
	var doors: Array = door_spots().values().map(func(s: Array) -> Vector3: return s[0])
	doors.append_array(reserved_spots().map(func(s: Array) -> Vector3: return s[0]))
	spawn_points.assign(spawn_points.filter(func(sp: Dictionary) -> bool:
		var p: Vector3 = sp["pos"]
		if not doors.all(func(d: Vector3) -> bool: return d.distance_to(p) > 5.0):
			return false
		if sp["slot"] == "ground" and in_lava(p):
			return false
		return not inside_solid(p + Vector3.UP * 1.0, 0.6 if sp["slot"] != "air" else 1.5)))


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


func _spot(p: Vector3, slot: String) -> void:
	spawn_points.append({"pos": p, "slot": slot, "district": district_of(p)})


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


# ---------------------------------------------------------------- building kit

## A building on lot (cx, cz), half-width `half`: solid up to CITY_TOP, then an open steel
## frame up to h. Balconies every STORY metres up one face (the one facing the nearest
## main street, or `face`) so it can always be climbed.
func tower(cx: float, cz: float, half: float, h: float, mat: Material, face := Vector3.ZERO) -> void:
	var solid := minf(h, CITY_TOP)
	block(cx - half, 0, cz - half, cx + half, solid, cz + half, mat)
	if face == Vector3.ZERO:
		face = Vector3(-signf(cx), 0, 0) if absf(cx) <= absf(cz) else Vector3(0, 0, -signf(cz))
	balconies(cx, cz, half, solid, face)
	if h > solid:
		frame(cx, cz, half, solid, h)
	elif solid >= 3.0:   # a plain roof: enemies can stand on it, and jump up to it
		_spot(Vector3(cx, solid, cz), "roof")
		_link_wants.append([Vector3(cx, 0, cz), half, solid, face])


## Balconies up one face: 3 m wide, 1.5 m deep, every STORY m, stepping side to side so
## the one above is never over your head.
func balconies(cx: float, cz: float, half: float, h: float, face: Vector3) -> void:
	var y := STORY
	var k := 0
	var side := Vector3(face.z, 0, -face.x)
	while y < h - 0.5:
		var mid := Vector3(cx, 0, cz) + face * (half + 0.75) + side * (1.75 if k % 2 == 0 else -1.75)
		var ext := (face.abs() * 0.75 + side.abs() * 1.5)
		block(mid.x - ext.x, y - 0.4, mid.z - ext.z, mid.x + ext.x, y, mid.z + ext.z, PLATFORM)
		y += STORY
		k += 1


## An open steel frame on lot (cx, cz) from y0 to y1: four corner posts and floors every
## STORY m, each covering half the frame (north, then south) so you climb up in a zigzag;
## the top floor is whole.
func frame(cx: float, cz: float, half: float, y0: float, y1: float) -> void:
	var p := half - 0.5
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		block(cx + s.x * p - 0.5, y0, cz + s.y * p - 0.5, cx + s.x * p + 0.5, y1, cz + s.y * p + 0.5, steel_mat)
	var f := half - 1.0
	var y := y0 + STORY
	var k := 0
	while y <= y1 + 0.01:
		var z0 := cz - f
		var z1 := cz + f
		if y < y1 - 0.01:
			if k % 2 == 0:
				z1 = cz
			else:
				z0 = cz
		block(cx - f, y - 0.4, z0, cx + f, y, z1, steel_mat)
		y += STORY
		k += 1
	_spot(Vector3(cx, y1, cz), "roof")   # the whole top floor


## A crane: a hook-coloured mast with steps round it every STORY m, a steel cab platform at
## `top`, a jib reaching `jib` m along `dir` and a counter-jib with its weight behind.
func crane(cx: float, cz: float, top: float, dir: Vector3, jib: float, counter: float) -> void:
	block(cx - 1, 0, cz - 1, cx + 1, top + 5, cz + 1, hook_mat)
	hook_points.append(Vector3(cx, top + 5, cz))
	var sides := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
	var y := STORY
	var k := 0
	while y < top - 0.5:
		var s: Vector3 = sides[k % 4]
		var a := Vector3(cx, 0, cz) + s * 1.0 + Vector3(s.z, 0, -s.x) * 1.0
		var b := Vector3(cx, 0, cz) + s * 5.0 - Vector3(s.z, 0, -s.x) * 1.0
		block(minf(a.x, b.x), y - 0.4, minf(a.z, b.z), maxf(a.x, b.x), y, maxf(a.z, b.z), hook_mat)
		y += STORY
		k += 1
	block(cx - 4, top - 0.4, cz - 4, cx + 4, top, cz + 4, steel_mat)
	var arm_y := top + 5.5
	beam(Vector3(cx, arm_y, cz) - dir * 1.0, Vector3(cx, arm_y, cz) + dir * jib, 1.0, steel_mat)
	beam(Vector3(cx, arm_y, cz) - dir * 1.0, Vector3(cx, arm_y, cz) - dir * counter, 1.0, steel_mat)
	var w := Vector3(cx, arm_y - 2.0, cz) - dir * (counter - 1.5)
	block(w.x - 1.5, w.y - 1.5, w.z - 1.5, w.x + 1.5, w.y + 1.5, w.z + 1.5, BLOCK)


## A floating hook cube (purple: made for the grapple).
func anchor(c: Vector3, half := 1.0) -> void:
	block(c.x - half, c.y - half, c.z - half, c.x + half, c.y + half, c.z + half, hook_mat)
	hook_points.append(c)


func _updraft(base: Vector3, height: float, radius := 1.8) -> void:
	var u := Updraft.new()
	u.height = height
	u.radius = radius
	add_child(u)
	u.position = base
	updrafts.append(u)


# ---------------------------------------------------------------- doors

## Where the boss doors stand, easy to find (playtest: a friend spent ~8 min hunting GLOOP's
## old canyon ledge): the four tutorial bosses in the plaza's corners at street level, each
## facing the spire, on its district's side, in sight down all four main streets (and
## straight ahead from the spawn). DROMO and PIQUE on landmarks you see from anywhere.
func door_spots() -> Dictionary:
	return {
		"bonk": _plaza_door(19, 19),      # SE corner, the spawn's side
		"spindl": _plaza_door(19, -19),   # NE
		"molto": _plaza_door(-19, -19),   # NW
		"gloop": _plaza_door(-19, 19),    # SW
		"pique": [Vector3(59.4, 30, 63), PI * 0.5, 1.8],   # crane cab, SE
		"dromo": [Vector3(0, 40, -2.5), 0.0, 2.5],         # the spire's crown
		"murmur": [Vector3(0, 62, -5), 0.0, 2.5],      # the sky island: the highest place in the city
		"argosy": _sky_door(1),                        # a sky stepping stone (31 m), out over the east side
		"shrike": [Vector3(0, -6, 71.5), PI, 3.0],    # the sewer side room: the hunter waits in the dark
	}


## A door on sky stepping stone i (see _sky), at its outer edge, facing the spire.
func _sky_door(i: int) -> Array:
	var a := PI / 8.0 + i * PI / 4.0
	var c := Vector3(37.5 * sin(a), 28.0 + 3.0 * (i % 2), 37.5 * cos(a))
	return [c, atan2(-c.x, -c.z), 2.0]


## A door in a plaza corner, at street level, facing the spire.
func _plaza_door(x: float, z: float) -> Array:
	return [Vector3(x, 0, z), atan2(-x, -z), 3.0]


func reserved_spots() -> Array:
	return [
		[Vector3(74, 0, -78.5), 0.0],        # inside the hollow tower
		[Vector3(0, 0, -6.7), 0.0],          # the room in the spire's base
	]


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
	# The lava, as thin orange slabs (it isn't part of the boxes).
	var lava_look := StandardMaterial3D.new()
	lava_look.albedo_color = Color(1.0, 0.4, 0.08)
	lava_look.emission_enabled = true
	lava_look.emission = Color(1.0, 0.35, 0.05)
	var lava_tool := SurfaceTool.new()
	lava_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pool in lava_pools:
		for r in pool.rects:
			var bm := BoxMesh.new()
			bm.size = Vector3(r.size.x, 0.4, r.size.y)
			lava_tool.append_from(bm, 0, at * Transform3D(Basis(), Vector3(r.get_center().x, pool.top + 0.2, r.get_center().y)))
	looks[lava_look] = lava_look
	tools[lava_look] = lava_tool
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
