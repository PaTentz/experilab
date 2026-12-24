class_name HideStrips
extends MeshInstance3D
## All the long torn strips of hide of one body (its HideStrip markers) in the pixel look: they fly behind it as it moves, and never hang quite still. They
## stay behind it, so they don't hide what it does; they glow as its body does (red: only dodge); they fall off with the hide around them. Each is a cord of
## a few points, and the shader bends its picture along them (assets/shaders/painted/strips.gdshader). PixelLook makes them and switches them.

const MOST := 5          ## strips on one body (the shader has room for as many)
const POINTS := 8        ## of each cord
const ROWS := 28         ## how finely the picture bends along it
const COLUMNS := 4       ## ... and across it
const FALLS := 6.0       ## seconds one that came off moves; then it lies where it is...
const LIES := 30.0       ## ... until then (shed: as long as its ShedDef says)...
const SINKS := 2.0       ## ... and sinks into the floor


class Strip:
	var mark: HideStrip
	var piece: MeshInstance3D   ## what it hangs from
	var long := 3.0
	var wide := 0.36
	var drawn := 0
	var root := Vector3.ZERO    ## where that was
	var off := -1.0             ## seconds since it came off (below 0: it hangs; INF: it's gone)

	func hangs() -> bool:
		return off < 0.0

	# The hide around it is gone: what's under it shows (BladeRig.shed_piece), or the body burns away.
	func lost_its_hide() -> bool:
		return not is_instance_valid(piece) or piece.material_override != null


var who: Fighter
var _strips: Array[Strip] = []
var _p := PackedVector3Array()   # where the points are (world)
var _v := PackedVector3Array()   # ... and how fast they go
var _mat: ShaderMaterial
var _t := 0.0
var _floor := 0.0
var _lies := LIES
var _seen := false


## The strips of this one, or null: it has none.
static func of(f: Fighter) -> HideStrips:
	var marks := f.find_children("*", "HideStrip", true, false)
	return HideStrips.new(f, marks) if not marks.is_empty() else null


func _init(f: Fighter, marks: Array[Node]) -> void:
	name = "HideStrips"
	who = f
	_mat = (marks[0] as HideStrip).look.duplicate() as ShaderMaterial
	for n: Node in marks.slice(0, MOST):
		var s := Strip.new()
		s.mark = n as HideStrip
		s.piece = n.get_parent() as MeshInstance3D
		s.long = s.mark.long
		s.wide = s.mark.wide
		s.drawn = s.mark.drawn
		_strips.append(s)
	_p.resize(_strips.size() * POINTS)
	_v.resize(_strips.size() * POINTS)
	mesh = _shape(_strips.size())
	material_override = _mat
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50   # (after it has moved)
	visible = false
	add_to_group(&"hide_strips")
	_floor = f.global_position.y
	if f.feel != null:
		f.feel.glows_too(self)


func show_them(yes: bool) -> void:
	_seen = false
	visible = false
	set_process(yes)
	if yes:
		_step(0.0)   # (switched on in the Lab, the game stands still)


## How many still hang on it.
func hanging() -> int:
	return _strips.filter(func(s: Strip) -> bool: return s.hangs()).size()


func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		who = null
	for s in _strips:
		if s.hangs() and (who == null or not is_instance_valid(s.piece)):   # (nothing left to hang from)
			s.off = 0.0
		elif s.hangs() and _seen and s.lost_its_hide():
			_come_off(s)
	var here := _strips.any(func(s: Strip) -> bool: return s.hangs() and s.piece.is_visible_in_tree())
	if here and not _seen:
		for k in _strips.size():
			_hang(k)
	_seen = here
	visible = _strips.any(func(s: Strip) -> bool: return here if s.hangs() else s.off < _lies + SINKS)
	if not visible:
		return
	if delta > 0.0:
		delta = minf(delta, 1.0 / 30.0)
		_t += delta
		_move(delta)
	_draw_them()


