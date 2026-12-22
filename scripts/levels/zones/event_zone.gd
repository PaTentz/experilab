@tool
class_name EventZone
extends LevelZone
## A zone that fires a level event when you walk in (docs/hazards.md): rocks start falling, a
## platform drops, the lasers switch on. Inside a fight arena it fires the arena's event (its
## Events animation plays too); anywhere else it goes to LevelEvents. Seen in the editor as a
## see-through blue box.

@export_group("Placed")
## The event word it fires (movers and hazards set to Event with the same word react).
@export var event := "":
	set(v):
		event = v
		LevelEvents.words_changed(self)
## Only the first time (off: every time you walk in again).
@export var once := true
@export_group("")

var fired := 0   ## times it fired (tests)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if event == "":
		out.append("It has no word to send: write one in Event, and the same word on a mover or a hazard that waits for it.")
	elif LevelEvents.warn_unheard(self, event) != "":
		out.append(LevelEvents.warn_unheard(self, event))
	return out


## The level event words it sends (LevelEvents).
func sends() -> PackedStringArray:
	return PackedStringArray([event]) if event != "" else PackedStringArray()


func _on_enter(_p: Player) -> void:
	if once and fired > 0:
		return
	fire()


## Fire its event now.
func fire() -> void:
	fired += 1
	var arena := FightArena.of(self)
	if arena != null:
		arena.fire(event, not once)   # (the arena passes it on to LevelEvents)
	elif LevelEvents.fire(get_tree(), event) == 0:
		push_warning("EventZone %s: nothing waits for the event \"%s\"" % [get_path(), event])
