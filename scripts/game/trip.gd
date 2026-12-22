class_name Trip
extends RefCounted
## Where you are coming from while the scene changes under you: which hub and which door you went into a fight by (so you
## come back out of that same door), and which way through you are on your way out of. Static, so it outlives the scene;
## never saved. Run and the online fights write it.

static var to := -1            ## the fight you went to through a hub's door (-1: not on a trip)
static var hub := -1           ## the hub that door is in
static var door := ""          ## that door's node name
static var fight_left := -1    ## the fight you last left by a WayThrough (its ceiling): falling back in is that fight again
static var out_of := ""        ## the WayThrough you come out of in the place being loaded ("" = its normal start)


## Into a fight by a hub's door.
static func begin(from_hub: int, by_door: String, fight: int) -> void:
	to = fight
	hub = from_hub
	door = by_door


## No trip at all (from the main menu: a straight fight).
static func clear() -> void:
	begin(-1, "", -1)


## Where "leave" takes you: the hub you came from, VERTIGO if there was none.
static func home() -> int:
	return hub if Modes.is_hub(hub) else Modes.VERTIGO
