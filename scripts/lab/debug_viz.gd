extends Node
## Debug overlays drawn with the Debug Draw 3D addon. Lives under the Lab
## autoload and shows up as the Lab's "Debug" tab (and the console's `viz` command).
## Everything is off by default and costs nothing while off.

@export_group("Debug Draw")
@export var show_shots := false         ## draws every shot as a line: red = hit an enemy, yellow = hit the level, grey = missed
@export var shot_duration := 1.5   ## how long shot lines stay visible, in seconds
@export var show_velocity := false      ## draws arrows at your feet: green = where you're moving, cyan = where your keys are pushing
@export var show_wall_probes := false   ## draws the four checks that find walls for wall-running and wall-kicks
@export var show_hitboxes := false      ## draws enemy hitboxes and the line where head shots start
@export var show_ground_normal := false   ## draws an arrow showing the slope of the ground under you
@export var show_nav := false          ## draws the floor enemies can walk on (blue edges) and each walker's route (orange = going around something)

@export_group("Boss Attacks")
## Red = where a boss attack can hit you right now (only while it can), orange = a landing / slam that just checked.
## Green ring at your feet: most attacks check that point, shots check a body this wide.
@export var show_attack_zones := false:   ## shows where a boss attack can hit you: red while it can, orange for a landing or slam that just checked. A green ring at your feet shows the point most attacks check
	set(v):
		show_attack_zones = v
		_sync_zones()
## Strip under the boss bar: yellow = wind-up, red = can hit you, cyan = open. Marks your hits taken and dodges.
@export var attack_timeline := false:   ## a strip under the boss bar: yellow = winding up, red = can hit you, cyan = open. It also marks hits you took and dodges
	set(v):
		attack_timeline = v
		_sync_zones()
		clear_timeline()
@export var timeline_seconds := 6.0     ## how many seconds of history the strip shows

var _player: Node
var _gun: Node

## Attack timeline (read by the run UI): segments [kind, start, end, label], marks [time, kind].
## Kinds: &"windup", &"hit", &"rest", &"open"; marks: &"hurt", &"dodged". Times are game seconds.
var timeline: Array = []
var timeline_marks: Array = []
var timeline_clock := 0.0
var _tl_boss: Node
var _tl_attack: StringName = &""
var _tl_landed := false        ## the current attack has already been able to hit
var _tl_tick := -1
var _nav_edges := PackedVector3Array()   ## edges of the shown navmesh, built once per bake
var _nav_mesh: NavigationMesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
		_gun = _player.get("gun")
		if _gun != null and _gun.has_signal("shot"):
			_gun.connect("shot", _on_shot)
		_player.connect("hurt", func(_a: float) -> void: _mark(&"hurt"))
		_player.connect("dodged", func() -> void: _mark(&"dodged"))
	if not _player.is_inside_tree():   # scene reload in progress
		return
	if attack_timeline and not get_tree().paused:
		_record_timeline(_delta)

	var _cfg = DebugDraw3D.new_scoped_config().set_thickness(0.0)   # thin 1 px lines (default is volumetric)
	var p := _player as CharacterBody3D
	# Low and slightly ahead, so first-person view sees them on the floor instead of through them.
	var center := p.global_position + Vector3.UP * 0.15

	if show_velocity:
		var v := p.velocity
		if v.length() > 0.1:
			DebugDraw3D.draw_arrow(center, center + Vector3(v.x, 0.0, v.z) * 0.25, Color(0.2, 1.0, 0.3), 0.15, true)
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input != Vector2.ZERO:
			var wish := p.global_basis * Vector3(input.x, 0.0, input.y)
			wish.y = 0.0
			DebugDraw3D.draw_arrow(center, center + wish.normalized() * 1.5, Color(0.3, 0.9, 1.0), 0.12, true)

	if show_wall_probes:
		var wall_n: Vector3 = p.get("last_wall_normal")
		for d: Vector3 in [p.global_basis.x, -p.global_basis.x, -p.global_basis.z, p.global_basis.z]:
			var hit := wall_n != Vector3.ZERO and d.dot(-wall_n) > 0.7
			DebugDraw3D.draw_line(center, center + d * 0.85, Color(1.0, 0.3, 0.2) if hit else Color(0.6, 0.6, 0.6))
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
	var _cfg = DebugDraw3D.new_scoped_config().set_thickness(0.0)
	var color := Color(1.0, 0.2, 0.2) if hit_target else (Color(1.0, 0.9, 0.3) if hit_world else Color(0.6, 0.6, 0.6))
	# The ray really starts at the eye; begin drawing 1.5 m out so it reads as a line, not a wall.
	var start := from + (to - from).limit_length(1.5)
	DebugDraw3D.draw_line(start, to, color, shot_duration)
	if hit_target or hit_world:
		DebugDraw3D.draw_sphere(to, 0.06, color, shot_duration)


