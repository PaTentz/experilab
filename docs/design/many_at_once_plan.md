# The plan: a screen full of enemies, shots and effects

Written 2026-12-23. The user said "Yes, start" (enemies first), then "Yes, the shots". **A is done. B is built and off: the user plays it both ways first. C is built and on, it looks the same. D is built (2026-12-23), with stand-in looks.** What the user wants is in
[enemies_and_bosses_talk.md](enemies_and_bosses_talk.md), "Talk 2026-12-23". This page is for whoever builds it.

**Goal:** 50 enemies, 500 to 1000 shots, up to 30 big explosions a second and 50 hazards, all at once, at 60 fps or more in a place as heavy as VERTIGO.
**Rule:** nothing looks or plays differently unless the user has seen it first. Lab setting names and saved values stay as they are.

## What was measured (their PC, 1080p, their MAIN numbers, the player standing still)

VERTIGO, milliseconds. 60 fps leaves 16.7 for one physics step and one drawn frame together.

| | a physics step | the rest of a drawn frame |
|---|---|---|
| no enemies | 1.3 | 4.6 |
| 50 real enemies (and what the Deepmouths hatch) | 9 to 11 | 7.5 to 8.5 |
| the same, all the enemies' scripts stopped | 2.8 | 5.3 |

- So 50 enemies alone are just over the limit (36 to 61 fps, it swings with what they do). **The enemies are the biggest cost, not the shots.**
- `fighter.gd` is the largest part: about 7 ms a step for 70 of them. Their bodies' scripts about 1.5. Drawing them about 3 ms a frame.
- Next to nothing: their animations, their shadows, their lamps, their part shapes in the physics.
- The storm test's new shots: 1000 cost 1.5 ms a step, 1.9 with a wall check every step as now. So looking ahead for walls isn't needed.
- Not known yet: which part of `fighter.gd` costs the most; anything with the player moving and fighting.

**In real fights today only the Choir, the Deepmouth and the Blade fire anything.** New shots make no fight of today faster: they are for what comes.

## The order

First plan was: shots, explosions, enemies. **Now: enemies first**, because without them the goal can't be reached whatever the shots cost.

### 0. Measure and record
1. One speed test with about five fixed scenes (extend `tests/perf/crowd.gd`): the step and the drawn frame apart, hazards too, old and new by turns.
2. Time inside `fighter.gd`: picking a move, walking, `move_and_slide`, rays, the rest.
3. Record what every enemy decides against a recorded player (fixed seed): which move, when, where it lands, damage.
4. Record what every shot does: its place each step, how it ends. What an explosion looks like at five moments.

### A. Enemies: the same behaviour, cheaper
Only what 0 shows to be worth 0.5 ms or more. Candidates:
- a waiting enemy works out a whole move about four times a second and only then asks if it's its turn (`fighter.gd`, the pick before the ticket).
  Changes the order of chance, so it can't be proven equal: count attacks a minute before and after, and tell the user
- `move_and_slide` for one that stands still on ground that can't move
- the hovering ones (Choir, Hide...) that think every step instead of ten times a second
- what the bodies' scripts build anew each step (`flesh_rig.gd`), and those that run with nothing to show or far away
- fewer pieces to draw, only where they never move apart

Not touched: pathfinding.
**Then stop and look:** do 50 fit, with room left for the storm? If not, the user chooses: fewer at once, simpler ones among them, or a simpler look far away.

**Done 2026-12-23.** VERTIGO, 1080p, MAIN, the player standing still; frames a second. The storm is the speed test's new shots and explosions, not
the game's. Before and now by turns, twice each (the PC was slower that hour than for the tables above: only compare within this one):

| | 50 before | 50 now | 40 now | 30 now |
|---|---|---|---|---|
| the enemies alone | 40 to 43 | 48 to 49 | 63 | 77 |
| + 500 shots, 20 big explosions a second | 29 to 30 | 42 to 44 | 54 | 61 |
| + 1000 shots, 30 big explosions a second | 22 | 29 to 35 | 44 | 60 |

- **So 50 don't fit, 30 do.** What's left in `fighter.gd` is spread over many small things (thinking a third, `move_and_slide` a quarter): no big one to take out
  without changing how they behave.
- Cheaper: looking round for others over a large distance, the light on a blade's edge and the parry window outside a blow, counting how you fight for those
  that never answer it, the state light while calm, asking whether you're in a liquid, the Winch's check whether it's alone, small things in the bodies.
- Tried and left out: joining each piece's place and turn in the Skinless's and the Headsman's bodies (no gain).
- Left alone: picking a move before asking whose turn it is (changes the order of chance), `move_and_slide` at rest (saves little in a crowd).
- **`bash tests/same_fight.sh`** plays four fights with the scripts as they are and as they were at the last commit, and says if any enemy did anything
  different; `time` and `costs` measure. For every later change that must not change a fight.

### B. Shots
1. One door for everything outside (`EnemyShots`, and a handle for one shot): fist, guard, sword, shotgun, ring, enemies, tests. Still the old shots behind it.
2. The simplest two kinds (orb, pellet) in one shared system, behind a switch. Speed check.
3. Sending back, guard, fist, ring. A shot sent back becomes a real `Shot` again, with everything it had.
4. The other plain kinds, then whole patterns fired in one go.
5. The user plays it with the switch both ways. Then it's on.

