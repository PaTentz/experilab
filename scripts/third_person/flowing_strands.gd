class_name FlowingStrands
extends MeshInstance3D
## Hair (or strips of cloth) that hangs from a body and moves by itself, softly, as under water: it's nearly weightless, trails after her when she goes, swings
## on when she stops, and sinks back slowly to how it lies at rest, never quite still. Each strand (StrandSet) is a row of points that drag each other along; the
## shader (strands.gdshaderinc) draws the locks along them. Whoever has it calls flow() once a frame, when the body stands. It's worked out on another thread while
## the rest of the frame goes on; finish() waits for it (whoever reads where it is calls that first).

@export var strands: StrandSet   ## how each strand lies at rest, and what is drawn along them
@export var look: ShaderMaterial   ## what it's drawn with (a shader with strands.gdshaderinc)
@export var lies_on_her := true   ## it's hair: it lies on her head, her shoulders and her back, never in them. Off (cloth at her hips): only the floor stops it
@export_group("How it moves")
@export_range(0.0, 10.0, 0.1) var sinks := 2.4   ## how heavy it is. More = it hangs down and falls back sooner, 0 = it stays afloat wherever it is
@export_range(0.5, 12.0, 0.1) var thickness := 3.0   ## how thick the water is that it moves in. More = slower and softer, less = it whips about like in air
@export_range(0.0, 8.0, 0.1) var stream := 3.2   ## how strongly it's drawn out behind her as she runs (m/s: more than this it never feels, however fast she goes). More = a flag behind her, less = it hangs down her back
@export_range(0.0, 3.0, 0.05) var sways := 1.0   ## how much it sways by itself. 0 = still when she is, more = it never rests
@export_range(0.0, 3.0, 0.05) var keeps_shape := 1.0   ## how much it goes back to how it was combed. Less = looser, 0 = nothing holds it

const TAKES_ON := 30.0     ## 1/s: how quickly a point has the speed it's pulled along with (all of it at once, and the strands shiver, more the more frames a second)
const LEAST_STEPS := 180.0  ## steps a second, at least: it moves the same however many frames a second there are
const FALLING := 0.6      ## how much of the stream it feels from below
const OPENS := Vector2(2.0, 2.0)   ## m/s: falling, the water also goes outward from her head, most in the middle of a strand, and back down round its end: it opens and curls, each strand its own way
const SLIDES := 1.0        ## m/s: hair thrown over her face slides off it again, round the side it belongs to
const AS_ONE := 60.0       ## m/s2: in the air gravity slows and pulls down all of her, her hair too: up to this much of a change goes through both at once. (Only her, and it's flung over her head at the top of every jump)
const LANDS := 0.85        ## how much of that goes through a cloth at once as she lands (it would be pulled straight down like a rod)
const FLUNG := Vector2(2.2, 12.0)   ## m/s: how hard a sudden change of how fast she goes flings it: forward past her as she stops (x), back behind her as she's off (y). The rest of that change it goes along with
const FORGETS := 5.0       ## 1/s: ...and how soon it can be flung as hard again
const TOGETHER := Vector2(0.8, 2.2)   ## m/s of stream: from y on all of it flows as one, in long waves down to its ends; under x every strand sways its own way
const RUSH := Vector3(18.0, 45.0, 0.9)   ## m/s: faster than x (a dash) the stream gets stronger, up to z times more at y
const LOOSER := 0.65       ## how much less it keeps to how it was combed as it streams behind her...
const FACE := Vector3(-0.03, 1.5, 0.6)   ## ...but what grows before x (m behind her neck's middle), round her face, keeps to it more (y times more), and feels that much less of the stream (z)
const LIFTS := Vector2(0.7, 2.6)   ## m/s: it never goes up past her faster than x (thrown up by a jump, a cut or a slam it would stand on end), falling fast than y
const BOWED := Vector4(-0.7, -0.2, 0.55, 0.92)   ## how far up the top of her head points (1 = straight up): under w her hair starts to hang, from z on it does; past y (head over heels) it goes with her
const LEVEL := Vector2(0.45, 0.85)   ## ...and how level a line through her ears has to be for it (1 = level)
const SOFT := 0.6          ## how much a strand's bends are rounded as it's drawn (1 = most)
const TURNS_BACK := 0.7    ## how quickly its outer side faces away from her again (0.7: 35 degrees from one point to the next, or less)
const TORN := 7.0          ## metres in one frame: she was put somewhere else, it goes along
const SKULL := Vector3(0.0, 0.128, 0.004)         ## the middle of her head, from her neck
const SKULL_WIDE := Vector3(0.084, 0.108, 0.102)   ## ...and how far it goes each way: no hair goes into it
const TRUNK := Vector3(0.150, 0.0, 0.135)          ## half as wide and half as deep as her chest and back are
const SHOULDERS := 0.065   ## ...and how much wider her shoulders

