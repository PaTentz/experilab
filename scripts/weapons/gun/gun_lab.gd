class_name GunLab
extends RefCounted
## What the guns show in the Lab (F1): each gun's own section without the settings that do nothing on
## it, the settings all guns share, and how each gun's shots, throws and explosions look. The Gun hands
## it to the Lab (Gun.lab_sections).

## A shot file's settings that aren't shown for something right mouse fires.
const NOT_FOR_SECOND: Array[String] = ["label", "flags", "push", "lift", "pull", "spin", "accel", "min_speed", "max_speed", "homing", "homing_for", "curve",
	"wave", "wave_rate", "pause_after", "pause_for", "then_aim", "then_speed", "pierce", "returns_after", "out_slow", "return_speed",
	"return_ramp", "split_in_air", "leave", "leave_time"]
## ...and more that do nothing on a tossed bullet, or the burning one it becomes (neither explodes nor bounces).
const NOT_FOR_TOSS: Array[String] = ["bounces", "bounce_keep", "blast_radius", "blast_damage", "self_push", "self_push_up", "self_damage",
	"air_blast_radius", "air_hit_damage", "air_self_push", "air_self_push_up", "air_self_damage"]
## A gun's right mouse settings, by the kind of use they belong to.
const SECOND_KNOBS: Array[String] = ["second_rounds", "second_damage", "second_rest", "kick_push", "kick_hop", "kick_hold"]
const CHARGED_KNOBS: Array[String] = ["charged_time", "charged_damage", "charged_pierce", "charged_rest"]
const BURN_KNOBS: Array[String] = ["burn_time", "burn_rate", "burn_damage", "burn_builds"]


## All of it: `out` comes with each gun's own section (WeaponHandler.lab_sections); the settings all guns share
## (section "Loadout": its old name, what they saved is under it) come right after the first.
static func sections(gun: Gun, out: Array) -> Array:
	if not out.is_empty():
		out.insert(1, ["Loadout", [gun], "Weapons", true])
	for e: Array in out:
		for d: WeaponDef in Weapons.LIST:
			if e[0] == d.lab_section and e.size() == 4:
				e.append(_unused_second(d))
	for d: WeaponDef in Weapons.LIST:
		if gun.works(d) and d.lab_section != "":
			out.append_array(_shot_sections(d))
	return out


## How this gun's shots look and fly, and what it throws, if it throws something.
static func _shot_sections(d: WeaponDef) -> Array:
	var out := []
	var thrown: ShotDef = null
	for a: WeaponAction in d.actions:
		if a == null or not a.throws():
			continue
		var section := "%s %s" % [d.lab_section, a.word]
		if a.button == WeaponAction.UseButton.PRIMARY:
			thrown = a.shot
		elif a.shot is TossDef:   # (the pistol's tossed bullet, and what it becomes when you hit it)
			var burning := (a.shot as TossDef).ignites
			out.append([d.lab_section + " tossed bullet", [a.shot], "Weapons", true, NOT_FOR_SECOND + NOT_FOR_TOSS + ["damage", "radius"]])
			if burning != null:
				out.append([d.lab_section + " burning bullet", [burning], "Weapons", true,
					NOT_FOR_SECOND.filter(func(n: String) -> bool: return n != "homing") + NOT_FOR_TOSS + ["gravity", "life", "shoot_size", "shoot_after"]])
		else:   # (the rifle's grenade)
			out.append([section, [a.shot], "Weapons", true, NOT_FOR_SECOND])
			out.append_array(_explosion_sections(section, a.shot))
	if thrown != null:   # (its direct damage is the gun's, and what stops it is for enemies' shots: not here)
		out.append([d.lab_section + " shots", [thrown], "Weapons", true, ["damage", "flags"]])
		out.append_array(_explosion_sections(d.lab_section, thrown))
	else:
		out.append([d.lab_section + " shots", [d.streak_now()], "Weapons", false])
	return out


## How what it throws explodes: the looks it has of its own, each with its sparks.
static func _explosion_sections(section: String, shot: ShotDef) -> Array:
	var out := []
	for e: Array in [["explosion", shot.explosion], ["air explosion", shot.air_explosion]]:
		var look := e[1] as ExplosionLook
		if look == null:
			continue
		out.append(["%s %s" % [section, e[0]], [look], "Weapons", false])
		if look.sparks != null:
			out.append(["%s %s sparks" % [section, e[0]], [look.sparks], "Weapons", false])
	return out


## The right mouse settings that do nothing on this gun (the Lab leaves them out), whichever of its right mouse uses
## is picked: all of them when right mouse fires nothing (the sniper), the rounds when it costs none, all but the rest
## when it tosses a bullet, the charged shot's and Burn Out's on a gun without them, the pick with only one.
static func _unused_second(d: WeaponDef) -> Array[String]:
	var used := {}
	var uses := 0
	for a: WeaponAction in d.actions:
		if a == null or a.button != WeaponAction.UseButton.SECOND or not a.shoots():
			continue
		uses += 1
		for k in _second_knobs(a):
			used[k] = true
	var out: Array[String] = []
	for k: String in SECOND_KNOBS + CHARGED_KNOBS + BURN_KNOBS:
		if not used.has(k):
			out.append(k)
	if uses < 2:
		out.append("right_mouse")
	return out


## The settings one right mouse use reads.
static func _second_knobs(a: WeaponAction) -> Array[String]:
	if a.throws() and a.shot is TossDef:   # (one bullet, tossed: what it does is in its own files)
		return ["second_rest"]
	if a.trigger == WeaponAction.Trigger.CHARGE:
		return CHARGED_KNOBS
	if a.pours_heat:
		return BURN_KNOBS
	var out := SECOND_KNOBS.duplicate()
	if a.cost != WeaponAction.Cost.MAGAZINE:
		out.erase("second_rounds")
	return out
