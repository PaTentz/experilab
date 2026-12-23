class_name DebugViz
extends Node
## Debug lines in the world, drawn with the Debug Draw 3D addon: where shots went, hitboxes, attack zones, enemies' routes. The
## Lab makes it: its switches are the section "Debug" there (and the console's `viz` command). All off, it draws nothing.

@export_group("Debug Draw")
@export var show_shots := false         ## draws every shot as a line: red = hit an enemy, yellow = hit the level, grey = missed
@export var shot_duration := 1.5   ## how long shot lines stay visible, in seconds
@export var show_velocity := false      ## draws arrows at your feet: green = where you're moving, cyan = where your keys are pushing
@export var show_wall_probes := false   ## draws the four checks that find walls for wall-running and wall-kicks, as far as they reach (Wall-Run Reach)
@export var show_hitboxes := false      ## draws enemy hitboxes and the line where head shots start
@export var show_ground_normal := false   ## draws an arrow showing the slope of the ground under you
@export var show_nav := false          ## draws the floor enemies can walk on (blue edges) and each walker's route (orange = going around something)

@export_group("Boss Attacks")
## Red = where a boss attack can hit you right now (only while it can).
## Green ring at your feet: most attacks check that point, shots check a body this wide.
@export var show_attack_zones := false:   ## shows where a boss attack can hit you: red while it can. A green ring at your feet shows the point most attacks check
	set(v):
		show_attack_zones = v
		_sync_zones()

var _player: Player
var _gun: Node
var _nav_edges := PackedVector3Array()   # edges of the shown navmesh, built once per bake
var _nav_mesh: NavigationMesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player == null:
			return
		_gun = _player.gun
		if _gun != null and _gun.has_signal("shot"):
			_gun.connect("shot", _on_shot)
	if not _player.is_inside_tree():   # scene reload in progress
		return
	if not (show_velocity or show_wall_probes or show_ground_normal or show_hitboxes or show_attack_zones or show_nav):   # (show_shots draws as the gun says: _on_shot)
		return

	var _cfg := DebugDraw3D.new_scoped_config().set_thickness(0.0)   # thin 1 px lines (default is volumetric)
	var p := _player
	# Low and slightly ahead, so first-person view sees them on the floor instead of through them.
	var center := p.global_position + Vector3.UP * 0.15

	if show_velocity:
		var v := p.velocity
		if v.length() > 0.1:
			DebugDraw3D.draw_arrow(center, center + Vector3(v.x, 0.0, v.z) * 0.25, Color(0.2, 1.0, 0.3), 0.15, true)
		var wish := p.keys_way()
		if wish != Vector3.ZERO:
			DebugDraw3D.draw_arrow(center, center + wish.normalized() * 1.5, Color(0.3, 0.9, 1.0), 0.12, true)

	if show_wall_probes:
		var wall_n: Vector3 = p.wallrun.last_wall_normal
		var reach := (p.collider.shape as CapsuleShape3D).radius + p.wallrun.wallrun_reach
		for d: Vector3 in [p.global_basis.x, -p.global_basis.x, -p.global_basis.z, p.global_basis.z]:
			var hit := wall_n != Vector3.ZERO and d.dot(-wall_n) > 0.7
			DebugDraw3D.draw_line(center, center + d * reach, Color(1.0, 0.3, 0.2) if hit else Color(0.6, 0.6, 0.6))
		if wall_n != Vector3.ZERO:
			DebugDraw3D.draw_arrow(center, center + wall_n * 1.2, Color(1.0, 0.5, 0.1), 0.15, true)

	if show_ground_normal and p.is_on_floor():
		var foot := p.global_position + Vector3.UP * 0.05
		DebugDraw3D.draw_arrow(foot, foot + p.get_floor_normal() * 1.0, Color(0.8, 0.4, 1.0), 0.1, true)

	if show_hitboxes:
		for t: Node in Combat.enemies(get_tree()):
			if not Combat.is_alive(t):
				continue
			var cap := Combat.hit_capsule(t)
			var r := float(cap[2])
			DebugDraw3D.draw_sphere(cap[0], r, Color(1.0, 1.0, 0.3))
			DebugDraw3D.draw_sphere(cap[1], r, Color(1.0, 1.0, 0.3))
			DebugDraw3D.draw_line(cap[0], cap[1], Color(1.0, 1.0, 0.3))
			if t.has_method("get_weak_spot"):
				var ws: Array = t.call("get_weak_spot")
				if not ws.is_empty():
					DebugDraw3D.draw_sphere(ws[0], ws[1], Color(1.0, 0.4, 0.1))
			elif t.get("head_height") != null:
				var c := (t as Node3D).global_position
				var head_y := c.y + float(t.get("head_height"))
				DebugDraw3D.draw_line(Vector3(c.x - 0.7, head_y, c.z), Vector3(c.x + 0.7, head_y, c.z), Color(1.0, 0.5, 0.1))

	if show_attack_zones:
		_draw_zones(p)

	if show_nav:
		_draw_nav()