var size := 1.0            ## how big she is
var afloat := 0.0          ## 0..1: she's really in water: it has no weight at all and floats out behind her
var floor_at := -INF       ## how high the floor under her feet is, in the world (-INF: she's in the air)

var _at := PackedVector3Array()      ## where every point is, in the world
var _goes := PackedVector3Array()    ## ...and how fast it goes
var _apart := PackedFloat32Array()   ## how far each point is from the one before it
var _picture: Image
var _texture: ImageTexture
var _from := Transform3D.IDENTITY    ## where they hung last frame...
var _trunk := Transform3D.IDENTITY   ## ...and where her chest was
var _felt := Vector3.ZERO     ## how the water goes by her (m/s)
var _clock := 0.0
var _waves := 0.0             ## where the waves are that run down all of it as she runs
var _flung := Vector3.ZERO    ## how much of her last changes of speed it has been flung by (m/s)
var _speed := Vector3.ZERO    ## how fast she went last frame
var _task := -1               ## the work on it that is going on (-1: none)
var _size := 1.0              ## (what it goes by, while size and floor_at may change)
var _floor := -INF
var _afloat := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if strands == null:
		return
	mesh = strands.mesh
	extra_cull_margin = 0.5
	var n := strands.points.size()
	_at.resize(n)
	_goes.resize(n)
	_apart.resize(n)
	for i in n:
		_apart[i] = strands.points[i].distance_to(strands.points[i - 1]) if i % strands.per != 0 else 0.0
	@warning_ignore("integer_division")
	var rows := n / strands.per
	_picture = Image.create_empty(strands.per, rows * 2, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_picture)
	var own := look.duplicate() as ShaderMaterial   # (each body has its own strands)
	own.set_shader_parameter(&"strands", _texture)
	own.set_shader_parameter(&"strand_points", strands.per)
	own.set_shader_parameter(&"strand_count", rows)
	material_override = own
	RenderingServer.frame_pre_draw.connect(finish)


func _exit_tree() -> void:
	finish()


## `from`: what they hang on (her neck's joint), in the world; `trunk`: her chest's joint, they lie on it. `at_once`: she was put somewhere, they hang at rest.
func flow(from: Transform3D, trunk: Transform3D, delta: float, at_once: bool) -> void:
	if strands == null or delta <= 0.0 and not at_once:
		return
	finish()
	_size = size
	_floor = floor_at
	_afloat = afloat
	global_transform = Transform3D(Basis.IDENTITY, from.origin)
	_task = WorkerThreadPool.add_task(_works.bind(from, trunk, delta, at_once), true, "her hair")


## It's where flow() was told to take it, and drawn there.
func finish() -> void:
	if _task == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_texture.update(_picture)


