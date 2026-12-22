@icon("res://assets/editor_icons/weapon_data.svg")
class_name WeaponRoster
extends Resource
## Every weapon you can carry and the order of their keys, in one file you edit in the
## Inspector (resources/weapons/roster.tres; Weapons reads it). docs/weapons.md.

## Every weapon (its WeaponDef). Its place in this list is its slot: its number online and in
## saved things (both games run the same build). Add new ones at the END; never reorder or
## take one out (tests and saved things count on the slots).
@export var weapons: Array[WeaponDef] = []

## How they line up for you: the number keys (first = 1, up to 9; the rest only on the weapon
## wheel and the mouse wheel), the HUD list, the mouse wheel. Reorder freely. A weapon left out
## goes last. Keys stay put whatever you carry: a weapon you don't carry leaves its key unused.
@export var key_order: Array[WeaponDef] = []

## The weapon in your hands when the game starts. After that, what you hold comes with you from place to
## place (Arsenal.left_with). If you don't carry it, the first one you carry. Empty = the first in the list above.
@export var start_weapon: WeaponDef

## What a new player carries (a loadout's slots, in order), until they pick their own (pause menu >
## Loadout).
@export var default_loadout: Array[WeaponDef] = []

## The weapon wheel before a player arranges it: 8 places, the first up, then clockwise every
## 45°. Empty places stay free (a weapon you carry that has no place takes the first free one).
@export var default_wheel: Array[WeaponDef] = []
