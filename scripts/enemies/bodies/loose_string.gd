class_name LooseString
extends RefCounted
## Something that hangs loose on a body and streams behind it as it runs: a rein, a rope, a tail. Give it where its top is every tick (step), and it
## swings after it by itself; then hang pieces on it (FleshRig.string_along), or read its points (the world's metres, top first).

var points := PackedVector3Array()
var length := 1.0        ## all of it, metres
var gravity := 20.0      ## how hard it falls, metres per second per second
var slows := 3.0         ## how fast its swinging dies down. More = stiffer, less = it whips about
var floor_y := -INF      ## it doesn't hang lower than this
var _were := PackedVector3Array()


func _init(count: int, long: float) -> void:
	length = long
	points.resize(maxi(count, 2))
	_were.resize(points.size())
	points.fill(Vector3.INF)


## One tick: its top is at `top` now. (Further off than it can have gone: it was put there, and hangs straight down again.)
func step(top: Vector3, delta: float) -> void:
	var bit := length / (points.size() - 1)
	if points[0] == Vector3.INF or points[0].distance_to(top) > 6.0:
		for i in points.size():
			points[i] = top + Vector3.DOWN * bit * i
			_were[i] = points[i]
		return
	if delta <= 0.0:
		return
	var keeps := exp(-slows * delta)
	for i in range(1, points.size()):
		var on := (points[i] - _were[i]) * keeps
		_were[i] = points[i]
		points[i] += on + Vector3.DOWN * gravity * delta * delta
		points[i].y = maxf(points[i].y, floor_y)
	points[0] = top
	_were[0] = top
	for round_ in 4:   # (each bit as long as it is)
		for i in range(1, points.size()):
			var d := points[i] - points[i - 1]
			var l := d.length()
			if l > 0.0001:
				if i == 1:
					points[i] = points[i - 1] + d * (bit / l)
				else:
					var by := d * (0.5 * (1.0 - bit / l))
					points[i - 1] += by
					points[i] -= by