# (on another thread: nothing in here touches the node or the picture on the graphics card)
func _works(from: Transform3D, trunk: Transform3D, delta: float, at_once: bool) -> void:
	var rest := strands.points
	if at_once or from.origin.distance_to(_from.origin) > TORN * _size:
		for i in rest.size():
			_at[i] = from * rest[i]
			_goes[i] = Vector3.ZERO
		_felt = Vector3.ZERO
		_flung = Vector3.ZERO
		_speed = Vector3.ZERO
		_from = from
		_trunk = trunk
	if delta > 0.0:
		var speed := (from.origin - _from.origin) / delta
		delta = minf(delta, 0.1)
		var as_one := 0.0
		if _floor == -INF:   # (in the air)
			as_one = clampf(speed.y - _speed.y, -AS_ONE * delta, AS_ONE * delta)
		elif not lies_on_her:
			as_one = maxf(speed.y - _speed.y, 0.0) * LANDS
		if as_one != 0.0:
			for i in _goes.size():
				_goes[i].y += as_one
		_flung += Vector3(speed.x - _speed.x, 0.0, speed.z - _speed.z)
		var flat := Vector3(speed.x, 0.0, speed.z)
		var ahead := flat.normalized() if flat.length() > 1.0 else Vector3.ZERO
		var too_much := _flung - _flung.limit_length(lerpf(FLUNG.x, FLUNG.y, clampf(_flung.normalized().dot(ahead), 0.0, 1.0)))
		if too_much != Vector3.ZERO:
			for i in _goes.size():
				_goes[i] += too_much
		_flung = (_flung - too_much) * exp(-FORGETS * delta)
		_speed = speed
		var steps := maxi(ceili(delta * LEAST_STEPS - 0.1), 1)   # (few frames a second: in smaller steps, or it moves otherwise)
		for n in steps:
			var k := (n + 1.0) / steps
			_move(from if n == steps - 1 else _from.interpolate_with(from, k), trunk if n == steps - 1 else _trunk.interpolate_with(trunk, k), speed, delta / steps)
	_from = from
	_trunk = trunk
	_draw(from)


