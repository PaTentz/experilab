# How the fight kit was built (history)

The old docs/boss_kit.md, as it was on 2026-12-22, word for word: a diary of how the kit grew, and why. Much of it is out of date.
How it works today: [boss_kit.md](../boss_kit.md) and [bosses.md](../bosses.md).

---


The blueprint for the shared system that every NEW enemy is made with, from the plainest
street enemy to a five-phase boss. It sums up the boss talk of 2026-12-10 (the decisions
are the user's; the build plan and the Godot layout are proposals, written to be checked).

Today's bosses and enemies are left exactly as they are. The kit is proven on a test dummy
while it is built, then on a brand-new boss. What happens to the old ones is decided after.

---

## 0. Making a new enemy, step by step

1. From the project's folder: `godot --headless --path . -s res://scenes/enemies/_template/make_enemy.gd -- --lab-defaults gravedigger "The Gravedigger"`.
   It copies the small working enemy in `scenes/enemies/_template/` (it walks to you, swipes, lunges, dies) under the new name.
2. Open `scenes/enemies/gravedigger.tscn` in Godot. Click its nodes: each says what it's for (hold the mouse over it in the Scene dock). Put its look in `Body`,
   its animations in `Moves` (called like the moves' ids), its numbers and moves in the files in `resources/enemies/gravedigger/`.
3. A yellow triangle on the `Check` node: something is wrong with it, and it says what. It looks again each time you save.
4. Fight it: in the game's console, `fighter gravedigger`. Its name, its tabs in the Lab and its codex page come from its files
   (its def has to stay `resources/enemies/NAME/NAME.tres`).
5. The tests: `bash tests/run_smoke.sh --only=kit,secondshot`.
6. Only for a practice arena of its own: a scene in `scenes/enemies/arenas/`, a mode in `resources/modes/` with the next free id, its line in `Modes.LIST`, and that id in tests/smoke/systems.gd.

---

## 1. What we want (decided)

- **Hard and fair, Souls-like.** Even the easiest boss takes a first-timer 10 tries or more.
  Hard comes from reading the enemy, never from guessing or from what you couldn't see.
- **Four tiers, one kit:** normal enemies, stronger normal enemies, mini-bosses, bosses.
  They differ only in how much of the kit they use.
- **Any body.** Simple block brutes to intricate things (a swarm that builds shapes), small
  or huge, walking, flying or rooted. One fighter can be one body or many.
- **Phases: any number (2 to 5).** A phase can bring new moves, twist old ones, change the
  arena, or answer the way you've been fighting.
- **Reflexes** on human timing for the quick ones; **poise** for the heavy ones.
- **Hits that hurt:** damage per move, plus one Lab knob for all of it. Guide: heavy 40-60%
  of your health, medium 20-30%, light 8-12%. No single hit kills you from full health; only
  eating a whole combo can.
- **Feints and delays:** 1-3 per boss, mostly mid-combo, each with a held pose and a held
  sound you can learn. Never on a phase's first move, never a pure guess.
- **Breakable parts:** most bosses have at least one. Breaking one changes the fight for good.
- **The arena is designed with its boss** (boss design and level design go hand in hand).
- **Healing is open.** Every source becomes a switch to try (regen, flasks, rally, healing up
  close, earned orbs, parry heals). The kit never assumes one.
- **Dying:** instant retry (about 2 s), then a short screen: damage done, phase reached,
  time, what killed you, try count, best try. No penalty.
- **Your weapons and abilities will change.** Enemies never know a weapon or ability by
  name; both sides talk through one shared language (section 3).
- **Your defence:** perfect dodge and perfect guard always work and are the core skills.
  The untouchable start of a dash is a Lab switch, off by default.
- **Look:** simple block parts animated in the editor's timeline (like the guns), or more
  intricate bodies; moves point at parts by name, so a part can be swapped for a model later.
- **Tell sounds:** a recipe (as today's synthesised sounds) or a sound file.
- **Everything is editable data** (scenes, resources, animations), for the user and Claude.

---

## 2. How a fight plays (the loop the kit runs)

    sees you -> picks a move -> TELL (wind-up: pose, sound, off-screen warning)
             -> STRIKE (hit shapes live; it stops turning)
             -> maybe a FOLLOW-UP (a combo's next hit, maybe delayed or a feint)
             -> RECOVERY (your opening) -> picks again ...
    meanwhile: REFLEXES answer what you do (with a human delay, a chance, a budget)
               POSTURE fills from your good play; full = it breaks (your big window)
               PARTS break and take moves with them
               PHASES change the rules (and the arena) at set health marks

---

## 3. The shared language (player kit <-> fight kit)

Three small vocabularies. A new weapon or ability speaks them; every enemy understands them.

**What you DO: threats** (`ThreatReader`, exists). AIM, WEAK (aiming at its weak spot),
CHARGE, SHOT, CLOSING, SWING, DASH, SLAM, HOOK. To add: HEAL (drinking or healing),
LOB (a slow projectile: an arrow, a boomerang), BLAST (an explosion coming), BLINK (a
teleport), ABOVE (you're over it). New weapons and abilities declare which threats they
make; the reader stops knowing guns by name.

**What your hits ARE: tags.** Every hit carries tags: `melee`, `bullet`, `precise`,
`explosive`, `fire`, `parry`, `slam`, `hook`... and its own posture damage. A weapon lists
its tags in its WeaponDef; a move or item adds its own. Weak spots, armour and breakable
parts answer tags, never weapons ("cracks from explosives", "takes double from precise").

**What enemy moves ARE: flags.** Each hit of a move says what it allows: `parryable`,
`blockable`, `dodgeable`, `interruptible`, `unblockable grab`... Your side checks the flags
(your perfect dodge works on anything dodgeable). Today "can't dodge lava" is a name check
(`source == "lava"`); it becomes a flag.

**The hit itself: `HitInfo`** (one object, both directions): amount, posture damage, tags,
flags, where from, who/what (a name for the recordings and "what killed you"),
who dealt it (`by`), the conditions it builds up (`build`, docs/conditions.md), and whether it's a
condition ticking (`soft`: no shove, no shake).
`Combat.strike` builds one for every hit you deal; `player.take_hit(amount, dir, source)`
stays as a thin wrapper that builds one, so nothing old breaks.

---

## 4. The pieces (Godot layout)

Everything lives in `scripts/enemies/` and `scenes/enemies/`; data in `resources/enemies/`.

**A fighter = a scene + a definition.**

- `Fighter` (CharacterBody3D, the scene's root): health, the hit entry point
  (`receive_hit(HitInfo)`), the move runner, situations, phases. Tier-agnostic.
- `FighterDef` (.tres): name, tier, health, posture, its moves, its phases, its senses, its
  feel (intro, death, music levels). The scene points at it; the Lab tunes it.
- Children are optional components, found by name (the same rule as weapon scenes):
  - `Moves` (AnimationPlayer): one animation per move.
  - `Body` (Node3D): the parts you see; `BodyPart` nodes mark hurt shapes, weak spots,
    armour, breakables (each with tag rules and, if breakable, its own health and the moves
    it takes away when broken).
    **Hits on its body** (FighterDef `hits_on_parts`, 2026-12-21; the user: "smartly and carefully"): on = every hit of yours lands
    on its BodyParts, wherever they are as it moves, as the games we aim at do (hurt shapes on the bones, covering the body you
    see): the sword, fist, slam, dash and plunge count each part `part_reach` (0.15 m) bigger (`Combat.hit_capsules`,
    `ShapeMath.capsule_of`); your shots hit the parts exactly and fly on through its standing shape (`Combat.shots_pass`). Where it
    is for the ring, the hook and its bar is its body too (`Fighter.get_hit_capsule`: its lowest part to its highest). You
    still bump into its standing shape. Off (every other enemy for now) = one standing shape from its feet up. On for The
    Blade: in phase 3 his body hangs off the blade up to 2.4 m from where he stands (96% of the time he's open it was outside
    his standing shape). Test `hitparts`.
  - `HitShapes`: named shapes a move switches on during its strike.
  - `Mover`: how it gets around (`WalkMover`, `FlyMover`, `BurrowMover`, `DoorMover`; none = it stands where it is; a swarm or a giant
    gets its own mover, not a new fighter type).
  - `Senses`: sight (cone, range, light) + `ThreatSense` (reflexes).
  - `Posture`, `Warnings` (off-screen cues), `Feel` (hit reactions, hit-stop, finisher).
- **Many bodies:** a fighter can own child fighters (twins, a swarm's shards, a rider and
  its mount) that share or split its health; the brain runs on the owner.

**A move = `MoveDef` (.tres) + an animation in the fighter's `Moves` player.**

- When it may be picked: range band, angle to you, situation, phase, cooldown (its own, and
  the rest between moves), needs a part that isn't broken, needs an arena spot.
- How often: a base weight, raised or lowered by the situation (response curves); picked
  weighted-random among the allowed ones (never "always the best": some moves would
  never show).
- Its hits (`HitDef` each: the shared HitPayload, docs/hits.md): which hit shape, damage, tags, flags, conditions, push / lift / pull.
- Tracking: how fast it turns toward you during the tell, locked during the strike.
- Its tell: sound (recipe or file), warning on/off, a held pose for delays.
- Follow-ups: which moves can chain after it, with chances; delayed and feint variants.
- Shots: its volleys (docs/projectiles.md), fired by `shoot(N)` on its animation.
- **The animation does the timing** (as FromSoft's animation events do): method tracks in
  the move's animation call `tell()`, `strike_on("ArmL")`, `strike_off("ArmL")`,
  `recover()`, `shoot(0)`, `chain()`. Timing is edited on the timeline, not in code.

**The brain.**

- Situations (`Fighter.situation`, one word: what it's busy with): idle, fight, move, flinch, broken,
  held, home, dead (`Fighter.SITUATIONS` says what each is). It only picks a move in "fight".
- `MovePicker`: the weighted pick above.
- `Reflexes`: `ThreatSense` sees a threat (after its read time, if its chance rolls, if its
  budget allows), then picks from the reflex moves made for that threat (a sidestep for AIM,
  a backstep or counter for CLOSING, a punish for HEAL, a cut for HOOK).
- Habits: counts how you fight (distance, melee vs ranged, how much you move), not which
  weapon; a phase can switch on its answer to your habit.

**Body and phases.**

- `Posture`: a bar filled by posture damage (parries, counters, slams, charged hits, weak
  spots). Heavy fighters: big bar, slow fill, ignore light hits (no flinch). Light ones:
  small bar, quick refill, flinch. Full = broken: kneels or topples, takes extra damage,
  and the finisher opens.
- `PhaseDef` (.tres): the health mark where it starts, moves added or removed, speed, an
  opening move, arena events to fire, music level, the habit answer to switch on.

**The arena (designed with its fighter).**

- An editable scene that ships with its boss (replacing today's arenas built in code).
- `ArenaSpot` markers with a kind: perch, hook point, cover, drop zone, orb spot, spawn.
  Moves can ask for them ("leap to the nearest perch"). Indoors too: a leap lowers its arc
  under a ceiling, and a spot it can't arc to (behind a wall, under a roof too low) isn't
  picked (FighterLeaps.leap_height, can_reach).
- `ArenaPiece`: something that breaks or changes (cover, a pillar, a floor), used sparingly.
- Arena events: named changes a phase fires ("floor_falls"), set up in the arena scene.

**Readability (first person).**

- Every move hit has a tell sound and a held pose for delays (a test enforces it).
- Off-screen warnings only when a hit is about to come (Witchfire's lesson): screen-edge cue,
  top and bottom for behind you; never for enemies merely around. Allowed to hit you from
  behind, never without a warning. (How it looks: the UI talk.)

**Feel and spectacle.** Hit-stop on big hits (both ways), the fighter reacting to your
blows (by poise), impact sound and effects, the posture-break finisher, an entrance and a
death moment, music rising with the phases.

**Healing switches** (shared, not part of fighters): regen, flasks, rally, healing up
close, earned orbs (dropped by parries / posture breaks / broken parts at arena orb spots),
parry heals. Lab switches, mixable, set per place (city vs boss fight).

**Tuning tools.** Practice one move over and over (the old bosses had it: legacy/), jump to any
phase, see hit shapes live (the Lab's hitbox view exists: kit shapes report to it), per-
fighter stats from the run recordings (tries, what killed you, time), instant retry.

**Tests (automatic).** Every MoveDef: its animation exists, it calls tell/strike/recover,
its hit shapes exist, it has a tell sound. The picker respects cooldowns and conditions.
Reflex timing, posture fill and break, parts breaking and removing moves, phases switching.
HitInfo flags against dodge and guard. Every weapon's time to kill a reference fighter stays
inside a band (catches the next "the sword does everything").

---

## 5. Build order (each step tested and committed on its own)

1. **The shared language.** `HitInfo`; weapon tags in WeaponDef; `Combat.strike` builds a
   HitInfo and hands it to anything with `receive_hit`; `player.receive_hit` with the
   dodge/guard flags (`take_hit` becomes its wrapper, "lava" a flag); the dash's
   untouchable start as its own switch; the new threat kinds.
2. **The fighter core** on a plain test dummy: Fighter, FighterDef, MoveDef, HitDef, the
   move runner driven by animation method tracks, hit shapes, the picker, situations,
   WalkMover. A dev-only way to fight it: the console's `fighter <name>` brings any fighter
   in scenes/enemies/ in front of you, anywhere (`fighter move <move>`, `fighter ai on|off`,
   `fighter clear`). Built: scenes/enemies/test_dummy.tscn + resources/enemies/test_dummy/.
3. **Body:** BodyPart (tags, weak, armour, breakable), Posture, PhaseDef, Reflexes, habits.
   Built: BodyPart (+ PartBox: a body for your shots only, layer 64, so limbs sticking out
   of the body can be shot), Posture node, PhaseDef, ReflexDef + Reflexes node (read time,
   chance once per sighting, budget), Habits (close/far, melee/ranged, mobile/still; MoveDef
   .habit). Melee and explosions still find parts by the closest point on the body capsule.
4. **Readability:** tell sounds as data (recipe or file), warnings (after the UI talk).
   Built: SoundDef (a named sound, a recipe of SoundLayers, or a file; Sfx.play_def), MoveDef
   .tell (required) and .swing. Warnings: built with the fight UI (below).
5. **Feel:** hit-stop, reactions, finisher, entrance and death, music by phase.
   Built: the Feel node (FighterFeel: hit-stop both ways, flash, twitch, flinch by poise,
   entrance move, death animation, kill moment), MoveDef.hyper_armour, Posture finisher
   (melee on a broken fighter: x3, ends the break), FighterDef.music + PhaseDef.music
   (Music.fight / fight_over).
6. **Arena kit:** arena scene, spots, pieces, events.
   Built: FightArena (root; fighters come in at SPAWN spots; Events AnimationPlayer = named
   events, fired by PhaseDef.events or ArenaPiece.event_on_break), ArenaSpot (START, SPAWN,
   PERCH, HOOK, COVER, DROP, ORB; switchable), ArenaPiece (AnimatableBody3D: breakable,
   set_there), MoveDef.spot + spot_pick and the leap() method. Console: arena <name>, arena
   event <name>, arena clear. scenes/enemies/arenas/test_arena.tscn.
7. **Healing switches, the retry screen and stats** (after the UI talk), the weapon test,
   jump-to-phase.
   Built from it: the fight UI (UI talk 2026-12-11, researched: Witchfire's warning system,
   Sekiro / Wo Long posture, Doom Eternal's stagger flash, Cuphead's death card). FightUi
   (scripts/ui/fight_ui.gd, in main.tscn UI): boss bar bottom centre (or top: Boss Bar At Top) with phase notches and
   a draining chip (mini-boss: smaller), PhaseDef.title renames it; posture bar under it,
   only while it builds, orange pulse near full, gold while broken; small bars over normal
   enemies for a while after a hit; off-screen warnings during a wind-up within reach (now on the ring, 5i;
   Settings "attack warnings" + the Lab knob). On the body: FighterFeel.danger()
   (the "danger" sound and a red burn for unblockable/unparryable wind-ups, 5h), broken_glow (gold
   pulse = finisher window, no word), BodyPart.cracks_at (crack shader before it breaks).
   Death screen: FightArena counts tries per arena (this session), freezes you, shows TRY n,
   how far you got on its bar with phase marks and your best, "Killed by: <MoveDef.label>";
   after retry_delay (1.5 s) jump / click = a fresh arena, e = leave. A win shows tries and
   time. Healing switches built (Healing node on the player, Lab section "Healing"; every heal
   goes through Healing.give): rally (lighter part on your bar, won back by hitting), parry
   heals (on by default, as before), finisher heals, hard damage (closes off the top of your
   bar, then opens). Defaults keep the game as it was.
   Weapon test: tests/data/weapon_ttk.tres (TtkTargets: reference enemy 1000 health, guns
   from 10 m, the shotgun from 5, the sword from 1.6; a time range per weapon). The kit smoke
   test fires every loadout weapon for real (Gun.trigger_held; the sword slashes as soon as it
   can), standing still, body hits, game time (hit-stop not counted); outside its range, or no
   range, fails. 2026-12-11: sword 18.7 s (standing still: 60% damage), rifle 15.8, shotgun
   16.4, sniper 26.9 (rail: not in the loadout, no range yet).
   Skip to a phase: Fighter.skip_to_phase(n) (its mark, opening move, arena events); console
   "fighter phase <n>", "arena phase <n>" (FightArena.practice_phase: every try and retry starts
   there, 1 = off; the boss bar says "practice: phase n"). Step 7 done.
8. **Kit fights are real modes** (systems plan #5, 2026-12-11, before the first new boss):
   - **ModeInfo**: its `scene` is a FightArena scene (a Level for a mode without a fight), and the run
     builds it. Its main fighter is the mode's boss. Its `fighter` (the main
     FighterDef) is what the codex, the death line and the door read.
   - **Kit bosses keep their info in their own files**: FighterDef `subtitle`, `about`, `hurt`,
     `phase_text`, `death_title`; MoveDef `codex_tell` and `codex_answer` next to `label`. The codex page is
     built from these.
   - **The run** (Run) still owns the mode: door trips, Progress (beaten, fights), best times,
     recordings. The arena runs the fight inside it.
   - **The user's picks (2026-12-11):** the 3-2-1 when you come in, but a retry from the death
     screen skips it. Death and win both use the fight UI; the old top bar, clock and end screen
     stay hidden. Tries, best progress, phase and time are saved between sessions
     (user://fight_records.json).
   - **Leaving:** "leave" on the death screen goes back to the hub you came from; with no hub,
     it restarts the mode fresh. Backspace restarts as everywhere.
   - **The old bosses and enemies are gone** (2026-12-13, the user: all replaced by the kit;
     kept in legacy/ for reference, git tag old-content). The HUD boss arrow, the sky, the
     sounds and the run's recording read the kit boss from the arena (name, health, phase).
   - **Offline only for now.**
   - The test dummy is mode 12 ("dummy"): in the Lab's PLAY list and the console, no door in
     VERTIGO. The tests prove the door route.
9. **Then** the first new boss, designed with its arena, and tuned by playing it.

## 5b. Many fighters (2026-12-14, fix-first part 1)

The kit was proven on one fighter in one arena. Before new enemies it was made ready for
crowds out in a level:

- **One list:** `Fighters` (scripts/enemies/fighter/fighters.gd) holds every kit fighter, with
  joined / left / died events. Rip it out, the style meter, the fight UI, the Lab, the loadout
  and the console read it (no tree searches, no polling). A new fighter of a kind joins the
  Lab's tabs without rebuilding them.
- **The group rule:** attack tickets (Lab > Enemies > All enemies > enemy_attackers, 3; each attack
  takes FighterDef.attack_cost, 0 = a boss never waits, one alone may always attack); the ones
  waiting keep wait_distance further out; they keep `spread` apart; one that notices you calls
  the idle ones within enemy_pack_range (`joins_pack`).
- **The encounter owns the fight:** the music follows the fighters (`Fighters.music_check`:
  the strongest one fighting with a track; a group's music over theirs; a phase's still wins);
  a fight's end clears only what its own fighters fired and left (`Volley.clear_all(tree,
  owners)`).
- **Awake levels and giving up:** not fighting and far from every player it sleeps
  (sleep_beyond) or thinks a few times a second (dozing_beyond); once it fights you, you get
  give_up_range from its home and it walks back (situation "home"; never in an arena).
- **Movers answer the ground questions:** `Mover.airborne` and `Mover.distance`; the base
  Mover is rooted (a fighter with no Mover gets it); `FlyMover` flies at `height` over where it
  heads, isn't "in the air" for flying.
- **Enemy group part:** scenes/level_kit/enemies/enemy_group.tscn (EnemyGroup): which fighter, how many,
  trigger (START / NEAR / CALLED), out of sight, respawn, music, its EnemySpot children as
  places. It is their encounter (music, clearing, `cleared`). See docs/level_parts.md.
- **Data:** habit reading in FighterDef; each body's move animations in its own library
  (resources/enemies/anims/), shared by every enemy on that body. A crowd's hits freeze the game
  at most once per enemy_hitstop_gap; the kill moment only for mini-bosses and bosses;
  chilled ones flinch, recover and leap at their pace; path queries spread over frames.
- **fighter.gd split:** what it's busy with, its moves, what hits it and its phases stay in it; every other job has a file beside it
  (its header lists them).
- **Tests:** the smoke section `crowd` (tests/smoke/crowd.gd).

## 5c. What HASP brought (2026-12-15, the first new enemy)

HASP is `scenes/enemies/hasp.tscn`, its files in `resources/enemies/hasp/`, its arena
`scenes/enemies/arenas/hasp_arena.tscn`, mode 15 ("hasp", in the Lab's PLAY list). Its design:
docs/design/enemies_and_bosses_talk.md. Everything it needed is a shared piece any fighter can use:

- **Circling** (FighterDef `circle_speed`, `circle_turn`): between attacks it goes round you at
  its keep_distance, turning back now and then or at a wall; loses sight of you = comes looking.
- **Out of your reach = out of your sight** (`hide_out_of_reach`): you're higher than any of its
  attacks reaches (MoveDef `max_rise`), so it waits where you can't see it.
- **A leap at you** (the animation calls `leap_at_you(time, height)`; MoveDef `leap_lead`,
  `leap_far`, `leap_skid`): aims where you're heading, then can't turn; a wall stops it; a miss
  skids past you, a hit bounces off.
- **Its moment** (ReflexDef `waits_turn` + the threats "You land", "You dash (any way)", "You hook
  anything", next to "Healing"): an attack as an answer, by the same rules as its other attacks
  (range, sight, cooldown, tickets). MoveDef `patience`: how long it waits before attacking anyway.
- **The knock-down** (MoveDef `knock_down`, BodyPart `knock_at`): that much damage on that part
  during the move (warning and attack, all hits added up, each move from zero) drops it.
  `parry_down`: the same for your perfect guard. `after_down`: the move it gets up with.
- **Again after a miss** (MoveDef `after_miss`, `after_miss_chance`): an attack that missed can go
  into another at its chain() point, once, if that one can reach you.
- **A messy death** (FighterFeel `death_pieces`, `death_sound`, `death_shake`, `death_color`,
  `death_bits`; `Fx.shatter`): the body's own meshes fly apart the way your last hit went. At most
  48 pieces at a time.
- **The clean cut** (Lab > Hits & kills > When you kill with the sword; `Fx.cut_apart`, `BodyCutter`): killed by a blade, a body
  falls in two along the swing, at once and without the burst. Nothing to set on an enemy, but its body must be made of simple closed
  shapes (boxes, cylinders, balls). A weapon that slices gives its hits a cut: `Strike.cut = BladeCut.make(...)`.
- **The punch kill** (Lab > Hits & kills > When you kill with a punch; `Fx.throw_body`, `ThrownBody`): killed by a fist (a punch, a hook
  punch, a parry with it), a body flies off whole and breaks on what it hits, its sound, shake and burst there. Nothing to set on an
  enemy. A hit that should throw a body: `Strike.throws = the way`.
- **Being shot:** limbs outside the Shape capsule need a BodyPart of their own, or your shots go
  through them. A WEAK part always shows as a critical.
- **Waves** (FightArena `waves`, `wave_gap`): the fighters list comes in groups; won at the last one.
- **StiltLegs** (scripts/enemies/bodies/stilt_legs.gd): two long legs whose feet stay planted and step. The
  moves animate four numbers (fold, trail, splay, kick).
- **StateLight** (scripts/enemies/fighter/state_light.gd): one light that says calm / warning / open / dead,
  read from what the fighter does (no move has to set it).
- **Careful, animations:** two method keys at the same time on one track: the second REPLACES the
  first. Keep them a hair apart.
- **Careful, resources:** never give an inherited exported number another default in `_init`: Godot
  leaves a value equal to the parent's default out of the file, so it loads as the other one.
- **Tests:** the smoke sections `hasp` and `haspmode` (tests/smoke/hasp.gd).

## 5d. What the Winch brought (2026-12-15, the second new enemy)

`scenes/enemies/winch.tscn`, its files in `resources/enemies/winch/`, its arena `scenes/enemies/arenas/winch_arena.tscn`
(the Pit, 5e), mode 16 ("winch"). Shared pieces:

- **Tether** (scripts/enemies/special/tether.gd): a child named "Tether" ties its fighter to another one. It drags that one off
  after a leap that missed, reels it in when it's thrown up (`thrown_up`, whatever threw it), snaps when that one is
  knocked down or parried, and flies its own fighter over the others. All its numbers are in the Lab ("NAME: cord").
- **Being moved by others** (Fighter): `tow(v)` each tick, `drag(way, metres)`, `grabbed(time)`, `fall_open(time)`,
  `get_up()`.
- **Ended by one kind of hit** (FighterDef `dies_to` tags, `dies_to_heal`).
- **A knocked-down flyer falls** (FlyMover) and flies off again once it's up.
- **Tests:** the smoke sections `winch` and `winchmode` (tests/smoke/winch.gd).

**A condition can light the whole body** (`ConditionDef.glow` -> `Feel.mark_glow`), fading as its time runs out, with a
ring beside the health bar running down. First used by the pistol's mark (2026-12-15).

## 5e. What the skinless ones and the Pit brought (2026-12-16)

HEADSMAN, FAMILY REUNION, UNDERTAKER, HIDE: `scenes/enemies/<name>.tscn`, bodies in `scenes/enemies/bodies/`, files in
`resources/enemies/<name>/`, modes 18 and 20 to 22. Their shapes are made by `tools/bodies/*.js`. Shared pieces:

- **The Pit** (`scenes/enemies/rooms/pit.tscn`): the one test room of all the kit enemies; each arena is that room plus its spawns.
  Change it there and it changes for all. Walls are closed all round, five floors, two perches at 28 and 30 m.
- **No floor is safe** (`FighterFloors`): a walker comes to your floor by the ramps; FighterDef `jumps_floors` lets it leap up that
  many metres (down: any height). It only leaps to where it can walk on from, steps over a low lip, leaps out of a corner it is
  stuck in, stops at an edge and doesn't dodge off one.
- **AirPath**: what flies finds its way round floors. Made once per level, a little each tick; too big a level (VERTIGO): straight, as before.
- **BodyPart** `drops_it` (broken, the fighter falls open that long) and `grows_back` (whole again after). **BurrowMover** goes under the floor; only a
  slam or an explosion reaches it there.
- **MoveDef**: `needs_way` (a charge wants floor all the way), `wall_crash` (down after running into a wall), `only_unseen` and `caught`
  (attacks only unseen; looked at in the wind-up it drops). **FighterDef**: `stays_behind`, `cuts_off`.
- **Your speed** (`Foresight`, 2026-12-16): where you'll be in a moment, worked out once a tick for everybody: along the curve
  you're on, climbing and falling; further ahead, the lap you keep running. FighterDef `keeps_up` (it goes faster when you do, by this
  share), `gets_ahead` (too fast to catch: it goes where you'll come by, beside your way, never in it), `aims_ahead` (it picks and
  aims attacks for when they land). MoveDef `leap_lead_up`, `keeps_coming` (it winds up on the run). All 0 = as before.
  Shots that lead you use it too, and a lobbed one counts its own fall. They and the Gaze never aim under the floor you're about to land on
  (`Foresight.over_floor`, 2026-12-20).
- **Patrols** (`FighterPatrol`): a Path3D under an EnemyGroup, under one EnemySpot (only who stands there), or Fighter `round_path`. FighterDef `round_speed`, `round_view`.
- **Gaze** (`scenes/enemies/special/gaze.tscn` under a fighter, named "Gaze"): its eyes as a light. Not fighting, it sweeps the place, and only that
  light finds you (`searches`; off = it sees like anyone). A move whose hit names the shape "Beam" burns with it: thin red rays while it winds
  up, where you'll be `ahead` seconds later, then the beam, turning after you at most at `chase_speed`. Who it catches is told to every enemy
  within `tells_within` metres. HitDef `again_after`: a hit that stays on hits again every so many seconds (0 = once).
- **What hatches** (ShotDef, group "Hatching"): `hatches` (a fighter's scene), `hatch_count`, `hatch_most` (alive at once for each one that throws),
  `hatch_dies_with_it`. `Brood` keeps who came out of whom. They don't count for the fight being won. Their settings are in the Lab with none alive.
- **An enemy's shot can be shot** (ShotDef `shoot_size` over 0): it bursts in the air (`bursts`). `back_straight`: sent back, it flies straight, not in its lob.
- **HatchedInside** (a node under a fighter): its own shot sent back into it hatches in there, bites it and holds it open for `open_for` seconds.
- **LegSkirt**: many legs in one mesh, each stepping by itself (one draw). The mesh's colours say which leg and how far along it (`many_legs.gdshaderinc`).
- **DoorMover**: it doesn't walk. It stands in a wall, a floor or a ceiling beside where you'll be in a moment (`come(f, ahead)`), and is nowhere
  between its attacks. Before a fight it's in the surface nearest to its EnemySpot: put the spot about 1 to 3 m out from a wall.
- **Doorway** (a node under a fighter with a DoorMover, named "Doorway"): the knocks, the opening, the breath, the arm's swings, the way through to
  another door (never further than 40 m), and being shut by a fist, a blade or a parry.
- **Player `draw_in(v)`**: pulls you along `v` (m/s) for this frame. It bends your way, it never takes any of your speed.
- **LoosePiece**: a piece of a dead one that falls, rolls and goes away (WITNESS, DEEPMOUTH, KNOCK).
- **FighterDef `blocks_you`** ("Solid To You"): off, you run through it and lose no speed. For small ones.
- **FlyMover `berth`**: it keeps its middle this far from walls and floors (for something wide).
- **FightArena `at_once`**: how many may attack together in this fight (tickets), as an Encounter's.
- **FightArena `hunts_after`**: they know where you are after this many seconds. -1 = only once they see or hear you.
- **Level `nav_radius`, `nav_height`**: how wide and tall the walkers of a level are. A ramp that meets a floor at a slant needs a
  landing in line with it, or walkers can't get over the corner.
- **Sounds are built ahead** (`Sfx.warm`, on other threads, when the first of a kind appears). Built as they first played, they were a
  hitch of up to 25 ms.
  A sound is kept by what it's made of, so a fight loaded again doesn't build it again.
- **A sword kill is cut on other threads** (`BodyCutter.Work`): a copy of the body stands there for a frame or two meanwhile. Not as hurried
  tasks: drawing waits for those.
- **An enemy thinks 10 times a second between its attacks** (`Fighter.think_gap`, Lab > Enemies > All enemies > Time Between Thoughts; on trial
  since 2026-12-19, 0 = every tick, as it was; a boss always every tick). Only where it walks: `Mover.keep_going()` takes it on meanwhile (a
  mover without one thinks every tick). Turning, its reflexes and the moment of its next attack stay every tick. Saves about 1 ms a tick
  with 30 of them.
- **The Lab's enemy tabs** (`LabEnemyTabs`) aren't built anew in a fight: a kind whose last one died is set aside, a new kind adds its own, and
  opening the Lab builds them in order.
- **Tests:** `headsman`, `reunion`, `undertaker`, `hide`, `choir`, `witness`, `deepmouth`, `knockdoor`, `skinlessmode`, `pit`, `partsettings` (tests/smoke/skinless.gd); `foresight`, `yourspeed`, `ahead`, `lob`, `round` (tests/smoke/speed.gd).

**The Pit, cut out of rock (2026-12-16).** Same floors, ramps, pads and heights; the walls are one Whole ("Rock", baked into
assets/models/levels/pit_rock.res: move a piece, Bake again). Bays, buttresses, a broken corner with daylight, passages under
the gallery, ledges filled in underneath; iron bridges only over open air. Enemies start where they did, but HASP's second
one (3 m nearer the middle: its old spot is inside a slope now). A won fight fires the level event "fight_won".
A wall you run along at speed never turns more than about 40 degrees at once: scoops and swellings are arcs (big cylinders set
into the wall), no square alcoves. Square ones stopped a wall run dead. The test "pitwalls" measures it.

## 5f. What CHOIR brought (2026-12-16)

- **Taking turns** (`FighterDef.take_turns`, `turns_within`): at most this many of a kind wind an attack up at once, the one that waited
  longest next. On top of the tickets. A turn is over as the attack leaves it (RECOVER), so the next one starts while the last is letting go.
- **What it holds bursts in it** (`InnerBurst`, a node under the fighter): hurt in its wind-up, or hit by a shot you sent back, it goes off
  inside: damage to itself, to the enemies near it, never you. Its look is a BurstLook, its own Lab sections, `enabled` switches it off.
- **Voices** (`FighterDef.voices`): the pitch of each one's warning, swing and shot sounds, in the order they come.
- **Leading you in the air** (`VolleyDef.lead_up`): how much of your climb or fall "Lead you" counts in. It was always 4 m/s; that's still the default.
- **Room overhead** (`FlyMover.room`): how far a flyer's feet stay under a ceiling. More for a tall one.
- **A body that comes apart its own way**: the rig hides the whole glass and shows its shards as `died` fires; `Fx.shatter` then throws
  what's visible. A shard's mesh is centred on its own node.

## 5g. What the first boss brought (2026-12-18)

Its first body only (scenes/enemies/blade.tscn, resources/enemies/blade/, tests/smoke/blade.gd). Its moves, animations, sounds, cuts and floor stab are files you change
in Godot; there's no other source of them. (`tools/bodies/first_draft.js` writes first drafts of a new enemy's from numbers, and never touches a file that is there.) New pieces anyone can use:
- **Long shots** (ShotDef `long`, `slant`): a cut flying at you, metres wide. It hits and is parried anywhere along it (`Projectile.nearest`), and
  meets you as tall as you are: slide under it. Its look is a ShotBody with its own `material` (shader instance uniform "colour").
- **VolleyDef `aim_up`**: how high on you it aims.
- **Habits "parries" / "dodges"**: how you get out of its blows. Follow-ups answer habits too, not only a string's first move.
- **MoveDef `after_miss_times`** (how many misses in a row lead on) and **`step_stops_at`** (its step with a swing ends this near to you).
- **VolleyDef `past_you`** (you're nearer than where the shot starts: it flies on past you) and **`most_coming`** (not fired while this many are still
  on their way to you). MoveDef `keeps_coming` goes above 1 (it
  bursts in) and `comes_to` says how near it comes while it winds up.
- **FighterDef `rip_most`**: the most one rip takes. `keeps_up` goes above 1: faster than you.
- **Weight when turning** (FighterDef `turn_ease`, on for every enemy): it speeds up into a turn and slows out of it, and comes round to where it
  leaps instead of facing it in one tick. Without it every one of them twitched when you dashed past (the user: "the body of the boss looks jittery",
  "the other enemies had that problem too"). It also slows into its place while winding up. Test: `turninground`.
- **BladeTrail** (scripts/enemies/bodies/blade_trail.gd): the sheet a swung blade leaves, another colour when you can only dodge it. Has a switch.
- **BladeRig**: where the blade points is two numbers (yaw, pitch), keyed by the move; every move starts from where the last one ended.
- The round room has its own stone since 2026-12-19, nearly black, so the pale boss stands out (assets/materials/blade_room_wall.tres and _floor.tres). Bake it again after
  changing its blocks or surfaces (its Rock node, Bake).
- **The round room** (scenes/enemies/rooms/round_room.tscn): plain, closed, 64 m across, walls to run on.

## 5h. What the colour of an attack means (2026-12-18)

Red = only dodge. Anything else can be parried, when it glints white. One file: resources/ui/attack_colors.tres (AttackColors; Lab: Enemies > Attack warnings).
Nobody picks these colours by hand: the flags of the hit decide (UNBLOCKABLE or UNPARRYABLE = red).
- **Bodies:** the whole body and its weapon burn red from tell() until the blow is over (FighterFeel.danger). A StateLight turns red by itself then.
- **Shots:** one you can't send back is always red, whatever its file says (Shot.shown_color).
- **The ring** (5i), for attackers, the boss and shots: white or red.
- **Light blue = a boss lies open, hit it now** (2026-12-20, the user: "i want a more general indicator for when a boss is open"): its whole body is lit for exactly as long as it's
  knocked down, fainter as that runs out; a deep cut ends it, for those who have one (5k). Every boss and mini-boss gets it by itself (`Fighter.shows_open`, `FighterFeel.lies_open`), no normal enemy, and not the pause
  after its own attacks. A parry the rally answers (5r) doesn't light it. Settings: `open_light` (switch), `open`, `open_strength`. Test `openlight`.
- **The edge fills with light before a white one** (2026-12-20, the user: "what could we do to improve the "telegraph" visual of the "white" attacks?", "Build it"):
  from the start of the wind-up of a blow you can parry, aimed at you, a soft line of light creeps along the edge of what will hit you, from its root
  out, brighter as it goes, and is full as it glints (a cut off a swing or from far: full as it leaves the blade); then it goes in 0.12 s. The glint
  is still when you parry. Never on a red one. Every enemy by itself (`FighterParryWindow`, `EdgeLight`): a weapon with Root and Tip markers (as
  its trail uses) gets it along them, anything else along the long side of its hit shape. Settings: `edge_light` (switch), `edge_strength` (0.8).
  Test `edgelight`.
- **A new enemy or shot you can parry:** don't make its warning light or its colour red. The test `attackcolors` says so for every one of them.

## 5i. The ring: what you can't see (2026-12-18)

One ring round the crosshair (ThreatRing, scripts/ui/threat_ring.gd; Lab: Enemies > Attack warnings), read as if you saw yourself from above: up = in front,
down = behind, however you look up or down. It replaced five things that followed two different rules: the boss arrow, the arrows for shots, the glow at the
screen's edge, the small arrow by the crosshair and the red arc for hits.
- **Purple = the boss**, whoever has the big health bar (FightUi.focus): wider and thicker the closer, the whole circle right over or under you, gone while you see
  it. The same for every boss: a new one gets it by itself, and nothing in its files changes it.
- **Light blue = the boss, and it lies open** (5h): the same mark, until it gets up.
- **White / red = an attack from where you don't look**, by its flags (5h): the boss's own mark turns that colour; another enemy gets one only while it attacks (the
  nearest three); a shot or a flying cut gets its own, outside.
- **One Mark Per Side (a switch, on):** always the same mark, only its colour changes. What comes from the same side is one mark, where the boss is if it's one of
  them, in the most urgent colour: red, white, yellow, purple. A second mark only for another side. Off: shots have a thinner mark outside, as first built.
- **Where you got hit from, yellow: off** (the user: "i dont think it was good"). A switch; with one mark it's only a flash, never over white or red.
Something special a boss needs to say, it says with its body.

## 5j. Answering the dodge you just used (2026-12-18)

An enemy's next attack can answer the last thing you did to get out of the way: a dash, a jump or a slide. Anyone can have it:
- **LastDodge** (scripts/enemies/reactions/last_dodge.gd) sees what you did, from outside: never your keys, never what you're about to do.
- **MoveDef `answers`** = "dash" / "jump" / "slide": the move made for it (weight 0, in nobody's follow-ups). `times_to_landing`: its wind-up is drawn out or
  hurried so the blow falls as you land (Foresight.lands_in).
- **FighterDef `answer_chance`** (0.6: you can't be sure), `answer_delay` (0.2 s: it needs a moment to see it), `answer_within`. Each dodge is answered or let be once.
  It answers at a string's next swing (chain()) or when it's rested.
- **`plant()`** in a move's animation: from here on it strikes the spot it meant to, wherever you go. Every answer needs a way out; this is the air dash's.
- **Floor stabs** (StabDef, FloorStab; `stab(0)` in the animation, MoveDef `stabs`): blades in a line out of the floor across where you'll be. The floor fills with red
  and red light stands up out of it as high as they'll reach, half a second before.
The first boss: dash = it's there as your dash ends (parry, or dash another way); jump = it cuts where you land (parry, or dash in the air); slide = the blade comes
up out of the floor ahead of you (jump out). Test: `bladeanswers` proves each hits you if you just go on and each way out works, at the default speeds and the user's.

## 5k. Only the right answer hurts it, and it parries you (2026-12-18)

All of it is on FighterDef, off for everybody unless set (the first boss has it):
- **`unearned_damage`** (0.33): a hit while it isn't open only scratches; `scratches_dont_heal`: no rally from it. What you send back at it always counts in full.
- **`opens_for`** (1.4 s): your parry opens it, a shot of its own sent back on time too; a dodge never does (user, 2026-12-19: "no the dodges should NOT open it"): it stops, its cuts in the air and floor stabs are gone.
- A shot of its own sent back on time opens it too when it hits (Projectile.sent_well: a perfect guard or a punch parry; a guard that was just up, or a slash,
  sends it back but doesn't open it).
- Open = your hits do their normal damage, all of them, for as long as it's open, and win back what a hit normally does (user, 2026-12-22: "when he is open it means he eats normal damage. not EXTRA
  DAMAGE"). The first boss is this. It gets up each time with another move.
- A perfect guard hits like one normal slash, your speed counted (user, 2026-12-22): a shot sent back (`Projectile.slash_damage`, each shot one slash) and a blow met on your blade (`SwordGuard._hit_back`),
  in full on everybody, open or not; the blow's lands once your parry has opened it (else it knocks a leaping hasp down its own way) and without the bonus some take while open (tag "guard hit"). BladeStats `perfect_shot_slash`, `perfect_blow_slash`, both on; off = as it was (the shot's own damage times `perfect_damage_mult`; a blow: nothing). Test `guardhits`.
- **`deep_cut`**, **`deep_cut_heals`** (0 = off, the first boss; the Bride and the Groom still have 90 and 25): the first cut or rip into the opening takes at least that much and gives at least that much
  health back, and ends the opening.
- **`guards_after`** (2 unearned hits within `guards_within`): its guard comes up as soon as its blade is free: `guard_move`, whose animation calls guard_up() and
  guard_down(). It catches blades, fists and shots from in front (HitResult.warded; the sword stops dead: Sword.caught). `guard_answer` = the swing back, always one
  you can parry. `guard_sends` = what shots come back as. Not caught: blasts, slams, what you send back, anything from behind.
- Its guard answers you attacking it, never an old cut: two cuts are one guard; against a blade only within `guards_near` (6 m) and only while it sees you coming or
  swinging (ThreatReader); stop for `guard_patience` (0.25 s) or step back and it drops it and attacks. Shots it guards against from any distance.
- **`parries_hook`**: it knocks your grappling hook away whatever it's doing, unless it's open (`FighterGuard.parry_hook`; the first boss shows it: BladeRig): the hook holds on to nothing, doesn't
  pull you, and comes straight back. The hook's aim help doesn't go for it then (aim beside it and you hook what's there), and no catch is shown on it. Open, the hook
  catches and pulls you in. Test: `bladehook`.
- **The blade drags the body** (BladeRig `dragged`, 1; 0 = the stiff body it had): the blade's place is worked out first, then the shoulder, chest, hips and feet come after it,
  each a moment later and a little too far (`_trail`), and an arm pulled straight pulls the body (`_pull`). It never moves where the blade is, so hits stay as they are. Its left
  hand loses its grip when the blade gets out of reach. Poses are joined with curves (cubic tracks), not straight lines. FleshRig `_ease_foot`: any body can
  soften its feet. Test `bladebody`: the blade stays put, the body is late, nothing shakes.
  The sway of its run comes on softly too (from standing into its sidestep it used to be there in one tick). Measuring a body: its Fighter updates it every other tick when it's over 20 m
  off and behind you (`body_step`), so leave those ticks out.
- BladeRig `elbow_fwd`: the blade across its body. Signals: opened, cut_deep, guarded (also in the recordings: deep_cut, boss_guarded).
Test: `bladeearned`.

## 5l. A cut that opens the floor (2026-12-19)

Any enemy's flying cut can leave a burning line when it misses you: ShotDef `slit` = a SlitDef (resources/enemies/slits/), CutSlit is the line in the level.
- It's cut as the shot flies, where its lower end goes through the floor, and up the wall it ends on, as high as it's long. Then it burns for `warn` (1 s), filling up like a floor stab,
  with red light as high as the blades will reach (`height`). Blades come up through all of it at once, one blow: a jump over it or a dash at the last moment gets you out.
- The cut got you, was stopped, or its fighter was opened: the line goes out (`put_out`), only the scar.
- Standing on one that burns and not seeing it is a red mark on the ring. Scars never hurt; the newest `scars` (24) stay, also when the fight ends (Volley.clear_all with owners), and go with the next one.
- One line at a time: until its last one is a scar, a fighter doesn't do a move that cuts another (`Fighter._without_lines`).
- `on` is its switch. The first boss has it on its red tall cut (blade_line.tres, 50). Test: `bladeline`.

## 5m. Shapes drawn in the air (2026-12-19)

A long shot (ShotDef `long`) has a `shape`: a line, a cross (two cuts), a ring (a wheel, `long` wide). It hits only along its edge: a hole in it is a hole.
- `draws`: seconds it hangs where it's fired, being drawn (all there after 0.7 of it), turning to where you'll be. It does nothing until it flies. Its fighter is opened or dies: it's gone.
  Key `shoot` where the drawing starts, and let the arm follow; the push that sends it belongs `draws` seconds later. The Lab's reading time counts it.
- VolleyDef `level`: it flies level, at the height it starts, however high you are.
- A cut sent from far off (no hit of its own) glints and is parried like one off a swing (`Fighter.swing_of`).
- The first boss draws three, only from 14 m or more: a pale cross (25: parry it, or stand between its arms), a red wheel (50: through its middle), a red cut as wide as the hall
  (50: over it, or dash through; not under it). Test: `bladeshapes`.

## 5n. It learns your dash side (2026-12-19)

FighterDef `dash_habit_after` (0 = never; the first boss: 3) + MoveDef `at_your_dash` (a VolleyDef; on its two red cuts: `volleys/blade_side.tres`). LastDodge measures every dash from outside (from where, how far, how
long); `Habits.dashed()` keeps your last 5 to a side (left or right as you face it; a dash at it or away from it doesn't count) and forgets them after `habit_memory`. Once `dash_habit_after` of them went the same way, and at least
70% of all, `dash_side()` says how far and how long yours go. Then `FighterAnswers.cut_your_side()` sends the second volley right behind the first, to where that dash would end, timed to be there as it ends. Not if a wall is nearer
than 3 m on that side. So: the same side again = 50, the other side or standing out of the first one's way = nothing. A phase or the def has to switch on `answers_habits` as well. The second cut is `Shot.aside`:
it doesn't count as coming at you and leaves no burning line. Test `bladeside`.

## 5o. A phase that cuts the floor out (2026-12-19; one whole piece since 2026-12-20)

PhaseDef `last_act` (a LastActDef: `resources/enemies/blade/ending.tres`; Lab: F1 > Enemies > The Blade > breaks the floor) + a `LooseFloor` node in the arena, at the middle of a round floor, its top at the same height + the next place in FightArena `places`
(the first slot = phase 2). At its health mark `LastAct` plays it: limp, to the wall, once round, to the middle, then the whole round piece (`cut_radius`, 30 m; the hall is 32) goes down with you both standing on it, it gets dark, and `FightArena.turn_into()` swaps the place.
You both keep your places on the floor, and its scars come along. Nothing takes it under the mark in one hit (`HealthComponent.stops_at`). Switched off: you're both down there at once, at START and SPAWN. In an arena without that place the phase never comes.
While it runs: `FightArena.in_interlude`, nothing hurts you or it (`Fighter.steps_out()`, `comes_back()`, which comes only once you see again), the run's clock stands still, its shots and lines are gone.
LooseFloor: `come_loose()` hides the level's floor (everything in the Level made of `floor_look`) and shows the piece, the rim that stays at the wall, and the shaft; `falls()` lets it go; `moves()` takes it down a tick, up to the speed the walls have in the next place, and LastAct moves you as much (not on a rope or a wall).
The piece's points are in world places, so the stone's pattern stays where it was (`rides`). Test `bladeending`.

## 5p. Its hall, and its way in (2026-12-19)
A boss can come in by itself instead of the 3-2-1, and its hall can keep the cuts it leaves.
- **Its way in** (`FighterDef.way_in`, a `WayInDef`; `WayIn` plays it): two cuts of light from behind the wall, the stone between them bursts in, it stands in the light, leaps to its place, and the fight is on. 3 s the first time, 1 s after a death.
  You can move all the time; until it's in, nothing hurts it. It finds the wall behind its SPAWN spot, straight out from the middle of the arena. It starts once the loading screen is gone. Stand where it lands and it lands short of you. No wall there, or
  switched off: the usual 3-2-1. `Run` starts it and holds the one clock (`warmup_left`); `finish()` puts it in its place at any time. Two poses: `in_stand`, `in_leap`.
- **The wall that keeps its cuts** (`WallCuts`, a node in a round arena): every long flying cut (`ShotDef.long`) of its that meets the wall stays in it as a thin gap with pale, still light, from try to try and from day to day (in the arena's record). 40 at
  most, then the oldest closes. The OmniLight3Ds under the node are the hall's light: more cuts near one make it brighter, up to a limit. A light from your side falls only on the boss, so it stays the palest thing in the dark.
- **Bodies in the dark** (`HangingBodies`): one at each Marker3D under it. They do nothing. `worn.res` is made by `tools/bodies/worn_body.gd` from the boss's own body.
- After a death a fight's place gets its own light back (`Run._on_fight_retried`): before, every boss's place lost it with the first death.
- Lab: Enemies › The Blade › Way in, and › Hall.

## 6. Left for later, on purpose

Each boss's idea and arena,
the healing pick (after trying the switches), what to do with today's bosses and enemies.

## 5q. The fall: phase 2 of the first boss (made anew 2026-12-20)
**The same boss, to the last move and number** (user, 2026-12-20: "ITS THE SAME BOSS USING ITS MOVES DIFFERENTLY", "EXACTLY SAME BEHAVIOR"): `phase_2.tres` holds only its health mark and how it begins (5o). It picks its moves as often as in phase 1, too (a setting for more of some moves in phase 2 was tried on 2026-12-20 and taken out the same day).
All that phase 2 had of its own before (living on the wall, runs of cuts, leaps off the wall, pieces to stand on) is gone; it's in the history up to d14aadb5.
The place: `scenes/enemies/rooms/blade_fall.tscn`. To start there: mode 30 (`bladefall`, ModeInfo `start_phase`; practice, not saved), or console `arena phase 2`.
- **`PitRoom`**: one whole round floor, `shaft` (30) metres from its middle to the walls, touching them all round. It has landed (user, 2026-12-20: "keep the fall arena, but make it NOT falling. the ground piece has already fell."): nothing goes by, and its walls are like any others. The lit cuts stay where they are. No bodies hang there (user, 2026-12-21: "we have fallen down a HOLE! only blackness from above... where would the bodies hang......"). Bodies are sunk into its wall instead, part of it (user: "like they are part of it 😉 creepy"; "they should not be glowing or anything. they are just decor"): 10 (`IN_WALL`), each its own way (its back, its face, lying, reaching out, head down), about half of each out of the stone where the stone is flattest, a dark patch on the stone round it, never more than 0.3 m past where you touch the wall. Lab: Bodies In The Wall (on/off). At the shed the light runs out of them too, among the cuts' (`body_points`, `Shed.BODY_STRANDS`), and they stay as they were. `height` (30, as the hall; user, 2026-12-20: "make the phase 2 arena the same height as the first one"; was 95): the wall goes up into the dark (`dark_up` in level_stone.gdshader) to a black, solid top.
- **`RisingWall`** (nothing uses it now: the arena's walls did while it fell): a wall that goes up. It stands still itself (its look slides: `slid` in level_stone.gdshader), and says how fast it takes you up at a height. A wall run on it carries you (however slow you are, without using up your wall time), a wall jump off it has its speed,
  and a hook in it goes up with it. Near its top (`gone_at`) it's like any other wall and lets go of you when your wall time is up. Bullets leave no holes in it.
- Beaten, it goes limp and comes apart with no burst and no confetti, until the ride down is built.
- Only so you can see: cuts of light and bodies going by on the wall, lines of air, a light on the boss alone. Each has a switch or goes to 0.
- Lab: Enemies › The Blade: Fall. The hall's page and the fall's are both there all through the fight. Test `bladefall` (it also fights the same somebody in the hall and here, and compares).

## 5r. The rally: what phase 2 of the first boss has that phase 1 doesn't (2026-12-20)
User: "i want phase 2 to have rally then". Only what happens after your parry differs; its attacks, their speed, damage and how often they come are phase 1's.
- **`RallyDef`** (PhaseDef `rally`; `resources/enemies/blade/rally.tres`): `on`, `parries` (3: that many in a row open it), `first_answer` (0.5 s from your parry to its blow), `faster_each_time` (0.15), `up_close` (7 m), and the two moves it answers with. Empty or off = a parry opens it, as before. Any fighter with phases can have one.
- **`Rally`** (one per Fighter, `Fighter.rally`) counts. Everything that opens a fighter by the right answer goes through `Fighter.parry_lands`: a perfect guard, a punch, a cut sent back on time.
- Up close it swings back (`swing_back`). From further off it sends your cut back (`cut`) and its rush follows; once the rush is on its way, that is the answer. `Fighter.hurry_to` makes the blow fall when it should. An answer doesn't use up the move's cooldown.
- Its answer hits you, is only blocked, or you get out of its way: over, the next parry is the first again (`Rally.missed`). A punch a moment late still counts.
- No sooner than about 0.45 s between blows at these numbers; the sword needs its Guard Rearm (0.3) between two perfect guards, so far below that nobody can follow.
- Lab: Enemies › The Blade › Rally. Test `bladerally`. Recordings: `boss_rally` (which parry, its answer, how far), `rallies_won`.

## 5s. Phase 3 of the first boss: in the dark (2026-12-20)
User: "the phase 3 should be in the same room of phase 2. he sheds his skins ... absorbs the "energy" or whatever from the room (therefore no light)", "60 each", "ITS THE SAME BOSS", "it should be really dark",
"the whole blade (only the blade) should glow just a tiny bit more". 1800 health (x10 on 2026-12-22, with all your damage): phase 2 at 1200, phase 3 at 600. Its brain, its moves, where its blade goes and where your hits land are phase 2's, rally included.
- **`ShedDef`** (PhaseDef `sheds`; `resources/enemies/blade/shed.tres`), played by **`Shed`** (like LastAct: it steps out, nothing hurts either of you, your time stands, about 4 s): it goes limp on its
  blade, its hide falls off in strips (`Shed.Strip`: they land no farther than Strips Reach and sink into the floor after Strips Stay), what was under it shows (`assets/materials/blade/under.tres`),
  the light runs out of each lit cut in the wall into the blade and the cut goes dark, the light from above, the light on it alone and the room's own dim light go out. Off = all of it at once.
  Nothing takes it under its mark before (`Fighter._stops_at`). `Shed.settle` = the end state at once (practice from phase 3, the switch off).
- **Its body** (BladeRig `hangs`): the blade is placed from its move numbers exactly as before; only then the body is hung off it: its shoulder on the arm from where the blade begins, the hips under
  the shoulder, the feet under the hips, each a weight that swings and drags on the floor (Dead Body Swing). It doesn't step (no step sounds), its head hangs, its left hand holds nothing.
  The chest is 0.7 m from where hits land on average, up to about 2 m in a big swing (in phase 2: within 0.3 m).
- **The blade's glow** at rest: Nerves In Phase 3 (0.3; Nerves is 0.12, Nerves Hot 5).
- **His colour, and the light in his cuts** (2026-12-21, the user: "Build all three", then "lets try c": nearly white, a hint of violet; the
  first purple was "TOO purply"): the nerves of his blade glow at rest in his colour (`BladeRig.nerves_colour`, Lab: Nerves Colour;
  `inner_now` of worn_metal.gdshader), turning red only as they heat up for a swing you can only dodge; the light round the edge of his skin
  and of his raw body (`rim_colour` in flesh.gdshader, blade.tres and under.tres) is the same, dimmer. Red on him means only "dodge". His mark
  on the ring stays the boss's purple. The hide he sheds has no light round its edge (`Shed.dead_hide`), as the bodies hung in the hall.
  All the light in his cuts is one colour (`WallCuts.LIGHT`): the hall's cuts, their light in the air and the hall's lamps, the hole he cuts
  to come in (WayIn), the fall's three cuts and their lamps, his cuts in the fall, the light that runs into him at the shed. Pale still: the
  light from above, the light on him alone. At the shed the light runs in as streaks (the user: "its energy, not ping pong ballls"): from
  each cut a braid of thin streaks, each a bright head with a fading tail on its own bent way, quivering and crackling, drawn in faster
  as they near the blade, over a faint haze along the way; they fade out near you. Tests `bladepurple`, `bladedark`.
- **His cuts in the fall's wall** (2026-12-21, the user: "YES OF COURSE, WHY WOULD THEY NOT!?"): from phase 2 on, its flying cuts that end in the shaft wall
  mark it and light the room, as in the hall. At the shed their light runs into him with the rest (`WallCuts.drink`: dark lines, no light, the cut and
  its light in the air); his cuts in phase 3 light it again. Test `fallcuts`.
- **The light comes back**: in phase 3 its flying cuts that end in the shaft wall leave scars of light there (a WallCuts of the fall's own, under PitRoom, not kept from try to try), with lamps that
  light up where they are. Settings in Enemies › The Blade › Fall: Light Left In The Dark, His Cuts Leave Light, Most Scars, Scar Brightness, Light From Scars.
- A phase without a place of its own goes on in the last one (`FightArena.place_for`). Play list: THE BLADE, FROM PHASE 3 (mode 31).
- Lab: Enemies › The Blade › Sheds its hide. Test `bladedark`.

## 5t. Two that are one boss: THE VOW (2026-12-22, phase 1)
A node called **Pair** (`scripts/enemies/bosses/pair.gd`) in a FightArena takes its first two fighters. Everything they do together is in one file, a **PairDef** (`resources/enemies/vow/vow.tres`): where they stand, the strings they share, the line, what they learn, when the phase ends. Each of the two is an ordinary Fighter besides (its own FighterDef, moves, body, bar).
- **Between attacks** `Fighter._fight_update` asks `Pair.leads()`: the near one (`Pair.near_one`) stays in front of you, the other goes to the far side of you. The Pair starts every move (`strike`), the fighters never pick one.
- **Strings:** a PairString is a list of PairBeats: who (first, second, whoever's near, both), which move, which one when you're far or high, how long after the blow before. Each move is started so that its blow *lands* when it should (`Fighter.takes()`, `falls_in()`). Never two blows closer than `never_closer`; at most `unseen_blows` a string begin behind you, and those wind up longer (`winds_more`).
- **The line:** you get past one (you moved, not they, and no hit threw you): it steps in front of the other one and strikes at once; the other stays for `first_stays` / `second_stays` seconds, counted from when they really stand in line. A dash isn't led (`_dashed_at`), or the near one would run along with you. Your parry (`Fighter.parry_lands` asks `Pair.parried`): both within `line_width` degrees = both open (`ThroughLight` shows it); else only that one is thrown back (its move "knocked").
- **Learning:** `learns_after` passes of the same one: it holds its blow wound up (`holds_back`) until the other is behind you.
- **Dash:** `FighterDef.dash_through`: your dash goes through it though you run into it like a wall.
- **The end of the phase:** at `ends_after` damage together (no hit takes more: `Pair.stops_at`) they stop, meet beside the altar, her hand back at his arm, and walk the Marker3Ds under `way_out`. `FightArena.phase_over()`: won, but `only_phase`: it doesn't count as beaten.
- **Two bars:** `FightUi.bar_2`, under the first (the user, 2026-12-22: "one above the other, not side by side"). **The bodies:** `VowRig`, one rig for both; sculpted by `tools/bodies/groom.js`, `bride.js`, `chapel.js`, `guests.js`; moves, animations, defs and body scenes are files you change in Godot.
- **Cloth that moves in its shader** glows in its shader too (group `own_glow`, instance uniform `glow`): an overlay doesn't move with it.
- **The guests** (`Crowd`): rows of three seated bodies as one MultiMesh; their heads turn to you in `wax.gdshader` (`watches`).
- **In the Lab:** Enemies > The Vow (the two together, each string and its blows), The Groom, The Bride. **Codex:** `ModeInfo.fighter_2`, one page for both. **Tests:** `vow`, `vowline`, `vowend`.

## In the Lab

**When it stops** (every kit enemy, 2026-12-19): FighterDef `longest_string` (at most this many attacks straight out of each other, then nothing follows, no answer to your dash either; 0 = no limit) and
MoveDef `pause_after` (only getting back from that move when nothing followed it: from its last `recover` / `chain` key to its end, `MoveTimeline.stops_at`). What follows comes as soon as ever.
**A swing whose cut flies off the blade** (the first boss, 2026-12-19): a MoveDef with no `hits`, a volley, and an animation that calls both `strike_on` and `shoot` (`FighterParryWindow.cut`). The blade then
does nothing to you; only the shot does, once, so it has to leave from its body (the node it's shot from) and sweep out. `strike_on` still gives the swing its sound and trail. The shot knows which swing it
came off (`Shot.swing`): it glints as you can parry it (the blade glints if you're close), and a punch at the glint works as against a blade.
**How fast it attacks** (every kit enemy, since 2026-12-19): FighterDef `attack_speed` (all its attacks: wind-up, blow, getting back; not its running or its rests) and MoveDef `windup`
(that move's wind-up only: the time you have to read it). The wind-up ends where the animation steps into the blow, leaps, strikes or shoots (`MoveTimeline.winds_until`). Anything that asks
when a blow falls goes through `Fighter.seconds_of`, so aiming, the glint and the cut at your landing stay right. Over a move's settings the Lab says how many seconds that is.
**Names and what's left out:** MoveDef `lab_name` = what a move is called in the Lab (empty = its id; only the Blade's moves have one). A move or a shot leaves out the settings that can't do anything on it
(`lab_leaves_out()`, from what its animation calls); a pattern shows some only with the aim or shape they need (`lab_needs()`). Two shots with the same label say whose they are ("flying cut from its side cut").
Test `bladelab`.

A kit fight puts itself in the Lab, built from its files and scenes (LabEnemyTabs, scripts/lab/lab_enemy_tabs.gd; a fighter lists its own part tabs in Fighter.lab_parts), so a
new fighter, move, phase, reflex, body part or arena piece shows up with no code. Each fighter
gets a tab named after it (its FighterDef title):

- **NAME**: the fighter (corpse time, size).
- **NAME: stats**: its FighterDef (health, senses, moving, rests).
- **NAME: feel / posture / reflexes / movement**: its parts of those kinds.
- **NAME: move ID** and **NAME: move ID hit N**: each move and each of its hits.
- **NAME: phase N** (2 and up), **NAME: reflex N**: each phase and reflex.
- **NAME: part NODE**: each kind of body part, with its own numbers: by its node name, a plain `Part` by what it sits on (`ArmL`, `ArmR` -> Arm).

The arena gets an "Arena" tab: the FightArena, and "Arena: NODE" per arena piece. All are fight
changes (no best time with one changed). The fighter's `def` and `brain_on` sit in its
"Placed" group, so the Lab leaves them alone. Defs are tuned where they're loaded: a retry's
fresh fighter has the Lab's numbers (health from the def counts from the next fight or retry).
