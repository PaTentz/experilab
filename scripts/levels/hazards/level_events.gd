class_name LevelEvents
extends RefCounted
## Named level events (docs/hazards.md): one word sets off everything listening for it.
## An EventZone fires one when you walk in; a fight arena's events (FightArena.fire: a
## fighter's phase, a piece breaking) are passed on here too. Movers and hazards whose
## start/trigger is "Event" listen for their `event` word.
##
## Anything can listen: be in the group "level_events" and have on_level_event(word).

const GROUP := "level_events"


## Fire `event` in this tree: every listener gets it (only those inside `within`, when given:
## a fight arena's events stay in the arena). Returns how many listened.
static func fire(tree: SceneTree, event: String, within: Node = null) -> int:
	if tree == null or event == "":
		return 0
	var n := 0
	for l: Node in tree.get_nodes_in_group(GROUP):
		if within != null and not within.is_ancestor_of(l):
			continue
		if l.has_method("on_level_event"):
			l.call("on_level_event", event)
			n += 1
	return n
