@tool
@icon("res://assets/editor_icons/decor.svg")
class_name HangingChain
extends MultiMeshInstance3D
## A chain going straight up from here: how long is all you set.

@export_range(1.0, 80.0, 1.0, "or_greater") var length := 8.0:   ## how long it is, metres
	set(v):
		length = v
		_hang()
## One metre of it.
@export var links: Mesh:
	set(v):
		links = v
		_hang()


func _ready() -> void:
	_hang()


func _hang() -> void:
	if links == null:
		return
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = links
	m.instance_count = ceili(length)
	for i in m.instance_count:
		m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 0.35), Vector3(0, i, 0)))
	multimesh = m
