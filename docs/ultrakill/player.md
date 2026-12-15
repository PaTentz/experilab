# ULTRAKILL: the player (moving, health, parry, style, camera, HUD, looks)

Source: the ULTRAKILL wiki (ultrakill.wiki.gg), read 2026-12-15. "Not stated" = the wiki gives no number.
u = their distance unit. Don't copy their metres: compare ratios (section 8 has ours beside them).

## 1. Moving
| Move | Speed (u/s) | Against walking | Rules |
|---|---|---|---|
| Walk | 16.5 | x1 | |
| Slide | 24 (reached at once) | x1.45 | Goes one way, 5 u/s of steering; keeps a higher speed and loses it slowly; smaller hurtbox; passes through most enemies; no stamina refill meanwhile |
| Dash | 49.5 | x3 | 1 stamina; untouchable by almost everything; passes through enemies; wipes your momentum (a brake and a save too) |
| Hook (Whiplash) pull | 60 | x3.6 | Pulls light enemies to you, you to heavy ones; costs healable health |
| Rocket ride | 65 | x3.9 | Steered with the movement keys |
| Slam | 100 | x6 | 2 damage on a direct hit; hold it for a shockwave (12 u) that throws light and medium enemies up, higher the longer you fell |

- **Stamina:** 3 bars, one back every ~1.4 s (0.7 per second). A dash jump costs 2. A parry refills everything.
- **Jump:** fixed height. Wall jump: 3 per airtime. Wall cling: slides faster the longer you hold.
- **Enemy step:** jump off an enemy in mid-air. Gives back wall jumps and everything else the ground would. Enemies
  become platforms.
- **Slam bounce:** jump right after a slam and you go a little higher than where you started.
- **Super slide jump:** jump within 3 frames after a slide: +24.75, +12.4 or +6.2 u/s for frame 1, 2, 3.
- **Dash into slide** keeps the untouchable part for about a second longer.
- **Wind state:** 0.5-0.75 s of much sharper air steering after a rocket jump, a wall-slide jump, a dash off an enemy.
- Moves feed each other: nearly every trick is two basic moves pressed close together, so a new player finds them
  by accident.

## 2. Health
- 100 health. **Nothing regenerates.** You heal by hurting enemies **close up** (their blood reaching you).
- Per hit: punch 10/20/30 (body/limb/head), revolver 10/20/30, shotgun pellet 3, nail 1, hammer 30, killing by a slam
  or the heavy punch 120, parry full. Full list in [weapons.md](weapons.md).
- **Hard damage** (Standard and up): 35% of each hit closes off the top of your bar. It waits 1 s + 1/20 s per point of
  damage, then opens at 15 per second. Style rank speeds it: S 40, SS 50, SSS 60 per second, ULTRAKILL at once.
- The hook costs hard damage too (60 per second, up to 50), and only out of health you're already missing: at full
  health it's free.

## 3. Parry
- One button (punch) answers almost everything: melee swings, shots, even boss punches. Yellow flash = can be parried,
  blue = cannot; 4-point star = melee, 8-point = ranged; each with its own sound.
- You get: full heal (up to hard damage), full stamina, a freeze, a white flash, and the shot flies back harder and
  explodes.
- 3 frames of mercy after a shot touches you. The window itself: not stated.
- Costs: the punch meter (2 charges, 1.25 back per second) and standing in danger.

## 4. Style
Points per move, times **movement** (up to x3 while in the air or sliding, gone 0.2 s after landing), times
**freshness** (x1.5 fresh, x1 used, x0.5 stale, x0 dull), times 1.5 on bosses.

- Freshness goes 0-10 per weapon version: -0.7 per attack, +0.5 to weapons in other slots, +0.1 per second put away.
- Getting hit drops you one whole rank.

| Rank | Points to fill | Drains per second | Hard damage opens |
|---|---|---|---|
| Destructive, Chaotic, Brutal, Anarchic | 200, 300, 400, 500 | 15 to 30 | 15/s |
| Supreme | 700 | 45 | 40/s |
| SSadistic | 850 | 60 | 50/s |
| SSShitstorm | 1000 | 90 | 60/s |
| ULTRAKILL | 1500 | 120 | at once |

