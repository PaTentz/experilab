class_name ParkLook
extends Node3D
## How the leprechaun park looks (Look.new_park; off: the plain pieces it is placed with). What stands where is still the park's scene: move a tree, a bench or a fence there and
## what you see of it here moves along. Under ParkGrounds, which makes it:
##   take_in()  before the level takes its pieces: they stay solid but aren't drawn, and what stood where is noted
##   build()    the level is there: the new things (assets/models/park/, carved by tools/park/)
##   grass      ParkGrass, a few squares at a time over the first seconds
##   wind       ParkWind moves all that grows
## The people have looks of their own: WildMan, ConsultantBody.

const PAINT := preload("res://assets/materials/park/park.tres")
const TREES := {"tree": Vector2(3.0086, 2.514), "tree2": Vector2(3.35, 2.48), "tree3": Vector2(3.70, 2.42), "tree4": Vector2(4.10, 2.28), "tree5": Vector2(4.40, 2.02)}   ## each one's trunk and crown, as it was made
const NEAR := 23.0   ## (metres) from here on a third of the leaves: the shader makes the others small before that
const FAR := 42.0    ## from here an eighth
const FACES := 8     ## the bandstand and the fountain: eight times the same side

var models: ModelPack
var grass := ParkGrass.new()
var wind := ParkWind.new()

var _things := []   # [which model, where, how long its strokes are in the comic]
var _fences := []   # [where, how long, how far apart its boards]
var _rims := []     # the pond's edge: [where, how big]
var _trees := []    # [where, how high its trunk, how big its crown]
var _hedges := []   # [where, how big]
var _bandstand := Vector3.ZERO
static var _skins := {}


func _init() -> void:
	name = "NewLook"
	top_level = true   # (its places are the world's)


## The material of everything here. size: how long a stroke of the comic's sheet is on it. grows: how much the wind moves it. somebody: it's one of the people.
static func skin(size: float, grows := 0.0, somebody := false) -> ShaderMaterial:
	var k := Vector3(size, grows, 1.0 if somebody else 0.0)
	if not _skins.has(k):
		var m := PAINT.duplicate() as ShaderMaterial
		m.set_shader_parameter(&"size", size)
		m.set_shader_parameter(&"grows", grows)
		m.set_shader_parameter(&"somebody", somebody)
		_skins[k] = m
	return _skins[k]


# ---------------------------------------------------------------- what was placed

## Before the level takes the park's pieces in (it draws them all in one go).
func take_in(grounds: ParkGrounds) -> void:
	grass.lawn = grounds.area.grow(-0.4)
	grass.pond = grounds.pond.grow(0.8) if grounds.pond.has_area() else Rect2()
	for n: Node in grounds.find_children("*", "", true, false):
		if n is Scatter:   # (the green cones and the ball flowers)
			if n.kind == Scatter.Kind.FLOWERS:
				grass.flowers.append_array(n.points())
		elif n is Piece:
			_take(n, String(n.name), String(n.get_parent().name), String(n.get_parent().get_parent().name))
		elif n is MeshInstance3D and n.name == "Blanket":
			n.visible = false
			grass.paths.append(ParkGrass.Patch.new(n.global_transform, Vector2(1.52, 1.22)))   # (no grass through it)
			_things.append(["blanket", Transform3D(n.global_basis, n.global_position * Vector3(1, 0, 1)), 2.5])


