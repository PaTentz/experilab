class_name FallingFloor
extends Node3D
## Where the floor of a boss's hall came down (docs/boss_kit.md, 5q): cut out in one piece (LooseFloor), it fell down a shaft with you and the boss on
## it, and now it lies at the bottom, from wall to wall. Nothing falls any more: it all stands still. Put it at the middle of one of an arena's
## places: it makes the floor, the shaft over it, the cuts in its wall and the bodies sunk into it. No bodies hang there: it's a hole, only
## blackness above (the user, 2026-12-21: "where would the bodies hang......").

const ITS_LAYER := 1 << 12     ## the visual layer of the light on the boss alone (as in WallCuts)
const DEPTH := 3.0             ## how far the walls go on under the floor
const CUTS_EVERY := 9.0        ## a lit cut in its wall for every this many metres of height
const CUT_LONG := Vector2(9.0, 22.0)
const IN_WALL := 10            ## bodies sunk into the wall

## How far it is from the middle to the walls, metres: the floor goes all the way to them. It counts from the next time you get in there.
@export_range(20.0, 60.0, 0.5) var shaft := 30.0
## How high it is, from the floor to the black top, metres: you can't go past it. 30 = as high as the hall before it. It counts from the next time you get in there.
@export_range(15.0, 95.0, 0.5) var height := 30.0
## How bright it is in there between the cuts in the wall.
@export_range(0.0, 10.0, 0.05) var light := 6.0:
	set(v):
		light = v
		if _top != null:
			_top.light_energy = v * (1.0 - _drunk)
## How bright the cuts in the wall are, and the light they throw on everything. 0 = none.
@export_range(0.0, 20.0, 0.1) var light_of_cuts := 5.0:
	set(v):
		light_of_cuts = v
		_light_cuts()
## A light that falls only on the boss, from your side, so it stays the palest thing in there. 0 = it's as dark as the rest.
@export_range(0.0, 20.0, 0.1) var light_on_the_boss := 11.0

@export_group("Phase 3: in the dark")
## How much of the room's own dim light is left once the boss has drunk its light (phase 3). 0 = black.
@export_range(0.0, 1.0, 0.01) var light_left := 0.08:
	set(v):
		light_left = v
		if _drunk > 0.0:
			_dark(0.01)
@export_group("His cuts in the wall")
## His flying cuts that miss you leave a scar of pale light in the wall (phases 2 and 3, as in the hall): the longer you live, the brighter it gets.
## At the start of phase 3 their light runs into him with the rest; from then on they light it again. Off = they leave nothing.
@export var scars_of_light := true:
	set(v):
		scars_of_light = v
		_scar_settings()
## How many scars stay at most: then the oldest closes. They're gone when you try again.
@export_range(1, 80) var scars_kept := 40:
	set(v):
		scars_kept = v
		_scar_settings()
## How bright the scars themselves are. 0 = only dark lines.
@export_range(0.0, 3.0, 0.05) var scar_brightness := 0.5:
	set(v):
		scar_brightness = v
		_scar_settings()
## How much light they throw on everything: with scars all the way round it's about this bright.
@export_range(0.0, 20.0, 0.1) var light_from_scars := 3.5:
	set(v):
		light_from_scars = v
		_scar_settings()

@export_group("Bodies in the wall")
## Bodies sunk into the wall of the shaft, part of it: of one only a back shows, of another a face, a body lying sideways, one head down.
## Only how it looks; at the start of phase 3 the light he drinks runs out of them too.
@export var bodies_in_wall := true:
	set(v):
		bodies_in_wall = v
		for b in _in_wall:
			b.visible = v
## What is sunk into the wall.
@export_storage var body: Mesh

## What the floor is made of.
@export_storage var floor_look: Surface
## What the shaft is made of.
@export_storage var wall_look: Surface

