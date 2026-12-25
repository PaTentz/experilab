class_name Interactor
extends PlayerPart
## Use things with the interact key (E): doors, people, machines, anything later. Something usable joins
## the group "interactables" and has:
##   interact_point() -> Vector3   where it is (what you look at / stand near; the E shows a little under it)
##   interact_prompt() -> String   what pressing does ("enter molto", "locked 2/4")
##   interact(by: Node) -> void    do it
## The one in reach that you look at most directly is current; the HUD shows its prompt on it (InteractPrompt).

@export var reach := 3.0          ## you can use things (doors) within this many metres of your eyes
@export var aim_dot := 0.5        ## how directly you must look at something to use it (1 = dead centre); right up close, any angle works
@export_range(0.0, 1.0, 0.05) var early_press := 0.25   ## press E up to this many seconds before something is in reach, and you use it as you get there. More = easier while running. 0 = only once it's in reach

var current: Node3D = null

var _early := 0.0   ## an E pressed too soon still counts this long


func _physics_process(delta: float) -> void:
	current = _pick()
	if _early > 0.0:
		_early -= delta
		if current != null and _may_use():
			use()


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
	if not event.is_action_pressed("interact") or not _may_use():
		return
	if current != null and is_instance_valid(current):
		use()
		get_viewport().set_input_as_handled()
	else:
		_early = early_press


func _may_use() -> bool:
	return not player.dash.stops_all() and not Talk.busy() and not player.at_machine


## Use what's picked.
func use() -> void:
	_early = 0.0
	if current != null and is_instance_valid(current):
		current.call("interact", player)


## "enter molto", for the HUD; "" when there's nothing to use.
func prompt_words() -> String:
	return String(current.call("interact_prompt")) if current != null and is_instance_valid(current) else ""


## The same with its key: "e  enter molto".
func prompt() -> String:
	var words := prompt_words()
	return "%s  %s" % [key_name("interact"), words] if words != "" else ""


## The key bound to an action, lowercase ("e"), for on-screen hints.
static func key_name(action: String) -> String:
	if Pad.using_pad:
		return Pad.button_name(action)
	return Keys.name_of(action, false, false).to_lower()   # (the one place key names are read: Keys)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _init() -> void:
	lab_section = "Using things"
	lab_tab = "Camera & controls"
