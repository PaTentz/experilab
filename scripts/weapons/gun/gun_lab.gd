class_name GunLab
extends RefCounted
## What the guns show in the Lab (F1): each gun's own section without the settings that do nothing on
## it, the settings all guns share, and how each gun's shots, throws and explosions look. The Gun hands
## it to the Lab (Gun.lab_sections).

## A shot file's settings that only an enemy's shot uses: yours is never sent back at you and hatches nothing, it has no
## target to turn after, and only its size hits (not how long it is).
const NOT_FOR_YOURS: Array[String] = ["long", "slant", "shape", "draws", "back_straight", "hatch_count", "hatch_most", "hatch_dies_with_it",
	"homing", "homing_for", "then_aim", "grows", "grows_to", "long_grows", "long_to", "crawls", "climbs", "circles", "circle_time", "circle_turn", "circle_aims",
	"stays", "hangs_after", "stays_for", "wakes_near", "wakes_in"]
## ...and that aren't shown for something right mouse fires.
const NOT_FOR_SECOND: Array[String] = ["label", "flags", "push", "lift", "pull", "spin", "accel", "min_speed", "max_speed", "homing", "homing_for", "curve",
	"wave", "wave_rate", "pause_after", "pause_for", "then_aim", "then_speed", "pierce", "returns_after", "out_slow", "return_speed",
	"return_ramp", "split_in_air", "leave", "leave_time"]
## ...and more that do nothing on a tossed bullet, or the burning one it becomes (neither explodes nor bounces).
const NOT_FOR_TOSS: Array[String] = ["bounces", "bounce_keep", "blast_radius", "blast_damage", "self_push", "self_push_up", "self_damage",
	"air_blast_radius", "air_hit_damage", "air_self_push", "air_self_push_up", "air_self_damage"]
## What only does something on a shot you can shoot in the air (its Shootable Radius).
const IN_THE_AIR: Array[String] = ["shoot_after", "air_blast_radius", "air_hit_damage", "air_self_push", "air_self_push_up", "air_self_damage"]
## A gun's settings that only one that charges its shots reads (Gun.charges).
const FOR_CHARGING: Array[String] = ["charge_time", "charge_min", "charge_min_speed", "charge_spread_mult", "pierce"]
## ...only its bullets (GunBullets), not what a gun throws (GunThrows).
const FOR_BULLETS: Array[String] = ["max_range", "falloff_start", "falloff_end", "falloff_min_mult", "drop_start", "drop_at_200", "pierce",
	"close_range", "close_mult", "close_hitstop", "close_hitstop_pellets"]
## ...only one whose shots come out of a magazine.
const FOR_MAGAZINES: Array[String] = ["magazine_enabled", "magazine_size", "reload_time", "auto_reload", "active_reload_enabled",
	"perfect_start", "perfect_width", "jam_slowdown", "perfect_damage_mult", "perfect_buff_time"]
## A gun's right mouse settings, by the kind of use they belong to.
const SECOND_KNOBS: Array[String] = ["second_rounds", "second_damage", "second_rest", "kick_push", "kick_hop", "kick_hold"]
const CHARGED_KNOBS: Array[String] = ["charged_time", "charged_damage", "charged_pierce", "charged_rest"]
const BURN_KNOBS: Array[String] = ["burn_time", "burn_rate", "burn_damage", "burn_builds"]
const CANT_AIM := {"Loadout/aim_needs_scope": [true], "ads_scope": [false]}   ## (with Aim Down Sights on) it can't aim: WeaponStats.can_aim


## All of it: `out` comes with each gun's own section (WeaponHandler.lab_sections); the settings all guns share
## (section "Loadout": its old name, what they saved is under it) come right after the first.
static func sections(gun: Gun, out: Array) -> Array:
	if not out.is_empty():
		out.insert(1, ["Loadout", [gun], "Weapons", true])
	for e: Array in out:
		for d: WeaponDef in Weapons.LIST:
			if e[0] == d.lab_section and e.size() == 4:
				e.append(_unused(d))
				e.append(_needs(d))
	for d: WeaponDef in Weapons.LIST:
		if gun.works(d) and d.lab_section != "":
			out.append_array(_shot_sections(d))
	return out


