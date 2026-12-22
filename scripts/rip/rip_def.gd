@tool
@icon("res://assets/editor_icons/weapon_data.svg")
class_name RipDef
extends Resource
## One way to tear health out of an enemy (docs/rip_it_out.md): which hit it is, how much health
## comes out, and how. Lives in the rip book (resources/rip/rip_book.tres). A weapon row (weapon
## + action) wins over a hit-kind row.

## Its name in the book (and in the recordings).
@export var id := &""
## The way the hit lands: "punch" (your bare fist), "hook" (a hook punch), "slam" (your body slam). Empty: any (match by
## the tag below, or use the weapon fields below).
@export var hit_kind := &""
## The weapon it's for (its WeaponDef id: "plasma_whip", "chainsaw", "hammer"). Empty: any.
@export var weapon := &""
## The weapon's action (WeaponAction id: "pull", "rip", "uppercut"). Empty: any of its actions.
@export var action := &""
## A tag the hit must carry ("slam": the hammer overhead, a swing that slams down). Empty: any.
@export var tag := ""
## Health it tears out (you have 100; a punch parry gives 10). It can't take more than the enemy
## still holds.
@export_range(0.0, 100.0, 0.5, "or_greater") var health := 5.0
## How many shards it comes out as (the health split between them). More = a bigger spray.
@export_range(1, 12, 1) var shards := 1
## On: it spills on the floor around the enemy (you walk in to take it). Off: it flies straight
## to you (straight away, from any distance).
@export var spill := false
## Times this when the enemy is in the air (launched, thrown, jumping): the uppercut into a pull,
## a spike. 1 = no difference.
@export_range(1.0, 5.0, 0.05, "or_greater") var air_mult := 2.0
## Its name in plain words (the Codex's Heals page lists every row).
@export var title := ""


## Does this row answer that hit? `kind`: the hit's kind; `tags`: its tags; `weapon_id` / `action_id`: what was
## armed when it landed ("" = a bare hit).
func matches(kind: StringName, weapon_id: StringName, action_id: StringName, tags := PackedStringArray()) -> bool:
	if tag != "" and not tags.has(tag):
		return false
	if weapon != &"":
		return weapon_id == weapon and (action == &"" or action_id == action)
	if weapon_id != &"" or (hit_kind == &"" and tag == ""):
		return false
	return hit_kind == &"" or kind == hit_kind


func _validate_property(property: Dictionary) -> void:
	if not Engine.is_editor_hint():
		return
	match String(property["name"]):
		"hit_kind":
			TagBook.suggest(property, PackedStringArray(HitKinds.all().map(func(k: HitKind) -> String: return String(k.id))))
		"weapon":
			TagBook.suggest(property, weapon_ids())
		"tag":
			TagBook.suggest_hit_tags(property)


## The weapons there are: each has a folder named after its id, with <id>_weapon.tres in it. Without loading a single one.
static func weapon_ids() -> PackedStringArray:
	const FOLDER := "res://resources/weapons/"
	var out := PackedStringArray()
	for entry: String in ResourceLoader.list_directory(FOLDER):
		var folder := entry.trim_suffix("/")
		if ResourceLoader.exists(FOLDER + folder + "/" + folder + "_weapon.tres"):
			out.append(folder)
	return out
