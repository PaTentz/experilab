class_name Shed
extends Node3D
## Plays how a fighter's phase begins when it sheds (ShedDef, docs/boss_kit.md 5s): it goes limp on its blade, its hide falls off it in
## strips that lie on the floor, the light runs out of each cut in the wall into its blade and the cut goes dark, the light from above and
## the light on it alone go out, and what was under the hide goes dead and hangs off the blade. Then the fight goes on, in the dark.
## You can move all the time and nothing can hurt you; it can't be hurt either (it's dead to everybody else). Only how it looks: its
## brain, its moves and where its blade goes are as they were.

const MOTES := 48            ## the bits of light that run out of one cut
const MOTE_TIME := 0.85      ## seconds one takes from its cut into the blade
const FLOWS := 0.45          ## how much of the time it takes the light of one cut runs out of it
const NEXT_CUT := 0.12       ## ...and the next cut starts this much of the time later

var def: ShedDef
var phase: PhaseDef          ## the one that begins with it
var who: Fighter
var arena: FightArena
var _t := 0.0
var _player: Player
var _hurt_was := false
var _rig: Node               ## its body (BladeRig): what sheds and hangs
var _room: Node              ## the place (FallingFloor): what goes dark
var _pieces: Array = []      # [[when, its piece]] still to shed
var _cuts: Array[Vector3] = []
var _streams: Array[MultiMeshInstance3D] = []
var _bend: Array[Vector3] = []
var _went_dark := false
static var _dead := {}       # (a skin -> the same skin, dead: no light round its edge)


## The hide once it's off him: the same skin, no light round its edge (like the bodies hung in the wall).
static func dead_hide(skin: Material) -> Material:
	var s := skin as ShaderMaterial
	if s == null or s.get_shader_parameter(&"rim") == null:
		return skin
	if not _dead.has(s):
		var d := s.duplicate() as ShaderMaterial
		d.set_shader_parameter(&"rim", 0.0)
		_dead[s] = d
	return _dead[s]


## This phase begins that way: it's on.
static func begins(f: Fighter, p: PhaseDef) -> bool:
	if p.sheds == null or not p.sheds.on or f.arena == null or not is_instance_valid(f.arena) or f.arena.lost or Net.online():
		return false
	var s := Shed.new()
	s.def = p.sheds
	s.phase = p
	s.who = f
	s.arena = f.arena
	s.name = "Shed"
	f.steps_out()
	f.arena.add_child(s)
	return true


## As it is once it has shed, at once: no hide, its body dead under the blade, the blade full of light, the place dark (a phase begun without
## it playing: practice, the switch off; and at its end, where it's all there already).
static func settle(f: Fighter) -> void:
	var rig := rig_of(f)
	if rig != null:
		rig.call("shed_all")
		rig.set("hangs", 1.0)
		rig.set("drunk", 1.0)
	var room := room_of(f)
	if room != null:
		room.call("drink_all")


## Its body that can shed (BladeRig), or null.
static func rig_of(f: Fighter) -> Node:
	var r := f.get_node_or_null("Body/Rig")
	return r if r != null and r.has_method("shed_all") else null


## The place it's in that can go dark (FallingFloor), or null.
static func room_of(f: Fighter) -> Node:
	if f.arena == null or not is_instance_valid(f.arena):
		return null
	for n: Node in f.arena.find_children("*", "FallingFloor", true, false):
		if n.is_inside_tree():
			return n
	return null


