class_name HunterPack
extends Node3D
## A pack of hunters that fight together. They spread out in a ring around you and circle;
## only ONE of them goes in at a time (the pack hands out the turn), the rest keep you
## boxed in. When one notices you, they all do. Lose one and the others hang back wider
## for a moment. The answer: watch for the one that peels off, and punish it as it
## pulls back - or get above them.
## Place one with `HunterPack.new()` (size = how many), positioned where they gather.

@export var ring_radius := 8.0   ## how far from you the hunters circle, in metres
@export var orbit_speed := 0.35   ## how fast the ring turns around you (radians a second; 0 = they hold their spots)
@export var strike_gap := 1.4   ## seconds between one hunter pulling back and the next going in
@export var wary_time := 3.0   ## after a hunter dies, the rest hang back this many seconds...
@export var wary_mult := 1.5   ## ...circling this much wider (1.5 = half as far again)

var kind := "hunter_pack"           ## (its group is "hunter_packs"; a pack isn't sent online, its hunters are)
var size := 3                        ## hunters in the pack (set before it enters the tree)
var respawns := true                 ## members come back after dying (off: placed by an encounter director; the pack goes when all are dead)
var prepare := Callable()           ## called with each new hunter before it enters (an encounter director gives it tuned numbers)
var members: Array[Hunter] = []
var striker: Hunter = null             ## the one whose turn it is to go in
var strikes := 0                     ## turns handed out (tests)

var _angle := 0.0
var _gap := 0.0
var _wary := 0.0


func _ready() -> void:
	add_to_group("hunter_packs")
	_angle = randf() * TAU
	for i in size:
		var h := Hunter.new()
		h.pack = self
		h.respawns = respawns
		if prepare.is_valid():
			prepare.call(h)
		var a := TAU * i / size
		h.position = Vector3(cos(a), 0.05, sin(a)) * 2.0
		add_child(h)
		members.append(h)


func _physics_process(delta: float) -> void:
	_angle += orbit_speed * delta
	_gap -= delta
	_wary -= delta
	if striker != null and (not is_instance_valid(striker) or striker.health.is_dead):
		striker = null
	if not respawns and alive().is_empty():
		queue_free()


## The members still standing.
func alive() -> Array[Hunter]:
	var out: Array[Hunter] = []
	for m: Variant in members:   # untyped: a member may already be freed
		if is_instance_valid(m) and not (m as Hunter).health.is_dead:
			out.append(m)
	return out


## Everyone in the pack notices you.
func alert() -> void:
	for m: Hunter in alive():
		m.aggro = true


## Where hunter `h` should circle: its share of the ring around the player.
func slot_for(h: Hunter, around: Vector3) -> Vector3:
	var up := alive()
	var i := maxi(up.find(h), 0)
	var a := _angle + TAU * i / maxi(up.size(), 1)
	var r := ring_radius * (wary_mult if _wary > 0.0 else 1.0)
	return around + Vector3(cos(a), 0, sin(a)) * r


## May `h` go in now? Only one at a time, with a gap between turns.
func ask_turn(h: Hunter) -> bool:
	if striker == h:
		return true
	if striker != null or _gap > 0.0 or _wary > 0.0:
		return false
	striker = h
	strikes += 1
	return true


## `h` pulled back (or got knocked out of it): the next one waits strike_gap.
func end_turn(h: Hunter) -> void:
	if striker == h:
		striker = null
		_gap = strike_gap


func member_died(h: Hunter) -> void:
	end_turn(h)
	_wary = wary_time
