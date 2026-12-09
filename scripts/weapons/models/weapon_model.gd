class_name WeaponModel
extends Node3D
## A weapon's model: one scene per gun (scenes/weapons/models/), linked from its WeaponDef
## (hands_model). The same model is in your hands and in a friend's hand
## (WeaponDef.make_friend_model). Its "Muzzle" marker is where shots leave. Weapons whose
## model moves get a script of their own on top of this (the shotgun's pump, the rail's
## coils, the sword's edge: SwordModel, built in code).


## Where shots leave: the Muzzle marker (the model's own origin if it has none).
func muzzle() -> Node3D:
	var m := get_node_or_null("Muzzle") as Node3D
	return m if m != null else self


## A shot just left (the shotgun racks its pump).
func fired() -> void:
	pass


## Every frame: `charge` 0..1 (yours, on a charge gun), `busy` (a friend charging or swinging).
func show_state(_delta: float, _charge: float, _busy: bool) -> void:
	pass
