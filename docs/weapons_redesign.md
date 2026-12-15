# Weapons for a fast game (redesign, 2026-12-15)

**User:** "ok then i think we need to change direction. yes we will keep some functionalities (with switches
and stuff). but what you said is important "Games built around constant movement and close fights usually
skip ADS". so do we need to revise again thoroughly and fill any gaps? (because we are kinda redesigning our
weapons and how they work and how they are used. no?)"

Status: a proposal. Nothing here is agreed or built. The weapon *system* (docs/weapons.md: files, handlers,
actions, effects, conditions) stays; what changes is how the guns are used. Where docs/weapons_plan.md says a
gun aims on right mouse, this wins once agreed.

Out of it, by the user's rules: posture; the chainsaw, whip, bomb launcher and hammer; the controller layout
(its own talk). ULTRAKILL is the bar to surpass, never a copy.

## 1. The rules every weapon follows

1. **Using a weapon never slows you down.** The one exception is the sniper's scope.
2. **Where you point is where it goes**, running, in the air, on the rope. Guns differ by shape, range and
   rhythm, not by whether you stood still.
3. **Right mouse does something**: it moves you, moves them, or sets up another weapon.
4. **Nothing makes you wait.** Playing well loads your guns.
5. **Every weapon has a moment when it beats the sword.**

## 2. What breaks those rules today (checked in the code)

| Gap | Today |
|---|---|
| Spread from running and jumping | rifle's first shot 0.002 standing, 0.022 running |
| Aiming slows you | 60% rifle, 70% shotgun, 80% pistol, 45% sniper |
| Right mouse | only aims, on every gun |
| A gun has one shot | the Gun code fires only its "fire" action; a second one that shoots needs building |
| Losing aim also loses its recoil help | aimed recoil is 0.7 of normal (rifle), so the rifle's climb needs retuning |
| The shotgun's push is hidden | it happens by itself when you fire down or in the air, never because you chose it |
| Reloads | 1.1 to 2.6 s of nothing |
| The sword out-damages every gun | about 100 to 200 a second, against 33 to 87 |
| Switching | 0.3 s, long for combining two weapons |
| Nothing tests weapons against each other | the numbers per weapon exist, the pairs don't |

## 3. The weapons

Jobs stay as agreed on 2026-12-12. New is the right mouse.

| Weapon | Left mouse | Right mouse (new) | Why take it out |
|---|---|---|---|
| **Sword** | combo | guard, parry (stays) | most damage, if you can reach them |
| **Shotgun** | blast, pops enemy shots | **Kickback**: both barrels, throws you hard the other way, whichever way you look | escape, climb, close a gap backwards |
| **Rifle** | steady stream, cuts wind-ups | **Spike**: a bolt that sticks in a wall, a ceiling or an enemy. Your hook can always catch it. A slam or a shotgun blast on it sets it off | makes a place to swing from where there is none |
| **Pistol** | one click, one shot, head x2 | **Pop**: one heavy round that throws a light enemy into the air | starts combos |
| **Sniper** | one big shot, weak spots | scope (stays) | far targets, openings |
| Fire bow, rail | as now | later | |

How they join up, mostly from parts we have:
- **Pop, then slam**: something in the air that gets slammed is already SPIKED into the floor (x1.5).
- **Spike, hook, sword**: plant it, swing off it, arrive at top speed, where the sword hits hardest.
- **Spike in an enemy, kickback beside it**: the blast sets it off and you're already leaving.
- **Pop, then sniper**: a helpless target in the air is an opening.

Why this is ours: it all runs through the hook, the slam and speed. A combo moves you somewhere.

## 4. No waiting

- A perfect dodge or a parry loads the gun in your hands. A kill loads a few rounds.
- Guns you put away empty already reload by themselves. That stays, and so does the timed reload.
- Second uses cost rounds or a short cooldown of their own, so they aren't free to repeat.

## 5. Numbers (after the second uses, not before)

- Raise the guns rather than cut the sword, so fights stay fast.
- Try: guns get part of the sword's speed bonus (up to about 1.5x at dash speed).
- Switching about 0.15 s.
- The same damage numbers are used against friends, so every change is checked there too.

## 6. What else has to follow

- The key list on the HUD, the codex texts, the crosshairs (they show the spread, so they'll stay tight).
- Friends see every second use.
- Style words for the new moves and the pairs, each with its own freshness.
- Recordings write down aiming and second uses. Today they don't, so we can't see what gets used.
- Enemies read "aiming at me" from the scope; only the sniper will say that now.
- The left trigger on a controller (L2) becomes the second use by itself.

## 7. Order: one step, you play, then the next

1. **Steady guns**: accurate on the move, aiming only on guns with a scope. Two Lab switches, plus recordings.
2. **The second-use slot, and the shotgun's Kickback** (most of it exists).
3. **The rifle's Spike** (the biggest piece: the hook has to catch it).
4. **The pistol's Pop.**
5. **No waiting** (section 4).
6. **Numbers** (section 5).
7. **Fights that ask for it**: HASP's pack, rooms with height, the next enemies.

Old behaviour stays behind switches where it's a rule (spread, aiming, reloads). Nothing is deleted.

## 8. Open, for the user

- Is the hook-catching Spike the right second use for the rifle?
- Kickback: does it replace the shotgun's automatic push, or add to it? My pick: replace it, so you always
  choose when you get thrown.
