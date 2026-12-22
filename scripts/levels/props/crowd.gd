@tool
@icon("res://assets/editor_icons/decor.svg")
class_name Crowd
extends Node3D
## Rows of people sitting still (the dead guests of the VOW's wedding): how many in a row, how many rows, each row higher and further back
## than the one before it. They look toward this node's -Z; no two sit quite the same. Only a look: nothing to bump into.

## The kinds of them: each seat gets one at random.
@export var kinds: Array[Mesh] = []:
	set(v):
		kinds = v
		_sit()
## Seats in a row.
@export_range(1, 60) var seats := 8:
	set(v):
		seats = v
		_sit()
## Metres from one seat to the next.
@export_range(0.3, 4.0, 0.05, "suffix:m") var apart := 1.15:
	set(v):
		apart = v
		_sit()
## Rows of them.
@export_range(1, 10) var rows := 3:
	set(v):
		rows = v
		_sit()
## How much higher each row sits than the one before it, metres.
@export_range(0.0, 5.0, 0.05, "suffix:m") var row_up := 1.45:
	set(v):
		row_up = v
		_sit()
## How much further back, metres.
@export_range(0.0, 5.0, 0.05, "suffix:m") var row_back := 1.12:
	set(v):
		row_back = v
		_sit()
## How many seats are empty (0.1 = one in ten).
@export_range(0.0, 1.0, 0.05) var empty := 0.12:
	set(v):
		empty = v
		_sit()
## Another number: others sit there.
@export var pick := 0:
	set(v):
		pick = v
		_sit()


func _ready() -> void:
	_sit()


func _sit() -> void:
	if not is_node_ready():
		return
	for c in get_children(true):
		if c is MultiMeshInstance3D and c.owner == null:
			c.free()
	if kinds.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pick, seats, rows])
	var at: Array[Array] = []
	for k in kinds:
		at.append([])
	var last := -1
	for r in rows:
		for i in seats:
			var away := rng.randf() < empty
			var k := rng.randi() % kinds.size()
			if k == last:
				k = (k + 1) % kinds.size()
			last = k
			var turn := Basis(Vector3.UP, rng.randf_range(-0.28, 0.28)) * Basis(Vector3.BACK, rng.randf_range(-0.09, 0.09))
			var big := rng.randf_range(0.93, 1.07)
			var spot := Vector3((i - (seats - 1) * 0.5) * apart + rng.randf_range(-0.10, 0.10), row_up * r, row_back * r + rng.randf_range(-0.05, 0.05))
			if not away:
				at[k].append(Transform3D(turn.scaled(Vector3.ONE * big), spot))
	for k in kinds.size():
		if kinds[k] == null or at[k].is_empty():
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = kinds[k]
		m.instance_count = at[k].size()
		for i in at[k].size():
			m.set_instance_transform(i, at[k][i])
		var one := MultiMeshInstance3D.new()
		one.multimesh = m
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one, false, Node.INTERNAL_MODE_BACK)
