# The weapons plan

> 2026-12-15: how the guns are *used* is being redesigned (no aiming except the sniper, a second use on right
> mouse): see docs/design/weapons_redesign.md. It wins over this plan once agreed.

A plan, not built yet. Written 2026-12-12 after a long talk; to be read, marked up, and
agreed before anything is built. Every "PICK" is a decision that's yours; my suggestion is
written next to it.

Offline is the main mode: everything here is designed for the solo fight. Online just has to
keep working.

---

## 0. Where we are today (checked in the code)

- **Weapons:** sword (key 1), assault rifle (2), shotgun (3), sniper (4); the rail is in the
  freezer (Lab turns it back on). Each is a `WeaponDef` file; guns share one `Gun` that reads
  `WeaponStats`; the sword is its own script (~1,650 lines).
- **Guns are hitscan only.** Nothing you fire flies, bounces or explodes later.
- **The sword** has speed-is-damage (x0.6 still up to x3 fast), a guard with a meter, perfect
  guard, riposte, lunge, plunge, dash cut, sweep, and it cuts shots.
- **Triggers that exist:** full auto with a tap firing one (rifle), pump (shotgun), bolt
  (sniper), charge (rail). Active reload (perfect reload: damage buff that carries over a swap),
  hot swap (a gun reloads in the background).
- **Gun extras:** the shotgun's blast jump and air kick; the sniper's scope and bullet drop.
- **Hazards** hurt enemies too (their "hurts enemies" switch is on by default); liquids affect kit
  enemies (lava burns them, water slows them) unless their file says otherwise.
