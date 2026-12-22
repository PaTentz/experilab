# Level parts: pieces you place in the editor

A level is built from parts you drag into its scene in the Godot editor, move and turn there, and set in the Inspector. This page is the parts that
*do* something: doors, enemies, cabinets, lamps. New to building levels? [build_a_level.md](build_a_level.md) first. All of them are in
`scenes/level_kit/`: the ones for playing in `gameplay/`, for fights in `enemies/`, things to look at in `props/`. The arcade machines are in `scenes/arcade/`, the Consultant in `scenes/npc/`.
What you stand on is in [level_pieces.md](level_pieces.md).

| Part | Scene | What you set |
|---|---|---|
| Boss door | boss_door.tscn (Portal) | `mode_key` ("dummy", "gunner"...): the door takes its target, colour, sign, gate, sky window and beam from that mode's ModeInfo. Its own size: `width`, `height` (Lab > Doors > size grows every door, for testing). `exit_distance`. Empty `mode_key` = a plain door with its own exports. |
| Enemy spot | enemy_spot.tscn (EnemySpot) | Where an enemy of a group stands: put it under the enemy group, one per enemy (in order). On its own it does nothing; in VERTIGO players who die online also come back at them. `slot` (ground / roof / air: what fits there), `district` ("plaza", "alley"... empty = plaza's). |
| Enemy group | enemy_group.tscn (EnemyGroup) | `pack` (who comes: PackEntry each, a kind and how many: `fighter` the enemy scene, `def` its data if not the scene's, `count`; a few entries = a mixed pack), `trigger` (START: as the level starts; NEAR: a player within `trigger_range`; CALLED: only when something calls `bring_in()`), `unseen_range` (never brought in nearer to a player than this, except a NEAR ambush the first time), `ring` (with no enemy spots under it, they stand in a ring this wide), `keep_off` (a spot nearer to a player than this isn't used if there's another for the same kind: nothing comes in on top of you), `respawn_after` (seconds after the last dies until it may come back; 0 = never), `music` (its fight music over theirs). **Patrol:** put a Path3D under it and draw the way: they walk (or fly) it until they notice you, seeing only in front of them (closed = round and round, open = up and back; `round_gap` = metres between two of them, 0 = spread along all of it). Under one enemy spot instead, only the one who stands there walks it. The Throat's "HallPack" and "HallSkins" are examples. It is their encounter: its music, their shots cleared when the last dies, `spawned` / `cleared` signals. Each fighter's home is its spot (it walks back there when it gives up). The Throat is full of them. |
| Encounter | encounter.tscn (Encounter): an enemy group for each wave under it, trigger CALLED | One big fight from several groups, in the order they stand in the scene. `lives_from` (they only live here after this level event: the fight before is won), `waits` (the first group lives here: there before you come, each after you once it sees or hears you), `next_at` (the next group comes when this many are left), `breath` (seconds before it does), `at_once` (how many may attack at the same time here; 0 = the game's own limit), `hunts_after`, `wins_with` (the LevelEvent it sends when won: a gate opens on it). Die and it starts again from its first group. scenes/levels/throat.tscn "Cathedral fight" is the example. |
| Candles | scenes/level_kit/props/candles.tscn (Candles) | A patch of candles of all heights, cheap by the hundred. |
| Candle wheel | scenes/level_kit/props/candle_wheel.tscn | An iron wheel of candles on a chain: hook it, stand on it. |
| Iron gate | scenes/level_kit/props/iron_gate.tscn | Bars across a way; goes up on the LevelEvent you name. |
| Arcade cabinet | arcade_cabinet.tscn (ArcadeCabinet) | `game_path` (the game's scene), `title` (its marquee), `neon` (the marquee's colour). |
| Tower cabinet | tower_cabinet.tscn (ArcadeCabinet) | The same machine in a body of its own: A Totally Safe Tower. Its body is made by `tools/tower_cabinet.gd`, its colors are in `assets/materials/arcade/`. Another machine with its own shape: a scene with the ArcadeCabinet script and a `%ScreenGlass`; `%Marquee` and `%LitPanel` only if it wants its name and color put on. |
| Grandma's cabinet | lemons_cabinet.tscn (ArcadeCabinet) | THREE LEMONS, held by the game's own Grandma, carved from wood: her arm is the lever, her handbag the coin tray. Made by `tools/grandma_cabinet.gd` (shapes, colors), looks in `assets/materials/arcade/grandma_*`; what moves on her: `scripts/arcade/grandma.gd`, Lab: World > Arcade Grandma. |
| Ritual cabinet | ritual_cabinet.tscn (ArcadeCabinet) | RITUAL LOOP, held by the god on the game's own title screen: one eye with teeth for lashes, the game's rune stones on chains round the screen, the little summoner in his ring of fire. Made by `tools/ritual_cabinet.gd` (shapes, colors), looks in `assets/materials/arcade/ritual_*`; what moves on it: `scripts/arcade/ritual_god.gd`, Lab: World > Arcade Ritual God. |
| The Consultant | consultant.tscn (Consultant) | Where he stands and faces. |
| Player start | player_start.tscn (PlayerStart) | Where you appear in the level (and come back when no checkpoint is yours), facing the arrow. Wins over the level's own spawn numbers; one per level. |
| Sign | sign.tscn (a Label3D) | `text`, `font_size`, `modulate` (its colour), `billboard` (turns to face you). Text floating where you put it. |
| Lamp | lamp.tscn (an OmniLight3D) | `light_color`, `light_energy`, `omni_range`. A glowing bulb with its light; shadows off (cheap), fades out far away. |
| Torch | scenes/level_kit/props/torch.tscn | Fire in an iron basket on a wall, its light flickers (scripts/levels/props/flame_light.gd: how much, how fast). |
| Meat hook | scenes/level_kit/props/meat_hook.tscn | An iron hook on a chain (its length is a setting); you can hook it, the glowing ring says so. |
| Room lamp | room_lamp.tscn (an OmniLight3D) | Like the lamp, with shadows on: its light stops at walls, so a lamp in one room doesn't light the next. Use it indoors (a few per room; each costs more than a plain lamp). |
| Range target | range_target.tscn (RangeTarget) | A target for trying weapons: a still test dummy that never goes down and shows what your hits did ([weapons.md](weapons.md#the-test-range)). `title`, `weight`, `kill_health`, `rest_after`, `dps_window`, `readout`. |

Zones (jump pads, checkpoints, fall lines, music, sky, updrafts): [zones.md](zones.md). Hazards and movers: [hazards.md](hazards.md). Liquids:
[liquids.md](liquids.md).

Not a part yet: an NPC spot. Someone new who talks gets a scene of their own; for their lines, put
scenes/npc/speech_bubble.tscn (SpeechBubble) over their head. The one to look at: scenes/npc/consultant.tscn.

**The arcade's games** are copies of their own projects (change them there, never here), then run
Godot once with `--headless --path . --import`. The three projects are on the owner's PC, next to this one:
- THREE LEMONS (`prototypes/three_lemons`): `bash tools/sync_three_lemons.sh`.
- A Totally Safe Tower (`prototypes/tower`): from its own project (`../ATotallySafeTower-Game`), which has the script for it:
  `Godot --headless --path . -s <its tools folder>/export_to_experilab.gd -- "<this folder>"`.
- RITUAL LOOP (`prototypes/ritual_loop`): from its own project (`../newgameproject`), which has the script for it:
  `uv run --quiet python -I <its tools folder>/to_experilab.py`. Its bought sounds (`sound/s_*.ogg`) come along but
  stay out of git: they're on this PC and in an exe, not in a fresh copy of the repo.
Each keeps its own save (`user://three_lemons_wallet.save`, `user://tower_rage.cfg`, `user://ritual_loop/`). While you play one
machine the others stand still and silent.

**How they work**
- **Under a piece:** a part (or a light, a zone) placed under a level piece stays where it is
  in the game; the piece itself is merged into the level.
- **Added in the game:** a piece added after its level started builds its own body (a level
  only takes the pieces it starts with).
- **Editor look:** each part has an "EditorOnly" child, a rough stand-in shape in the part's
  colour. You see it in the editor and it's gone in the game (scripts/levels/editor_only.gd),
  where the part builds its real look.
- **Enemies:** one enemy = drag its scene in; a pack = enemy_group.tscn; a fight you win or lose,
  with a gate that opens after it = encounter.tscn.
- **Yellow warnings:** a part that would do nothing in the game says so in the Scene dock (a yellow
  triangle; click it to read why): an event word nobody sends, a group without enemies, a door to
  a fight that doesn't exist, a scaled piece, a Whole that wasn't baked again.
- **Doors:** the way back from a door trip finds its door anywhere in the level (not only
  directly under it), so a door placed deep in a scene works.

**VERTIGO** is built from these parts too: [level_pieces.md](level_pieces.md#vertigo).
