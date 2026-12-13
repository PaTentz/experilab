# Level parts: pieces you place in the editor

Systems plan #6, part one (2026-12-11). A level is built from parts you drag into its scene in
the Godot editor, move and turn there, and set in the Inspector. Nothing about a part is
written into the level's code. scenes/parts/ holds them.

| Part | Scene | What you set |
|---|---|---|
| Boss door | boss_door.tscn (Portal) | `mode_key` ("pique", "dummy"...): the door takes its target, colour, sign, gate, sky window and beam from that mode's ModeInfo. Its own size: `width`, `height` (Lab > Doors > size grows every door, for testing). `exit_distance`. Empty `mode_key` = a plain door with its own exports. |
| Enemy spot | enemy_spot.tscn (EnemySpot) | `slot` (ground / roof / air: what fits there), `district` (whose enemy mix it sends: "plaza", "alley"... empty = plaza's). `kind` empty = enemies are sent here out of your sight now and then. `kind` set ("charger") = a set piece: that enemy waits here from the start and comes back after dying. `notice_range` (set pieces: how near you must be for it to notice you; a turret: how far it shoots; 0 = its own). |
| Arcade cabinet | arcade_cabinet.tscn (ArcadeCabinet) | `game_path` (the game's scene), `title` (its marquee), `neon` (the marquee's colour). |
| The Consultant | consultant.tscn (Consultant) | Where he stands and faces. |
| Player start | player_start.tscn (PlayerStart) | Where you appear in the level (and come back when no checkpoint is yours), facing the arrow. Wins over the level's own spawn numbers; one per level. |
| Sign | sign.tscn (a Label3D) | `text`, `font_size`, `modulate` (its colour), `billboard` (turns to face you). Text floating where you put it. |
| Lamp | lamp.tscn (an OmniLight3D) | `light_color`, `light_energy`, `omni_range`. A glowing bulb with its light; shadows off (cheap), fades out far away. |
| Room lamp | room_lamp.tscn (an OmniLight3D) | Like the lamp, with shadows on: its light stops at walls, so a lamp in one room doesn't light the next. Use it indoors (a few per room; each costs more than a plain lamp). |
| Range target | range_target.tscn (RangeTarget) | A target for trying weapons: a still test dummy that never goes down and shows what your hits did (docs/weapons.md "The test range"). `title`, `weight`, `kill_health`, `rest_after`, `dps_window`, `readout`. |

Zones (jump pads, checkpoints, fall lines, music, sky, updrafts) are in docs/zones.md, hazards
and movers in docs/hazards.md, liquids in docs/liquids.md, the pieces themselves in
docs/level_pieces.md.

Not a part yet: an NPC spot (it waits for the shared NPC base).

**How they work**
- **Under a piece:** a part (or a light, a zone) placed under a level piece stays where it is
  in the game; the piece itself is merged into the level.
- **Added in the game:** a piece added after its level started builds its own body (a level
  only takes the pieces it starts with).
- **Editor look:** each part has an "EditorOnly" child, a rough stand-in shape in the part's
  colour. You see it in the editor and it's gone in the game (scripts/levels/editor_only.gd),
  where the part builds its real look.
- **Enemy spots:** a level's Encounters picks up every enemy spot in the scene when it starts,
  next to any spots a level's code still gives.
- **Doors:** the way back from a door trip finds its door anywhere in the level (not only
  directly under it), so a door placed deep in a scene works.

**VERTIGO** (2026-12-11) is built from these parts: its doors, enemy spots, set pieces
(SetPieces; Odd = the ten in strange places), cabinet and Consultant are placed in
scenes/levels/vertigo.tscn.
