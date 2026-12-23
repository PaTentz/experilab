class_name ArcadeGrandma
extends Node3D
## The Grandma who is the THREE LEMONS machine (scenes/arcade/lemons_cabinet.tscn): what moves on her.
## Nobody there: she stares down at the reels, and now and then she yanks her own lever arm and her jaw
## drops and clacks shut. You come close: her head slowly turns to you and stays on you.
## Further off than `AWAKE` metres, or while you play a machine, she does nothing and costs nothing.

@export var grandma_moves := true                             ## Grandma moves: her head, jaw and lever arm. Off: she's a statue
@export_range(1.0, 9.0, 0.1) var grandma_notices := 4.5       ## she looks at you from this many metres away. More: she has her eye on you from the door; less: only once you stand in front of her
@export_range(0.1, 6.0, 0.1) var grandma_turn_speed := 0.9    ## how fast her head turns. Less: slower and creepier; more: she snaps round to you
@export_range(2.0, 60.0, 0.5) var grandma_yank_every := 9.0   ## seconds between two yanks of her lever arm (and clacks of her jaw). Less: restless; more: you jump when it comes

var lab_section := "Arcade Grandma"   ## its section in the Lab (F1)
var lab_tab := "World"                ## the Lab tab that section sits in

const AWAKE := 12.0                          # past this she stands still (the arcade is 9 m deep)
const DOWN := Vector2(0.42, 0.0)             # head down at the reels (pitch, yaw)
const MOST := Vector2(0.45, 1.05)            # how far her head goes, up or down and sideways
const YANK := 1.15                           # how far the arm comes down
const JAW := 0.34                            # how far the jaw drops

var looking := false     ## her head is on you
var yank_t := -1.0       ## seconds into a yank (under 0: not at it)
var _wait := 3.0
var _head_at := DOWN

@onready var _head: Node3D = %Head
@onready var _jaw: Node3D = %Jaw
@onready var _arm: Node3D = %LeverArm


## (Lab) The rest shows only while it moves.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"grandma_moves": [true]})


func _ready() -> void:
	LabKnobs.join(self)
	_pose(0.0)


func _process(dt: float) -> void:
	var me := Players.local()
	if not grandma_moves or me == null or me.at_machine:
		return
	var away := global_position.distance_to(me.global_position)
	if away > AWAKE:
		return
	looking = away < grandma_notices
	var want := DOWN
	if looking:
		var to := _head.get_parent_node_3d().to_local(me.head.global_position) - _head.position
		want = Vector2(clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -MOST.x, MOST.x), clampf(atan2(to.x, to.z), -MOST.y, MOST.y))
	var gap := want - _head_at
	_head_at += gap.limit_length(grandma_turn_speed * dt * clampf(gap.length() * 4.0, 0.15, 1.0))   # (slower as she gets there)
	if yank_t < 0.0:
		_wait -= dt
		if _wait <= 0.0:
			yank_t = 0.0
	else:
		yank_t += dt
		if yank_t > 2.0:
			yank_t = -1.0
			_wait = grandma_yank_every * randf_range(0.7, 1.3)
	_pose(yank_t)


## Where everything is, `t` seconds into a yank: the arm comes down hard and goes back slowly; the jaw sags
## open after it, hangs, and shuts with two clacks.
func _pose(t: float) -> void:
	_head.rotation = Vector3(_head_at.x, _head_at.y, 0.0)
	var arm := 0.0
	var jaw := 0.0
	if t >= 0.0:
		arm = ease(clampf(t / 0.16, 0.0, 1.0), 2.0) * (1.0 - smoothstep(0.35, 1.5, t))
		jaw = smoothstep(0.25, 0.70, t) * (1.0 - smoothstep(1.20, 1.26, t))
		jaw += 0.45 * smoothstep(1.34, 1.42, t) * (1.0 - smoothstep(1.46, 1.51, t))
	_arm.rotation.x = arm * YANK
	_jaw.rotation.x = jaw * JAW