# ---------------------------------------------------------------- boss attacks

func _sync_zones() -> void:
	Combat.zones_on = show_attack_zones or attack_timeline


func _draw_zones(p: CharacterBody3D) -> void:
	for z: Dictionary in Combat.live_zones():
		var col := Color(1.0, 0.2, 0.2) if z["tick"] == Engine.get_physics_frames() else Color(1.0, 0.6, 0.15)
		var c: Vector3 = z["c"]
		match z["k"]:
			"cyl":
				DebugDraw3D.draw_cylinder_ab(c, c + Vector3.UP * float(z["h"]), z["r"], col)
			"sphere":
				DebugDraw3D.draw_sphere(c, z["r"], col)
			"box":
				DebugDraw3D.draw_box(c, Quaternion.IDENTITY, z["s"], col, true)
			"ring":
				for y: float in [0.0, z["h"]]:
					_circle(c + Vector3.UP * y, z["r0"], col)
					_circle(c + Vector3.UP * y, z["r"], col)
			"sector":
				_sector(c, z["f"], z["r"], z["dot"], z["h"], col)
	# You: most checks use your feet, shots use a body this wide.
	var feet := p.global_position + Vector3.UP * 0.03
	var dodge := float(p.get("_iframes")) > 0.0 or bool(p.get("invulnerable"))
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


func _sector(at: Vector3, fwd: Vector3, r: float, min_dot: float, h: float, col: Color) -> void:
	var mid := atan2(fwd.z, fwd.x)
	var half := acos(clampf(min_dot, -1.0, 1.0))
	for y: float in [0.0, h]:
		var base := at + Vector3.UP * y
		var arc := _circle(base, r, col, mid - half, mid + half)
		if half < PI - 0.01:
			DebugDraw3D.draw_line(base, arc[0], col)
			DebugDraw3D.draw_line(base, arc[arc.size() - 1], col)
	for e: float in [mid - half, mid + half]:
		var o := at + Vector3(cos(e), 0.0, sin(e)) * r
		DebugDraw3D.draw_line(o, o + Vector3.UP * h, col)


func clear_timeline() -> void:
	timeline.clear()
	timeline_marks.clear()
	timeline_clock = 0.0
	_tl_attack = &""
	_tl_landed = false


func _mark(kind: StringName) -> void:
	if attack_timeline:
		timeline_marks.append([timeline_clock, kind])


func _record_timeline(delta: float) -> void:
	var boss := get_tree().get_first_node_in_group("boss") as BossBase
	if boss != _tl_boss:
		_tl_boss = boss
		clear_timeline()
	if boss == null or not boss.is_inside_tree():
		return
	timeline_clock += delta
	var danger := Combat.last_zone_tick > _tl_tick
	_tl_tick = Engine.get_physics_frames()
	var attack := boss.current_attack
	var state := boss.state_name()
	var label := ""
	if attack != _tl_attack:
		_tl_attack = attack
		_tl_landed = false
		if attack != &"" and attack != &"stunned":
			label = String(attack)
	var kind := &"rest"
	if bool(boss.get("stunned")) or state == &"staggered":
		kind = &"open"
	elif danger:
		kind = &"hit"
		_tl_landed = attack != &""
	elif attack != &"" and not _tl_landed:
		kind = &"windup"
	var last: Array = timeline.back() if not timeline.is_empty() else []
	if not last.is_empty() and last[0] == kind and label == "":
		last[2] = timeline_clock
	else:
		timeline.append([kind, timeline_clock - delta, timeline_clock, label])
	var cut := timeline_clock - timeline_seconds
	while not timeline.is_empty() and timeline[0][2] < cut:
		timeline.pop_front()
	while not timeline_marks.is_empty() and timeline_marks[0][0] < cut:
		timeline_marks.pop_front()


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
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		var np: Variant = e.get("nav")
		if np == null or not (np is RefCounted):
			continue
		var path: PackedVector3Array = np.get("path")
		if path.size() >= 2:
			DebugDraw3D.draw_line_path(path, Color(1.0, 0.55, 0.1) if bool(np.get("detour")) else Color(0.4, 1.0, 0.5))