func _move(from: Transform3D, trunk: Transform3D, speed: Vector3, delta: float) -> void:
	_clock += delta
	var rest := strands.points
	var holds := strands.holds
	var per := strands.per
	var fast := speed.length()
	var rush := smoothstep(RUSH.x, RUSH.y, Vector2(speed.x, speed.z).length())
	var drawn := stream * (1.0 + 0.5 * _afloat + RUSH.z * rush)
	var felt := -speed / maxf(fast, 0.001) * drawn * (1.0 - exp(-fast / maxf(drawn, 0.01)))
	if felt.y > 0.0:
		felt.y *= FALLING   # (falling: it lifts and spreads, it doesn't stand on end)
	_felt = _felt.lerp(felt, 1.0 - exp(-lerpf(7.0, 30.0, rush) * delta))   # (a dash is over so soon: it's in it at once)
	var water := speed + _felt   # (most of it goes along with her: she never gets out of it, however fast she is)
	var together := smoothstep(TOGETHER.x, TOGETHER.y, Vector2(_felt.x, _felt.z).length())
	var sheltered := together * (1.0 - rush)
	_waves += lerpf(2.3, 6.5, together) * delta
	var strong := (0.22 + 0.27 * _felt.length()) * sways * (1.0 - 0.75 * together)
	var as_one := 0.75 * together * sways
	var across := _felt.cross(Vector3.UP).normalized() if _felt.length() > 0.2 else from.basis.x.normalized()
	var upward := across.cross(_felt).normalized() if _felt.length() > 0.2 else from.basis.z.normalized()
	var head_in := from.affine_inverse()
	var trunk_in := trunk.affine_inverse()
	var down := Vector3.DOWN * sinks * (1.0 - _afloat) * delta
	var straight := 1.0 - exp(-5.0 * delta)
	var takes_on := 1.0 - exp(-TAKES_ON * delta)
	var floor_here := _floor + 0.02
	var rises := clampf(_felt.y / maxf(stream * FALLING, 0.01), 0.0, 1.0)
	# Her head bowed (or thrown back), her hair doesn't stand out the way it's combed: it's held where it grows, and the rest hangs from there as it would from a
	# head held straight.
	var across_her := from.basis.x.normalized()
	var level := Vector3(across_her.x, 0.0, across_her.z)
	var up := from.basis.y.normalized().y
	var hangs := smoothstep(LEVEL.x, LEVEL.y, level.length()) * smoothstep(BOWED.x, BOWED.y, up) * (1.0 - smoothstep(BOWED.z, BOWED.w, up)) if lies_on_her else 0.0
	hangs *= (1.0 - rises) * (1.0 - _afloat) * (1.0 - together)   # (falling it streams up past her, however she leans; running, behind her)
	level = level.normalized()
	var straight_down := Basis(level, Vector3.UP, level.cross(Vector3.UP)) * from.basis.get_scale().x if hangs > 0.0 else from.basis
	var most_up := speed.y + lerpf(LIFTS.x, LIFTS.y, minf(rises * 3.0, 1.0))
	var open := Vector3.ZERO
	var slides := SLIDES * delta * smoothstep(0.2, 0.7, from.basis.y.normalized().y) if lies_on_her else 0.0   # (bowed deep, it hangs before her face)
	for i in rest.size():
		var hold := holds[i]
		var goal := from * rest[i]
		var falls := Vector3.ZERO
		if hangs > 0.0 and hold < 0.99:
			falls = straight_down * (rest[i] - rest[i - 1])
			goal = goal.lerp(_at[i - 1] + falls, (1.0 - hold) * hangs)
		if rises > 0.02 and i % per == 0:
			@warning_ignore("integer_division")
			open = from.basis * strands.outward[i / per]
			open = Vector3(open.x, 0.0, open.z).limit_length(1.0) * rises
		if hold > 0.99:
			_goes[i] = (goal - _at[i]) / delta
			_at[i] = goal
			continue
		var was := _at[i]
		var k := i % per
		@warning_ignore("integer_division")
		var turn := (i / per) * 2.4
		var wave := _clock * 2.3 - k * 0.75 + turn
		var here := water + (across * sin(wave) + upward * sin(wave * 0.73 + turn * 1.7)) * strong
		if as_one > 0.0:
			var runs := _waves - k * 0.62
			here += (across * sin(runs * 0.61 + 1.0) * 0.8 + upward * sin(runs)) * as_one
		var keeps := hold * 14.0 * keeps_shape
		if lies_on_her:
			if rest[i].z < FACE.x:
				here -= _felt * FACE.z * sheltered
				keeps *= 1.0 + FACE.y * sheltered
			else:
				keeps *= 1.0 - LOOSER * together
		if rises > 0.02:
			var along := k / (per - 1.0)
			var own := 1.0 + 0.45 * sin(turn * 1.3)
			here += open * OPENS.x * own * sin(PI * along) + Vector3.DOWN * OPENS.y * own * rises * along * along
		var off := here - _goes[i]
		var v := _goes[i] + off * (1.0 - exp(-(thickness + 1.8 * off.length()) * delta)) + down
		v.y = minf(v.y, most_up)
		var p := was + v * delta
		p += (goal - p) * (1.0 - exp(-keeps * delta))
		var before := _at[i - 1]
		var way := (before - _at[i - 2]).normalized() if k > 1 else (p - before).normalized()
		var far := _apart[i] * _size
		if hangs > 0.0:
			way = way.lerp(falls.normalized(), (1.0 - hold) * hangs).normalized()
		p = p.lerp(before + way * far, straight)
		p = before + (p - before).normalized() * far
		if not lies_on_her:
			p.y = maxf(p.y, floor_here)
			_goes[i] = v.lerp((p - was) / delta, takes_on)
			_at[i] = p
			continue
		if slides > 0.0:
			var q := head_in * p
			if q.z < -0.01 and q.y > -0.25 and rest[i].z > q.z + 0.05:
				p += from.basis * (Vector3(-q.z * signf(rest[i].x), 0.0, absf(q.x)).normalized() * slides)
				p = before + (p - before).normalized() * far
		for again in 2:   # (pushed out it would be too far from the one before it: back to its length, and out once more)
			var out := p
			var q := head_in * p - SKULL   # (not into her head...)
			var deep := (q / SKULL_WIDE).length()
			if deep < 1.0:
				out = from * (SKULL + q / maxf(deep, 0.05))
			q = trunk_in * out   # (...nor into her back and shoulders)
			if q.y > -0.36 and q.y < 0.27:
				var wide := TRUNK.x + SHOULDERS * smoothstep(0.08, 0.19, q.y)
				var thick := TRUNK.z * (1.0 - 0.45 * smoothstep(0.17, 0.27, q.y))
				deep = Vector2(q.x / wide, q.z / thick).length()
				if deep < 1.0:
					out = trunk * Vector3(q.x / maxf(deep, 0.05), q.y, q.z / maxf(deep, 0.05))
			out.y = maxf(out.y, floor_here)
			if out == p:
				break
			p = before + (out - before).normalized() * far
		_goes[i] = v.lerp((p - was) / delta, takes_on)
		_at[i] = p


