extends Node
## For the check of one Lab section with several scripts in it (systems.gd): what both parts build on.

@export_group("Both")
@export_range(0.0, 10.0, 0.5) var shared_speed := 1.0   ## how fast both parts are

var lab_section := "Two parts"


func _init() -> void:
	add_to_group(LabKnobs.GROUP)
