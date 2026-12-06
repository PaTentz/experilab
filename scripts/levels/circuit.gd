class_name CircuitLevel
extends Node3D
## CIRCUIT: a big greybox loop built so each move is the clean answer somewhere.
## Built from code (boxes) so it's quick to reshape. Districts around the hub:
##   HUB (centre)   courtyard + SPIRE: 2.6 m tier (jump + climb), 4 m tier (double jump
##                  + climb), 14 m pillar (grapple). Shield brutes pace below: slam them.
##   NORTH          RAIL LANE: 170 m avenue, staggered cover, chargers come down it in a
##                  line (rail pierce), snipers on the far balcony, a perch to snipe back.
##                  Two gates and a slide gap in the wall from the hub.
##   EAST           LAVA: the floor burns. Islands, a wallrun wall, grapple posts,
##                  parryable turrets, floaters overhead, an overlook up high.
##   WEST           CANYON: a 6 m pit with two tall walls - chain wallruns across while
##                  a sniper on the far rim takes shots. Fall in: chargers, climb out.
##   SOUTH          CLOSE QUARTERS: rooms, doors, slide vents (shotgun), a walkable roof
##                  with skylights: drop through and slam.
## Heights/gaps follow the player numbers: jump ~1.6 m, double ~2.9 m, ledge grab 1.6 m.

const FLOOR := preload("res://assets/materials/grid_floor.tres")
const WALL := preload("res://assets/materials/grid_wall.tres")
const RAMP := preload("res://assets/materials/grid_ramp.tres")
const PLATFORM := preload("res://assets/materials/grid_platform.tres")
const BLOCK := preload("res://assets/materials/grid_block.tres")
const TURRET := preload("res://scenes/enemies/turret.tscn")

const LAVA_RECT := Rect2(38, -26, 48, 68)   ## x, z, width, depth (top at y = 0)

var spawn := Vector3(0, 0.1, 30)
var spawn_yaw := 0.0              ## facing north (-Z), at the spire
var lava_damage := 12.0
var lava_bounce := 10.0

var _world: StaticBody3D
var _lava_mat: StandardMaterial3D
var _lava_cd := 0.0
var _player: Node3D


func _ready() -> void:
	_world = StaticBody3D.new()
	_world.name = "Geometry"
	add_child(_world)
	_lava_mat = StandardMaterial3D.new()
	_lava_mat.albedo_color = Color(1.0, 0.35, 0.08)
	_lava_mat.emission_enabled = true
	_lava_mat.emission = Color(1.0, 0.3, 0.05)
	_lava_mat.emission_energy_multiplier = 1.4
	_build()
	_enemies()


# ---------------------------------------------------------------- helpers

## A box between two corners.
func block(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: Material = BLOCK) -> void:
	var size := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	var center := Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5
	_box(Transform3D(Basis(), center), size, mat)


func _box(xf: Transform3D, size: Vector3, mat: Material) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.transform = xf
	_world.add_child(cs)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.transform = xf
	_world.add_child(mi)


## A ramp whose top surface runs from `a` to `b` (both on the walking surface).
func ramp(a: Vector3, b: Vector3, width: float) -> void:
	var dir := b - a
	var length := dir.length()
	var fwd := dir.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	var bas := Basis(side, up, -fwd)
	var center := (a + b) * 0.5 - up * 0.25
	_box(Transform3D(bas, center), Vector3(width, 0.5, length), RAMP)


## Wall running along X at z0..z1, from x_from to x_to; holes = [[x_a, x_b, hole_top], ...].
func wall_x(z0: float, z1: float, x_from: float, x_to: float, h: float, holes: Array = [], mat: Material = WALL) -> void:
	var x := x_from
	for hole: Array in holes:
		if hole[0] > x:
			block(x, 0, z0, hole[0], h, z1, mat)
		if hole[2] < h:
			block(hole[0], hole[2], z0, hole[1], h, z1, mat)
		x = hole[1]
	if x < x_to:
		block(x, 0, z0, x_to, h, z1, mat)


## Wall running along Z at x0..x1, from z_from to z_to; holes = [[z_a, z_b, hole_top], ...].
func wall_z(x0: float, x1: float, z_from: float, z_to: float, h: float, holes: Array = [], mat: Material = WALL) -> void:
	var z := z_from
	for hole: Array in holes:
		if hole[0] > z:
			block(x0, 0, z, x1, h, hole[0], mat)
		if hole[2] < h:
			block(x0, hole[2], hole[0], x1, h, hole[1], mat)
		z = hole[1]
	if z < z_to:
		block(x0, 0, z, x1, h, z_to, mat)


# ---------------------------------------------------------------- layout