## Something of the same shape, drawn with another shader (it has strands.gdshaderinc too): what a dash leaves behind. leave() puts it where they are now.
func shape_of(with: Shader) -> MeshInstance3D:
	finish()
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.top_level = true
	m.extra_cull_margin = extra_cull_margin
	var its := ShaderMaterial.new()
	its.shader = with
	for n: StringName in [&"strand_points", &"strand_count"]:
		its.set_shader_parameter(n, (material_override as ShaderMaterial).get_shader_parameter(n))
	its.set_shader_parameter(&"strands", ImageTexture.create_from_image(_picture))
	m.material_override = its
	return m


func leave(shape: MeshInstance3D, off: Vector3) -> void:
	finish()
	((shape.material_override as ShaderMaterial).get_shader_parameter(&"strands") as ImageTexture).update(_picture)
	shape.global_transform = global_transform.translated(off)


## What the shader draws the locks by: where every point is, seen from what they hang on, and how round the strand bends there (m); and the way its outer side
## faces. That turns along with the strand from its root on, and at every point a little back to "away from her head and her back": so strands beside each other
## have it the same way whatever the wind does with them, and a lock between two of them never turns over. (Cloth: only along with the strand.)
func _draw(from: Transform3D) -> void:
	var per := strands.per
	var n := _at.size()
	var out := PackedVector4Array()
	out.resize(n * 2)
	var middle := from.origin
	if lies_on_her:
		_draw_hair(from, out)
	else:
		var outer := Vector3.UP
		for i in n:
			var p := _at[i]
			out[i] = Vector4(p.x - middle.x, p.y - middle.y, p.z - middle.z, 1.0)
			var k := i % per
			if k == 0:
				@warning_ignore("integer_division")
				outer = (from.basis * strands.outward[i / per]).normalized()
			var way := (_at[i + 1] - p if k < per - 1 else p - _at[i - 1]).normalized()
			outer = (outer - way * way.dot(outer)).normalized()
			out[n + i] = Vector4(outer.x, outer.y, outer.z, 0.0)
	@warning_ignore("integer_division")
	_picture = Image.create_from_data(per, n * 2 / per, false, Image.FORMAT_RGBAF, out.to_byte_array())   # (a new one: the last one may still be on its way to the graphics card)


func _draw_hair(from: Transform3D, out: PackedVector4Array) -> void:
	var holds := strands.holds
	var last := strands.per - 1
	var n := _at.size()
	var middle := from.origin
	var up := from.basis.y.normalized()
	var skull := from * SKULL - middle
	var i := 0
	for root: Vector3 in strands.outward:
		var outer := (from.basis * root).normalized()
		var p := _at[i] - middle
		var came := Vector3.ZERO     # (how the strand came to this point, and the way that is...
		var came_way := Vector3.ZERO
		var before := Vector3.ZERO   # ...and the way it went at the one before)
		for k in last + 1:
			var goes := came
			var next := p
			if k < last:
				next = _at[i + 1]
				var free := 1.0 - holds[i + 1]
				if free > 0.01 and k < last - 1:   # (a little toward the middle of the two beside it: flung about it bends in curves, not in corners)
					next = next.lerp((_at[i] + _at[i + 2]) * 0.5, SOFT * free)
				next -= middle
				goes = next - p
			var long := goes.length()
			var goes_way := goes / maxf(long, 0.0001)
			var way := goes_way
			var bends := 1.0
			if k > 0:
				if k < last:
					way = (goes_way + came_way).normalized()
					bends = minf(long * (came + goes).length() / maxf(came_way.cross(goes).length() * 2.0, 0.0001), 1.0)
				var same := before.dot(way)
				if same > -0.98:
					outer -= (before + way) * (way.dot(outer) / (1.0 + same))   # (turned as the strand turned)
				var away := p - skull
				away -= up * minf(away.dot(up), 0.0)
				var far := away.length_squared()
				away -= way * way.dot(away)
				var clear := away.length_squared() / maxf(far, 0.0001)
				if clear > 0.03:   # (less: the strand goes straight away from her, there's no telling)
					outer += away.normalized() * (TURNS_BACK * minf(clear * 3.0 - 0.09, 1.0))
			outer = (outer - way * way.dot(outer)).normalized()
			out[i] = Vector4(p.x, p.y, p.z, bends)
			out[n + i] = Vector4(outer.x, outer.y, outer.z, 0.0)
			before = way
			came = goes
			came_way = goes_way
			p = next
			i += 1
