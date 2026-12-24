class_name WayIn
extends Node3D
## Plays a boss's way into its hall (WayInDef): two cuts from behind the wall, the piece between them bursts in, it stands in the light, leaps to
## its place. Run starts it instead of the 3-2-1 and starts the fight when it's done. The hole stays, nearly dark, for that try.
## This node sits on the wall, on the floor: Y up, Z into the hall.

## When each part comes, as shares of the whole: the first cut from, to; the second from, to; the wall bursts; it leaps; it lands.
const FIRST: Array[float] = [0.10, 0.19, 0.31, 0.40, 0.57, 0.74, 0.93]
const AGAIN: Array[float] = [0.0, 0.16, 0.06, 0.24, 0.28, 0.42, 0.93]
const ROOM := 6.0        ## it lands no closer to you than this
const STANDS_AT := 0.17  ## it stands in the hole this far up it
const HIGH := 2.2        ## how high its leap is, metres
const SETTLES := 0.8     ## seconds until the light behind it is down
const SLANT := 0.16      ## the hole's top is this much of its height further to one side
const HOLE_SHADER := preload("res://assets/shaders/way_in_hole.gdshader")
const SHAFT_SHADER := preload("res://assets/shaders/way_in_light.gdshader")

# In the pixel look: the stone round the hole, and one of the empty ones that hang in the room behind it.
const STONE_PICTURE := preload("res://assets/textures/painted/blade_hall_stone.png")
const HANGING_PICTURE := preload("res://assets/textures/painted/blade_hung.png")

static var _hole_look: ShaderMaterial
static var _shaft_look: ShaderMaterial

var def: WayInDef
var who: Fighter
var arena: FightArena
var time := 3.0          ## seconds all of it takes
var landed := false

var _parts := FIRST
var _t := -1.0           # (seconds since it began, then since it landed; below 0: it doesn't know its wall yet)
var _to := Vector3.ZERO  # (where it lands)
var _facing := 0.0
var _cuts_heard := 0
var _bit := 0.0          # (seconds until its blade throws up sparks again)
var _burst := false
var _leapt := false
var _hole: MeshInstance3D
var _shaft: MeshInstance3D   # (the light that falls in through it)
var _lamp: OmniLight3D


## This arena's boss has one: it begins, and the boss is out of sight until then. Null: it starts as any other.
static func begins(a: FightArena, again: bool) -> WayIn:
	var f := a.main_fighter() if a != null else null
	if f == null or a.starts_at() > 1 or f.def.way_in == null or not f.def.way_in.on or f.health.is_dead or Net.online():
		return null
	var w := WayIn.new()
	w.name = "WayIn"
	w.def = f.def.way_in
	w.who = f
	w.arena = a
	w.time = w.def.time_after_a_death if again else w.def.time_first_try
	w._parts = AGAIN if again else FIRST
	w._to = f.global_position
	w._facing = f.rotation.y
	f.visible = false
	f.set_physics_process(false)
	var out := (w._to - a.global_position) * Vector3(1, 0, 1)
	f.global_position = w._to + (out.normalized() if out.length() > 0.5 else f.global_basis.z) * 40.0   # (behind the wall: nothing to bump into)
	a.add_child(w)
	return w


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _hole_look == null:
		_hole_look = ShaderMaterial.new()
		_hole_look.shader = HOLE_SHADER
		_shaft_look = ShaderMaterial.new()
		_shaft_look.shader = SHAFT_SHADER
		_hole_look.set_shader_parameter(&"stone_picture", STONE_PICTURE)
		_hole_look.set_shader_parameter(&"hanging", HANGING_PICTURE)
		_hole_look.set_shader_parameter(&"colour", WallCuts.LIGHT)   # (the light in his cuts)
		_shaft_look.set_shader_parameter(&"colour", WallCuts.LIGHT)


## The screen is still black: it waits.
static func waits() -> bool:
	return Transition.is_black()


## How wide the hole is there (half of it, metres), as high up as `t` (0..1): pointed at both ends.
func half_at(t: float) -> float:
	return def.width * 0.5 * pow(maxf(sin(PI * clampf(t, 0.0, 1.0)), 0.0), 0.75)


# A place on its edge (local): `t` of the way up, `side` -1 or 1 (0 = its middle).
func _on_edge(t: float, side: float) -> Vector3:
	return Vector3((t - 0.5) * SLANT * def.height + half_at(t) * side, t * def.height, 0.0)


