# Levels

A level is a scene you build in the Godot editor. This code is what its parts do. To build one: [docs/build_a_level.md](../../docs/build_a_level.md). All parts to drag in are
in `scenes/level_kit/`.

| Here | What | Guide |
|---|---|---|
| `level.gd` | **start here**: the root of a level. Takes in what you placed and makes it one solid place | [level_pieces.md](../../docs/level_pieces.md) |
| `level_nav.gd` | where enemies can walk, baked as the level starts | |
| `level_events.gd` | one word that sets off everything waiting for it | [hazards.md](../../docs/hazards.md) |
| `level_tuning.gd` | what goes for every level at once (Lab > World > Doors, Surfaces) | |
| `hub_level.gd`, `vertigo.gd` | a level with doors to the fights; VERTIGO, the main one | |
| `pieces/` | floors, walls, ramps, stairs, balls, trees; `surface.gd` is what a piece is made of | [level_pieces.md](../../docs/level_pieces.md) |
| `whole/` | pieces melted into one smooth surface, with a Bake button | [level_pieces.md](../../docs/level_pieces.md) |
| `layouts/` | a hall whose blocks come and go: the endless mode's | [endless_mode.md](../../docs/endless_mode.md) |
| `gameplay/`, `enemies/`, `props/` | doors, pickups, targets; groups of enemies; candles, grass, chains | [level_parts.md](../../docs/level_parts.md) |
| `zones/` | a box that notices you: checkpoints, jump pads, music, sky, ways through | [zones.md](../../docs/zones.md) |
| `hazards/` | what hurts, and what moves | [hazards.md](../../docs/hazards.md) |
| `liquids/` | water, lava | [liquids.md](../../docs/liquids.md) |
| `city/` | the looks of VERTIGO's city. Nothing solid | |
| `park/` | the looks of VERTIGO's park: what stands there, the grass, the wind. Nothing solid | [comic_look.md](../../docs/comic_look.md) |
| `editor_only.gd`, `editor_view.gd`, `look_part.gd` | shapes and lines you see only while building; looks that fit the thing they are on | |

**When a level starts**: `Run` puts it in the world. `Level` gathers every `Piece` and `Whole` into one solid body, with one mesh for each material in each patch of the map.
The piece nodes are gone after that. Then the ground for walkers is baked on a thread. Zones, hazards, liquids and enemies work on their own.

**A new kind of piece** extends `Piece` and says which boxes (or meshes) it is made of. **A new zone** extends `LevelZone`.
