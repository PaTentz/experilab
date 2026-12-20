class_name FallingFloor
extends Node3D
## The fall (docs/boss_kit.md, 5q): the floor of a boss's hall, cut out in one piece (LooseFloor), goes down a shaft with you and the boss on it. The
## floor hangs still, from wall to wall, and the shaft's wall rushes up past it (RisingWall): run on it and it carries you up. Put it at the middle
## of one of an arena's places: it makes the floor, the shaft and what goes by on it.

const ITS_LAYER := 1 << 12     ## the visual layer of the light on the boss alone (as in WallCuts)
const DEPTH := 40.0            ## how far under the floor the shaft goes: what goes by comes up from there
const CUTS_EVERY := 9.0        ## a lit cut in its wall, going by, every this many metres...
const BODIES_EVERY := 12.0     ## ...and a body
const CUT_LONG := Vector2(9.0, 22.0)

## How far it is from the middle to the walls, metres: the floor goes all the way to them. It counts from the next time you get in there.
@export_range(20.0, 60.0, 0.5) var shaft := 30.0
## How high it is, from the floor to the black top, metres: you can't go past it. 30 = as high as the hall before it. It counts from the next time you get in there.
@export_range(15.0, 95.0, 0.5) var height := 30.0
## How fast the walls rush up past you, metres a second, and so how fast they carry you up when you run on them. Less = calmer to look at, and the walls take you up slower. 0 = you hang still.
@export_range(0.0, 60.0, 0.5) var fall_speed := 16.0:
	set(v):
		fall_speed = v
		if _wall != null:
			_wall.speed = v
## How high over the floor the walls carry you, metres. More = you get higher above the boss.
@export_range(0.0, 50.0, 0.5) var walls_carry_to := 12.0:
	set(v):
		walls_carry_to = v
		_heights()
## The lines of air rushing up round you. 0 = none, more = more of them.
@export_range(0.0, 1.0, 0.05) var air_lines := 0.4:
	set(v):
		air_lines = v
		if _air != null:
			_air.visible = v > 0.0
			(_air.material_override as ShaderMaterial).set_shader_parameter(&"bright", v)
## The bodies hanging along the wall, going by. They only hang there.
@export var bodies := true:
	set(v):
		bodies = v
		for b in _hung:
			b.visible = v
## How bright it is in there between the cuts in the wall.
@export_range(0.0, 10.0, 0.05) var light := 6.0:
	set(v):
		light = v
		if _top != null:
			_top.light_energy = v
## How bright the cuts in the wall are as they go by, and the light they throw on everything. 0 = none.
@export_range(0.0, 20.0, 0.1) var light_of_cuts := 5.0
## A light that falls only on the boss, from your side, so it stays the palest thing in there. 0 = it's as dark as the rest.
@export_range(0.0, 20.0, 0.1) var light_on_the_boss := 11.0

## What the floor is made of.
@export_storage var floor_look: Surface
## What the shaft is made of.
@export_storage var wall_look: Surface
## What hangs along the wall.
@export_storage var body: Mesh

