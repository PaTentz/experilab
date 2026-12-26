class_name ThirdPerson
extends Node3D
## The game seen from behind him instead of through your own eyes: your choice, in every place and every fight (docs/design/third_person_talk.md). F5, the pause
## menu (SCREEN, view) and the Lab (Camera & controls > Third person) all switch it, whichever was last counts, and it's remembered (Settings).
## It's in scenes/main.tscn once, beside the player.
##
## How it works: your own camera (CameraRig) stays where it always is, at his eyes, and everything goes on hitting from there. A second camera
## (ThirdPersonCamera) stands behind him and draws the picture. Your own one is then turned to what lies under the crosshair of that picture,
## so what you see under it is what a cut, a shot or the hook goes for. ThirdPersonBody is him: the same body your friends see online.

const SWITCH_KEY := KEY_F5   ## first person / third person, any time
const SETTING := "third_person"   ## your pick, among the player's settings (resources/settings/third_person.tres)
const UNSEEN := 1 << 19      ## the drawing layer (20, nothing else uses it) that the camera behind him leaves out: your first-person hands
const FROM_BEHIND := &"starts_from_behind"   ## a place in this group starts in third person, whatever you picked (your pick stays)

@export var third_person := false:   ## play from behind her, not through your own eyes. F5 (in the game) and "view" (pause menu) switch it too: what you changed last counts
	set(v):
		var was := third_person
		third_person = v
		if v != was or _picks:   # (a place that starts from behind him: your pick there may be what it was already)
			show_from_behind(v)

var player: Player
var on := false                ## the picture is from behind him now
var switches := 0              ## (tests) how many times it went one way or the other
var through_scope := false     ## a scope is up: you look through his own eyes till it's down

var lab_section := "Third person"        ## its section in the Lab (F1), shared with ThirdPersonCamera and ThirdPersonBody
var lab_tab := "Camera & controls"       ## the Lab tab that section sits in

@onready var view: ThirdPersonCamera = $View
@onready var body: ThirdPersonBody = $Body
@onready var mark: ThirdPersonMark = $Screen/Mark

var _step: AfterEyes
var _hidden := {}              ## your first-person hands put away: thing -> [layers, shadow]
var _hands := -1               ## how many things were in them
var _picks := false            ## the pause menu or F5 sets it now, not the Lab putting its numbers on


## Sits first under your own camera, so its turn comes right after that one has moved and before your weapons look where it points.
class AfterEyes:
	extends Node
	var then := Callable()

	func _process(delta: float) -> void:
		then.call(delta)


func _init() -> void:
	LabKnobs.join(self)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_find_him()
	elif on and get_tree().paused:
		if Lab.is_open and not through_scope:   # (you're tuning it: every change shows at once)
			_stand_still()
	elif on and not player.can_process():   # (down in a fight: he's held still and his eyes with him, but the picture goes on)
		if through_scope:   # (killed looking through it: it's down)
			player.gun.aim_amount = 0.0
			_out_of_his_eyes()
		player.camera._process(delta)
		_follow(delta)


func _find_him() -> void:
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
	p.looks.became.connect(_other_hands)
	p.looks.another_arm.connect(_other_hands)
	show_from_behind(third_person or get_tree().get_first_node_in_group(FROM_BEHIND) != null)


func _exit_tree() -> void:
	show_from_behind(false)
	if is_instance_valid(_step):
		_step.queue_free()
	if player != null and is_instance_valid(player) and player.respawned.is_connected(_fresh_start):
		player.respawned.disconnect(_fresh_start)
		player.looks.became.disconnect(_other_hands)
		player.looks.another_arm.disconnect(_other_hands)
	player = null


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == SWITCH_KEY and player != null and not get_tree().paused:
		choose(not on)
		get_viewport().set_input_as_handled()


## You pick it, and it's remembered.
func choose(behind: bool) -> void:
	Settings.set_value(SETTING, int(behind))


## (Settings) You picked it in the pause menu, or with F5.
func setting_picked(id: String) -> void:
	if id == SETTING:
		_picks = true
		third_person = third_person
		_picks = false


