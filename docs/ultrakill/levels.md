# ULTRAKILL digest: levels, modes, visuals, developer reasoning
How to read this file
- Source tags: **[W: page]** = the community wiki page of that name (ultrakill.wiki.gg). **[M]** = the in-game Developer Museum, texts written by Hakita himself, as copied on the wiki (https://ultrakill.wiki.gg/wiki/Developer_Museum). **[CL]** = patch notes as copied on the wiki (Development/Changelogs). Web sources carry a URL.
- **(calc)** = my arithmetic from sourced numbers. **(obs)** = my reading of sourced facts, not a developer claim.
- "Not stated" = no source read gave it. State of the game: Early Access, act III partly done (layer 8 out, layer 9 not).
- Most web pages were read through a summarising fetch tool, so treat web paraphrases as slightly less exact than the wiki numbers. Music is left out.

## 1. Structure
### 1.1 Overall shape [W: Levels]
- A prelude (5 levels) and 3 acts. Each act = 3 layers: the first two have 4 levels, the last has 2. The last level of every layer (the "climax") holds a boss.
- Plan for the full game: 55 levels = 35 main, 7 secret, 10 encore, 3 Prime Sanctums. Present now: 33 main, 6 secret, 2 encore, 2 Prime Sanctums. The museum, sandbox and Cyber Grind are extra.
- First-time length: 3-15 minutes per level if the player does not die or restart.
- Skilled length (S-rank time limits): normal levels run from 2:00 (0-2) to 8:00 (1-3, 5-3, 8-1); 8-2 is 9:10 and 8-3 is 17:30. Boss levels: 1:50 (6-2) to 4:30 (3-2) [W: Ranking].
- Enemy counts needed for S in normal levels: 35 (7-2) to 125 (1-3); 8-3 asks 198 [W: Ranking].

| Level type | Unlock | What it is |
|---|---|---|
| Main | in order | linear arena levels, 2-5 per layer |
| Secret (-S) | hidden exit in one level of a layer, usually with a condition | a different game genre each time |
| Encore (-E) | after the main campaign | remixed rooms of the layer, more complex and harder, with new stage rules |
| Prime Sanctum (P-) | P rank on every level of the act (first one: prelude + act I), plus the previous sanctum beaten | extreme boss fights |
| Cyber Grind | from chapter select or any shop terminal | endless waves |
| Sandbox | chapter select or terminal | free testing with cheats |

### 1.2 What a normal level is made of
- Elevator in, elevator out. From 0-2 on, the start elevator holds a shop terminal, and the first visit locks the door until the player has used it once [W: 0-2].
- Between them: a chain of arena rooms joined by short corridors. Corridors are not empty: many trigger 2-6 enemies at a given point (after a corner, halfway along) [W: 0-1, 0-3].
- Arena rooms lock and unlock on waves. Later waves start on conditions, not timers: "after the flyer dies", "after any two enemies die", "after the shooters' group dies" (4-2, 7-1, 7-2) [W: level pages].
- A door with a yellow light and a skull sign means boss ahead [W: 0-1].
- Boss levels: short approach, one checkpoint, shop terminal near the door, boss arena [W: 0-5].
- Linear, but loops back. Examples:
  - 1-1: coloured skull keys send you back through rooms you crossed in peace, now filled with enemies.
  - 1-3: two separate key paths; only one is needed. The red one is shorter but harder, and the notes say the sign text was rewritten so players know which path is the hard one [W: 1-3; CL].
  - 2-2: open city blocks where you break three power boxes in any order; each box triggers its own wave.
  - 4-2: a desert with a temple hub and two key arenas.
  - 5-1: a hub cave with three doors and three keys, each behind its own arena.
  - 7-1: one blue key carried to pedestal after pedestal; doors loop back to earlier pedestals.
  - 7-2: battlefield you may roam, but with one intended path; a bomb must be brought back by tram.
  - 7-4: the level is the boss: you climb and kill a giant machine from inside, then flee on a timer (length depends on difficulty).
  - 8-2: loose hub with mirrored day and night halves.
  - 8-3: longest level; mixes rooms copied from all earlier layers.

### 1.3 Keys and locks [W: Skull Keys]
- Blue and red skulls go on pedestals of the same colour. They are picked up and placed with a punch, or at range with the whiplash hook.
- Carrying one only changes the off hand visually: you can still punch, parry and toss coins. So a key never takes away combat tools.
- The key itself glows, and a punch makes it flare; used as the light source in the dark secret level 0-S.
- Red and blue skulls and altars got different carved signs for colourblind players [CL, Patch 16].
- Other locks: yellow power boxes to shoot (2-2), torches to carry and light (4-3), valves, timed yellow hook points (7-2), trees that must be fed blood (7-3).

### 1.4 Checkpoints [W: Checkpoint]
- Normal one: a translucent pink beam across a doorway, nearly impossible to miss. Used up on touch.
- Round ones (from 2-2) can be reused: they come back after a while or when another is touched. Used where the path is open.
- A checkpoint gives full health, full stamina and all weapon cooldowns ready. Fights go back to their saved state; broken objects, collected keys, pressed buttons and found weapons stay.
- Boss intros are skipped or sped up after a retry (e.g. the statue boss in 0-5 wakes much faster).
- Count per level: 0-1 has 6; 0-2 has 3; 0-3 has 4; 0-4 has 2; boss levels usually 1-2; 1-3 has 8; 7-4 has 6; 8-2 has 8; 8-3 has 13.
- On the second-easiest difficulty, three restarts from the same checkpoint raise max health to 200.
- A checkpoint was added near the start of 7-4 specifically to shorten retries [CL].

### 1.5 Secrets and challenges
- Every normal level has exactly 5 soul orbs (boss, secret and sanctum levels have none). They hum loudly enough to be heard through walls. Once found they count on all difficulties [W: Soul Orbs].
- Reward: 1,000 points each for the first find, and weapon colour sets at 10, 25, 50 and 100 orbs.
- Red orbs give 200 health (extra health blood cannot restore). Taking one often triggers an ambush: e.g. 9 ranged husks in 0-3, two mini-bosses in 0-4.
- Gold orbs give the dual-wield power for 30 s (some 60 or 120 s), and stack.
- Usual hiding places (obs, from 0-1 to 5-1): above the door you came in by, behind a grate or breakable glass, under the walkway, on a ledge reachable by wall jumps, behind a waterfall.
- Each main level has one challenge, shown on its card; it must be done in a run that finishes the level. Reward: that level's music for the Cyber Grind [W: Levels].
- Challenge types:
  - Use the room: 5 kills with one glass panel (0-1); drop the boss in a pit (3-2); kill an enemy with acid (3-1).
  - Movement: slide 17 s without a break (0-4); reach the boss gate in under 18 s (4-4).
  - Restraint: kill only one enemy (0-3); kill nobody (7-2); touch no water (5-1, 5-3); pick up no keys (1-2, 1-4).
  - Speed: finish in under 60 s (2-2); under 10 s through a hidden exit (1-1); kill the big boss in under 10 s (4-2).
  - Find and beat the hidden fight (0-2, 1-3, 6-1, 7-1).
- Alternate weapons come from secrets, not the shop: hidden stone slabs across layer 1 lead to the alternate revolver (1-4); the alternate nailgun is in 4-4; the alternate shotgun comes from fast hook-point runs in 7-2.

### 1.6 Secret levels as genre breaks [W: level pages]
| Level | Genre borrowed | Found in |
|---|---|---|
| 0-S | horror chase in the dark, invincible hunter, keys are your only light | 0-2 |
| 1-S | line-drawing puzzles, 26 to solve | 1-1 |
| 2-S | visual novel | 2-3 |
| 4-S | crate-smashing platformer, third person, no guns | 4-2 |
| 5-S | fishing | 5-1 |
| 7-S | cleaning up blood with a power washer and vacuum | 7-3 |
- A message was added the first time one is found, to make clear they are optional [CL, Patch 3].

### 1.7 Order of weapons and tools
| Where | What | How it is introduced |
|---|---|---|
| Tutorial | punch, slide, dash, blood heal, wall jump, slam | one room each, one line of text; player has 10 health and no gun; three helpless hanging enemies teach healing |
| 0-1 | Revolver | on a pedestal in a dark room; lights go on when you take it, then 3 and then 8 weak melee enemies |
| 0-1 | Parry | corridor with one shooter placed at the bend |
| 0-2 | Shop | first purchase forced by a locked door |
| 0-3 (0-2 if you beat the hidden fight) | Shotgun | dropped by the mini-boss; needed at once to blow up the rubble on the only exit; then hordes to use it on |
| 1-1 | Nailgun | on a coffin; taking it spawns a mini-boss; next hall explains the magnet, then 14 melee enemies run at you |
| 1-4 | Knuckleblaster (second arm) | dropped by the rival boss V2 when beaten; 2-1, over open sky, then puts an enemy right in front of you so you use its knockback at once [CL] |
| 2-2 | Railcannon | taking it opens a gate onto a row of five enemies, to show its power; next text explains it recharges while put away |
| 4-1 | Dual-wield power | in the level |
| 4-4 | Whiplash (hook) and green hook points | found in the crater after the V2 rematch; four hook points rise from the sand as a practice course |
| 5-3 | Rocket launcher | last weapon; a target was swapped for a tougher one so the airborne bonus is easier to notice [CL] |
- So something new to hold arrives at levels 1, 3, 6, 9, 11, 16, 19 and 22 of the campaign: a gap of 2-5 levels each time (calc). Each gun's other versions are bought.

### 1.8 Order of enemies [W: level pages]
| Level | New enemy | Pattern |
|---|---|---|
| 0-1 | Filth (melee), then Stray (shooter), Malicious Face as boss | melee alone for several rooms, then 2 shooters alone, then both |
| 0-2 | Swordsmachine seen running past and fighting others | glimpses first, fight is optional and hidden |
| 0-3 | Schism | 1 alone, then 2; Swordsmachine becomes the boss |
| 0-4 | (Malicious Face again) | old boss returns as a normal enemy: one after a wave of 15 |
| 0-5 | Cerberus | boss; second one joins at half health |
| 1-1 | Drone | 2, then 4 |
| 1-2 | Streetcleaner; Cerberus as normal enemy; first unparriable attack | |
| 1-3 | Hideous Mass | boss |
| 1-4 | V2 (rival) | boss |
| 2-2 | Soldier | 3 alone at the start |
| 2-3 | Mindflayer | first one has a boss health bar |
| 2-4 | Corpse of King Minos | boss |
| 3-1 | none | gauntlet with every common enemy so far |
| 3-2 | Gabriel | boss |
| 4-1 | Virtue | |
| 4-2 | Stalker and the "sand" effect (sanded enemies do not heal you); Insurrectionist as boss | the effect is shown behind a gate first, where you can only watch |
| 5-1 | Sentry | 2 alone with pillars for cover, then a tip on how to interrupt it |
| 5-2 | Idol (protects others), Ferryman | |
| 5-4 | Leviathan | boss |
| 6-1 | none | gauntlet on everything from act II; old bosses return as normal enemies |
| 7-1 | Mannequin | shown posing as statues; a room of 140 that do not attack; then 6 ambush; Minotaur boss |
| 7-2 | Gutterman, Guttertank, landmines | Gutterman breaks through a door with a health bar; hint on its counter appears after |
| 7-3 | puppets | enemies that give blood but no score |
| 7-4 | Earthmover | level-sized boss |
| 8-1 | Providence | |
| 8-2 | Deathcatcher, Mirror Reaper | |
| 8-3 | Power | first three have boss bars so their behaviour is easier to understand [CL] |
| 8-4 | Geryon | boss |

## 2. Ranking [W: Ranking]
- Three grades at the end: time, kills, style. Each D to S, worth 1 to 5 rank points. Add them, then subtract 1 per checkpoint restart.

| Final rank | Total needed |
|---|---|
| P | 15 = three S and zero restarts, no major assists |
| S | 14 (three S and one restart, or two S and one A with none) |
| A | 11-13 |
| B | 8-10 |
| C | 5-7 |
| D | 4 or less |

- Example thresholds (time / kills / style):

| Level | S | A | B | C |
|---|---|---|---|---|
| 0-1 | 2:30 / 71 / 7,000 | 3:05 / 66 / 5,000 | 5:00 / 55 / 3,000 | 8:00 / 40 / 1,000 |
| 0-4 | 2:20 / 53 / 8,500 | 3:00 / 50 / 7,500 | 4:00 / 40 / 5,000 | 5:00 / 30 / 2,000 |
| 1-3 | 8:00 / 125 / 14,000 | 10:00 / 100 / 10,000 | 12:00 / 61 / 7,500 | 18:00 / 40 / 3,000 |
| 3-2 (boss) | 4:30 / 0 / 2,000 | 5:20 / 0 / 1,500 | 6:40 / 0 / 1,000 | 10:00 / 0 / 500 |
| 4-2 | 4:40 / 69 / 18,000 | 5:30 / 60 / 16,000 | 7:00 / 50 / 12,000 | 12:00 / 35 / 7,500 |
| 5-3 | 8:00 / 121 / 30,000 | 9:00 / 105 / 27,500 | 11:00 / 85 / 15,000 | 13:20 / 50 / 7,500 |
| 7-2 | 7:15 / 35 / 18,500 | 8:20 / 32 / 16,000 | 11:00 / 29 / 12,000 | 16:40 / 20 / 7,500 |
| 8-3 | 17:30 / 198 / 74,000 | 18:30 / 188 / 69,000 | 20:00 / 155 / 50,000 | 26:40 / 100 / 25,000 |

- Style needed per minute at S pace grows: about 2,800 in 0-1, 4,500 in 4-1, 3,750 in 5-3, 4,200 in 8-3 (calc).
- **Time.** Starts when the elevator door opens, ends at the exit drop; in several boss levels it ends when the boss dies. Stops during hit freeze. Runs at full speed while the weapon wheel slows the game. Carries over after a checkpoint restart; dying before the first checkpoint resets everything.
- **Kills.** S normally means every enemy on the main path. Enemies killing each other counts. Hidden fights count toward the total but are not in the requirement, so they can make up for a miss. Endless or puppet enemies do not count.
- **Style.** Getting hurt costs damage x 5 points and drops the live meter one rank (self damage does not). A checkpoint restart puts style back to its value at the checkpoint and takes another third off, once per checkpoint.
- **How S is set.** Time: the developer's own normal run plus some slack; style: his run minus some. Meant to be reachable for most people with effort. Same in his words: https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/ (a 4:00 run gives a limit around 4:40).
- Cheats on = no rank saved, shown as a dash. Major assists = rank on a blue background, no P; beating it without assists clears the blue.

### 2.1 Live style meter [W: Style]
- Eight ranks. Points to fill each: 200, 300, 400, 500, 700, 850, 1000, 1500. They drain by 15 per second at the bottom up to 120 per second at the top. The drain does not touch the level score.
- High meter makes hard damage (the part of health blocked from healing) go away faster: 15/s at low ranks, 40, 50, 60/s above, instantly at the top. So style is survival, not only score.
- Weapon freshness multiplies style: x1.5 fresh, x1.0 used, x0.5 stale, x0 dull. With only one weapon version equipped it cannot drop below fresh, with two below used, with three below stale. Bosses wear it down 1.5x as fast. Each hit lowers that version's freshness by 0.7 and raises other weapons by 0.5 (other versions in the same slot get nothing). Weapons put away recover 0.1 per second.
- Movement multiplier: climbs to x3 while airborne or sliding, falls back in 0.2 s.
- Enemies are also health: see health numbers [W: Health]: parry = full heal up to the hard-damage limit; headshot hit 30; shotgun pellet 3 each; hard damage = 35% of damage taken.

## 3. The Cyber Grind [W: The Cyber Grind]
- A 16 x 16 grid of blocks over a void. Each wave the blocks move to a new layout. Kill everything to go on; ends when you die.
- Every wave start: full health, full stamina, weapon cooldowns reset, then enemies appear. Commons spawn 0.1 s apart.

### 3.1 Enemy budget
- Starts at 10 points; each wave adds 3 + (wave / 3, rounded down). Wave 5 = 28, wave 10 = 55. Wave 20 = 133, wave 30 = 245 (calc).
- 10% of the budget is always kept for common enemies so waves are never all elites [CL].
- Order of buying: Hideous Mass, uncommon, special, then commons with the rest.
- Price (first wave allowed); some get dearer each time they are bought in the same wave:

| Common | Cost, raise, from wave |
|---|---|
| Filth | 1, 0, wave 0 |
| Stray | 2, 0, 0 |
| Schism | 5, 0, 2 |
| Drone | 4, 0, 3 |
| Soldier | 4, +2, 4 |
| Streetcleaner | 5, 0, 5 |
| Malicious Face | 13, +5, 6 |
| Cerberus | 16, +2, 7 |
| Swordsmachine | 20, +1, 9 |
| Mannequin | 25, +25, 17 |
| Gutterman | 45, +45, 21 |

| Uncommon | Cost, raise, from wave |
|---|---|
| Stalker | 20, +30, 12 |
| Virtue | 20, +10, 12 |
| Sentry | 30, +20, 16 |
| Idol | 30, +50, 18 |
| Guttertank | 40, +40, 24 |
| Deathcatcher | 50, +100, 24 |
| Providence | 30, +30, 26 |

| Special | Cost, raise, from wave |
|---|---|
| Hideous Mass | 45, 0, 10 (in practice 13) |
| Mindflayer | 55, +35, 15 |
| Insurrectionist | 75, +125, 20 |
| Ferryman | 55, +55, 22 |
| Power | 100, +175, 30 |
| Mirror Reaper | 125, effectively one only, 35 |

- **Caps and rests.** Uncommons have a cap that rises every few waves (e.g. Virtue: one per 5 waves, up to 8). After a wave with elites there is a forced gap: one wave per special, two waves per Hideous Mass, half to one wave per uncommon type. If no special came for a while, at least one is forced.
- **Radiance.** From wave 25 enemy types begin to appear in an empowered form at 3x price; damage is not raised. Late waves are nearly all radiant.
- Wave-specific rules: Deathcatchers sit caged until a third of the wave is dead and open up at 75%; only one Mirror Reaper, after half the wave is dead.

### 3.2 Terrain
- 38 official layouts, shuffled, then reshuffled when used up. 7 of them can hold a Hideous Mass.
- A layout is a 16 x 16 height map plus a map of spots: melee spawn, projectile spawn, Hideous Mass, jump pad, stairs. Melee and ranged enemies get their own kinds of places, so layouts decide who stands where.
- Many layouts came from a community contest. One winner was cut because its complexity played badly in low waves.
- Player-made layouts are plain text files; using them turns off leaderboards.
- An electric grid lies under the arena and kills most enemies that fall.

### 3.3 Score and start
- Score = wave reached, separate leaderboard per difficulty. Points paid: 100 per wave, including skipped ones.
- You can start at wave 5, 10, 15... once you have reached twice that wave on the same difficulty.
- Looks, sky, fog and playlist are all editable at a terminal beside the start.

## 4. Economy [W: Points, Terminals]
| Earned from | Points |
|---|---|
| Style score of the level | 1 per style point |
| Each of the three grades | S 2,500; A 2,000; B 1,500; C 1,000; D 500 |
| No restarts | 500 |
| No damage | 5,000 |
| Each new soul orb | 1,000 |
| Cyber Grind | 100 per wave |
| Platformer secret level | 100 per coin |

- The final rank itself pays nothing. A perfect 0-1 in the wiki's example paid 19,615. Cheats and assists still pay in full.

| Bought | Price |
|---|---|
| Revolver: Marksman (coin) / Sharpshooter | 7,500 / 25,000 |
| Shotgun: Pump Charge / Sawed-On | 12,500 / 25,000 |
| Nailgun: Overheat / JumpStart | 25,000 / 35,000 |
| Railcannon: Screwdriver / Malicious | 100,000 / 100,000 |
| Rocket launcher: S.R.S. Cannon / Firestarter | 75,000 / 75,000 |
| Custom weapon colours | 1,000,000 per weapon |

- All ten versions together: 480,000; the cosmetics add 5,000,000 (calc; total 5,480,000 matches the wiki).
- The base version of each gun is found in a level for free; money only buys its other versions. No ammo, health or stat upgrades are listed for sale.
- Terminals also hold enemy files with strategy hints (opened by meeting the enemy), one "tip of the day" per level, weapon order, and doors to the Cyber Grind and sandbox. They stand in the start elevator, before bosses and near secret gear.
- Each tip teaches something usable in that very level: wet floors level gets a slam tip, the shield enemy's level gets its counter (obs).

## 5. Environment
### 5.1 Hazards (player / enemy damage) [W: Environmental Hazards]
| Hazard | First seen | Player | Enemy |
|---|---|---|---|
| Pits, grinders, some fans ("death zones") | 0-1 | fixed damage (per place), never below 1 health, put back on safe ground | instant kill |
| Wall fans, some encore pits | 0-2 | instant kill | instant kill |
| Crushers (steam hiss warns) | 0-2 | instant kill | instant kill |
| Rotating hot tunnel | 0-4 | 10 | sets on fire |
| Heat laser | 0-3 | 50 | 25 |
| Lava | 0-5 | 50 | 25 + fire |
| Water | 2-1 | 0 | 0 (conducts electricity, kills flame enemies) |
| Acid | 3-1 | 10 | 0.5 |
| Burning gold sand | 4-2 | 10 | 2, then 1 per tick |
| Stormy sea | 5-2 | 20 and a bounce up (was 50 and a teleport) [CL] | not stated |
| Lightning strike | 5-2 | 35 falling to 23, after a 3 s purple column | not stated |
| Boiling river | 7-2 | 50 | instant kill |
| Minefield edge | 7-2 | 50 | 15, or instant on contact |
| Falling clock tower | 7-2 | 50 | instant kill |
| Tram tracks | 7-1 | 20 and a bounce up | instant kill |
| Cars, fire extinguishers | 8-2 | 50 falling to 33 | 5 falling to 3 |

- Rule of thumb (obs): the floor punishes you a little and kills them outright. Player max health is 100.
- Hazards do 1/2 damage on Lenient; on Harmless the wiki gives 1/4 on one page and 1/5 on another.
- Environmental kills pay style: 80 each in general, 20 for a corpse, 100 for fall damage, 350 for endless falling.
- Breakable things used as weapons: glass floors, chandeliers (kill on hit; can be punched in a direction), hanging platforms (75 to an enemy in 0-2, instant in 2-1).
- Liquids: low gravity, no hard damage from the hook, blood spreads so healing lasts longer, sliding skips over the surface.
- Patch 16 turned most prelude hazards non-lethal, and a later patch removed the last instant-kill pits from 1-4, 2-1 and 1-E [CL].

### 5.2 Jump pads [W: Jump Pad]
- Glowing blue squares with rising rings and white particles. First in 2-1, under bridges, to bring back players who fell.
- Launch the player, light and medium enemies, projectiles and thrown items in the pad's direction; momentum is kept; slamming onto one adds height. Hitscan shots pass.
- Enemies without air control bounce on them helplessly, so a pad is also a trap. Cerberus and Swordsmachine were made immune so they stay a threat in rooms with pads [CL, Patch 3].
- Launch force: not stated.

### 5.3 Hook points (need the whiplash) [W: Hookpoint]
| Colour | Shape inside | Does | First |
|---|---|---|---|
| Green | sphere | pulls you in and stops you with a small hop | 4-4 |
| Blue | pyramid up | slingshot: you fly on through it | 5-1 |
| Yellow | cube | no pull; works as a timed switch, ticks loudly | 7-2 |
| Pink | pyramid down | slingshot, then explodes for 10 damage nearby and heals you fully; left by dead Providences | 8-1 |
- Each kind has its own colour, shape, ring motion and hum. Too close (4.5 units or less) it shrinks and cannot be used. Pulling to one gives no hard damage; pulling to an enemy does.

### 5.4 Other level toys
- Trams that run over enemies; portals (layer 8) that bend space, gravity and bullets; trees in 7-3 that spawn puppets until fed with blood.

## 6. Visual style and readability
### 6.1 What it looks like
- Low-poly, low-resolution, strong coloured lights; early PlayStation look plus modern effects. The look options are the player's: downscaling (720p to 36p, off by default), dithering, texture warping (default 0%), vertex warping (default none), colour compression, colour palettes. The intro offers a PC or a PSX preset [W: Options, 0-1].
- Field of view 105 by default (45-160). Screen shake 0-200%, 100 by default. Slight view tilt when moving, can be turned off.
- Blood stays on walls and floor: 100,000 stains allowed by default (10k-500k), 50% chance per drop. Patch 16 made stains wrap around corners [CL].
- Each layer has one clear theme and colour: orange industry (prelude), fake blue sky (1), purple city night (2), flesh (3), gold desert (4), storm sea (5), red gothic city (6), white marble then war (7), impossible spaces (8) [W: level pages].

### 6.2 Reasons the developer gave
- The retro style is chosen partly because it reads at a glance; simple, clean rooms can be understood at once at high speed. https://80.lv/articles/ultrakill-devs-on-the-game-s-mechanics-npc-ai-and-early-access-experience
- The first enemy was orange to suit the prelude and players could not see it, so it became green. [M]
- The shotgun became lighter because matte black got lost in the coloured lighting. [M]
- How an enemy looks tells players what to expect: complaints that melee enemies were dumb stopped after a redesign that made them look like mindless eaters. The AI had not been the real problem. [M]
- Marks on enemy limbs are there so poses read quickly (caption by Hakita on a drawing). [W: ULTRAKILL]

### 6.3 Readability fixes in patch notes [CL]
- Cracked texture on two stone enemies below half health; green boss bar while a boss heals.
- Orange shockwaves got a white core so they show in yellow rooms; boosted pellets turned redder than normal ones.
- Outlines on enemies hidden behind fire or holy beams; optional outline or full silhouette for all enemies (1-10 px).
- Puppets are see-through with a lit rim so they are not mistaken for real targets; empowered idols have a rainbow halo; a light shaft over idols shows them from afar.
- Virtue glow colour changed so it does not mix with the idol's protection glow; its ground mark shows the beam's area in advance.
- Guns animate differently when centred, and arms when carrying something, so the middle of the screen stays free; nailgun motion is smaller when dual wielding.
- Larger attack flashes for the rival boss, and its charge sound moved to a higher pitch than the player's own.
- Sound carries information: a spawn sound for the Mindflayer, idle sounds to track enemies (tip in 1-1), attack cues for enemies behind you (tip in 0-5), a diving drone stops chirping because it is already dying.
- Parry plays a heal sound so players notice they were fully healed.

## 7. Developer design statements (paraphrased, with source)
Speaker is Hakita (Arsi Patala) unless noted.

### 7.1 Feel, pace, combat
1. Game feel came first: if plain moving and shooting is fun, the rest is extra. https://80.lv/articles/ultrakill-devs-on-the-game-s-mechanics-npc-ai-and-early-access-experience
2. Speed is fun in itself. The game pushes forward all the time, with a few quiet spots so the action hits harder by contrast. (same)
3. The goal was Devil May Cry as a first-person shooter, not a shooter with some of its parts. He sees DOOM and character action games as close in spirit. https://filmstories.co.uk/gaming/ultrakill-improvisational-and-impulsive/
4. Weapons can be switched at any moment, even cutting an animation; flow beats polish. (same)
5. The combo system should let players grow their own version of the style, and should work against laziness and the easiest path. It nudges toward variety without forcing it. (same)
6. Reward change instead of punishing repetition; wearing out a move was left out on purpose at first (2020). https://intothebluesky.com/2020/12/19/interview-with-arsi-hakita-patala/ It was added later when a programmer overhauled the style system [M].
7. He prefers attacks you commit to and must weigh, over systems where everything cancels into a dodge. https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/
8. Parry is nearly universal and made offensive, to suit aggressive play. https://intothebluesky.com/2020/12/19/interview-with-arsi-hakita-patala/
9. Central tension: tough enemies feel like sponges and kill the shooter's danger; fragile ones die before a combo. He felt there was still room to improve the balance. (same)
10. Dashes can be chained for long invulnerability, but tight arenas rarely leave room for it, so it stayed. (same)
11. Infinite ammo means each weapon needs its own job, or others become useless. A small arsenal where everything matters beats a big one. [M]
12. Why blood heals: the official text links closeness to enemies with healing, and the wiki calls it a push to fight aggressively [W: ULTRAKILL]. Hakita's own explanation: not stated in any source read.

### 7.2 Enemies and difficulty
13. AI is simple on purpose: predictable enemies can be tracked in chaos. https://80.lv/articles/ultrakill-devs-on-the-game-s-mechanics-npc-ai-and-early-access-experience
14. The hard part is making anything dangerous to such a mobile player; large groups make that easier. (same)
15. Difficulty comes mostly from how many and which together. One Hideous Mass with two Virtues can equal a large crowd, because it forces another approach. https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/
16. Hard mixes are followed by big simple crowds, sometimes by a small easy group as a breather. Often a room is tuned by adding or removing one awkward enemy. (same)
17. Bosses are the peaks; normal fights are easier so players keep flowing between them. (same)
18. No hard counters or must-hit weak points on early enemies: they add complexity and players would always do the same thing. [M]
19. Encounters cannot be balanced around a charged super move: too easy with it, too hard without. [M]
20. Two first-layer guardians at full strength were too hard, so the second joins midway at half health (three were planned). Commentary stream, via [W: 0-5]: https://youtu.be/kaImho5JioI?t=8340

### 7.3 Levels
21. Levels are linear to keep pace and so nobody gets lost or bored; more action is always just ahead. https://80.lv/articles/ultrakill-devs-on-the-game-s-mechanics-npc-ai-and-early-access-experience
22. 4-2 had to feel open and still have one clear way forward, without looking like a corridor. Its first platforms are spaced for slide hopping. https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/
23. No forced waiting: it bores people who replay for ranks. (same) The notes follow it: one enemy's intro in 4-2 went from 5 s back to 3 s, and the timer in 5-4 stops at the boss's death [CL].
24. Secret levels should break with the main game completely; they are made up as work goes, not planned. (same)
25. The prelude's fire-and-metal hell is a deliberate cliche, so the real hell can surprise. https://intothebluesky.com/2020/12/19/interview-with-arsi-hakita-patala/
26. The mini-boss with its own parallel route through 0-2, side by side with yours, was inspired by the cameo system of Devil May Cry 5. Via [W: 0-2]: https://youtu.be/kaImho5JioI?t=4883

### 7.4 Process
27. Most things grow without a plan; he only corrects when something turns bad. https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/
28. A bug may become a feature. It gets fixed if it makes better options pointless or can happen by accident in normal play; deliberate tricks may stay. https://intothebluesky.com/2020/12/19/interview-with-arsi-hakita-patala/ One speedrunner clip in 0-1 was kept by hand [W: 0-1].
29. Early Access players find problems he cannot see, since he already knows how it should be played. https://filmstories.co.uk/gaming/ultrakill-improvisational-and-impulsive/
30. The game exists because a classmate called his earlier stealth game unfun. https://80.lv/articles/ultrakill-devs-on-the-game-s-mechanics-npc-ai-and-early-access-experience and [M]
31. The old levels got a visual pass while programmers rewrote systems; layouts and fights were to stay nearly the same. (PC Gamer article, seen only as a search extract, page body did not load: https://www.pcgamer.com/games/fps/the-mad-lads-at-new-blood-have-remastered-ultrakill-before-actually-releasing-ultrakill-in-the-first-place)
32. The same update rewrote messy enemy code to make later work and modding easier. Via https://en.wikipedia.org/wiki/Ultrakill
33. The prelude was reworked in looks, structure, pacing and enemy placement because it had fallen behind the newer levels. https://hakita.itch.io/ultrakill-prelude/devlog/154845/new-level-new-gun-reworked-prelude

## 8. Ideas cut or changed, and why
| Idea | What happened | Reason |
|---|---|---|
| Kill meter for a buff mode or one huge shot (Black Hole Cannon) | cut | players hoard it; fights cannot be balanced around it. The buff became the dual-wield pickup, placed by the level designer; the big shot became the railcannon on a short enough recharge that nobody saves it [M] |
| Beamcutter, continuous laser, sixth gun | cut early | overlapped the nailgun; held-fire weapons are hard to fit; arsenal bloat. It did less damage if you stood still, but wiggling got round that [M] |
| Revolver that bounces off walls | replaced by the coin | too much setup for a fast game, and players shot the floor at the target's feet instead of doing tricks [M; 2020 interview]. Came back years later with strong aim help |
| Two revolvers, one per mouse button | cut | dull after the novelty; became the power-up [M] |
| Fourth "gold" version of every weapon, earned with orbs | cut | overlap, balance, and awkward to cycle four; alternate weapons took the role [W: Weapons] |
| Nailgun with endless ammo | changed to recharging ammo, faster draw | gives a reason to switch away; the faster draw is what made it fit. About 2 years of changes [M] |
| Slow-recharge harpoon; both barrels at the cost of speed | became the magnet; became the overheat version | [M] |
| Shotgun pellets stopping on dead bodies | pass through now | everything already died to a few revolver shots, so it felt pointless; now it clears crowds [M] |
| Full heal for parrying your own shotgun pellets | removed | too strong; other attacks had no point. https://intothebluesky.com/2020/12/19/interview-with-arsi-hakita-patala/ |
| Shooting out the Malicious Face's eyes to blind it; a weak spot at the back of the head | never made | too complex for an early enemy; one obvious best answer [M] |
| Enemies as gory human-machine mixes | dropped | came before the setting and visual language were settled [M] |
| 4-2 challenge "reach the temple in time" | replaced by "kill the big boss quickly" | too close to 4-4's, and it gives a reason to fight him outside his arena. https://intothebluesky.com/2021/10/05/follow-up-interview-with-hakita/ |
| A wave of two Malicious Faces at the end of 3-1 | removed | felt like filler [CL, Patch 3] |
| Locked wooden door as the first one seen in 1-1 | an open door put before it | players decided all wooden doors were locked [CL, Patch 3] |
| Nailgun easy to walk past | light on it, plus a second copy in 1-2 if missed | [CL, Patch 3] |
| Hook hard-damage tip in 4-4 | moved to the first dry arena of 5-1 | reason not stated [CL, Patch 16] |
| 7-4 hook platforming section | became a tutorial for magenta (undashable) attacks | reason not stated [CL, Patch 16] |
| Random barrage of the Leviathan | fixed pattern | reason not stated [CL, Patch 16] |
| Burning a boss and running away | fire now opens a damage window instead of doing the work | [CL] |


## 9. Design patterns worth noticing
1. **Grade the run, not the player.** Three separate grades show exactly which part was weak, and only a clean run earns the top. Limits come from one person's normal run plus slack, so they are cheap to set for a new level.
2. **Style pays three times.** It feeds the level grade, the shop and survival (faster hard-damage recovery). Playing well is useful even for someone who ignores scores.
3. **Teach by room, in one line.** New tool, then a spot that cannot be passed without it or a row of targets placed for it, then a proper fight.
4. **New enemy alone, then two, then mixed.** And last layer's boss comes back as a normal enemy, which makes the player's growth visible.
5. **Waves triggered by kills.** Who you kill first decides what arrives next, so the same room plays differently and has no waiting.
6. **Floors that hurt you but kill them.** A slip costs some health and returns you to the fight; a shove is a free kill with bonus style. Over time lethal pits for the player were taken out.
7. **Retries cost almost nothing but rank.** Full refill, shortened intros, solved locks stay solved. The price is paid in the grade, not in minutes.
8. **Linear but looping.** Keys bring players back through known rooms with new enemies, which gives more play per room and avoids getting lost.
9. **Budget plus rests.** The endless mode buys enemies with a rising purse, makes repeats dearer, forces calm waves after elites and keeps a share for weak enemies (which are also the player's health supply).
10. **Cut by role, keep the idea.** Nearly every dropped weapon came back as something smaller with its own job. Readability got the same steady care: many fixes are only a colour, a sound or an outline.
