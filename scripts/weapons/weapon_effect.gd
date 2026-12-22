@tool
@icon("res://assets/editor_icons/weapon_data.svg")
class_name WeaponEffect
extends Resource
## Something extra a weapon's hits do, and when (docs/weapons.md): "x1.5 damage while sliding",
## "builds burning in the air", "the first hit after switching is a critical". A weapon lists
## its effects (WeaponDef.effects); every hit of that weapon checks each one, through the one
## place all your hits go (Combat.strike). Nothing here names a weapon or an enemy, so any
## weapon can use any effect file.

## What it lands on (WeaponEffect.target).
const T_WEAK := 1      ## a weak spot (a body part of the weak kind)
const T_OPENING := 2   ## an opening: broken, recovering after an attack, flinching, or held by a condition

## Its name in plain words (codex, Lab): "air shot", "swap strike".
@export var title := ""
## When it applies, about you (in the air, sliding, just after a perfect dodge...). Empty: always.
## For a thrown or flying thing: what you were doing when it left you.
@export var when: StateCheck
## Which kinds of hit it's about (resources/hit_kinds/). Empty: the weapon's own hits (a gun's
## shots, the sword's cuts). Punches, hook punches, slams and parried shots while it's in your
## hands count only when listed (they keep their own tags and credit; only this effect is added).
@export var on: Array[HitKind] = []
## What the hit must land on (none ticked: anything). An opening: an enemy that's broken,
## recovering after an attack, flinching, or held (frozen, thrown up).
@export_flags("A weak spot", "An opening") var target := 0
## A condition that must be on what it hits (marked, wet...). Empty: none needed.
@export var target_has: ConditionDef

@export_group("What it does")
## Its hits' damage times this (1 = no change; 1.5 = half again).
@export_range(0.0, 10.0, 0.05, "or_greater") var damage_mult := 1.0
## How hard its hits push posture (the bar that breaks an enemy), times this.
@export_range(0.0, 10.0, 0.05, "or_greater") var posture_mult := 1.0
## Words added to what its hits are ("fire", "precise"...): enemies answer these.
@export var add_tags := PackedStringArray()
## Conditions its hits build up on top (burning, wet...), and how much each.
@export var builds: Dictionary[ConditionDef, float] = {}
## Its hits show as criticals (the big number, the critical sound).
@export var crit := false
## A word shown where the hit lands when this applies ("OPENING"). Empty: none.
@export var word := ""
@export var word_color := Color(1.0, 0.8, 0.3)


## Does it apply to a hit of `kind` (&"hit", &"punch", &"hook", &"slam", &"parry"), with you
## in state `s`, `moves` being what you were doing when the hit left you (-1: now)? `own`: the
## weapon's own hit (false: a punch, slam or parried shot while it's in your hands). `facts`: what it
## lands on (T_WEAK, T_OPENING: target_facts()); `conds`: the Conditions of what it lands on.
func applies(s: Variant, kind: StringName, moves := -1, own := true, facts := 0, conds: Variant = null) -> bool:   # (s: your PlayerState)
	if on.is_empty():
		if not own:
			return false
	elif not on.any(func(k: HitKind) -> bool: return k != null and k.id == kind):
		return false
	if target != 0 and facts & target == 0:
		return false
	if target_has != null and (conds == null or not conds.call("has", target_has)):
		return false
	if when == null or when.is_empty():
		return true
	return when.test(s, moves)


## It in plain words: "x1.5 damage, builds burning 30 - while sliding".
func describe() -> String:
	var does := PackedStringArray()
	if not is_equal_approx(damage_mult, 1.0):
		does.append("x%s damage" % _num(damage_mult))
	if not is_equal_approx(posture_mult, 1.0):
		does.append("x%s posture" % _num(posture_mult))
	if not add_tags.is_empty():
		does.append("counts as " + ", ".join(add_tags))
	for c: ConditionDef in builds:
		if c != null:
			does.append("builds %s %s" % [c.label().to_lower(), _num(builds[c])])
	if crit:
		does.append("critical hits")
	var text := ", ".join(does) if not does.is_empty() else "nothing yet"
	var hits := PackedStringArray()
	for k: HitKind in on:
		if k != null:
			hits.append(k.plural if k.plural != "" else k.title)
	if not hits.is_empty():
		text += " (" + ", ".join(hits) + ")"
	var on_what := PackedStringArray()
	if target & T_WEAK:
		on_what.append("a weak spot")
	if target & T_OPENING:
		on_what.append("an opening")
	if not on_what.is_empty():
		text += " on " + " or ".join(on_what)
	if target_has != null:
		text += " on something %s" % target_has.label().to_lower()
	var w := when.describe() if when != null else "always"
	return text if w == "always" else "%s - %s" % [text, w]


static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")


## What a hit at `at` lands on (T_WEAK, T_OPENING), asked of the target (a kit fighter, or one
## of its body parts). 0 for things that don't say.
static func facts_of(t: Object, at: Vector3) -> int:
	var b := body_of(t)
	return int(b.call("target_facts", at)) if b != null and b.has_method("target_facts") else 0


## The body behind `t` (a body part's box: its fighter), for its facts and conditions.
static func body_of(t: Object) -> Object:
	if t == null:
		return null
	var f: Variant = t.get("fighter")
	return f if f is Object and is_instance_valid(f) else t


func _validate_property(property: Dictionary) -> void:
	if Engine.is_editor_hint() and property["name"] == "add_tags":
		TagBook.suggest_hit_tags(property)
