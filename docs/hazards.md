# Movers and hazards: things in a level that move or hurt

Two shared pieces you place in the editor, plus a way to set them off. New ideas are
combinations of these, with little or no new code.

## Movers (LevelMover, scripts/levels/hazards/level_mover.gd)

Something that moves: a platform, a door, a swinging arm, a spinning beam. Put level pieces
(Box, Slab, Wall...) and hazards under it and they move with it. Its pieces become its own
solid shapes (not merged into the level), so:

- standing on it carries you (an AnimatableBody3D that moves in physics);
- jumping off it throws you higher when it goes up; when it goes down it takes nothing from your jump (`platform_on_leave` on the Player);
- the hook catches it and rides along.

How it moves (`kind`), all in its own directions (turn the mover to turn the route):

| Kind  | Numbers | What it does |
|-------|---------|--------------|
| Slide | offset, time (one way), pause, smooth, loop | there and back between where it stands and `offset` |
| Swing | axis, angle, time (a full swing) | back and forth around its origin (put the pivot at the top) |
| Spin  | axis, time (one turn; below 0 turns the other way) | round and round |
| Path  | points, time, pause, smooth, loop | through the corners in order, steady speed |
| Still | - | doesn't move by itself (an AnimationPlayer or an arena event can move it) |

Moving it with your own AnimationPlayer (Still): set the player's Callback Mode Process to
**Physics**, or what it carries jitters (it moves in step with physics).

Wall-running on a wall that moves sideways isn't supported: it runs away from you (decided:
only if it can be made smooth; not done). One that only drifts up and down (a floating thing) is fine.

A **Whole** under a mover works too (docs/level_pieces.md): its baked surface rides along.

**Floating thing** (scenes/level_kit/hazards/floating_thing.tscn): a mover for something big that
hangs in the air. `drift` (metres up and back), `drift_time`, `turn_time` (one turn round its middle, 0 = none).
Its own Lab section: Lab > World > Floating things. In the Throat's Crown.

Loop: back and forth, around (a path goes from the last corner to the first), or once (it
stays at the end, or comes back after `return_after` and can go again).

When it starts (`start`): always (`delay` staggers a row), when you stand on it (a falling
platform: `delay` is its wobble), or on a level event word (`event`).

In the editor its route is a thin yellow line. The Inspector only shows the numbers its kind uses.

## Hazards (Hazard, scripts/levels/hazards/hazard.gd)

Something that hurts whoever touches it: you, and enemies too (lure them in). A hazard is a
kind of harm + what sets it off + a look. Put it under a mover to make it move.

| Harm  | What it does | Uses |
|-------|--------------|------|
| Touch | hurts what touches it | saw (radius), blade / spikes / block (size) |
| Area  | hurts a little at a time while you're in it | fire (size) |
| Beam  | a line along its -Z that hurts what crosses it, stopped by walls | laser (length, width) |
| Drop  | falls from where it hangs and hurts what it lands on | rock (size) |
| Blast | explodes: less damage at the edge, throws you, sets off other blasts in reach | barrel, mine (radius) |

What sets it off (`trigger`):

| Trigger | Touch / Area / Beam | Drop / Blast |
|---------|---------------------|--------------|
| Always  | always on | goes again each time it's back (`rearm`) |
| Timed   | on for `on_time`, off for `off_time` (`delay` staggers) | once every `every` seconds |
| Near    | someone within `near_radius`: on for `on_time` (0 = for good) | someone near (a drop: under it) |
| Shot    | your hits (`toughness` of damage): on for `on_time` | your hits set it off |
| Event   | a level event word: on for `on_time` | the event sets it off |

Damage: `damage` per hit (area and beam: per tick, `hit_every`), `knockback` away from it (a
moving saw shoves you the way it moves). `what` is the name on the death screen (empty: the
look's kill word).

### Warnings

Only fast things warn (`warning`, seconds; below 0 = the usual for its kind):

- a drop's shadow grows on the ground and the rock shakes (0.8 s);
- a blast blinks red and swells (0.6 s; a chained barrel goes 0.18 s after the first);
- a timed laser shows a thin dim line (0.5 s);
- timed spikes peek out (0.4 s).

Saws, blades and fire don't warn: you can see them.

### In the hit language (docs/boss_kit.md, "Hits")

A hazard's hit is a HitInfo like an enemy's move:

- tags "hazard" plus what it is ("melee", "fire", "laser", "heavy", "explosive");
- the dash's untouchable start gets you through;
- you can't parry a machine (`flags`, Can't parry, on by default);
- fire and blasts can never be blocked or parried.
- `gives` + `gives_amount`: a condition it builds up on what it hurts (fire: burning;
  docs/conditions.md).

