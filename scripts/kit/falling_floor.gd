class_name FallingFloor
extends LooseFloor
## The fall (docs/boss_kit.md, 5q): the floor of a boss's hall broke, and small pieces of it fall down a shaft round you, some higher, some lower. Everything
## falls together, so the pieces hang still and the shaft's wall rushes up past them (RisingWall): run on it and it carries you up. Under the pieces the draught
## catches you: you never drop out. Put it at the middle of one of an arena's places: it makes its pieces (along the scars this fight left in the
## hall, when there are any), the shaft, what goes by on it, and the spots: where you start, where the boss comes in, and one on each piece for it to leap to.

const ITS_LAYER := 1 << 12     ## the visual layer of the light on the boss alone (as in WallCuts)
const UP_TO := 95.0            ## how far over the pieces the shaft goes, metres
const CUTS := 12               ## lit cuts in its wall, going by
const STONES := 110
const CUT_LONG := Vector2(9.0, 22.0)
const ON_THE_WALL := 16        ## places round the wall the boss can leap to
const UP_THERE := 7.0          ## ...this high over the pieces, metres
const FIRST_ROUND := 1.1       ## it waits for you this far round the wall from where you start, radians
const SWAYS := 0.05            ## metres a piece's edge goes up and down
const JUMPS := 6.0             ## you're this far over where you last stood (metres): that's no jump any more, the boss comes up after you
const STAYS := 9.0             ## on a piece the boss stays and fights there while you're this near, metres
const FROM_BELOW := 14.0       ## it leaps up to its place on the wall from this far under it at most, metres
const STEP_UP := 6.5           ## from a piece you get up to one at most this much higher, metres (a jump and one in the air)...
const STEP_OUT := 6.0          ## ...over a gap of at most this much
const ROOM := 7.0              ## a piece right over another one hangs at least this much higher, metres
const CUT_INTO := 14           ## each set is cut into at least this many, however few of them stay: fewer pieces means more air, not bigger ones
const TWO_SETS := 20.0         ## spread this far or more there are two sets of them, one lower than the other: else one, side by side
const LIMP := 14.0             ## opened in the air the boss sinks to your height this fast at most, metres a second

## How many pieces of the floor are left to stand on. Less = more air, more falling. It counts from the next time you fall in there.
@export_range(2, 30) var pieces := 10
## How far they're spread up and down, from the highest to the lowest, metres: how tall the place you fight in is. Less = flatter, 0 = all at one height. It counts from the next time you fall in there.
@export_range(0.0, 70.0, 0.5) var spread := 40.0
## How far it is from the middle to the walls, metres (the hall of its first phase: 32). Less = the boss is nearer on its wall, and you get to it sooner. It counts from the next time you fall in there.
@export_range(20.0, 60.0, 0.5) var shaft := 26.0
## How fast the walls rush up past you, metres a second, and so how fast they carry you up when you run on them. Less = calmer to look at, and the walls take you up slower. 0 = you hang still.
@export_range(0.0, 60.0, 0.5) var fall_speed := 16.0:
	set(v):
		fall_speed = v
		if _wall != null:
			_wall.speed = v
## How far over the highest piece the walls carry you, metres. More = you get higher above the boss.
@export_range(0.0, 50.0, 0.5) var walls_carry_to := 12.0:
	set(v):
		walls_carry_to = v
		_heights()
## Falling off: this far under the lowest piece (metres) the draught starts to hold you up. Less = it catches you sooner.
@export_range(2.0, 60.0, 0.5) var caught_under := 2.0
## ...and over this many metres more it stops your fall. Less = a harder stop.
@export_range(1.0, 60.0, 0.5) var caught_over := 5.0
## The lines of air rushing up round you. 0 = none, more = more of them.
@export_range(0.0, 1.0, 0.05) var air_lines := 0.4:
	set(v):
		air_lines = v
		if _air != null:
			_air.visible = v > 0.0
			(_air.material_override as ShaderMaterial).set_shader_parameter(&"bright", v)