var _arena: FightArena
var _cuts: Array[MeshInstance3D] = []
var _in_wall: Array[Node3D] = []       # (the bodies in the wall, each with the stain round it)
var _in_wall_at: Array[Vector3] = []   # (the middle of each, its local)
var _lamps: Array[OmniLight3D] = []
var _top: OmniLight3D
var _on_it: OmniLight3D
var _noise := FastNoiseLite.new()
var scars: Array[MeshInstance3D] = []   ## the scars in the floor, from the hall (LooseFloor.take_scars)
var _cut_at: Array[Vector3] = []       # (the middle of each cut, its local)
var _drunk_cut: Array[float] = []      # (how much of each cut's light the boss has drunk, 0..1)
var _drunk := 0.0                      # (how much of the rest: the light from above, the light on him)
var _drink_t := -1.0
var _drink_over := 1.0
var _scars_of_light: WallCuts          # (his missed cuts, in the dark)
const DARK_MOOD := "drunk_light"


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_arena = FightArena.of(self)
	var floor_ := LooseFloor.solid(self, 0.0, shaft + 1.8, floor_look)   # (into the walls: they're rough)
	for m in scars:
		floor_.add_child(m)
		m.global_transform = Transform3D.IDENTITY
	_make_shaft()
	_on_the_wall()
	_light_it.call_deferred()
	_wake_scars.call_deferred()


# ---------------------------------------------------------------- the shaft and what's on its wall

func _make_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_ := 128
	var ys: Array[float] = [height, height * 0.55, height * 0.3, 0.0, -DEPTH]
	for y in ys:
		var open := 1.0 - smoothstep(0.35, 0.95, maxf(y, 0.0) / height)   # (its top is lost in the dark)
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
	var seen := MeshInstance3D.new()
	seen.mesh = st.commit()
	seen.material_override = wall_look.look() if wall_look != null else null
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seen.set_instance_shader_parameter(&"rides", 1.0)
	seen.set_instance_shader_parameter(&"dark_up", Vector2(0.45, 0.95) * height)   # (it goes up into the dark: you don't see where it ends)
	var wall := StaticBody3D.new()
	wall.name = "Shaft"
	wall.add_child(seen)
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
		wall.add_child(m)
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
	wall.add_child(cs)
	add_child(wall)
	var top := StaticBody3D.new()   # (the black over you is solid, as the hall's dome is)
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


# Its cuts, each with a light.
func _on_the_wall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var look := ShaderMaterial.new()
	look.shader = load("res://assets/shaders/wall_cut.gdshader")
	look.set_shader_parameter(&"gap", 0.16)
	look.set_shader_parameter(&"colour", WallCuts.LIGHT)
	look.set_shader_parameter(&"bright", 1.4)
	var many := maxi(roundi(height / CUTS_EVERY), 1)
	for i in many:
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var m := MeshInstance3D.new()
		m.mesh = _cut_mesh(a, rng.randf_range(CUT_LONG.x, CUT_LONG.y), rng.randf_range(0.1, 1.45) * (1.0 if i % 2 == 0 else -1.0), look)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.y = lerpf(0.12, 0.6, (i + rng.randf_range(0.1, 0.9)) / many) * height
		add_child(m)
		_cut_at.append(Vector3(sin(a), 0, cos(a)) * (shaft - 0.5) + Vector3.UP * m.position.y)
		_drunk_cut.append(0.0)
		var l := OmniLight3D.new()
		l.light_color = WallCuts.LIGHT
		l.light_specular = 0.3
		l.omni_range = 40.0
		l.light_energy = 0.0
		l.position = Vector3(sin(a), 0, cos(a)) * (shaft - 3.0)
		m.add_child(l)
		_cuts.append(m)
		_lamps.append(l)
	_light_cuts()
	_sink_bodies(rng)


