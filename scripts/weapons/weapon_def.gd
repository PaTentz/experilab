class_name WeaponDef
extends Resource
## One weapon you can carry (one .tres in res://resources/weapons/, Inspector-editable). Says
## what it is and who works it; everything else (the HUD, the D-pad wheel, the pause menu,
## online, bosses, sounds, the consultant) asks this instead of naming weapons.
## A new weapon = a WeaponDef (+ its WeaponStats if it's a gun) and a line in Weapons.LIST.

enum Kind { GUN, BLADE }

## Stable: written in recordings and used by code that cares which weapon it is. Never reuse.
@export var id := &""
@export var title := ""                   ## its name on the HUD, the wheel and the pause menu
## GUN: the Gun fires it with `stats`. BLADE: the Sword works it; the gun stands down.
@export var kind := Kind.GUN
@export var stats: WeaponStats            ## (guns) how it shoots
@export var lab_section := ""             ## (guns) its stats' section in the Lab
## Always in your loadout (the rifle). Otherwise `loadout_knob` (a Lab knob on the Gun, like
## "shotgun_enabled") says, or for a blade, the Sword's own on/off.
@export var always := false
@export var loadout_knob := ""

@export_group("Looks")
## Its model, in your hands and in a friend's (the Gun and RemotePlayer build each look).
@export var look := &"rifle"
@export var muzzle_y := 0.03              ## (first person) the muzzle's height on the model
@export var muzzle_z := 0.0               ## (first person) how far forward the muzzle is (0 = the model's own)

@export_group("Shots")
@export var shot_color := Color(1.0, 0.92, 0.45)   ## its tracers
@export var beam_by_charge := false       ## the tracer thickens with the charge (the rail)
@export var shot_sounds := PackedStringArray(["shot"])   ## played on each shot, in order
@export var sound_by_charge := false      ## the first sound is louder and lower with more charge (the rail)
## What it feels like to be hit by it (the consultant answers each differently).
@export var hit_word := "bullet"


func is_blade() -> bool:
	return kind == Kind.BLADE
