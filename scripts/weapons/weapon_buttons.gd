class_name WeaponButtons
extends RefCounted
## Your weapon buttons, handed to whoever works what's in your hands (Player.buttons): fire (left
## mouse), alt-fire (right mouse: what it does is the weapon's `alt_use`) and reload. A handler
## asks with itself; one that doesn't work what you hold gets nothing, so two handlers never
## both answer the same click. The Lab's test launcher, while on, takes right mouse.
## Mouse capture stays each handler's own rule (a gun aims while the Lab is open; it never fires).

var player: Player


func _init(p: Player) -> void:
	player = p


## Who gets right mouse: the test launcher while it's on, else what you hold.
func alt_taker() -> Node:
	var l: Node = player.launcher if player != null else null
	if l != null and l.get("on"):
		return l
	return player.held_handler() if player != null else null


func _mine(h: Node) -> bool:
	return h != null and player != null and player.held_handler() == h


func fire_held(h: Node) -> bool:
	return _mine(h) and InputMap.has_action("fire") and Input.is_action_pressed("fire")


func fire_pressed(h: Node) -> bool:
	return _mine(h) and InputMap.has_action("fire") and Input.is_action_just_pressed("fire")


func alt_held(h: Node) -> bool:
	return h != null and alt_taker() == h and InputMap.has_action("aim") and Input.is_action_pressed("aim")


func alt_pressed(h: Node) -> bool:
	return h != null and alt_taker() == h and InputMap.has_action("aim") and Input.is_action_just_pressed("aim")


func reload_pressed(h: Node) -> bool:
	return _mine(h) and InputMap.has_action("reload") and Input.is_action_just_pressed("reload")


## Right mouse is aiming a gun down its sights right now (sprint stops for it).
func aiming() -> bool:
	if player == null or player.gun == null:
		return false
	var d := player.arsenal.def()
	var hs := player.arsenal.held_stats()
	return d != null and d.alt_use == WeaponDef.ALT_AIM and hs != null and hs.ads_enabled and alt_held(player.gun)
