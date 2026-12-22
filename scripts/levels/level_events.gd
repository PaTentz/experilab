@tool
class_name LevelEvents
extends RefCounted
## Named level events (docs/hazards.md): one word sets off everything in the level that waits
## for it. An EventZone sends its word when you walk in, an Encounter when it's won, and a fight
## arena's events (FightArena.fire: a phase, a piece breaking) are passed on here too. Movers,
## hazards, updrafts, torn skins and encounters wait for the words set on them.
##
## To wait for words: be in the group "level_events", have on_level_event(word), and say which
## words in hears(). To send one: call fire(), and say which in sends(). Those two lists are how
## the yellow warnings in the Scene dock find a word nobody sends, or nobody waits for.

const GROUP := "level_events"


## Send `event` to everything in this tree that listens (only what's inside `within`, when given:
## a fight arena's events stay in the arena). Returns how many were waiting for this word.
static func fire(tree: SceneTree, event: String, within: Node = null) -> int:
	if tree == null or event == "":
		return 0
	var n := 0
	for l: Node in tree.get_nodes_in_group(GROUP):
		if within != null and not within.is_ancestor_of(l):
			continue
		if l.has_method("on_level_event"):
			l.call("on_level_event", event)
		if _has(l, &"hears", event):
			n += 1
	return n


# ---------------------------------------------------------------- warnings (Scene dock)

## The warning for a part that waits for `event`, when nothing in its level sends it ("" = fine).
static func warn_unsent(part: Node, event: String) -> String:
	if event == "" or _found(part, &"sends", event):
		return ""
	return "Nothing in this level sends the event \"%s\", so it never comes: give an Event Zone or an Encounter the same word (check the spelling)." % event


## The warning for a part that sends `event`, when nothing in its level waits for it ("" = fine).
static func warn_unheard(part: Node, event: String) -> String:
	if event == "" or _found(part, &"hears", event):
		return ""
	return "Nothing in this level waits for the event \"%s\", so nothing happens: give a mover, a hazard or an updraft the same word (check the spelling)." % event


## (Editor) A part's event word was edited: the parts at the other end look at their warnings again too.
static func words_changed(part: Node) -> void:
	if not Engine.is_editor_hint() or not part.is_inside_tree():
		return
	for n in _scene_of(part).find_children("*", "Node3D", true, false):
		if n.has_method(&"hears") or n.has_method(&"sends"):
			n.update_configuration_warnings()


# Does anything in the open level list `event`? Also true where that can't be known: a part scene on its
# own (what it's placed in may have it), and a fight's room (its top node is no Level: the fight sends
# words of its own there).
static func _found(part: Node, list: StringName, event: String) -> bool:
	var root := _scene_of(part)
	if not root is Level:
		return true
	for n in root.find_children("*", "Node3D", true, false):
		if _has(n, list, event):
			return true
	return false


# The level it's placed in, however deep in its parts; no level: the scene that's open.
static func _scene_of(part: Node) -> Node:
	var root := part
	while root.owner != null and not root is Level:
		root = root.owner
	return root


static func _has(n: Node, list: StringName, event: String) -> bool:
	return n.has_method(list) and (n.call(list) as PackedStringArray).has(event)