func _take(n: Piece, called: String, under: String, above: String) -> void:
	var at := n.global_transform
	match under:
		"Paths":
			if called == "StatueRing":
				n.position.y -= 0.001   # (a hair higher than the paths, its side shows through as a row of dots)
				grass.ring_middle = at.origin
				grass.ring.y = (n as CylinderPiece).radius
			elif called == "StatueLawn":
				grass.ring.x = (n as CylinderPiece).radius
			else:
				grass.paths.append(ParkGrass.Patch.new(at, Vector2(n.size.x, n.size.z) * 0.5))
		"Hedges":
			grass.hedges.append(ParkGrass.Patch.new(at, Vector2(n.size.x, n.size.z) * 0.5))
			_hedges.append([at.origin, n.size])
			n.drawn = false
		"Trees":
			var t := n as TreePiece
			grass.trees.append(Vector3(at.origin.x, t.trunk_radius, at.origin.z))
			_trees.append([at.origin, t.trunk_height, t.crown])
			n.drawn = false
		"Statue", "Bronze":
			if called == "Plinth":
				_things.append(["plinth", at, 6.0])
				_things.append(["statue", at.translated(Vector3.UP * 1.6), 5.0])
			n.drawn = false
		"Fountain":
			if called == "Basin":
				_things.append(["column", at, 6.0])
				for i in FACES:
					_things.append(["rim", at * _face(i), 6.0])
			n.drawn = called.ends_with("Water")
		"Gazebo":
			if called == "Floor":
				_bandstand = at.origin
				_things.append(["finial", Transform3D(Basis(), _bandstand), 3.0])
				for i in FACES:
					_things.append(["gazebo", Transform3D(Basis(), _bandstand) * _face(i), 6.0])
			elif called.begins_with("Rail") and not called.begins_with("RailSolid"):
				_things.append(["railing", Transform3D(Basis(), _bandstand) * _face(int(called.trim_prefix("Rail")) + 0.5), 4.0])
			n.drawn = false
		"Swings":
			if called == "Bar":
				_things.append(["frame", Transform3D(at.basis, at.origin * Vector3(1, 0, 1)), 3.5])
			n.drawn = false
		"Pond":
			if called.begins_with("Rim"):
				_rims.append([at.origin, n.size])
				n.drawn = false
			elif called.begins_with("LilyPad"):
				var i := int(called.trim_prefix("LilyPad"))
				_things.append(["lily%d" % (i % 2), Transform3D(Basis(Vector3.UP, i * 1.9), at.origin + Vector3.UP * 0.012), 3.0])
				n.drawn = false
		"Sign":
			if called == "Board":
				_things.append(["sign", (n.get_parent() as Node3D).global_transform, 2.5])
			n.drawn = false
		"Fences":
			_fences.append([at, (n as FencePiece).length, (n as FencePiece).spacing])
			n.drawn = false
	if n is HillPiece:
		grass.hills.append((n as HillPiece).land())
	elif n is RockPiece and (n as RockPiece).model != null:
		var wide := (n as RockPiece).model.get_aabb().size * (n as RockPiece).size * 0.5
		grass.rocks.append(ParkGrass.Patch.new(at, Vector2(wide.x, wide.z)))
	match above:
		"Benches":
			if n.get_index() == 0:
				_things.append(["bench", (n.get_parent() as Node3D).global_transform, 3.0])
			n.drawn = false
		"Lamps":
			if called == "Post":
				_things.append(["lamp", (n.get_parent() as Node3D).global_transform, 3.0])
			n.drawn = called == "Glass"
		"Picnics":
			if called == "Basket":
				_things.append(["basket", at.translated(Vector3.UP * 0.03), 1.5])
				n.drawn = false


static func _face(i: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TAU * i / FACES), Vector3.ZERO)


# ---------------------------------------------------------------- what you see

## The level has taken its pieces in: the new things in their places.
func build(grounds: ParkGrounds) -> void:
	for t: Array in _things:
		_one(self, t[0], t[2]).global_transform = t[1]
	_build_fences()
	_plant_trees()
	_plant_hedges()
	var spray := grounds.find_child("Spray", true, false) as CPUParticles3D   # (the fountain's water: drops, not balls)
	if spray != null:
		var drop := SphereMesh.new()
		drop.radius = 0.022
		drop.height = 0.12
		drop.radial_segments = 6
		drop.rings = 3
		spray.mesh = drop
		spray.amount = 260
		spray.particle_flag_align_y = true
	for s: Dictionary in grounds.swings:
		for part: Node in s["pivot"].get_children():
			if part is MeshInstance3D:
				part.mesh = null   # (its Seat stays: whoever swings sits there)
		_one(s["pivot"], "swing", 3.0)
	wind.moves.append_array([ParkGrass.PAINT, skin(7.0, 1.0), skin(7.0, 0.4)])
	add_child(wind)
	grass.space = grounds.get_world_3d().direct_space_state
	for l: Node in grounds.find_children("*", "Leprechaun", true, false):
		grass.walkers.append((l as Leprechaun).get_rid())
	add_child(grass)
	grass.sow()


## A duck or a pigeon (ParkGrounds moves it).
func dress(bird: Node3D, what: String) -> void:
	_one(bird, what, 0.9)


