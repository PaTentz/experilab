# Enemies and bosses

Every one of them is a scene whose root is a `Fighter`, and files. A new enemy needs no code: [docs/boss_kit.md](../../docs/boss_kit.md) says how. What only the two bosses
have: [docs/bosses.md](../../docs/bosses.md).

| Folder | What is in it |
|---|---|
| `fighter/` | what every enemy is. `fighter.gd` is **the place to start**: what it is busy with, its moves, what hits it, its phases |
| `moves/` | an attack: its file (`MoveDef`), its hits (`HitDef`, `HitShape`), its times read from the animation, which one comes next (`MovePicker`), a phase |
| `movers/` | how it gets around: walk, fly, both, burrow, be a door; and the ways round walls |
| `reactions/` | what it makes of you: reflexes, your habits, your last dodge, where you will be |
| `bodies/` | a script for each body: turns a few numbers the animations key into a pose |
| `special/` | parts a few enemies have: eyes that are a light, a cord, a doorway, something that bursts inside |
| `bosses/` | a boss's own: its way in, its rally, two that are one boss, how a phase begins |
| `arena/` | a fight's place: who comes in and when, tries, records, cover that breaks |
| `endless/` | the endless mode: its waves, who comes, the sign before an enemy is there ([endless_mode.md](../../docs/endless_mode.md)) |
| `enemy_tuning.gd` | what goes for all of them at once (Lab > Enemies > All enemies) |

## How a Fighter works

It has a `situation`: idle, fight, move, flinch, broken, held, home, dead. Each tick `_act` does what that one asks.

1. **It notices you** (`FighterSenses`) and the fight starts.
2. **It keeps its distance** (`FighterGround`; its `Mover` does the walking) and asks `MovePicker` for a move.
3. **The move's animation does the timing.** Its method track calls the Fighter: `tell()`, `strike_on("Shape")`, `shoot(0)`, `recover()`.
4. **A live `HitShape` that touches you** becomes a `HitInfo` for `Player.receive_hit`. A volley becomes shots ([scripts/projectiles](../projectiles/README.md)).
5. **Your hits come in** through `Fighter.receive_hit`: `FighterGuard` says what they are worth, `FighterPush` moves it, `FighterDeath` ends it.

The helpers have one job each and hang on the Fighter by name: `body`, `aim`, `legs` (attacking without stopping), `parry_window`, `guard`, `answers`, `push`, `death`. All living fighters are in `Fighters`,
which also counts how many may attack at once. The Lab makes an enemy's settings from its files (`scripts/lab/lab_enemy_tabs.gd`).

**Something is wrong with one**: its `Check` node wears a yellow triangle in Godot and says what (`FighterCheck`). The test section `kit` runs the same check on all of them.
