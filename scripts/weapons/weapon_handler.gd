class_name WeaponHandler
extends Node3D
## Who works one family of weapons (docs/weapons.md). A WeaponDef's `kind` says which handler
## works it: the Gun (hitscan guns, each with its WeaponStats file), the Sword (its own code).
## A new family of weapons (a launcher, swung weapons, a chainsaw, a whip...) is a new handler;
## a new weapon in a family that exists is only files.
## Your weapons are held by the Arsenal (player.arsenal: which slot is in your hands, switching,
## what you carry); it tells every handler when your hands change. A handler stands down while
## what's in your hands isn't its own. Your buttons come through
## Player.buttons, which hands them only to the handler working what you hold.
## Everything else (the HUD, enemies reading you, recordings, friends online, the codex) asks
## the WeaponDef what it has, or these signals, never "is it the gun / the sword?".

## A weapon of this family was used (a shot, a slash): enemies see it coming, recordings count it.
signal weapon_used(d: WeaponDef)
## A hit of one of its weapons landed (a projectile's too, however much later): recordings.
signal weapon_landed(d: WeaponDef, result: HitResult)

@export var player: Player


## Does this handler work `d`?
func works(_d: WeaponDef) -> bool:
	return false


## Is `d` (in slot `slot`) in your loadout right now?
func carries(_d: WeaponDef, _slot: int) -> bool:
	return false


## True while what's in your hands is one of this handler's weapons.
func in_hand() -> bool:
	return player != null and player.held_handler() == self


## How far off-centre its hits can go right now (tangent units; the crosshair's size). 0 = dead on.
func current_spread(_i := -1) -> float:
	return 0.0


## What `d`'s Lab section edits (a gun: its WeaponStats; the sword: the Sword itself).
func lab_target(_d: WeaponDef) -> Object:
	return self


## What the HUD's weapon part shows for `d` while it's in your hands (bottom left, over your
## health). The HUD draws it the same way for every handler; any key can be left out:
##   show (bool)     on screen right now (else it fades in only when you switch)
##   counts (bool)   it also comes up for a moment when its count changes (ammo)
##   big / big_color the big number on the right ("24", "x1.4")
##   sub             small dim text after it (" / 30")
##   label / label_color   a line in place of the weapon's name ("reload: R in the gold")
##   note / note_color     a word after the name ("perfect")
##   bar (0..1)      a thin bar under it, filled this far (-1: no fill, only the track)
##   bar_color, ticks (Array of 0..1 marks), zone (Vector2 start, width) + zone_color,
##   marker (0..1, a line across) + marker_color
## `hud` is the HUD, for its own settings and flashes (its reload_style, its "perfect" flash).
## Empty: only the weapon's name.
func readout(_d: WeaponDef, _hud: Node) -> Dictionary:
	return {}


# ---------------------------------------------------------------- the holder tells it (Arsenal)

## A switch away from `slot` started: stop what it was doing with it (a charge, a reload).
func putting_away(_slot: int) -> void:
	pass


## A switch away from `slot` was called off before it went: carry on with it.
func kept(_slot: int) -> void:
	pass


## Your hands changed from slot `old` to slot `now` (half-way through a switch, or at once).
func hands_changed(_old: int, _now: int) -> void:
	pass
