class_name StrandSet
extends Resource
## Long soft things made for FlowingStrands (tools/bodies/ash/hair.js): how each strand lies at rest, and the mesh that is drawn along them.

@export var mesh: ArrayMesh   ## every lock: which strands it goes along, and where beside them (the shader puts it there)
@export var per := 10   ## points on each strand
@export var points := PackedVector3Array()   ## strand after strand, from its root to its end, as they lie at rest (metres, from where they hang)
@export var holds := PackedFloat32Array()   ## for each of those points: 1 = it stays where it is on her, 0 = it's free
