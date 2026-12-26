extends "res://tests/helpers/suite.gd"
## The picture is drawn on a processor core of its own (Project Settings > Rendering > Driver > Threads > Thread Model: Separate): what that needs of our scripts.
## (Whether it draws the same, and holds: bash tests/perf/apart.sh, hidden, about a minute.)

const RIGHT := {   ## the functions that ask the renderer something back all the same, and why that's fine
	"scripts/fx/paint_told.gd: _copy": "it asks where the picture is made",
	"scripts/fx/paint_told.gd: _follow": "it asks where the picture is made",
	"scripts/third_person/third_person_see_through.gd: _ask_room": "it asks where the picture is made",
	"scripts/projectiles/cut_slit.gd: floor_goes": "once, as the floor it's in goes",
	"scripts/enemies/bodies/deepmouth_remains.gd: take": "once, as it dies",
	"scripts/game/hitch_watch.gd: report": "only after a frame that was slow already",
}


func sections() -> Array:
	return [
		section("apart", "Drawing on a core of its own: swarms glide by themselves, nobody waits for the renderer", func() -> void: await _apart_checks()),
	]


func _apart_checks() -> void:
	_check("drawn apart: the game's own setting is to draw on a core of its own (their yes, 2026-12-26)", ProjectSettings.get_setting("rendering/driver/threads/thread_model") == 2)
	await _swarm_checks()
	_told_checks()
	await _goes_in_turn()
	_comes_with_the_picture()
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

	await physics_frame
	m.put(0, _at(3.0))
	S._before_picture()   # (handed over: the other core may be reading these from now on)
	var over_there: Array = [m._who, m._from, m._to, m._said_from, m._said_to]
	var as_it_was: Array = over_there.map(func(l: Variant) -> Variant: return l.duplicate())
	m.put_at_once(1, _at(9.0))
	m.tell(0, Color(0, 0, 1, 0))
	_check("drawn apart: what was handed over for a picture stays as it is, whatever is put or told after it (or the other core reads what moves)",
		over_there == as_it_was and m._who.size() == 2, [as_it_was, over_there, m._who])

	m.make_room(2)
	await physics_frame
	m.put(1, _at(6.0))
	var grows: Transform3D = m.seen_at(1, 0.5)
	_check("drawn apart: one that was never put anywhere grows out of nothing, as with Godot's own gliding", is_equal_approx(grows.basis.x.length(), 0.5), [grows])

	var node := MultiMeshInstance3D.new()
	root.add_child(node)
	m.drawn_by(node)
	var with_it: Array = [m._does_glide()]
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	with_it.append(m._does_glide())
	node.queue_free()
	_check("drawn apart: a swarm whose node has its Physics Interpolation off is where it's put at once (the Witness's burn marks)", with_it == [true, false], with_it)

	ResourceSaver.save(m, "user://a_swarm.tres")
	var again := ResourceLoader.load("user://a_swarm.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as MultiMesh
	DirAccess.remove_absolute("user://a_swarm.tres")
	_check("drawn apart: a swarm saved with a scene in Godot loads again (an error here fails the section)", again != null and again.get_script() == S and again.instance_count == 2, [again])

	var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	S.between(S.NOWHERE, turned, 0.5, true)   # (no error: what has no size has no turn)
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
	var told := {}
	var followed: Array = []
	for shift: float in [5.0, 5.0, 7.0]:
		both[0].set_instance_shader_parameter(&"shift", shift)
		both[0].set_instance_shader_parameter(&"over", 1.0)
		T.follow(both[0].get_instance(), both[1].get_instance(), told, [&"over"] as Array[StringName])
		followed.append(RenderingServer.instance_geometry_get_shader_parameter(both[1].get_instance(), &"shift"))
	var kept: Variant = RenderingServer.instance_geometry_get_shader_parameter(both[1].get_instance(), &"over")
	_check("drawn apart: the shadow of what you see through hears every change of its shape, and nothing of its colours", followed == [5.0, 5.0, 7.0] and kept != 1.0, [followed, kept])
	for m in both:
		m.queue_free()


# Particles come into sight right before a picture is made: at any other moment Godot waits for the one being drawn.
func _comes_with_the_picture() -> void:
	var W = load("res://scripts/fx/with_the_picture.gd")
	var S = load("res://scripts/fx/swarm.gd")
	var was: bool = S.apart
	var them: Array[Node3D] = []
	for i in 4:
		them.append(GPUParticles3D.new())
		them[i].visible = false
		root.add_child(them[i])
	var seen := func() -> Array: return them.slice(0, 3).map(func(p: Node3D) -> bool: return p.visible)
	S.apart = true
	for p in them:
		W.shows(p, true)
		W.shows(p, true)   # (said every frame)
	W.shows(them[1], false)
	var waits: Array = seen.call()
	var hooked: bool = RenderingServer.frame_pre_draw.is_connected(W._now)
	them[3].free()
	RenderingServer.frame_pre_draw.disconnect(W._now)   # (nobody draws here)
	W._now()
	var with_it: Array = seen.call()
	W.shows(them[0], false)
	var gone: Array = seen.call()
	S.apart = false
	W.shows(them[0], true)
	var at_once: Array = seen.call()
	S.apart = was
	_check("drawn apart: particles come into sight with the next picture and go at once; not those hidden again before it, nor one that's gone by then; without a core of its own they come at once",
		waits == [false, false, false] and hooked and with_it == [true, false, true] and gone == [false, false, true] and at_once == [true, false, true] and W._due.is_empty(), [waits, hooked, with_it, gone, at_once, W._due.size()])
	for p in them.slice(0, 3):
		p.queue_free()


# Godot 4.8 can freeze for good when a material goes in the picture it was changed in, and a texture that goes before it counts as such a change.
# (tests/perf/apart.sh 34 1 900 makers=4 makes the moment come often.)
func _goes_in_turn() -> void:
	var L = load("res://scripts/fx/let_go.gd")
	L._a_picture()   # (what others left behind)
	L._a_picture()
	L._a_picture()
	var shader := Shader.new()
	shader.code = "shader_type spatial; uniform sampler2D skin; void fragment() { ALBEDO = texture(skin, UV).rgb; }"
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var on_mesh := StandardMaterial3D.new()
	var over := ShaderMaterial.new()
	over.shader = shader
	var skins: Array = []
	for i in 2:
		skins.append(ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)))
	on_mesh.albedo_texture = skins[0]
	over.set_shader_parameter(&"skin", skins[1])
	mesh.material = on_mesh
	node.mesh = mesh
	node.material_override = over
	root.add_child(node)
	var held: Array = [over, on_mesh, skins[0], skins[1]].map(func(r: Resource) -> WeakRef: return weakref(r))
	over = null
	on_mesh = null
	mesh = null
	skins.clear()
	root.remove_child(node)
	node.free()
	var there := func() -> Array: return held.map(func(r: WeakRef) -> bool: return r.get_ref() != null)
	var went: Array = [there.call()]
	for i in 4:
		L._a_picture()
		went.append(there.call())
	_check("drawn apart: what a node that's gone was drawn with stays for the next picture, then its materials go, and their textures a picture after them",
		went == [[true, true, true, true], [true, true, true, true], [false, false, true, true], [false, false, false, false], [false, false, false, false]], went)
	var alone := _in_its_own(shader)
	root.add_child(alone)
	var kept := StandardMaterial3D.new()
	L.later(kept)
	var left: Array = [weakref(alone.material_override), weakref(kept)]
	kept = null
	alone.queue_free()
	await process_frame
	var still: Array = left.map(func(r: WeakRef) -> bool: return r.get_ref() != null)
	for i in L.NO_PICTURE + 4:
		await process_frame
	_check("drawn apart: it goes by itself, with every picture, and also while none is made (the tests make none); so does what somebody gives to later()",
		still == [true, true] and left.all(func(r: WeakRef) -> bool: return r.get_ref() == null) and RenderingServer.frame_pre_draw.is_connected(L._is_drawn), [still, left.map(func(r: WeakRef) -> bool: return r.get_ref() != null)])
	var many: Array = []
	for i in 200:
		many.append(_in_its_own(shader))
	var from := Time.get_ticks_usec()
	for n: Node in many:
		L._out(n)
	L._a_picture()
	L._a_picture()
	L._a_picture()
	var each := (Time.get_ticks_usec() - from) / 200.0
	for n: Node in many:
		n.free()
	_check("drawn apart: letting go costs under 0.05 ms for each thing in a look of its own, with a picture of its own", each < 50.0, [snappedf(each, 0.1)])


