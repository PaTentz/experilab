# What we're missing against ULTRAKILL (2026-12-17)

The user: "what would you say my project is mostly missing, or doing wrong, to resemble ULTRAKILL?", then "i want us to
ULTRA-analyze it". Four read-only reviews (the player, weapons, enemies, levels) against docs/design/ultrakill/, the code,
lab/active.json and the recordings in lab/runs; the main claims checked again by hand. Facts and gaps, not decisions.
The goal stays to surpass ULTRAKILL in our own way, not to copy it.

**The user, after reading it:** "we will create many more enemies later, these are just simple ones. we will create more powerful ones with more health but LATER. ALSO I AM JUST TRYING TO USE ONLY hand cannon and ar in my gameplays because these are the 2 we have remaked!" So section 1's health range and the unused shotgun and sniper are not gaps for now.

## The short version

The parts are there and many are as good or better (movement, HUD, style book, hook punch, each enemy's own answer).
Three things keep them from adding up:

1. **Nothing in a fight asks for more than one tool.** So the switching and combos (the top three things people love
   in ULTRAKILL) never happen.
2. **You die from what you can't see or answer.** Pile-ups from behind and below, with no "parry now" and a weak parry,
   and nothing between full health and dead.
3. **There's no game around the fights yet.** No way from VERTIGO to them, no grade, and retries that drop you back
   inside the fight.

## 1. Nothing asks for more than one tool

| What | Ours | ULTRAKILL |
|---|---|---|
| Enemy health (1 = a pistol shot) | 0.1 to 1.9, every kind (`resources/enemies/*/*.tres max_health`; since 5be1478 this morning) | 0.5 (Filth) through 5-12 up to 60 |
| Kills in fights since then | pistol 187, AR 19, sword 4 hits, shotgun 0 shots, sniper 0 | every gun has rooms it's best in |
| Right mouse | charged shot (pistol), Burn Out (AR): both pure damage | coins, cores, saws: your own shots are targets |
| Tossed bullet, grenade | only on Right Mouse 1; 0 ignited bullets since 12-16 | the coin is the best-loved thing in the game |
| Reactions (Critical, Spike, Flare...) | the guns you start with build none of the conditions they need (Marked, Launched; Wet, Oiled, Shocked only from the test dummy) | combos are between weapons |
| The AR's job (Rattled) | needs ~12-17 bullets; every enemy dies first; 0 Rattled since the rescale | |
| What you carry | everything from the start (`loadout.gd:27`), hook too (`grapple.gd:20`) | one gun, then one per level, each taught |
| Speed and guns | the sword scales with speed; guns don't (`gun.gd`) | one weapon scales with speed |

Our numbers per weapon already mirror theirs (pistol = revolver, charged shot = Piercer, shotgun 3 per blast, AR
bullet 0.2 = a nail). What differs is the enemies: their whole range sits inside ULTRAKILL's weakest band. Hakita
names this exact tension: too tough is a sponge, too fragile dies before a combo (levels.md 7.1 #9).

## 2. You die from what you can't see or answer

- **Pile-ups.** The Cathedral and the Crown let 9 and 10 enemies attack at once (`throat.tscn:4639`, `4908`,
  Encounter `at_once`), replacing the Lab's 3 (Lab > Enemies > All enemies) without saying so. In 9 of 11 deaths in
  the 14-45 run, 2 to 4 different kinds hit you in the last 3 s. Off-screen warnings show at most 3 (`fight_ui.gd:63`).
- **From behind and below.** The Hide (0.3 health) attacks only unseen and stays behind you (`hide.tres stays_behind`,
  `shroud.tres only_unseen`): the top damage source in every Throat run (23-33%); with the Undertaker 32-41%. Our own
  rule says hard should come "from reading the enemy, never from guessing or from what you couldn't see"
  (`boss_kit.md:14-15`).
- **No "parry now".** Only attacks you can't parry flash (`fighter.gd:709`). ULTRAKILL: yellow = parry, blue = don't.
- **The parry pays less than the dodge.** Parry: 10 health times your rank, 40 style. Perfect dodge: dash back, 0.7 s
  slow motion, LAST SECOND x2. Recordings: 1 parry in 347 s of the Throat against 219 hits taken.
- **Full, then dead.** Healing is almost all from kills, at any distance (death burst: 3071 of 3100 in the Throat);
  hard damage exists but is off (`healing.gd:43`). 73-82% of samples are at full health; 7 of 11 deaths came less
  than 9 s after full health.
- **The first big room is the hardest.** The Cathedral starts with about 26-29 enemies of 10-11 kinds already
  standing. ULTRAKILL: a new enemy alone, then two, then mixed; hard mixes followed by breathers.

## 3. No game around the fights

- **No path.** 10 of the 11 doors in VERTIGO are sealed frames (the first boss has one since 2026-12-19); fights and the Throat are reached through the Lab. The
  Throat has no exit but back into the Pit fight.
- **No grade.** The Throat has no clock, kill count, restart count or end screen; style resets on every death.
- **Retries drop you inside the fight.** CheckHall sits inside the Cathedral's fight area and CheckCrown inside the
  Crown's: you reappear in a room already full again (deaths about 11 s apart). A fall restarts the whole fight.
- **Nothing to find, nothing taught.** No secrets or pickups; no tool is handed out, so no room teaches one.
- **Hazards built, not used.** `hazard.gd` (touch, beam, drop, blast, hurts enemies) is only in a test scene.
- **Look.** VERTIGO is checker greybox (the grid materials, 220 uses); all 13 enemy arenas use the same Pit room.
  The Throat has its own materials and skies.
- **No bosses yet.** Every FighterDef is a normal enemy; the Crown's boss door is only a look. No enemy supports
  others, none enrages, bodies do nothing once dead.

## 4. Smaller feel gaps

- At the user's values the bursts barely beat running: dash 30 = x2.0 of run 15, slam x2.5, hook x2.1 (ULTRAKILL
  x3, x6, x3.6). `dash_keep` 0: a dash ends at 15.
- Every kill freezes 0.08 s, so the parry's freeze doesn't stand out (ULTRAKILL freezes only on big moments).
- Moving doesn't multiply damage style (ULTRAKILL up to x3 airborne or sliding); getting hit costs a share of a rank.
- Enemies aren't platforms (ULTRAKILL: jumping off one gives your wall jumps back).

## Where we match or beat it

- HUD: health and dashes round the crosshair, hit-direction arcs, off-screen warnings, shot arrows.
- Style: the rank visibly multiplies heals; freshness per action and move; NEW! for a first move.
- Rally (win back a hit by hitting back), a late-parry window, a perfect dodge.
- Movement: long wall runs, slingshot, rope dash, a slide that never slows, mantling, no speed loss.
- The hook punch from 42 m; a kill makes the hook ready again.
- Each enemy has its own skill answer (lit bell, sack back into the well, cut thread, shut door...), more varied
  than ULTRAKILL's; enemies that keep up with a fast player and cut you off.
- Threats from every side (above, below, walls, behind).
- Encounters: overlapping groups, patrols, won fights stay won, full refill on respawn. The Throat is about 120
  enemies, like ULTRAKILL 1-3.
- Kit arenas: one enemy, then two, then more; "killed by", tries, best %, quick retry.

## Broken or contradictory (found on the way)

1. Encounter `at_once` (9, 10 in the Throat) silently replaces Lab > Enemies > All enemies > Enemy Attackers (3);
   it and `hunts_after` aren't in the Lab.
2. Off-screen warnings max 3 (`fight_ui.gd:63`) while up to 10 can wind up.
3. CheckHall and CheckCrown sit inside their fight areas.
4. A fall restarts the encounter (`player.gd` `_fell_out` -> `respawn`), though `fall_line.gd` only says "unhurt".
5. A best time is only saved with no Lab changes (`fight_arena.gd:372`), and Player changes count: the user can
   never set one.
6. `roster.tres`: the start weapon (pistol) isn't in `default_loadout`; in loadout mode you'd start on the sword.
7. Time-to-kill tests and readouts (`tests/data/weapon_ttk.tres`, `ttk_targets.gd`) still measure a 50-health
   enemy; the Lab's readout measures the Undertaker (1), so nearly every gun reads "1 hit".
8. Entering the Throat freezes 1.55-1.73 s (was 0.81 s on 12-16).
9. With `untouchable_start` off, the perfect dodge (0.12 s window) is the only dodge.
10. Docs out of date: docs/design/ultrakill/player.md section 8 (run 9.5, dash 26), docs/design/weapons_redesign.md (rule 3,
    rule 4 against the AR's overheat stop, the sword-vs-guns numbers), docs/rip_it_out.md ("guns don't rip" vs gun
    kills spilling the whole supply).
11. CLAUDE.md says every boss door is open; all VERTIGO doors but the first boss's are sealed.
12. Recordings have no events for checkpoints or encounter waves, and no heal-by-source summary outside boss arenas.