# Bodies sunk into the wall, each its own way (a back, a face, lying, reaching out, head down), only a little of each out of the stone, a
# dark stain round it on the stone, as if it came out of it. Never more than a hand's width past where you touch the wall.
func _sink_bodies(rng: RandomNumberGenerator) -> void:
	if body == null:
		return
	var box := body.get_aabb()
	var ways: Array[Basis] = [
		Basis.IDENTITY,                                                     # its back
		Basis(Vector3.UP, PI),                                              # its face
		Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI),              # lying on its side
		Basis(Vector3.RIGHT, 0.6) * Basis(Vector3.UP, PI),                  # reaching out, its legs in the stone
		Basis(Vector3.BACK, PI) * Basis(Vector3.UP, PI),                    # head down
	]
	var dark := StandardMaterial3D.new()   # (the stain on the stone round each)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	var stain := GradientTexture2D.new()
	stain.fill = GradientTexture2D.FILL_RADIAL
	stain.fill_from = Vector2(0.5, 0.5)
	stain.fill_to = Vector2(0.5, 0.0)
	stain.gradient = Gradient.new()
	stain.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	stain.gradient.colors = PackedColorArray([Color(0.06, 0.03, 0.03, 0.92), Color(0.06, 0.03, 0.03, 0.6), Color(0.06, 0.03, 0.03, 0.0)])
	dark.albedo_texture = stain
	var round_ := 128   # (as the wall is made: each where its stone is flattest, or it would hang in a groove)
	var groove_at := func(v: int) -> float:
		var p := Vector3(sin(v * TAU / round_), 0, cos(v * TAU / round_))
		return absf(_noise.get_noise_2d(p.x * 110.0, p.z * 110.0)) * 1.6
	for i in IN_WALL:
		var best := 0
		var deep := INF
		var from := roundi((i + rng.randf_range(0.0, 0.6)) * round_ / float(IN_WALL))
		for v in range(from, from + 6):
			var g: float = groove_at.call(v) + 0.5 * (groove_at.call(v - 1) + groove_at.call(v + 1))
			if g < deep:
				deep = g
				best = v
		var a := best * TAU / round_
		var out := -Vector3(sin(a), 0, cos(a))   # (into the room)
		var along := Vector3.UP.cross(out).normalized()
		var wall := Basis(along, Vector3.UP, out)
		var size := rng.randf_range(1.0, 1.3)
		var b := (wall * ways[i % ways.size()] * Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25))).scaled(Vector3.ONE * size)
		var near := INF   # (how far into the room it goes, from its middle; and how wide and tall it is on the wall)
		var lo := Vector3.ONE * INF
		var hi := -Vector3.ONE * INF
		for k in 8:
			var c := b * box.get_endpoint(k)
			near = minf(near, -c.dot(out))
			var w := Vector3(c.dot(along), c.y, 0)
			lo = lo.min(w)
			hi = hi.max(w)
		var at := Vector3(-out.x, 0, -out.z)
		var groove: float = groove_at.call(best)
		var shows := rng.randf_range(0.45, 0.75) * (-near * 2.0)   # (how much of it is out of the stone: about half of it)
		var front := maxf(shaft + groove - shows, shaft - 0.3)   # (the most of it out of the stone; never far past where you touch the wall)
		var y := lerpf(1.2, 0.62 * height, (float(i * 7 % IN_WALL) + rng.randf()) / IN_WALL) - lo.y * 0.0
		var it := Node3D.new()
		it.position = at * (front - near) + Vector3.UP * maxf(y, -lo.y + 0.4)
		add_child(it)
		var m := MeshInstance3D.new()
		m.mesh = body
		m.basis = b
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(m)
		var mid := (lo + hi) * 0.5
		var patch := QuadMesh.new()   # (on the stone, just over it: what of it is in the stone is in the dark)
		patch.size = Vector2(hi.x - lo.x + 1.6, hi.y - lo.y + 1.6)
		patch.material = dark
		var d := MeshInstance3D.new()
		d.mesh = patch
		d.basis = Basis(along, Vector3.UP, out)
		d.position = along * mid.x + Vector3.UP * mid.y + out * (front - shaft - groove - near + 0.04)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(d)
		it.visible = bodies_in_wall
		_in_wall.append(it)
		_in_wall_at.append(it.position + Vector3.UP * mid.y + along * mid.x)


# How bright each cut is: less the nearer it is to the dark at the top.
func _light_cuts() -> void:
	for i in _cuts.size():
		var k := 1.0 - smoothstep(0.45, 0.9, _cuts[i].position.y / height)
		k *= 1.0 - _drunk_cut[i]
		_cuts[i].set_instance_shader_parameter(&"shown", k * clampf(light_of_cuts / 5.0, 0.0, 4.0))
		_lamps[i].light_energy = light_of_cuts * k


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


