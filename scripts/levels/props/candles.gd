@tool
@icon("res://assets/editor_icons/decor.svg")
class_name Candles
extends MultiMeshInstance3D
## A crowd of burning candles standing on something flat: how many, and over how big a patch. Each stands a
## little different (some burnt down further). They're only a look: no light of their own (put a FlameLight
## in the middle of a crowd), nothing to bump into.

## How many stand here.
@export_range(1, 400) var count := 30:
	set(v):
		count = v
		_stand()
## The patch they stand on: across (x) and along (z), metres.
@export var patch := Vector2(3, 3):
	set(v):
		patch = v
		_stand()
## Above 0: they stand in a ring this far from the middle instead, evenly.
@export_range(0.0, 20.0, 0.05, "suffix:m") var ring := 0.0:
	set(v):
		ring = v
		_stand()
## How much they crowd toward the middle of the patch (0 = spread evenly).
@export_range(0.0, 1.0, 0.05) var crowded := 0.5:
	set(v):
		crowded = v
		_stand()
## How far the shortest are burnt down, metres (a whole one is 0.6).
@export_range(0.0, 0.55, 0.05) var burnt := 0.4:
	set(v):
		burnt = v
		_stand()
## Another number: they stand another way.
@export var pick := 0:
	set(v):
		pick = v
		_stand()
## One candle.
@export var candle: Mesh:
	set(v):
		candle = v
		_stand()


func _ready() -> void:
	_stand()


func _stand() -> void:
	if candle == null or not is_node_ready():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pick, count, patch, ring])
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = candle
	m.instance_count = count
	for i in count:
		var at := Vector3.ZERO
		if ring > 0.0:
			at = Vector3(ring, 0, 0).rotated(Vector3.UP, TAU * i / count)
		else:
			var a := rng.randf() * TAU
			var r := pow(rng.randf(), lerpf(0.5, 1.1, crowded))
			at = Vector3(cos(a) * r * patch.x * 0.5, 0, sin(a) * r * patch.y * 0.5)
		at.y -= burnt * pow(rng.randf(), 1.5)
		var lean := Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf() * 0.06)
		m.set_instance_transform(i, Transform3D(lean * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.35)), at))
	multimesh = m
