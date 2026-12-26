class_name Spread
extends EnemyThing
## Something that spreads over the floor (SpreadDef; docs/projectiles.md, "What a shot leaves"), from where a shot of an enemy's ended. The floor is
## looked at in squares: each one it gets to is asked for its neighbours, so it goes over steps and slopes and round walls. Every square dries up
## by itself, and it's gone with the last. Drawn all in one go.

const SQUARE := 0.8      ## one square of floor, metres
const STEP := 0.7        ## it gets up and down steps this high, metres
const COMES := 0.25      ## seconds a square takes to fill...
const GOES := 0.5        ## ...and, as it dries, to go
const TELLS := 1.5       ## it's on the ring round the crosshair this close to you (metres)
const ROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

static var _mesh: CylinderMesh
static var _hurt_at := {}   # who, and by which file -> when (_clock) it can hurt them again (two over each other hurt once)
static var _clock := 0.0    # seconds of the game's own time (slow in slow motion, still in a pause)
static var _ticked := -1
static var _there := 0      # how many there are

var def: SpreadDef
var age := 0.0
var wet := {}                ## each square it has got to and that isn't dry yet (Vector2i) -> [where, when it got there, its slot]
var burnt := 0               ## how often it hurt you (tests)
var harmless := false        ## (online) a friend's game has the one that hurts
var _seen := {}              # every square it ever asked about: once each
var _next: Array = []        # what it gets to next: [when, the square, from where]
var _batch := MultiMesh.new()
var _free := PackedInt32Array()
var _lie: Array[Transform3D] = []   # where each of the batch is
var _rng := RandomNumberGenerator.new()
var _fills: Array[Vector2i] = []   # the squares that are filling now
var _order: Array[Vector2i] = []   # all it got to, the oldest first: they dry in that order...
var _dried := 0                    # ...and this many of them are gone
var _on := {}                # what it lies on: its id -> it (cover breaks, a pillar sinks: what lay on it is gone)


## `shot` ended at `at`: it starts on the floor under that. Null when there's none.
static func start(d: SpreadDef, shot: Shot, at: Vector3) -> Spread:
	var floor_at := Shot.level_on(shot.get_world_3d().direct_space_state, at + Vector3.UP * 0.2, at + Vector3.DOWN * 6.0)
	if floor_at.is_empty():
		return null
	var s := Spread.new()
	s.def = d
	s.harmless = shot.cosmetic
	s.made_by(shot.shooter if is_instance_valid(shot.shooter) else null, shot.shooter_lost)
	shot.place().add_child(s)
	s.global_position = floor_at["position"]
	s._rng.seed = hash((s.global_position * 100.0).round())   # (the same place, the same edge)
	s._seen[Vector2i.ZERO] = true
	s._wets(Vector2i.ZERO, floor_at, 0.0)
	return s


func _enter_tree() -> void:
	super()
	if _there == 0:
		_hurt_at.clear()
	_there += 1


func _exit_tree() -> void:
	_there -= 1


func _ready() -> void:
	top_level = true
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.top_radius = 0.5
		_mesh.bottom_radius = 0.5
		_mesh.height = 0.05
		_mesh.radial_segments = 10
		_mesh.rings = 1
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.mesh = _mesh
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = _batch
	shown.top_level = true
	shown.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.material_override = def.material if def.material != null else ShotLook.plain(def.color if def.flags & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) == 0 else AttackColors.LOOK.only_dodge)
	shown.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(shown)
	shown.global_transform = Transform3D.IDENTITY


func flags_now() -> int:
	return def.flags


func threatens(feet: Vector3) -> Vector3:
	if harmless:
		return Vector3.INF
	var best := Vector3.INF
	var best_d := TELLS + SQUARE * 0.5
	var mid := _square_of(feet)
	for x in range(-3, 4):
		for z in range(-3, 4):
			var one: Variant = wet.get(mid + Vector2i(x, z))
			if one != null and (one[0] as Vector3).distance_to(feet) < best_d:
				best_d = (one[0] as Vector3).distance_to(feet)
				best = one[0]
	return best


## It's wet there: someone with their feet at `feet` stands in it.
func has(feet: Vector3) -> bool:
	var one: Variant = wet.get(_square_of(feet))
	return one != null and age - float(one[1]) >= COMES * 0.5 and feet.y - (one[0] as Vector3).y < def.high and feet.y - (one[0] as Vector3).y > -STEP


func _square_of(at: Vector3) -> Vector2i:
	var d := (at - global_position) / SQUARE
	return Vector2i(roundi(d.x), roundi(d.z))


