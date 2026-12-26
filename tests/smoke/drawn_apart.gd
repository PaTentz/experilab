extends "res://tests/helpers/suite.gd"
## The picture is drawn on a processor core of its own (Project Settings > Rendering > Driver > Threads > Thread Model: Separate): what that needs of our scripts.
## (Whether it draws the same, and holds: bash tests/perf/apart.sh, hidden, about a minute.)

const RIGHT := {   ## what asks the renderer something back all the same, and why that's fine
	"scripts/fx/paint_told.gd": "it asks where the picture is made",
	"scripts/third_person/third_person_see_through.gd": "it asks where the picture is made",
	"scripts/projectiles/spread.gd": "only when the Lab changes how many there may be",
	"scripts/projectiles/cut_slit.gd": "once, as it's cut",
	"scripts/enemies/bodies/deepmouth_remains.gd": "once, as it dies",
	"scripts/enemies/bodies/big_mouth_rig.gd": "once, as it's thrown",
	"scripts/game/hitch_watch.gd": "only after a frame that was slow already",
}


func sections() -> Array:
	return [
		section("apart", "Drawing on a core of its own: swarms glide by themselves, nobody waits for the renderer", func() -> void: await _apart_checks()),
	]


func _apart_checks() -> void:
	await _swarm_checks()
	_told_checks()
	_rules()


func _at(x: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))


func _swarm_checks() -> void:
	var S = load("res://scripts/fx/swarm.gd")
	var was: bool = S.apart
	S.apart = true
	var m = S.new()
	m.mesh = BoxMesh.new()
	m.make_room(3)
	await physics_frame
	for i in 3:
		m.put_at_once(i, _at(10.0 * i))
	var stands: float = m.seen_at(1, 0.5).origin.x
	S._before_picture()
	await physics_frame
	m.put(0, _at(50.0))
	m.put(0, _at(4.0))   # (twice in a step: it's on its way from where it was before it)
	m.put_at_once(2, _at(80.0))
	var half: float = m.seen_at(0, 0.5).origin.x
	var jumped: float = m.seen_at(2, 0.1).origin.x
	S._before_picture()
	m.put(0, _at(8.0))   # (put again between two steps, with the picture made already)
	var later: float = m.seen_at(0, 0.5).origin.x
	var gliding: int = S._gliding.count(m)
	await physics_frame
	S._before_picture()   # (nothing was put anywhere in this step)
	var rests: float = m.seen_at(0, 0.1).origin.x
	_check("drawn apart: what a swarm puts somewhere glides there from where it was a step ago, what jumps doesn't, and it rests when nothing is put any more",
		is_equal_approx(stands, 10.0) and is_equal_approx(half, 2.0) and is_equal_approx(jumped, 80.0) and is_equal_approx(later, 4.0) and gliding == 1
		and is_equal_approx(rests, 8.0) and S._gliding.count(m) == 0, [stands, half, jumped, later, gliding, rests, S._gliding.count(m)])

	for i in 20:   # (the window is down: nobody draws)
		await physics_frame
		m.put(i % 3, _at(100.0 + i))
	var owed: int = m._due.size()
	S._before_picture()
	var here: Array = range(3).map(func(i: int) -> float: return m.seen_at(i, 1.0).origin.x)
	_check("drawn apart: with nobody drawing for a while a swarm doesn't pile up what it owes, and all are where they belong afterwards",
		owed <= S.MOST_DUE and m._due.is_empty() and here == [118.0, 119.0, 117.0], [owed, m._due.size(), here])

	var red := Color(1, 0, 0, 0)
	await physics_frame
	m.instance_count = 0
	m.use_custom_data = true
	m.make_room(2)
	m.put_at_once(0, _at(1.0))
	m.tell(0, Color(0, 1, 0, 0))
	m.jump(0)
	var at_once: Color = m.heard_at(0, 0.1)
	await physics_frame
	m.tell(0, red)
	var between: Color = m.heard_at(0, 0.25)
	await physics_frame
	S._before_picture()
	var then: Color = m.heard_at(0, 0.1)
	_check("drawn apart: what a swarm tells a paint goes over within the step too, and stays; what jumps hears it at once; who was told nothing hears nothing",
		at_once == Color(0, 1, 0, 0) and between.is_equal_approx(Color(0.25, 0.75, 0, 0)) and then == red and m.heard_at(1, 0.5) == Color(0, 0, 0, 0), [at_once, between, then, m.heard_at(1, 0.5)])

	var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var wide: float = S.between(_at(0.0), turned, 0.5, true).basis.x.length()
	_check("drawn apart: what turns fast stays as big as it is, half way between two steps", is_equal_approx(wide, 1.0), [wide])
	S.apart = was


# What one thing's paint is told, another hears too.
func _told_checks() -> void:
	var T = load("res://scripts/fx/paint_told.gd")
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = "shader_type spatial; instance uniform float shift = 0.0; instance uniform float over = 0.0; void fragment() { ALBEDO = vec3(shift + over); }"
	var both: Array[MeshInstance3D] = []
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = BoxMesh.new()
		m.material_override = paint
		root.add_child(m)
		both.append(m)
	both[0].set_instance_shader_parameter(&"shift", 3.0)
	T.copy(both[0], both[1], [&"shift"] as Array[StringName])
	var heard: Variant = both[1].get_instance_shader_parameter(&"shift")
	_check("drawn apart: a slice, a shadow or what's left of something looks like it (its paint is told the same)", heard == 3.0, [heard])
	for m in both:
		m.queue_free()


# What would make the game wait for the picture every frame, or end it: looked for in the scripts themselves.
func _rules() -> void:
	var asks := RegEx.create_from_string("\\.(get_instance_shader_parameter|instance_geometry_get_shader_parameter\\w*|get_instance_transform|get_instance_custom_data|get_instance_color|multimesh_get_aabb|viewport_get_measured_render_time\\w*)\\(")
	var moves := RegEx.create_from_string("\\.(set_instance_transform|reset_instance_physics_interpolation|reset_instances_physics_interpolation)\\(")
	var waits: PackedStringArray = []
	var glides: PackedStringArray = []
	for path in _scripts("res://scripts"):
		var code := FileAccess.get_file_as_string(path)
		var short := path.trim_prefix("res://")
		if asks.search(code) != null and not RIGHT.has(short):
			waits.append(short)
		if moves.search(code) != null and short != "scripts/fx/swarm.gd" and not short.begins_with("scripts/levels/") and not "PHYSICS_INTERPOLATION_MODE_OFF" in code:
			glides.append(short)
	_check("drawn apart: no script asks the renderer something back while you play (PaintTold tells it on without asking): the game would stand still till the picture is done", waits.is_empty(), waits)
	_check("drawn apart: many small things that move each step are a Swarm (put, jump), not a plain MultiMesh: two cores on the same numbers can end the game", glides.is_empty(), glides)


func _scripts(folder: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".gd"):
			out.append(folder + "/" + f)
	for d in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder + "/" + d))
	return out
