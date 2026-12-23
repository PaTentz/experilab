class_name ArcadeRitualGod
extends Node3D
## The god who is the RITUAL LOOP machine (scenes/arcade/ritual_cabinet.tscn): what moves on it.
## Nobody near: its eye is shut, the teeth locked together. You come close: it snaps open and stares at you, and now
## and then it blinks and the teeth clack. All the while the flame goes round its ring of rune stones, like in the
## game, and lights them one by one; when the whole ring has burned, every stone flares.
## Further off than `AWAKE` metres, or while you play a machine, it does nothing and costs nothing.

@export var ritual_god_moves := true                                ## The god moves: its eye and the flame on its stones. Off: it's a statue with its eye shut
@export_range(1.0, 9.0, 0.1) var ritual_god_notices := 4.0          ## its eye opens when you're this many metres away. More: it's awake when you come in; less: only once you stand in front of it
@export_range(1.0, 60.0, 0.5) var ritual_god_blink_every := 5.0     ## seconds between two blinks (and clacks of its teeth). Less: nervous; more: it just stares
@export_range(0.2, 4.0, 0.05) var ritual_god_flame_step := 0.8      ## seconds the flame stays on a stone before it goes to the next one. Less: it races round; more: slower, calmer

var lab_section := "Arcade Ritual God"   ## its section in the Lab (F1)
var lab_tab := "World"                   ## the Lab tab that section sits in

const AWAKE := 12.0                   # past this it stands still (the arcade is 9 m deep)
const WIDE := Vector2(0.72, 0.66)     # how far the upper and the lower lid turn when it's open
const MOST := Vector2(0.42, 0.62)     # how far the eye turns, up or down and sideways
const HOP := 0.22                     # seconds the flame is in the air between two stones
const FLARE := 1.6                    # seconds every stone burns once the ring is done
const SIGNS: Array[Color] = [Color(1.0, 0.16, 0.08), Color(0.25, 0.62, 1.0), Color(1.0, 0.55, 0.08), Color(0.72, 0.32, 1.0), Color(0.48, 1.0, 0.18), Color(1.0, 0.28, 0.50), Color(0.72, 0.32, 1.0)]   # the game's colors of the stones' families

var staring := false    ## its eye is open, on you
var opened := 0.0       ## how far its eye is open (0 shut, 1 wide; a little over as it snaps)
var blink_t := -1.0     ## seconds into a blink (under 0: not at it)
var stone := 0          ## the stone the flame is on
var lit: Array[float] = []   ## how bright each stone burns
var _wait := 3.0
var _look := Vector2.ZERO
var _t := 0.0           # seconds on this stone
var _flare := 0.0
var _time := 0.0

@onready var _eye: Node3D = %Eye
@onready var _upper: Node3D = %UpperLid
@onready var _lower: Node3D = %LowerLid
@onready var _flame: Node3D = %Flame
@onready var _stones: Array[Node] = %Stones.get_children()
@onready var _fire_light: OmniLight3D = %FireLight


## (Lab) The rest shows only while it moves.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"ritual_god_moves": [true]})
@onready var _name_light: OmniLight3D = %NameLight


func _ready() -> void:
	LabKnobs.join(self)
	for i in _stones.size():
		lit.append(0.0)
		(_stones[i] as GeometryInstance3D).set_instance_shader_parameter("sign_color", SIGNS[i])
	_pose()


func _process(dt: float) -> void:
	var me := Players.local()
	if me == null or me.at_machine:
		return
	if not ritual_god_moves:
		if opened != 0.0:
			opened = 0.0
			staring = false
			blink_t = -1.0
			_pose()
		return
	var away := global_position.distance_to(me.global_position)
	if away > AWAKE:
		return
	_time += dt
	var was := staring
	staring = away < ritual_god_notices + (0.4 if was else 0.0)   # (no flutter on the edge)
	if staring:
		opened = minf(opened + dt / 0.11, 1.0)
		var to := _eye.get_parent_node_3d().to_local(me.head.global_position) - _eye.position
		var want := Vector2(clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -MOST.x, MOST.x), clampf(atan2(to.x, to.z), -MOST.y, MOST.y))
		_look = want if not was else _look.lerp(want, 1.0 - exp(-dt * 14.0))   # (it's on you the moment it opens)
		if blink_t < 0.0:
			_wait -= dt
			if _wait <= 0.0:
				blink_t = 0.0
		else:
			blink_t += dt
			if blink_t > 0.62:
				blink_t = -1.0
				_wait = ritual_god_blink_every * randf_range(0.5, 1.5)
	else:
		opened = maxf(opened - dt / 0.5, 0.0)
		blink_t = -1.0
	_burn(dt)
	_pose()


## The flame goes round; a stone it leaves cools down slowly.
func _burn(dt: float) -> void:
	_t += dt
	if _flare > 0.0:
		_flare -= dt
		for i in lit.size():
			lit[i] = maxf(lit[i], 1.7 * clampf(_flare / FLARE, 0.0, 1.0))
		if _flare <= 0.0:
			stone = 0
			_t = 0.0
	elif _t >= ritual_god_flame_step:
		_t = 0.0
		stone += 1
		if stone >= lit.size():
			_flare = FLARE
			stone = 0
	elif _t >= minf(HOP, ritual_god_flame_step * 0.5):
		lit[stone] = 1.15
	for i in lit.size():
		lit[i] = maxf(0.13, lit[i] - dt * 0.19)


## Everything where it belongs now.
func _pose() -> void:
	var up := opened
	if staring and opened >= 1.0 and blink_t >= 0.0:   # shut, a clack (the lids bounce off each other and shut again), open
		var t := blink_t
		up = 1.0 - smoothstep(0.0, 0.07, t)
		up += 0.20 * smoothstep(0.10, 0.14, t) * (1.0 - smoothstep(0.17, 0.21, t))
		up += smoothstep(0.34, 0.46, t)
		up = minf(up, 1.0)
	_upper.rotation.x = -WIDE.x * up
	_lower.rotation.x = WIDE.y * up
	_eye.rotation = Vector3(_look.x, _look.y, 0.0)
	for i in _stones.size():
		(_stones[i] as GeometryInstance3D).set_instance_shader_parameter("lit", lit[i])
	var hop := minf(HOP, ritual_god_flame_step * 0.5)
	var from := (_stones[(stone + _stones.size() - 1) % _stones.size()] as Node3D).position
	var to := (_stones[stone] as Node3D).position
	var k := smoothstep(0.0, 1.0, clampf(_t / hop, 0.0, 1.0))
	_flame.visible = _flare <= 0.0
	_flame.position = from.lerp(to, k) + Vector3(0, 0.10 * sin(k * PI), -0.045)
	var flicker := 0.85 + 0.10 * sin(_time * 11.0) + 0.08 * sin(_time * 17.3 + 1.0) + 0.06 * sin(_time * 29.0)
	_fire_light.light_energy = 1.7 * flicker + 0.9 * clampf(_flare / FLARE, 0.0, 1.0)
	_name_light.light_energy = 1.2 * (1.7 - flicker)