## The stones that fall with you, between the pieces. They only hang there.
@export var stones := true:
	set(v):
		stones = v
		if _stones != null:
			_stones.visible = v
## The bodies hanging along the wall, going by. They only hang there.
@export var bodies := true:
	set(v):
		bodies = v
		for b in _hung:
			b.visible = v
## How bright it is in there between the cuts in the wall.
@export_range(0.0, 10.0, 0.05) var light := 6.0:
	set(v):
		light = v
		if _top != null:
			_top.light_energy = v
## How bright the cuts in the wall are as they go by, and the light they throw on everything. 0 = none.
@export_range(0.0, 20.0, 0.1) var light_of_cuts := 5.0
## A light that falls only on the boss, from your side, so it stays the palest thing in there. 0 = it's as dark as the rest.
@export_range(0.0, 20.0, 0.1) var light_on_the_boss := 11.0

## The pieces are this much further apart than they were in the floor.
@export_storage var apart := 1.4
## No piece smaller than this (square metres): nowhere to stand on it.
@export_storage var least_room := 16.0
## What hangs along the wall.
@export_storage var body: Mesh

var gone := 0.0                      ## metres fallen so far
var _wall: RisingWall
var _wall_look: MeshInstance3D
var _arena: FightArena
var _hung: Array[Node3D] = []        # (the bodies)
var _cuts: Array[MeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _going: Array = []               # (what goes by: [node, its place along the shaft])
var _stones: MultiMeshInstance3D
var _stone_at: Array = []
var _air: MeshInstance3D
var _top: OmniLight3D
var _on_it: OmniLight3D
var _player: Player
var _plane_was := 0.0
var _shifts: Array[Vector3] = []
var _clock := 0.0
var _perches: Array[Node3D] = []
var _set := 0                        # (which set of pieces it's breaking: 0 the upper one, 1 the lower)
var _sets := PackedInt32Array()      # (...and which one each piece is of)
var _level := 0.0                    # (where you are, up and down: the boss goes by this, not by your jumps)


func _ready() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_arena = FightArena.of(self)
	_break_it()
	_make_shaft()
	_make_spots()
	_pass_by()
	_fill()
	_heights()
	_player = Players.local()
	if _player != null:
		_plane_was = _player.kill_plane_y
		_player.kill_plane_y = -1.0e6   # (falling off is no death here: the draught has you)
	_level = heights().y
	_light_it.call_deferred()


func _exit_tree() -> void:
	if _player != null and is_instance_valid(_player):
		_player.kill_plane_y = _plane_was


## The top of the lowest and of the highest piece, metres (world).
func heights() -> Vector2:
	var out := Vector2(INF, -INF)
	for s in _shifts:
		out = Vector2(minf(out.x, s.y), maxf(out.y, s.y))
	return out + Vector2.ONE * global_position.y


func _heights() -> void:
	if _wall == null:
		return
	var h := heights()
	_wall.speed = fall_speed
	_wall.radius = shaft
	_wall.floor_y = h.y
	_wall.full_to = h.y + walls_carry_to * 0.6
	_wall.gone_at = h.y + walls_carry_to


# ---------------------------------------------------------------- the pieces

## The scars this fight left in the hall (FightArena.turn_into hands them over).
func scar_lines() -> Array:
	return lines


func _break_it() -> void:
	var sets := 2 if spread >= TWO_SETS else 1
	var all: Array[Slab] = []
	for k in sets:
		_set = k
		var most := ceili(pieces / float(sets)) if k == 0 else pieces / sets
		plan(maxi(most + 2, CUT_INTO), maxi(most + 4, CUT_INTO + 2))
		_keep(most)
		for s in slabs:
			if k > 0:   # (turned round: no piece has its twin right under it)
				for i in s.way.size():
					s.way[i] = s.way[i].rotated(2.0)
			var mid := _centre(s.way)
			s.middle = Vector3(mid.x, -THICK * 0.5, mid.y)
			all.append(s)
			_sets.append(k)
			_shifts.append(Vector3(mid.x, 0, mid.y) * (apart - 1.0))
	_todo.clear()
	slabs = all
	_up_and_down()
	for i in slabs.size():
		var s := slabs[i]
		_make(s)
		s.mesh.visible = true
		s.mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		s.body.position = _shifts[i]
		(s.body.get_child(0) as CollisionShape3D).disabled = false
	_place()


# Of what it broke into, this many stay: ones you can stand on, as far from each other as they lie.
func _keep(most: int) -> void:
	slabs.sort_custom(func(a: Slab, b: Slab) -> bool: return _area(a.way) > _area(b.way))
	var left := slabs.filter(func(s: Slab) -> bool: return _area(s.way) >= least_room)
	var kept: Array[Slab] = []
	while kept.size() < most and not left.is_empty():
		var next: Slab = left[0]
		var best := -1.0
		for s: Slab in left:
			var off := INF
			for k in kept:
				off = minf(off, _centre(s.way).distance_to(_centre(k.way)))
			if off != INF and off > best:
				best = off
				next = s
		kept.append(next)
		left.erase(next)
	slabs = kept


# How high each piece hangs: spread evenly from top to bottom, the upper set over the lower one, and of many ways to deal the heights out the one
# where you can get from the most pieces up to a higher one by jumping, and none hangs low over another.
func _up_and_down() -> void:
	var n := slabs.size()
	var you := Players.local()   # (how far you get with your own jump)
	var step_up := maxf(STEP_UP, you.jump_height * 0.85 if you != null else 0.0)
	var step_out := maxf(STEP_OUT, you.run_speed * 0.6 if you != null else 0.0)
	var near := []    # (a jump away)
	var over := []    # (one right over the other, whichever way round)
	var lies := range(n).map(_lies)
	for i in n:
		near.append(range(n).filter(func(j: int) -> bool: return j != i and gap(i, j) <= step_out))
		over.append(range(i + 1, n).filter(func(j: int) -> bool: return _sets[i] != _sets[j] and not Geometry2D.intersect_polygons(lies[i], lies[j]).is_empty()))
	var upper := _sets.count(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + n * 17 + scar_lines().size()
	var best: Array[float] = []
	var most := -INF
	for again in 200:
		var ys: Array[float] = []
		for i in n:
			ys.append(-spread * clampf((i + (rng.randf_range(-0.3, 0.3) if i > 0 and i < n - 1 else 0.0)) / maxf(n - 1.0, 1.0), 0.0, 1.0))
		for i in range(n - 1, 0, -1):
			var j := rng.randi_range(0 if i < upper else upper, i)
			var y := ys[i]
			ys[i] = ys[j]
			ys[j] = y
		var good := 0.0
		for i in n:
			for j: int in near[i]:
				if ys[j] - ys[i] > 0.5 and ys[j] - ys[i] <= step_up:
					good += 1.0
					break
			for j: int in over[i]:
				if absf(ys[j] - ys[i]) < ROOM:
					good -= 4.0
		if good > most:
			most = good
			best = ys
	for i in n:
		_shifts[i].y = best[i]


# Its outline where it hangs, from above.
func _lies(i: int) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(_shifts[i].x, _shifts[i].z)) * slabs[i].way


## How far it is from one piece's edge to another's, seen from above, metres.
func gap(i: int, j: int) -> float:
	var a := _lies(i)
	var b := _lies(j)
	if not Geometry2D.intersect_polygons(a, b).is_empty():
		return 0.0
	var out := INF
	for two: Array in [[a, b], [b, a]]:
		for p: Vector2 in two[0]:
			for k in (two[1] as PackedVector2Array).size():
				out = minf(out, p.distance_to(Geometry2D.get_closest_point_to_segment(p, two[1][k - 1], two[1][k])))
	return out


# What's left of the floor: its middle, broken off all round.
func _outline() -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + scar_lines().size() + _set * 100
	var out := PackedVector2Array()
	for i in 10:
		out.append(Vector2.from_angle((i + rng.randf_range(-0.3, 0.3)) * TAU / 10.0) * radius * rng.randf_range(0.82, 1.12))
	out = Geometry2D.convex_hull(out)   # (its last point is its first again)
	out.resize(out.size() - 1)
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


## The middle of a shape by its area (the middle of its corners lies near the side with the most of them).
static func _centre(p: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	var all := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		sum += (a + b) * a.cross(b)
		all += a.cross(b) * 3.0
	return sum / all if absf(all) > 0.001 else _middle(p)


## Where you stand on piece `i`: the middle of its top (world).
func top_of(i: int) -> Vector3:
	return global_transform * (Vector3(slabs[i].middle.x, 0, slabs[i].middle.z) + _shifts[i])


func _make_spots() -> void:
	var by_height := range(slabs.size())   # (you come in on a high one at the edge, and the boss is on the wall there, a bit round it)
	by_height.sort_custom(func(a: int, b: int) -> bool: return _shifts[a].y > _shifts[b].y)
	var start: int = by_height[0]
	for i: int in by_height.slice(0, 4):
		if _flat(i).length() > _flat(start).length():
			start = i
	for i in slabs.size():
		_spot(ArenaSpot.Kind.LAND, top_of(i), top_of(i) + Vector3.FORWARD)
	for i in ON_THE_WALL:
		_perches.append(_spot(ArenaSpot.Kind.PERCH, _on_wall(i * TAU / ON_THE_WALL), global_position))
	var boss := _on_wall(atan2(slabs[start].middle.x, slabs[start].middle.z) + FIRST_ROUND)
	_spot(ArenaSpot.Kind.START, top_of(start), boss)
	_spot(ArenaSpot.Kind.SPAWN, boss, top_of(start))


func _on_wall(a: float) -> Vector3:
	return global_position + Vector3(sin(a), 0, cos(a)) * (shaft - WallMover.FROM_WALL) + Vector3.UP * UP_THERE


func _flat(i: int) -> Vector2:
	return Vector2(slabs[i].middle.x, slabs[i].middle.z)


func _spot(kind: ArenaSpot.Kind, at: Vector3, looks_at: Vector3) -> ArenaSpot:
	var s := ArenaSpot.new()
	s.kind = kind
	add_child(s)
	var way := (looks_at - at) * Vector3(1, 0, 1)
	s.global_transform = Transform3D(Basis.looking_at(way.normalized()), at + Vector3.UP * 0.02)
	return s


# They give a little, each at its own pace: only what you see, what you stand on is still.
func _place() -> void:
	for i in slabs.size():
		var s := slabs[i]
		var t := _clock * (0.5 + 0.06 * (i % 5)) + i * 1.9
		var about := global_transform * s.middle
		var wide := maxf(sqrt(_area(s.way)) * 0.5, 1.0)
		var b := Basis(Vector3.RIGHT, sin(t) * SWAYS / wide) * Basis(Vector3.BACK, cos(t * 0.83) * SWAYS / wide)
		s.mesh.global_transform = Transform3D(b, about - b * about + global_basis * _shifts[i])


# ---------------------------------------------------------------- the shaft and what goes by

func _make_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_ := 128
	var ys: Array[float] = [UP_TO, UP_TO * 0.55, UP_TO * 0.3, 0.0, -depth * 0.3, -depth * 0.55, -depth]
	for y in ys:
		var open := 1.0 - smoothstep(0.35, 0.95, absf(y) / (UP_TO if y > 0.0 else depth))   # (its ends are lost in the dark)
		for i in round_ + 1:
			var a := (i % round_) * TAU / round_
			var at := Vector3(sin(a), 0, cos(a))
			var groove := absf(_noise.get_noise_2d(at.x * 110.0, at.z * 110.0)) * 1.6
			st.set_color(Color(open, 0.1, 0.1))
			st.add_vertex(at * (shaft + groove) + Vector3.UP * y)
	for r in ys.size() - 1:
		for i in round_:
			var a := r * (round_ + 1) + i
			for k: int in [a, a + round_ + 1, a + 1, a + 1, a + round_ + 1, a + round_ + 2]:
				st.add_index(k)
	st.generate_normals()
	_wall_look = MeshInstance3D.new()
	_wall_look.mesh = st.commit()
	_wall_look.material_override = wall_look.look() if wall_look != null else null
	_wall_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall_look.set_instance_shader_parameter(&"rides", 1.0)
	_wall = RisingWall.new()
	_wall.name = "Shaft"
	_wall.add_child(_wall_look)
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * (shaft + 4.0) * 2.0
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.disable_fog = true
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	lid.material = black
	for y: float in [UP_TO, -depth]:   # (no sky over it or under it)
		var m := MeshInstance3D.new()
		m.mesh = lid
		m.position.y = y
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wall.add_child(m)
	# what you touch is smooth: flat staves, a little over a metre wide
	var faces := PackedVector3Array()
	var staves := 220
	for i in staves:
		var a := Vector3(sin(i * TAU / staves), 0, cos(i * TAU / staves)) * shaft
		var b := Vector3(sin((i + 1) * TAU / staves), 0, cos((i + 1) * TAU / staves)) * shaft
		var up := Vector3.UP * UP_TO
		var low := Vector3.DOWN * depth
		faces.append_array(PackedVector3Array([a + up, a + low, b + up, b + up, a + low, b + low]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	Surface.tag(cs, wall_look)
	_wall.add_child(cs)
	add_child(_wall)
	_top = OmniLight3D.new()   # (what still comes down from where you fell)
	_top.position.y = 46.0
	_top.light_color = Color(0.72, 0.8, 0.95)
	_top.light_energy = light
	_top.light_specular = 0.3
	_top.omni_range = 130.0
	_top.omni_attenuation = 0.6
	_top.shadow_enabled = true
	add_child(_top)


# Its cuts, each with a light, and the bodies: they come up out of the dark and go up into it, again and again.
func _pass_by() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/wall_cut.gdshader")
	look.set_shader_parameter(&"gap", 0.16)
	look.set_shader_parameter(&"bright", 1.4)
	var all := UP_TO + depth
	for i in CUTS:
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var m := MeshInstance3D.new()
		m.mesh = _cut_mesh(a, rng.randf_range(CUT_LONG.x, CUT_LONG.y), rng.randf_range(0.1, 1.45) * (1.0 if i % 2 == 0 else -1.0), look)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var l := OmniLight3D.new()
		l.light_color = Color(0.7, 0.8, 1.0)
		l.light_specular = 0.3
		l.omni_range = 40.0
		l.light_energy = 0.0
		l.position = Vector3(sin(a), 0, cos(a)) * (shaft - 3.0)
		m.add_child(l)
		_cuts.append(m)
		_lamps.append(l)
		_going.append([m, (i + rng.randf_range(0.1, 0.9)) * all / CUTS])
	if body == null:
		return
	var n := 11
	for i in n:
		var hung := HangingBodies.new()
		hung.body = body
		hung.cord = 9.0
		hung.sway = 3.0
		hung.sway_time = 5.0
		var at := Marker3D.new()
		var a := i * 2.05 + rng.randf_range(-0.4, 0.4)
		at.position = Vector3(sin(a), 0, cos(a)) * (shaft - rng.randf_range(1.3, 2.2))
		at.rotation.y = a + PI + rng.randf_range(-0.7, 0.7)
		at.scale = Vector3.ONE * rng.randf_range(1.0, 1.5)
		hung.add_child(at)
		hung.visible = bodies
		add_child(hung)
		_hung.append(hung)
		_going.append([hung, (i + rng.randf_range(0.0, 1.0)) * all / n])


# A straight cut laid on the round wall, `long` metres, leaning `lean` radians from level.
func _cut_mesh(a: float, long: float, lean: float, look: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := ceili(long)
	var way := Vector2.from_angle(lean)
	for i in n + 1:
		var p := way * (float(i) / n - 0.5) * long
		var b := a + p.x / shaft
		var out := Vector3(sin(b), 0, cos(b))
		var side := (Vector3(cos(b), 0, -sin(b)) * -way.y + Vector3.UP * way.x) * 0.9
		for k in 2:
			st.set_normal(-out)
			st.set_uv(Vector2(0.9 if k == 1 else -0.9, long * i / n))
			st.set_uv2(Vector2(long, a * 37.0))
			st.add_vertex(out * (shaft - 0.05) + Vector3.UP * p.y + side * (1.0 if k == 1 else -1.0))
		if i > 0:
			for v: int in [i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1]:
				st.add_index(v)
	st.set_material(look)
	return st.commit()


# What falls with you: stones between the pieces, turning slowly; and the air.
func _fill() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = FloorBreak.lump()
	mm.instance_count = STONES
	for tries in STONES * 20:
		if _stone_at.size() >= STONES:
			break
		var at := Vector3(0, rng.randf_range(-spread - 24.0, 9.0), 0) + Vector3(sqrt(rng.randf()) * (shaft - 3.0), 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
		if _over_a_piece(at):   # (not where you stand, jump and fight)
			continue
		_stone_at.append([at, Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.2, 1.1), rng.randf_range(0.15, 1.0) ** 2 * 1.9 + 0.12, rng.randf() * TAU])
	mm.instance_count = _stone_at.size()
	_stones = MultiMeshInstance3D.new()
	_stones.multimesh = mm
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.085, 0.085, 0.095)
	skin.roughness = 0.9
	_stones.material_override = skin
	_stones.visible = stones
	add_child(_stones)
	# the air
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 220:
		var own := Vector3(rng.randf(), rng.randf(), rng.randf())
		for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(k)
			st.set_color(Color(own.x, own.y, own.z))
			st.add_vertex(Vector3.ZERO)
	_air = MeshInstance3D.new()
	_air.mesh = st.commit()
	_air.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/falling_air.gdshader")
	look.set_shader_parameter(&"bright", air_lines)
	_air.material_override = look
	_air.visible = air_lines > 0.0
	add_child(_air)


func _over_a_piece(at: Vector3) -> bool:
	for i in slabs.size():
		var p := at - _shifts[i]
		if p.y > -3.5 and p.y < 9.0 and _near(slabs[i], Vector2(p.x, p.z)) < 1.5:
			return true
	return false


# The light on the boss alone (its meshes are on one more layer, and only that one is lit).
func _light_it() -> void:
	var f := _arena.main_fighter() if _arena != null else null
	if f == null:
		return
	for m: VisualInstance3D in f.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= ITS_LAYER
	_on_it = OmniLight3D.new()
	_on_it.light_cull_mask = ITS_LAYER
	_on_it.light_color = Color(0.86, 0.9, 1.0)
	_on_it.light_specular = 0.2
	_on_it.omni_range = 120.0
	_on_it.omni_attenuation = 0.3
	add_child(_on_it)


# ---------------------------------------------------------------- falling

func _process(delta: float) -> void:
	_clock += delta
	gone += fall_speed * delta
	_place()
	_wall_look.set_instance_shader_parameter(&"slid", gone)
	var all := UP_TO + depth
	for g: Array in _going:
		(g[0] as Node3D).position.y = fposmod(float(g[1]) + gone, all) - depth
	for i in _cuts.size():   # (they come out of the dark, and go back into it: never there all at once)
		var y := _cuts[i].position.y
		var k := 1.0 - smoothstep(0.45, 0.9, absf(y) / (UP_TO if y > 0.0 else depth))
		_cuts[i].set_instance_shader_parameter(&"shown", k * clampf(light_of_cuts / 5.0, 0.0, 4.0))
		_lamps[i].light_energy = light_of_cuts * k
	for i in _stone_at.size():
		var s: Array = _stone_at[i]
		var t := _clock * float(s[2])
		_stones.multimesh.set_instance_transform(i, Transform3D(Basis(s[1], float(s[4]) + t).scaled(Vector3.ONE * float(s[3])), (s[0] as Vector3) + Vector3.UP * sin(t * 0.7) * 0.3))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_air.global_position = cam.global_position
	(_air.material_override as ShaderMaterial).set_shader_parameter(&"gone", gone)
	if _on_it != null:
		_on_it.global_position = cam.global_position + Vector3.UP * 5.0
		_on_it.light_energy = light_on_the_boss


func _physics_process(delta: float) -> void:
	var low := heights().x
	if _player != null and is_instance_valid(_player):
		_hold_up(_player, low, delta)
		_follow_you()
	if _arena == null:
		return
	for f in _arena.all_fighters():
		if is_instance_valid(f) and not f.health.is_dead and not f.leaping() and not f.is_on_floor() and not f.mover_holds():
			_hold_boss(f, delta)
		_off_to_wall(f, delta)


# Where you are, up and down: the boss lives that high on the wall, and leaps to places that high.
func _follow_you() -> void:
	var you := _player.global_position.y
	if _player.is_on_floor() or you < _level:
		_level = you
	elif you > _level + JUMPS:
		_level = you - JUMPS
	_level = minf(_level, heights().y)
	_wall.floor_y = _level
	var up := _level + UP_THERE
	for f in _arena.all_fighters() if _arena != null else []:
		if f.global_position.y < up - FROM_BELOW and not f._mover.on:   # (far under you on a piece: onto the wall where it is, and up that)
			up = f.global_position.y + UP_THERE
	for p in _perches:
		p.global_position.y = up


# On a piece with you too far off to get at from there: it doesn't stay, it's up onto the wall as soon as it has done what it's doing.
func _off_to_wall(f: Fighter, delta: float) -> void:
	var there: bool = f.brain_on and f.is_on_floor() and not f.is_down() and not f.leaping() and not f._mover.on and not f.health.is_dead
	var far: bool = there and f.target != null and is_instance_valid(f.target) and f.global_position.distance_to(f.target.global_position) > STAYS
	_alone = _alone + delta if far else 0.0
	if _alone > 0.3 and f.situation == &"fight" and f.move == null:
		_alone = 0.0
		_back_up(f)


var _alone := 0.0   # (seconds)


# In the air, off its wall: it doesn't drop out either. Open, it hangs there limp and sinks to your height; else it's soon back up on the wall.
func _hold_boss(f: Fighter, delta: float) -> void:
	if f.is_down():
		var you := _player.global_position.y if _player != null and is_instance_valid(_player) else _level
		f.velocity.y = move_toward(f.velocity.y, clampf((you - f.global_position.y) * 2.0, -LIMP, -1.0), 120.0 * delta)
		return
	f.velocity.y = maxf(f.velocity.y, -LIMP)
	if f.move == null and f.velocity.y <= -LIMP * 0.9:
		_back_up(f)


# The draught under the pieces: the deeper, the slower you may fall, until you hang there. The walls take you back up.
func _hold_up(p: Player, low: float, delta: float) -> void:
	var under := low - caught_under - p.global_position.y
	_caught_t -= delta
	if under <= 0.0 or p.grapple.is_pulling():
		if _caught_t <= 0.0:
			_caught = false
		return
	if p.slam.active():   # (nothing down there to slam into)
		p.slam.cancel()
	var k := clampf(under / maxf(caught_over, 0.1), 0.0, 1.0)
	var most_down := lerpf(45.0, 0.0, sqrt(k))
	if p.velocity.y < -most_down:
		p.velocity.y = move_toward(p.velocity.y, -most_down, 260.0 * delta)
	if under > caught_over:   # (never deeper than this)
		p.velocity.y = maxf(p.velocity.y, minf((under - caught_over) * 4.0, 12.0))
	if not _caught:
		p.refresh_air()
	_caught = true
	_caught_t = 0.2


var _caught := false
var _caught_t := 0.0


func _back_up(f: Fighter) -> void:
	var to := _arena.pick_spot(ArenaSpot.Kind.PERCH, f.global_position, "nearest", f, null, func(s: ArenaSpot) -> bool: return FighterLeaps.can_reach(f, s))
	if to == null:
		to = _arena.pick_spot(ArenaSpot.Kind.PERCH, f.global_position, "nearest", f)
	if to == null:
		return
	f.break_off()   # (and it goes on fighting once it's up there)
	f.spot = to
	f.leap(0.7, 5.0)
