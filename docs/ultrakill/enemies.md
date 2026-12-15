# ULTRAKILL enemies and bosses: design digest

Source: the ULTRAKILL wiki (ultrakill.wiki.gg), read 2026-12-15. No network, nothing filled in from memory.

**How to read the numbers**
- Damage is to the player, who has **100 HP**. Enemy HP is on a separate, much smaller scale.
- Distances are Unity units (u). For scale, the player walks 16.5 u/s, slides 24, dashes 49.5, slams down at 100, and is pulled by the hook (Whiplash) at 60.
- "Not stated" = the wiki pages supplied do not say. "Inference" = my reading, not a wiki fact.
- Numbers are for Standard difficulty unless marked.

**Known hole:** each enemy page and `Difficulties.txt` pull their exact per-enemy difficulty lists from a data page (`Module:Enemy/Data`) that could not be read (the wiki blocked it). Section 7 is rebuilt from the general rules, the roster page, the enemy pages and the changelogs, so it is incomplete.

**Contents:** 1 Basics · 2 Normal enemies · 3 Enemies that change who you shoot first · 4 Enrage · 5 Parry tells · 6 Bosses · 7 Difficulty · 8 Encounters · 9 Contradictions · 10 Patterns

## 1. Basics that every enemy plugs into
**Weight class** decides what the hook and knockback do.

| Class | Knockback | Hook | Extra |
|---|---|---|---|
| Light | Yes | Enemy is pulled to you | |
| Medium | Yes | You are pulled to it | |
| Heavy | No | You are pulled to it | |
| Superheavy | No | You are pulled to it | You cannot dash or slide through it |

**Shared damage rules**
- Standard Revolver and punched coins: 2x on heads, 1.5x on limbs. Piercer charged shot: 2.5x / 1.75x. The Alternate Revolver gets no location bonus.
- Filth, Stray, Schism and Soldier take 1.5x from everything except burning while **off the ground**.
- Flammable enemies on fire take 1.5x from everything except explosions and the burn itself. Gasoline can ignite anything, but gives no 1.5x to enemies that are not naturally flammable.
- Being launched cancels the attack of Stray, Schism and Soldier, **but also empties their cooldown**, so they can fire again at once after landing.
- Fall kills: the four light husks die on landing at 50 u/s; most other knockable enemies at 60 u/s.

**Healing is the reason enemies matter**
- Damage at close range heals you. A parry heals fully (up to the Hard Damage limit) and refills stamina.
- Hard Damage (Standard and up): 35% of each hit temporarily lowers max HP. After a delay it drains at 15 per second, faster at high style ranks.

**Idol rank** (the "rank" column below) is a hidden number per enemy that says how much an Idol or Stalker wants to support it: 0 is fodder, 6 is the biggest.

