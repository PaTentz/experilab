class_name ThirdPerson
extends Node3D
## A trial: the game played from behind him (docs/design/third_person_talk.md). First person stays the game: this only does something in a place
## that has scenes/third_person/third_person.tscn in it, and leaves nothing behind when you go.
##
## How it works: your own camera (CameraRig) stays where it always is, at his eyes, and everything goes on hitting from there. A second camera
## (ThirdPersonCamera) stands behind him and draws the picture. Your own one is then turned to what lies under the crosshair of that picture,
## so what you see under it is what a cut, a shot or the hook goes for. ThirdPersonBody is him: the same body your friends see online.

const SWITCH_KEY := KEY_F5   ## first person / third person, any time
const UNSEEN := 1 << 19      ## the drawing layer (20, nothing else uses it) that the camera behind him leaves out: your first-person hands
const FRAMES_FIRST := 3      ## the place starts in first person for this many frames (Skies hangs the light for your hands on the camera it finds)

@export var starts_behind := true   ## the place starts in third person. Off: in first person, till you press F5

var player: Player
var on := false                ## the picture is from behind him now
var switches := 0              ## (tests) how many times it went one way or the other

@onready var view: ThirdPersonCamera = $View
@onready var body: ThirdPersonBody = $Body
@onready var mark: ThirdPersonMark = $Screen/Mark

var _step: AfterEyes
var _frames := 0
var _hidden := {}              ## your first-person hands put away: thing -> [layers, shadow]
var _hands := -1               ## how many things were in them


## Sits first under your own camera, so its turn comes right after that one has moved and before your weapons look where it points.
class AfterEyes:
	extends Node
	var then := Callable()

	func _process(delta: float) -> void:
		then.call(delta)


func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player):
		return
	var p := Players.local()
	if p == null or p.camera == null or not p.is_node_ready():
		return
	player = p
	view.player = p
	body.setup(p)
	_step = AfterEyes.new()
	_step.name = "ThirdPersonStep"
	_step.then = _after_eyes
	p.camera.add_child(_step)
	p.camera.move_child(_step, 0)
	p.respawned.connect(_fresh_start)


func _exit_tree() -> void:
	show_from_behind(false)
	if is_instance_valid(_step):
		_step.queue_free()
	if player != null and is_instance_valid(player) and player.respawned.is_connected(_fresh_start):
		player.respawned.disconnect(_fresh_start)
	player = null


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == SWITCH_KEY and player != null:
		show_from_behind(not on)
		get_viewport().set_input_as_handled()


## Third person, or back to first.
func show_from_behind(behind: bool) -> void:
	if behind == on or player == null or not is_instance_valid(player):
		return
	on = behind
	switches += 1
	body.show_him(on)
	mark.at = null
	if on:
		_fresh_start()
		view.make_current()
		_put_hands_away()
	else:
		if player.camera.is_inside_tree():
			player.camera.make_current()
		_take_hands_out()


func _fresh_start() -> void:
	view.fresh()
	body.fresh()


func _after_eyes(delta: float) -> void:
	if _frames < FRAMES_FIRST:
		_frames += 1
		if _frames == FRAMES_FIRST and starts_behind:
			show_from_behind(true)
		return
	if not on:
		return
	_put_hands_away()
	view.follow(delta)
	view.turn_his_eyes()
	mark.at = view.stopped_at if body.aims_a_gun() else null   # (a cut goes through; only a bullet is stopped)
	body.see_through = view.too_near


# What's in your own hands in first person (weapon, arms, launcher) hangs right in front of his eyes: the camera behind him leaves it out. More of
# it turns up as you switch weapons, so it looks again whenever there is more or less of it.
func _put_hands_away() -> void:
	var all := get_tree().get_nodes_in_group(WeaponModel.IN_FRONT)
	if all.size() == _hands:
		return
	_hands = all.size()
	for n: Node in all:
		var g := n as GeometryInstance3D
		if g != null and not _hidden.has(g) and player.is_ancestor_of(g):
			_hidden[g] = [g.layers, g.cast_shadow]
			g.layers = UNSEEN
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n: Variant in _hidden.keys():
		if not is_instance_valid(n):
			_hidden.erase(n)


func _take_hands_out() -> void:
	for n: Variant in _hidden:
		if is_instance_valid(n):
			(n as GeometryInstance3D).layers = _hidden[n][0]
			(n as GeometryInstance3D).cast_shadow = _hidden[n][1]
	_hidden.clear()
	_hands = -1
