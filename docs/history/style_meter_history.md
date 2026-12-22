# How the style meter was built (history)

The old docs/style_meter.md, as it was on 2026-12-22, word for word: how it was built, step by step, and why. Parts of it are out of date.
How it works today: [style_meter.md](../style_meter.md).

---


Written 2026-12-14 (reviewed the same day, section 11) after the user asked: "lets write a plan for the style meter (FOR OUR GAME).
we need to be imaginative (but also make sense)". All questions in section 10 are decided; where an
earlier section says otherwise, sections 10 and 11 win.

Rules this plan keeps: no posture anywhere (user 2026-12-14); every piece is an editor-editable
file (reusable systems); every knob gets a Lab twin with a plain-words comment; online is not
part of it (the meter is your own HUD, nothing to send).

## 1. What we learned from other games

- **Devil May Cry**: ranks D..SSS, each with a word. Variety raises it, repeating the same move
  stops it rising, standing around drains it, getting hit drops it one or two ranks. Mostly score.
- **ULTRAKILL**: a feed names everything you did ("+HEADSHOT"); weapon **freshness** (fresh x1.5,
  used x1, stale x0.5, dull x0) pushes you to switch; points buy weapon variants.
- **Sunset Overdrive**: the meter switches your powers on. Style changes how you play.
- **Bulletstorm**: 131 named kills (skillshots), many found by playing around. Finding them is
  half the fun.
- **Tony Hawk**: a combo is points you're still risking; you link tricks to keep it alive; bail
  and you lose it. Longer = harder to keep = more exciting.
- **Death of a Wish (essay)**: if ranks only pay score or currency, players who don't care skip
  them (DMC3 is the example). Tie ranks to **survival** and everyone plays for them.
- **Combos and chains (essay)**: longer chains must get harder to keep; decay and resets stop
  snowballing; show the count so players learn what they did.
- **Returnal's adrenaline** (warning): a hidden-ish passive buff that one hit erases reads as a
  "free power-up", not as something you do.

Our own evidence: in the user's last SHRIKE run the sword did 82% of the damage. A meter that
makes repeating stale answers that directly.

## 2. The idea in one line

**The meter is your fight's heartbeat: everything cool you do with our moves shows up in big
extreme words, mixing it up raises your rank, getting hit or going quiet drops it, and your rank
decides how much life your good play gives back.** So the meter is never "just score": playing
with style keeps you alive (the Death of a Wish lesson), and stopping costs you.

## 3. How you earn it: style moves

A **style move** is an entry in the style book (`StyleMoveDef`, in `resources/style/style_book.tres`): its word(s), its points,
what triggers it. The game already announces almost everything we need (checked in the code):

| Kind | Examples | Comes from (exists today) |
|---|---|---|
| Hits | headshot, weak spot, kill, multi-kill, overkill | `Player.hit_confirmed` (HitResult: crit, killed, weapon) |
| Weapon actions | each weapon's own (hammer uppercut, whip pull, rail full charge, boomerang catch) | `Arsenal.landed(def, action, result)` |
| Defence | perfect dodge, perfect guard, parried shot, shots cleared | `Player.perfect_dodged`, `Arsenal.blocked(perfect)`, `Projectile.parried_shot`, `Gun.shots_cleared` |
| Movement | hook punch, slingshot, slam hit, blast jump | hit tags "hook punch"/"slam", `Grapple.slingshot_fired`, `Gun.blast_jumped` |
| Reactions | shatter, spike, chain shock, flash freeze, steam | `Conditions.reacted(ReactionDef)` |
| Fight moments | part broken, wind-up cut, phase reached, fight won | `Fighter.part_broken`, `windup_cut`, `phase_changed`, `FightArena.won_fight` |
| Skill | perfect reload, hot reload | `Gun.reloaded(perfect)`, `Gun.hot_reloaded` |
| Arena | kill with a hazard you lured it into | `Combat` hazard hits (needs a "who caused it" check) |

