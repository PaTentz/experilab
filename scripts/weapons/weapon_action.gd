@tool
@icon("res://assets/editor_icons/weapon_data.svg")
class_name WeaponAction
extends Resource
## One thing a weapon does (docs/weapons.md "Actions"): which button, how the
## button works it (its trigger), how it reaches what it hits (its delivery) and what it costs.
## A weapon lists its actions (WeaponDef.actions); one file can serve many weapons (every gun
## shoots with resources/weapons/shared/shoot_action.tres). The buttons, the key list on the HUD, the
## weapon events (which action) and the ammo read these, never the weapon's name.
## New triggers, deliveries and costs are added at the END of their lists (files store the
## number), each with the first weapon that needs it.

## Which button works it.
enum UseButton { PRIMARY, SECOND }
## How the button works it. Press: once per press (the sword's slash). Hold repeats: held, it goes
## again as soon as it can (a gun's fire rate). Charge: hold to charge, let go to release (the
## rail). Hold: on while held (aim, guard).
enum Trigger { PRESS, HOLD_REPEATS, CHARGE, HOLD }
## How it reaches what it hits. Hitscan: instantly down your aim (the guns). Swing: a blade's arc
## (the sword, its own code; the hammer and the whip: their `swings`, played by the Swinger).
## Projectile: something flies (its `shot` file: the fire bow, the bomb launcher, the test launcher).
## Stance: it hits nothing, it changes you (aiming down sights, a guard). Recall: it calls back what this weapon
## threw that comes back (the boomerang: ShotDef.returns_after), so it turns round at once.
enum Delivery { HITSCAN, SWING, PROJECTILE, STANCE, RECALL }
## What using it costs. None. Magazine: rounds from a magazine you reload (the size and reload are
## its gun numbers; ammo beyond the magazine: Lab > Weapons > "All guns: ammo").
enum Cost { NONE, MAGAZINE }

## The input each button is (InputMap names).
const INPUTS := ["fire", "aim"]

## Stable: the weapon events say it (&"fire", &"aim", &"slash", &"guard"), recordings may too.
@export var id := &""
## Its word on the key list ("shoot", "aim", "slash", "guard").
@export var word := ""
@export var button := UseButton.PRIMARY
@export var trigger := Trigger.HOLD_REPEATS
@export var delivery := Delivery.HITSCAN
@export var cost := Cost.NONE
@export_group("Hits")
## Conditions this action's hits build up, on top of the weapon's own, and how much each. A condition's meter is about 100: a light enemy fills sooner, a boss much later.
@export var builds: Dictionary[ConditionDef, float] = {}
@export_group("Projectile")
## (Projectile delivery) what flies: a shot file (resources/enemies/shots/, the same files enemies
## fire). How it flies, bounces, blasts and what it leaves is the file's; the gun's numbers set its
## damage (a direct hit does the gun's damage, the blast the file's blast in the same proportion)
## and its head bonus. One file per weapon that fires one (a bow's arrow, a launcher's bomb).
@export var shot: ShotDef
## Its speed at full strength, times the file's speed (your shots fly faster than enemies', which
## are slow so you can dodge them). A half-drawn bow: less (WeaponStats.charge_min_speed).
@export_range(0.2, 6.0, 0.05) var shot_speed := 1.0
@export_group("Swing")
## (Swing delivery, a swung weapon: the hammer, the whip) its swings in order, each a SwingDef
## file (its hits; its timing is the animation of the same name in the weapon's model). Press
## again in time and the next one plays: a combo. A charge trigger swings the first one when let
## go, harder the longer it was held.
@export var swings: Array[SwingDef] = []
@export_group("Heat")
## It fires nothing by itself: it pours out the gun's heat, which fires burning bullets for as long as it lasts
## (the AR's Burn Out; WeaponStats "Burn Out" says how fast and how hard).
@export var pours_heat := false


## Its InputMap action ("fire", "aim").
func input() -> String:
	return INPUTS[clampi(button, 0, INPUTS.size() - 1)]


## It fires something that flies (its `shot` file).
func throws() -> bool:
	return delivery == Delivery.PROJECTILE and shot != null


## It shoots: bullets, or something that flies.
func shoots() -> bool:
	return delivery == Delivery.HITSCAN or throws()