# The wall behind its place, straight out from the middle of the hall. False: there's none.
func _find_wall() -> bool:
	var mid := arena.global_position
	var out := (_to - mid) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.5 else who.global_basis.z * Vector3(1, 0, 1)
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.SOLID
	var skip: Array[RID] = []
	for f in arena.all_fighters():
		skip.append(f.get_rid())
	for p in Players.all():
		skip.append(p.get_rid())
	q.exclude = skip
	var near := INF
	var x := Vector3.UP.cross(-out)
	for i in 7:   # (stone isn't flat and the hall is round: all of the hole lies before it)
		var t := 0.08 + 0.84 * i / 6.0
		for side: float in [-1.0, 0.0, 1.0]:
			var e := _on_edge(t, side)
			q.from = Vector3(mid.x, _to.y + e.y, mid.z) + x * e.x
			q.to = q.from + out * 80.0
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.6:
				near = minf(near, ((hit["position"] as Vector3) - mid).dot(out))
	if near == INF:
		return false
	global_transform = Transform3D(Basis(Vector3.UP.cross(-out), Vector3.UP, -out), Vector3(mid.x, _to.y, mid.z) + out * (near - 0.07))
	return true


func _build() -> void:
	_hole = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	quad.size = Vector2(def.width + SLANT * def.height + 3.0, def.height + 1.0)
	quad.center_offset = Vector3(0, quad.size.y * 0.5 - 0.1, 0)
	_hole.mesh = quad
	_hole.material_override = _hole_look
	_hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hole.set_instance_shader_parameter(&"tall", def.height)
	_hole.set_instance_shader_parameter(&"half_wide", def.width * 0.5)
	_hole.set_instance_shader_parameter(&"slant", SLANT * def.height)
	add_child(_hole)
	_shaft = MeshInstance3D.new()
	_shaft.mesh = _light_mesh()
	_shaft.material_override = _shaft_look
	_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shaft.set_instance_shader_parameter(&"power", 0.0)
	add_child(_shaft)
	_lamp = OmniLight3D.new()
	_lamp.light_color = WallCuts.LIGHT
	_lamp.light_energy = 0.0
	_lamp.omni_range = 30.0
	_lamp.light_specular = 0.3
	_lamp.position = Vector3(0, def.height * 0.5, 2.0)
	add_child(_lamp)


# The light that falls in through the hole: its outline drawn out into the hall, down to the floor.
func _light_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector3] = []
	for i in 13:
		ring.append(_on_edge(i / 12.0, 1.0))
	for i in range(11, 0, -1):
		ring.append(_on_edge(i / 12.0, -1.0))
	for i in ring.size() + 1:
		var p := ring[i % ring.size()]
		var off := p - Vector3(0, def.height * 0.5, 0)
		for k in 2:
			st.set_normal(Vector3(off.x, off.y * 0.4, 0).normalized())
			st.set_uv(Vector2(float(i) / ring.size(), k))
			st.add_vertex(p + Vector3(off.x * 0.5, -def.height * 0.35, 13.0) * k)
		if i > 0:
			var n := i * 2
			for id: int in [n - 2, n - 1, n, n, n - 1, n + 1]:
				st.add_index(id)
	return st.commit()


# When this part of it comes, seconds in.
func _at(part: int) -> float:
	return _parts[part] * time