func _physics_process(delta: float) -> void:
	age += delta
	_creep()
	_dry()
	if wet.is_empty() and _next.is_empty():
		queue_free()
		return
	if AttackZones.on and not harmless:
		for one: Array in wet.values():
			AttackZones.box(one[0] + Vector3.UP * def.high * 0.5, Vector3(SQUARE, def.high, SQUARE))
	if _ticked != Engine.get_physics_frames():   # (once a tick, however many there are)
		_ticked = Engine.get_physics_frames()
		_clock += delta
	if harmless:
		return
	for p: Node3D in Players.targets():
		var key := [p.get_instance_id(), def]
		if float(_hurt_at.get(key, 0.0)) - _clock > delta * 0.5 or not has(p.global_position):
			continue
		_hurt_at[key] = _clock + def.hit_every
		burnt += 1
		var away := p.global_position - global_position
		away.y = 0.0
		hurt(p, def, def.label, p.global_position, away.normalized() if away.length() > 0.05 else Vector3.UP)


# It gets to the squares whose time has come, if there's a floor and no wall before it.
func _creep() -> void:
	var due: Array = []
	var later: Array = []
	for one: Array in _next:
		(due if float(one[0]) <= age else later).append(one)
	if due.is_empty():
		return
	_next = later
	var space := get_world_3d().direct_space_state
	for one: Array in due:
		var square: Vector2i = one[1]
		var from: Vector3 = one[2] + Vector3.UP * STEP
		var over := Vector3(global_position.x + square.x * SQUARE, from.y, global_position.z + square.y * SQUARE)
		if not Shot.level_on(space, from, over).is_empty():
			_seen.erase(square)   # (a wall from this side: it may still be got to from another)
			continue
		var under := Shot.level_on(space, over, over + Vector3.DOWN * STEP * 2.0)
		if not under.is_empty() and (under["normal"] as Vector3).y > 0.5:
			_wets(square, under, one[0])


# It's got to this square: it's wet from now on, and its neighbours are next.
func _wets(square: Vector2i, floor_at: Dictionary, when: float) -> void:
	var at: Vector3 = floor_at["position"]
	var on: int = floor_at["collider_id"]
	_on[on] = floor_at["collider"]
	var slot := _batch.instance_count
	if _free.is_empty():
		_batch.instance_count = maxi(slot * 2, 32)   # (this empties it)
		_lie.resize(_batch.instance_count)
		for i in _batch.instance_count:
			_lay(i, _lie[i] if i < slot else GONE)
		for i in range(_batch.instance_count - 1, slot, -1):
			_free.append(i)
	else:
		slot = _free[-1]
		_free.resize(_free.size() - 1)
	wet[square] = [at, when, slot, floor_at["normal"], on]
	_fills.append(square)
	_order.append(square)
	for by: Vector2i in ROUND:
		var next: Vector2i = square + by
		if _seen.has(next) or Vector2(next).length() * SQUARE > def.reach * (1.0 - def.ragged * 0.5 * _rng.randf()):
			continue
		_seen[next] = true
		_next.append([when + Vector2(by).length() * SQUARE / maxf(def.spreads_at, 0.1) * (1.0 + def.ragged * _rng.randf_range(-0.6, 1.4)), next, at])


# Each square fills, stays, and dries; only one that changes is drawn anew.
func _dry() -> void:
	var lost := _on.keys().filter(func(id: int) -> bool: return not ShotStay.holds(_on[id]))
	for id: int in lost:
		_on.erase(id)
	if not lost.is_empty():
		for square: Vector2i in wet.keys():
			if lost.has(wet[square][4]):
				_goes(square)
	for i in range(_fills.size() - 1, -1, -1):
		if not wet.has(_fills[i]) or age - float(wet[_fills[i]][1]) > COMES + 0.05:
			_fills.remove_at(i)
		else:
			_draw_one(wet[_fills[i]])
	for i in range(_dried, _order.size()):
		var one: Variant = wet.get(_order[i])
		if one != null and age - float(one[1]) < def.stays - GOES:
			break
		if one != null and age - float(one[1]) >= def.stays:
			_goes(_order[i])
		elif one != null:
			_draw_one(one)
	while _dried < _order.size() and not wet.has(_order[_dried]):
		_dried += 1


func _goes(square: Vector2i) -> void:
	_lay(wet[square][2], GONE)
	_free.append(wet[square][2])
	wet.erase(square)


# As full as it is now.
func _draw_one(one: Array) -> void:
	var t := age - float(one[1])
	var full := minf(clampf(t / COMES, 0.05, 1.0), clampf((def.stays - t) / GOES, 0.0, 1.0))
	var n: Vector3 = one[3]
	var up := Basis(Quaternion(Vector3.UP, n)) if n.y < 0.9999 else Basis.IDENTITY
	_lay(one[2], Transform3D(up * Basis.from_scale(Vector3(SQUARE * 1.5 * full, 1.0, SQUARE * 1.5 * full)), (one[0] as Vector3) + n * 0.02))


func _lay(slot: int, where: Transform3D) -> void:
	_lie[slot] = where
	_batch.set_instance_transform(slot, where)
