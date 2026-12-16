class_name WholeBake
extends Resource
## What a Whole was baked into (scripts/levels/whole/whole.gd): made by its Bake button, saved as a file of
## its own. One entry per patch of the level and surface.

@export var meshes: Array[ArrayMesh] = []
@export var shapes: Array[ConcavePolygonShape3D] = []
@export var surfaces: Array[Surface] = []
## What its pieces were when it was baked: another number now = it needs baking again.
@export var made_from := 0
@export var bounds := AABB()