# The hide around it is gone: it falls, if the hide does (Shed), or if it died of it. Else it was gone at once, and so is the strip (practising a later
# phase, the shedding switched off).
func _come_off(s: Strip) -> void:
	s.off = 0.0 if who.health.is_dead else INF
	for n: Node in get_tree().get_nodes_in_group(&"sheds"):
		var shed := n as Shed
		if shed.who == who:
			s.off = 0.0 if shed.def.hide_falls else INF
			_lies = shed.def.strips_stay


# Straight down from where it hangs: its body just came, or the strips were just switched on.
func _hang(k: int) -> void:
	var s := _strips[k]
	if not s.hangs():
		return
	if s.lost_its_hide():   # (it lost it before you saw it: there's no strip either)
		s.off = INF
		return
	var on := s.mark.get_global_transform_interpolated()
	s.root = on.origin
	for i in POINTS:
		_p[k * POINTS + i] = on.origin + on.basis.z.normalized() * minf(i, 2.0) * 0.15 + Vector3.DOWN * s.long * i / (POINTS - 1)
		_v[k * POINTS + i] = Vector3.ZERO


func _move(delta: float) -> void:
	var back := Vector3.BACK
	if who != null:
		back = who.global_basis.z * Vector3(1, 0, 1)
		back = back.normalized() if back.length() > 0.01 else Vector3.BACK
		if who.health.is_dead or not who.in_air():   # (out of the fight between two phases, "in the air" is an old answer: his feet are the floor)
			_floor = who.global_position.y
	for k in _strips.size():
		var s := _strips[k]
		if s.hangs():
			_fly(k, back, delta)
			continue
		s.off += delta
		if s.off < minf(FALLS, _lies):
			_fall(k, delta)
		elif s.off > _lies and s.off < _lies + SINKS:
			for i in POINTS:
				_p[k * POINTS + i].y -= delta * 0.15


# On it: held at one end, pulled along by it, a slow wave running down.
func _fly(k: int, back: Vector3, delta: float) -> void:
	var s := _strips[k]
	var first := k * POINTS
	var step := s.long / (POINTS - 1)
	var aside := Vector3.UP.cross(back)
	var on := s.mark.get_global_transform_interpolated()
	var root := on.origin
	var jump := root - s.root
	s.root = root
	if jump.length() > 3.0:   # (it's suddenly somewhere else: they come along)
		for i in POINTS:
			_p[first + i] += jump
	var was := _p.slice(first, first + POINTS)
	_p[first] = root
	_p[first + 1] = root + on.basis.z.normalized() * step
	var slow := exp(-3.2 * delta)
	for i in range(2, POINTS):
		var u := float(i) / (POINTS - 1)
		var wave := _t * 2.1 + k * 1.9 - u * 5.0
		var push := aside * sin(wave) * 5.5 * u + Vector3.UP * (sin(wave * 0.7 + 1.0) * 5.0 * u - 6.5) + back * (1.5 + 2.5 * sin(wave * 0.8)) * u
		_v[first + i] = (_v[first + i] + push * delta) * slow
		_p[first + i] += _v[first + i] * delta
	for round_ in 2:   # (each point keeps its distance from the one before)
		for i in range(2, POINTS):
			var w := _p[first + i] - _p[first + i - 1]
			var l := maxf(w.length(), 0.0001)
			var c := w * ((l - step) / l)
			if i > 2:
				_p[first + i - 1] += c * 0.5
				_p[first + i] -= c * 0.5
			else:
				_p[first + i] -= c
	var firm := 1.0 - exp(-22.0 * delta)
	for i in range(2, POINTS):
		var at := _p[first + i]
		var behind := (at - root).dot(back)
		var least := 0.10 + 0.05 * i   # (behind it, and not far out to its sides)
		if behind < least:
			at += back * (least - behind) * firm
			behind = least
		var side := (at - root).dot(aside)
		var most := 0.25 + 0.75 * behind
		if absf(side) > most:
			at -= aside * (side - signf(side) * most) * firm
		var w := at - _p[first + i - 1]
		at = _p[first + i - 1] + w * (step / maxf(w.length(), 0.0001))   # (it never stretches)
		at.y = maxf(at.y, _lowest(k))
		_p[first + i] = at
		_v[first + i] = ((at - was[i]) / delta).limit_length(30.0)