func _one(on: Node3D, what: String, strokes: float, grows := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = what.to_pascal_case()
	m.mesh = models.of(what)
	m.material_override = skin(strokes, grows)
	on.add_child(m, true)
	return m


# The picket fences, and the stones round the pond: every board and stone by itself, so no two lie the same.
func _build_fences() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var boards := {}   # which model -> where each one is
	for f: Array in _fences:
		var at: Transform3D = f[0]
		var long: float = f[1]
		var many := maxi(int(long / f[2]), 1)
		for i in many + 1:   # (now and then one leans, or is gone)
			if r.randf() < 0.025 and i > 0 and i < many:
				continue
			var leans := r.randf_range(-0.14, 0.14) if r.randf() < 0.07 else r.randf_range(-0.022, 0.022)
			var turned := Basis(Vector3.UP, PI if r.randf() < 0.5 else 0.0)
			_add(boards, "picket%d" % (r.randi() % 6), at * Transform3D(Basis(Vector3.BACK, leans) * turned, Vector3(-long * 0.5 + long * i / many, r.randf_range(-0.03, 0.01), -0.020)))
		var pieces := maxi(roundi(long / 2.0), 1)
		for i in pieces:
			for y: float in [0.30, 0.72]:
				var fits := Basis(Vector3.BACK, r.randf_range(-0.004, 0.004)) * Basis.from_scale(Vector3(long / pieces / 2.0, 1, 1))
				_add(boards, "rail", at * Transform3D(fits, Vector3(((i + 0.5) / pieces - 0.5) * long, y, 0.012)))
	for h: Array in _rims:
		var size: Vector3 = h[1]
		var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
		var long := maxf(size.x, size.z)
		var many := roundi(long / 0.6)
		for i in many:
			var turn := (0.0 if size.x > size.z else PI * 0.5) + (PI if r.randf() < 0.5 else 0.0) + r.randf_range(-0.012, 0.012)
			var at: Vector3 = h[0] + along * ((i + 0.5) / many - 0.5) * long + Vector3.UP * r.randf_range(-0.012, 0.004)
			_add(boards, "cope%d" % (r.randi() % 4), Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(long / many / 0.6, 1, 1)), at))
	for what: String in boards:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = models.of(what)
		mm.instance_count = boards[what].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, boards[what][i])
		var m := MultiMeshInstance3D.new()
		m.name = what.to_pascal_case()
		m.multimesh = mm
		m.material_override = skin(4.0 if what.begins_with("cope") else 3.0)
		add_child(m)


func _add(to: Dictionary, what: String, place: Transform3D) -> void:
	if not to.has(what):
		to[what] = []
	to[what].append(place)


# Five trees for the park's forty: each place gets the one that has to change least to fit, never the same as one close by, turned its own way.
func _plant_trees() -> void:
	var stand := []   # [which, where]
	var r := RandomNumberGenerator.new()
	r.seed = 40
	for t: Array in _trees:
		var best := ""
		var least := INF
		var fits := Vector3.ONE
		for which: String in TREES:
			var own: Vector2 = TREES[which]
			var wide: float = t[2] / own.y
			var tall: float = (t[1] + 1.35 * t[2]) / (own.x + 1.35 * own.y)   # (its top, where you stand on it)
			var cost := absf(log(tall / wide)) * 1.5 + absf(log(wide)) + r.randf() * 0.05
			for s: Array in stand:
				if s[0] == which:
					cost += 1.2 * maxf(1.0 - s[1].distance_to(t[0]) / 17.0, 0.0)
			if cost < least:
				least = cost
				best = which
				fits = Vector3(wide, tall, wide)
		stand.append([best, t[0]])
		var place := Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(fits), t[0])
		var shade := r.randf_range(0.84, 1.12)
		_grow(best + "_trunk", place, 0.0, 0.0, 1.0, shade)
		_grow(best + "_leaves", place, 0.0, NEAR, 1.0, shade)
		_grow(best + "_few", place, NEAR, FAR, 1.0, shade)
		_grow(best + "_far", place, FAR, 0.0, 1.0, shade)


func _plant_hedges() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 41
	for h: Array in _hedges:
		var size: Vector3 = h[1]
		var across := size.x > size.z
		var along := Vector3.RIGHT if across else Vector3.BACK
		var long := maxf(size.x, size.z)
		var low := size.y < 2.0
		var own := 2.0 if low else 2.4   # (how long one of them was made)
		var many := maxi(roundi(long / own), 1)
		for end: float in [-1.0, 1.0]:   # (leaves over its two ends; not where it runs into another)
			var at: Vector3 = h[0] + along * end * long * 0.5
			if not _hedges.any(func(o: Array) -> bool: return o != h and absf(at.x - o[0].x) < o[1].x * 0.5 + 0.7 and absf(at.z - o[0].z) < o[1].z * 0.5 + 0.7):
				_grow("hedge_low_end" if low else "hedge_end", Transform3D(Basis(Vector3.UP, atan2(-along.z * end, along.x * end)), at), 0.0, 0.0, 0.4)
		for i in many:
			var turn := (PI if r.randf() < 0.5 else 0.0) + (0.0 if across else PI * 0.5)
			var place := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(long / many / own, 1, 1)), h[0] + along * ((i + 0.5) / many - 0.5) * long)
			var which := "hedge_low" if low else "hedge_a" if r.randf() < 0.5 else "hedge_b"
			_grow(which + "_near", place, 0.0, NEAR, 0.4)
			_grow(which + "_few", place, NEAR, FAR, 0.4)
			_grow(which + "_far", place, FAR, 0.0, 0.4)


func _grow(what: String, place: Transform3D, from: float, to: float, grows: float, shade := 1.0) -> void:
	var m := _one(self, what, 7.0, grows)
	m.visibility_range_begin = from
	m.visibility_range_end = to
	m.global_transform = place
	m.set_instance_shader_parameter(&"shade", shade)