**Modifiers** stack onto any move and get their own words: AIRBORNE, ON THE WALL, ON THE ROPE,
AT SPEED, POINT BLANK, FROM FAR, LAST SECOND (hit right after a perfect dodge), CLUTCH (low
health). One hit can read **"AIRBORNE + ON THE ROPE + HOOK PUNCH + KILL"**, and its points
multiply. That's where the extreme moments come from: our movement times our weapons.

Not counted: posture breaks and finishers (no posture, user rule).

## 4. Freshness: no spamming

- Every **weapon** and every **verb** (punch, slam, hook punch, parry...) has its own freshness:
  FRESH (more points) > USED > STALE (few) > DEAD (none). Using it ages it; not using it heals it.
- Shown as a small tag next to the feed line ("STALE"), never a big bar.
- Point Blank shotgun -> hook -> sword cut -> parry: all fresh, big points. Sword x20: dead.
- Freshness is per thing, not per weapon only, so a weapon's two actions (tap, hold) count apart.

## 5. Ranks

- Ranks are a file (`StyleBook`, `resources/style/style_book.tres`): a list of ranks, each with a
  **letter** and **word(s)**, colour, points to reach it, how fast it drains, what it gives.
- **Higher ranks drain faster** (harder to keep, like Tony Hawk and DMC).
- **Getting hit** drops you down (data: how many ranks; a big hit more). A perfect dodge never
  drops it. Hazards you walk into count as hits.
