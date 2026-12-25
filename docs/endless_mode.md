# The endless mode

Waves of enemies without an end, each harder than the one before, in a hall that changes by itself between them. You start every try the same and play till you die. The furthest wave
you reached is kept. Alone, or online with your party. What was said about it: [design/endless_mode_talk.md](design/endless_mode_talk.md).

**Play it:** the yellow door on VERTIGO's plaza, left of the spire as you come from the start (`EndlessDoor`). Or Lab (F1) > PLAY > "ENDLESS (waves without an end)".

## How a wave goes

1. The last enemy is dead. A short breath.
2. What the last ones fired is gone and you have all your health and dashes back. The old blocks slide away, those of another layout come. Never the same layout twice in a row.
   While a wave goes on everything stands still. (With the setting Parts Move While You Fight on, darker parts come too (rust-coloured with the comic off) that keep moving: lifts, hanging columns, ledges that slide in and out, a beam that turns.)
3. Enemies come in, a few at a time. A light shows the spot first; the enemy is there a second later and can't hurt you before.
4. All dead: the next wave.

## With friends

One of you goes through the door, their party in VERTIGO is asked (Y / N), and the first wave waits till everyone who said yes is in.

- Everyone sees the same enemies and can hurt and kill every one of them. An enemy is after one of you at a time. When somebody else is a lot nearer, it turns to them.
- What goes for a friend can't hurt you, and you can't parry it for them. What you can shoot out of the air when it's meant for you, you can when it's meant for them.
- You die: you're down and crawl. A friend who stands by you for three seconds gets you up, and so does the next wave (with Full Health Each Wave on). All of you down: it's over. Anyone can press try again.
- Backspace: whoever opened the door starts a new try for everyone. Anyone else only comes in again themselves, into the same wave and as hurt as they were.
- The best wave together is kept apart from the one you reached alone.
- How big the waves are goes by the settings of whoever opened the door. If they leave, it's over. If somebody else leaves, their enemies come for the rest.
- Each friend brings as many enemies again as you get alone: two of you, twice as many. (Lab: More For Each Friend.) How many are up at once stays the same (Most Enemies Alive): the rest wait. Somebody leaves: from the next wave on there are fewer.
- With the parts that move on: they're in the same place for all of you, by the settings of whoever opened the door.

## Its numbers

All in the Lab: **Enemies > Endless mode** (each says what it does). The ones you'll want first:

| Setting | What it does |
|---|---|
| Start At Wave | Try a later wave. Above 1 it's practice: your best isn't saved |
| First Wave Points, More Points Per Wave, Points Grow Faster | How big the waves are. A wave has points, each enemy has a price |
| More For Each Friend | Online: how many more enemies each friend brings. 1 = as many again as alone, 0 = none more |
| Most Enemies Alive | The rest of the wave waits |
| Full Health Each Wave | Off: you only have what you win back by fighting |
| Parts Move While You Fight, How Fast They Move | Lifts and other parts that move during a wave. Off (as it is now): there are none |

The number on the screen: **HUD & screen > Wave number (endless mode)**.

## Who comes

`resources/endless/waves.tres`: open it in Godot. One entry for each enemy: its scene, its price, how many come for that price (a pack), the first wave it can come in, how many of it at most at once, and where it comes in ("ground" or "air").
Among them are the ten drawn as a comic ([comic_enemies.md](comic_enemies.md)): Sidekick from the first wave, then one new one or more every wave till Show of Hands in wave 10.
A new enemy: add an entry. In its first wave at least one of it comes. After that it's chance, but the points are always spent, so wave 10 is about as hard every time.

## Make or change a layout

A layout is a scene in `scenes/enemies/rooms/endless/`. Open one in Godot: the outline is the inside of the hall.

1. Copy one of the three and rename it.
2. Move, add or delete the pieces ([level_pieces.md](level_pieces.md)). Each thing right under the root is one block and moves as one. To move several pieces as one, put them under a Node3D.
   You don't say where a block comes from: it slides out of the floor, wall or ceiling it touches. One that touches nothing comes from the nearest side.
3. Something that keeps moving during the wave (there only with the setting on): a `LevelMover` right under the root, with its pieces under it ([hazards.md](hazards.md)). Place it where it is at the start of its way.
   Its Kind, Offset, Time, Pause and Delay count; it always moves, there and back. Paint: `endless_moving`. What it needs room for has to be free all the way, with 3 metres over it for you.
   Up and down is best: whoever stands on it goes with it, and you can jump off its side. A lift reaches down through the floor: it comes out of it, and enemies walk round it.
4. Put `EnemySpot`s where enemies may come in: slot `ground` on a floor, slot `air` in the open. At least 4 of each, better 10. A yellow triangle on the root says when there are too few.
5. Add the scene to `layouts` on the `Layouts` node in `scenes/enemies/arenas/endless_arena.tscn`.
6. `bash tests/run_smoke.sh --only=endlessplace` checks every layout: can walkers get to each spot, is nothing in the way of one, nor of what moves.

## What it's made of

In the [drawn comic](comic_look.md) it's the same stone as the hall of THE NEW ONES: dark bricks and slabs, and paler ones for the blocks that change. With the comic off it's plain grey.

| | In the comic | With the comic off |
|---|---|---|
| the hall | `assets/materials/comic/places/endless_hall.tres` | `assets/materials/endless_hall.tres` |
| the blocks that change | `…/places/endless_block.tres` | `…/endless_block.tres` |
| those that keep moving | `…/places/endless_moving.tres` | `…/endless_moving.tres` |

Open one in Godot: `low`, `base` and `high` are its three paints, `gets` how strongly the lamps light it, `least` how much light it has where no lamp comes.
The bricks go by where a thing is in the hall, so neighbours fit together. A block keeps its bricks while it slides.

## The code

| File | What it does |
|---|---|
| `scripts/enemies/endless/endless_arena.gd` | The run of it: breath, change, wave. It's a `FightArena`, so dying and trying again are any arena's |
| `scripts/net/net_waves.gd` | With friends: who runs which enemy, and all that goes between the games. Each enemy is run by the game of the player it's after, so everyone dodges and parries without delay |
| `scripts/enemies/fighter/fighter_strings.gd` | An enemy that a friend's game runs, as it is in yours |
| `scripts/enemies/endless/endless_rules.gd` | The numbers in the Lab |
| `scripts/enemies/endless/wave_plan.gd`, `wave_enemy.gd` | Who comes, by price |
| `scripts/enemies/endless/enemy_arrival.gd` | The sign, then the enemy. Any fight can use it: `EnemyArrival.start(...)`, then its signal `came`. Its look: `scenes/fx/arrival_sign.tscn` |
| `scripts/levels/layouts/arena_layouts.gd` | Changes the layout, and gives the enemies the paths for it, and keeps the time the moving parts go by. The paths of each layout are made once, on a thread, as the mode starts |
| `scripts/levels/layouts/layout_block.gd` | One block that comes and goes, or keeps moving (made of a `LevelMover`). It carries you; one that would crush you lets you through |
| `scripts/levels/layouts/arena_layout.gd` | The root of a layout scene |

Tests: `endlessmode`, `endlessplace`, `endlesswaves`, `endlessfriends` (`tests/smoke/endless.gd`); the ten in each layout: `tenendless1` to `3` (`ten_endless.gd`); how fast a late wave runs: `tests/perf/endless.gd`; two whole games: `bash tests/run_net.sh waves`, `waves_late`, `waves_back`.