## 2. Normal enemies
**Parry column:** M = punch the enemy during the attack; P = punch the projectile; none = cannot be parried.
### 2a. Main table
| Enemy | HP | Weight | Rank | Role in a room | Attacks (damage) | Tell | Parry | Weak points and counters | Resists |
|---|---|---|---|---|---|---|---|---|---|
| **Filth** | 0.5 | Light | 0 | Swarm runner, body pressure, also food for healing | Lunging bite 30; leaping bite 30 (Brutal+, at airborne players) | Readies the lunge while staring at you, then goes at 40 u/s. Timing not stated | Bite: M. Leap: see section 9; any damage cancels it | Head, limbs, airborne 1.5x, fire, magnet nails 2x, shotgun parry 2x. If you are above it, it just follows you on the ground | Explosions 50% (still die to any) |
| **Stray** | 1.5 | Light | 0 | Basic ranged, keeps 15-30 u away, retreats if approached | One orb 25 at 65 u/s | Raises right hand and charges an orb overhead. First shot 1-2 s after seeing you, then every 1-2.5 s | M during the throw (not the charge); P | Any hitscan on the charging orb = instant kill plus explosion. Head, limbs, airborne, fire | None |
| **Schism** | 5 | Light | 1 | Wide-area ranged denial, toughest fodder | 6 linked orbs 35 each, at 65 u/s, in a random vertical or horizontal line; the link between them also hurts | Raises right arm, charges. Same 1-2 s and 1-2.5 s timing | M while firing (kills it); P (advised against, erratic aim) | Hitscan on the charging orb kills. Head sits on its **right shoulder**, often hidden behind the arm. Launch it: helpless in the air | Fire 50% |
| **Soldier** | 2.5 | Light | 1 | Upgraded Stray, anti-explosive, anti-approach | 4 orbs 25 each in a 5 degree cone; kick 40 under 3 u | "Pumps" its right arm. Orb held at the chest, easier to hit than a Stray's. Same timing | M while firing; kick M; P | Hitscan on the orb kills. Head, limbs, fire. Launch it: cannot block in the air | Blocks normal explosions on the ground: takes 25% on Standard/Violent, **0% on Brutal** |
| **Streetcleaner** | 4.5 | Light | 2 | Fast rusher that forbids standing near it; punishes projectiles | Flamethrower 20 **per tick** for about 1 s | **Blue flash** | None | Back canister hit by hitscan = instant kill. Instantly dies if wet. Hook plus heavy punch. Dodges into pits | Explosions 50%; slaps rockets and cores away (not from behind or point blank); side dodge vs projectiles, 3 s cooldown |
| **Drone** | 2 | Light, flying | 1 | Small air swarm, makes you look up | 3 orbs in a row, 25 each; death dive 35 | Light turns **red** for a moment. Dive: it spins. Chirps when it cannot see you, which gives away its place | M while charging (kills it); P; dive can be parried and aimed | Heavy punch (kills), coins, explosions. Hooked drones cannot dash. Idle without line of sight | Feedbacker parry 60% |
| **Malicious Face** | 15 (boss 25) | Superheavy | 3 | Slow floating turret | 6 orbs 25 each; charged beam, explosion 50 | Beam: sound plus **yellow flash** when charged. Orb volley has **no** tell | Beam: M, it blows itself up. Orbs: P | Nails 1.5x, slam 2x, point-blank shotgun. Its own beam sent back by a coin kills it. Falling corpse crushes what is below | **Explosions 0%**, they bounce off, until soaked in gasoline |
| **Cerberus** | 22 (boss 80) | Heavy | 3 | Mid-size brute, comes in 2-3 | Thrown orb 20 (explodes); dash 25; stomp shockwave 25 | Wind-up motion; **no flash on the orb**. Snaps its facing just before the dash to predict you. Blue flash before the second dash (changelog) | Orb P (hard, fast); dash and stomp none | Cannonball 2x, rocket 1.5x, head, limbs. Keep distance: it can only throw | None. Enrages when another Cerberus dies |
| **Swordsmachine** | 30 (boss 125) | Heavy | 3 | Duelist, harasses far and air targets | Shotgun 12 x 25 (only above 50% HP); running swing 40; 3-hit combo 25 each; sword throw 30; spinning throw 30 (last two below 50%) | Yellow parry flashes; sword brandished to the side (combo) or pulled under the shoulder (throw) | All M or P. Throw parried back: 20 damage and longer stun | Shotgun 1.5x, head, limbs. At 50% it kneels and loses its gun. Parry = stun | Not stated |
| **Mannequin** | 6 | Medium | 2 | Very fast crawler on walls and ceilings, hard to spot | Homing orb 30; two-swing dash combo 30 + 30 | Charges the orb (can be interrupted). Sound or pose not stated | Both swings M (kills it); orb P | Punch it in mid-air = instant kill. Hitting it on a wall drops and briefly stuns it. Stay on the ground to make it come to you | Explosions 50% |
| **Mindflayer** | 30 | Heavy, flying | 5 | Disruptor: "prioritize before anything else" | Tendril swipe 30; sweeping beam 35; 5 homing orbs 30 each; death blast 50 | Arms rise slowly, then push (orbs). Floats still, charges cyan beam with a **blue** warning flash | Swipe M (does not interrupt it); orbs P; beam none | Explosion on the orbs as it summons them bounces them into it (not on Brutal). Screwdriver drill stops its teleport | Teleports away every time it has taken more than 6 damage |
| **Sentry** | 12 | Medium | 3 | Sniper at the arena edge | Hitscan shot 50; kick 40 | Digs legs in, **blinking pink laser** on you, beeps that speed up. Kick: eye flashes **blue** | Shot: M just before firing. Kick none | See section 3 | None |
| **Gutterman** | 25 | Superheavy | 4 | Suppressing fire that gets more accurate over time | Minigun 10 per bullet; shield bash 35; unshielded backhand 25 | Gun revs up first. Rears back before the bash | Bash none; backhand M | See section 3. Head, limbs, shield break | Takes about 66% damage while shielded; shield blocks shots and the hook |
| **Guttertank** | 23 | Heavy | 4 | Leads your movement, mines the floor, anti-melee | Rocket 35; punch 35; landmine 35 | Garbled radio chatter on punch, mine and death. Rocket tell not stated | Punch none, but **if it misses it slips and becomes parriable**. Mine P once armed | Ride its own rocket into it = instant kill. Dash just before the punch. Missed rockets hang in the air near you, then explode | None stated |
| **Stalker** | 3.5 | Medium | 4 | Support: makes others useless for healing | Sand blast: 10 Hard Damage | Canister green, yellow blink at 3 s, solid yellow at 5 s; attack = red blink and harsh beep, 2 s | None | Section 3 | Hook deals it no damage |
| **Virtue** | 10 | Medium, flying | 3 | Zone denial that ignores cover | Light pillar 30 | Section 3 | M at the pink glow (does not cancel) | Section 3 | Feedbacker parry 60% |
| **Providence** | 16 | Medium, flying | 3 | Fast flyer whose attacks cannot be dashed through | Magenta cross orb 20; folding cross 20 | Two quick dashes before each attack; spinning sigil plus chanting voice (folding cross). Cross orb charge has no tell | Orb P; both casts M | Cannonball 10x, nails / rockets / alt shotgun 2x, revolver, railcannon and electric 1.5x | Dodges the hook while idle (and laughs) |
| **Idol** | 999 | Superheavy | -1 | Support: makes one enemy invincible | None | White beam to its target, through walls | n/a | Any melee kills it. Section 3 | Immune to everything ranged |
| **Deathcatcher** | 999 | Superheavy | -1 | Support: brings the dead back | None | Pulse every 11 s | n/a | Any melee kills it. Section 3 | Immune to everything ranged |
### 2b. Elite enemies that also appear as normal ones
| Enemy | HP | Weight | Rank | Role | Attacks (damage) | Tell | Parry | Counters | Resists |
|---|---|---|---|---|---|---|---|---|---|
| **Hideous Mass** | 60 (boss 175) | Superheavy | 6 | Stationary artillery | 2 homing mortars 60 (40 at half radius); ground slam 40; clap 20 (40 between the arms); tail harpoon 25 that cripples movement | Pose says which set it can use (upright or lowered) | Mortars P; harpoon P (30 damage back, two kill a common one) | Belly and tail **3x**. Stand on it and it stays lowered, no mortars. Remove harpoon: 2 light punches, 1 heavy, or 6 damage to the tail | Shell blocks shots and reflects them |
| **Insurrectionist** | 75 (boss 110) | Superheavy | 6 | Huge, slow, room-wide reach | Flail swings, stab, air stab 30 each plus explosion; stomp 30; jump shockwave 25 | Different windup pose per swing. **8-point yellow flash.** Attack speed varies | Every flail attack (P): 22 damage and stun | Fire 2x, plus 1.5x from all else while burning. Cannonball, Malicious Railcannon or a falling corpse stuns it 0.85 s on the ground, 4 s in the air | Flail itself takes 0%, immune to friendly fire |
| **Ferryman** | 30 (boss 90) | Heavy | 5 | Fast duelist that reads your movement | Seven melee moves 25 each; lightning 35 | Brief stand-still before combos. Lightning: oar glows blue, pillar of light on you, a few seconds | Mixed: see section 6 | Stay on the ground: its uppercut answers jumps. Parry calls lightning on it, 3.5 to enemies nearby. Coin can return the lightning (10 damage) | Friendly fire 0% |
| **Power** | 40 | Medium, flying | 6 | Trainee Gabriel, fights in turns | Spear 20 then 35; rapier 3 x 20; greatsword 3 x 30; glaive 20, 20, 35; glaive throw 35 | **Shouts the weapon's name** before each combo | Last hit of rapier and greatsword, second glaive hit (M); thrown spear and glaive (P) | Parry launches and stuns it; juggle it. Every combo has at least one hit that misses a sliding player. Nails 1.25x | 0.75x damage taken while juggled |
| **Mirror Reaper** | 70 (boss 120) | Heavy | 2 | Relentless melee, denies air and distance | Phantom hand 20 plus equal Hard Damage; 3 acid orbs 30 direct, cloud 15 per tick; slashes 30 each | Plants its scythe (hands); scythe crossed over body (frenzy) | Hands only (P) | Slide under slashes; **stand still** for the 7-hit frenzy. Hands can be shot for a full heal | Nails, saws and slam 50%, fire 33% |
| **Puppet** (7-3) | 5 (2.5 effective) | Heavy | 0 | Slow tutorial body | Swipe 10 | Not stated | None | Takes 2x from everything; dies if sanded | None |
### 2c. Movement and timing numbers the wiki gives
| Enemy | Top speed (u/s) | Acceleration | Other |
|---|---|---|---|
| Filth | 20 | 30 | Bites within 3 u of the player; leap aims where you will be in 0.5 s |
| Stray | 10 | 30 | Wants 15-30 u (60 when ready to fire) |
| Schism | 10 | 30 | Moves to a random point within 10 u after each attack |
| Soldier | 15 | 480 | Same reposition rule as Schism |
| Stalker | 6 | 64 | Blast starts within 8 u of its target |
| Insurrectionist | 10 | 666 | Stomps if you are under 8 u; jumps at you if over 100 u |
| Ferryman | 32 | 1000 | Turn speed 36000 degrees/s |
| Malicious Face | Not stated | | No beam if you are 50 u or farther |

