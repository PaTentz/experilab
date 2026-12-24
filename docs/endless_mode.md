# The endless mode

Waves of enemies without an end, each harder than the one before, in a hall that changes by itself between them. You start every try the same and play till you die. The furthest wave
you reached is kept. What was said about it: [design/endless_mode_talk.md](design/endless_mode_talk.md).

**Play it:** the yellow door on VERTIGO's plaza, left of the spire as you come from the start (`EndlessDoor`). Or Lab (F1) > PLAY > "ENDLESS (waves without an end)".

## How a wave goes

1. The last enemy is dead. A short breath.
2. What the last ones fired is gone and you have all your health and dashes back. The old blocks slide away, those of another layout come. Never the same layout twice in a row.
3. Enemies come in, a few at a time. A light shows the spot first; the enemy is there a second later and can't hurt you before.
4. All dead: the next wave.

## Its numbers

All in the Lab: **Enemies > Endless mode** (each says what it does). The ones you'll want first:

| Setting | What it does |
|---|---|
| Start At Wave | Try a later wave. Above 1 it's practice: your best isn't saved |
| First Wave Points, More Points Per Wave, Points Grow Faster | How big the waves are. A wave has points, each enemy has a price |
| Most Enemies Alive | The rest of the wave waits |
| Full Health Each Wave | Off: you only have what you win back by fighting |

The number on the screen: **HUD & screen > Wave number (endless mode)**.

## Who comes

`resources/endless/waves.tres`: open it in Godot. One entry for each enemy: its scene, its price, the first wave it can come in, how many of it at most at once, and where it comes in ("ground" or "air").
A new enemy: add an entry. In its first wave at least one of it comes. After that it's chance, but the points are always spent, so wave 10 is about as hard every time.

## Make or change a layout

A layout is a scene in `scenes/enemies/rooms/endless/`. Open one in Godot: the outline is the inside of the hall.

1. Copy one of the three and rename it.
2. Move, add or delete the pieces ([level_pieces.md](level_pieces.md)). Each thing right under the root is one block and moves as one. To move several pieces as one, put them under a Node3D.
   You don't say where a block comes from: it slides out of the floor, wall or ceiling it touches. One that touches nothing comes from the nearest side.
3. Put `EnemySpot`s where enemies may come in: slot `ground` on a floor, slot `air` in the open. At least 4 of each, better 10. A yellow triangle on the root says when there are too few.
4. Add the scene to `layouts` on the `Layouts` node in `scenes/enemies/arenas/endless_arena.tscn`.
5. `bash tests/run_smoke.sh --only=endlessplace` checks every layout: can walkers get to each spot, is nothing in the way of one.

## The code

| File | What it does |
|---|---|
| `scripts/enemies/endless/endless_arena.gd` | The run of it: breath, change, wave. It's a `FightArena`, so dying and trying again are any arena's |
| `scripts/enemies/endless/endless_rules.gd` | The numbers in the Lab |
| `scripts/enemies/endless/wave_plan.gd`, `wave_enemy.gd` | Who comes, by price |
| `scripts/enemies/endless/enemy_arrival.gd` | The sign, then the enemy. Any fight can use it: `EnemyArrival.start(...)`, then its signal `came`. Its look: `scenes/fx/arrival_sign.tscn` |
| `scripts/levels/layouts/arena_layouts.gd` | Changes the layout, and gives the enemies the paths for it. The paths of each layout are made once, on a thread, as the mode starts |
| `scripts/levels/layouts/layout_block.gd` | One block that comes and goes. It carries you; one that would crush you lets you through |
| `scripts/levels/layouts/arena_layout.gd` | The root of a layout scene |

Tests: `endlessmode`, `endlessplace`, `endlesswaves` (`tests/smoke/endless.gd`).
