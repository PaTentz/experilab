class_name HazardBody
extends StaticBody3D
## What your hits land on for a hazard (a barrel, a mine, a shootable saw): built by the
## hazard (Hazard._make_body). A hit counts toward setting it off (Hazard.shot); it's a thing,
## not a foe (no rally heal, no kill).

var hazard: Hazard


func _ready() -> void:
	add_to_group("hittable")   # (punches, slams, thrown blasts find it too)


func receive_hit(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	r.prop = true
	r.damage = hit.amount
	if hazard != null:
		hazard.shot(hit.amount)
	return r


func take_hit(amount: float, _at: Vector3) -> HitResult:
	return receive_hit(HitInfo.make(amount, Vector3.ZERO, "hit"))


## Its shape for punches and blasts: a short upright capsule where it stands.
func get_hit_capsule() -> Array:
	var p := global_position
	return [p + Vector3.UP * 0.3, p + Vector3.UP * 0.9, 0.5]
