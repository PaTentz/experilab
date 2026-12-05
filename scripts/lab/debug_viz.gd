extends Node
## Debug overlays drawn with the Debug Draw 3D addon. Lives under the Lab
## autoload and shows up as the Lab's "Debug" tab (and the console's `viz` command).
## Everything is off by default and costs nothing while off.

@export_group("Debug Draw")
@export var show_shots := false         ## every shot's ray: red = hit a target, yellow = world, gray = miss
@export var shot_duration := 1.5
@export var show_velocity := false      ## green = velocity, cyan = input direction
@export var show_wall_probes := false   ## the 4 wall checks used for wall-run / wall-kick
@export var show_hitboxes := false      ## target colliders + headshot line
@export var show_ground_normal := false

var _player: Node
var _gun: Node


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
	if not _player.is_inside_tree():   # scene reload in progress
		return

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