- Walking speed is 16.5, so a Filth outruns a walking player but not a sliding one (24).
- Standard enemy orb speed is 65 u/s.
- Enemy orbs hurt other enemies (2.5 damage), as do most enemy explosions. Sending attacks back is a core damage source.

## 3. Enemies that change who you shoot first
### Idol (invincibility for one)
- **Does:** stands still and "blesses" exactly one enemy. That enemy takes no damage from you at all, cannot be hooked, cannot heal you through damage. Knockback still works.
- **Reads as:** bluish-white aura on the target, a white beam to the Idol that **shows through walls**, a vertical light shaft over the Idol, blue boss bar if the target has one.
- **Picks by rank, not by distance:**
  - Highest rank wins. Ranks 0, 1 and 2 count as equal; ties go to the one that spawned closest to you.
  - If a higher-ranked enemy appears, the blessing moves to it.
  - From Violent up it no longer swaps between targets of equal rank (changelog).
  - Level designers can override the target.
- **Cannot bless:** other Idols, Deathcatchers and the rank -1 bosses.
- **Beat it:**
  - Any melee: either punch, the heavy punch's shockwave, alternate shotgun primary, or a ground slam. One hit.
  - Or kill the blessed enemy with the environment: pits, crushers, or a falling Malicious Face corpse. The Idol then picks a new target.
  - Parrying the blessed enemy is allowed (listed as a hint in the bestiary, per the changelog).
