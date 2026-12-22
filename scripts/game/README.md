# The game around the fight

Starting, choosing a place, winning and losing, saving. Start with `run.gd`.

| File | Its job |
|---|---|
| `launch_options.gd` | what the command line asks for (after `--`), done once as the main menu opens |
| `game_flow.gd` | `GameFlow.play(mode)`, `pick`, `restart`, `to_menu`: everything that takes you somewhere calls these |
| `modes.gd`, `mode_list.gd`, `mode_info.gd` | everything you can play: a `ModeInfo` file each in `resources/modes/`, listed in `mode_list.tres` |
| `run.gd` | the node `Run` in `scenes/main.tscn`: builds the place, puts you in it, says how the fight stands (warm-up, fight, won, lost) |
| `background_reader.gd` | reads files in the background, one at a time: ask here, never `load_threaded_request` yourself (two at once can freeze the game) |
| `scene_loader.gd` | the places' scenes: read ahead through it, and kept |
| `trip.gd` | which door you came through, so you come back out of it |
| `play_alone.gd` | F6 on a level, an arena, a part of one or an enemy: the game starts right there |
| `progress.gd` | which bosses you beat, what the NPCs remember |
| `safe_file.gd` | every save goes through here, so a crash loses nothing |
| `layers.gd` | the collision and render layers, by name |
| `build_info.gd`, `error_log.gd`, `hitch_watch.gd`, `startup_log.gd` | which build this is; errors, slow frames and slow starts, for the recordings |

## From the menu to a fight

1. PLAY calls `GameFlow.play(Modes.VERTIGO)`. It loads `scenes/main.tscn`: the player, the sun, the HUD, `Run`.
2. `Run` reads the mode's `ModeInfo` and builds its scene. A `Level` is a place you roam. A `FightArena` is a fight.
3. A door (`Portal`) in the hub tells `Run` which mode is behind it, and it goes there the same way.
4. In a fight the arena runs the tries, the death and win screens and the records
   ([docs/boss_kit.md](../../docs/boss_kit.md#arenas)). `Run` only follows how it stands.

**A new place or fight**: a `ModeInfo` file with the next free `id`, added to `resources/modes/mode_list.tres`. Ids are saved: never change one, never use one of its
`retired_ids`.
