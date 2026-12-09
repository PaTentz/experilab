class_name RoostArena
extends Greybox
## MURMUR's arena, THE ROOST: a round silo over lava. A floor of 4 m tiles over a lava pit
## 7 m down, a tall wall you can wallrun, a lip round the wall at 7 m and short ledges at
## 14 m, hook cubes overhead, and three lift wells (updrafts in holes in the floor) that
## carry you out of the lava and up to the lip.
## The floor falls away as the fight goes on (MURMUR calls drop()): the outer ring in
## phase 2, half of the middle ring in phase 3. The middle disc never falls. A ring about
## to fall glows red for a moment first.
## Sizes: wall r 28 (22 m tall), floor to r ~27, middle ring r 9.5-18, outer ring r 18+.

const R := 28.0            ## the wall's inner face, in metres from the middle
const WALL_H := 22.0
const TILE := 4.0          ## floor tiles are this wide
const PIT := -7.0          ## the lava's surface, under the floor
const INNER := 9.5         ## tiles nearer the middle than this never fall
const OUTER := 18.0        ## tiles from here out are the outer ring
const MID_SECTORS := 8     ## the middle ring falls in this many pie slices
const LIP_Y := 7.0
const LEDGE_Y := 14.0
const SEGMENTS := 32
const WELLS := [0.0, TAU / 3.0, TAU * 2.0 / 3.0]   ## lift well angles (r 23.5)
const WELL_R := 23.5

## group name -> {"body": StaticBody3D, "mm": MultiMeshInstance3D, "mat": material, "tiles": [Vector3], "state": "up"/"warn"/"down"}
var floor_groups := {}
var wells: Array[Vector3] = []   ## centres of the lift wells (on the floor)
var _warn := {}                  ## group -> seconds of warning left


func _build() -> void:
	add_to_group("murmur_arena")
	spawn = Vector3(0, 0.1, 18)
	lava([Rect2(-R - 1.0, -R - 1.0, R * 2.0 + 2.0, R * 2.0 + 2.0)], 10.0, 11.0, PIT)
	wall_ring(Vector3.ZERO, R, WALL_H - PIT, SEGMENTS, 1.0, WALL)
	_shift_wall_down()
	for a: float in WELLS:
		wells.append(Vector3(sin(a), 0.0, cos(a)) * WELL_R)
	_build_floor()
	# The lip round the wall at 7 m (gaps over the lift wells, so a lift goes past it) and
	# short ledges at 14 m between them.
	_ring(R - 1.5, 3.0, LIP_Y, func(a: float) -> bool: return not _near_well(a, 0.16))
	_ring(R - 1.0, 2.0, LEDGE_Y, func(a: float) -> bool: return fposmod(a + TAU / 6.0, TAU / 3.0) < TAU / 9.0)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		_hook_cube(Vector3(sin(a) * 15.0, 17.0, cos(a) * 15.0))
	for w: Vector3 in wells:
		var u := Updraft.new()
		u.height = LIP_Y + 2.5 - PIT   # from the lava to just over the lip
		u.radius = 1.8
		add_child(u)
		u.position = Vector3(w.x, PIT, w.z)


func _process(delta: float) -> void:
	for g: String in _warn.keys():
		_warn[g] = float(_warn[g]) - delta
		var grp: Dictionary = floor_groups[g]
		var mat := grp["mat"] as StandardMaterial3D
		mat.emission_energy_multiplier = 0.6 + 0.6 * sin(Time.get_ticks_msec() * 0.025)
		if float(_warn[g]) <= 0.0:
			_warn.erase(g)
			_fall(g)


# ---------------------------------------------------------------- the floor

## Names of the floor groups that can fall: "outer", "mid0".."mid7".
func group_names() -> Array[String]:
	var out: Array[String] = ["outer"]
	for i in MID_SECTORS:
		out.append("mid%d" % i)
	return out


## Start a group falling: it glows red for `warn` seconds, then drops into the lava.
func drop(group: String, warn := 1.5) -> void:
	if not floor_groups.has(group) or floor_groups[group]["state"] != "up":
		return
	floor_groups[group]["state"] = "warn"
	var mat := floor_groups[group]["mat"] as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.1)
	_warn[group] = warn
	if warn <= 0.0:
		_warn.erase(group)
		_fall(group)


func is_down(group: String) -> bool:
	return floor_groups.has(group) and floor_groups[group]["state"] == "down"