# How far it is between two of them, 0..1.
func _share(a: int, b: int) -> float:
	return clampf((_t - _at(a)) / maxf(_at(b) - _at(a), 0.01), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(who):
		queue_free()
		return
	if _t < 0.0:
		if waits():
			return
		_t = 0.0
		if not _find_wall():
			finish()
			queue_free()
			return
		_build()
	if landed:
		_t += delta
		_settle()
		return
	var run := Run.current
	_t = maxf(_t, time - run.warmup_left) if run != null and run.way_in == self else _t + delta   # (one clock: the run starts the fight by it)
	var cut: Array[float] = [_share(0, 1), _share(2, 3)]
	_cut_wall(cut, delta)
	if not _burst:
		_glow((cut[0] + cut[1]) * 0.06)
		if _t >= _at(4):
			_bursts()
		return
	if not _leapt:
		who.global_position = to_global(_stands())
		_glow(1.0)
		if _t >= _at(5):
			_leaps()
		return
	var k := _share(5, 6)
	who.global_position = to_global(_stands()).lerp(_to, k) + Vector3.UP * HIGH * 4.0 * k * (1.0 - k)
	_glow(1.0)
	if k >= 1.0:
		_lands()


# Its two cuts, so far: what you see of them, hear, and the sparks where its point is.
func _cut_wall(cut: Array[float], delta: float) -> void:
	if _cuts_heard < 2 and _t >= _at(_cuts_heard * 2):
		_cuts_heard += 1
		Sfx.play_def(def.cut_sound, to_global(Vector3(0, def.height * 0.5, 0)))
		Fx.shake(def.thud * 0.25)
	_hole.set_instance_shader_parameter(&"cut_1", cut[0])
	_hole.set_instance_shader_parameter(&"cut_2", cut[1])
	_bit -= delta
	for i in 2:
		if cut[i] > 0.0 and cut[i] < 1.0 and _bit <= 0.0 and def.sparks != null:
			Fx.spray(def.sparks, to_global(_on_edge(1.0 - cut[i], -1.0 if i == 0 else 1.0) + Vector3(0, 0, 0.15)), global_basis.z, [Color.WHITE])
	if _bit <= 0.0:
		_bit = 0.03


# Where it stands in the hole (local).
func _stands() -> Vector3:
	return _on_edge(STANDS_AT, 0.0) + Vector3(0, 0, 0.45)


func _glow(k: float) -> void:
	_hole.set_instance_shader_parameter(&"light", k)
	_shaft.set_instance_shader_parameter(&"power", k * 0.16 if def.light > 0.0 else 0.0)
	_lamp.light_energy = def.light * k


func _bursts() -> void:
	_burst = true
	_hole.set_instance_shader_parameter(&"open", 1.0)
	Sfx.play_def(def.burst_sound, to_global(Vector3(0, def.height * 0.5, 0)))
	Fx.shake(def.thud)
	if def.stones != null:
		for i in 5:
			var at := to_global(_on_edge(0.12 + 0.19 * i, 0.0) + Vector3(0, 0, 0.4))
			Fx.spray(def.stones, at, (global_basis.z + Vector3.UP * 0.25).normalized(), LastAct.LIT_STONE, 1.0, -1, 1.0, 1.0, -1.0, FloorBreak.lump())
	who.global_position = to_global(_stands())
	who.rotation.y = _facing
	who.reset_physics_interpolation()
	who.visible = true
	who.play_pose(&"in_stand", _at(5) - _at(4))


func _leaps() -> void:
	_leapt = true
	_to = _lands_at()
	var p := Players.local()
	if p != null:
		var to := p.global_position - _to
		if Vector2(to.x, to.z).length() > 0.5:
			who.rotation.y = atan2(-to.x, -to.z)
	who.play_pose(&"in_leap", _at(6) - _at(5))


# Its own place, or short of it if you stand there.
func _lands_at() -> Vector3:
	var p := Players.local()
	if p == null:
		return _to
	var off := (_to - p.global_position) * Vector3(1, 0, 1)
	if off.length() >= ROOM:
		return _to
	var back := (global_position - _to) * Vector3(1, 0, 1)   # (toward its hole, or past you into the hall if you stand before that)
	var way := back.normalized() if off.dot(back) >= 0.0 and off.length() + back.length() > ROOM + 2.0 else -back.normalized()
	for i in 12:
		if off.length() >= ROOM:
			break
		off += way
	return Vector3(p.global_position.x + off.x, _to.y, p.global_position.z + off.z)


func _lands() -> void:
	landed = true
	_t = 0.0
	who.place_at(_to)
	Sfx.play_def(def.land_sound, _to)
	Fx.shake(def.thud * 0.8)


# It's in: the light behind it goes down.
func _settle() -> void:
	var k := clampf(_t / SETTLES, 0.0, 1.0)
	_glow(lerpf(1.0, def.light_left, smoothstep(0.0, 1.0, k)))
	if k >= 1.0:
		set_physics_process(false)


## The fight starts: it's in its place, whatever was left of this.
func finish() -> void:
	if not is_instance_valid(who):
		return
	if _hole != null and not landed:   # (cut short: it's in, and the hole is there)
		_hole.set_instance_shader_parameter(&"cut_1", 1.0)
		_hole.set_instance_shader_parameter(&"cut_2", 1.0)
		_hole.set_instance_shader_parameter(&"open", 1.0)
	if not landed:
		landed = true
		_t = 0.0
		who.place_at(_to)
		who.rotation.y = _facing
		who.reset_physics_interpolation()
	who.visible = true
	who.set_physics_process(true)
	who.stand_pose()
	who.notice_if_idle()