var gone := 0.0                      ## metres fallen so far
var _wall: RisingWall
var _wall_look: MeshInstance3D
var _arena: FightArena
var _hung: Array[Node3D] = []        # (the bodies)
var _cuts: Array[MeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _going: Array = []               # (what goes by: [node, its place along the shaft])
var _air: MeshInstance3D
var _top: OmniLight3D
var _on_it: OmniLight3D
var _noise := FastNoiseLite.new()
var scars: Array[MeshInstance3D] = []   ## the scars in the floor, from the hall (LooseFloor.take_scars)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_arena = FightArena.of(self)
	var floor_ := LooseFloor.solid(self, 0.0, shaft + 1.8, floor_look)   # (into the walls: they're rough)
	for m in scars:
		floor_.add_child(m)
		m.global_transform = Transform3D.IDENTITY
	_make_shaft()
	_pass_by()
	_make_air()
	_heights()
	_light_it.call_deferred()


func _heights() -> void:
	if _wall == null:
		return
	_wall.speed = fall_speed
	_wall.full_to = global_position.y + walls_carry_to * 0.6
	_wall.gone_at = global_position.y + walls_carry_to


# ---------------------------------------------------------------- the shaft and what goes by

func _make_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_ := 128
	var ys: Array[float] = [height, height * 0.55, height * 0.3, 0.0, -DEPTH * 0.3, -DEPTH * 0.55, -DEPTH]
	for y in ys:
		var open := 1.0 - smoothstep(0.35, 0.95, absf(y) / (height if y > 0.0 else DEPTH))   # (its ends are lost in the dark)
		for i in round_ + 1:
			var a := (i % round_) * TAU / round_
			var at := Vector3(sin(a), 0, cos(a))
			var groove := absf(_noise.get_noise_2d(at.x * 110.0, at.z * 110.0)) * 1.6
			st.set_color(Color(open, 0.1, 0.1))
			st.add_vertex(at * (shaft + groove) + Vector3.UP * y)
	for r in ys.size() - 1:
		for i in round_:
			var a := r * (round_ + 1) + i
			for k: int in [a, a + round_ + 1, a + 1, a + 1, a + round_ + 1, a + round_ + 2]:
				st.add_index(k)
	st.generate_normals()
	_wall_look = MeshInstance3D.new()
	_wall_look.mesh = st.commit()
	_wall_look.material_override = wall_look.look() if wall_look != null else null
	_wall_look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall_look.set_instance_shader_parameter(&"rides", 1.0)
	_wall_look.set_instance_shader_parameter(&"dark_up", Vector2(0.45, 0.95) * height)   # (it goes up into the dark: you don't see where it ends)
	_wall = RisingWall.new()
	_wall.name = "Shaft"
	_wall.add_child(_wall_look)
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * (shaft + 4.0) * 2.0
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	lid.material = black
	for y: float in [height, -DEPTH]:   # (no sky over it or under it: it ends in black)
		var m := MeshInstance3D.new()
		m.mesh = lid
		m.position.y = y
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wall.add_child(m)
	# what you touch is smooth: flat staves, a little over a metre wide
	var faces := PackedVector3Array()
	var staves := 220
	for i in staves:
		var a := Vector3(sin(i * TAU / staves), 0, cos(i * TAU / staves)) * shaft
		var b := Vector3(sin((i + 1) * TAU / staves), 0, cos((i + 1) * TAU / staves)) * shaft
		var up := Vector3.UP * height
		var low := Vector3.DOWN * DEPTH
		faces.append_array(PackedVector3Array([a + up, a + low, b + up, b + up, a + low, b + low]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	Surface.tag(cs, wall_look)
	_wall.add_child(cs)
	add_child(_wall)
	var top := StaticBody3D.new()   # (the black over you is solid, as the hall's dome is; it stays where it is, the wall goes by it)
	top.name = "Top"
	var block := BoxShape3D.new()
	block.size = Vector3((shaft + 4.0) * 2.0, 4.0, (shaft + 4.0) * 2.0)
	var ts := CollisionShape3D.new()
	ts.shape = block
	ts.position.y = height + 2.0
	Surface.tag(ts, wall_look)
	top.add_child(ts)
	add_child(top)
	_top = OmniLight3D.new()   # (what still comes down from where you fell)
	_top.position.y = 46.0
	_top.light_color = Color(0.72, 0.8, 0.95)
	_top.light_energy = light
	_top.light_specular = 0.3
	_top.omni_range = 130.0
	_top.omni_attenuation = 0.6
	_top.shadow_enabled = true
	add_child(_top)


# Its cuts, each with a light, and the bodies: they come up out of the dark and go up into it, again and again.
func _pass_by() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/wall_cut.gdshader")
	look.set_shader_parameter(&"gap", 0.16)
	look.set_shader_parameter(&"bright", 1.4)
	var all := height + DEPTH
	var many := maxi(roundi(all / CUTS_EVERY), 1)
	for i in many:
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var m := MeshInstance3D.new()
		m.mesh = _cut_mesh(a, rng.randf_range(CUT_LONG.x, CUT_LONG.y), rng.randf_range(0.1, 1.45) * (1.0 if i % 2 == 0 else -1.0), look)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		var l := OmniLight3D.new()
		l.light_color = Color(0.7, 0.8, 1.0)
		l.light_specular = 0.3
		l.omni_range = 40.0
		l.light_energy = 0.0
		l.position = Vector3(sin(a), 0, cos(a)) * (shaft - 3.0)
		m.add_child(l)
		_cuts.append(m)
		_lamps.append(l)
		_going.append([m, (i + rng.randf_range(0.1, 0.9)) * all / many])
	if body == null:
		return
	var n := maxi(roundi(all / BODIES_EVERY), 1)
	for i in n:
		var hung := HangingBodies.new()
		hung.body = body
		hung.cord = 9.0
		hung.sway = 3.0
		hung.sway_time = 5.0
		var at := Marker3D.new()
		var a := i * 2.05 + rng.randf_range(-0.4, 0.4)
		at.position = Vector3(sin(a), 0, cos(a)) * (shaft - rng.randf_range(1.3, 2.2))
		at.rotation.y = a + PI + rng.randf_range(-0.7, 0.7)
		at.scale = Vector3.ONE * rng.randf_range(1.0, 1.5)
		hung.add_child(at)
		hung.visible = bodies
		add_child(hung)
		_hung.append(hung)
		_going.append([hung, (i + rng.randf_range(0.0, 1.0)) * all / n])


# A straight cut laid on the round wall, `long` metres, leaning `lean` radians from level.
func _cut_mesh(a: float, long: float, lean: float, look: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := ceili(long)
	var way := Vector2.from_angle(lean)
	for i in n + 1:
		var p := way * (float(i) / n - 0.5) * long
		var b := a + p.x / shaft
		var out := Vector3(sin(b), 0, cos(b))
		var side := (Vector3(cos(b), 0, -sin(b)) * -way.y + Vector3.UP * way.x) * 0.9
		for k in 2:
			st.set_normal(-out)
			st.set_uv(Vector2(0.9 if k == 1 else -0.9, long * i / n))
			st.set_uv2(Vector2(long, a * 37.0))
			st.add_vertex(out * (shaft - 0.05) + Vector3.UP * p.y + side * (1.0 if k == 1 else -1.0))
		if i > 0:
			for v: int in [i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1]:
				st.add_index(v)
	st.set_material(look)
	return st.commit()


# The air, rushing up.
func _make_air() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 220:
		var own := Vector3(rng.randf(), rng.randf(), rng.randf())
		for k: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(k)
			st.set_color(Color(own.x, own.y, own.z))
			st.add_vertex(Vector3.ZERO)
	_air = MeshInstance3D.new()
	_air.mesh = st.commit()
	_air.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/falling_air.gdshader")
	look.set_shader_parameter(&"bright", air_lines)
	_air.material_override = look
	_air.visible = air_lines > 0.0
	add_child(_air)


# The light on the boss alone (its meshes are on one more layer, and only that one is lit).
func _light_it() -> void:
	var f := _arena.main_fighter() if _arena != null else null
	if f == null:
		return
	for m: VisualInstance3D in f.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= ITS_LAYER
	_on_it = OmniLight3D.new()
	_on_it.light_cull_mask = ITS_LAYER
	_on_it.light_color = Color(0.86, 0.9, 1.0)
	_on_it.light_specular = 0.2
	_on_it.omni_range = 120.0
	_on_it.omni_attenuation = 0.3
	add_child(_on_it)


# ---------------------------------------------------------------- falling

func _process(delta: float) -> void:
	gone += fall_speed * delta
	_wall_look.set_instance_shader_parameter(&"slid", gone)
	var all := height + DEPTH
	for g: Array in _going:
		(g[0] as Node3D).position.y = fposmod(float(g[1]) + gone, all) - DEPTH
	for i in _cuts.size():   # (they come out of the dark, and go back into it: never there all at once)
		var y := _cuts[i].position.y
		var k := 1.0 - smoothstep(0.45, 0.9, absf(y) / (height if y > 0.0 else DEPTH))
		_cuts[i].set_instance_shader_parameter(&"shown", k * clampf(light_of_cuts / 5.0, 0.0, 4.0))
		_lamps[i].light_energy = light_of_cuts * k
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_air.global_position = cam.global_position
	(_air.material_override as ShaderMaterial).set_shader_parameter(&"gone", gone)
	if _on_it != null:
		_on_it.global_position = cam.global_position + Vector3.UP * 5.0
		_on_it.light_energy = light_on_the_boss