- **Reward:** +90 HP, and the blast throws you away from it, so breaking it is also a heal and a movement event.
- **Radiant Idol:** when destroyed, its target becomes radiant (stronger). Breaking it has a price.
### Stalker (takes your food away)
- **Does:** runs at the closest, highest-ranked non-flying ally and covers enemies around it in sand. Sanded enemies do not bleed, so shooting them **heals nothing**.
- **Timing:** must arm first: green, blinking yellow after 3 s, solid yellow at 5 s. Then, within 8 u of its target, 2 s of red blinking and beeping, then the blast. It dies in the blast (on Brutal it survives and starts again).
- **Blast size:** 150% if it goes off by itself, 100% if you kill it. Each magnet stuck to it shrinks that (first one by 25%, each further one by 12.5%). So killing it next to its friends still sands them, just less. Little vertical reach.
- **Beat it:** 3.5 HP, revolver 1.5x, slam 2x. Launch it away from the others first, then kill it. The hook does not damage it, so it is a safe way to reach it.
- **Counter to the effect:** parries still heal from sanded enemies.
- **With no allies left** it comes for you instead.
- **Nice wrinkle:** Swordsmachines look for Stalkers and kill them on purpose to get sanded.
### Deathcatcher (undoes your kills)
- **Does:** a stationary pulse every **11 s** copies every dead enemy in the arena as a "puppet".
- **Puppets:** take 2x damage, move 25% slower, give no style points (except for parries) and do not count as kills.
- The timer keeps running with nobody dead, so the first kill after a pause can come back at once.
- Two Deathcatchers each make their own copy of every kill, so numbers can exceed the original wave.
- **Cannot copy:** Idols (in Cyber Grind), other Deathcatchers, most enemies with a health bar, several bosses.
- **Beat it:** melee only, as with the Idol; same +90 HP and knockback. Killing it kills **all its puppets**.
- **Pacing lock in campaign:** it usually sits in a glass cage that opens only when everything else is dead. In Cyber Grind it wakes after 33% of the wave is dead and its cage opens at 75%.
### Virtue (attacks through cover)
- **Does:** attacks at regular intervals **whether or not it can see you**. Windup sound and pink glow, then a spinning circle follows you for about 3 s, stops for a brief moment, then a light pillar (30) lands there and stays about 2 s. It can hit you only once.
- **Several at once take turns:** one waits until another has finished casting.
- **Enrage on a clock:** after 5 attacks (3 on Violent+), the circle turns red and predicts your position. That makes it a target you may delay but not ignore. If more than two are active, they do not enrage.
- **Beat it:** 10 HP. Railcannon kills outright (electric 1.5x). Hook to it and shoot it point blank. Keep sliding to outrun the pillar; when it is enraged, dash the other way at the last moment.
- **Bonus:** its falling corpse can be punched as a cannonball (and that parry heals you fully).
### Sentry (a timed question)
- **Does:** keeps medium distance, digs in, then fires one **perfectly accurate** 50-damage shot. On Brutal a second follows immediately.
- **Window length:** "a short amount of time"; not stated.
- **Interrupts:** revolver to the **antenna**, heavy punch, ground-slam shockwave, Electric or Malicious Railcannon, cannonball, alternate shotgun, any enemy's shockwave, or a parry just before it fires.
- **Other answers:** break line of sight; stand behind other enemies (three fodder, or one with over 10 HP, absorb the whole shot); reflect it with a coin.
- **The wiki's own note:** how dangerous it is depends mostly on the arena. Open space = lethal; pillars = minor.
### Gutterman (gets worse the longer you wait)
- **Does:** constant hitscan fire whose **tracking improves over time**. Tracking resets only if you break line of sight until it stops shooting, or parry its unshielded backhand.
- **Shield:** breaks to the heavy punch or its shockwave, the alternate shotgun, a punched Mindflayer corpse or a parried landmine. Breaking stuns it 3 s, removes the damage reduction and makes its melee parriable, **but** its aim then tracks faster, and on Brutal it enrages.
- Its bullets also blow up your own rockets and grenades in the air.
- Its corpse falls forward and kills non-flying enemies under it.
### Mindflayer (punishes sustained fire)
- Leaves after every 6 damage it takes, so small hits just push it around; burst damage (railcannon, coins) is the answer.
- On Violent+ it enrages at 50% HP and teleports much more often.
- Its 50-damage death explosion counts as yours, and a heavy punch throws the dying body at others.
### Guttertank (closes your habits)
- Predicts your movement both with rockets and with its punch, so a straight rush is what it wants.
- Leaves mines most often while it **cannot** see you, so hiding makes the floor worse. Mines stay after it dies (not in Cyber Grind).
### Providence (beats the dash)
- Its magenta attacks ignore dash invincibility. You must move through gaps, or parry.
- Several take turns, with a cooldown separate from Virtues' (changelog), so a mixed pair overlaps.
- Dies into a pink hook point: hook it for a full heal, Hard Damage cleared, and a 10-damage blast. Killing it places a health pickup in the arena.
- Loses you without line of sight and goes idle.
### Others the wiki calls "high priority"
Mindflayer, Insurrectionist, Hideous Mass, Virtue in groups, Sentry in open rooms, and a Swordsmachine that has lost its gun (more dangerous than one that still has it).

## 4. Enrage
General look: bright red body, yellow accents, pulsing orange glow, red aura. You earn a style bonus for causing it. Enraged ground enemies stop avoiding ledges, so they can be baited into pits.

| Enemy | Difficulty | Trigger | What changes | Ends? |
|---|---|---|---|---|
| Swordsmachine | All | Its sword attack is parried | Faster, rushes you; loses ranged attacks (on Brutal only the spinning throw). Melee parries no longer stun it | Yes; parrying again extends it |
| V2 (both fights) | All | You stay far away too long (bar under its health bar). Second fight: also a heavy punch | Faster than you, pure chase, no cooldown on charged shot, no coins | Yes, after you stay close for a while |
| Cerberus | All | Another Cerberus dies | Faster, dashes off ledges | Not stated to end |
| Hideous Mass | All | 20% HP as boss, 33% otherwise | Flips on its back: weak points exposed, constant mortars | No |
| Gabriel 1 | All | Phase 2 at 50% | Extra spear hit, rethrows sword, teleports before finishers | No |
| Gabriel 2 | All | Starts enraged | Reckless, fewer teleports; **loses** it in phase 2 | At 50% HP |
| Geryon | All | Phase 2 at 50% | Faster, one more attack before overheating | No |
| Virtue | Standard+ | 5 beams fired (3 on Violent+) | Beams predict you | No |
| Power | Standard+ | Lands after being stunned by a parry | Faster combos, no taunts, only melee parries stun, does not give up its turn | No |
| Mindflayer | Violent+ | 50% HP | Teleports and attacks more | Not stated |
| Malicious Face | Violent+ | 50% HP | Two beams in a row; parry no longer cancels them | Not stated |
| Gutterman | Brutal+ | Shield broken or parried | Better aim, melee unparriable | After 10 s |

Not enraged: puppets of Virtue and Cerberus; blessed Virtues (exception in section 9).

Five trigger families: **low health** (Mass, Mindflayer, Face), **your success** (Swordsmachine, Power, Gutterman), **your passivity** (V2, Virtue), **a friend's death** (Cerberus), and **phase script** (Gabriel, Geryon).

## 5. Parry tells
- **Yellow flash** = this can be parried. **Blue flash** = it cannot.
- **4-point star** = melee. **8-point star** = ranged.
- Each also has its own sound cue. A level tip says the sounds are meant to let you track enemies off screen.
- **Exceptions:** V2's revolver burst shows the melee star though it is ranged. Malicious Face's orb volley and Cerberus's orb show nothing.
- Blue is taught in 1-2, when the Streetcleaner arrives; its flash was originally yellow and was changed because the attack is unparriable (changelog).
- **Magenta** is a third code: attacks that ignore the dash (Providence, Geryon). The wiki describes this per attack.

