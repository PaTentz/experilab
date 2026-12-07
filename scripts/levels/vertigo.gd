class_name VertigoLevel
extends HubLevel
## VERTIGO: a tall city to roam, the same size across as CIRCUIT (180 x 176 m), ~60 m of
## sky. The higher you go, the stranger it gets, everywhere on the map:
##   0 - 15 m   CITY        streets, solid buildings, balconies to climb, bridges at 15 m
##   15 - 28 m  SCAFFOLDING orange steel frames and cranes rising out of the rooftops
##   28 m +     SKY         pale floating platforms and purple hook anchors in open air
## The four corners each test one way of getting around:
##   NE  ANCHORS   slim towers, steel tops, swing bars and hook cubes high up
##   NW  UPDRAFTS  low terraces, air columns in the streets, a floating spiral
##   SW  CANYONS   tall blocks with narrow streets: roof-hop and wallrun
##   SE  SCAFFOLD  open steel frames to climb inside, two cranes
## The centre is a plaza with the spire (ledges spiral to the top). Hidden: a room inside
## the spire's base, a sewer, a hollow tower, an island in the sky. Four sealed doors wait
## there for bosses that don't exist yet.
## By the spawn: the Real Estate Consultant, in his booth (the first NPC; see Consultant).
## Rules: no fall damage, an updraft never far away (never stranded), at least two ways up
## every climb. Heights follow the player: jump + grab 3.2 m, double jump + grab 4.5 m.

const CITY_TOP := 15.0     ## buildings are solid up to here; steel frames above
const STORY := 3.0         ## balconies and steel floors are this far apart (jump + grab)
const BRIDGE_Y := 15.0
## Holes in the street down into the sewer (x, z, width, depth; all in one row, z 61-65). The first two are dark drops
## in, the last two have an updraft that carries you back out.
const SEWER_HOLES := [Rect2(-43, 61, 4, 4), Rect2(39, 61, 4, 4), Rect2(-14, 61, 4, 4), Rect2(10, 61, 4, 4)]

var sky_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var updrafts: Array[Updraft] = []
## Where enemies may appear (the encounter director picks): {pos, slot, district}. Slots:
## "ground" (street), "roof" (a rooftop or frame top), "air" (open sky, for floaters).
var spawn_points: Array[Dictionary] = []
var encounters: Encounters
var _link_wants: Array = []          ## buildings to give a jump link once everything is built

## Time spent per height band this visit, for the run recordings (see _physics_process).
var layer_time := {"street": 0.0, "city": 0.0, "scaffold": 0.0, "sky": 0.0, "air": 0.0}
var _layer_log_t := 0.0
var _player: Node3D


func _ready() -> void:
	spawn = Vector3(0, 0.1, 82)   # south end of the main street, facing the spire (north)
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
	encounters = Encounters.new()
	encounters.name = "Encounters"
	encounters.points = spawn_points
	add_child(encounters)


# ---------------------------------------------------------------- layout

func _build() -> void:
	wants_nav = true   # enemies walk round buildings and jump links up to the roofs
	_ground()
	for w: Array in [[-91, -89, 91, -88], [-91, 88, 91, 89], [-91, -88, -90, 88], [90, -88, 91, 88]]:
		block(w[0], 0, w[1], w[2], 70, w[3], WALL)   # outer walls: taller than anything to climb
	_bridges()
	_northeast()
	_northwest()
	_southwest()
	_southeast()
	_spire()
	_sky()
	_sewer()
	_hollow_tower()
	# Recovery columns in the four main streets, next to the bridges.
	_updraft(Vector3(0, 0, -46), 18.0)
	_updraft(Vector3(0, 0, 46), 18.0)
	_updraft(Vector3(46, 0, 0), 18.0)
	_updraft(Vector3(-46, 0, 0), 18.0)
	# BONK: a street kiosk by the spawn.
	block(-22, 0, 66, -16, 4, 74, BLOCK)
	_make_links()
	_street_and_sky_spots()


## The Real Estate Consultant's booth: across the street from BONK's kiosk, facing the
## street (west), the first thing you see from the spawn. No enemy appears near it.
func _consultant() -> void:
	var c := Consultant.new()
	c.name = "Consultant"
	c.position = Vector3(18, 0, 72)
	c.rotation.y = PI * 0.5
	add_child(c)


