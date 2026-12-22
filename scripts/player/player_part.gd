class_name PlayerPart
extends Node
## One part of the player with one job: healing, what you carry, how your moves feel... Each is a node in
## scenes/player/player.tscn with its own section in the Lab. The Player calls setup() on every part, in the order they
## have in the scene, once all of them are there.

## The player it belongs to.
@export var player: Player

# Where its settings are in the Lab (LabKnobs). Each part says its own in _init.
var lab_section := ""
var lab_tab := ""


## Its start, from the Player's _ready: the player's other parts and moves can be asked and listened to from here on (in _ready
## they can't yet).
func setup() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:   # (every class in the chain gets this, whatever _init each one has)
		add_to_group(LabKnobs.GROUP)