**Three kinds of punish**
1. Melee parry: hit the enemy during its attack. Also works with a point-blank shotgun.
2. Projectile parry: only the Feedbacker (default fist). Sends it back faster, stronger and explosive.
3. Interruption: shoot a charging orb on a Stray, Schism or Soldier: instant kill.

**What a parry gives:** short freeze, white flash, full heal up to the Hard Damage limit, full stamina.

**Parry does not always stop the attack:** Mindflayer swipe, Virtue, Gabriel's combos, the Primes' second phase on higher difficulties.

Exact parry window lengths: not stated.

## 6. Bosses
### Early bosses that later become normal enemies
| Boss | HP | Structure | What it tests |
|---|---|---|---|
| Malicious Face (0-1) | 25 | One phase | Reading a charged beam, sidestepping volleys |
| Swordsmachine (0-2, 0-3) | 125 (50 + 75) | Phase 2: loses gun, gains sword throws | Parrying |
| Cerberus pair (0-5) | 80 and 40 | Second wakes when the first reaches 50% | Splitting attention; the first death enrages the other |
| Hideous Mass (1-3) | 175 (140 + 35) | Last 20% flipped over | Weak points behind armour, jumping shockwaves |
| Agony and Tundra (1-3 secret) | 50 each | Red: always enraged. Blue: ranged, never enraged | Neither stays dead unless both are at 0 together; one left alive revives the other partly |
| Insurrectionist (4-2) | 110 | One phase | Finding its weakness (fire), distance |

The "kill both together" rule is reused for Angry/Rude (Insurrectionists, 75 each) and Agonis/Rudraksha (Ferrymen, 50 each; one is visible only in a mirror).
### V2 (1-4: 40 HP; 4-4: 80 HP), medium weight
**Idea:** a copy of you, with your moves and guns. **Tests:** aim on a fast target, stamina, staying close.
- **Wing colour shows its mood** (with its own sound): gold = runs one way until it hits something; blue = circles and closes in; red = rushes; green = backs off and shoots much less. Green is triggered by you staying close too long, but **not if you are under 33 HP**.
- **Patience bar** under its health: fills while you keep away, then enrage.
- Revolver burst 3 x 10 (P, very hard).
- Charged shot 30 (P).
- Shotgun 12 x 25, close range (P).
- Grenade 35 (not parriable, can be shot).
- Second fight adds: coin throw 15/22/30 (shoot the coins in the red flash to return it), nails 8 each, overheat burst 8 each (both none; a magnet swallows them).
- Every attack can be dashed through. Revolvers do 60%.
- Second fight, phase 2: a chase down a pyramid with both of you sliding.
- **Hidden help:** slower when you are hurt or close on Standard and below (section 7).
### Corpse of King Minos (2-4), superheavy
**Arm:** 65 HP in three phases (16.25 / 22.75 / 26).
- Slams a wall or the floor: shockwave 35.
- Rhythm: 2 attacks, then 5 s rest. Each phase: 25% faster, rest 1 s shorter, one more attack in the string.