## The street (top y = 0), with the sewer holes left open (they all share one z band).
func _ground() -> void:
	var z0: float = SEWER_HOLES[0].position.y
	var z1: float = SEWER_HOLES[0].end.y
	block(-90, -1, -88, 90, 0, z0, FLOOR)
	block(-90, -1, z1, 90, 0, 88, FLOOR)
	var holes := SEWER_HOLES.duplicate()
	holes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	var x := -90.0
	for h: Rect2 in holes:
		block(x, -1, z0, h.position.x, 0, z1, FLOOR)
		x = h.end.x
	block(x, -1, z0, 90, 0, z1, FLOOR)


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
	# column up to the next one. MOLTO's door is on the top one.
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
	tower(-30, 74, 8.0, 15, WALL, Vector3.BACK)   # balconies away from BONK's kiosk
	tower(-30, 52, 8.0, BRIDGE_Y, WALL, Vector3.LEFT)   # its balconies face GLOOP's ledge
	for b: Array in [[Vector3(-38, 10, 41), Vector3(-66, 10, 41)], [Vector3(-41, 10, 22), Vector3(-41, 10, 82)],
			[Vector3(-63, 10, 22), Vector3(-63, 10, 82)], [Vector3(-38, 10, 63), Vector3(-82, 10, 63)]]:
		beam(b[0], b[1], 0.6)
	block(-44, 5.6, 48, -41, 6, 56, PLATFORM)   # GLOOP's ledge, across the street from a balcony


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


## Under the south street: a tunnel between two dark holes, a side room with a sealed door,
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
	for p: Vector3 in [Vector3(0, 0, -30), Vector3(0, 0, -62), Vector3(30, 0, 0), Vector3(62, 0, 0), Vector3(-30, 0, 0), Vector3(-62, 0, 0), Vector3(0, 0, 30)]:
		_spot(p, "ground")
	for p: Vector3 in [Vector3(0, 18, -35), Vector3(0, 18, 35), Vector3(35, 18, 0), Vector3(-35, 18, 0)]:
		_spot(p, "air")
	# Not on a door (or a sealed one).
	var doors: Array = door_spots().values().map(func(s: Array) -> Vector3: return s[0])
	doors.append_array(reserved_spots().map(func(s: Array) -> Vector3: return s[0]))
	spawn_points.assign(spawn_points.filter(func(sp: Dictionary) -> bool:
		return doors.all(func(d: Vector3) -> bool: return d.distance_to(sp["pos"]) > 5.0)))


func _spot(p: Vector3, slot: String) -> void:
	spawn_points.append({"pos": p, "slot": slot, "district": district_of(p)})


## Which part of the map a point is in: ne / nw / sw / se, or "plaza" (the main streets
## and the middle).
static func district_of(p: Vector3) -> String:
	if absf(p.x) < 22.0 or absf(p.z) < 22.0:
		return "plaza"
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

func door_spots() -> Dictionary:
	var top := spiral_point(4)
	return {
		"bonk": [Vector3(-15.8, 0, 70), PI * 0.5, 3.0],    # street kiosk by the spawn
		"gloop": [Vector3(-43.6, 6, 52), PI * 0.5, 1.8],   # canyon ledge, SW
		"spindl": [Vector3(74, 30, -52), -PI * 0.5, 2.5],  # top of the tallest NE tower
		"molto": [Vector3(top.x, 38, top.z - 2.5), 0.0, 2.5],   # top of the NW spiral
		"pique": [Vector3(59.4, 30, 63), PI * 0.5, 1.8],   # crane cab, SE
		"dromo": [Vector3(0, 40, -2.5), 0.0, 2.5],         # the spire's crown
	}


func reserved_spots() -> Array:
	return [
		[Vector3(0, -6, 71.5), PI],          # sewer side room
		[Vector3(74, 0, -78.5), 0.0],        # inside the hollow tower
		[Vector3(0, 62, -5), 0.0],           # the sky island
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
			m.albedo_color = (mat as StandardMaterial3D).albedo_color if mat is StandardMaterial3D else Color(0.78, 0.8, 0.86)
			looks[mat] = m
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		if not shapes.has(size):
			var bm := BoxMesh.new()
			bm.size = size
			shapes[size] = bm
		(tools[mat] as SurfaceTool).append_from(shapes[size], 0, at * (p["xf"] as Transform3D))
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
		_player = get_tree().get_first_node_in_group("player") as Node3D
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
