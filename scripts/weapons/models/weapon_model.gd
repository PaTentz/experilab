class_name WeaponModel
extends Node3D
## A weapon's model: one scene per gun (scenes/weapons/models/), linked from its WeaponDef
## (hands_model). The same model is in your hands and in a friend's hand
## (WeaponDef.make_friend_model). Its "Muzzle" marker is where shots leave. Weapons whose
## model moves get a script of their own on top of this (the rifle's bolt and magazine, the
## shotgun's pump and shells, the rail's coils, the sniper's bolt, the sword's edge). The guns are
## built in code from the shared parts and palette (GunKit), so they all look of one world.

const VIEW_LAYER := 2   ## (a render layer bit) what's in your own hands: the hand light (Skies) lights only this, so dark worlds keep your weapon readable

var stats: WeaponStats   ## the gun's numbers (set by whoever builds the model: timings that follow the Lab)


## Put everything under `n` on the view layer too (your own hands' models, not friends').
static func mark_view(n: Node) -> void:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers |= VIEW_LAYER
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers |= VIEW_LAYER


## Where shots leave: the Muzzle marker (the model's own origin if it has none).
func muzzle() -> Node3D:
	var m := get_node_or_null("Muzzle") as Node3D
	return m if m != null else self


## A shot just left (the shotgun racks its pump, the sniper works its bolt).
func fired() -> void:
	pass


## Back in your hands part-way through what a shot set going (`progress` 0..1; -1: nothing).
func resume(_progress: float) -> void:
	pass


## Every frame: `charge` 0..1 (yours, on a charge gun), `busy` (a friend charging or swinging).
func show_state(_delta: float, _charge: float, _busy: bool) -> void:
	pass


## Reloading (`on`), `k` 0..1 through it: the gun shows its own reload (the rifle swaps its
## magazine, the shotgun feeds shells, the sniper opens its bolt).
func show_reload(_on: bool, _k: float, _delta: float) -> void:
	pass


## How the hands move the whole gun right now (in your view): [offset, tilt in radians].
## The sniper rolls the gun over to work the bolt.
func hold_pose() -> Array:
	return [Vector3.ZERO, Vector3.ZERO]