**Body:** 160 HP (80 + 80). **Tests:** parrying something huge, while something slow follows you.
- Punches, palm, slam 45 each (M). Parries do 5x, shotgun parries 6.5x. Cooldown 2 s, then 3 s in phase 2.
- Black hole: follows at 8 u/s; contact leaves you at 99 Hard Damage (or kills under 10 HP). New one 5 s after the last.
- Phase 2: eye parasites fire 9 orbs (25) or a homing orb, every 2-4 s.
### Gabriel, Judge of Hell (3-2), 100 HP, flying
**Tests:** patience. He punishes constant aggression and gives regular openings.
- **Loop:** two combos (three on Violent+), then a **taunt** = your window. A changelog gives taunt length on Violent as 3 s (older data).
- Spear: dives from above 25, then throw 35 (P). A slide dodges the dive.
- Rapier: 15, 15, 25 (none), close range only.
- Greatsword: 35, 35 (none), thrown 35 (P).
- Twin axes 30 (P), slight homing.
- Spiral swords: shield of 8, 35 each, about 5 s. Violent+ only, at phase 2 and every second taunt.
- **At 50%:** thrown into the air and helpless; juggle him for as long as you can (he takes half damage). Ends on landing or enough damage.
### Gabriel, Apostate of Hate (6-2), 100 HP
**Tests:** parrying under pressure. Each combo can kill from full health.
- Light: 20 x 4, finisher 35 (M).
- Medium: 30, 30, 35, finisher 35 (M).
- Heavy: 35 (M), 45 (M), thrown swords 35 (P).
- Sword throw 35 (P), no limit between taunts.
- Reversed arc: phase 1 is furious and readable, phase 2 calm and teleporting.
### Ferryman (5-2), 90 HP (45 + 45)
**Tests:** staying grounded and spending stamina only when needed.
- Picks moves from **what you do**: flee = lunge (M) or spinning leap (none); approach = backstep swing (M); jump = uppercut (none); out of reach = tracking lightning 35.
- Kick combo and oar combo: first hit blue, second yellow. One flash of each in one move.
- Oar slam 25 or 35 explosion (M).
- Both phases open with an Idol you must break; during the change he stays on the roof calling lightning.
### Leviathan (5-4), 240 HP
**Tests:** shrinking ground, two threats from two sides. Thresholds in section 9.
- First: head or tail, one at a time. From 25% lost: both. At 50%: the arena is destroyed and its slowly turning body becomes the floor.
- Lunge 35 (M, stops it), after a deep growl.
- Barrage: 80 orbs in a spiral, 25 each (P). Every 10th breaks the pattern to aim at you. Then it looks down and exposes its heart.
- Laser sweep 35 (none), last phase; starts slow and speeds up, three turns.
- Tail 35 (none): **direction tells height**. Left to right = high, right to left = low.
- Weak point: heart, 3x.
### Minotaur (7-1), 80 HP per fight (see section 9)
**Tests:** first keeping footing on moving trams, then baiting.
- Trams: swings 25, smash that removes a tram, acid puddle. Replacement trams bring one Stray: a **health delivery**.
- Arena: four swings 25 each; hammer plant 25 then explosions 35 + 35; acid floor and acid cloud 15 per tick for 10 s.
- **Every fourth attack is the charge** (50). Parry it, or slam on its back: 30 damage and a long stun. Let it hit a wall: 6 damage and a short stun.
- Covers the head weak point with a hand when not attacking, so it is open only while it is dangerous.
### Earthmover (7-4)
- **Defence system:** 7 parts with 15 HP each, woken in order: rockets (35), mortars (60), homing towers (30). The main laser (15) follows you and is shielded until the rest are gone.
- **Brain:** 100 HP. Rotating laser grid 20 that **cannot be dashed through** (gaps only). Giant slow homing orb from 50% HP (P). A timer bar; if you take too long, **two Idols appear** and shield it. Their canisters also block the lasers, giving you cover to heal.
- Afterwards an escape countdown: 100 / 80 / 70 / 60 / 50 s by difficulty.
### Mirror Reaper (8-2), 120 HP (70 + 50)
**Tests:** staying close and grounded. Far or airborne = acid orbs; no path to you = it portals next to you.
- Double slash 30 x 2, triple 30 x 3, frenzy 30 x 7 (all none).
- Phase 2: **visible only in mirrors.** Reappears out of sight.
### Geryon (8-4), 180 HP, flying, fought in free fall
**Tests:** bullet-pattern reading with three height levels.
- **Heat bar:** 5 attacks (6 in phase 2), then it overheats and is stunned: your close-range and healing window. Ends with a harmless blast that pushes you away.
- Close-range explosion 20: runs on its own beside other attacks, and **counts toward overheating**, so baiting it shortens the fight.
- Blue beams 30 in bursts of 1, 2, 3 (Brutal 3, 4, 5); orange beams 30 at 5 marked spots; magenta shockwaves 25 at three heights; magenta cross volley 20 x 8 (P).
- Three Providences before the fight leave heal points you can save.
### Flesh Prison (P-1), 100 HP
**Tests:** target priority as a whole boss. Stationary.
- **Ring colour = next attack:** cyan = spiral of 50 homing orbs, 30 each (75 in phase 2); white = 2 light pillars 30 (3 in phase 2); purple = black hole.
- Spawns 10 small eyes (1 HP, beam 15), 12 below 50%. On Violent+ some are mini Malicious Faces (2 HP, explosion 50).
- **Heal timer bar:** when it ends, it turns green, becomes very resistant and eats every living eye for **+10 HP each**. Can return to full.
- The timer shortens as you damage it. Damage is multiplied by 1.5 with 9+ eyes alive, but divided by 2.5 (5-8), 5 (1-4) or 7.5 (none). So ignoring the eyes brings the heal sooner and makes it bigger.
### Flesh Panopticon (P-2), 300 HP there (150 in sandbox)
- Same shape: yellow ring = 16 mortars 60 (25 in phase 2); white = one vertical and one horizontal beam; purple = black hole.
- Five eyes with 5 HP do no damage, but while any lives your lost health **cannot be healed**.
- In the campaign it dies at its first heal attempt, so it is really a survival test.
### Minos Prime (P-1), 130 HP, and Sisyphus Prime (P-2), 200 HP
**Shared stamina system**
- Attacks cost 0 to 3 stamina. At zero he **cannot attack for 2 s**: your window.
- Pool: 6 in phase 1. Phase 2 (50%): 12 for Minos, 10 for Sisyphus, with shorter gaps.
- A parry heals and refills you, but **gives him 5 stamina back**, so it also lengthens his string.
- Every big attack has its own **shouted line**, which is the tell.

| Minos | Cost | Damage | Parry |
|---|---|---|---|
| "Judgement!" dropkick | 2 | 50 explosion | M, cancels it in phase 1; none in phase 2 on Violent+ |
| "Thy end is now!" 4 punches | 2 | 30 each | Last hit (not in phase 2 on Violent+); then his fist is stuck 1 s |
| "Prepare thyself!" 2 kicks, then snake | 3 | 30 each | Snake only (P) |
| "Die!" diving kick | 1 | 30, shockwave 25 | None |
| "Crush!" ground slam | 1 | 50, shockwave 25 | None |
| Uppercut / overhead | 1 each | 30 | None |
| Snake throw | 0 | 30 | P, and gives him no stamina |

- Minos tests **staying on the ground**: if you are airborne after a hit, he cancels straight into the uppercut.

| Sisyphus | Cost | Damage | Parry |
|---|---|---|---|
| "You can't escape!" combo of 4 | 3 | 30 each, shockwave 25 | Last hit |
| "Destroy!" uppercut, then explosion | 3 | 30, 23 | Second part (explosion still happens) |
| "Be gone!" clap | 1 | 30, shockwave 25 | M |
| "This will hurt." | 1 | 50 near, 33 far | M, cancels |
| Roundhouse kick | 1 | 30 | M |
| Overhead / ground slam | 1 each | 30 (slam shockwave 25) | None |
| "Nice try!" taunt | **2** | 0 | n/a, it burns his own stamina |

- Sisyphus tests **parry knowledge**: nearly everything is parriable, dashes are saved for the few that are not. First punch of the combo misses you if you **stand still**.
### Something Wicked (0-S)
- Cannot be killed; one touch is 999. Patrols, whispers when it sees you, chases until you break line of sight.
- Shooting it sends it to the farthest patrol point. Buzzing and screen static grow with closeness.
- Cannot enter low spaces. Tests fear and sound, not combat.

