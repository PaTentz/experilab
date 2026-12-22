class_name ParkGrounds
extends Node3D
## The leprechaun park as a place: scenes/levels/vertigo/park.tscn, placed in VERTIGO (open it in the
## editor and change anything). In it: the lawn, its walls and hedges, the paths, the statue
## (a man on a horse), the fountain, the red-roofed bandstand, the pond, the hill, the swings,
## benches, picnics, picket fences, trees, lamps, flowers and grass, the rainbow, the "times
## caught" sign at the gate, the Spots (ParkSpot: where the leprechauns spend their time), and
## the leprechauns themselves (LeprechaunPark).
## Its pieces become VERTIGO's geometry like the city's (in the navmesh too).
##
## This script: the park's shape for the leprechauns (inside? on the ground? out of the
## pond?), read from the placed Ground/Lawn (its first hole is the pond) and the Hill, so
## moving those, or the whole park, moves what the leprechauns know (the ground stays at
## height 0); the swings, the benches and the sign's number, for LeprechaunPark; and the ducks
## and pigeons.

const POND_WATER_Y := -0.25

var area: Rect2                        ## the lawn (x, z): inside its walls
var middle: Vector3                    ## the middle of the lawn (the statue)
var pond: Rect2
var hill: Vector3                      ## the middle of its bottom
var hill_r: float                      ## how wide its bottom is
var hill_h: float

var benches: Array = []                ## [{pos, yaw, f}] (seat middle on the ground, yaw, facing)
var swings: Array = []                 ## [{pivot: Node3D, seat: Node3D, lep}]
var sign_count: Label3D                ## the number on the "times caught" sign

var _ducks: Array = []
var _pigeons: Array = []
var _t := 0.0


func _ready() -> void:
	read_shape()


## The lawn, pond and hill from the placed pieces (before the level takes them in).
func read_shape() -> void:
	var lawn := $Ground/Lawn as SlabPiece
	var p := lawn.global_position
	area = Rect2(p.x - lawn.size.x * 0.5, p.z - lawn.size.z * 0.5, lawn.size.x, lawn.size.z)
	middle = Vector3(p.x, 0, p.z)
	var hole := lawn.holes[0]
	pond = Rect2(p.x + hole.position.x, p.z + hole.position.y, hole.size.x, hole.size.y)
	var ball := $Hill as BallPiece
	hill = ball.global_position
	hill_r = ball.base_radius()
	hill_h = minf(ball.height, ball.radius * 2.0)


## Find its living parts (LeprechaunPark, once the level has taken the pieces in).
func build() -> void:
	for n: Node in get_tree().get_nodes_in_group("swings"):
		if is_ancestor_of(n):
			swings.append({"pivot": n, "seat": n.get_node("Seat"), "lep": null})
	for n: Node in get_tree().get_nodes_in_group("benches"):
		if is_ancestor_of(n):
			var b := n as Node3D
			var f := -b.global_basis.z
			benches.append({"pos": b.global_position, "yaw": atan2(-f.x, -f.z), "f": f})
	for n: Node in get_tree().get_nodes_in_group("park_count"):
		if is_ancestor_of(n):
			sign_count = n
	_birds()


func show_count(n: int) -> void:
	if sign_count != null:
		sign_count.text = str(n)


# ---------------------------------------------------------------- the park's shape

func _physics_process(delta: float) -> void:
	_t += delta
	_tick_birds(delta)


func inside(p: Vector3) -> bool:
	return area.has_point(Vector2(p.x, p.z))


## Ground height at a point (the hill bulges; everywhere else 0).
func ground_y(x: float, z: float) -> float:
	var d := Vector2(x - hill.x, z - hill.z).length()
	if d >= hill_r:
		return hill.y
	var r := (hill_r * hill_r + hill_h * hill_h) / (2.0 * hill_h)
	return hill.y + sqrt(r * r - d * d) - (r - hill_h)


## A point inside the park, on dry land (out of the pond: pushed to its nearest side).
func clamp_in(p: Vector3) -> Vector3:
	var q := Vector3(clampf(p.x, area.position.x + 1.8, area.end.x - 1.8), p.y, clampf(p.z, area.position.y + 1.8, area.end.y - 1.8))
	var wet := pond.grow(1.0)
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
	return p.y < -0.3 and pond.grow(0.2).has_point(Vector2(p.x, p.z))


