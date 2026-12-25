class_name StrandSet
extends Resource
## Long soft things for FlowingStrands (tools/bodies/keres/hair.js makes them): how each strand lies at rest, and the mesh that's drawn along them.

@export var mesh: ArrayMesh   ## every lock: which strands it goes along and where beside them (assets/shaders/third_person/strands.gdshaderinc puts it there)
@export var per := 10   ## points on each strand
@export var points := PackedVector3Array()   ## strand after strand, from its root to its end, as they lie at rest (metres, seen from what they hang on)
@export var holds := PackedFloat32Array()   ## for each of those points: 1 = it stays where it is on her, 0 = it's free
@export var outward := PackedVector3Array()   ## for each strand: the way its outer side faces at its root
