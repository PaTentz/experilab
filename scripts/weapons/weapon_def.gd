@tool
class_name WeaponDef
extends Resource
## One weapon you can carry (resources/weapons/NAME/NAME_weapon.tres). Says
## what it is and who works it; everything else (the HUD, the D-pad wheel, the pause menu,
## online, bosses, sounds, the consultant) asks this instead of naming weapons.
## A new weapon = a WeaponDef (+ its WeaponStats if it's a gun) and a line in the roster (roster.tres): its
## Lab section and tab, its aim assist and the rest come from those files, nothing else names it.

## Who works it (its WeaponHandler, docs/weapons.md). New families of weapons add a kind here
## (at the END: files store the number) and a handler that works it.
enum Kind { GUN, BLADE, SWUNG }

const PLAIN_STREAK: StreakDef = preload("res://resources/weapons/rifle/rifle_streak.tres")   ## how a gun's shots look when its file has no streak
const TWO_HANDS: CarryPose = preload("res://resources/player/carry/two_hands.tres")   ## how others see a gun carried when its file says nothing
const SWUNG_CARRY: CarryPose = preload("res://resources/player/carry/swung.tres")   ## ...and a swung weapon

## Stable: written in recordings and used by code that cares which weapon it is. Never reuse.
@export var id := &""
@export var title := ""                   ## its name on the HUD, the wheel and the pause menu
## GUN: the Gun fires it with `stats`. BLADE: the Sword works it; the gun stands down. SWUNG:
## the Swinger works it (its `melee` numbers and its actions' swings: the hammer, the whip).
@export var kind := Kind.GUN
@export var stats: WeaponStats            ## (guns) how it shoots
## (swung weapons: the hammer, the whip) its numbers: what its Lab section edits. Its hits are in
## its actions' swing files.
@export var melee: MeleeStats
## (blades: the sword) its numbers: how it swings, guards and moves (BladeStats). What its Lab
## section edits. Empty: the defaults.
@export var blade: BladeStats
@export var lab_section := ""             ## its section in the Lab (a gun: its stats; a blade: its blade numbers; a swung weapon: its melee numbers)
@export var lab_tab := "Weapons"          ## the Lab tab that section sits in
## Whether you carry it: a gun's own `stats.in_loadout` (its Lab section), a blade's Sword on/off.

@export_group("Use")
## Its main category (the one way weapons are grouped: the key list, the codex, enemies reading
## you, loadout rules later). Ranged: enemies watch your crosshair on them (and their weak spot).
## Melee: enemies watch you closing in with it; boss records count it as "melee".
@export_enum("Ranged", "Melee") var category := 0
## What it is, in weapon tags from the one known list (resources/tags.tres: "automatic", "spread",
## "precise", "blade", "launcher"...): as many as fit. Upgrades, loadout rules and enemies read
## these. (Its hit_tags below say what its HITS are.)
@export var tags := PackedStringArray()
## How far it reaches, in metres: a melee weapon's arc (enemies see a swing coming from this
## far). 0: its handler says (a gun: its max range; the sword: its Lab reach).
@export var reach := 0.0
## What it does, one action per button (docs/weapons.md "Actions"): left mouse (the gun's shot,
## the sword's slash) and right mouse (aim, guard; none: right mouse does nothing with it). Each
## says its trigger, delivery, cost and its word on the key list. The ones several weapons
## use are in resources/weapons/shared/.
@export var actions: Array[WeaponAction] = []

@export_group("Aim")
## Its crosshair (sized by its live spread). "From its gun stats": each gun's own crosshair knob
## in its Lab section. Cross: the gap shows the spread. Circle: the cone (shotguns). Dot: tiny,
## for precise guns. Its own: its handler draws it (WeaponHandler.draw_crosshair: the sword's
## curves); a handler without one shows the cross. Small cross: a tiny plus.
@export_enum("From its gun stats:-1", "Cross:0", "Circle:1", "Dot:2", "Its own:3", "Small cross:4") var crosshair := -1
## Controller aim help for it: 1 = normal, 0 = none. Below 0 = from its gun stats (each gun's own
## aim_assist knob in its Lab section).
@export_range(-1.0, 2.0, 0.05) var aim_assist := -1.0

