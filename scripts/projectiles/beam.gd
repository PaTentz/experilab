class_name Beam
extends EnemyThing
## A laser an enemy fires (BeamDef; docs/projectiles.md, "Beams"): a thin line first, then it burns whoever is in it. Volley fires it like any shot,
## so it comes in every pattern. It goes with its enemy, turns or follows you, and is gone when its enemy dies, or is hit out of its move
## (VolleyDef.stops_with_move), or when the fight ends. It counts under Max Enemy Shots.

const THIN := 0.18       ## how thick the warning line is, of the whole beam
const CHEST := 0.9       ## it follows you, and hangs between two, this high over the feet (metres)
const NEAREST := 3.0     ## nearer than this it follows you no faster for it (metres)
const TELLS := 3.0       ## it's on the ring round the crosshair this close to you (metres)

static var _mesh: CylinderMesh
static var _heard := {}   # its file -> the tick it last sounded in (a ring of them sounds once)

var def: BeamDef
var target: Node3D
var start := Vector3.ZERO     ## where it comes out
var way := Vector3.FORWARD    ## which way it goes
var ends := Vector3.ZERO      ## where it ends: a wall, or as far as it reaches
var other: Fighter            ## (BeamDef.between_two) who holds its other end
var age := 0.0
var burnt := 0                ## how often it burnt you (tests)
var _muzzle: Node3D
var _off := Vector3.ZERO      # (from the muzzle to where it starts)
var _again := {}              # who it burnt -> seconds till it can again
var _was_burning := false
var _was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # (a tick ago: start, ends)
var _tube: MeshInstance3D


## Fire one, as `v` says: from `at` the way `velocity` points, for `by`, at `who`. `from_it`: straight from the enemy (or its `muzzle`), so it can go
## with it; not one that comes out of something it fired, or from above. Null when it isn't fired (it hangs between two, and there's nobody).
static func fire(v: VolleyDef, place: Node, by: Node3D, muzzle: Node3D, who: Node3D, at: Vector3, velocity: Vector3, from_it := true) -> Beam:
	var d := v.shot as BeamDef
	var f := by as Fighter
	var second := nearest_other(f, d.between_reach) if d.between_two else null
	if d.between_two and second == null:
		return null
	var b := Beam.new()
	b.def = d
	b.target = who
	b.start = at
	b.way = velocity.normalized() if velocity.length() > 0.0001 else Vector3.FORWARD
	if d.moves == BeamDef.Moves.TURNS:
		b.way = b.way.rotated(Vector3.UP, deg_to_rad(d.turns_from))
	b.other = second
	b.made_by(by)
	var with := muzzle if muzzle != null else by   # (no muzzle: from its chest)
	if d.goes_with and from_it and with != null and with.is_inside_tree():
		b._muzzle = with
		b._off = at - with.global_position
	place.add_child(b)
	if f != null:
		Volley.stop_with(b.queue_free, f, v.stops_with_move and from_it)
	if second != null:
		second.died.connect(b.queue_free, CONNECT_ONE_SHOT)
	return b


## (BeamDef.between_two) who it would hang to: the nearest other one, or null.
static func nearest_other(f: Fighter, within: float) -> Fighter:
	var best: Fighter = null
	if f == null:
		return null
	for o in Fighters.near(f.global_position, within):
		if o != f and not o.health.is_dead and (best == null or o.global_position.distance_squared_to(f.global_position) < best.global_position.distance_squared_to(f.global_position)):
			best = o
	return best


func _enter_tree() -> void:
	super()
	Shot.alive += 1


func _exit_tree() -> void:
	Shot.alive -= 1


func _ready() -> void:
	top_level = true
	process_physics_priority = 2   # (after its enemy moved)
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.top_radius = 0.5
		_mesh.bottom_radius = 0.5
		_mesh.height = 1.0
		_mesh.radial_segments = 10
		_mesh.rings = 1
	_tube = MeshInstance3D.new()
	_tube.mesh = _mesh
	_tube.top_level = true
	_tube.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (drawn between two ticks by itself: _process)
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tube.material_override = ShotLook.plain(AttackColors.LOOK.only_dodge)
	add_child(_tube)
	_reach_out()
	_was = [start, ends]


## It burns now (else it's only the thin line).
func burning() -> bool:
	var t := age - def.warn_time
	return t >= 0.0 and t < def.burn_time and (def.blink_on <= 0.0 or fmod(t, def.blink_on + def.blink_off) < def.blink_on)


