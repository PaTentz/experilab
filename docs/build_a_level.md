# Build a level

1. **Start from the template.** In Godot's FileSystem dock, duplicate the folder `scenes/levels/_template`,
   then rename the scene and its top node. It has a floor, walls, a start, a lamp and a door back.
2. **Drag parts in** from `scenes/level_kit` and set them in the Inspector. Point at a part in
   the Scene dock to read what it's for.

   | Folder | What | More |
   |---|---|---|
   | pieces | floors, walls, ramps, tunnels: everything you stand on | [level_pieces.md](level_pieces.md) |
   | hazards | saws, lasers, spikes, platforms that move | [hazards.md](hazards.md) |
   | liquids | water, lava | [liquids.md](liquids.md) |
   | zones | jump pads, checkpoints, wind, music, sky, holes to other places | [zones.md](zones.md) |
   | enemies | groups of enemies, big fights | [level_parts.md](level_parts.md) |
   | gameplay | the start, doors, weapon rack, the ruler that shows how far you jump | [level_parts.md](level_parts.md) |
   | props | lamps, torches, signs, gates, grass | [level_parts.md](level_parts.md) |
   | looks | only used by the other parts: nothing to drag | |

3. **Read the yellow triangles** in the Scene dock: a part that would do nothing in the game says why.
4. **One thing sets off another** with an event word: an Event Zone or a won Encounter sends it, every mover,
   hazard, updraft and gate with the same word reacts ([hazards.md](hazards.md)).
5. **Make it playable:** copy a file in `resources/modes` (weapon_range.tres), give it an id of its own, a key and
   your scene, and add it to the list in `resources/modes/mode_list.tres`. The id: the next free one, never one of its `retired_ids`.
   Then it's in the Lab's PLAY list, and `mode` and its key in the console starts it. Before that, F6 on your scene in the
   Godot editor already starts the game in it.
6. **Lead to it:** a door in a hub (boss_door.tscn) for a fight, or a Way Through for a place.

Good to know:
- A piece has a size: never scale it.
- Doors in a level that isn't a hub always lead back to the hub you came from.
- Its pieces become one solid body when the level starts; to make one move, put it under a mover.
- For a place that looks grown or carved: put its pieces under a Whole and press Bake
  ([level_pieces.md](level_pieces.md), "Whole").
