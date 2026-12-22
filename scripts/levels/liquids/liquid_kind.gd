@tool
@icon("res://assets/editor_icons/place_data.svg")
class_name LiquidKind
extends Resource
## What a liquid is (docs/liquids.md): one file per kind in res://resources/liquids/ (water,
## lava). Every Liquid of a kind reads the same file, so changing the file changes all of
## them. A new liquid (acid, slime, tar...) = a new file here, no code.

@export var title := "Water"   ## its name (the editor, the docs)

@export_group("Look")
## How its surface looks. Empty: the lava look from the Lab (Look > lava_shader, plate size,
## flow, glow), so every lava in the game changes together.
@export var material: Material
## The view while your eyes are under its surface: the colour, and how thick it is (alpha:
## 0 = clear, 1 = you see nothing).
@export var under_color := Color(0.06, 0.28, 0.34, 0.5)
@export var splash_color := Color(0.78, 0.92, 1.0)   ## the drops thrown up when something falls in
@export var sparks := false   ## sparks drift up off its surface (lava's embers; the Lab's lava_embers switch turns them off too)

@export_group("Body")
## On: you sink in and swim when it's deeper than your chest (water). Off: its surface holds
## you up like a floor (lava: you stand on it while it burns you).
@export var swim := true
## Walking in it (deeper than your shins, shallower than your chest): your top speed times
## this at chest height, easing back to full speed toward your shins (lower = thicker,
## more sluggish wading). Enemies wading slow down the same way.
@export_range(0.1, 1.0, 0.05) var wade_speed := 0.7
## Swimming in it: your swimming speed times this (lower = thicker, like tar).
@export_range(0.1, 2.0, 0.05) var swim_speed := 1.0

@export_group("Harm")
## Damage each time it hurts you while you're in it (0 = harmless, like water).
@export_range(0.0, 200.0, 0.5, "or_greater") var damage := 0.0
## Seconds between hurts while you stay in it.
@export_range(0.05, 5.0, 0.05) var hit_every := 0.4
## Upward kick when it hurts you, in m/s (lava's hot foot: it pops you up so you can get out).
@export_range(0.0, 30.0, 0.5) var bounce := 0.0
## What it allows: a dash gets you through it, the sword's guard stops it, unless ticked here (lava: neither).
@export_flags("Can't dodge", "Can't block", "Can't parry") var flags := 0
## What got you, in words (the death screen, the recordings). Empty: its name.
@export var what := ""
## The HUD's warning while you're in it ("LAVA!"); empty: no warning.
@export var warning := ""
## How the burst looks when it hurts you, its own (a BurstLook file: resources/fx/bursts/). Empty: the plain one.
@export var burn: BurstLook

@export_group("Conditions")
## What being in it builds up on you and on enemies (water: wet, lava: burning;
## docs/conditions.md). Empty: nothing.
@export var gives: ConditionDef
## How fast it builds it, per second in it (more = it starts sooner; about 100 fills a meter on you).
@export_range(0.0, 2000.0, 5.0) var gives_per_s := 200.0


## It hurts (damage over zero).
func hurts() -> bool:
	return damage > 0.0


## Is this the kind `o` (the same file; a copy made from that file in code counts too: it
## keeps the file's path in its "from" meta).
func is_kind(o: LiquidKind) -> bool:
	if o == null:
		return false
	if o == self:
		return true
	var mine: String = resource_path if resource_path != "" else str(get_meta("from", ""))
	return mine != "" and (mine == o.resource_path or mine == str(o.get_meta("from", "")))
