@tool
@icon("res://assets/editor_icons/hit_data.svg")
class_name HitPayload
extends Resource
## What a hit does when it lands, in ONE file shape for everyone (docs/hits.md): a swing, an
## enemy's or a swung weapon's (HitDef), a projectile, yours or theirs (ShotDef), blades out of
## the floor (StabDef). Whatever reads hits reads these words and numbers, never the name of
## what dealt it, so a new weapon or enemy works with everything there is.

## Health it takes. (An enemy's: times the Lab's enemy_damage.) For a sense of scale on you: a
## light hit 8-12% of your health, a medium one 20-30%, a heavy one 40-60%.
@export var damage := 10.0
## What the hit IS, in the shared language: "melee", "heavy", "fire", "explosive"... (an
## enemy's projectile says "shot"). Everything that reacts to hits reads these words.
@export var tags := PackedStringArray()
## What it allows. Can't dodge: the dash's perfect dodge doesn't get you out of it. Can't
## block: the guard lets it straight through (a grab). Can't parry: the guard only blocks it.
@export_flags("Can't dodge", "Can't block", "Can't parry") var flags := 0
## Conditions it builds up on what it hits (burning, wet...: docs/conditions.md), and how much
## each (a meter is about 100; more = it starts sooner).
@export var builds: Dictionary[ConditionDef, float] = {}

@export_group("Moving what it hits")
## Shoves what it hurts away from where the hit came from, in metres per second (0 = no shove
## beyond the usual flinch). More = it slides further. Heavy enemies move less (their weight).
@export_range(0.0, 60.0, 0.5, "or_greater") var push := 0.0
## Throws what it hurts upward, in metres per second (8 = about a metre and a half up). More =
## higher. Heavy enemies go less high.
@export_range(0.0, 40.0, 0.5, "or_greater") var lift := 0.0
## Drags what it hurts TOWARD where the hit came from, in metres per second (a whip, a hook).
## More = it's yanked in harder. Something too heavy doesn't come (the hit's result says so).
@export_range(0.0, 60.0, 0.5, "or_greater") var pull := 0.0


## The hit, ready to land: `amount` is its health (the damage times whatever scales it),
## `from` the way it travels, `source` who or what it is in words.
func info(amount: float, from: Vector3, source: String) -> HitInfo:
	var h := HitInfo.make(amount, from, source, flags, tags)
	h.build = builds
	h.push = push
	h.lift = lift
	h.pull = pull
	return h


func _validate_property(property: Dictionary) -> void:
	if Engine.is_editor_hint() and property["name"] == "tags":
		TagBook.suggest_hit_tags(property)
