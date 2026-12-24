# Projectiles: what enemies fire, and what you throw

How shots work, and how to make a new one or a new pattern. Everything here is a file you edit in the Inspector, no code. Part of the
fight kit ([boss_kit.md](boss_kit.md)); weapons that throw things use the same files ([weapons.md](weapons.md)).

**A new shot:** copy a file in `resources/enemies/shots/`. **A new pattern:** copy one in `resources/enemies/volleys/` and set its `shot`. Put it in a move's `volleys` and call
`shoot(0)` in that move's animation. **Try a shot by itself:** Lab > Testing > Fire any shot file, then right mouse.

## The idea

- **Two kinds of file.** A **shot** (`ShotDef`, `resources/enemies/shots/`) says what a projectile
  IS: how it looks, how it flies, what its hit is, what happens when it ends. A **volley**
  (`VolleyDef`, `resources/enemies/volleys/`) says how it's FIRED: which shot, how many, in what
  shape, aimed how, repeated how. Any shot goes in any volley.
- **Enter the Gungeon's ideas, not its density.** This is first person: you can't see behind or
  above you, distance is harder to read. So fewer shots, bigger, slower, readable; every move
  that fires has a tell sound; every pattern leaves a way out (a gap, a safe middle, a dodge);
  rain marks the floor before it falls.
- **Every pattern is a question with one answer.** A wall with a gap: find the gap. A hoop:
  stay in the middle. A waiting shot: move after it stops. Homing: dash late. A heavy shot that
  can't be parried: don't block it, get out of its way. If its answer can't be named, cut it.
- **Your tools answer it.** Parry (punch, perfect guard) sends a shot back to hurt its enemy;
  the guard blocks; walls stop shots and blasts; hitting the enemy out of its wind-up (a flinch,
  a knock-down, a broken posture) means the volley never comes, or stops.
- **Bosses mix them with melee.** Shots move you (out of cover, into a corner, toward it); melee
  punishes where you end up. A pure shooter is fine for a plain enemy in a mixed group.
- **Patterns grow over the fight.** Simple ones first; later phases fire them together (a
  volley's "also" list) or add new ones (a phase's add_moves).

## How a move fires

Its animation calls `shoot(0)` for the first of its `volleys`, `shoot(1)` for the second, each at its own moment. `shoot(0, "Body/Muzzle")` fires from that node; without it, from the chest.
The shots then fly on their own. What can't be parried or blocked is red by itself ([boss_kit.md](boss_kit.md#what-the-colour-of-an-attack-means)).

## A shot (ShotDef)

