# Level pieces: building levels in the editor

Systems plan #6 part two (2026-12-11). Levels are built from pieces you place, size and turn in
the editor, instead of code. (Parts that *do* something, like doors, enemy spots, NPCs and the
arcade, are in docs/level_parts.md.)

## The pieces (scenes/pieces/, or Add Node by class)

| Piece | What | Numbers |
|---|---|---|
| Box (BoxPiece) | a block, platform, pillar, post, beam (turn it) | size |
| Slab (SlabPiece) | a floor or roof with holes | size, holes (x/z rectangles from its middle) |
| Wall (WallPiece) | a wall with openings | length, height, thickness, openings (x from its middle, y up) |
| Ramp (RampPiece) | a slope toward -z | width, rise, run, thickness |
| Stairs (StairsPiece) | steps toward -z | width, height, depth, steps |

- **Origin:** the middle of its bottom (a ramp: its low end), so it sits on what you snap it to.
- **Sizes** step by 0.5 m in the Inspector (typed numbers can be anything). Turn pieces with
  the node's rotation; don't scale them (set the size instead).
- **Live:** the editor redraws a piece as you change its numbers.

## Surfaces (resources/surfaces/)

What a piece is made of: one file per kind (floor, wall, ramp, platform, block, hook). Change
the file and every piece with it changes. Only the look for now; what a surface allows (hook,
wall-run...) can go in the same file later.

## In the game

A level is a scene whose root is a Greybox (scripts/levels/greybox.gd: spawn, spawn_yaw,
wants_nav, shadow_distance are on the scene). Its pieces become its geometry at the start:
one solid body (layer 1: you stand on it, the hook catches it), the looks merged into a mesh
per surface per 48 m patch (as fast as the code-built levels), the enemy paths baked from it
when wants_nav is on. The piece nodes are gone after. A piece outside a Greybox (an arena)
builds its own solid body. A piece under a LevelMover (docs/hazards.md) is not merged: it
becomes the mover's own shape and moves with it.

Example: scenes/levels/piece_test.tscn (tested: tests/smoke/places.gd, section "pieces").

## The movement ruler (MovementRuler)

Drop one into a level (Add Node > MovementRuler) and move it to a gap or a ledge. It draws,
from where it stands, how far you get with the movement numbers in use: the scripts' defaults
with the Lab's saved changes on top (res://lab/active.json; it re-reads it every second, so a
Lab change shows at once):
- rings on the floor: a running jump, a double jump, a double jump with your dashes (flat to
  flat, about), a wall-run's length, the hook's range;
- marks going up: a jump, a double jump, the highest ledge you can still climb onto.
Editor only; `show_in_game` keeps it while playing. Tested against a real jump.

## VERTIGO is a scene now

scenes/levels/vertigo.tscn (2026-12-11, converted from its old code; the conversion was
checked against the code version: ~53,000 rays, the enemy spots, jumps, updrafts, lava and
doors all the same). Open it in the editor and change anything:
- **City:** the pieces, grouped by district (Street, Outer walls, Bridges, Northeast...,
  Offices, Alley, Cover). Walls keep their openings, the street slab its holes.
- **Updrafts** (Updraft: height, radius in the Inspector; you see the column in the editor),
  **FoundryLava** (LavaPool: its rectangles, top, damage, bounce; drawn orange in the editor),
  **Lights**, **Arcade** (walls are pieces; carpet, sign, lights, the cabinet part).
- **Doors** (boss door parts; Reserved = sealed), **EnemySpots**, **SetPieces** (Odd: the ten
  in strange places), **EnemyJumps** (NavigationLink3D: the jumps walkers take up to roofs),
  the **Consultant**. See docs/level_parts.md.
- Still built by code (scripts/levels/vertigo.gd): the leprechaun park (round shapes: trees,
  fountain, hill), the model city in the spire (made from the pieces, so it always matches),
  the haze, the encounters.
- Hook points (tests) come from the purple boxes 1.9 m or taller.

A level can be a scene: a mode's `arena_scene` (ModeInfo), its root a Greybox (or a script
extending one).
