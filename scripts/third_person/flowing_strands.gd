class_name FlowingStrands
extends MeshInstance3D
## Hair (or strips of cloth) that hangs from a body and moves by itself, softly, as under water.

@export var strands: StrandSet   ## how each strand lies at rest, and what is drawn along them


## `from`: where they hang (a head), in the world; `trunk`: her chest, they lie on it. `at_once`: she was put somewhere, they hang at rest.
func flow(_from: Transform3D, _trunk: Transform3D, _delta: float, _at_once: bool) -> void:
	pass