func _build() -> void:
	# Ground (top y = 0), leaving out the canyon pit and the lava.
	block(-90, -1, -85, 90, 0, -26, FLOOR)       # north strip (rail lane + shore)
	block(-90, -1, 42, 90, 0, 90, FLOOR)         # south strip (close quarters)
	block(-90, -1, -26, -76, 0, 42, FLOOR)       # far west rim
	block(-48, -1, -26, 38, 0, 42, FLOOR)        # hub
	block(-76, -1, 36, -48, 0, 42, FLOOR)        # canyon south rim
	block(86, -1, -26, 90, 0, 42, FLOOR)         # east edge
	# Outer walls.
	block(-91, 0, -86, 91, 16, -85, WALL)
	block(-91, 0, 90, 91, 16, 91, WALL)
	block(-91, 0, -86, -90, 16, 91, WALL)
	block(90, 0, -86, 91, 16, 91, WALL)
	_hub()
	_rail_lane()
	_lava()
	_canyon()
	_close_quarters()


func _hub() -> void:
	# Low cover (hop over it, crouch behind it).
	block(-14, 0, 12, -8, 1.2, 13)
	block(8, 0, 12, 14, 1.2, 13)
	block(-12, 0, -14, -6, 1.2, -13)
	block(6, 0, -14, 12, 1.2, -13)
	# The spire: 2.6 (jump + climb), +4.0 (double jump + climb), pillar to 14 (grapple).
	block(-5, 0, -5, 5, 2.6, 5, PLATFORM)
	block(-3, 2.6, -3, 3, 6.6, 3, PLATFORM)
	block(-1, 6.6, -1, 1, 14, 1, BLOCK)
	block(-2, 14, -2, 2, 14.4, 2, PLATFORM)   # cap: a lookout over every district
	# Crates: climbing practice, and the way onto the close-quarters roof.
	block(18, 0, 22, 21, 1.6, 25)
	block(20, 0, -20, 23, 2.6, -17)


func _rail_lane() -> void:
	# Wall between hub and lane: two gates, and a slide gap in the middle.
	wall_x(-37, -36, -90, 90, 6.0, [[-24, -16, 0.0], [-2, 2, 1.1], [16, 24, 0.0]])
	# Staggered cover pillars down the lane.
	var cols := [-56, -40, -24, -8, 8, 24, 40, 56]
	for i in cols.size():
		var z := -66.0 if i % 2 == 0 else -54.0
		block(cols[i] - 1, 0, z - 1, cols[i] + 1, 5, z + 1)
	# West perch: 2.6 step, 5.2 step, 9 m top (jump+climb, jump+climb, double jump+climb).
	block(-73, 0, -72, -70, 2.6, -68, PLATFORM)
	block(-76, 0, -72, -73, 5.2, -68, PLATFORM)
	block(-86, 0, -76, -76, 9.0, -62, BLOCK)
	# East balcony for the snipers (5 m).
	block(70, 0, -82, 86, 5.0, -70, BLOCK)
	ramp(Vector3(62, 0, -74), Vector3(70, 5, -74), 3.0)


func _lava() -> void:
	block(LAVA_RECT.position.x, -1, LAVA_RECT.position.y, LAVA_RECT.end.x, 0, LAVA_RECT.end.y, _lava_mat)
	# Hub side: a 3 m wall (jump + climb over) with a gate onto a safe step.
	wall_z(36, 38, -26, 42, 3.0, [[0, 6, 0.0]])
	block(38, 0, -2, 44, 1.0, 8, PLATFORM)        # entry step
	# Islands.
	block(48, 0, 5, 53, 1.5, 10, PLATFORM)
	block(56, 0, -8, 60, 3.0, -4, PLATFORM)
	block(66, 0, 12, 71, 1.5, 17, PLATFORM)
	block(62, 0, 22, 64, 5.5, 24, PLATFORM)       # pillar: double jump + climb from the island
	# Grapple posts (tall, thin).
	block(54, 0, -22, 56, 14, -20)
	block(77, 0, -2, 79, 14, 0)
	block(50, 0, 18, 52, 14, 20)
	# Wallrun route along the south edge: start island, wall, middle island, end island.
	block(38, 0, 28, 44, 1.0, 33, PLATFORM)
	block(44, 0, 34, 74, 8.0, 35, WALL)
	block(56, 0, 28, 60, 1.5, 32, PLATFORM)
	block(74, 0, 28, 80, 2.0, 33, PLATFORM)
	# Overlook (8 m): grapple or blast jump up from the end island.
	block(78, 0, 34, 86, 8.0, 42, BLOCK)


func _canyon() -> void:
	block(-76, -7, -26, -48, -6, 36, FLOOR)       # pit floor (6 m down)
	# Two tall parallel walls: run along one, kick to the other.
	block(-69, -6, -18, -68, 7, 28, WALL)
	block(-57, -6, -18, -56, 7, 28, WALL)
	# Rest stops between the walls.
	block(-64, -6, 14, -61, 0, 17, PLATFORM)
	block(-64, -6, -4, -61, 1, -1, PLATFORM)
	# The way out of the pit (south-west ramp).
	ramp(Vector3(-73, -6, 18), Vector3(-73, 0, 35.5), 5.0)
	# Sniper tower on the far rim.
	block(-86, 0, 2, -80, 4, 8, BLOCK)