func _in_its_own(shader: Shader) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = BoxMesh.new()
	var plain := StandardMaterial3D.new()
	plain.albedo_texture = GradientTexture2D.new()
	(n.mesh as BoxMesh).material = plain
	var m := ShaderMaterial.new()
	m.shader = shader
	n.material_override = m
	return n


# What would make the game wait for the picture every frame, or end it: looked for in the scripts themselves.
func _rules() -> void:
	var asks := RegEx.create_from_string("\\.(get_instance_shader_parameter|instance_geometry_get_shader_parameter\\w*|get_instance_transform|get_instance_custom_data|get_instance_color|multimesh_get_aabb|viewport_get_measured_render_time\\w*)\\(")
	var moves := RegEx.create_from_string("\\.(set_instance_transform|reset_instance_physics_interpolation|reset_instances_physics_interpolation)\\(")
	var waits: PackedStringArray = []
	var glides: PackedStringArray = []
	for path in _scripts("res://scripts"):
		var code := FileAccess.get_file_as_string(path)
		var short := path.trim_prefix("res://")
		for m in asks.search_all(code):
			var where := "%s: %s" % [short, _function_at(code, m.get_start())]
			if not RIGHT.has(where) and not where in waits:
				waits.append(where)
		if moves.search(code) != null and short != "scripts/fx/swarm.gd" and not short.begins_with("scripts/levels/") and not "PHYSICS_INTERPOLATION_MODE_OFF" in code:
			glides.append(short)
	_check("drawn apart: no script asks the renderer something back while you play (PaintTold tells it on without asking): the game would stand still till the picture is done", waits.is_empty(), waits)
	_check("drawn apart: many small things that move each step are a Swarm (put, jump), not a plain MultiMesh: two cores on the same numbers can end the game", glides.is_empty(), glides)


# The function this place in it is in.
func _function_at(code: String, at: int) -> String:
	var from := code.rfind("\nfunc ", at)
	from = maxi(from, code.rfind("\nstatic func ", at))
	return code.substr(from, code.find("(", from) - from).strip_edges().trim_prefix("static ").trim_prefix("func ")


func _scripts(folder: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".gd"):
			out.append(folder + "/" + f)
	for d in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder + "/" + d))
	return out
