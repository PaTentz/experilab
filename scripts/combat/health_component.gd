@icon("res://assets/editor_icons/enemy_part.svg")
class_name HealthComponent
extends Node
## Reusable health pool. Add as a child of anything that can be damaged,
## call take_damage(), and react to the signals.

signal damaged(amount: float, at: Vector3, crit: bool)
signal died(crit: bool)
signal revived

@export var max_health := 100.0   ## full health

var health := 0.0
var stops_at := Callable()   ## (gives the health no hit takes it under for now; not set: none)
var is_dead := false


func _ready() -> void:
	health = max_health


## Returns true if this hit killed it.
func take_damage(amount: float, at: Vector3, crit := false) -> bool:
	if is_dead:
		return false
	health = maxf(health - amount, minf(stops_at.call(), health) if stops_at.is_valid() else -INF)
	damaged.emit(amount, at, crit)
	if health <= 0.0:
		is_dead = true
		died.emit(crit)
		return true
	return false


func revive() -> void:
	health = max_health
	is_dead = false
	revived.emit()