- **Hit language:** every hit carries tags (`bullet`, `precise`, `melee`, `blade`, `explosive`,
  `fire`...) and flags (can't dodge / block / parry). Enemy body parts can take more or less
  from a tag.
- **Numbers** were tuned for fights between players (2026-12-10); enemy and boss health was cut
  to 45% as a stopgap.
- **Switching:** number keys 1-5 and the mouse wheel; on a pad, a weapon wheel (8 a page).
- **Your moves:** dash, slide, wall run, mantle, slam, air jump, double jump, swim, grapple.
  **Items:** the explosive (G), the heal flask. **The punch** (its own key) works with any weapon and parries
  shots. It stays as the always-there quick melee, whatever you carry.
- **World:** liquids (water, lava), hazards (fire, saws, lasers, barrels...), breakable arena
  cover.
- **Enemy projectiles:** `ShotDef` + `VolleyDef` files (docs/projectiles.md). Only enemies use
  them.
- **Missing:** player projectiles, melee other than the sword,
  any weapon that isn't a gun or the sword, a shared way for weapons to read what you're doing
  (in the air, sliding...).

---

## 1. The goals

1. **A big arsenal** (Ratchet & Clank is the model: many inventive weapons that combine), from
   files, not new code each time. Chainsaws, plasma whips, hammers, bouncing bombs, bows,
   boomerangs... whatever fits.
2. **Every weapon has a job** against the new enemies and bosses, visible on screen.
3. **Synergy comes from shared rules,** never from hand-written pairs: weapons with weapons,
   with your moves, with the world, with enemies, with your guard and parry.
4. **Readable in first person:** every weapon, condition and reaction has its own look and
   sound. The simple block style stays.
5. **Everything is tunable** (Lab knobs with plain comments) and **tested** (each step proves
   it didn't change what it shouldn't).

---

## 2. What a weapon is: trigger x delivery x payload (+ effects, + mods)

A weapon is a `WeaponDef` that picks one of each part. Each part is a small file, shared by
every weapon that uses it.

### 2a. Trigger: how you use it

| Trigger | Today | Example |
|---|---|---|
| Tap (one per click) | rifle tap | pistol, bow quick shot |
| Hold (automatic) | rifle | SMG, minigun |
| Pump / bolt (one, then a cycle) | shotgun, sniper | crossbow |
| Charge and release | rail | bow draw, hammer wind-up |
| Hold continuously (no cycle) | - | chainsaw, flamethrower, beam |
| Combo string | sword | hammer, whip, gauntlets |
| Throw (arc, cooks if held) | explosive (G) | bombs, glaive |
| Place | - | mines, turret, wall |
| **Alt-fire** (right mouse) | aim / guard | every weapon may have a second use instead of aiming |

PICK: **alt-fire per weapon** (right mouse = aim for guns that aim, the weapon's second use for
the rest). Suggestion: yes. Aiming stays for guns that need it; a hammer or a whip gets a real
second move.

### 2b. Delivery: how it reaches its target

| Delivery | Today | Example |
|---|---|---|
| Hitscan | all guns | rifle, sniper, shotgun |
| Projectile | enemies only | bows, launchers, bouncing bombs, plasma balls (**the same ShotDef files as enemy shots**, with a "whose side" switch) |
| Melee shape | sword (own code) | hammer, axe, gauntlets: swings built like kit moves (an animation switching hit shapes on and off) |
| Continuous | - | chainsaw (a short cone), flamethrower (a cone that leaves fire), beam (a line) |
| Reach and pull | grapple (not a weapon) | plasma whip, chain hook: hits far, pulls it in or you to it |
| Area pulse | slam (a move) | shockwave, gravity well, stomp |
| Deployable | - | mine, turret, trap, a wall of cover |
| Summon | - | a drone, a small helper |
| Recallable | - | boomerang, glaive (comes back, hits on the way), raijin marker (throw it, teleport to it) |

### 2c. Payload: what it does when it lands

One `HitPayload` file, the same for every delivery:
- damage, posture damage, head bonus, falloff
- tags and flags (the shared hit language)
- knockback, pull, lift
- **condition build-up** (section 4): "fire 30, wet 10"
- on hit / on kill / at the end: split, blast, leave something behind, chain to the next target

### 2d. Effects: the jobs (section 3)

A list of small effect files on the weapon ("interrupt", "clears shots"...). Built once, used
by any weapon. An effect can also read **your state** (section 5) and **conditions** (section 4).

### 2e. Mods: later (upgrades)

A mod is a file that changes one weapon's parts ("+1 bounce", "fire instead of plain", "splits
in two", "faster charge"). This is where upgrades can live, Ratchet & Clank style. Nothing is
built now; the parts are made so mods can change them later. PICK later: how you find and
spend them.

---

## 3. Jobs: what a weapon is FOR

About 14 jobs. A weapon has 1-2 main jobs and a feel; many weapons share a job and differ in how.

| Job | What it means | Example |
|---|---|---|
| Interrupt | steady hits build up and cut a wind-up (and the volley it was about to fire) | rifle, chainsaw |
| Clear shots | deletes (or catches) enemy projectiles | shotgun blast, a deflector |
| Break posture | fills the posture bar toward a finisher | sword, hammer |
| Weak spots | more on parts and weak spots (the `precise` tag) | sniper |
| Punish openings | big bonus on a broken or recovering enemy | sniper, hammer |
| Crowd control | knockback, pull, gather | whip, gravity well |
| Area denial | things left on the ground | fire bow, mines |
| Setup | applies a condition | wet gun, oil sprayer, sniper mark |
| Payoff | sets off a reaction | shock whip, fire bow |
| Mobility | moves you | shotgun blast jump, whip pull, raijin marker |
| Defense | shields, deflectors, catching shots | sword guard, a shield weapon |
| Sustain | health back for something risky | parry heals (exists) |
| Resource | feeds other weapons | a perfect parry reloads the gun (backlog idea) |
| World tool | opens places | freeze water to walk on it, burn a blocker, hook a far anchor |

**Visible:** every job has a cue (the rifle's build-up on the enemy, shots popping for the
shotgun, a different flash on a weak spot for the sniper; the sword's orange/gold already does
this).

### The base four, with jobs

| Weapon | Jobs | What changes |
|---|---|---|
| Sword | break posture, defense, mobility | nothing (it's the best-built weapon; giving the guns jobs keeps it from doing everything) |
| Assault rifle | **interrupt** | steady hits on a fighter build up; full = it cuts its wind-up (and its volley) |
| Shotgun | **clear shots**, mobility | its blast deletes enemy shots in a short cone in front |
| Sniper | **weak spots, punish openings** | more on parts / weak spots; a big bonus on a broken or recovering enemy; can **mark** (section 4) |

---

## 4. Conditions and reactions: the synergy engine

### 4a. How a condition works

A `ConditionDef` file each:
- **Build-up:** every hit adds to a hidden meter; full = the condition starts. A target's
  resistance = how big its meter is. Small enemies have tiny meters (nearly instant), bosses
  big ones (earned). Weapons differ in how much they build.
- **How long, how it stacks** (refresh / add up to a cap / grow to a stronger stage, like
  chilled to frozen).
- **What it does** (damage over time, slower, can't heal, takes more...), checked a few times a
  second, not every frame.
- **Its look** (flames, frost, sparks, a wet sheen) - the body tells you first; **an icon** over
  it (at most 3, strongest first); **a sound.**
- **How it ends early** (water puts out burning, a dash through clears burning, the heal flask
  clears poison).

A `Conditions` part sits on everything that can have them: kit enemies, you, and things in the
world (cover, puddles, shots). **Not** the old bosses and enemies.

**Enemies use the same payload.** A kit enemy's swing (`HitDef`) and shot (`ShotDef`) get the same
condition build-up field as your weapons: a fire boss sets you burning with the same rules,
files and looks. One language both ways, like hit tags today.

### 4b. Rules

1. **Control wears off on bosses:** each time a stun, pin or freeze lands, its meter grows; after
   a few, a short immunity. No stun-lock.
2. **Strength by tier:** full on small enemies, less on elites, least on bosses (one setting in
   their files).
3. **Source:** every condition remembers who caused it. The death screen names it.
4. **Your own reactions hurt you less** (PICK: suggestion x0.35).
5. **Enemies react to conditions** through their reflexes: a burning one runs for water, a
   blinded one swings wide, a frozen boss bursts free. (This is part of "smarter bosses".)
6. **Conditions ride on shots and areas** too: a burning arrow, a toxic cloud, an oil puddle.
7. **Performance:** only things with a condition tick; ticks are ~5 per second.
8. **Conditions and posture:** shocked cuts a wind-up; frozen holds the posture bar (it doesn't
   drain while frozen); staggered and launched enemies take more posture.
9. **Your own blasts** (a shotgun blast jump, your bombs) follow the same rule as your
   reactions: they can hurt you, less (PICK 2). Today's blast jump stays harmless.

PICK: **conditions hit you too.** Suggestion: yes, a little weaker on you. The world's water and
lava then mean something for you as well.

### 4c. The conditions, in three waves

**Wave 1 (with the conditions core, phase 2):**

| Condition | Does | Comes from |
|---|---|---|
| Burning | damage over time | fire shots, lava, fire patches |
| Wet | conducts shock, freezes faster, puts out fire | water, wet shots |
| Shocked | short twitch: cuts a wind-up; chains through wet | electric weapons |
| Chilled > Frozen | slower; frozen = can't act, a heavy hit shatters it | cold weapons |
| Oiled | burns big | oil shots, oil puddles |
| Marked | your next hits do more | sniper, precise hits |
| Exposed | takes more damage and posture | reactions, some weapons |
| Slowed | moves and turns slower | chill, some weapons |
| Launched | knocked into the air | hammer up-swing, blasts |

*Moved in later, with the weapon framework (phase 4):* Empowered (today's perfect-reload buff) and
Riposte ready, so the gun and the sword aren't changed twice. *Not moved:* a kit enemy's flinch
is what it does, not a condition; the grapple-punch stagger belongs to the old enemies.

**Wave 2 (with the first new weapons):** acid (eats armour, parts, cover), poison / toxic gas
(damage, blocks healing), bleeding (hurts when it moves), pinned (can't move, can attack),
pulled (drawn in), blinded (can't see you: its moves that need sight wait), revealed (seen
through walls), stunned (full stop, strict boss rules).

**Wave 3 (with summons, groups, bigger systems):** taunted, confused, floating, heavy, hasted,
fortified, regenerating, enraged (one shared way for boss phases to get angrier), tracked,
deafened.

### 4d. Reactions (a `ReactionDef` file each: "A + B (or + a hit tag) = this")

| Reaction | Result |
|---|---|
| Wet + shock | the shock chains to everything wet nearby (you too, weaker) |
| Oiled + fire | a flare: big burn; burning oil spreads on the ground |
| Frozen + heavy hit | shatters: big damage, posture |
| Burning + wet | puts it out; a steam cloud that blocks sight both ways |
| Wet + chill | freezes at once |
| Frozen + fire | melts: wet, steam |
| Marked + precise hit | a critical hit |
| Launched + slam / hammer | spiked into the floor: big posture damage |
| Knocked or pulled into a hazard | it takes the hazard's damage (saws, lava, fire, lasers). Hazards already hurt enemies (on by default): this works as soon as something knocks or pulls them |
| Wave 2: toxic gas + fire | gas blast |
| Wave 2: acid + armour or part | stripped, breaks faster |
| Wave 2: shock + metal (a tag) | stun, conducts to nearby metal |
| Wave 2: shock + pulled | pulled targets crash into each other |

**World reactions:** chill on water makes an **ice floor** you can walk on (slippery); fire on
ice makes water; fire on breakable cover burns it away; shock into water shocks everyone in it;
**a shot through fire catches fire** (yours and theirs).

### 4e. Built to grow (checked 2026-12-12, before building)

What would break later if it isn't decided now:

1. **Stable ids.** Every condition and reaction has an `id` that is never reused or renamed
   (recordings, online and tests know them by it).
2. **One book.** `resources/conditions/book.tres` lists every condition and reaction. A new one =
   its file + a line in the book; the Lab, the codex, online and the tests read the book.
3. **No names in code.** The code never says "burning": everything is a field (damage per
   second, speed, stops acting...). A new condition needs no code unless it does something no
   field covers yet (then the new field serves every later one too).
4. **Loops are capped.** A reaction jumps at most 3 times; the same reaction can't go off on the
   same body again within 1 s. A chain can't run forever or freeze the game.
5. **Effects are capped.** Speed multiplies but never goes under 25%; "takes more" multiplies
   but never past 2.5 times. Ten conditions at once can't make 0 or x50.
6. **Many sources.** The newest one gets the credit; repeated starts refresh, stack or keep
   (each condition says which).
7. **Clean ends.** Death, a respawn and the end of a fight clear conditions and what they left
   on the ground.
8. **Online.** Conditions run where the body lives (your game for you). Friends see yours: 6
   slots in the player update (a 7th visible condition needs a wider packet). Kit enemies'
   conditions on friends' copies: not yet.
9. **Old enemies.** They have no conditions: a hit with build-up on them does nothing, no error.
10. **Game time.** Conditions follow game time (slow-mo and hit-stop stretch them).
11. **Upgrades later** only change numbers on files (how much a weapon builds), no new code.
12. **Cost.** A body with nothing on sleeps; damage ticks twice a second. Measured: 30 enemies
    with 3 conditions each, ~4 ms frames.

---

## 5. Your state: what weapons can read about you

(Revised 2026-12-12, before building phase 3. Built: docs/your_state.md.)

One part on you, `PlayerState` (`player.state`), worked out at the end of your step every
physics frame, so anything that reads it later in the frame (your guns, your sword, enemies)
sees the step you just took. Three things in it:

**1. What's true now (flags).** On the ground, in the air, rising, falling, falling fast,
standing still, moving, sprinting, faster than you can run, crouched, sliding, wall-running,
on the rope, dashing, slamming, climbing a ledge, swimming, wading, aiming down sights,
reloading, guard up, drinking/using an item, staggered, down (crawling), low health,
untouchable (a dash's untouchable start). Each is a bit with a stable name; new ones go at the
end (30 fit).

**2. Numbers.** Speed, flat speed, fall speed, seconds in the air, seconds on the ground,
seconds standing still, health (0..1), the weapon in your hands and the one before it, hits
since you switched.

**3. What just happened (moments).** Every flag turning on or off is timed by itself ("just
started sliding", "just landed" = the ground flag turned on). Moments that aren't flags:
jumped, air jump, landed (and how hard), dashed, dodged, perfect dodge, slam landed, hooked
something, slingshot, blast jump, switched weapon, reloaded, perfect reload, fired, swung,
punch parry, guard block, perfect guard, hit something, took one out, got hurt, healed.
A new moment is one line where it happens (`state.mark(&"name")`); nothing else to edit.

**When-files (`StateCheck`).** "When does this weapon effect apply" as data, not code: flags
that must all be on, any of, none of; a speed range; falling at least this fast; a moment
within N seconds; at least N seconds in the air; health below; a condition on you (burning...).
Each says itself in plain words ("while sliding, within 0.5 s of switching") for the Lab and
the codex. Phase 4's weapon effects use them ("while sliding: spread x0.6").

**Your hits carry it.** Every hit of yours carries the flags from the moment it left you
(`HitInfo.moves`); a projectile keeps the ones from when it was fired, not when it lands.
Effects and reactions can read "this hit came from the air / a slide".

**Moved onto it now:** the guns' stance spread (crouched, in the air, moving, standing still).
**Not moved, on purpose:** the sword's dash-slash window (a rope dash sends the same "dashed" but isn't a
ground dash: the dash keeps its own clock, `Dash.since_start()`); the sword's speed damage keeps its
own memory of your top speed until it becomes an effect in phase 4 (no change in feel); enemies
reading your attacks (ThreatReader) stays its own thing: that's what you do *to them*.

**Rules:** game time (slow-mo stretches it); a respawn forgets everything; no rays, one pass a
frame; local only (friends already see your moves; nothing new goes online).

Examples it allows (phase 4 and later):
- a hammer during a slam: a bigger shockwave
- the shotgun while sliding: a tighter spread
- the whip on the rope: a longer swing
- the rifle on a wall run: steadier
- **swap combo:** a small bonus for the first hit right after switching weapons (rewards
  rotating weapons)
- **parry charge:** a perfect parry tops up your gun (the backlog's "parry reloads")

---

## 6. The five layers of synergy (all come from the shared rules above)

1. **Weapon x weapon:** setup and payoff through conditions; swap combos.
2. **Weapon x your moves:** your state (section 5).
3. **Weapon x world:** liquids, hazards, cover, things on the ground, world reactions.
4. **Weapon x enemy:** tags vs body parts (exists), armour kinds, resistances, conditions.
5. **Weapon x guard and parry:** a perfect parry charges or reloads; a weapon that **catches**
   enemy shots and fires them back.

---

## 7. Carrying, switching, ammo

- PICK **how many you carry:** suggestion **5** (sword + 4), chosen at the hub (a loadout
  rack), not mid-fight.
- **Switching:** number keys for what you carry; **a quick-select wheel for mouse too** (hold
  a key; the pad wheel already exists). Part of the gamepad talk.
- PICK **ammo:** shared pool / per weapon / none.
  Suggestion: **per weapon, generous, refilled by kills and pickups in fights** (Ratchet &
  Clank). It quietly pushes you to rotate weapons, which is what makes synergy happen.
  The sword never needs ammo.
- Keep: hot swap, active reload.

---

## 8. Where weapons come from (PICK later)

Your idea (2026-12-09): start bare, every ability and weapon comes from the boss built around
it. It fits: **a boss's fight asks a question, its reward is a weapon that answers it** (or
opens the next one). It also covers "boss rewards" from the design gaps. Other sources later:
the shop (coins), hidden spots in VERTIGO (world-tool weapons open more of them).

---

## 9. Readability, feedback, info

- Every weapon: its own shape, colour, sound, crosshair (the existing crosshair rule), held
  motion, hit cue.
- Every condition: a body look first, then an icon; every reaction a plain word ("SHATTER")
  and a sound.
- Your own conditions in the HUD panel (small, by your health).
- **Codex pages** for weapons and conditions, built from their files (like the boss pages).
- **A balance sheet** (docs): one row per weapon - damage per second, burst, range, effort,
  jobs, conditions it builds. The Lab's time-to-kill readouts stay.
- **A test range:** a dummy (or the gunner dummy) with condition and reaction readouts, to try
  every weapon against every condition.

---

## 10. How it's built (the code side)

- New files: `ConditionDef`, `ReactionDef`, `Conditions` (the part on things), `HitPayload`,
  `WeaponEffect` (jobs), trigger and delivery parts, later `WeaponMod`.
- `WeaponDef` gains: trigger, delivery, payload, effects, alt-fire. `WeaponStats` keeps the gun
  numbers.
- **The sword is moved onto melee parts** (guard, parry, riposte, speed-is-damage as reusable
  pieces), without changing how it feels.
- Player projectiles = `ShotDef` with a side switch; the projectile code learns "whose".
- **Enemies read your new weapons:** every new delivery tells the threat reader what it is (a
  beam on it, a whip coming, a mine near it), like shots, swings and dashes today, so kit
  enemies' reflexes can answer them (smarter bosses).
- New weapons are added at the END of `Weapons.LIST` (slots are saved and never reordered).
- Settings: your own conditions' screen effects (burning edges, frost) follow the comfort and
  flash settings, with Lab twins as always.
- Lab: a tab per weapon (exists), a Conditions tab, per-condition sections; every knob with a
  plain comment.
- Every step: tests prove the old weapons still behave the same (numbers in, numbers out), the
  full suite passes, then a commit.

---

## 11. Phases (each is tested and committed on its own)

1. **This plan, agreed.**
2. **Conditions core** (BUILT 2026-12-12, docs/conditions.md): ConditionDef, ReactionDef, the book,
   the Conditions part on kit enemies and you, clouds on the ground; build-up meters, the rules;
   water, lava and fire hazards feed it; wave 1 conditions and reactions; the gunner dummy's
   element shots and the Lab's test on your hits. Not yet: world things (cover, ice floors),
   enemies reacting to their conditions.
3. **Your state readout** (section 5; BUILT 2026-12-12, docs/your_state.md).
4. **The weapon framework** (BUILT 2026-12-13, docs/weapons.md; revised after checking the code, see 11b):
   handlers (Gun, Sword), weapons answer the questions, one button hand-off, crosshair and aim
   help on every weapon, effect files, your projectiles done right with their online copy, the
   Lab's test launcher, recordings per weapon. Feel unchanged: the whole test suite passes as
   before. Not yet: the alt-fire slot has no user ("Second use"), the shared swung-weapon handler
   (with the first new swung weapon).
5. **The base four's jobs** (BUILT 2026-12-13, docs/weapons.md "Jobs"; revised against the code: see 11c). Not playtested; numbers are first guesses for tuning.
6. **Carrying and switching:** BUILT 2026-12-13 as Lab switches (docs/weapons.md "Carrying"): carry everything / a loadout of N, keys / mouse wheel / hold-B ring, items cycled / set, ammo magazines / own reserve / shared pool + pickups, change anywhere / outside fights / at a rack / on the death screen. Keyboard and mouse only; the controller waits (user). No last-weapon button (user). Not playtested.
7. **First new weapons**, each chosen to prove a delivery and a synergy:
   - **fire bow** (projectile, burning, leaves fire; replaces the G explosive, as you asked). G is
     then free (the heal flask has its own key): PICK what goes there (suggestion: a
     throwables slot: small things you throw that aren't weapons, like a decoy, a mine, a
     water bomb to set up wet; or the mouse quick-select wheel)
   - **hammer** (charge, melee, launch + spike, posture)
   - **plasma whip** (reach and pull, shock: chains in water)
   - **bouncing bomb launcher** (projectile, bounces, blast)
   - **chainsaw** (continuous, interrupt)
   - **boomerang** (recallable, hits two)
8. **Tuning for the solo fight:** weapons first, then the new enemies around them.
9. **Wave 2 conditions** with the next weapons; **ammo** and **where weapons come from**.
10. **Later, your call:** mods and upgrades.

### 11b. Phase 4, checked against the code (2026-12-12)

**What's really there:**
- **Guns are already files.** One Gun script plus a WeaponStats file per gun with 86 settings
  (pellets, charge, bolt, drop, pierce, blast jump, air kick, ADS, magazine, active reload,
  crosshair, aim assist). Weapon names are almost never written in code.
- **The sword is all code:** about 1,650 lines, nothing in files.
- **Every hit already goes through one place** (`Combat.hit_info`): tags, posture, condition
  build-up and your state reach every weapon today.

**The gaps the earlier plan missed:**
1. **Only two kinds of weapon exist: "gun" or "the blade".** About 25 places ask "is it the
   blade?": the HUD (ammo, reload, crosshair, the sword's heat), the hands view, friends'
   stand-ins and their hands online, kill credit ("killed with"), enemies reading your aim, the
   codex, the Consultant, recordings. A bow, hammer or whip would be treated as one of the two.
   **Fix:** those places ask the weapon what it has instead (does it aim, use ammo, show a model,
   which HUD readout, which crosshair, what to call it in credit).
2. **The buttons are split by hand.** The gun reads fire and aim unless the blade is out; the
   sword reads them itself. **Fix:** one place hands the buttons (fire, alt-fire, reload) to
   whatever is in your hands.
3. **Crosshair and aim assist live only in gun stats.** Every weapon needs them (your rule:
   a fitting crosshair whose size follows the spread). **Fix:** they move to the weapon.
4. **Your projectiles:** enemy shot files can already switch sides (a parried shot), and the
   HUD warnings, punch parry and sword guard already skip shots on your side. But a fired
   arrow would hit as a "parry" (wrong tag and credit), and it only checks bodies, not heads
   or weak spots the way the gun's ray does. **Fix:** a real "yours" mode: your weapon's tags,
   your state from when you fired it, heads and weak spots.
5. **Online:** friends see your gun shots (a tracer message) and your sword swings, nothing else.
   Each new way of attacking needs its own message, built with it (your rule: everyone sees
   the same, in the same change).
6. **Recordings** count gun bursts and sword hits separately; new weapons need a place there.

**So phase 4 becomes (no change in feel, tests compare before and after):**
1. **Weapon handlers.** WeaponDef's two kinds become "who works it": the Gun (hitscan, its
   WeaponStats untouched), the Sword (its own code, untouched), and later the new ones
   (projectile launcher, melee by animation, continuous, reach-and-pull...). A new handler is
   a new family of weapons; a new weapon in a family is only files.
2. **The ~25 blade questions become questions to the weapon** (gap 1).
3. **One input hand-off** (gap 2) and an **alt-fire slot** (guns keep aiming; nothing uses it
   yet).
4. **Crosshair and aim assist on every weapon** (gap 3).
5. **Payload and effects as files:** what a hit does on top (build-up, tags, extra), effects
   with "when" rules (StateCheck). The four keep exactly what they do now: no jobs yet
   (phase 5).
6. **Your projectiles** done right (gap 4) and their online message (gap 5), proven by a test
   launcher in the Lab (not a weapon you carry): the fire bow in phase 7 is then only files.
7. **Recordings** know every weapon (gap 6).

**Not splitting the guns' settings into trigger / delivery / payload files:** they work, they
are already data, and splitting 86 settings would only risk their feel. New families get their
own parts; the hitscan family keeps its file.

---

### 11c. Phase 5, checked against the code (2026-12-13)

**What's there to build on:** conditions with build-up meters by tier, and the "control" rule
(each stun-like condition in a row needs a bigger meter: bosses can't be locked down);
`cuts_windup` (a shock cuts a wind-up; a cut wind-up never fires its volley); posture breaks;
body parts (weak, armour); the `marked` condition (nothing sets it yet); weapon effect files.
**Missing:** you can't see a meter filling (no cue for "steady hits build up"); effects can't
ask about the target (weak spot, opening); nothing can pop enemy shots.

**The jobs, built from shared parts (all files and Lab knobs):**
1. **Assault rifle: interrupt.** A new condition, **Rattled** (a file): each rifle hit builds
   it; steady fire fills it, bursts drain away. Full, it cuts the wind-up it's in, or the
   next one it starts within 3 s (once). It's a control condition: a boss needs a much
   longer stream, and more each time. Moves with hyper armour can't be cut (as now).
   Rough numbers (Lab/file, tuning later): a normal enemy ~1 s of steady fire, a boss ~5 s.
2. **Shotgun: clear shots.** Its blast pops enemy shots in a short cone in front (7 m, 30°):
   gone with a small burst and a pop, nothing split or left behind. Shots that can't be
   blocked aren't popped (the rule stays: can't block it, get out of its way). New gun stats
   ("Clear shots"), so any gun can have it and the Lab tunes it.
3. **Sniper: weak spots and openings,** as effect files on the sniper: **x1.5 on a weak
   spot**; **x2 and a critical on an opening** (an enemy broken, recovering after an attack,
   flinching, or held by a condition), with the word "OPENING" at the hit. Effects learn to
   ask about the target (`target`: weak spot, opening; `target_has`: a condition on it).
   **Mark:** later, with the weapons that set things up.
4. **Cue for build-up:** every condition's meter shows over the body as a thin ring in its
   colour while it fills (the rifle's rattle, burning build-up...). Lab switch.
5. **Sword:** unchanged. Codex lines say each gun's job.

## 12. Risks

- **Scope.** This is the biggest system in the game. That's why conditions come first and
  every phase stands on its own.
- **Moving the four weapons** could change how they feel. Tests compare numbers before and
  after; you play them before anything new is added on top.
- **Readability** in first person with many effects at once: the 3-icon cap, body looks first,
  and the test range.
- **Bosses breaking** under control effects: rule 1 and tier strength.
- **Performance** with many conditions and shots: ticking 5 times a second, shared materials,
  the shot cap.

---

## 13. Your picks (all in one place)

| # | Pick | My suggestion |
|---|---|---|
| 1 | Conditions hit you too | yes, a little weaker on you |
| 2 | Your own reactions hurt you | less (x0.35) |
| 3 | Build-up meters (vs instant) | build-up, tiny on small enemies |
| 4 | Alt-fire per weapon | yes |
| 5 | How many you carry | 5 (sword + 4), chosen at the hub |
| 6 | Ammo | per weapon, generous, refilled in fights; sword none |
| 7 | Where weapons come from | later; bosses drop the answer to their fight |
| 8 | Upgrades / mods | later, you think them through |
| 9 | First new weapons | fire bow, hammer, plasma whip, bouncing bombs, chainsaw, boomerang |
| 10 | What goes on G once the fire bow replaces the explosive | a throwables slot (decoy, mine, water bomb) |

---

## 14. Before phase 7: the talk of 2026-12-13 (notes, nothing built yet)

The user asked what we're missing before the new weapons, then "maybe you need to fix/improve
other stuff first? check", then "lets think this through please and keep notes of what you
suggested, so that we dont forget anything and lets make a plan. should we consider dividing
the weapons into melee, and ranged? or even more categories?", then "maybe even subcategories".
Everything below was checked in the code on 2026-12-13.

### 14a. Foundations (fix first: each new weapon is harder or broken without them)

1. **The Gun holds everything.** gun.gd is the gun AND the holder: slots, switching, the swap
   animation, magazines, ammo, the loadout filter. The sword gets fake "stand-in" gun stats so
   readers don't break; 23 places in 7 files read `gun.stats` (HUD, camera, threat reader,
   sounds, gun view, weapon buttons, player). Player._sync_hands and `handlers = [gun, sword]`
   name only those two. **Fix:** one shared weapon holder (slots, switching, swap, ammo); the
   Gun becomes only the guns' handler, like the Sword; new handlers plug in the same way.
2. **The game listens to the sword and the gun by name.** 28 places outside sword.gd connect
   to the Sword's own signals (online swings/guards, the threat reader, your state's "swung",
   recordings, death replay, HUD, pad); gun signals the same. A hammer swing would be
   invisible to all of them. **Fix:** every handler reports the same shared events (swung,
   guarded, fired, landed a hit); those places listen to the shared events.
3. **Hits can't move enemies.** HitInfo carries no push, pull or lift; kit fighters are never
   shoved by your hits (only thrown up by the "launched" condition). Plan 2c's payload had
   them, never built. **Fix:** hits carry push / pull / lift, Fighter applies them, heavy
   enemies resist (a weight rule; too heavy to pull = the whip pulls you instead).
4. **"Close or ranged" is one switch** (WeaponDef.fights, is_close(): 8 readers). A whip
   (8 m), a boomerang or a hammer shockwave fit neither. **Fix:** enemies read the weapon's
   reach in metres and its category (14c), not one switch.

### 14b. Smaller gaps (with the weapons that need them)

5. Weapon numbers are gun-shaped (WeaponStats: fire rate, magazine, spread): a hammer or
   chainsaw needs its own kind of stats file, or its Lab section is full of dead knobs.
6. No weapon can carry a projectile file yet (the Lab test launcher can): a shared
   **launcher** handler (fire bow, bomb launcher).
7. No shared **swing** handler (the sword is 1,675 lines of its own): hammer, whip. Pick:
   build the shared one, leave the sword alone for now.
8. No **hold-to-keep-going** trigger: chainsaw (later beams, flamethrowers).
9. Shots can't **come back** (ShotDef curves, homes, bounces): boomerang needs a return.
10. **Ammo only for guns** (Ammo counts gun slots): bow and bombs need it too.
11. No **drop / lead crosshair** for arcing shots (bow, bombs).
12. **Your own blasts and fire:** hurt you, push you (blast jumps), or neither? Undecided
    (plan pick 2 covers only your reactions: x0.35).
13. **Number keys run out:** carry everything follows the weapon order; 5 + 6 = 11 weapons,
    10 and 11 get no key. Pick before weapon 10: carry-everything is test-only, or the ring
    takes over past 9.
14. **Nothing to prove the jobs on:** only the test dummy and the gunner dummy. A **weapon
    test range** from the level pieces: dummies in a group (boomerang hits two, bombs bounce
    into them), water (whip shock spreads), a heavy one (hammer launch + slam).
15. Each weapon: a simple block model in your hands and the same for friends (everyone sees
    the same); its right-click "second use"; G once the explosive goes (plan pick 10).

### 14c. Categories and subcategories (open: the user is thinking)

Three different things, kept apart:
- **How it works in code** (the handler): hitscan gun, launcher, swing, continuous,
  thrown-and-back. The player never sees this.
- **Category, for the player:** melee / ranged (maybe heavy, maybe tools). Read by loadout
  rules, the ring and HUD grouping, the codex, enemies reading you, recordings.
- **Subcategory:** the family inside it, e.g. melee: blades, heavy, reach, continuous;
  ranged: automatic, spread, precise, launchers, thrown. Mods and upgrades can aim at a
  family later ("+1 bounce: launchers").
Suggestion: categories and subcategories as small data files (a WeaponClass with a parent),
picked in each WeaponDef, so the list grows with no code; a weapon can sit on the line (the
whip: melee, reach). Loadout rules by category become one more Lab switch (free slots /
slots per category), to try and compare.

**Rechecked the same day (user: "ARE YOU SURE you've thought this through?"), two flaws:**
- **"Heavy" was a different axis.** Melee / ranged is HOW it reaches; heavy is HOW STRONG and
  how scarce (the rail is precise hitscan, the bomb launcher a launcher: both "heavy"). Mixing
  the two in one list breaks as soon as there's a heavy melee weapon. Heavy is a tag (or a
  loadout slot rule: one "power" weapon), not a category.
- **A strict tree (category > subcategory) breaks on weapons on the line** (a whip, a
  boomerang, a hammer that also sends a shockwave, later a gun-blade). Better: **one main
  category** (melee / ranged: only for grouping on the ring, HUD, codex and loadout rules)
  **plus free weapon tags** (blade, heavy, reach, spread, precise, launcher, thrown, power,
  fire...), as many as fit. Families, upgrades ("+1 bounce: launcher"), enemies reading you
  and loadout rules all read tags. The same idea as the hit tags already in every weapon
  file (hit_tags: "bullet", "precise", "melee", "blade"): weapon tags say what the WEAPON is,
  hit tags what its HITS are.
- **Enemies read reach (metres) + tags,** not the category.
- **What still waits on game flow:** how categories limit a loadout (free / per category / a
  power slot) stays a Lab switch to try; nothing here needs that decided first.

### 14c+. Third check (user: "so you're sure now? anything else?"), checked in the code

16. **A push would be overwritten.** A kit fighter sets its own speed every step from its
    moves (fighter.gd: `velocity.x = v.x * pace()`), so a shove added to its velocity is gone
    the next step. Hits that move (14a 3) need their own layer: a "being moved" speed that
    fades out on its own and that the fighter's moves add to, not replace.
17. **Friends only know four moves.** Your copy on a friend's screen plays "swing", "punch",
    "throw" or "kick" (remote_player.gd act()). A hammer charge, a whip pull or a chainsaw
    held would show as one of those or nothing. The shared events (14a 2) must carry what
    friends need to draw each weapon's own action (everyone sees the same).
18. **Free tags need one known list.** A typo ("lancher") would silently match nothing. Tags
    come from one file of known tags (like the conditions book); a test fails on an unknown
    one.
19. **Swings as editor data.** New swung weapons should be built like kit moves (an animation
    turning hit shapes on and off: plan 2b), so you can shape a swing in the editor; the
    swing handler (7) is built that way, not in code like the sword.

What can't be known until it's built: the foundation pass (14e step 1) touches the most
code (online, the controller, tests), so surprises would show there first; any are written
here before going on.

### 14d. Not now (seen, left on purpose)

- 19 different take_hit scripts: most are the old bosses and enemies (out of scope); the kit
  pieces don't need that cleanup for these weapons.
- The full test run is 83-88 s, past its 70 s "slow" mark: trim later.

### 14e. Order (first draft: REPLACED by 14f below)

1. Foundation pass: 14a 1 + 2 (holder, shared events). Feel unchanged, full suite passes.
2. Categories (14c), once picked; 14a 4 with them.
3. Hits that move (14a 3).
4. Smaller gaps 5, 10, 11, 12 + the test range (14).
5. Fire bow (launcher, 6), bomb launcher.
6. Swing handler (7): hammer, whip.
7. Chainsaw (8), boomerang (9). 13 decided before weapon 10.

### 14f. Fourth check: the weapon system as a whole (reuse and future-proofing)

User: "WE ARE TALKING ABOUT SYSTEM HERE WITH REUSABILITY AND FUTURE-PROOFING. so i ll et you
check once more and revise, then fill any gaps with based suggestions". The checks above
patched one gap at a time; this one looks at the whole. Facts checked in the code 2026-12-13.

**What the code shows**

- **Four places say what a hit does, each with a different part of it.** HitDef (enemy
  swings: damage, tags, flags, knockback, builds), ShotDef's Hit group (the same, for
  projectiles), WeaponDef + WeaponStats (tags, posture, builds, damage, head bonus; no
  knockback), the explosive item (its own damage, blast, falloff, self push, in its script).
  Knockback exists only on enemy hits, posture only on yours, the head bonus only on guns.
- **The kit already has the pieces weapons need, but only enemies can use them.** Projectiles
  (ShotDef: drop, bounce, blast, split, leave fire), swings as editor data (MoveDef + HitDef:
  an animation turning hit shapes on and off). Your swings are the sword's own code.
- **A weapon's numbers are the file itself.** The Gun uses each WeaponDef's stats resource
  directly (gun.gd _ready), so a Lab edit changes the loaded file for everyone in the game;
  there's no copy per player for upgrades or mods to change.
- **Items are their own world.** The explosive is a script with its own throw and blast code;
  a thrown bomb and a bomb-launcher shot would be two separate things.
- **Good already:** the loadout saves weapon ids, not slot numbers; WeaponEffect files,
  conditions and StateCheck are shared and data; Weapons.LIST is append-only.

**The system, rethought (each a suggestion, mine)**

A. **One hit description for everyone: `HitPayload`.** Damage, posture, head bonus, falloff,
   tags, flags, condition build-up, push / pull / lift, and what happens on hit / on kill / at
   the end (blast, split, leave something). Used by enemy swings, projectiles (yours and
   theirs), weapons, items, your punches and slams. Push and pull then exist for everything at
   once, and an effect or mod changes one kind of thing. (Old fields keep working while they
   move over.)

B. **A weapon is a list of actions.** `WeaponAction` = a trigger + a delivery + a payload + a
   cost. Primary on left mouse, second use on right mouse, more later (a held reload, a
   finisher). The hammer: combo / charged slam. The whip: lash / pull. Guns that aim keep "aim"
   as their second action. Plan 2a's "alt-fire per weapon" falls out of this.

C. **Deliveries are shared with enemies.** Projectile = ShotDef (already shared). Swing = the
   kit's moves (animation + hit shapes), played for you by the same code that plays them for
   enemies. Plus hitscan, continuous (cone / beam), area pulse, thrown-and-back, placed. Each is
   built once, with its first weapon. Later an enemy can carry a weapon file, and you can
   carry an enemy's move.

D. **One cost model.** Each action's cost is one of: none, magazine + reserve, charge, heat
   (overheats), fuel, cooldown, uses. The HUD readout, ammo pickups, the dry click and the Lab
   read it the same way for every weapon (the chainsaw's fuel, a beam's heat, a mine's uses).

E. **Items and your moves are actions too (later, but shaped now).** A thrown bomb = a throw
   trigger + a projectile + a payload: the same parts as a bomb launcher. The heal flask = a
   use trigger + an effect on you. Punch and slam deliver hits the same way. So weapon slots,
   the item keys and moves can all hold actions: one path from a key to what happens. It also
   fits the idea of abilities coming from bosses (user's idea, not decided).

F. **The holder holds weapon instances, not slot numbers.** An instance = the weapon file + a
   live copy of its parts (the Lab edits the copy; later upgrades and mods change it) + its
   state (ammo, heat, cooldowns). Saves keep ids (as today). Online still sends the slot number
   (LIST stays append-only).

G. **One set of weapon events per holder:** action started / charging / released / landed a
   hit / ended / blocked, with which action. Friends' copy of you, enemies reading you, your
   state, recordings, the HUD and the death replay all listen to these, never to one weapon.
   Friends' copy plays the action's own animation from the weapon's model scene, not one of
   four fixed moves.

H. **Hits that move, for every body:** a "being moved" speed that fades by itself, added on top
   of the body's own movement (fighters overwrite their speed each step today), with a weight
   per body (too heavy to pull: the whip pulls you instead).

I. **What a weapon is, for the player and for enemies:** one main category (melee / ranged),
   tags from one known list, and its reach in metres (14c).

J. **The Lab, codex and HUD come from the parts.** Each part file shows its own Lab rows (like
   the kit's per-fighter tabs); a new weapon is files, and its Lab section, codex text and HUD
   readout appear with no code.

K. **A weapon check (test):** every weapon file is complete: actions set, tags known, a model
   in your hands and for friends, codex text, a cost the HUD can show, time-to-kill targets
   (tests/data/weapon_ttk.tres). A new weapon fails the tests until it's whole.

L. **Its look is data:** a model scene with its animations (fire, reload, swing, charge) and how
   it's held; friends see the same scene, smaller (friend_scale exists).

**Not built, but these shapes leave room for:** upgrades and mods (they change an instance's
copy), enemies carrying weapons, abilities as actions, more action slots, new deliveries and
costs as files.

**The biggest risk:** building too much before the game flow is known. So the SHAPES (A, B, D,
F, G) are decided now, because they're hard to change later; each delivery, trigger and cost is
built only when its first weapon needs it, and that weapon proves it.

### 14g. Order (replaces 14e; to agree)

1. **HitPayload + hits that move** (A, H): **BUILT 2026-12-13** (docs/hits.md; posture and head bonus join the payload with the weapon actions in step 3, items and moves later). enemies' hits, projectiles and your weapons read
   one payload; fighters get the movement layer. Feel unchanged, full suite passes.
2. **Holder, instances, events** (F, G): the holder BUILT 2026-12-13 (Arsenal + WeaponInstance; docs/weapons.md "The holder"); your own copy of each gun's numbers BUILT 2026-12-13; the weapon events BUILT 2026-12-13 (docs/weapons.md "Weapon events": used, charging, released, landed, blocked; "ended" comes with the first action that has a recovery, step 3). Friends' copy playing each weapon's own action needs the weapon's model scene with its animations (L), so it moves to step 3 with the actions; until then it plays its four moves. No stand-in numbers BUILT 2026-12-13: each weapon answers what it does to your view and speed (fov_mult, look_mult, move_mult, scoped); outside readers ask arsenal.held_stats(). **Step 2 done.** the Gun becomes only the guns' handler; everything
   listens to the shared events; friends' copy plays actions. Feel unchanged.
3. **Actions, triggers, costs** (B, D): **BUILT 2026-12-13** (WeaponAction files, docs/weapons.md "Actions"; payload per action and friends' copy playing actions wait for the first weapon with two hits / its model animations, steps 6-7).** today's guns and the sword described as actions (the
   sword keeps its own code behind its actions for now). Feel unchanged.
4. **Identity, Lab / codex / HUD from parts, the weapon check** (I, J, K). **BUILT 2026-12-13**: category (ranged / melee), weapon tags and reach on each file; one known tag list (resources/tags.tres) checked over every file; the codex line from the parts; the weapon check test (docs/weapons.md "The weapon check"). The Lab section and HUD readout already came from the files and handlers.
5. **The weapon test range** (14b 14). **BUILT 2026-12-13**: mode 14 "range" (scenes/levels/weapon_range.tscn): distance lanes 10-200 m, a group of four, heavy and light, two in water; every target a Range target part (scenes/level_kit/gameplay/range_target.tscn) showing each hit, damage per second, time to take out 100 and conditions; Fighter.hit_taken tells any listener what a hit did.
6. **Fire bow, bomb launcher** (projectile delivery, drop crosshair, your own blasts: 14b 11,
   12). **BUILT 2026-12-13** (docs/weapons.md "Arcing shots"): the Gun fires its action's shot file (no separate launcher handler: 14b 6 answered by the Gun); keys 6 and 7; the G explosive removed (G free; what goes there waits for the user); your own blasts throw you and never hurt you; the landing ring; bounces lose speed (`bounce_keep`). Ammo for both comes with the Gun (14b 10). Not playtested.
7. **Hammer, whip** (swing delivery from the kit's moves, pull). **BUILT 2026-12-13** (docs/weapons.md "Swung weapons"): the shared Swinger handler (14b 7: swings are SwingDef files + animations in the weapon's model scene, numbers in a MeleeStats Lab section; the sword keeps its own code); hammer key 9 (combo, charged uppercut launches, the overhead after it spikes); plasma whip (8 m lash builds Shocked, pull: light ones come, heavy ones take you); friends play each swing on their model. Number keys past 9 (14b 13) decided: no key, the weapon wheel and the mouse wheel reach it (whip). Not playtested.
8. **Chainsaw** (continuous, fuel or heat), **boomerang** (thrown-and-back). **BUILT 2026-12-13** (docs/weapons.md "Held swings and heat", "Thrown and back"): the hold-to-keep-going trigger (14b 8) is the Hold trigger on a swing (the Swinger runs its looping animation while held, SwingDef `repeat_every` hits again) with a heat cost (MeleeStats "Heat"; a swing can cost heat in one go); shots that come back (14b 9) are ShotDef "Coming back" (`returns_after`, turns back off a wall, caught at your hand) plus `pierce` (through what it hits, once each way), fired by a Gun; a new Recall delivery calls it back (right mouse). Chainsaw and boomerang have no number key (wheel). Not playtested. **Pistol** (user 2026-12-13: "note also a simple gun (pistol)"): **BUILT 2026-12-13** before step 7 (user: "Pistol first"), key 8, only files (no code). The weapon check now holds a gun's "tap" / "charge" tags to its trigger.
Items and moves as actions (E): when G is decided.