| Group | What's in it |
|---|---|
| Look | colour, size (its body and its hit), `body`: a file in `resources/enemies/shot_bodies/` (ball, bolt, disc, cut, note; a new one = a new file with its mesh), or a scene of its own (`look`). A cut metres long: `long`, `slant`, `shape` (line, cross, ring), `draws` (it hangs there being drawn first) |
| Trail | a trail behind it |
| Flight | speed, speeding up or slowing, falling (a lob), homing, curving, weaving, stopping to aim again (`pause_after`, `pause_for`), bouncing, how long it lives, flying on through what it hits (`pierce`) |
| Growing | it gets bigger as it flies (`grows`), or a cut or ring gets wider (`long_grows`) |
| Along the floor | it drops to the floor and runs along it (`crawls`), over steps and, with `climbs`, up walls and along ceilings |
| Circling | first it goes round who fired it (`circles`: how far out), then it flies off, at you or straight out |
| Staying | it sticks where it hits, or stops and hangs in the air, or where it hits something before that (`stays`). Then it waits: for its time (`stays_for`), or until you're near (`wakes_near`, then `wakes_in` seconds of swelling). Then "When it ends" happens |
| Coming back | the boomerang: `returns_after` |
| The hit | damage, tags, flags, conditions, push, lift, pull: the block every hit has ([hits.md](hits.md)) |
| When it ends | a blast, a volley it splits into (`split`), something it leaves on the floor (`leave`: a fire patch), a burning line (`slit`), something that spreads (`spreads`), something solid (`raises`) |
| Hatching | an enemy that comes out where it lands |
| Shot in the air | how big it is for your bullets (0 = you can't shoot it down), and its blast then |
| Its explosion's look, Sound | |

## A volley (VolleyDef)

| Group | What's in it |
|---|---|
| Aim | at you, at where you'll be, the way it faces, any way, up, rain on you, rain on the arena's DROP spots. Rain marks the floor first (`warn_time`) |
| Shape | single, fan, ring, cone, sphere, line, grid (a wall), hoop (a circle flying at you). `gaps`: holes to go through. `layers`: the same again, slower, behind it |
| Repeat | bursts in a row, a turn each burst (spirals), aim again each burst or not |
| With it | other volleys at the same moment (`also`) |

## Beams

A laser is a kind of shot (`BeamDef`, files in `resources/enemies/beams/`), so every volley fires it: one, a fan, a ring, a wall of them. A thin line shows first (`warn_time`), then it burns
whoever is in it, every `hit_every` seconds. It is always red: you can only dodge it, or put a wall between.

- `moves`: it stands, turns (`turns_from` = it starts beside you), or follows you, never faster than `follow_speed` where you are.
- `blink_on`, `blink_off`: on and off. `between_two`: strung between its enemy and the nearest other one.
- It goes with its enemy, and is gone when that dies or is hit out of its move (the volley's `stops_with_move`). Each one counts in Max Enemy Shots.

## What a shot leaves

Two files a shot can name under "When it ends":

- **`spreads`** (`SpreadDef`, `resources/enemies/spreads/`): creeps out over the floor from where the shot lands, over steps, round walls, not through them. It hurts who stands in it, not who is over
  it, and dries from the middle out. Two of a kind over each other hurt once. Only an enemy's shot does it.
- **`raises`** (`SolidDef`, `resources/enemies/solids/`): something solid comes out of the floor or the wall where it lands: a mark first, then it rises, stays, sinks back. You stand on it, run
  along it, hide behind it. It never hurts. Coming up under you it lifts you.

Beams, spreads and solids are `EnemyThing.GROUP`: `Volley.clear_all` takes them with the fight, and the ring marks the ones that are about to hurt you where you don't see.

## Ready-made

The files' names say what they are: look in `resources/enemies/shots/` and `resources/enemies/volleys/`. The ones that start with `blade_` are the first boss's, the volleys that start with `el_` build conditions.

**See them all:** `fighter gunner_dummy` in the console, then `fighter move ring` (tab lists the moves). Or Lab > Testing > Where you start, "gunner dummy". It stands back and fires everything there is, one move each (`beam_between_two` only with a second enemy near). Its arena has
cover and DROP spots.

## How it meets you

- **Dash:** a dash's perfect dodge or untouchable start goes through a shot (unless it can't be
  dodged); the shot flies on past you, like a dodge roll through a bullet.
- **Guard:** the sword's guard stops what can be blocked. A shot that can be parried bounces off
  (a perfect guard sends it where you aim); one that can't be parried stops on the blade, even on
  a perfect guard (no perfect-guard reward for it). The punch parries only what can be parried.
- **Parried:** it's yours. It hurts the enemies (the one that fired it too); its blast hurts them,
  not you; it doesn't split or leave anything behind. A waiting shot parried while it hangs still
  flies back at its own speed.
- **Yours:** a shot file you fire (a weapon of yours, the Lab's test launcher) is yours from the
  start, and hits like a gun's ray (heads, weak spots), with your weapon's tags and effects and
  your state from when you fired it. Unlike a parried one it splits and leaves things (yours: they
  never hurt you). More: [weapons.md](weapons.md#arcing-shots-and-things-that-come-back).
- **Cover:** shots and their blasts wear down breakable arena pieces (ArenaPiece.breakable).
- **Sight:** a move with **needs_sight** isn't picked while a wall hides you (the gunner
  dummy's shots; its rain still comes). A muzzle pushed through a wall fires nothing.

## Safety and cost

- Each tick a shot checks the level before you, so nothing behind a wall is hit.
- Only so many are in the air at once (the setting below); more are simply not fired. Only a few at once have a light of their own.
- When a fight ends (won, lost, tried again, left), its shots, its rain marks and what they left on the floor go (`Volley.clear_all`).

## Hundreds at once

**New Enemy Shots** (Lab > Enemies > All enemies, off until the user has played both ways): an enemy's plain shots are then lines in lists instead of a
node each, moved and drawn all together. They must do and look exactly the same; `tests/smoke/shots.gd` plays the same scenes both ways and compares every tick.

- **Which:** balls, bolts, discs, rocks: any file without a length, a look scene of its own, a trail, a slit, a hatchling, or a size to be shot at (`ShotField.plain`).
  Those that spin, grow, crawl, circle, stick, hang or come back are in it too. Beams are nodes. A swing's cut, all of yours and everything online stay nodes. A file that gets one of those while it flies turns into nodes on the spot.
- **What happens to one** (it hits you, bounces, blasts, splits, leaves fire) is said by `Shot` and its parts, as before: the field puts the line's numbers into a stand-in and lets
  their code run on it. So a new effect at the end of a shot works for both.
- **What you do to one:** when your fist, guard or blade can reach it, it becomes a real `Shot` with everything it had (`Projectile.hostile` with a reach), and from there
  nothing is new. New code that looks for the enemies' shots must go through `Projectile.hostile` (with a reach) or ask `ShotField` (`closing`, `coming_from`, `pop`, `clear`):
  **they are not in the groups "shots" and "projectiles".**
- **The order counts:** every enemy shot has a number, the one fired first the lowest (`ShotField.next_number`). A line that becomes a `Shot` stands among the others by it, so a
  guard that breaks breaks on the same one. What ends gives its place and its light back only when the tick is over, as a node does.
- **A new way to fly** goes into `ShotFlight`: both use it.

## In the Lab

- All enemies at once: Lab > Enemies > All enemies (how fast their shots fly, how many at most, New Enemy Shots).
- One enemy: Enemies > its name, the shots and patterns of its moves. A shot used by several moves is there once.

## Code

scripts/projectiles/. `Projectile` is what all have in common, `Shot` is one flying shot, and its parts each do one job:

| Script | Its job |
|---|---|
| `Volley`, `VolleyRain` | fire a pattern; rain from above. `Fighter.shoot` starts one |
| `ShotField`, `ShotRows` | the plain ones flying by the hundreds: one field for each place, rows for each kind |
| `ShotFlight` | how a shot turns, speeds up, falls, weaves, grows, circles and comes back, for both |
| `ShotCrawl`, `ShotStay` | running along the floor and walls; sticking or hanging and going off, for both |
| `Beam` | a laser |
| `Spread`, `Solid` | what spreads over the floor; what comes out of it to stand on |
| `ShotShape`, `ShotLook` | which part of it can hit; what it looks like |
| `ShotOnYou`, `ShotOfYours` | an enemy's shot getting to you; yours getting to an enemy |
| `ShotEnding` | how it ends: blast, split, what it leaves, what hatches (`Brood`) |
| `FloorStab`, `CutSlit` | blades out of the floor, a burning line |
| `BulletChain` | the pistol's tossed bullets |
