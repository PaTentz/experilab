@icon("res://assets/editor_icons/weapon_data.svg")
class_name SwingDef
extends Resource
## One swing of a swung weapon (the hammer, the whip; docs/weapons.md "Swung weapons"), built the
## way an enemy's move is (MoveDef): WHAT its hits are lives here, HOW it plays (the wind-up, the
## moment it hits, the recovery) is the animation with the same name in the weapon's model scene
## (its "Moves" AnimationPlayer). The animation's method track calls, on the model's root:
##   tell()                the wind-up starts
##   strike_on("Shape")    the hit shape named Shape is live (it hits each thing in it once)
##   strike_off("Shape")   it isn't any more
##   step(forward, side)   you lunge with the swing (metres per second; step(0) stops it)
##   chain()               from here the next press goes straight into the next swing
##   recover()             the hit is over (every shape off)
## So a swing's timing and reach are shaped in the editor, not in code. A WeaponAction lists its
## swings (WeaponAction.swings): pressed again in time, the next one in the list plays (a combo).

## Its name, and the name of its animation in the model's Moves player. Friends online are sent
## this name and play the same animation on their copy.
@export var id := &""
## Its name in words (the death screen, recordings); empty = its id.
@export var label := ""
## Its hits: each names the hit shape (an Area3D HitShape in the model scene) that deals it while
## the animation has it on. Damage, tags, what it builds up, push / lift / pull: the shared
## HitPayload. The weapon's own hit_tags and builds come on top, and its Lab damage scales it.
@export var hits: Array[HitDef] = []
## The swing's sound as it goes live (a named sound: "swing", "swing_big").
@export var sound := "swing"
## A swing a press plays right after this one (in time: the combo window, or from its chain()),
## instead of the combo going on as listed. Any button's action that lists it can play it: the
## hammer's uppercut leads into its overhead, so launch then slam spikes. Empty = the combo as listed.
@export var then: SwingDef
## While its hit shape stays on, it hits the same thing again every this many seconds (a saw
## grinding, held on). 0 = once each time the shape goes on.
@export_range(0.0, 2.0, 0.01) var repeat_every := 0.0
## Heat it adds as it starts (0..1 of the weapon's heat bar, MeleeStats 'Heat'). Overheated, it
## can't be used until it has cooled right down.
@export_range(0.0, 1.0, 0.01) var heat := 0.0
## A short freeze when it lands, in seconds (0 = none): heavy swings feel heavy.
@export_range(0.0, 0.2, 0.005) var hitstop := 0.0


func title() -> String:
	return label if label != "" else String(id)


## The hit that shape `shape` deals in this swing (null: none).
func hit_for(shape: StringName) -> HitDef:
	for h in hits:
		if h != null and h.shape == shape:
			return h
	return null
