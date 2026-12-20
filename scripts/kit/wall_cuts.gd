class_name WallCuts
extends Node3D
## The round wall of a boss's hall keeps the cuts its flying cuts leave in it, from try to try (docs/boss_kit.md, 5p): it's black behind a
## closed wall until it's cut open, and each cut lets in a little pale, still light. The more it has tried to kill you, the more you see.
## Put it at the middle of the hall's floor; the OmniLight3Ds under it are the hall's light: the nearest cuts make them brighter.
## They never hurt, and they're no colour an attack has. They're kept with the arena's tries (FightArena.record).

const STEP := 0.5           ## metres between two places of a cut
const HALO := 0.6           ## how far to each side of a cut its glow is drawn, metres
const FALLS_IN := 7.0       ## how far into the hall you see the light, metres
const LONGEST := 8.0        ## half of the longest one, metres (the cut as wide as the hall opens only its middle)
const COMES := 1.6          ## seconds until a new one is as bright as it gets
const AFTER_BURNING := 2.0  ## ...and where a burning line is, that goes first (seconds)
const LOWEST := 0.3
const ITS_LAYER := 1 << 12  ## the visual layer of the light on the boss alone
const FULL := 2.5           ## about this many cuts by a lamp and it's nearly as bright as it gets
const LIGHT := Color(0.52, 0.38, 0.95)   ## the light in his cuts (2026-12-21): violet, deeper and dimmer than his own purple (AttackColors.boss), so he's the brightest purple there

## Off = his cuts leave nothing in the wall, and the hall stays as dark as it is.
@export var on := true:
	set(v):
		on = v
		_again()
## How many cuts stay in the wall at most: then the oldest closes. They stay from try to try, and when you come back another day. 0 = none.
@export_range(0, 80) var cuts_kept := 40:
	set(v):
		cuts_kept = v
		_again()
## How bright the cuts themselves are. 0 = only dark lines.
@export_range(0.0, 3.0, 0.05) var cut_brightness := 0.5:
	set(v):
		cut_brightness = v
		_look()
## How much you see of the light in the air where it falls in. 0 = none.
@export_range(0.0, 1.0, 0.01) var light_in_the_air := 0.08:
	set(v):
		light_in_the_air = v
		_look()
## How bright the hall is while its wall is still closed.
@export_range(0.0, 10.0, 0.05) var light_when_closed := 1.0
## How much brighter it can get, with cuts all the way round. 0 = it stays as dark as it was.
@export_range(0.0, 20.0, 0.1) var light_from_cuts := 3.5

## A light that falls only on the boss, from your side, so it stays the palest thing in there however dark the hall is. 0 = it's as dark as the rest.
@export_range(0.0, 20.0, 0.1) var light_on_the_boss := 4.0
## The bodies hanging high up in the dark. They only hang there.
@export var bodies := true:
	set(v):
		bodies = v
		_hang()

@export_storage var radius := 32.0    # how far the wall is from the middle, metres (the hall's shape: no setting)
@export_storage var highest := 22.0   # the cuts stay under this height, metres: over it the roof bends in

static var _scripted := {}      # (a test run keeps them here, not with yours: an arena's scene -> its cuts)
static var _line_look: ShaderMaterial
static var _air_look: ShaderMaterial

var _drinking := false   # (its light has begun to run out: drink())
var keeps := true                        ## (set by whoever makes it) off = its cuts are its own and gone on the next try (phase 3's dark room)
var _own: Array = []
var _arena: FightArena
var _shown: Array[MeshInstance3D] = []   # (one for each in list(), in the same order)
var _ready_now := false
var _on_it: OmniLight3D


## The one in the place of this arena you're in now (null: its wall keeps nothing).
static func of(arena: Node) -> WallCuts:
	if arena == null or not is_instance_valid(arena):
		return null
	for n: Node in arena.find_children("*", "WallCuts", true, false):
		if n.is_inside_tree():
			return n
	return null


## One of its fighter's cuts ended there: it stays, if that's the wall.
static func mark(shot: KitShot, hit: Dictionary) -> void:
	if shot.def.long <= 0.0 or absf((hit["normal"] as Vector3).y) > 0.5 or not is_instance_valid(shot.shooter) or not shot.shooter is Fighter:
		return
	var w := of((shot.shooter as Fighter).arena)
	if w != null:
		w.add(hit["position"], shot.half_long(), shot.def.shape, shot.def.slit != null and shot.def.slit.on)


func _ready() -> void:
	if _line_look == null:
		_line_look = ShaderMaterial.new()
		_line_look.shader = load("res://assets/shaders/wall_cut.gdshader")
		_air_look = ShaderMaterial.new()
		_air_look.shader = load("res://assets/shaders/wall_cut_air.gdshader")
		_line_look.set_shader_parameter(&"colour", LIGHT)
		_air_look.set_shader_parameter(&"colour", LIGHT)
	_arena = FightArena.of(self)
	for l in lamps():
		l.light_color = LIGHT
	_hang.call_deferred()
	for l in lamps():
		l.light_energy = light_when_closed
	for i in 2:   # (the wall is there for a ray only then)
		await get_tree().physics_frame
		if not is_inside_tree():   # (its arena went on to its next place)
			return
	_ready_now = true
	_light_it()
	_again()
	_light(1.0e6)


