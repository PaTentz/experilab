class_name ArgosyDeck
extends AnimatableBody3D
## ARGOSY's body as solid ground: its back (the stone deck, the anchor pillars), hull, wings
## and the glowing fins, all in one moving body. You stand on it and it carries you (a
## moving platform), the hook catches anywhere on it, and a bullet that hits it is a hit on
## ARGOSY (it works out where: an open vent, a fin, the belly, or its hide).
## While you ride it, a rope hooked to it holds you on (a tow: you don't drop off the rope
## for standing on the deck), which is how you ride out its shake-off.

var boss: Node   ## the Argosy


func _ready() -> void:
	top_level = true
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0


func take_hit(amount: float, at: Vector3) -> HitResult:
	if boss == null or not is_instance_valid(boss):
		return HitResult.new()
	return boss.take_hit(amount, at)


func take_parry_hit(amount: float, at: Vector3, _cracks := 1) -> HitResult:
	return take_hit(amount, at)


## The grapple asks: is this rope a tow (no zip in, no letting go for standing on the floor)?
## Only while you ride: then it's you holding on. Boarding from a rock is a normal hook.
func tows() -> bool:
	return boss != null and is_instance_valid(boss) and bool(boss.get("riding")) and not boss.health.is_dead


func holds_rope() -> bool:
	return tows()


func tow_quality() -> float:
	return 0.0


func tow_bonus() -> float:
	return 0.0