What pays, as a scale (full list on the wiki: over 100 named moves):

| Points | Moves |
|---|---|
| 20-50 | Juggle, fire kill, plain kill 30/45, explosion kill 45, double kill 25, triple 50, airshot 50 |
| 50 | **Quickdraw** (hit within half a second after switching to it), **Arsenal** (kill with two or more weapons) |
| 60-100 | Limb hit, ground slam, headshot 80, projectile boost 90, parry 100, interruption 100, multikill 100, pit or crusher kills 80 |
| 100-200 | Big kill 100, coin shots 50 + 15 per coin, friendly fire 200, air slam 160, big headshot 150 |
| 240-500 | Full-speed hammer kill 240, making an enemy enrage 250, riding its own rocket into it 300, sending a hitscan shot back 400, parrying a giant boss punch 500 |

- The big numbers go to **using the enemy's own attack** and to **two-step moves**, not to aim.
- Two bonuses are only about switching: Quickdraw and Arsenal.
- The names are jokes (Fistful of Dollar, Landyours, Scrindonguloded).

## 5. Camera and feel
- Field of view 105 (45-160). Very slight tilt the way you move; a switch turns it off.
- Screen shake 0-200% (200% is labelled "Juice").
- **Hitstop:** freeze on parries, on the hammer (0.2 s fast, 0.5 s at full speed), on each enemy the railcannon
  passes through. **You can turn the camera and act during it**, so it's thinking time as well as impact.
- The white parry flash can be switched off; the freeze stays.
- Holding the weapon wheel slows time.
- Not stated: gravity, jump speed, air steering, recoil.

## 6. HUD and settings
- Health, stamina, weapon and arm in one angled box beside the gun, plus **health and stamina rings round the
  crosshair** that fade 1 s after changing. You never look away from the fight.
- The style meter lists each bonus by name, the movement multiplier and a freshness bar.
- **Variants are colours** (blue, green, red) everywhere: gun, icon, shop.
- Optional speedometer. HUD sway can be switched off. Every HUD colour can be changed.
- Scroll = next gun or next version; same key again = next version; wheel on hold.
- Controller buttons can't be rebound in the game.
- **Assists:** auto aim (0-100), enemy outlines (from 1 m to always). "Major" ones (game speed 50-100%, damage taken
  0-100%, endless stamina, no hard damage, no freshness) mark the rank blue instead of blocking it.

## 7. Looks
- Low-poly with strong coloured light. The retro effects (downscaling, vertex and texture warping) are **off by
  default**: the base look is clean, the crunch is the player's choice.
- Blood stays: up to 100,000 stains, so a room shows the fight you had.
- Readability beats mood wherever they clash; a list of their fixes is in [levels.md](levels.md), section 6.3.

## 8. Ours beside theirs
Our file numbers (your own Lab settings now: jump 12 and no double jump).

| | ULTRAKILL | Ours |
|---|---|---|
| Slide against walking | x1.45, as long as you hold it | +5 m/s on 9.5 = about x1.5, then it slows down |
| Dash against walking | x3 | 26 m/s = x2.7, 0.13 s |
| Dashes | 3, ~1.4 s each | 2, 1.2 s each |
| Slam against walking | x6 | 38 m/s = x4 |
| Hook against walking | x3.6 | up to 32 m/s = x3.4 |
| Wall | 3 wall jumps, cling | wall run 1.4 s, wall jump |
| Parry heals | everything, plus all stamina | 10, times your rank (up to x2.5) |
| Healing by fighting | any hit close up, at any time | rally: wins back only what a hit just took, from any distance |
| Style rank gives | hard damage opens faster | heals x1 to x2.5 |
| Freshness | per weapon version | per weapon action and per move (finer than theirs) |
| Getting hit | always one rank | by how hard the hit was (a quarter of your health = one rank) |
| Air and slide bonus | x3 | air x1.5, wall and rope x1.75, slide x1.25 |
| Field of view | 105 | 95, up to +15 with speed |
| Ammo | no reloads, barely any ammo | magazines; a gun put away empty reloads by itself |
