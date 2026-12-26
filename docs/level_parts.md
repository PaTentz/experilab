# Level parts: pieces you place in the editor

A level is built from parts you drag into its scene in the Godot editor, move and turn there, and set in the Inspector. This page is the parts that
*do* something: doors, enemies, cabinets, lamps. New to building levels? [build_a_level.md](build_a_level.md) first. All of them are in
`scenes/level_kit/`: the ones for playing in `gameplay/`, for fights in `enemies/`, things to look at in `props/`. The arcade machines are in `scenes/arcade/`, the Consultant in `scenes/npc/`.
What you stand on is in [level_pieces.md](level_pieces.md).

## In `gameplay/`

| Part | Scene | What you set |
|---|---|---|
| Player start | player_start.tscn (PlayerStart) | nothing: where you appear, facing the arrow. It wins over the level's own spawn numbers. One per level |
| Boss door | boss_door.tscn (Portal) | `mode_key` ("dummy", "gunner"...): the door takes its target, colour, sign and sky window from that mode's file. Empty = a plain door with its own `target_mode`, `title`, `color`. `width`, `height`: this door's size. `sealed`: a dark frame kept for later |
| Loadout rack | loadout_rack.tscn (LoadoutRack) | nothing: walk up and press E to change your weapons |
| Ammo pickup | ammo_pickup.tscn (AmmoPickup) | `respawn`: when it comes back |
| Range target | range_target.tscn (RangeTarget) | a dummy that never goes down and shows what your hits did ([weapons.md](weapons.md#the-test-range)). `title`, `weight`, `kill_health`, `rest_after`, `dps_window`, `readout` |
| Practice target | target.tscn (Target) | a dummy that pops when it dies and comes back |
| Movement ruler | movement_ruler.tscn (MovementRuler) | shows how far you jump, in the editor only ([level_pieces.md](level_pieces.md#the-movement-ruler-movementruler)) |

## In `enemies/`

One enemy: drag its own scene in (`scenes/enemies/`). A pack: an enemy group. A fight you win or lose, with a gate that opens after it: an encounter.

**Enemy group** (enemy_group.tscn, EnemyGroup): some enemies that belong together.

| Setting | What it does |
|---|---|
| `pack` | who comes: a `PackEntry` for each kind, with its `fighter` (the scene), `count`, and `def` if its data isn't the scene's |
| `trigger` | when: as the level starts, with a player near (`trigger_range`), or only when an encounter calls it |
| `unseen_range` | never brought in nearer to a player than this (a "near" ambush may, the first time) |
| `ring` | with no enemy spots under it, they stand in a ring this wide |
| `keep_off` | a spot nearer to a player than this isn't used if there is another: nothing comes in on top of you |
| `respawn_after` | seconds after the last one dies until they may come back; 0 = never |
| `music` | its fight music, over theirs |
| `round_gap` | patrols: metres between two of them; 0 = spread along the whole way |

- **Where they stand:** an **enemy spot** (enemy_spot.tscn, EnemySpot) under the group, one per enemy, in order. That is also its home: it walks back there when it gives up.
  `slot` says what fits there (ground, roof, air).
- **A patrol:** put a Path3D under the group and draw the way. They walk (or fly) it until they notice you, and see only in front of them. A closed path goes round
  and round, an open one up and back. Under one enemy spot instead: only the one who stands there walks it.
- Examples: "HallPack" and "HallSkins" in scenes/levels/throat.tscn.

**Encounter** (encounter.tscn, Encounter): a box you walk into, with an enemy group under it for each wave (their `trigger`: Called). They come in the order they stand in the
scene. Die, and it starts again from its first group.

| Setting | What it does |
|---|---|
| `waits` | on: the first group is there before you come, each after you once it notices you |
| `next_at`, `breath` | the next group comes when this many are left, after this many seconds |
| `at_once` | how much may attack you at the same time here (most enemies count 2, a few 1 or 3; 0 = the game's own limit, and it never goes under that) |
| `hunts_after` | seconds after they come in until they know where you are |
| `wins_with` | the event word it sends when it's won: a gate opens on it |
| `lives_from` | its enemies are only there after this event word: the fight before is won |

Example: "Cathedral fight" in scenes/levels/throat.tscn.

## In `props/`

| Part | Scene | |
|---|---|---|
| Lamp | lamp.tscn | a glowing bulb with its light. No shadows (cheap), fades out far away |
| Room lamp | room_lamp.tscn | the same with shadows: its light stops at walls. Use it indoors, a few per room |
| Torch | torch.tscn | fire in an iron basket, its light flickers (`flame_light.tscn` is that light alone) |
| Candles, candle wheel | candles.tscn, candle_wheel.tscn | a patch of candles, cheap by the hundred; an iron wheel of them on a chain: hook it, stand on it |
| Meat hook | meat_hook.tscn | an iron hook on a chain. You can hook it, the glowing ring says so |
| Iron gate | iron_gate.tscn | bars across a way. Goes up on the event word you name |
| Torn skin | torn_skin.tscn | skin over a hole. Tears open on its event word, and you can go through |
| Sign | sign.tscn | floating text: `text`, `font_size`, `modulate` (its colour), `billboard` (turns to face you) |
| Grass, flowers, bench, lamp post, picnic | in `props/` too | [level_pieces.md](level_pieces.md#grass-and-flowers-scatter-sceneslevel_kitprops) |

## The arcade, and people

| Part | Scene | |
|---|---|---|
| Arcade cabinet | arcade_cabinet.tscn (ArcadeCabinet) | `game_path` (the game's scene), `title` and `neon` (its name on top and the colour) |
| THREE LEMONS | lemons_cabinet.tscn | held by the game's own Grandma, carved from wood: her arm is the lever, her handbag the coin tray. What moves on her: `scripts/arcade/grandma.gd`, Lab > World > Arcade > Grandma |
| RITUAL LOOP | ritual_cabinet.tscn | held by the god of the game's title screen. What moves on it: `scripts/arcade/ritual_god.gd`, Lab > World > Arcade > Ritual God |
| A Totally Safe Tower | tower_cabinet.tscn | the same machine in a body of its own |
| The Consultant | consultant.tscn (Consultant) | where he stands and faces |

The three machines' bodies are made by scripts in `tools/` ([tools/README.md](../tools/README.md)); their colours are in `assets/materials/arcade/`. Another machine with its own
shape: a scene with the ArcadeCabinet script and a `%ScreenGlass`; `%Marquee` and `%LitPanel` only if it wants its name and colour put on.

Someone new who talks gets a scene of their own; for their lines, put scenes/npc/speech_bubble.tscn (SpeechBubble) over their head. The one to look at: scenes/npc/consultant.tscn.

## More parts

Zones (jump pads, checkpoints, fall lines, music, sky, updrafts): [zones.md](zones.md). Hazards and movers: [hazards.md](hazards.md). Liquids:
[liquids.md](liquids.md).

## The arcade's games

They are copies of their own projects (change them there, never here), then run
Godot once with `--headless --path . --import`. The three projects are on the owner's PC, next to this one:

- THREE LEMONS (`prototypes/three_lemons`): `bash tools/sync_three_lemons.sh`.
- A Totally Safe Tower (`prototypes/tower`): from its own project (`../ATotallySafeTower-Game`), which has the script for it:
  `Godot --headless --path . -s <its tools folder>/export_to_experilab.gd -- "<this folder>"`.
- RITUAL LOOP (`prototypes/ritual_loop`): from its own project (`../newgameproject`), which has the script for it:
  `uv run --quiet python -I <its tools folder>/to_experilab.py`. Its bought sounds (`sound/s_*.ogg`) come along but
  stay out of git: they're on this PC and in an exe, not in a fresh copy of the repo.

Each keeps its own save (`user://three_lemons_wallet.save`, `user://tower_rage.cfg`, `user://ritual_loop/`). While you play one
machine the others stand still and silent.

## How parts work

- **Under a piece:** a part (or a light, a zone) placed under a level piece stays where it is
  in the game; the piece itself is merged into the level.
- **Added in the game:** a piece added after its level started builds its own body (a level
  only takes the pieces it starts with).
- **Many shapes as one:** a script that joins shapes while a level starts uses `MeshJoin` (scripts/levels/mesh_join.gd), not Godot's
  SurfaceTool: that one reads each shape back from the graphics card, and VERTIGO stood still for 0.17 s.
- **Editor look:** each part has an "EditorOnly" child, a rough stand-in shape in the part's
  colour. You see it in the editor and it's gone in the game (scripts/levels/editor_only.gd),
  where the part builds its real look.
- **Yellow warnings:** a part that would do nothing in the game says so in the Scene dock (a yellow
  triangle; click it to read why): an event word nobody sends, a group without enemies, a door to
  a fight that doesn't exist, a scaled piece, a Whole that wasn't baked again.
- **Doors:** the way back from a door trip finds its door anywhere in the level (not only
  directly under it), so a door placed deep in a scene works.

**VERTIGO** is built from these parts too: [level_pieces.md](level_pieces.md#vertigo).