func _ready() -> void:
	add_to_group("sheds")
	arena.last_act = true
	_player = Players.local()
	if _player != null:
		_hurt_was = _player.invulnerable
		_player.invulnerable = true
	Volley.clear_all(get_tree(), arena.all_fighters())
	if who._anim != null:
		who._anim.speed_scale = 1.0
		if who._anim.has_animation(&"end_limp"):
			who._anim.stop()
			who._anim.play(&"end_limp", -1, who._anim.get_animation(&"end_limp").length / 0.7)
	_rig = rig_of(who)
	_room = room_of(who)
	var k := _k()
	if _rig != null:
		var all: Array = _rig.call("hide_pieces")
		all.shuffle()
		for i in all.size():   # (the strips shared out among them: as many as it says in all)
			var many := def.strips / all.size() + int(i < def.strips % all.size())
			_pieces.append([(0.05 + 0.35 * i / maxf(all.size() - 1, 1)) * k, all[i], many])
	if _room != null:
		_cuts = _room.call("cut_points")
	if def.light_flows:
		for i in _cuts.size():
			_streams.append(_stream())
			_bend.append(Vector3(randf_range(-1, 1), randf_range(0.3, 1.0), randf_range(-1, 1)).normalized() * randf_range(3.0, 7.0))
	Fx.hitstop(0.1)
	Fighters.music_check()


# Its time, as a share of the 4 seconds it was made for.
func _k() -> float:
	return def.takes / 4.0


func _exit_tree() -> void:
	if _player != null and is_instance_valid(_player):
		_player.invulnerable = _hurt_was


func _physics_process(delta: float) -> void:
	if not is_instance_valid(who):
		queue_free()
		return
	_t += delta
	var k := _k()
	# The hide: piece by piece, in strips.
	while not _pieces.is_empty() and _t >= float(_pieces[0][0]):
		var p: Array = _pieces.pop_front()
		_shed(p[1], p[2])
	# The light: out of each cut into the blade, one after another. The rest goes with the last.
	var from := 0.3 * k
	if _room != null:
		for i in _cuts.size():
			var starts := from + NEXT_CUT * def.takes * i
			var gone := smoothstep(starts, starts + FLOWS * def.takes, _t) if def.light_flows else float(_t >= 0.55 * def.takes)
			_room.call("drink_cut", i, gone)
		if not _went_dark and _t >= from:
			_went_dark = true
			_room.call("drink_rest", (0.85 * def.takes - from) if def.light_flows else 0.3)
	_flow()
	if _rig != null:
		_rig.set("drunk", smoothstep(from + 0.2 * k, 0.85 * def.takes, _t))
		_rig.set("hangs", smoothstep(0.62 * def.takes, 0.95 * def.takes, _t))
	if _t >= def.takes:
		arena.last_act = false
		for s in _streams:
			s.queue_free()
		who.comes_back()
		who.enter_phase(phase)
		queue_free()


# One piece of its body: what's under the hide shows, and its strips of hide fall.
func _shed(piece: MeshInstance3D, many: int) -> void:
	if _rig == null or not is_instance_valid(piece):
		return
	var skin := dead_hide(piece.get_active_material(0))   # (the hide, before what's under it shows)
	_rig.call("shed_piece", piece)
	if not def.hide_falls:
		return
	for i in many:
		var s := Strip.new()
		s.reach = def.strips_reach
		s.stay = def.strips_stay
		s.look = skin
		s.floor_y = who.global_position.y
		arena.add_child(s)
		var box := piece.get_aabb()
		var at := piece.global_transform * (box.position + box.size * Vector3(randf(), randf(), randf()))
		var out := (at - who.global_position) * Vector3(1, 0, 1)
		out = out.normalized() if out.length() > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		s.start(at, out * randf_range(0.6, 1.8) + Vector3.UP * randf_range(0.0, 1.2))