func _on_shot(from: Vector3, to: Vector3, hit_target: bool, hit_world: bool) -> void:
	if not show_shots:
		return
	var _cfg := DebugDraw3D.new_scoped_config().set_thickness(0.0)
	var color := Color(1.0, 0.2, 0.2) if hit_target else (Color(1.0, 0.9, 0.3) if hit_world else Color(0.6, 0.6, 0.6))
	# The ray really starts at the eye; begin drawing 1.5 m out so it reads as a line, not a wall.
	var start := from + (to - from).limit_length(1.5)
	DebugDraw3D.draw_line(start, to, color, shot_duration)
	if hit_target or hit_world:
		DebugDraw3D.draw_sphere(to, 0.06, color, shot_duration)


# ---------------------------------------------------------------- boss attacks

func _sync_zones() -> void:
	AttackZones.on = show_attack_zones


func _draw_zones(p: Player) -> void:
	for z: Dictionary in AttackZones.live():
		var col := Color(1.0, 0.2, 0.2)
		var c: Vector3 = z["c"]
		match z["k"]:
			"cyl":
				DebugDraw3D.draw_cylinder_ab(c, c + Vector3.UP * float(z["h"]), z["r"], col)
			"line":
				DebugDraw3D.draw_cylinder_ab(c, z["to"], z["r"], col)
			"sphere":
				DebugDraw3D.draw_sphere(c, z["r"], col)
			"box":
				DebugDraw3D.draw_box(c, Quaternion.IDENTITY, z["s"], col, true)
	# You: most checks use your feet, shots use a body this wide.
	var feet := p.global_position + Vector3.UP * 0.03
	var dodge := p.dash.is_untouchable() or p.is_spared()
	var you := Color(0.6, 0.6, 0.6) if dodge else Color(0.3, 1.0, 0.45)
	_circle(feet, Projectile.PLAYER_RADIUS, you)
	DebugDraw3D.draw_line(feet - Vector3.RIGHT * 0.15, feet + Vector3.RIGHT * 0.15, you)
	DebugDraw3D.draw_line(feet - Vector3.FORWARD * 0.15, feet + Vector3.FORWARD * 0.15, you)


func _circle(at: Vector3, r: float, col: Color, from := 0.0, to := TAU) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n := maxi(8, int(48.0 * (to - from) / TAU))
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		pts.append(at + Vector3(cos(a), 0.0, sin(a)) * r)
	if r > 0.01:
		DebugDraw3D.draw_line_path(pts, col)
	return pts


# ---------------------------------------------------------------- pathfinding

func _draw_nav() -> void:
	var region: NavigationRegion3D = null
	for r: Node in get_tree().current_scene.find_children("Nav", "NavigationRegion3D", true, false):
		region = r as NavigationRegion3D
	if region != null and region.navigation_mesh != null:
		var nm := region.navigation_mesh
		if nm != _nav_mesh or _nav_edges.is_empty():   # (re)built: collect its edges once
			_nav_mesh = nm
			_nav_edges.clear()
			var v := nm.get_vertices()
			for i in nm.get_polygon_count():
				var poly := nm.get_polygon(i)
				for k in poly.size():
					_nav_edges.append(v[poly[k]] + Vector3.UP * 0.05)
					_nav_edges.append(v[poly[(k + 1) % poly.size()]] + Vector3.UP * 0.05)
		if not _nav_edges.is_empty():
			DebugDraw3D.draw_lines(_nav_edges, Color(0.3, 0.6, 1.0, 0.6))
	for way in routes():
		DebugDraw3D.draw_line_path(way.path, Color(1.0, 0.55, 0.1) if way.detour else Color(0.4, 1.0, 0.5))


## The way each walker is going now.
static func routes() -> Array[NavPath]:
	var out: Array[NavPath] = []
	for f in Fighters.all():
		var walker := f.mover as WalkMover
		if walker != null and walker.nav.path.size() >= 2:
			out.append(walker.nav)
	return out
