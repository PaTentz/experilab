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
@export_range(0.0, 1.0, 0.05) var early_press := 0.25   ## press E up to this many seconds before what you look at is in reach (or in a dash, before you can), and you use it as you get there. More = easier while running. 0 = only once it's in reach

var current: Node3D = null

const AHEAD := 15.0      ## an E pressed too soon is for what you look at, this far off at most (metres)

var _early := 0.0        ## an E pressed too soon still counts this long...
var _meant: Node3D       ## ...for this


func _physics_process(delta: float) -> void:
	current = _pick(reach, 0.1)
	if _early > 0.0:
		_early -= delta
		if current != null and current == _meant and _may_use():
			Talk.hold_e()
			use()


## The one you look at most directly, up to `within` metres off; every metre costs `far` of how directly.
func _pick(within: float, far: float) -> Node3D:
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
		if d > within:
			continue
		var look := fwd.dot(to / maxf(d, 0.001))
		if look < aim_dot and d > 1.4:
			continue
		var score := look - d * far
		if score > best_score:
			best_score = score
			best = n as Node3D
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or Talk.busy() or player.at_machine:
		return
	if current != null and is_instance_valid(current) and _may_use():
		use()
		get_viewport().set_input_as_handled()
	else:
		_early = early_press
		_meant = current if current != null else _pick(AHEAD, 0.01)


func _may_use() -> bool:
	return not player.dash.stops_all() and not Talk.busy() and not player.at_machine


## Use what's picked.
func use() -> void:
	_early = 0.0
	if current != null and is_instance_valid(current) and not Talk.just_had(current):
		current.call("interact", player)


## Use what's in reach now, as soon as the talk you ran off from is over (the next frame).
func use_soon() -> void:
	_meant = current
	_early = maxf(early_press, 0.1)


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