## Is there floor under this point (x/z) right now?
func floor_at(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() > R:
		return false
	var g := group_of(p)
	return g == "inner" or (g != "" and floor_groups[g]["state"] != "down" and not _in_well(p))


## Which group the tile under p belongs to ("" = a well or off the floor).
func group_of(p: Vector3) -> String:
	var c := Vector3(snappedf(p.x - TILE * 0.5, TILE) + TILE * 0.5, 0.0, snappedf(p.z - TILE * 0.5, TILE) + TILE * 0.5)
	for g: String in floor_groups:
		if (floor_groups[g]["tiles"] as Array).has(c):
			return g
	return ""


func _fall(group: String) -> void:
	var grp: Dictionary = floor_groups[group]
	grp["state"] = "down"
	var body := grp["body"] as StaticBody3D
	for c in body.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true
	var mm := grp["mm"] as Node3D
	var tw := create_tween()
	tw.tween_property(mm, "position:y", PIT - 3.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: mm.visible = false)
	Fx.shake(0.4)


func _build_floor() -> void:
	var half := int(ceil(R / TILE))
	for gx in range(-half, half):
		for gz in range(-half, half):
			var c := Vector3((gx + 0.5) * TILE, 0.0, (gz + 0.5) * TILE)
			var r := Vector2(c.x, c.z).length()
			if r > R - 1.0 or _in_well(c):
				continue
			var g := "inner"
			if r >= OUTER:
				g = "outer"
			elif r >= INNER:
				g = "mid%d" % (int(fposmod(atan2(c.x, c.z), TAU) / (TAU / MID_SECTORS)) % MID_SECTORS)
			if not floor_groups.has(g):
				floor_groups[g] = {"tiles": [], "state": "up"}
			(floor_groups[g]["tiles"] as Array).append(c)
	for g: String in floor_groups:
		_build_group(g)


## One group of tiles: its own body (so it can fall alone) and one MultiMesh (one draw).
func _build_group(g: String) -> void:
	var grp: Dictionary = floor_groups[g]
	var body := StaticBody3D.new()
	body.name = "Floor_" + g
	add_child(body)
	var mat := (FLOOR as StandardMaterial3D).duplicate() as StandardMaterial3D
	var mesh := BoxMesh.new()
	mesh.size = Vector3(TILE - 0.06, 1.0, TILE - 0.06)   # thin seams show the tiles
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var tiles: Array = grp["tiles"]
	mm.instance_count = tiles.size()
	for i in tiles.size():
		var c: Vector3 = tiles[i]
		mm.set_instance_transform(i, Transform3D(Basis(), c + Vector3.DOWN * 0.5))
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(TILE, 1.0, TILE)
		cs.shape = box
		cs.position = c + Vector3.DOWN * 0.5
		body.add_child(cs)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	grp["body"] = body
	grp["mm"] = mmi
	grp["mat"] = mat


func _in_well(p: Vector3) -> bool:
	for w: Vector3 in wells:
		if absf(p.x - w.x) < TILE * 0.75 and absf(p.z - w.z) < TILE * 0.75:
			return true
	return false


func _near_well(a: float, span: float) -> bool:
	for w: float in WELLS:
		if absf(angle_difference(a, w)) < span:
			return true
	return false


# ---------------------------------------------------------------- walls, lips, cubes

## wall_ring builds from y 0 up; this silo's wall starts down in the pit.
func _shift_wall_down() -> void:
	for c in _world.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).position.y += PIT
	for i in parts.size():
		var p: Dictionary = parts[i]
		var xf: Transform3D = p["xf"]
		xf.origin.y += PIT
		p["xf"] = xf


## A flat ring of slabs at height y, `width` wide round radius r; keep(angle) picks pieces.
func _ring(r: float, width: float, y: float, keep: Callable) -> void:
	var seg := TAU * r / SEGMENTS + 0.3
	for i in SEGMENTS:
		var a := TAU * (i + 0.5) / SEGMENTS
		if not keep.call(a):
			continue
		var xf := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * r + Vector3.UP * (y - 0.25))
		_box(xf, Vector3(seg, 0.5, width), PLATFORM)


func _hook_cube(at: Vector3) -> void:
	var h := 1.8
	block(at.x - h, at.y - h, at.z - h, at.x + h, at.y + h, at.z + h, hook_mat)
	hook_points.append(at)