func flags_now() -> int:
	return def.flags


func threatens(feet: Vector3) -> Vector3:
	var mid := feet + Vector3.UP * CHEST
	var at := Geometry3D.get_closest_point_to_segment(mid, start, ends)
	return at if at.distance_to(mid) <= TELLS else Vector3.INF


func _physics_process(delta: float) -> void:
	age += delta
	if age >= def.warn_time + def.burn_time or (def.between_two and not _still_two()):
		queue_free()
		return
	_was = [start, ends]
	for p: Node3D in _again.keys():
		_again[p] -= delta
		if _again[p] <= 0.0:
			_again.erase(p)
	if is_instance_valid(_muzzle) and _muzzle.is_inside_tree():
		start = _muzzle.global_position + _off
	if def.between_two:
		start = (shooter as Node3D).global_position + Vector3.UP * CHEST
	elif def.moves == BeamDef.Moves.TURNS and age >= def.warn_time:   # (the thin line shows where it begins)
		var turn := deg_to_rad(def.turn_speed) * delta
		var steps := maxi(ceili(absf(turn) * def.reach / (def.radius + Projectile.PLAYER_RADIUS)), 1) if burning() else 1
		for i in steps - 1:   # (a quick one, far out, would jump over you from one tick to the next)
			way = way.rotated(Vector3.UP, turn / steps)
			_reach_out()
			_burn()
		way = way.rotated(Vector3.UP, turn / steps)
	elif def.moves == BeamDef.Moves.FOLLOWS and is_instance_valid(target) and target.is_inside_tree():
		var to := target.global_position + Vector3.UP * CHEST - start
		if to.length() > 0.1:
			way = Gaze.turned(way, to.normalized(), def.follow_speed * delta / maxf(to.length(), NEAREST))
	_reach_out()
	var hot := burning()
	if hot and not _was_burning:
		_sounds()
	_was_burning = hot
	if hot:
		_burn()


func _still_two() -> bool:
	return is_instance_valid(shooter) and is_instance_valid(other) and other.is_inside_tree() and not other.health.is_dead \
		and shooter.global_position.distance_to(other.global_position) <= def.between_reach * 1.2


# As far as it goes: to the other one, or its reach; a wall stops it, bodies don't.
func _reach_out() -> void:
	var far := start + way * def.reach
	if def.between_two:
		far = other.global_position + Vector3.UP * CHEST
		way = (far - start).normalized() if far.distance_to(start) > 0.01 else way
	var wall := Shot.level_on(get_world_3d().direct_space_state, start, far)
	ends = far if wall.is_empty() else wall["position"]


# Whoever is in it now. (You can slide under it: as tall as you are.)
func _burn() -> void:
	AttackZones.line(start, ends, def.radius)
	for p: Node3D in Players.targets():
		if _again.has(p):
			continue
		var feet := p.global_position
		var high := ShotOnYou.tall(p)
		var pts := Geometry3D.get_closest_points_between_segments(start, ends, feet + Vector3.UP * minf(0.45, high * 0.5), feet + Vector3.UP * maxf(high - 0.45, high * 0.5))
		if pts[0].distance_to(pts[1]) >= def.radius + Projectile.PLAYER_RADIUS:
			continue
		_again[p] = def.hit_every
		burnt += 1
		hurt(p, def, def.title(), pts[1], way)


func _sounds() -> void:
	var tick := Engine.get_physics_frames()
	if def.fire_sound != null and _heard.get(def, -1) != tick:
		_heard[def] = tick
		Sfx.play_def(def.fire_sound, start, 1.0, (shooter as Fighter).voice if is_instance_valid(shooter) and shooter is Fighter else 1.0)


func _process(_delta: float) -> void:
	var k := Engine.get_physics_interpolation_fraction()
	var a := _was[0].lerp(start, k)
	var b := _was[1].lerp(ends, k)
	var long := maxf(a.distance_to(b), 0.01)
	var dir := (b - a) / long
	var turn := Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.9999 else Basis(Vector3.RIGHT, PI)
	var wide := def.radius * 2.0 * (1.0 if burning() else THIN)
	_tube.global_transform = Transform3D(turn * Basis.from_scale(Vector3(wide, long, wide)), (a + b) * 0.5)
