class_name ThirdPersonArc
extends Node3D
## The arc a cut of his leaves in the air, seen from outside: yours in third person, a friend's online. It lies where the blade really went (SwordPath, the cut
## that hits), and goes out toward how far the cut really hits: what the arc goes through is what it cut. It goes along with him but doesn't turn with him.

const STEPS := 36        ## how many pieces the arc is made of (a cut is over in two or three pictures: without them it's a flat triangle)
const PAST := 0.12       ## how far past the end of the cut it still goes (a part of the cut)
const THICK := 0.55      ## metres: how high its edge stands up in the middle. (From behind him you look along the cut: flat, it would be a line)
const SHADER: Shader = preload("res://assets/shaders/third_person/sword_arc.gdshader")

var drawn := 0           ## (tests) arcs made
var _arcs: Array[One] = []


class One:
	var node := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var skin := ShaderMaterial.new()
	var time := 9.0
	var from := 0.0     ## seconds: the blade starts cutting...
	var cut := 0.05     ## ...and is through
	var stopped := -1.0   ## the cut was stopped here (0..1 of it; -1: it wasn't)
	var life := 0.2


func _init() -> void:
	for i in 3:   # (a combo can have the last one still there)
		var a := One.new()
		a.skin.shader = SHADER
		a.node.mesh = a.mesh
		a.node.material_override = a.skin
		a.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.node.visible = false
		add_child(a.node)
		_arcs.append(a)


## A cut starts. `yaw`: the way he looks. `reach`: how far it hits (metres from his eyes, `eyes` high).
func start(him: ThirdPersonFigure, swing: SwordSwing, hot: Color, yaw: float, reach: float, eyes: float, set_by: ThirdPersonBody) -> void:
	var a := _arcs[0]
	for other in _arcs:
		if other.time > a.time:
			a = other
	var model := him.held.get_child(0) as Node3D
	var length := (model as SwordModel).length if model is SwordModel else SwordModel.LENGTH
	for c: Node in him.held.get_children():
		if c is SwordModel and (c as SwordModel).visible:
			length = (c as SwordModel).length
	var eye := Vector3(0.0, eyes, 0.0)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var edge := PackedVector3Array()
	var middle := []
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var blade := him.blade_in_cut(swing, u * (1.0 + PAST))
		var tip := blade * Vector3(0.0, length, 0.0)
		var inner := blade * Vector3(0.0, length * 0.25, 0.0)
		var way := (tip - eye).normalized()
		var far := lerpf(tip.distance_to(eye), maxf(reach, tip.distance_to(eye)), set_by.arc_reach)
		points.append_array([inner, eye + way * far])
		uvs.append_array([Vector2(u, 0.0), Vector2(u, 1.0)])
		middle.append(way * far)
	var off := (middle[0] as Vector3).cross(middle[STEPS >> 1]).normalized()   # (square to the cut)
	if off.y < 0.0:
		off = -off
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var high := THICK * pow(sin(PI * clampf(u * 0.97 + 0.02, 0.0, 1.0)), 0.7)
		var at: Vector3 = middle[i]
		edge.append_array([eye + at * 0.93 - off * high * 0.75, eye + at + off * high * 0.25])
	a.mesh.clear_surfaces()
	_add(a.mesh, points, uvs, 0.0)
	_add(a.mesh, edge, uvs, 1.0)
	a.node.rotation = Vector3(0.0, yaw, 0.0)
	a.time = 0.0
	a.stopped = -1.0
	a.from = swing.cuts_from()
	a.cut = maxf(swing.cuts_till(), a.from + 0.02)
	a.life = set_by.arc_time
	a.skin.shader = him.arc_shader if him.arc_shader != null else SHADER
	a.skin.set_shader_parameter(&"hot", hot)
	a.skin.set_shader_parameter(&"seed", randf() * 50.0)
	a.skin.set_shader_parameter(&"strength", set_by.arc_strength * Fx.slash_opacity * Fx.effects_opacity)
	a.node.visible = true
	drawn += 1


## A strip of the arc. `stands`: 1 = its edge standing up, 0 = the flat smear.
func _add(mesh: ArrayMesh, points: PackedVector3Array, uvs: PackedVector2Array, stands: float) -> void:
	var kind := PackedVector2Array()
	kind.resize(points.size())
	kind.fill(Vector2(stands, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kind
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)


## `in_cut`: how much of that time the cut itself goes on (it waits for a dash to end, it's slowed in a body): its arc goes with it.
func go(delta: float, in_cut: float) -> void:
	for a in _arcs:
		if not a.node.visible:
			continue
		a.time += in_cut if a.time < a.cut and a.stopped < 0.0 else delta
		var past := clampf((a.time - a.cut) / a.life, 0.0, 1.0)
		if past >= 1.0:
			a.node.visible = false
			continue
		a.skin.set_shader_parameter(&"head", a.stopped if a.stopped >= 0.0 else _through(a) * 1.01)
		a.skin.set_shader_parameter(&"tail", lerpf(-0.3, 1.1, 1.0 - pow(1.0 - past, 1.6)))
		a.skin.set_shader_parameter(&"gone", smoothstep(0.55, 1.0, past))


static func _through(a: One) -> float:
	return clampf((a.time - a.from) / (a.cut - a.from), 0.0, 1.0)


## The cut stops where it is (it was caught, or met a wall): its arc goes no further.
func cut_short() -> void:
	for a in _arcs:
		if a.node.visible and a.stopped < 0.0 and a.time < a.cut:
			a.stopped = _through(a)
			a.cut = maxf(a.time, a.from + 0.001)


func clear() -> void:
	for a in _arcs:
		a.time = 9.0
		a.node.visible = false