## 7. Difficulty settings
| | Harmless | Lenient | Standard | Violent | Brutal |
|---|---|---|---|---|---|
| Enemy move and attack speed | -50% | -25% | Base | **+25%** | **+50%** |
| Orb speed (u/s) | 32.5 | 48.75 | 65 | 87.75 | 87.75 |
| Player max HP | 200 | 100 (200 after 3 retries at one checkpoint) | 100 | 100 | 100 |
| Hard Damage | No | No | Yes, 35% | Yes, +1 s delay per hit | Yes, +1 s delay per hit |
| Stamina regen per second | 1.4 | 1.05 | 0.7 | 0.7 | 0.7 |
| Hazard damage | 1/5 | 1/2 | Full | Full | Full |
| Enemy HP | Base | Base | Base | Base | **Only those with a health bar: +50%** (most) |

- **Damage of normal attacks is not listed as changing** (but the per-enemy lists are missing). The in-game text for Harmless says damage stays high and attacks are just slow. Listed exceptions: Mirror Reaper hands 5/10/20 and gas 3/7/15, Minotaur acid 3/7/15.
- Harmless also removes some enemy attacks (the wiki does not say which here). A sixth setting, UKMD, is unreleased.

**New behaviour on Violent+**
- Enrage unlocked for Malicious Face and Mindflayer; Virtue enrages after 3 beams.
- Gabriel and Power: three combos between taunts instead of two. Gabriel gets his sword shield.
- Power's greatsword also throws linked orbs.
- Minos Prime: from 50% HP, no attack cooldown and his melee strikes cannot be parried (roster). Sisyphus loses his cooldown but stays parriable.
- Black holes also in King Minos's second phase. Flesh Prison gets mini Malicious Faces and 3 pillars instead of 2.

**New behaviour on Brutal** (each change breaks a habit that worked before)
- Filth leap at airborne players.
- Stray and Soldier predict movement (changelog); Schism aims its first orb at you and the rest where you are heading.
- Soldier rolls before shooting and is fully immune to blockable explosions.
- Streetcleaner can aim 45 degrees up.
- Drone dashes and shoots far more.
- Malicious Face: 10 tight orbs instead of 6 spread ones, to catch people who strafe.
- Cerberus: two dashes, two shockwaves.
- Swordsmachine: much shorter stun, keeps ranged attacks while enraged.
- Sentry: second shot (two can kill from full).
- Gutterman enrages when its shield breaks. Guttertank no longer slips.
- Stalker survives its blast. Ferryman uses lightning at any range.
- Mindflayer immune to its own orbs.
- Gabriel's swords teleport around you and stab inward. Defence system: all parts at once.
- Virtue's attack rate was slightly **reduced** on Brutal (changelog).

**Help on lower settings:** V2 moves 10% slower if you have 33 HP or less (Violent and below), 10% slower within 10 u (Standard and below, they stack), jumps shorter, and cannot slide away at close range.

**Radiance** is a separate elite layer (encore levels, Cyber Grind): health x1.5 to x5 (Filth 5, most 1.5-2.5), speed x1.15 to x2.5, damage x1.25 to x1.5. In Cyber Grind the damage bonus is off.

## 8. How enemies are combined
### Introductions follow a set recipe
1. New enemy alone, or two of it, in a simple room.
2. The same enemy in a larger number.
3. Then mixed with fodder you already know.

Examples from the level pages:
- Virtue (4-1): 1 alone; then 2 with 6 Filth.
- Sentry (5-1): 2 alone, in a room with pillars; a prompt listing the interrupts after the fight; then 2 Sentries, 2 Soldiers, 2 Streetcleaners; then 2 Sentries, 4 Filth, 4 Stray, 1 Virtue.
- Idol (5-2): **one blessed Filth.** The weakest enemy in the game cannot be killed, so the rule is the only thing to learn.
- Stalker (4-2): shown behind a gate sanding a Malicious Face before you ever fight one; then 3 Stalkers with 2 Cerberi.
- Guttertank (7-2): 1, then 2, then 1 with 1 Gutterman.
- Deathcatcher (8-2): 10 Filth, curtain rises to reveal it, then 2 Cerberi, then 2 Swordsmachines.
### Waves are triggered by *which* enemy dies
- 5-3: killing the Virtue brings 2 Schisms; killing a Sentry brings 2 Soldiers. Your priority order decides the next wave.
- 2-3: the first Mindflayer brings 2 Soldiers at half health, 4 Drones on death.
- 1-E: a Hideous Mass gains an Idol at 60% HP and another at 35%.
### Support enemies are placed as puzzles, not just bodies
- **Caged Idol:** the glass opens only when all others are dead, so you fight around an invincible enemy (5-2).
- **Remote Idol:** P-2 keeps a blessed Mindflayer harassing you across several rooms until you reach its Idol.
- **Blessed Stalker:** P-2's chamber blesses the Stalker itself, so it can sand the whole room again and again.
- **Several Idols on one big target:** 3 on one Hideous Mass (8-3), 3 on one Virtue (8-1), each broken Idol spawning more enemies.
- **Virtues outside the arena** that cannot be reached until the rest are dead (P-2).
### Typical early rooms
- 0-1: 6 Filth and 4 Stray (runners plus shooters).
- 1-1: 4 Schism and 2 Drone. 2-3: 6 Filth, 4 Soldier, 2 Streetcleaner.
### Cyber Grind (endless mode) puts prices on enemies
| Enemy | First wave | Cost | Extra cost for each more |
|---|---|---|---|
| Filth / Stray | 0 | 1 / 2 | 0 |
| Schism / Drone | 2 / 3 | 5 / 4 | 0 |
| Soldier / Streetcleaner | 4 / 5 | 4 / 5 | 2 / 0 |
| Malicious Face / Cerberus | 6 / 7 | 13 / 16 | 5 / 2 |
| Swordsmachine | 9 | 20 | 1 |
| Hideous Mass | 10 (really 13) | 45 | 0 |
| Stalker / Virtue | 12 | 20 / 20 | **30** / 10 |
| Sentry / Mannequin | 16 / 17 | 30 / 25 | 20 / 25 |
| Idol | 18 | 30 | **50** |
| Mindflayer / Gutterman | 15 or 16 / 21 | 55 / 45 | 35 / 45 |
| Ferryman / Insurrectionist | 22 / 20 or 21 | 55 / 75 | 55 / **125** |
| Guttertank / Deathcatcher | 24 | 40 / 50 | 40 / **100** |
| Providence / Power | 26 / 30 | 30 / 100 | 30 / **175** |
| Mirror Reaper | 35 | 125 | So high that only 1 can appear |

