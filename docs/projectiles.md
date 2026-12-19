# Projectiles: what the new enemies and bosses fire

Part of the fight kit (docs/boss_kit.md). Everything here is a file you edit in the Inspector;
no code for a new projectile or a new pattern.

## The idea (decided 2026-12-12)

- **Two kinds of file.** A **shot** (`ShotDef`, `resources/kit/shots/`) says what a projectile
  IS: how it looks, how it flies, what its hit is, what happens when it ends. A **volley**
  (`VolleyDef`, `resources/kit/volleys/`) says how it's FIRED: which shot, how many, in what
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
  a broken posture) means the volley never comes, or stops.
- **Bosses mix them with melee.** Shots move you (out of cover, into a corner, toward it); melee
  punishes where you end up. A pure shooter is fine for a plain enemy in a mixed group.
- **Patterns grow over the fight.** Simple ones first; later phases fire them together (a
  volley's "also" list) or add new ones (a phase's add_moves).

## How a move fires

A `MoveDef` has **Shots > volleys**. Its animation's method track calls `shoot(0)` for the first
volley, `shoot(1)` for the second, each at its own moment; `shoot(0, "Body/Muzzle")` fires from
that node (empty: its chest). The shots then fly on their own. A move that fires something that
can't be parried or blocked plays the danger cue on its tell, like an unblockable swing.

## A shot (ShotDef)

| Group | What's in it |
|---|---|
| Look | colour, size (its body and its hit), its body file (`body`: resources/kit/shot_bodies/ ball, bolt (points along its flight), disc; a new body = a new file with its mesh), its own light (only a few at once get one), or its own scene |
| Flight | speed; speeding up or slowing (accel, min, max); falling (gravity: a lob); homing (how fast it turns, for how long); curving; weaving (how far, how often); stop-and-go (stops after X s, hangs Y s, then aims at you again at a new speed); bounces off walls, floors, ceilings; life |
| Hit (the shared HitPayload, docs/hits.md) | damage (times the Lab's enemy_damage), push / lift / pull (direct hits only, not its blast), tags ("fire", "explosive"...), flags (can't dodge / can't block / can't parry), conditions it builds up (`builds`: burning, wet... docs/conditions.md; its blast gives half) |
| When it ends | a blast (radius, damage less toward its edge; walls stop it); a split into a new volley where it ends (in the air too, if asked); something left on the floor (a fire patch) for N seconds |
| Sound | when fired (once per burst), when it ends |

## A volley (VolleyDef)

| Group | What's in it |
|---|---|
| Aim | at you; leading you (where you'll be); the way it faces; any way; up; rain on you (drops from above, anywhere within a width of you); rain on the arena's Drop spots. Rain shows a mark on the floor first (warn time); indoors it falls from just under the ceiling |
| Shape | single, fan (spread), ring (tilt: flat, or standing up), cone (random inside it), sphere (every way), line (a row side by side), grid (a wall: across x rows), hoop (a circle flying at you); gaps (how many holes, how wide; a grid loses whole columns); layers (the same burst again, each slower: rings in rings); speed jitter |
| Repeat | bursts in a row, time between, a turn each burst (spirals), aim again each burst or not, stops when its move is cut short |
| With it | other volleys fired at the same moment |
- **Cut after cut** (2026-12-20): `one_is` = one burst, any, is one of these volleys instead (the pale one among red); `leans` = each long shot at another slant.

## Ready-made

**Shots:** orb, pellet, bolt, homing wisp, rock (lob + blast, can't parry), fire flask (lob,
leaves fire), waiting orb (stop-and-go), curving orb, weaving orb, bouncing disc, speeding orb,
heavy orb (big, slow, can't parry), falling star (rain, blast, can't block), bursting orb
(splits into a ring of pellets). Element shots (they build a condition, docs/conditions.md): fire bolt
(burning), water orb (wet), shock orb (shocked), frost shard (chilled), oil glob (oiled).

**Volleys:** aimed, fan3, fan_gap, ring, spiral, flower (rings in rings), shotgun (cone),
lead_bolts, sphere, wall (with a gap), hoop, line, wisps, rocks, fire_flask, burst,
stop_go_ring, whirl (curving rings), weave_fan, bounce_fan, speeding_ring, heavy, rain_on_you,
rain_spots, ring_and_aimed (two at once). Element volleys: el_fire, el_water, el_shock, el_frost, el_oil.

**The gunner dummy** (mode 13, "Kit — gunner dummy" in the Lab's PLAY list, or the console:
`fighter gunner_dummy`, then `fighter move ring`) stands back and fires all of them, one move
each (`resources/kit/gunner_dummy/`). Its arena has pillars and low walls to hide behind and six
Drop spots.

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
  never hurt you). See docs/weapons.md, "Your projectiles".
- **Cover:** shots and their blasts wear down breakable arena pieces (ArenaPiece.breakable).
- **Sight:** a move with **needs_sight** isn't picked while a wall hides you (the gunner
  dummy's shots; its rain still comes). A muzzle pushed through a wall fires nothing.

## Safety and cost

- Walls first: each tick a shot checks the level before you, so nothing behind a wall is hit.
- At most `enemy_shot_cap` (Lab, 500) in the air; more are simply not fired. Only 12 shots at
  once get their own light. Meshes and materials are shared.
- A fight's end (won, lost, retry, leaving) clears every shot, volley still firing, rain mark
  and fire left behind (`Volley.clear_all`).

## In the Lab

- **Lab: enemy_shot_speed** (every enemy shot's speed, times) and **enemy_shot_cap**.
- In a kit fight, each fighter's tab gets **NAME: move ID volley N** (each pattern) and
  **NAME: shot LABEL** (each projectile file, once) and **NAME: shot LABEL split**.

## Code

`scripts/kit/shot_def.gd`, `volley_def.gd` (the files), `kit_shot.gd` (one projectile in
flight; it is a `Projectile`, so the HUD warns of it and parry and guard treat it like the old
shots), `volley.gd` (fires a volley: shapes are `Volley.shape_of`, also used by
tests), `Fighter.shoot()`. Tests: `_kit_shot_checks` in tests/smoke/kit.gd.