Stay as they are: the Blade's cuts, the egg sacks, everything the player fires, anything with a look scene of its own.

**Built 2026-12-23, off** (Lab > Enemies > All enemies > New Enemy Shots); how it works: [projectiles.md](../projectiles.md), "Hundreds at once". Not quite as planned: no door of its own
(point 1), the places that ask for shots ask the old way and `Projectile.hostile` hands out real ones; and all 20 plain kinds at once, because Shot's own code still decides what
happens to each. VERTIGO, 1080p, MAIN, no enemies, all kinds mixed; with the guard up it's the same within 2%:

| shots in the air | a node each | together | a physics step |
|---|---|---|---|
| 100 | 144 fps | 150 fps | 2.7 -> 2.0 ms |
| 300 | 95 | 122 | 5.0 -> 2.5 |
| 500 (the most there may be today) | 69 | 100 | 6.7 -> 3.0 |
| 1000 | 26 | 69 | 11.0 -> 4.1 |

- **The same?** `tests/smoke/shots.gd` compares every tick of the same scenes both ways, `tests/perf/shot_glide.gd` every drawn frame. No stutter at the first one of a kind.
- **The one difference known:** a volley's own shot hits you in the very tick that volley fires again: which of the two comes first can be the other way round.
- While they fly, a trail or a look given to their file in the Lab goes for those in the air too (a node: only for the next ones).
- What's left of the cost is mostly the puff each one ends with: that's C.

### C. Explosions and effects (built 2026-12-23, on; the user: "Yes, start")
What it cost first: 30 big explosions a second took about 3 ms a frame, the smoke most, then the sparks; the round flash a shot ends with next to nothing.
- **Fire, core, smoke and the round flashes move by themselves** (`EffectStage.add_ball`): told once how they grow, drift and fade, the graphics card does it. Before, every ball had
  its own material and three small programs touching it every frame. All 8 puffs, every setting, the same picture: filmed frame by frame, old and new, in 12 cases, no dot differs.
  Smoke that drifts still moves its own node: what's in front of what goes by that.
- **Only the side of a ball you see is drawn**, and what's behind a wall isn't worked out.
- In VERTIGO, by turns with the old way: 30 big explosions a second 8.5 -> 7.6 ms a frame, 60 a second 12.7 -> 10.6 ms (79 -> 94 fps).
- Left alone: the sparks (about 1 ms at 30 a second, most of it the drawing itself), ring, light, shake and what they throw (each too little to matter).
- What's left is the graphics card filling the screen with smoke, most when it's right round your head. Less of it would look different: only with the user.
- Hazards: the same rule, when there are many.

### D. The new things
One contract for whatever an enemy leaves behind (whose it is, when it goes, how it warns, how it hits). Then one at a time, each a file with its own fx:
beams that sweep; things that grow over the floor; things that hang or stick; things you can stand on or run along.
A place in a shot's file for its own fx: as it's fired, flying, on a wall, on you, sent back.

**Built 2026-12-23** (the user: "Yes, build them"), with stand-in looks: beams, shots that grow, crawl, circle, stick or hang, floors that spread, solids to stand on (`docs/projectiles.md`).
The contract is `EnemyThing`. The shots fly the fast way too, and so do those that spin or come back; beams, floors and solids are a node each. **Not built:** the place for a shot's own fx (it belongs
to the looks), and the fast way for trails, look scenes and long cuts.

## Traps found while trying to break the plan

- A new shot moves only from the next step on, wherever its system sits in the tree.
- Several shots reach you in one step and the first kills you: the rest must be tested against where you are then, not where you were.
- A shot outlives its shooter (gone 1 s after dying). Sending it back, or the fire it leaves, must cope with that, and be cleared when the fight ends.
- A slash holds a list of shots while it sends them back: a shot that goes must not make the others change places. Each has a number that is never used again.
- Sent back, a bouncer keeps the bounces it has left and a weaver its line.
- A boss that changes the place frees everything in it, the shot system too.
- Reused effects must not slide in from where they were last (no smoothing between steps for them); a pool that grows must keep what it shows.
- A burst's bouncing sparks have an invisible floor of their own that goes with them: when bursts are reused, it must be moved or put away.
- Many tests build a bare `Shot`: they'd pass without testing the new system. A shared helper fires through the real door and first proves which kind it got.
- The first shot of a kind can stutter: made ready with the enemy that fires it.
- A red shot your guard stopped flew on for that one step, so the guard paid twice and a rock's blast still hurt you. Fixed 2026-12-23, by itself.
- **A new script with a class_name isn't known to a run without the editor** until `--import`: the game then starts half. Such a start once saved over `lab/active.json` although it
  was a test; now nothing is saved in a test from the first moment on, whatever breaks.

## Open, for the user

- The most enemy shots at once is 500 (Lab > Enemies > All enemies). Higher when it's fast enough?

The long version (every file and line, what the readers and the critics found) is in this group of sessions' shared notes, `plan-many-at-once/`; the speed tests in `storm-test/`.
