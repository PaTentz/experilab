@icon("res://assets/editor_icons/pickup.svg")
class_name AmmoPickup
extends Node3D
## An ammo pickup (Ammo): kills drop one, or place it in a level (it comes back after
## `respawn`). Walk near: it flies to you and tops up your ammo (Ammo.give). It waits on the
## ground while your ammo is full. Only does anything while ammo is on (Ammo.limited).

@export var share := -1.0      ## how much it gives, a share of a full reserve (-1 = the Ammo's drop_share)
@export var life := 0.0        ## seconds it waits before it's gone (0 = forever: a placed one)
@export var respawn := 30.0    ## a placed one: seconds until it's back after you took it (0 = never)
@export var reach := 4.0       ## within this many metres it flies to you
@export var grab := 0.9        ## within this it's yours

var _age := 0.0
var _gone_t := -1.0
var _spin := 0.0


func _ready() -> void:
	add_to_group("ammo_pickups")


func _physics_process(delta: float) -> void:
	_age += delta
	if _gone_t >= 0.0:   # (a placed one, taken: back after `respawn`)
		_gone_t -= delta
		if _gone_t < 0.0:
			visible = true
		return
	if life > 0.0 and _age >= life:
		queue_free()
		return
	_spin += delta * 2.2
	var body := get_node_or_null("Body") as Node3D
	if body != null:
		body.rotation.y = _spin
		body.position.y = 0.25 + sin(_spin * 1.4) * 0.06
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.ammo == null or not p.ammo.limited() or p.ammo.all_full():
		return
	var to := p.global_position + Vector3.UP * 0.9 - global_position
	var d := to.length()
	if d <= grab:
		p.ammo.give(share if share >= 0.0 else p.ammo.drop_share)
		Sfx.play("ammo_pickup", global_position)
		if life <= 0.0 and respawn > 0.0:
			visible = false
			_gone_t = respawn
		else:
			queue_free()
	elif d <= reach:
		global_position += to / d * minf(d, (6.0 + (reach - d) * 4.0) * delta)