- **Going quiet** (no style for a few seconds) drains it fast; leaving the fight ends it.
- **Each rank is a LETTER first, a word second** (user 2026-12-14: "in the game i ve seen style
  meters they use the first letter to SHOW the score"). The big letter is the grade you read at
  a glance; the word starts with that letter and is the flavour. Grades: **D, C, B, A, S, SS,
  SSS**, and one of our own above them: **X** (for EXTREME).
- **Words, decided 2026-12-14** (user: "lets use pure violence for now"; ours, not Devil May Cry's or ULTRAKILL's; replaceable in the file):
  **D: DECENT** (on purpose not extreme yet: you've barely started) / **C: CRUEL** /
  **B: BERSERK** / **A: ATROCIOUS** / **S: SLAUGHTER** / **SS: SKULL SPLITTER** /
  **SSS: SUPERSONIC SKULL SMASHER** / **X: X-TREME**. A rank can list several words for the same
  letter (picked at random, e.g. friends' inside jokes that start with S), as long as each starts
  with its letter.

## 6. What your rank gives you (the survival hook)

**Decided 2026-12-14:** A, with regen off (user: "YES I AM OK with turning regen off for now",
then: "no lets keep regen off in general for now"). Regen is off everywhere, not only in fights.
C stays a possible later switch.

How A works, after the reviews (section 11):
- **Regen off by default, everywhere.** It stays a Lab switch (Healing: regen) to turn back on.
- **Where health comes back without regen** (checked in the code): a respawn (dying, or a
  fight's retry: FightArena respawns you) and entering a mode through a door (a fresh scene,
  full health). In a fight: rally, parries, and later "rip it out". Outside fights nothing heals
  today; that's fine while VERTIGO has no enemies (only hazards and liquids can hurt you there),
  and gets its own answer when enemies come back to VERTIGO (section 11, item 12).
- **"In a fight"** still has one meaning for the meter (points, drain): a kit fight is running
  (its FightArena, from the 3-2-1 to won/lost), or later, an enemy that knows you're there is
  close.
- **Rally switches on** with it. Today the only heals left without regen would be parries (10
  for a punch parry, 8 for a perfect guard: fist.gd, sword.gd) and rally is off by default; with
  rally on, hitting back right after you're hurt wins health back.
- **The rank only adds, never takes away.** The lowest rank heals exactly what those switches
  give today (x1); higher ranks multiply it (e.g. up to x2.5 at the top). So a bad moment doesn't
  spiral: getting hit lowers your rank, but your heals never fall below normal.
- **A ceiling:** heals still stop at full health, and hard damage (a switch) can close off the
  top of the bar if top rank turns out to make you unkillable.

The options as they were:

- **A (my pick): rank multiplies the life good play gives back.** Today: rally and parry heals
  (Healing switches). Later: the "rip it out" heals if those get built. Low rank = small heals,
  top rank = big ones. You WANT to stay high because it's how you stay alive, and it doesn't make
  your guns stronger (no snowball in damage).
- **B: only feel and score** (DMC). Safe, but by the essays most players will ignore it.
- **C: top-rank surge** (Sunset Overdrive): reaching the top rank gives a short burst (e.g.
  infinite dash for 5 s, or every hit sets something on fire). The most spectacular; can come
  later on top of A.

Plus, imaginative extras that were proposed (section 10, question 5: only the style book is kept;
the other two were dropped):
- **Enemies feel it.** At high ranks small enemies hesitate or back off a step (their threat
  sense reads your rank). The world reacts to how scary you are. Bosses don't.
- **The look follows the rank**: the screen edge picks up the rank's colour, the crosshair
  pulses on rank up. Faint, the UI stays clean.
- **The style book**: every style move has a page in the codex, hidden until you've done it once
  ("12 / 40 found"). Doing one for the first time ever shows **NEW!** and gives a bonus. That's
  Bulletstorm's discovery fun, and it teaches players what our moves can do.

## 7. How it looks (the EXTREME words)

- **Feed**: right side, under the rank (moved there 2026-12-21, user: "it should be below not above"). Each line = one style
  move, heavy slanted letters, newest nearest the letter, fades after ~2 s. Combined moves stack into one line with "+".
- **Rank**: above the feed, the big letter with its word under it. On rank up it slams in (scale punch, small shake, its
  colour). On a hit it **shatters** (pieces fall) and the lower word slams in.
- **A thin drain bar** under the word: how long until you drop.
- Words and colours come from the files; the UI just shows them. Size, place and on/off become
  Settings (with Lab twins): "Style meter: on/off", "Style words: big/small".
- The earlier rule "plain text, no jokes in the UI" stays for menus; this meter is the exception
  the user asked for ("can we make the words be EXTREME?").

## 8. Fights and records

- Works everywhere you fight (DUMMY, GUNNER, the range, future enemies). Bosses give points for
  what you do to them, not only kills.
- The death screen and fight records add: best rank reached, style score, time spent at the top.
- Run recordings (lab/runs/*.jsonl) log every style move and rank change; run_end adds time per
  rank, most used thing, how often things went stale. That's how we tune it on real play.
- The test dummy never dies: points only count while you're in a fight, and the same target gives
  less if you hit nothing else for a long time (no farming).

## 9. How it's built

**Step 1 BUILT 2026-12-14** (core, feed, ranks): `StyleMeter` (scripts/style/style_meter.gd, player.style),
the book (resources/style/style_book.tres: 8 ranks, 24 moves, 9 modifiers), `StyleMeterHud`, Lab sections
"Style meter" and "Style meter UI" (both Health & style tab), Settings "style meter" + "style meter
size" (HUD), tests/smoke/style.gd (section "style", 8 checks, each shown to fail). Screenshot:
`tools/shot.gd ... hud=1 style=<points>`. All five steps built. Not wired yet: hazard kills
(needs "who lured it").

**Step 2 BUILT 2026-12-14** (the payoff): each rank has a heal_mult in the book (D x1, C x1.2, B x1.4,
A x1.6, S x1.8, SS x2, SSS x2.25, X x2.5); StyleMeter > Heals: boosts_heals (switch) and boosted (which
heals: rally, parry, finisher; not regen or the flask). Healing multiplies them; rally's rate is boosted
and still capped by what you lost. Under the rank, a small "heals x1.8" line shows what it's worth.

**Step 3 BUILT 2026-12-14** (freshness): each weapon action ("shotgun/fire", "shotgun/hold": a weapon's
actions count apart) and each verb (punch, hook, slam, parry, guard: a move's `verb` in the book) has
its own wear. Damage dealt with it wears it (damage_per_wear 80 = one step), a verb move adds a step;
using anything else rests the others as much (rest_on_other), time rests everything (0.25 a second).
Levels in the book (StyleFreshDef): FRESH x1.5 under 1.5, USED x1 under 3.5, STALE x0.5 under 6,
DEAD x0 beyond (wear stops at 7). It multiplies everything that hit earns (damage points, the kill,
its modifiers); STALE / DEAD show as a small coloured tag left of the feed line. A respawn clears it.
Lab: Style meter > Freshness. Kills, reactions, part breaks and a won fight never wear (they reward
what you did, not one button); a burn ticking or a hazard counts as nothing worn (x1).

**Step 4 BUILT 2026-12-14** (records + recordings): the meter keeps this fight's numbers (fight_stats():
score, best rank, time at it, time per rank, lines named, damage per thing and the most used, times
something went stale); they last through your death and start again with the next fight. A fight
arena's record adds best_style (+ letter) and best_style_score; the death and win screens show
"S rank · 1240 style · 8.2 s at S" in the rank's colour, plus "best SS" in gold when an earlier try
was higher. Run recordings log every line ("style": text, pts) and rank change ("style_rank"); run_end
has "style" (Telemetry.style_summary()).

**Step 5 BUILT 2026-12-14** (the style book): every move and modifier has a plain hint in the book.
The first time ever you do a move, its feed line says NEW! (gold) and pays new_bonus (100) on top;
what you found is saved (user://style_book.json; scripted --lab-defaults runs don't write). Codex >
Style: "Style meter" (how it works, the ranks and their heal multipliers) and "Style book" (N / M
found; found moves by name and points, the rest ??? with how to do them; the modifiers). Recordings
log "style_new". Also fixed: the Codex's Heals page still said health comes back on its own.

- `StyleMeter` node on the player (like `Healing`): listens to the signals above, keeps points,
  rank (freshness: step 3); one way in, `event(name, details)`, so a new move is an entry in the
  book, not code (the events it hears are listed in style_move_def.gd).
- `StyleMoveDef`, `StyleRankDef`, `StyleBook` resources; words and points edited in the Inspector.
- `StyleMeterHud` (scripts/ui/style_meter_hud.gd, node UI/StyleMeter in main.tscn): letter + word + bar + feed.
- Lab section "Style meter" (every knob with a plain comment), Settings rows.
- Tests (tests/smoke/style.gd): each source gives its move; modifiers stack; freshness ages and
  heals; getting hit drops; drain; heal multiplier; no points outside a fight; each shown to FAIL
  when its code is broken on purpose.
- Steps: (1) core + feed + ranks on the dummies, (2) the payoff (A: regen off, rally on, rank x heals), (3) freshness, (4) records
  + recordings, (5) style book, (6) extras (enemies feel it, look, surge) one by one as switches.

## 10. Questions (all decided 2026-12-14)

1. ~~What does the rank give~~: decided, A (+ maybe C later), regen off everywhere.
2. ~~The words~~: decided, the "pure violence" ladder (section 5) for now.
3. How harsh is a hit? **DECIDED 2026-12-14 (user: "Yes, all of them"): the drop follows the damage you actually
   took.** You lose rank points in proportion to the share of your health the hit took: a light
   hit (about a tenth of your health) costs about half a rank, a medium one (a quarter) about one
   rank, a heavy one (half) about two. Never straight to the bottom. Why: the boss kit's agreed
   hit sizes (light 8-12%, medium 20-30%, heavy 40-60% of your health) already say how big a
   mistake was, so the meter punishes exactly that much (Devil May Cry drops one or two ranks per
   hit). One rule covers everything without special cases: a perfect dodge (0 taken) costs
   nothing, a blocked hit (the guard stops 75%) costs a quarter, hazards and lava cost what they
   burn. Straight-to-bottom is out: with rank multiplying heals, one hit would take your heals
   and your progress at once.
4. Where does the feed go? **DECIDED: the right side, upper third, inset from the edge.**
   Checked against the HUD today: top left = kills and coins, bottom left = the panel, bottom
   middle = the boss bar, the crosshair area = the health/ammo ring, the warning arrows (70 px
   out) and damage numbers, the screen EDGES = off-screen attack glows and condition tints
   (all four edges). The upper right is the only free area away from aim and danger cues.
   Near the crosshair is out: it covers what you shoot at and crowds the warnings. The big LETTER
   (with its rank colour) is what you read mid-fight, from the corner of your eye; the words
   are for the moment after.
5. Which extras? **DECIDED: the style book yes (after the core), the other two no.**
   - Style book: yes. It teaches what our moves can do and rewards finding them (Bulletstorm),
     costs nothing in a fight, and uses the codex we already have. Worth it once there are
     enough style moves (step 5).
   - Look follows rank (edge colour): no. The screen edges already carry danger (attack warnings,
     condition tints); a rank glow there would hide them. The rank's colour lives in its letter.
   - Enemies feel it (hesitate at high rank): no. It makes high rank safer, which is the
     snowball the research warned about, and it works against hard enemies and bosses (the
     agreed target: 10+ tries for the easiest boss). High rank should be harder to KEEP (faster
     drain), not easier to survive.
6. "Rip it out"? **DECIDED: yes, keep it, as the next thing after the meter's core.** Why:
   with regen off, health now comes back only from rally (in the ~3.5 s after a hit) and parries.
   Once rally has faded, a hurt player has no way to heal by attacking, only by parrying; that's
   the gap rip-it-out fills, and meter A multiplies it. Its own design talk first (what drops,
   how you collect it, how much). Until then, watch the recordings: how often players sit at low
   health with nothing to heal from.

## 11. Review 2026-12-14: what the first draft missed (now part of the plan)

1. **"In a fight" was undefined.** Fixed in section 6: one meaning for points and drain (regen is now off everywhere).
2. **Without regen, rally off = almost no heals.** Rally switches on with it (section 6).
3. **Death spiral.** A rank that multiplies heals DOWN would punish you twice for one hit; the
   lowest rank is now x1 (section 6). The CLUTCH modifier (more points at low health) helps you
   climb back.
4. **Points per hit favour fast weapons.** The chainsaw ("many small hits"), the rifle and the
   whip would flood the meter. Fix: plain hits give points by **damage dealt**, not per hit;
   style moves (a parry, a hook punch, a shatter) give fixed bonuses on top. Same damage, same
   points, whatever the gun; the bonus is for doing something cool.
5. **The feed would flood.** Repeats merge into one line with a count ("RIFLE x14"), and plain
   hits never get their own line; only style moves and kills do.
6. **Slow-mo and hit-stop.** The drain timer must not eat your rank during a perfect dodge's
   slow-mo or a hit-stop: it runs on game time, so it slows with them.
7. **Death and retry.** Dying ends the run's meter; a retry starts at the bottom rank.
8. **Freshness vs a small loadout.** With only two weapons on, freshness could be harsh; verbs
   (punch, hook punch, slam, parry, dodge) count as things too, so there's always something
   fresh. Tune the ageing speed on real play (the run recordings).
9. **Sounds.** No sound work until the user asks: rank-up/shatter are silent at first (or reuse
   an existing UI sound if the user OKs it).
10. **Online.** The meter is your own HUD and off in online play for now; nothing is sent.
11. **Where points come from in each fight today:** only the test dummy, the gunner dummy and
    the range exist. Enough to build and test everything; it really comes alive with the new
    kit enemies (and "enemies feel it" needs them).
12. **Regen off everywhere (second review, user 2026-12-14).** Outside fights nothing heals:
    hazards and liquids in VERTIGO leave you hurt until a respawn or a door. Fine for now
    (no enemies there). When enemies come back to VERTIGO, pick one: heal spots/pickups placed
    in the level, a safe zone (e.g. the plaza) that heals, or full health when a fight starts.
    A dying-to-a-hazard-then-respawn loop is the only way back today; watch for it in the
    recordings.
13. **Turning regen off touches tests and online.** Smoke tests that wait for health to come
    back need adapting; online PvP (a side thing) loses regen between kills too, so a friend
    you hurt stays hurt until they respawn. Both are part of step 2, checked when it's built.