func _process(delta: float) -> void:
	if _drink_t >= 0.0 and _drunk < 1.0:
		_drink_t += delta
		_drunk = smoothstep(0.0, _drink_over, _drink_t)
		_top.light_energy = light * (1.0 - _drunk)
		if _scars_of_light != null:
			_scars_of_light.drink(_drunk)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _on_it != null:
		_on_it.global_position = cam.global_position + Vector3.UP * 5.0
		_on_it.light_energy = light_on_the_boss * (1.0 - _drunk)


# ---------------------------------------------------------------- phase 3: its boss drinks the light (Shed)

## Where its lit cuts are (world), in order.
func cut_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in _cut_at:
		out.append(to_global(p))
	return out


## Where the bodies in its wall are (world): the light he drinks runs out of them too.
func body_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if bodies_in_wall:
		for p in _in_wall_at:
			out.append(to_global(p))
	return out


## This much of cut `i`'s light is gone into the boss, 0..1 (never back).
func drink_cut(i: int, k: float) -> void:
	if i < 0 or i >= _drunk_cut.size() or k <= _drunk_cut[i]:
		return
	_drunk_cut[i] = clampf(k, 0.0, 1.0)
	_light_cuts()


## The rest of its light goes out over `over` seconds: the light from above, the light on the boss, the room's own dim light. Then his
## missed cuts light it again.
func drink_rest(over: float) -> void:
	if _drink_t >= 0.0:
		return
	_drink_t = 0.0
	_drink_over = maxf(over, 0.01)
	_dark(_drink_over)
	_wake_scars()
	_scars_of_light.drink(0.0)


## All of it, at once.
func drink_all() -> void:
	for i in _drunk_cut.size():
		_drunk_cut[i] = 1.0
	_light_cuts()
	if _drink_t < 0.0:
		_drink_t = 0.0
		_dark(0.01)
	_drink_over = 0.01
	_drunk = 1.0
	if _top != null:
		_top.light_energy = 0.0
	_wake_scars()
	_scars_of_light.drink(1.0)


## Has its boss drunk its light?
func drunk() -> bool:
	return _drink_t >= 0.0


func _dark(over: float) -> void:
	Skies.mood(DARK_MOOD, {}, {"ambient_energy": light_left}, 1.0e9, over, 0.3)


func _exit_tree() -> void:
	if _drink_t >= 0.0:
		Skies.end_mood(DARK_MOOD)


# The scars of light his cuts leave in the wall (WallCuts, as in the hall, but its own and not kept from try to try): from phase 2 on.
func _wake_scars() -> void:
	if _scars_of_light != null or not is_inside_tree():
		return
	var w := WallCuts.new()
	w.name = "ScarsOfLight"
	w.keeps = false
	w.radius = shaft
	w.highest = height - 1.0
	w.light_when_closed = 0.0
	w.light_on_the_boss = 0.0
	for i in 8:   # (its lamps: they light up where the scars are)
		var a := i * TAU / 8.0
		var l := OmniLight3D.new()
		l.light_color = WallCuts.LIGHT
		l.light_specular = 0.3
		l.omni_range = 30.0
		l.light_energy = 0.0
		l.position = Vector3(sin(a), 0, cos(a)) * (shaft - 5.0) + Vector3.UP * 7.0
		w.add_child(l)
	_scars_of_light = w
	_scar_settings()
	add_child(w)


func _scar_settings() -> void:
	if _scars_of_light == null:
		return
	_scars_of_light.on = scars_of_light
	_scars_of_light.cuts_kept = scars_kept
	_scars_of_light.cut_brightness = scar_brightness
	_scars_of_light.light_from_cuts = light_from_scars


## The settings that only mean something with a switch on (the Lab shows them only then).
func lab_needs() -> Dictionary:
	return {"scars_kept": {"scars_of_light": [true]}, "scar_brightness": {"scars_of_light": [true]}, "light_from_scars": {"scars_of_light": [true]}}