# The bits of light, along their bent ways into the blade.
func _flow() -> void:
	if _streams.is_empty() or _rig == null:
		return
	var to: Vector3 = _rig.call("blade_middle")
	var from := 0.3 * _k()
	for i in _streams.size():
		var mm := _streams[i].multimesh
		var starts := from + NEXT_CUT * def.takes * i
		var a := _cuts[i]
		var mid := (a + to) * 0.5 + _bend[i]
		for j in MOTES:
			var born := starts + FLOWS * def.takes * 0.9 * j / MOTES
			var u := (_t - born) / MOTE_TIME
			if u < 0.0 or u > 1.0:
				mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ZERO), a))
				continue
			var e := u * u   # (it goes faster the nearer it gets: it's drawn in)
			var p := a.lerp(mid, e).lerp(mid.lerp(to, e), e)
			var size := (0.55 + 0.25 * sin(j * 2.3)) * lerpf(1.0, 0.35, e) * def.flow_brightness
			mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * size), p))


func _stream() -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.5
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.no_depth_test = false
	look.albedo_color = WallCuts.LIGHT * def.flow_brightness
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 1))
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	look.albedo_texture = g
	q.material = look
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = MOTES
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	n.global_transform = Transform3D.IDENTITY
	for j in MOTES:
		mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	return n


## A strip of its hide: it falls off, lands no farther than `reach` from where it came off, lies there `stay` seconds and sinks into the floor.
class Strip extends MeshInstance3D:
	var reach := 2.5
	var stay := 30.0
	var look: Material
	var floor_y := 0.0
	var _v := Vector3.ZERO
	var _spin := Vector3.ZERO
	var _from := Vector3.ZERO
	var _lay := 0.0          # (seconds it has lain there; below 0: still falling)
	static var _shapes: Array[Mesh] = []

	func start(at: Vector3, v: Vector3) -> void:
		if _shapes.is_empty():
			for i in 4:
				_shapes.append(_shape(0.35 + 0.18 * i, 0.07 + 0.025 * (i % 2), 0.6 + 0.5 * i))
		mesh = _shapes[randi() % _shapes.size()]
		material_override = look
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), at)
		_from = at
		_v = v
		_spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		_lay = -1.0
		add_to_group("shed_strips")

	func _physics_process(delta: float) -> void:
		if _lay < 0.0:
			_v += Vector3.DOWN * 14.0 * delta
			_v *= exp(-1.2 * delta)   # (a strip of skin: the air holds it a little)
			var p := global_position + _v * delta
			var off := (p - _from) * Vector3(1, 0, 1)
			if off.length() > reach:
				p = Vector3(_from.x, p.y, _from.z) + off.limit_length(reach)
				_v.x = 0.0
				_v.z = 0.0
			var b := global_basis.rotated(_spin.normalized(), _spin.length() * delta) if _spin.length() > 0.01 else global_basis
			if p.y <= floor_y + 0.03:
				p.y = floor_y + 0.03
				_lay = 0.0
				b = Basis(Vector3.UP, randf() * TAU)   # (it lies flat)
			global_transform = Transform3D(b.orthonormalized(), p)
			return
		_lay += delta
		if _lay > stay:
			global_position.y -= delta * 0.15
			if _lay > stay + 1.0:
				queue_free()

	# A thin strip, curled a little, `long` metres.
	static func _shape(long: float, wide: float, curl: float) -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 8
		for i in n + 1:
			var u := float(i) / n
			var a := (u - 0.5) * curl
			var c := Vector3(0, sin(a), cos(a)) * long / maxf(curl, 0.01) - Vector3(0, 0, long / maxf(curl, 0.01))
			for s: float in [-1.0, 1.0]:
				st.set_normal(Vector3(0, cos(a), -sin(a)))
				st.set_uv(Vector2(s * 0.5 + 0.5, u))
				st.set_color(Color(0.0, 1.0, 0.1, 0.0))   # (flesh.gdshader: no bone, all of it seen, a little tendon, not torn)
				st.add_vertex(c + Vector3(s * wide * (1.0 - 0.6 * absf(u - 0.5)), 0, 0))
			if i > 0:
				var b := (i - 1) * 2
				for v: int in [b, b + 1, b + 2, b + 2, b + 1, b + 3]:   # (one side: its shader draws both)
					st.add_index(v)
		return st.commit()
