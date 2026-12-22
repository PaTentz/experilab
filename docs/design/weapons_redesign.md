# Weapons for a fast game (redesign, 2026-12-15)

**User:** "ok then i think we need to change direction. yes we will keep some functionalities (with switches
and stuff). but what you said is important "Games built around constant movement and close fights usually
skip ADS". so do we need to revise again thoroughly and fill any gaps? (because we are kinda redesigning our
weapons and how they work and how they are used. no?)"

Status: step 1 (steady guns, aiming only with a scope, the shotgun's Kickback) was agreed and **built
2026-12-15, played once**. The rest is a proposal. The weapon *system* (docs/weapons.md: files, handlers,
actions, effects, conditions) stays; what changes is how the guns are used. Where docs/history/weapons_plan.md says a
gun aims on right mouse, this wins once agreed.

Out of it, by the user's rules: posture; the chainsaw, whip, bomb launcher and hammer; the controller layout
(its own talk); anything online (user 2026-12-15: "we DONT CARE ABOUT ANYTHING ONLINE from now on. unless i tell you."). ULTRAKILL is the bar to surpass, never a copy.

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
| Switching | was 0.3 s, long for combining two weapons; 0.15 s since 2026-12-15 |
| Nothing tests weapons against each other | the numbers per weapon exist, the pairs don't |

## 3. The weapons

Jobs stay as agreed on 2026-12-12. New is the right mouse.

| Weapon | Left mouse | Right mouse (new) | Why take it out |
|---|---|---|---|
| **Sword** | combo | guard, parry (stays) | most damage, if you can reach them |
| **Shotgun** | blast, pops enemy shots | **Kickback**: both barrels, throws you hard the other way, whichever way you look | escape, climb, close a gap backwards |
| **Rifle** | steady stream, cuts wind-ups | **Grenade** (the user's idea, built 2026-12-15 in place of the Limpet): lobbed, explodes on what it touches; shoot it in the air with any gun and it explodes bigger. Your own blast throws you and doesn't hurt | groups, over cover, behind the front line; a jump from your own feet |
| **Pistol** | one click, one shot, head x2 | **Tossed bullet** (2026-12-16, user's idea, in place of Mark + Pop): toss an unfired bullet, hit it in the air with any weapon, it ignites, bounces through your other bullets in the air (more damage and style for each) and flies at an enemy's weak spot | a reason to switch: toss, switch, hit it |
| **Sniper** | one big shot, weak spots | scope (stays) | far targets, openings |
| Fire bow, rail | as now | later | |

How they join up, mostly from parts we have:
- **Pop, then grenade**: an explosive on something in the air spikes it too.
- **Pop, then slam**: something in the air that gets slammed is already SPIKED into the floor (x1.5).
- **Grenade at your feet**: the blast throws you up, far higher than a jump.
- **Grenade in the air, then switch and shoot it**: pistol, shotgun or sniper, all set it off.
- **Pop, then sniper**: a helpless target in the air is an opening.

Why this is ours: it all runs through the hook, the slam and speed. A combo moves you somewhere.

## 4. No waiting

- A perfect dodge or a parry loads the gun in your hands. A kill loads a few rounds.
- Guns you put away empty already reload by themselves. That stays, and so does the timed reload.
- Second uses cost rounds or a short cooldown of their own, so they aren't free to repeat.

## 5. Numbers (after the second uses, not before)

- Raise the guns rather than cut the sword, so fights stay fast.
- Try: guns get part of the sword's speed bonus (up to about 1.5x at dash speed).
- Switching 0.15 s (built 2026-12-15; a click during a switch always fires the weapon coming up).

## 6. What else has to follow

- The key list on the HUD, the codex texts, the crosshairs (they show the spread, so they'll stay tight).
- Style words for the new moves and the pairs, each with its own freshness.
- Recordings write down aiming and second uses. Today they don't, so we can't see what gets used.
- Enemies read "aiming at me" from the scope; only the sniper will say that now.
- The left trigger on a controller (L2) becomes the second use by itself.

## 7. Order: one step, you play, then the next

1. **Steady guns and Kickback together**: accurate on the move, aiming only on guns with a scope (two Lab
   switches, plus recordings); the second-use slot, and the shotgun's Kickback on it. Together, because steady
   guns alone would leave right mouse dead.
2. **You play.** If Kickback isn't fun, the rest changes before it is built.
3. **The rifle's grenade** (built 2026-12-15, the user's idea; it replaced the Limpet everywhere in this file). Not played yet.
4. **The pistol's Pop** (built 2026-12-15, replaced by the tossed bullet on 2026-12-16; before the Limpet: the pistol is my pick for the first weapon, so its
   right mouse can't be empty; played once: Pop, switch, shotgun blast became the user's own combo).
5. **No waiting** (section 4).
6. **Numbers** (section 5).
7. **Fights that ask for it**: HASP's pack, rooms with height, the next enemies.

Old behaviour stays behind switches where it's a rule (spread, aiming, reloads). Nothing is deleted.

## 8. Checked again, and settled (2026-12-15)

- **The rifle's Spike is gone.** It was a point for your hook to catch, but the hook already catches any wall or
  ceiling within 42 m, so it would have added almost nothing. The Limpet keeps the good half (stick it, set it
  off) and needs no change to the hook.
- **Pop fits HASP**: it is a normal, light enemy (weight 0.8), so the Launched condition takes it. Built-in
  limit: three control conditions in a row, then it shrugs them off for 8 s. How it looks when HASP is caught
  in the middle of a leap is not tried yet.
- **Built numbers for Pop**: one round, a normal shot's damage, 2 s rest. It throws HASP 4.3 m up for 1.2 s, and
  caught mid-leap the leap stops. Pop, jump after it, slam: SPIKED, about 60 of its 200 health. From 8 m away
  you don't get there in time to slam by running (no dash or hook tried).
- **Kickback replaces the shotgun's automatic push** (my pick: you always choose when you get thrown). The old
  push stays behind a switch.
- **Crosshairs** still open up while you keep firing; they no longer widen when you run.
- **Built numbers for Kickback**: 16 m/s. At the floor it lifts you 5.2 m (a plain jump 1.5 m); level it throws
  you about 6 m back, at 45 degrees 10.6 m back. At full damage one click from 3 m killed a whole HASP.
- **First play:** "eh i didnt quite "use" it to be honest. i mostly reached for it because it did more damage".
  Two faults of mine behind that: holding forward cancelled most of the throw (1.9 m instead of 5.9 m; fixed),
  and two shells hit as hard as a normal blast (its damage is now half a normal blast). Still to be shown: that
  it is fun as a move. If it isn't after a fair try, it goes.
- The rest (damage, switching speed, loading by playing well) can only be judged by playing.