@export_group("Looks")
## Its model (points forward, -Z). Its "Muzzle" marker is where shots and the flash leave; a
## "Grip" part is where the hand holds it. The same model for everyone: in your hands (first
## person, no shadow) and in a friend's hand online (friend_scale, casting a shadow).
## A blade leaves it empty: its model is in its own numbers (BladeStats, Model).
@export var hands_model: PackedScene
@export var friend_scale := 0.7   ## how big it is in a friend's hand compared with yours (yours sits right by the camera): so that its grip fits his hand
## How others see him carry it (a CarryPose: resources/player/carry/). Empty: up in both hands, as a gun. His hands go to the
## HandHolds in its scene: "FriendHand" (right; none: "Hand", or the "Grip") and "FriendHandLeft" (none: his left hand is free).
@export var carry: CarryPose

@export_group("Shots")
## (guns that don't throw something) How its shots look on their way and where they land. Empty: the rifle's.
@export var streak: StreakDef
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
## The sparks that fly off an enemy it hits, its own (a HitSparkLook file: resources/fx/hits/). Empty: the plain ones.
@export var hit_sparks: HitSparkLook
## What its hits ARE, in the shared language (docs/boss_kit.md, "Hits"): "bullet", "precise",
## "melee", "blade", "beam", "explosive", "fire"... Enemies built on the fight kit answer these
## words (a weak spot that takes double from "precise", armour that cracks from "explosive"),
## never the weapon's name, so a new weapon works on every enemy from day one.
@export var hit_tags := PackedStringArray()
## How hard its hits push an enemy's posture (the bar that breaks it), per point of damage: 1 =
## as much as the damage. More = it staggers enemies sooner; less = it only wears down health.
@export var posture_mult := 1.0
## Conditions its hits build up on what they hit (burning, wet...: docs/conditions.md), and how
## much each (a condition's meter on an enemy is about 100; more = it starts sooner).
@export var builds: Dictionary[ConditionDef, float] = {}
## Extra things its hits do, and when ("more damage while sliding"): one WeaponEffect file each,
## checked on every hit of it. Empty: its hits are just its hits.
@export var effects: Array[WeaponEffect] = []

@export_group("Codex")
## Its full name in the codex and the key list ("assault rifle"; empty: its title).
@export var full_name := ""
## What the codex says about it (pause menu > Codex > Your moves): a gun's line goes on the
## Guns page, or a page of its own (codex_own_page). BBCode; {key} = its number key, and {do} {tell}
## {bad} ... {end} colour words like the rest of the codex. Empty: not in the codex.
@export_multiline var codex := ""


## Its codex text gets a page of its own (the sword). Off: a line on the Guns page.
@export var codex_own_page := false


## A melee weapon (category Melee): enemies watch you closing in, records say "melee".
func is_melee() -> bool:
	return category == 1


## Its parts in one line for the codex: category, its weapon tags, what each button does and
## what it costs ("ranged · automatic · LMB shoot (magazine) · RMB aim").
func parts_line() -> String:
	var out := PackedStringArray(["melee" if is_melee() else "ranged"])
	out.append_array(tags)
	for a in actions:
		if a != null and a.word != "" and (a.button == WeaponAction.UseButton.PRIMARY or a == second_now(stats)):   # (right mouse: only what it does now)
			out.append("%s %s%s" % [Keys.name_of("fire" if a.button == WeaponAction.UseButton.PRIMARY else "aim", false, false), a.word,
				" (magazine)" if a.cost == WeaponAction.Cost.MAGAZINE else ""])
	return " · ".join(out)


## Its crosshair style now (see `crosshair`): its own, else its gun stats' (`s`: the live ones).
func crosshair_style(s: WeaponStats) -> int:
	if crosshair >= 0:
		return crosshair
	return s.crosshair if s != null else 0