func _close_quarters() -> void:
	var h := 5.0
	# Outer walls (doors on the hub side).
	wall_x(44, 45, -34, 34, h, [[-22, -18, 3.0], [18, 22, 3.0]])
	wall_x(83, 84, -34, 34, h)
	wall_z(-35, -34, 44, 84, h)
	wall_z(34, 35, 44, 84, h)
	# Inner walls: doors (3 m) and slide vents (1 m).
	wall_z(-11, -10, 45, 83, h, [[50, 53, 3.0], [72, 75, 1.0]])
	wall_z(10, 11, 45, 83, h, [[52, 55, 3.0], [70, 73, 1.0]])
	wall_x(63, 64, -34, 34, h, [[-26, -22, 3.0], [-2, 2, 1.0], [22, 26, 3.0]])
	# Roof with skylights.
	var y0 := h
	var y1 := h + 0.5
	block(-35, y0, 44, 35, y1, 56, PLATFORM)
	block(-35, y0, 62, 35, y1, 70, PLATFORM)
	block(-35, y0, 76, 35, y1, 84, PLATFORM)
	block(-35, y0, 56, -17, y1, 62, PLATFORM)
	block(-11, y0, 56, 11, y1, 62, PLATFORM)
	block(17, y0, 56, 35, y1, 62, PLATFORM)
	block(-35, y0, 70, -3, y1, 76, PLATFORM)
	block(3, y0, 70, 35, y1, 76, PLATFORM)
	# Crates up to the roof.
	block(-30, 0, 39, -27, 2.6, 43)
	block(27, 0, 39, 30, 2.6, 43)


# ---------------------------------------------------------------- enemies

func _enemies() -> void:
	# Hub: two shield brutes by the spire, a sniper on its second tier, a pair of chargers.
	_add(Bulwark.new(), Vector3(-14, 0, -4))
	_add(Bulwark.new(), Vector3(14, 0, -4))
	_add(Lancer.new(), Vector3(2, 6.6, 2))
	_add(Rusher.new(), Vector3(-20, 0, 20))
	_add(Rusher.new(), Vector3(20, 0, 18))
	_add(Wisp.new(), Vector3(-20, 9, -18))
	# Rail lane: chargers at the far end (they come in a line), snipers on the balcony,
	# a brute in the middle of the lane.
	for i in 4:
		_add(Rusher.new(), Vector3(48 + i * 3.0, 0, -60 + (i % 2) * 2.0))
	_add(Lancer.new(), Vector3(78, 5, -76))
	_add(Lancer.new(), Vector3(74, 5, -73))
	_add(Bulwark.new(), Vector3(0, 0, -60))
	# Lava: floaters overhead, turrets on islands.
	_add(Wisp.new(), Vector3(56, 8, 0))
	_add(Wisp.new(), Vector3(70, 9, 6))
	_add(Wisp.new(), Vector3(62, 9, -16))
	_turret(Vector3(58, 3, -6))
	_turret(Vector3(68.5, 1.5, 14.5))
	# Canyon: chargers on the pit floor, a sniper on the far rim.
	_add(Rusher.new(), Vector3(-62, -6, 5))
	_add(Rusher.new(), Vector3(-60, -6, 25))
	_add(Lancer.new(), Vector3(-83, 4, 5))
	# Close quarters: chargers in the rooms.
	_add(Rusher.new(), Vector3(-22, 0, 54))
	_add(Rusher.new(), Vector3(0, 0, 54))
	_add(Rusher.new(), Vector3(22, 0, 74))
	_add(Rusher.new(), Vector3(-22, 0, 76))
	_add(Rusher.new(), Vector3(0, 0, 78))


func _add(c: Critter, at: Vector3) -> void:
	var holder := get_node_or_null("Enemies")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Enemies"
		add_child(holder)
	c.position = at + Vector3.UP * 0.05
	holder.add_child(c)


func _turret(at: Vector3) -> void:
	var t := TURRET.instantiate() as Node3D
	t.position = at
	add_child(t)


# ---------------------------------------------------------------- lava

func _physics_process(delta: float) -> void:
	_lava_cd -= delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	if _lava_cd <= 0.0 and in_lava(p) and (_player as CharacterBody3D).is_on_floor():
		_lava_cd = 0.4
		_player.call("take_hit", lava_damage, Vector3.ZERO, "lava")
		var v: Vector3 = (_player as CharacterBody3D).velocity
		_player.call("launch", Vector3(v.x, lava_bounce, v.z))


func in_lava(p: Vector3) -> bool:
	return LAVA_RECT.has_point(Vector2(p.x, p.z)) and p.y < 0.3
