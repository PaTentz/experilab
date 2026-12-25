class_name ModeInfo
extends Resource
## One thing you can play: VERTIGO, a fight, the weapon range, the practice place. Each is a .tres in resources/modes/, listed
## in mode_list.tres there (Modes). Run builds its place; the Lab's PLAY list, the doors, the console, the codex and the
## recordings go by the rest.

## Saved (where you played last, recordings): never change one, and never give a new mode an old one's (ModeList.retired_ids).
@export var id := 0
@export var key := ""                       ## its word in the console and in recordings ("range")
@export var aliases := PackedStringArray()  ## other words for it in the console ("weapons")
@export var title := ""                     ## its name in menus ("WEAPON RANGE")
@export var lab_label := ""                 ## its line in the Lab's PLAY list (no colon and no comma in it: the list is split at them)

@export_group("Place")
## Where it is played: a Level scene, or a FightArena scene when it is a fight.
@export_file("*.tscn") var scene := ""
## A level you roam with doors to the fights (VERTIGO): "leave" in a fight brings you back out of the door you took.
@export var hub := false
## Big scenes it brings in by their path (VERTIGO: the games on its arcade machines). They are read with it, while you are still in the
## menu or at the door; one that's missing here is read as you arrive, and the black lasts longer.
@export_file("*.tscn") var read_ahead: PackedStringArray = PackedStringArray()
@export var sky: SkyLook                    ## its world's sky and light (resources/skies/); none: the plain sky
@export_file("*.tres") var painted := ""     ## what is painted by hand for it (a PaintedSet, resources/pixels/): there the pixel look is on (docs/pixel_look.md). None: it looks as it always did
@export var comic_city := false             ## how the drawn comic draws it (docs/comic_look.md): as VERTIGO, a line round everything painted on a wall, and colours stay colours in the shade
@export var comic_dark := false             ## ...or as the Blade's hall, dark on purpose: its shadows are solid black, you don't see into them
@export_file("*.tres") var comic_screen := ""   ## ...and with which last pass: how dark it is, which colour its shadows have, the lines (assets/materials/comic/screen*.tres). None: screen.tres, dark and warm

@export_group("Fight")
## The FighterDef of the boss (the first of its FightArena's fighters). Every fight needs one.
@export var fighter: FighterDef
## Two that are one boss (Pair): the other one's.
@export var fighter_2: FighterDef
## The boss's name, as doors and the codex show it. Your wins are saved under it.
@export var boss := ""
## Every try starts at this phase, to test one: practice, it isn't saved. 1 = from the beginning.
@export var start_phase := 1

## Online, a party goes in together, but only the one who opened the door fights this boss: the others see that same fight and he leaves them alone.
## Off: everyone who went in has one of their own.
@export var friends_watch := false

## A fight that isn't about a boss: waves of enemies until you die (the endless mode). Its door and "leave" work as a boss's do.
@export var waves := false

@export_group("Door")
@export var door_color := Color.WHITE       ## its door's color, in any hub
@export var door_gate := false              ## its door stays locked until every tutorial boss is beaten (no mode uses it: all doors are open)
@export var tutorial := false               ## a boss that a gated door waits for (none is)


## Does it name a boss (its door, the codex, the recordings)? Run itself goes by the scene: an arena is a fight.
func is_fight() -> bool:
	return fighter != null


## Can a hub's door lead to it?
func has_a_door() -> bool:
	return is_fight() or waves