- Budget starts at 10 and grows by 3 + (wave / 3, rounded down) per wave.
- Three drafts: common enemies every wave; "uncommon" (support and zone enemies) with caps and rest waves; "special" (elites) pushed back by uncommon waves and big demons. So support-heavy and elite-heavy waves rarely coincide.
- Hard caps: Stalker 3, Idol 5, Sentry 6, Virtue 8.
- Full heal and weapon reset between waves.
### Enemies against each other
- Some rooms in 7-3 switch on infighting until you provoke them.
- Everywhere, enemy projectiles, beams and falling corpses can hurt other enemies if you steer them.

## 9. Where the wiki contradicts itself
| Topic | Version A | Version B |
|---|---|---|
| Filth leap | Roster: parriable | Filth page: cannot be parried, cancelled by any damage |
| Gutterman shield bash | Gutterman page, roster: unparriable | Parrying page's list: parriable |
| Deathcatcher pulse | Own page: 11 s | Changelog: longer on easier settings, Brutal keeps 5 s |
| Virtue when blessed | Own page: never enrages | Status page: can on Violent+ |
| Virtue enrage count | Own page: more than five attacks | Status page: five (three on Violent+) |
| Stalker blast | Own page: 10 Hard Damage | Roster: 10 damage, with remaining health turned to Hard Damage |
| Leviathan phases | Infobox and roster: two (120 + 120) | Page text: three, changing at 25% and 50% lost |
| Minotaur HP | Infobox: 80 | Roster: 160 (probably both fights added; inference) |
| Flesh Panopticon HP | Roster: 150 | Own page: 300 in P-2, 150 sandbox |
| Mirror Reaper HP (common) | 70 | Status page table: 80 |
| Mirror Reaper acid orb | Roster: 10 x 3 | Own page: 30 direct hit |
| Earthmover giant orb | Roster: 30 | Own page: 40 |
| Guttertank head weak point | Roster: yes | Infobox: limbs only |
| Power in groups | Own page: others wait until the enraged one is killed or stunned | Status page: wording suggests the others attack meanwhile |
| Flesh Prison eye beam | Own page: unparriable | Parrying list: parriable |
| Mindflayer / Insurrectionist first wave | Own pages: 16 / 21 | Cyber Grind page: 15 / 20 |
| Sentry page vs roster | Page: kick only when not dug in | Roster: kicks if you get too close |

Also: the changelogs are history. Where one is quoted above, a later patch may have changed it.

## 10. Design patterns worth noticing
These are my observations; the facts behind them are above.

1. **Priority comes from a rule, not from damage.** Idol, Stalker and Deathcatcher deal almost nothing. Each removes something you rely on: your damage, your healing, your kills.
2. **Support enemies are easy to kill once reached.** Idol and Deathcatcher fall to one punch. The whole cost is leaving your position to walk into melee, and the +90 HP pays you back.
3. **The link is always visible.** The Idol's beam goes through walls, the Stalker has a three-colour canister and beeps. You never wonder *why* something will not die.
4. **"The longer you wait, the worse" makes priority without a label.** Virtue counts attacks, Gutterman gains accuracy, Stalker arms itself, the Prison's heal bar runs. The player sets the order.
5. **Each shooter asks a different question.** Stray: dodge a dot. Schism: dodge a line. Soldier: not with explosives. Sentry: be hidden or interrupt. Virtue: never stand still.
6. **Every strong habit has an enemy that punishes it.** Explosives: Soldier, Malicious Face. Projectiles: Streetcleaner. Dash: Providence. Hiding: Virtue, Guttertank. Jumping: Ferryman, Minos. Steady small damage: Mindflayer.
7. **Nearly every enemy has an instant-kill answer** that needs skill: the charging orb, the back canister, the mid-air punch, its own rocket. Health is the price for not knowing it.
8. **The same flashes everywhere.** Yellow and blue, melee star and ranged star. Mixed combos (first blue, then yellow) are only fair because the code is learned early.
9. **Several of the same enemy take turns.** Virtues, Providences and Powers queue their attacks. Numbers add pressure and length, not unreadable overlap.
10. **Enrage often punishes doing well or doing nothing.** Parrying a Swordsmachine, breaking a shield and killing one Cerberus of two all have a consequence, so success changes the fight too.
11. **Enrage is a trade, not only a boost.** The Swordsmachine loses its ranged attacks, the Mass shows both weak points, ground enemies run off ledges.
12. **Bosses have a visible reason to rest.** Stamina (Primes), heat (Geryon), taunts (Gabriel), a fixed fourth attack (Minotaur). The window is earned by surviving a countable string.
13. **Difficulty changes speed and behaviour, not damage.** Health rises only on enemies with bars. Brutal's additions each target a safe spot from lower settings.
14. **Teach the rule on the weakest body.** One blessed Filth explains the Idol; a Stalker behind a gate explains sand, with no risk.
15. **Cost per extra copy is the real limit on support enemies.** Second Filth: +0. Second Idol: +50. Second Deathcatcher: +100. One changes the room; several lock it.
