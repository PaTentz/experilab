@tool
class_name Ink
extends RefCounted
## The comic's shapes on the screen, drawn as with a brush: a bubble, a yell, a tail, a cut strip of paper, a key. Each is a closed line of points;
## paint() fills one, fatter() is the black round it, thicker on the side away from the light. The same `luck` gives the same shape again.
## What uses it: BubbleBox (what people say), AnswerBox (what you can answer), InteractPrompt (the E).

const LIGHT := Vector2(-0.55, -0.83)   ## where the light comes from: up, and a little from the left


## A bubble round and full: between a circle and a box, its line never quite even.
static func blob(box: Rect2, luck: int, wobble := 0.8) -> PackedVector2Array:
	var out := PackedVector2Array()
	var half := box.size * 0.5
	var a := fmod(luck * 0.713, TAU)
	for i in 72:
		var t := TAU * i / 72.0
		var c := cos(t)
		var s := sin(t)
		var p := Vector2(signf(c) * pow(absf(c), 0.52) * half.x, signf(s) * pow(absf(s), 0.52) * half.y)
		var off := (sin(t * 3.0 + a) * 0.6 + sin(t * 5.0 + a * 2.3) * 0.4) * wobble
		out.append(box.get_center() + p + p.normalized() * off)
	return out


## The bubble of someone who yells: a spike at each corner and more between them, no two the same.
static func yell(box: Rect2, luck: int, spike := 9.0) -> PackedVector2Array:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = luck
	var inner := box.grow(-spike)
	var corners: Array[Vector2] = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	var out := PackedVector2Array()
	for i in 4:
		var from := corners[i]
		var along := corners[(i + 1) % 4] - from
		var away := along.orthogonal().normalized()   # (clockwise round it: outwards)
		var before := (from - corners[i - 1]).normalized()
		out.append(from + (before - along.normalized()) * spike * rnd.randf_range(0.6, 0.95))
		var many := maxi(1, roundi(along.length() / 15.0))
		for j in many * 2 - 1:
			var t := (j + 1.0 + rnd.randf_range(-0.2, 0.2)) / (many * 2.0)
			var full := sin(t * PI) * minf(along.length() * 0.02, 3.0)
			out.append(from + along * t + away * (full + spike * (rnd.randf_range(0.5, 0.9) if j % 2 == 1 else rnd.randf_range(-0.05, 0.1))))
	return out


## `many` points the same way apart along a closed line.
static func _along(shape: PackedVector2Array, many: int) -> PackedVector2Array:
	var long := 0.0
	for i in shape.size():
		long += shape[i].distance_to(shape[(i + 1) % shape.size()])
	var out := PackedVector2Array()
	var gone := 0.0
	var next := 0.0
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var d := a.distance_to(b)
		while next <= gone + d and out.size() < many:
			out.append(a.lerp(b, (next - gone) / maxf(d, 0.001)))
			next += long / many
		gone += d
	while out.size() < many:
		out.append(shape[0])
	return out


## A strip of paper cut by hand: four corners, none quite where a ruler would put it.
static func strip(box: Rect2, luck: int, off := 1.4) -> PackedVector2Array:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = luck
	var corners: Array[Vector2] = []
	for c: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
		corners.append(c + Vector2(rnd.randf_range(-off, off), rnd.randf_range(-off, off)))
	var out := PackedVector2Array()
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var bow := (b - a).orthogonal().normalized() * rnd.randf_range(-0.5, 0.5) * off
		for k in 6:
			var t := (k + 0.35) / 6.0   # (from just past the corner: it isn't sharp as a needle)
			out.append(a.lerp(b, t) + bow * sin(t * PI))
	return out


## The tail of a bubble: a horn from inside it to a point, bent a little (`bend`: which way, and how much).
static func tail(on: CanvasItem, from: Vector2, to: Vector2, wide: float, bend: float, color: Color) -> void:
	var sides := _horn(from, to, wide, bend)
	_band(on, sides[0], sides[1], color)


## The black round such a tail: goes behind the bubble.
static func tail_line(on: CanvasItem, from: Vector2, to: Vector2, wide: float, bend: float, look: BubbleLook) -> void:
	var sides := _horn(from, to, wide, bend)
	for k in 2:
		var line := sides[k]
		var other := sides[1 - k]
		for i in TAIL_STEPS + 1:
			var out := (line[i] - other[i]).normalized()
			if out == Vector2.ZERO:   # (the point of it)
				out = (line[i - 1] - other[i - 1]).normalized()
			line[i] += out * _line_at(out, look.line_thin, look.line_thick) * 0.8
			if i == TAIL_STEPS:
				line[i] += (to - from).normalized() * look.line_thick
		sides[k] = line
	_band(on, sides[0], sides[1], look.ink)


const TAIL_STEPS := 7