## How this gun's shots look and fly, and what it throws, if it throws something.
static func _shot_sections(d: WeaponDef) -> Array:
	var out := []
	var thrown: ShotDef = null
	var abilities := d.abilities()
	for a: WeaponAction in d.actions:
		if a == null or not a.throws():
			continue
		var section := "%s %s" % [d.lab_section, a.word]
		if a.button == WeaponAction.UseButton.PRIMARY:
			thrown = a.shot
		elif a.shot is TossDef:   # (the pistol's tossed bullet, and what it becomes when you hit it)
			var burning := (a.shot as TossDef).ignites
			var need := _picked(d, abilities.find(a), d.lab_section + "/")
			out.append([d.lab_section + " tossed bullet", [a.shot], "Weapons", true, NOT_FOR_SECOND + NOT_FOR_YOURS + NOT_FOR_TOSS + ["damage", "radius"], {"": need}])
			if burning != null:
				out.append([d.lab_section + " burning bullet", [burning], "Weapons", true,
					(NOT_FOR_SECOND + NOT_FOR_YOURS).filter(func(n: String) -> bool: return n != "homing") + NOT_FOR_TOSS + ["gravity", "life", "shoot_size", "shoot_after"], {"": need}])
				out.append_array(_spark_needs(burning.hit_sparks, need))
		else:   # (the rifle's grenade)
			var need := _picked(d, abilities.find(a), d.lab_section + "/")
			out.append([section, [a.shot], "Weapons", true, NOT_FOR_SECOND + NOT_FOR_YOURS, _in_the_air({"": need})])
			out.append_array(_explosion_sections(section, a.shot, section, need))
			out.append_array(_spark_needs(a.shot.hit_sparks, need))
			out.append_array(_spark_needs(a.shot.air_hit_sparks, LabKnobs.both(need, {section + "/shoot_size": [LabKnobs.SOME]})))
	var its_shots := d.lab_section + " shots"
	if thrown != null:   # (its direct damage is the gun's, and what stops it is for enemies' shots: not here)
		var unused: Array[String] = ["damage", "flags"]
		if thrown.split == null:
			unused.append("split_in_air")
		if thrown.leave == "":
			unused.append("leave_time")
		out.append([its_shots, [thrown], "Weapons", true, unused + NOT_FOR_YOURS, _in_the_air({})])
		out.append_array(_explosion_sections(d.lab_section, thrown, its_shots))
	else:   # (its colour after a perfect reload: with one)
		out.append([its_shots, [d.streak_now()], "Weapons", false, [], {"boosted_color": {"Ammo/endless": [false],
			d.lab_section + "/magazine_enabled": [true], d.lab_section + "/active_reload_enabled": [true]}}])
	return out


## How what it throws explodes: the looks it has of its own, each with its sparks. `shots`: the section of the shot
## itself. `need`: what has to be set for it to be thrown at all.
static func _explosion_sections(section: String, shot: ShotDef, shots: String, need := {}) -> Array:
	var out := []
	for e: Array in [["explosion", shot.explosion, need], ["air explosion", shot.air_explosion, LabKnobs.both(need, {shots + "/shoot_size": [LabKnobs.SOME]})]]:
		var look := e[1] as ExplosionLook
		if look == null:
			continue
		out.append(["%s %s" % [section, e[0]], [look], "Weapons", false, [], {"": e[2]}])
		if look.sparks != null:
			out.append(["%s %s sparks" % [section, e[0]], [look.sparks], "Weapons", false, [], {"": e[2]}])
	return out


