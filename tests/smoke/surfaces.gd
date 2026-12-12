extends "res://tests/smoke/liquids.gd"
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Surface rules (docs/level_pieces.md): a surface file can say the hook can't catch it or you
## can't wall-run on it; pieces made of it follow, merged into a level or not, with a mark
## over their look. Lab > Game > surface_rules off: everything allowed again.

const SF_AT := Vector3(700, 0, 700)
const SF_SCRIPT := "res://scripts/levels/pieces/surface.gd"


func _surface_checks() -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var g = player.grapple
	var home: Vector3 = player.global_position
	var steel = load("res://resources/surfaces/steel.tres")
	var no_hook = load(SF_SCRIPT).new()
	no_hook.material = steel.material
	no_hook.no_hook = true
	var no_run = load(SF_SCRIPT).new()
	no_run.material = steel.material
	no_run.no_wall_run = true
	var at := SF_AT
	# A level: a floor, a no-hook wall and a plain one side by side ahead of you (faces at z -10),
	# and two long walls to run along (a no-wall-run one on your left, a plain one on your right).
	var lvl = load("res://scripts/levels/greybox.gd").new()
	lvl.position = at
	var BP = load("res://scripts/levels/pieces/box_piece.gd")
	var pieces := [
		[Vector3(0, -1, 0), Vector3(60, 1, 60), steel],
		[Vector3(-6, 0, -12), Vector3(8, 8, 4), no_hook],
		[Vector3(6, 0, -12), Vector3(8, 8, 4), steel],
		[Vector3(-1.2, 0, 10), Vector3(0.6, 6, 16), no_run],
		[Vector3(1.2, 0, 10), Vector3(0.6, 6, 16), steel],
	]
	for p: Array in pieces:
		var bp = BP.new()
		bp.position = p[0]
		bp.size = p[1]
		bp.surface = p[2]
		lvl.add_child(bp)
	root.add_child(lvl)
	await _frames(3)
	var assist: float = g.aim_assist_deg
	_put(player, at + Vector3(0, 0.05, 0))
	await _frames(3)
	# The hook: nothing to catch on the no-hook wall; the plain one catches.
	_aim_at(player, at + Vector3(-6, 3, -10))
	await _frames(2)
	var t_no: Dictionary = g._find_target()
	_aim_at(player, at + Vector3(6, 3, -10))
	await _frames(2)
	var t_yes: Dictionary = g._find_target()
	# Lab off: the no-hook wall catches again.
	lab.set_value("Lab", "surface_rules", false)
	_aim_at(player, at + Vector3(-6, 3, -10))
	await _frames(2)
	var t_off: Dictionary = g._find_target()
	lab.set_value("Lab", "surface_rules", null)
	_check("surfaces: the hook can't catch a no-hook surface (a plain one beside it catches; Lab surface_rules off: it catches)",
		t_no.is_empty() and t_yes.get("how") == "aim" and absf((t_yes.get("position", Vector3.ZERO) as Vector3).z - at.z + 10.0) < 0.05 \
		and not t_off.is_empty() and load(SF_SCRIPT).rules_on, [t_no, t_yes.get("how"), t_off.get("how")])
	# Wall-run: in the air between the two long walls, only the plain one (right) counts.
	_put(player, at + Vector3(0, 2.5, 10))
	player.rotation.y = 0.0
	await physics_frame
	player.global_position = at + Vector3(-0.5, 2.5, 10)   # 0.4 m from the no-wall-run wall's face
	var left: Vector3 = player.wallrun._find_wall()
	player.global_position = at + Vector3(0.5, 2.5, 10)    # 0.4 m from the plain wall's face
	var right: Vector3 = player.wallrun._find_wall()
	lab.set_value("Lab", "surface_rules", false)
	player.global_position = at + Vector3(-0.5, 2.5, 10)
	var left_off: Vector3 = player.wallrun._find_wall()
	lab.set_value("Lab", "surface_rules", null)
	_check("surfaces: a no-wall-run wall isn't a wall to run on or kick off (the plain one is; Lab off: it is again)",
		left == Vector3.ZERO and right.x < -0.9 and left_off.x > 0.9, [left, right, left_off])
	# The marks: a rule on draws its mark over the look (a copy: the steel file stays as it was).
	var bp_mark = BP.new()
	bp_mark.surface = no_hook
	var marked: Material = bp_mark.material()
	var plain_look: Material = steel.look()
	both_marks_check(no_hook, no_run, steel)
	_check("surfaces: a rule draws its mark over the piece's look; a surface without rules looks as before",
		marked != steel.material and marked.next_pass != null and marked.next_pass.get_shader_parameter("across") == Vector3(1, 1, 1) \
		and plain_look == steel.material and steel.material.next_pass == null, [marked, plain_look])
	bp_mark.free()
	# A piece outside a level (its own body) follows its surface's rules too.
	var lone = BP.new()
	lone.size = Vector3(8, 8, 4)
	lone.surface = no_hook
	root.add_child(lone)
	lone.global_position = at + Vector3(0, 0, -30)
	await _frames(2)
	_put(player, at + Vector3(0, 0.05, -20))
	await _frames(2)
	_aim_at(player, at + Vector3(0, 3, -28))
	await _frames(2)
	var t_lone: Dictionary = g._find_target()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var cam: Transform3D = player.camera.global_transform
	var seen := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.origin, cam.origin - cam.basis.z * 30.0))
	_check("surfaces: a piece outside any level (its own body) follows its surface's rules too",
		t_lone.is_empty() and not seen.is_empty() and load(SF_SCRIPT).of(seen["collider"], seen["shape"]) == no_hook, [t_lone, seen.get("collider")])
	lone.queue_free()
	lvl.queue_free()
	await _frames(2)
	# A miss brushing a block's rim: snags on a plain block's top, flies on past a no-hook one.
	var snag_got := []
	var hang0: bool = g.hold_to_hang
	g.hold_to_hang = false   # (else a throw with the key not held comes straight back)
	for s in [steel, no_hook]:
		var gnd := _test_box(Vector3(500, -0.5, -20), Vector3(60, 1, 90))
		var blk = BP.new()
		blk.size = Vector3(8, 6, 4)
		blk.surface = s
		root.add_child(blk)
		blk.global_position = Vector3(500, 0, -12)   # face at z -10, top at 6 m
		g.aim_assist_deg = 0.0
		_put(player, Vector3(500, 0.05, 0))
		await _frames(int(g.cooldown * 60.0) + 5)
		_aim_at(player, Vector3(500, 6.35, -10))
		await _frames(2)
		var misses0: int = g.misses
		g.fire()
		var caught := false
		for i in 40:
			await physics_frame
			caught = caught or g.is_pulling()
		snag_got.append([caught, g.last_catch, g.misses - misses0])
		g.release()
		blk.queue_free()
		gnd.queue_free()
		await _frames(2)
	_check("surfaces: a miss brushing a plain block's rim snags on its top; past a no-hook block it flies on and misses",
		snag_got[0][0] and snag_got[0][1] == "snag" and not snag_got[1][0] and snag_got[1][2] == 1, snag_got)
	g.aim_assist_deg = assist
	g.hold_to_hang = hang0
	# A real wall-run (the movement test's run: forward, jump, a long wall 0.6 m to your right):
	# along a plain wall you run, along a no-wall-run wall you don't.
	var ran := []
	for s in [steel, no_run]:
		var wall = BP.new()
		wall.size = Vector3(0.4, 10, 30)
		wall.surface = s
		root.add_child(wall)
		wall.global_position = SF_AT + Vector3(0.8, 0, -14)
		await physics_frame
		var frames := [0]
		await _mt_run(player, SF_AT + Vector3(0, 0.05, 0), 110, [[0, "press", "move_forward"], [20, "press", "jump"], [22, "release", "jump"]],
			func(_f: int) -> void: frames[0] += 1 if _mt_wallrunning(player) else 0)
		ran.append(frames[0])
		wall.queue_free()
		await physics_frame
	_check("surfaces: a real run along a plain wall wall-runs; the same run along a no-wall-run wall doesn't",
		ran[0] >= 30 and ran[1] == 0, ran)
	await _frames(2)
	player.head.rotation.x = 0.0
	_put(player, home)
	await _frames(3)


## Two rules on one surface: both marks, one over the other.
func both_marks_check(no_hook, no_run, steel) -> void:
	var both = load(SF_SCRIPT).new()
	both.material = steel.material
	both.no_hook = true
	both.no_wall_run = true
	var m: Material = both.look()
	var two: bool = m.next_pass != null and m.next_pass.next_pass != null
	_check("surfaces: two rules on one surface: both marks drawn", two and no_hook.look() != no_run.look(), [two])