## Third person, or back to first.
func show_from_behind(behind: bool) -> void:
	if behind == on or player == null or not is_instance_valid(player):
		return
	on = behind
	through_scope = on and _scope_up()   # (a scope is up already: you go on looking through it, and find yourself behind him once it's down)
	switches += 1
	body.show_him(on and not through_scope)
	mark.at = null
	if on:
		_fresh_start()
		_put_hands_away()
		if not through_scope:
			view.make_current()
	else:
		if player.camera.is_inside_tree():
			player.camera.make_current()
		_take_hands_out()
		view.see_through.clear()
		_read_from_him(0.0)
		_say_where_you_are(Vector3.ZERO)
	if is_inside_tree() and (get_tree().paused or not player.can_process()):   # (switched in a menu, or on the death screen: nothing moves, so the picture is put right here)
		_stand_still()


# The picture as it should be now, with no time passing.
func _stand_still() -> void:
	player.camera._process(0.0)
	if on and not through_scope:
		view.at_once = true
		_follow(0.0)
		view.at_once = false
		view.turn_his_eyes()
		body.aims_at = view.aims_at
		body.stand_still()


func _fresh_start() -> void:
	view.fresh()
	body.fresh()


func _after_eyes(delta: float) -> void:
	if not on:
		return
	_through_a_scope()
	if through_scope:
		return
	_put_hands_away()
	_follow(delta)
	view.turn_his_eyes()
	body.aims_at = view.aims_at
	mark.at = view.stopped_at if body.aims_a_gun() else null   # (a cut goes through; only a bullet is stopped)
	var hud := get_tree().get_first_node_in_group(&"hud") as CanvasItem
	mark.modulate.a = hud.modulate.a if hud != null and hud.visible else 0.0
	if Engine.get_process_frames() % 30 == 0:
		_read_from_him(view.distance)


func _follow(delta: float) -> void:
	view.fell = body.fell
	view.follow(delta)
	body.see_through = view.too_near
	_say_where_you_are(player.camera.global_position - view.global_position)


## A name over somebody's head shows only up close, and close is how near he is: the camera is `further` off (metres).
func _read_from_him(further: float) -> void:
	for n in get_tree().get_nodes_in_group(SpeechBubble.UP_CLOSE):
		var line := n as GeometryInstance3D
		if line != null:
			RenderingServer.instance_geometry_set_visibility_range(line.get_instance(), line.visibility_range_begin, line.visibility_range_end + further,
				line.visibility_range_begin_margin, line.visibility_range_end_margin, int(line.visibility_range_fade_mode) as RenderingServer.VisibilityRangeFadeMode)


## Things in a place that notice where you stand (the keys on the office roof) ask the camera, and this for the way from there to you.
func _say_where_you_are(from_the_camera: Vector3) -> void:
	RenderingServer.global_shader_parameter_set(&"camera_to_you", from_the_camera)


## A scope is looked through: his own eyes while it's up, on what the crosshair was on, then behind him again.
func _through_a_scope() -> void:
	var up := _scope_up()
	if up and not through_scope:
		var to := view.aims_at - player.camera.global_position
		player.rotation.y = atan2(-to.x, -to.z)
		player.head.rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), deg_to_rad(-89.0), deg_to_rad(89.0))
		through_scope = true
		body.show_him(false)
		mark.at = null
		player.camera.make_current()
		view.see_through.clear()
		_say_where_you_are(Vector3.ZERO)
	elif through_scope and not up:
		_out_of_his_eyes()


func _out_of_his_eyes() -> void:
	through_scope = false
	body.show_him(true)
	_fresh_start()
	view.make_current()


func _scope_up() -> bool:
	return player.gun != null and player.gun.scoped()


# What's in your own hands in first person (weapon, arms, launcher) hangs right in front of his eyes: the camera behind him leaves it out. More of
# it turns up as you switch weapons, so it looks again whenever there is more or less of it.
## You play somebody else now: as many arms as before, but new ones. Or you have one more. (At once: the Lab has the game stopped.)
func _other_hands() -> void:
	if on:
		_hands = -1
		_put_hands_away()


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