# Off it: down to the floor.
func _fall(k: int, delta: float) -> void:
	var first := k * POINTS
	var step := _strips[k].long / (POINTS - 1)
	var was := _p.slice(first, first + POINTS)
	for i in POINTS:
		_v[first + i] = (_v[first + i] + Vector3.DOWN * 14.0 * delta) * exp(-2.0 * delta)
		_p[first + i] += _v[first + i] * delta
	for i in range(1, POINTS):
		var w := _p[first + i] - _p[first + i - 1]
		var l := maxf(w.length(), 0.0001)
		var c := w * ((l - step) / l) * 0.5
		_p[first + i - 1] += c
		_p[first + i] -= c
	for i in POINTS:
		var lies := _p[first + i].y <= _lowest(k)
		if lies:
			_p[first + i].y = _lowest(k)
		_v[first + i] = (_p[first + i] - was[i]) / delta * (Vector3(0.8, 0.0, 0.8) if lies else Vector3.ONE)


# How low it can lie: each a little over the one before, or two that lie on each other would flicker.
func _lowest(k: int) -> float:
	return _floor + 0.03 + 0.012 * k


func _draw_them() -> void:
	if who != null:
		global_position = who.global_position + Vector3(0, 1.5, 0)
	var there := PackedVector3Array()
	there.resize(_p.size())
	for i in _p.size():
		there[i] = _p[i] - global_position
	var box := AABB(there[0], Vector3.ZERO)   # (where they are: those on the floor stay there as he goes on, and Godot draws only what's in here)
	for p in there:
		box = box.expand(p)
	custom_aabb = box.grow(1.0)
	var kinds := PackedVector3Array()
	for s in _strips:
		kinds.append(Vector3(s.wide if s.off < _lies + SINKS else 0.0, s.drawn, float(s.hangs())))   # (gone: no width, so nothing of it is drawn while others are still there. One on the floor doesn't glow with its body: there's nothing to dodge there)
	_mat.set_shader_parameter(&"points", there)
	_mat.set_shader_parameter(&"kinds", kinds)
	_mat.set_shader_parameter(&"aside", who.global_basis.x.normalized() if who != null else Vector3.RIGHT)
	var glow := get_meta(&"glow") as StandardMaterial3D if has_meta(&"glow") else null   # (what lies over its body now: FighterFeel)
	var c := glow.albedo_color if glow != null else Color(0, 0, 0, 0)
	var feel := who.feel if who != null else null
	_mat.set_shader_parameter(&"red", AttackColors.painted_red(feel.burn_now()) if feel != null else 0.0)   # (only as he burns: another light on him can be reddish too)
	_mat.set_shader_parameter(&"red_colour", AttackColors.painted_colour())
	_mat.set_shader_parameter(&"glow", Color(0, 0, 0, 0) if feel != null and feel.burns_with(glow) else c)


# Flat ribbons; the shader puts them where they are.
static func _shape(many: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in many:
		for r in ROWS + 1:
			for c in COLUMNS + 1:
				st.set_normal(Vector3.BACK)
				st.set_uv(Vector2(c / float(COLUMNS), r / float(ROWS)))
				st.set_uv2(Vector2(k, 0))
				st.add_vertex(Vector3(c * 0.05, r * -0.1, k * 0.1))
		for r in ROWS:
			for c in COLUMNS:
				var a := k * (ROWS + 1) * (COLUMNS + 1) + r * (COLUMNS + 1) + c
				var b := a + COLUMNS + 1
				for v: int in [a, a + 1, b, b, a + 1, b + 1]:
					st.add_index(v)
	return st.commit()