static func _horn(from: Vector2, to: Vector2, wide: float, bend: float) -> Array[PackedVector2Array]:
	var along := to - from
	var over := from + along * 0.55 + along.orthogonal() * bend
	var side := along.orthogonal().normalized()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in TAIL_STEPS + 1:
		var t := i / float(TAIL_STEPS)
		var p := from.lerp(over, t).lerp(over.lerp(to, t), t)
		var half := side * wide * 0.5 * pow(1.0 - t, 0.8)
		left.append(p + half)
		right.append(p - half)
	return [left, right]


## Fills what is between two lines of as many points.
static func _band(on: CanvasItem, left: PackedVector2Array, right: PackedVector2Array, color: Color) -> void:
	var points := left.duplicate()
	points.append_array(right)
	var n := left.size()
	var corners := PackedInt32Array()
	for i in n - 1:
		corners.append_array([i, n + i, i + 1, n + i, n + i + 1, i + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners, points, PackedColorArray([color]))
	on.draw_polyline(left, color, 1.0, true)
	on.draw_polyline(right, color, 1.0, true)


## The same shape, bigger by `thin` where the light falls on it and by `thick` on the other side: its black line, as a brush leaves it.
static func fatter(shape: PackedVector2Array, thin: float, thick: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0
	for i in shape.size():
		var before := shape[i] - shape[(i - 1 + shape.size()) % shape.size()]
		var after := shape[(i + 1) % shape.size()] - shape[i]
		var n := (before.orthogonal().normalized() + after.orthogonal().normalized()) * turn
		var flat := n.normalized()
		var reach := minf(2.0 / maxf(n.length(), 0.01), 1.8)   # (a sharp corner goes out further, up to a point)
		out.append(shape[i] + flat * reach * _line_at(flat, thin, thick))
	return out


## How thick the black line is on a side that looks that way.
static func _line_at(way: Vector2, thin: float, thick: float) -> float:
	return lerpf(thin, thick, clampf(0.5 - way.dot(LIGHT) * 0.7, 0.0, 1.0))


## The same shape a little smaller, and moved: the lit part of it, over its shaded edge.
static func lit(shape: PackedVector2Array, box: Rect2, edge: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var small := (box.size - Vector2.ONE * edge * 1.5) / box.size
	for p in shape:
		out.append(box.get_center() + (p - box.get_center()) * small + LIGHT * edge * 0.7)
	return out


## Fills a shape, its edge smooth.
static func paint(on: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	var corners := Geometry2D.triangulate_polygon(shape)
	if corners.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners, shape, PackedColorArray([color]))
	var edge := shape.duplicate()
	edge.append(shape[0])
	on.draw_polyline(edge, color, 1.0, true)


## A few strokes of the pen in the shade of a bubble, where it turns away from the light.
static func strokes(on: CanvasItem, shape: PackedVector2Array, middle: Vector2, color: Color, luck: int) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = luck
	var at := _along(shape, 100)
	var first := 0
	for i in at.size():   # (the corner down on the right)
		if (at[i] - middle).normalized().dot(-LIGHT) * at[i].distance_to(middle) > (at[first] - middle).normalized().dot(-LIGHT) * at[first].distance_to(middle):
			first = i
	for k in 5:
		var p := at[(first + k * 2 - 6 + at.size()) % at.size()]
		var way := Vector2(-0.8, -0.6).rotated(rnd.randf_range(-0.12, 0.12)) * rnd.randf_range(4.0, 7.5)
		var side := way.orthogonal().normalized() * 0.8
		on.draw_colored_polygon(PackedVector2Array([p + side, p + way, p - side]), color)


## A strip of black with a pale line in it and room for words, or lit up in a colour: what you can do.
static func slab(on: CanvasItem, box: Rect2, luck: int, look: BubbleLook, lit_up := false) -> void:
	var cut := strip(box, luck, 1.6)
	paint(on, fatter(cut, look.line_thin, look.line_thick), look.ink)
	if lit_up:
		paint(on, cut, look.picked.darkened(0.25))
		paint(on, lit(cut, box, 2.6), look.picked)
	else:
		paint(on, cut, look.pale.darkened(0.35))
		paint(on, strip(box.grow(-1.4), luck, 1.6), look.ink)


## A key you can press: a cap with its name on it.
static func key(on: CanvasItem, box: Rect2, luck: int, its_name: String, letters: int, look: BubbleLook) -> void:
	var shape := strip(box, luck, 1.0)
	paint(on, fatter(shape, look.line_thin * 0.9, look.line_thick), look.ink)
	paint(on, shape, look.pale.darkened(0.3))
	paint(on, strip(Rect2(box.position + Vector2(0.6, 0.4), box.size - Vector2(1.6, 3.0)), luck, 0.9), look.pale.lightened(0.55))
	var middle := (look.loud.get_ascent(letters) - look.loud.get_descent(letters)) * 0.5
	on.draw_string(look.loud, Vector2(box.position.x - 0.5, box.get_center().y - 1.0 + middle), its_name, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, letters, look.ink)


## How big such a key is: square, or longer for a longer name.
static func key_size(its_name: String, letters: int, look: BubbleLook) -> Vector2:
	return Vector2(maxf(letters + 4.0, look.loud.get_string_size(its_name, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + letters * 0.65), letters + 4.0)