# The light on the boss alone: its meshes are on one more layer, and only that one is lit. (Where it is: _follow.)
func _light_it() -> void:
	var f := _arena.main_fighter() if _arena != null else null
	if f == null:
		return
	for m: VisualInstance3D in f.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= ITS_LAYER
	_on_it = OmniLight3D.new()
	_on_it.name = "OnTheBoss"
	_on_it.light_cull_mask = ITS_LAYER
	_on_it.light_color = Color(0.86, 0.9, 1.0)
	_on_it.light_specular = 0.2
	_on_it.light_energy = 0.0
	_on_it.omni_range = 90.0
	_on_it.omni_attenuation = 0.3   # (about as bright all over the hall)
	_on_it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arena.add_child(_on_it)


# Over your shoulder. While it comes in it's dark: a black shape in the light of its hole.
func _follow(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _on_it == null or cam == null:
		return
	_on_it.global_position = cam.global_position + Vector3.UP * 5.0
	var coming := Run.current != null and Run.current.way_in != null
	_on_it.light_energy = move_toward(_on_it.light_energy, 0.0 if coming else light_on_the_boss, delta * light_on_the_boss * 3.0 + 0.001)


func _hang() -> void:
	if _arena != null:
		for n: Node in _arena.get_children():
			if n is HangingBodies:
				(n as Node3D).visible = bodies


func lamps() -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for n in get_children():
		if n is OmniLight3D:
			out.append(n)
	return out


## The cuts in this wall, oldest first: each [which way from the middle (radians), how high, half of it along the wall, half of it up, its shape (ShotDef.shape)].
func list() -> Array:
	if _arena == null:
		return []
	if not keeps:
		return _own
	if FightArena.records_path == FightArena.RECORDS_PATH and OS.get_cmdline_user_args().has("--lab-defaults"):
		return _scripted.get_or_add(_arena.scene_file_path, [])
	var r := _arena.record()
	if not r.has("wall_cuts") or not r["wall_cuts"] is Array:
		r["wall_cuts"] = []
	return r["wall_cuts"]


## One more, where a cut this long (half of it) met the wall.
func add(at: Vector3, half: Vector3, shape := 0, after_burning := false) -> void:
	if not on or cuts_kept <= 0 or not _ready_now:
		return
	var p := to_local(at)
	var a := atan2(p.x, p.z)
	var along := global_basis.x * cos(a) - global_basis.z * sin(a)
	var h := Vector2(half.dot(along), half.y)
	if shape != 0:   # (a cross or a ring is as big as it is, whichever way it came)
		h = Vector2(half.length(), 0)
	h = h.limit_length(LONGEST)
	if h.length() < 0.5:
		return
	var cut := [snappedf(a, 0.001), snappedf(p.y, 0.01), snappedf(h.x, 0.01), snappedf(h.y, 0.01), shape]
	var mesh := _mesh(cut)
	if mesh == null:
		return
	var all := list()
	all.append(cut)
	_show(mesh, false, AFTER_BURNING if after_burning else 0.0)
	while all.size() > cuts_kept:
		all.pop_front()
		_shown.pop_front().queue_free()


# Every one in the list anew.
func _again() -> void:
	if not _ready_now:
		return
	for m in _shown:
		m.queue_free()
	_shown.clear()
	if not on:
		return
	var all := list()
	while all.size() > cuts_kept:
		all.pop_front()
	for i in range(all.size() - 1, -1, -1):
		var ok: bool = all[i] is Array and (all[i] as Array).size() == 5 and (all[i] as Array).all(func(x: Variant) -> bool: return x is float or x is int)
		if not ok or _mesh(all[i]) == null:
			all.remove_at(i)
	for c: Array in all:
		_show(_mesh(c), true, 0.0)


func _show(mesh: ArrayMesh, at_once: bool, wait: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.set_instance_shader_parameter(&"shown", 1.0 if at_once else 0.0)
	m.set_meta(&"shown", 1.0 if at_once else -wait / COMES)
	add_child(m)
	_shown.append(m)
	_look()
	set_process(true)


func _look() -> void:
	if _line_look != null:
		_line_look.set_shader_parameter(&"bright", cut_brightness)
		_air_look.set_shader_parameter(&"power", light_in_the_air)


func _process(delta: float) -> void:
	_follow(delta)
	for m in _shown:
		var k: float = m.get_meta(&"shown")
		if k < 1.0:
			k = minf(k + delta / COMES, 1.0)
			m.set_meta(&"shown", k)
			m.set_instance_shader_parameter(&"shown", smoothstep(0.0, 1.0, maxf(k, 0.0)))
	_light(delta * 2.0)


## The light of the cuts in it now runs out (into its boss: phase 3), this much of it, 0..1: they stay as dark lines and light nothing.
## The first call says which; cuts made after it light as ever.
func drink(k: float) -> void:
	for m in _shown:
		if not m.has_meta(&"drunk"):
			if _drinking:
				continue
			m.set_meta(&"drunk", 0.0)
		var was: float = m.get_meta(&"drunk")
		if k > was:
			m.set_meta(&"drunk", k)
			m.set_instance_shader_parameter(&"drunk", k)
	_drinking = true


## How open the wall is by a lamp there (local), 0..1.
func openness(at: Vector3) -> float:
	var a := atan2(at.x, at.z)
	var n := 0.0
	var all := list()
	for i in mini(_shown.size(), all.size()):
		n += maxf(1.0 - absf(angle_difference(a, float(all[i][0]))) / deg_to_rad(70.0), 0.0) * clampf(float(_shown[i].get_meta(&"shown")), 0.0, 1.0) \
			* (1.0 - float(_shown[i].get_meta(&"drunk", 0.0)))
	return 1.0 - exp(-n * 2.0 / FULL)


func _light(step: float) -> void:
	for l in lamps():
		l.light_energy = move_toward(l.light_energy, light_when_closed + (light_from_cuts * openness(l.position) if on and cut_brightness > 0.0 else 0.0), step)


# ---------------------------------------------------------------- their meshes

# Its lines on the wall, flat: round the wall and up, metres from its middle.
static func lines_of(half: Vector2, shape: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if shape == 2:
		var ring := PackedVector2Array()
		var n := maxi(ceili(TAU * half.length() / STEP), 12)
		for i in n + 1:
			ring.append(half.rotated(TAU * i / n))
		out.append(ring)
		return out
	for turn: float in (KitShot.CROSS if shape == 1 else [0.0]):
		var h := half.rotated(deg_to_rad(turn))
		var n := maxi(ceili(h.length() * 2.0 / STEP), 2)
		var line := PackedVector2Array()
		for i in n + 1:
			line.append(h * (2.0 * i / n - 1.0))
		out.append(line)
	return out


# Two surfaces: the cut, laid on the wall, and the light that falls in through it. Null: the wall isn't there.
func _mesh(cut: Array) -> ArrayMesh:
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var skip: Array[RID] = []
	for b: Node in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("fighters"):
		if b is CollisionObject3D:
			skip.append((b as CollisionObject3D).get_rid())
	q.exclude = skip
	var space := get_world_3d().direct_space_state
	var sheets := [SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in sheets:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	var all := 0
	for line in lines_of(Vector2(cut[2], cut[3]), int(cut[4])):
		var long := 0.0
		for i in line.size() - 1:
			long += line[i].distance_to(line[i + 1])
		if int(cut[4]) == 2:
			long = -1.0   # (a ring has no ends)
		var along := 0.0
		var was := -1
		for i in line.size():
			if i > 0:
				along += line[i].distance_to(line[i - 1])
			var y := float(cut[1]) + line[i].y
			var a := float(cut[0]) + line[i].x / radius
			var out := Vector3(sin(a), 0, cos(a))
			var hit := {}
			if y > LOWEST and y < highest:
				q.from = to_global(out * (radius - 4.0) + Vector3.UP * y)
				q.to = to_global(out * (radius + 3.0) + Vector3.UP * y)
				hit = space.intersect_ray(q)
			if hit.is_empty():
				was = -1
				continue
			var p := to_local(hit["position"]) - out * 0.04
			var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var side := (Vector3(cos(a), 0, -sin(a)) * -way.y + Vector3.UP * way.x) * HALO
			var into := (-out + Vector3.DOWN * 0.35) * FALLS_IN
			for k in 2:
				var s: SurfaceTool = sheets[0]
				s.set_normal(-out)
				s.set_uv(Vector2(HALO if k == 1 else -HALO, along))
				s.set_uv2(Vector2(long, float(cut[0]) * 37.0 + float(cut[1])))
				s.add_vertex(p + side * (1.0 if k == 1 else -1.0))
				s = sheets[1]
				s.set_uv(Vector2(along, k))
				s.set_uv2(Vector2(long, 0))
				s.add_vertex(p + into * k)
			if was >= 0:
				for st: SurfaceTool in sheets:
					for n: int in [was, was + 1, all, all, was + 1, all + 1]:
						st.add_index(n)
				made += 1
			was = all
			all += 2
	if made == 0:
		return null
	(sheets[0] as SurfaceTool).set_material(_line_look)
	(sheets[1] as SurfaceTool).set_material(_air_look)
	var mesh := (sheets[0] as SurfaceTool).commit()
	return (sheets[1] as SurfaceTool).commit(mesh)