## How strong a controller's aim help is with it (see `aim_assist`; `s`: the live gun stats).
func assist_power(s: WeaponStats) -> float:
	if aim_assist >= 0.0:
		return aim_assist
	return s.aim_assist if s != null else 0.0


## Its action with this id (&"fire", &"aim", &"slash"...), or null.
func action(action_id: StringName) -> WeaponAction:
	for a in actions:
		if a != null and a.id == action_id:
			return a
	return null


## Its action on this button (WeaponAction.UseButton), or null: the button does nothing with it.
func action_on(button: int) -> WeaponAction:
	for a in actions:
		if a != null and a.button == button:
			return a
	return null


## What right mouse does with it right now (`s`: its live gun stats): of its second actions that are
## allowed, the one its numbers pick (WeaponStats.right_mouse, from 0; the others are kept for its variants).
## Aiming comes after the others, and only while the gun can (WeaponStats.can_aim): so the others keep their
## numbers whether it can or not. A number past the last picks the last. Null: nothing.
func second_now(s: WeaponStats) -> WeaponAction:
	var all := seconds(s)
	return all[clampi(s.right_mouse if s != null else 0, 0, all.size() - 1)] if not all.is_empty() else null


## Its right mouse uses that are allowed now: its abilities, then aiming.
func seconds(s: WeaponStats) -> Array[WeaponAction]:
	var out := abilities()
	if aims() and s != null and s.can_aim():
		out.append(action(&"aim"))
	return out


## Its right mouse uses besides aiming, in its file's order.
func abilities() -> Array[WeaponAction]:
	var out: Array[WeaponAction] = []
	for a in actions:
		if a != null and a.button == WeaponAction.UseButton.SECOND and a.id != &"aim":
			out.append(a)
	return out


## Its file has aiming on right mouse (whether it can now: WeaponStats.can_aim).
func aims() -> bool:
	return action(&"aim") != null


## Its word for a button on the key list ("shoot", "aim"; empty: that button does nothing).
func word_on(button: int) -> String:
	var a := action_on(button)
	return a.word if a != null else ""


## Its main action costs rounds from a magazine (its gun numbers say how many; the Lab can turn
## the magazine off).
func costs_magazine() -> bool:
	var a := action_on(WeaponAction.UseButton.PRIMARY)
	return a != null and a.cost == WeaponAction.Cost.MAGAZINE


## How its main action reaches what it hits (WeaponAction.Delivery), -1: it has none.
func delivery() -> int:
	var a := action_on(WeaponAction.UseButton.PRIMARY)
	return a.delivery if a != null else -1


## How its shots look: its own, or the plain one.
func streak_now() -> StreakDef:
	return streak if streak != null else PLAIN_STREAK


## Whether it exists as the game starts (its file: a gun's and a swung weapon's in_loadout, a blade's enabled).
func starts_carried() -> bool:
	if stats != null:
		return stats.in_loadout
	if blade != null:
		return blade.enabled
	return melee.in_loadout if melee != null else true


## How others see him carry it (see `carry`).
func carry_now() -> CarryPose:
	if carry != null:
		return carry
	return SWUNG_CARRY if kind == Kind.SWUNG else TWO_HANDS


## Its model as a friend holds it online: the very one you hold, sized to their figure and casting a shadow.
## `fallback`: a gun's model when this gun has none.
func make_friend_model(fallback: PackedScene = null) -> WeaponModel:
	var scene := hands_model if hands_model != null else (blade.model_scene() if blade != null else fallback)
	var m: WeaponModel = scene.instantiate() as WeaponModel if scene != null else null
	if m == null:
		return null
	m.scale = Vector3.ONE * friend_scale
	m.position = -m.friend_anchor(carry_now().left_leads) * friend_scale   # (what he holds it by is where he holds it)
	for g: Node in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	m.held_in_hand()
	m.stats = stats
	return m


func _validate_property(property: Dictionary) -> void:
	if not Engine.is_editor_hint():
		return
	match String(property["name"]):
		"tags":
			TagBook.suggest_weapon_tags(property)
		"hit_tags":
			TagBook.suggest_hit_tags(property)
