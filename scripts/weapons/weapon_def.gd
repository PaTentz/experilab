class_name WeaponDef
extends Resource
## One weapon you can carry (one .tres in res://resources/weapons/, Inspector-editable). Says
## what it is and who works it; everything else (the HUD, the D-pad wheel, the pause menu,
## online, bosses, sounds, the consultant) asks this instead of naming weapons.
## A new weapon = a WeaponDef (+ its WeaponStats if it's a gun) and a line in Weapons.LIST: its
## Lab section and tab, its aim assist and the rest come from those files, nothing else names it.

enum Kind { GUN, BLADE }

## Stable: written in recordings and used by code that cares which weapon it is. Never reuse.
@export var id := &""
@export var title := ""                   ## its name on the HUD, the wheel and the pause menu
## GUN: the Gun fires it with `stats`. BLADE: the Sword works it; the gun stands down.
@export var kind := Kind.GUN
@export var stats: WeaponStats            ## (guns) how it shoots
@export var lab_section := ""             ## its section in the Lab (a gun: its stats; a blade: the Sword)
@export var lab_tab := "Weapon"           ## the Lab tab that section sits in
## Whether you carry it: a gun's own `stats.in_loadout` (its Lab section), a blade's Sword on/off.

@export_group("Looks")
## Its model (points forward, -Z). Its "Muzzle" marker is where shots and the flash leave; a
## "Grip" part is where the hand holds it. The same model for everyone: in your hands (first
## person, no shadow) and in a friend's hand online (friend_scale, casting a shadow).
## Blades leave it empty: the sword's look is SwordModel.
@export var hands_model: PackedScene
@export var friend_scale := 0.7   ## how big it is in a friend's hand compared with yours (yours sits right by the camera)

@export_group("Shots")
@export var shot_color := Color(1.0, 0.92, 0.45)   ## its tracers
@export var tracer_width := 1.0           ## how thick its tracers are (1 = the rifle's)
@export var tracer_time := 0.07           ## seconds its tracers hang in the air
@export var beam_by_charge := false       ## the tracer thickens with the charge (the rail)
@export var shot_sounds := PackedStringArray(["shot"])   ## played on each shot, in order
@export var sound_by_charge := false      ## the first sound is louder and lower with more charge (the rail)
## Its reload, heard: each sound plays when the reload gets this far (0..1), in step with what
## the model shows (the rifle's magazine out / in / the handle, the shotgun's shells, the
## sniper's bolt). Empty: the plain reload click and the "reloaded" beeps.
@export var reload_sounds := PackedStringArray()
@export var reload_cues := PackedFloat32Array()   ## how far through the reload each of reload_sounds plays (0..1, in order)
## A charging weapon (charge_time above 0), heard: the hum while you hold (it climbs to full in
## the charge time) and the ping when it's full. Empty: silent.
@export var charge_sound := "rail_charge"
@export var charge_full_sound := "rail_ready"
## What it feels like to be hit by it (the consultant answers each differently).
@export var hit_word := "bullet"

@export_group("Hits")
## What its hits ARE, in the shared language (docs/boss_kit.md, 3): "bullet", "precise",
## "melee", "blade", "beam", "explosive", "fire"... Enemies built on the fight kit answer these
## words (a weak spot that takes double from "precise", armour that cracks from "explosive"),
## never the weapon's name, so a new weapon works on every enemy from day one.
@export var hit_tags := PackedStringArray()
## How hard its hits push an enemy's posture (the bar that breaks it), per point of damage: 1 =
## as much as the damage. More = it staggers enemies sooner; less = it only wears down health.
@export var posture_mult := 1.0

@export_group("Codex")
## Its full name in the codex and the key list ("assault rifle"; empty: its title).
@export var full_name := ""
## What the codex says about it (pause menu > Codex > Your moves): a gun's line goes on the
## Guns page, a blade gets a page of its own. BBCode; {key} = its number key, and {do} {tell}
## {bad} ... {end} colour words like the rest of the codex. Empty: not in the codex.
@export_multiline var codex := ""


func is_blade() -> bool:
	return kind == Kind.BLADE


## Where a friend's hand holds the model (their figure's grip point; the model's Grip lands here).
const FRIEND_HOLD := Vector3(0.0, -0.05, -0.02)


## Its model as a friend holds it online: the very one you hold (a blade: SwordModel), sized to
## their figure and casting a shadow. `fallback`: a gun's model when this gun has none.
func make_friend_model(fallback: PackedScene = null) -> WeaponModel:
	if is_blade():
		return SwordModel.new()
	var scene := hands_model if hands_model != null else fallback
	var m: WeaponModel = scene.instantiate() as WeaponModel if scene != null else null
	if m == null:
		return null
	m.scale = Vector3.ONE * friend_scale
	var grip := m.get_node_or_null("Grip") as Node3D
	m.position = FRIEND_HOLD - (grip.position * friend_scale if grip != null else Vector3.ZERO)
	for g: Node in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if "friend" in m:   # (the rail: its coils burn while they charge, not by your charge)
		m.set("friend", true)
	m.held_in_hand()   # (its "Hold" turns it in their hand, round the grip, as it turns in yours)
	m.stats = stats
	return m