### Shootable ones

A hazard set off by Shot, and every barrel and mine, gets a body your hits find (HazardBody).
Barrels and mines are solid (you can stand on them); a shootable saw only stops shots. Punches,
slams and thrown blasts set them off too.

## Event zones (EventZone, scripts/levels/zones/event_zone.gd)

A box zone (docs/zones.md: `size`, origin at the middle of its bottom) that fires its `event`
word when you walk in: `once`, or every time you come back. Inside a fight arena it fires the arena's event (its
Events animation plays, and movers and hazards hear it). Anywhere else it goes to LevelEvents.

## Level events (LevelEvents, scripts/levels/level_events.gd)

`LevelEvents.fire(tree, "word")`: everything in the group "level_events" with
on_level_event(word) hears it. A fight arena's events (a fighter's phase, a piece breaking)
are passed on here too, so a boss phase can start the saws. A new kind of part says which words it
waits for in hears(), and which it sends in sends(): then a word with nobody at the other end shows
as a yellow warning in the Scene dock.

## Ready-made (scenes/level_kit/hazards/)

| Scene | What it is |
|-------|------------|
| hazard.tscn | a plain hazard (pick its harm, look, trigger) |
| saw.tscn | a standing saw |
| spikes.tscn | floor spikes, timed (1.5 s up, 2 s down) |
| fire.tscn | a 2 x 2 m patch of fire |
| laser.tscn | a timed laser (2 s on, 1.5 s off) |
| falling_rock.tscn | a rock that falls when you walk under it |
| barrel.tscn | an explosive barrel (shoot it) |
| mine.tscn | a mine (step near it) |
| moving_platform.tscn | a 4 x 4 m platform sliding 8 m |
| falling_platform.tscn | drops when you stand on it, back after 3 s |
| moving_saw.tscn | a saw sliding 6 m |
| floating_thing.tscn | something big hanging in the air, drifting and slowly turning |
| axe.tscn | an axe on an arm, swinging |
| sweeping_laser.tscn | a laser that turns round (6 s a turn) |
| event_zone.tscn (in level_kit/zones) | an event zone |

## Looks (resources/hazards/looks/ + scenes/level_kit/hazards/looks/)

Each look is a HazardLook file (resources/hazards/looks/): its scene, its kill word, its shape
(box, on the floor, disc, a fixed cylinder: where it touches you, its zone, its body), solid or
not, always shootable or not, and how it moves (spin, rise, burn, blink). saw, blade, spikes,
block, fire, laser, rock, barrel, mine, none. The scenes are in scenes/level_kit/hazards/looks/, plus beam (any Beam hazard) and drop_shadow (a Drop, or a Blast with no look). Materials in
assets/materials/hazards/ (every material lives under assets/materials/). Every piece carries LookPart (scripts/levels/look_part.gd, shared with pads, checkpoints, doors and liquids: docs/zones.md): make it for a 1 x 1 x 1 m hazard with a
1 m radius and tick how it fits (stretch with size or radius, place with size, shown in the
game or only in the editor, copies in a ring like saw teeth or a grid like spikes, a light
reaching further on a bigger hazard, emitters spreading over its floor). Named pieces the
hazard moves: Spin, Rock, Light, Flames, Sparks, Beam, End, Shadow. A new look = a new HazardLook file
and its scene, no code.

Test level: tests/levels/hazard_test.tscn (tested: tests/smoke/hazards.gd, section "hazards").

## In the Lab

- **Hazards** (World tab): all of them on or off, damage times, warning times, hurt enemies or not.
- **Movers** (World tab): all of them moving or stopped, speed times.

Each piece's own numbers are in "Placed" (the Inspector), not the Lab.