## Where followers wait when you've left the park: spread along the inside of the arch.
func gate_point(slot: int) -> Vector3:
	return Vector3(middle.x - 7.0 + float(slot % 8) * 2.0, 0, area.position.y + 2.2 + float(slot / 8) * 1.2)


# ---------------------------------------------------------------- ducks and pigeons

func _birds() -> void:
	var white := _plain(Color(0.97, 0.97, 0.95))
	var brown := _plain(Color(0.55, 0.4, 0.25))
	var green_head := _plain(Color(0.1, 0.45, 0.25), 0.4)
	var beak := _plain(Color(1.0, 0.6, 0.1))
	for i in 4:
		var d := Node3D.new()
		d.name = "Duck%d" % (i + 1)
		add_child(d)
		var body_m := white if i % 2 == 0 else brown
		_mesh_at(d, _sphere(1.0), Vector3(0, 0.08, 0), body_m).scale = Vector3(0.16, 0.1, 0.24)
		_mesh_at(d, _sphere(1.0), Vector3(0, 0.22, -0.16), white if i % 2 == 0 else green_head).scale = Vector3.ONE * 0.08
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.025, 0.08)
		_mesh_at(d, bm, Vector3(0, 0.21, -0.26), beak)
		d.global_position = Vector3(pond.position.x + 3 + i * 3.5, POND_WATER_Y, pond.position.y + 4 + (i % 2) * 6)
		_ducks.append({"node": d, "to": d.global_position, "t": 0.0})
	var grey := _plain(Color(0.55, 0.57, 0.62))
	for i in 7:
		var b := Node3D.new()
		b.name = "Pigeon%d" % (i + 1)
		add_child(b)
		_mesh_at(b, _sphere(1.0), Vector3(0, 0.07, 0), grey).scale = Vector3(0.07, 0.07, 0.11)
		_mesh_at(b, _sphere(1.0), Vector3(0, 0.14, -0.08), _plain(Color(0.35, 0.45, 0.5))).scale = Vector3.ONE * 0.045
		var a := TAU * i / 7.0 + 0.3
		var home_p := middle + Vector3(sin(a), 0, cos(a)) * (7.6 + (i % 3) * 0.4)
		b.global_position = home_p
		_pigeons.append({"node": b, "home": home_p, "fly": 0.0, "peck": randf() * 3.0})


func _tick_birds(delta: float) -> void:
	for d: Dictionary in _ducks:
		var n: Node3D = d["node"]
		d["t"] = float(d["t"]) - delta
		if float(d["t"]) <= 0.0:
			d["t"] = randf_range(4.0, 9.0)
			d["to"] = Vector3(randf_range(pond.position.x + 1.2, pond.end.x - 1.2), POND_WATER_Y, randf_range(pond.position.y + 1.2, pond.end.y - 1.2))
		var to: Vector3 = d["to"] - n.global_position
		to.y = 0.0
		if to.length() > 0.2:
			n.global_position += to.normalized() * 0.5 * delta
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-2.0 * delta))
		n.global_position.y = POND_WATER_Y + sin(_t * 2.0 + n.global_position.x) * 0.015
	var runners: Array[Vector3] = []   # anyone running past (faster than 5 m/s) flushes them
	for pl: Player in Players.all():
		if Vector2(pl.velocity.x, pl.velocity.z).length() > 5.0:
			runners.append(pl.global_position)
	for p: Dictionary in _pigeons:
		var n: Node3D = p["node"]
		var home_p: Vector3 = p["home"]
		if float(p["fly"]) > 0.0:   # flushed: up into the trees, back after a while
			p["fly"] = float(p["fly"]) - delta
			var up := home_p + Vector3(0, 9.0, 0) + (home_p - middle).normalized() * 6.0
			n.global_position = n.global_position.lerp(up if float(p["fly"]) > 2.0 else home_p, 1.0 - exp(-1.5 * delta))
			continue
		if runners.any(func(r: Vector3) -> bool: return r.distance_to(n.global_position) < 4.0):
			p["fly"] = randf_range(8.0, 12.0)
			continue
		p["peck"] = float(p["peck"]) - delta
		if float(p["peck"]) <= 0.0:
			p["peck"] = randf_range(0.6, 2.5)
			n.rotation.y = randf() * TAU
		n.rotation.x = 0.5 if fmod(float(p["peck"]), 0.6) < 0.12 else 0.0


# ---------------------------------------------------------------- little builders

func _mesh_at(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = at
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _plain(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