## The sparks off an enemy it hits: their section is EffectBook's, only what it needs comes from here.
static func _spark_needs(sparks: HitSparkLook, need: Dictionary) -> Array:
	for e: Array in EffectBook.HITS:
		if e[1] == sparks:
			return [[e[0], [], e[2], false, [], {"": need}]]
	return []


## `needs`, and what only does something on a shot you can shoot in the air.
static func _in_the_air(needs: Dictionary) -> Dictionary:
	for k in IN_THE_AIR:
		needs[k] = {"shoot_size": [LabKnobs.SOME]}
	return needs


# ---------------------------------------------------------------- a gun's own section

## The settings that do nothing on this gun, whatever the others are set to (the Lab leaves them out): what only a gun
## that charges, fires bullets or has a magazine reads, and its right mouse's: the ones no ability of it reads, and the
## pick when there's nothing to pick from.
static func _unused(d: WeaponDef) -> Array[String]:
	var out: Array[String] = []
	var shot := d.action(&"fire")
	if shot != null and shot.trigger != WeaponAction.Trigger.CHARGE:
		out.append_array(FOR_CHARGING)
	if shot != null and shot.throws():
		out.append_array(FOR_BULLETS)
	else:   # (a bullet has no speed of its own)
		out.append("charge_min_speed")
	if not d.costs_magazine():
		out.append_array(FOR_MAGAZINES)
	var used := {}
	var uses := 1 if d.aims() else 0
	for a in d.abilities():
		if a.shoots():
			uses += 1
			for k in _second_knobs(a):
				used[k] = true
	for k: String in SECOND_KNOBS + CHARGED_KNOBS + BURN_KNOBS:
		if not used.has(k):
			out.append(k)
	if uses < 2:
		out.append("right_mouse")
	return out


## What this gun's settings need besides (WeaponStats.lab_needs says the rest): an ability's only show while Right
## Mouse picks it, aiming's while it picks aiming. With one ability and aiming there's only a pick while it can aim.
static func _needs(d: WeaponDef) -> Dictionary:
	var out := {}
	var abilities := d.abilities()
	for k: String in SECOND_KNOBS + CHARGED_KNOBS + BURN_KNOBS:
		var picks := []   # (any of the abilities that read it)
		for i in abilities.size():
			if abilities[i].shoots() and _second_knobs(abilities[i]).has(k):
				picks.append(_picked(d, i))
		if not picks.is_empty():
			out[k] = picks[0] if picks.size() == 1 else {LabKnobs.ANY: picks}
	var fires := d.action(&"fire")
	if fires != null and fires.throws():   # (nothing flies out of one that throws, but with a bolt)
		out["drops_casing"] = {"bolt_action": [true]}
	if d.aims() and not abilities.is_empty():
		var aiming := {"right_mouse": range(abilities.size(), WeaponStats.RIGHT_MOUSE_MOST + 1)}
		for k in WeaponStats.AIMING:
			out[k] = aiming
		out["ads_recoil_mult"] = {LabKnobs.ANY: [CANT_AIM, aiming]}   # (one that can't aim has it all the time)
		if abilities.size() == 1:
			out["right_mouse"] = WeaponStats.CAN_AIM
	return out


## What has to be set for right mouse to be ability `i` of this gun (WeaponDef.second_now): its number, and for the
## last one any number above it too while the gun can't aim. `at`: "Pistol/" when another section asks.
static func _picked(d: WeaponDef, i: int, at := "") -> Dictionary:
	var pick := at + "right_mouse"
	var last := d.abilities().size() - 1
	if i < last:
		return {pick: [i]}
	var above := range(last + 1, WeaponStats.RIGHT_MOUSE_MOST + 1)
	if not d.aims():
		return {pick: [last] + above}
	return {LabKnobs.ANY: [{pick: [last]}, {pick: above, at + "ads_enabled": [false]}, {pick: above, "Loadout/aim_needs_scope": [true], at + "ads_scope": [false]}]}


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
