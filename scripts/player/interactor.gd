class_name Interactor
extends Node
## Use things with the interact key (E): doors now, anything later. Something usable joins
## the group "interactables" and has:
##   interact_point() -> Vector3   where it is (what you look at / stand near)
##   interact_prompt() -> String   what pressing does ("enter molto", "locked 2/4")
##   interact(by: Node) -> void    do it
## The one in reach that you look at most directly is current; the HUD shows its prompt.

@export var reach := 3.0          ## you can use things (doors) within this many metres of your eyes
@export var aim_dot := 0.5        ## how directly you must look at something to use it (1 = dead centre); right up close, any angle works

var player: Player
var current: Node3D = null


func _physics_process(_delta: float) -> void:
	current = _pick()


func _pick() -> Node3D:
	if player == null:
		return null
	var eye := player.head.global_position
	var fwd := -player.head.global_basis.z
	var best: Node3D = null
	var best_score := -INF
	for n: Node in get_tree().get_nodes_in_group("interactables"):
		var at: Vector3 = n.call("interact_point")
		var to := at - eye
		var d := to.length()
		if d > reach:
			continue
		var look := fwd.dot(to / maxf(d, 0.001))
		if look < aim_dot and d > 1.4:
			continue
		var score := look - d * 0.1
		if score > best_score:
			best_score = score
			best = n as Node3D
	return best


func _unhandled_input(event: InputEvent) -> void:
	if current != null and is_instance_valid(current) and event.is_action_pressed("interact"):
		current.call("interact", player)
		get_viewport().set_input_as_handled()


## "e  enter molto" for the HUD; "" when there's nothing to use.
func prompt() -> String:
	if current == null or not is_instance_valid(current):
		return ""
	return "%s  %s" % [key_name("interact"), String(current.call("interact_prompt"))]


## The key bound to an action, lowercase ("e"), for on-screen hints.
static func key_name(action: String) -> String:
	if Pad.using_pad:
		return Pad.button_name(action)
	if InputMap.has_action(action):
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey:
				var k := e as InputEventKey
				return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != 0 else k.keycode).to_lower()
	return "?"


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Using things"   ## its section in the Lab (F1)
var lab_tab := "Controls"   ## the Lab tab that section sits in
