class_name HealFlask
extends Item
## The heal flask (Souls rules only: no health regen, a few of these per fight). Drink it
## (X, or hold Square on a pad): you're slowed and can't shoot for the drink, a hit wastes
## it, and the health lands at the end.

signal healed(amount: float)

@export_group("Heal")
@export var amount := 50.0   ## how much health one flask gives


func _init() -> void:
	id = &"heal"
	title = "heal flask"
	belt = Item.USE
	lab_section = "Heal flask"
	lab_tab = "Health & style"   # (with your health and the healing)
	color = Color(1.0, 0.65, 0.15)
	verb = "heal"
	none_left = "no heals"
	stat = "heals"
	charges_max = 3
	use_time = 0.8
	use_move_mult = 0.35
	hit_cancels = true


## Nothing of it does anything without Souls Rules: the Lab shows it only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"Player/souls_rules": [true]})


func _allowed() -> bool:
	return player != null and player.souls_rules


func _ready_to_use() -> bool:
	return player.health < (player.healing.cap() if player.healing != null else player.max_health) and not player.is_dashing() and not player.mantle.active()   # (hard damage: nothing to heal at the cap)


func _finish() -> void:
	var before := player.health
	player.healing.give(amount, "flask")
	Fx.kill_burst(player.global_position + Vector3.UP * 1.0, Color(1.0, 0.7, 0.2), Fx.heal_flask_burst)
	net_event.emit("healed", [])   # (friends see the same burst)
	healed.emit(player.health - before)
	Telemetry.log_event("heal", {"amount": roundi(player.health - before), "hp": roundi(player.health), "left": int(charges)})


func show_remote(kind: String, _args: Array, r: Node3D, _at: Vector3) -> void:
	if kind == "healed" and r != null and r.is_inside_tree():
		Fx.kill_burst(r.global_position + Vector3.UP * 1.0, Color(1.0, 0.7, 0.2), Fx.heal_flask_burst)
