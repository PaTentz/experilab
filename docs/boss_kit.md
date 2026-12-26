# Enemies: how they are made

Every enemy and every boss is built from the same parts, called the fight kit. This page says what the parts are, where they live and
how to make a new one. The two bosses' own things (their halls, their phases, two fighters in one boss) are in [bosses.md](bosses.md).
What the owner wants enemies to be: [design/enemies_and_bosses_talk.md](design/enemies_and_bosses_talk.md). How this grew:
[history/boss_kit_history.md](history/boss_kit_history.md).

For what one setting does, look at the setting itself: hold the mouse over it in the Inspector or in the Lab, or press F1 in the Godot
editor and search the class (`Fighter`, `FighterDef`, `MoveDef`). This page does not repeat them all.

- [Make a new enemy](#make-a-new-enemy)
- [The enemies there are](#the-enemies-there-are)
- [How a fight goes](#how-a-fight-goes)
- [What an enemy is made of](#what-an-enemy-is-made-of)
- [Moves](#moves): the animation's calls, when a move is picked, wind-up and speed, leaps, openings
- [Hits](#hits), [Shots, floor blades and burning lines](#shots-floor-blades-and-burning-lines)
- [What the colour of an attack means](#what-the-colour-of-an-attack-means), [The ring: what you can't see](#the-ring-what-you-cant-see)
- [Hurting it](#hurting-it): body parts, only the right answer hurts it, its guard, posture
- [Getting around](#getting-around), [Many fighters](#many-fighters)
- [Answering you](#answering-you): reflexes, habits, your last dodge, your dash side, your speed
- [Phases](#phases), [Arenas](#arenas), [Feel and dying](#feel-and-dying)
- [Tuning and trying it](#tuning-and-trying-it), [When something is wrong](#when-something-is-wrong)

## Make a new enemy

1. In Git Bash, in the project's folder:

       bash tools/new_enemy.sh gravedigger "The Gravedigger"

   (It says so if it can't find Godot: [README.md, "Which Godot"](../README.md#testing).) This copies the small working enemy in `scenes/enemies/_template/` (it walks to you, swipes, lunges, dies) under the new name. It never
   writes over a file. You get:

   | File | What it is |
   |---|---|
   | `scenes/enemies/NAME.tscn` | the enemy: its body and its parts |
   | `resources/enemies/NAME/NAME.tres` | what it is: health, speed, senses, its list of moves (`FighterDef`) |
   | `resources/enemies/NAME/swipe.tres`, `lunge.tres` | its two moves (`MoveDef`) |
   | `resources/enemies/anims/NAME_body.tres` | the moves' animations |
   | `resources/fx/kills/NAME.tres` | how it dies (`KillLook`), also listed in `scripts/fx/effect_book.gd` |

2. Open `scenes/enemies/NAME.tscn`. Put its look in `Body` and animate it in `Moves`. Hold the mouse over a node in the Scene dock: it
   says what the node is for.
3. A yellow triangle on the `Check` node means something is missing. It says what. It looks again each time you save.
4. Press F6. The game starts in the test arena with your enemy in it.
5. Tune it with F1, the Lab: Enemies > its name. Its section there, its health bar and its page in the codex come from its files.
6. Another move: copy one of its `MoveDef` files, give it a new `id`, add it to `moves` in its `FighterDef`, and make an animation in
   `Moves` with the same name as the id.
7. An arena of its own (only if it needs one): copy `scenes/enemies/arenas/hasp_arena.tscn`, copy `resources/modes/hasp.tres` with a new
   `key` and the next free `id`, and add that file to `resources/modes/mode_list.tres`. Never use an id in its `retired_ids`: old saves
   mean something else by it. A test keeps the list of ids, so add the new one there too (it fails and tells you).
8. Before you commit: `bash tests/run_smoke.sh --only=kit,secondshot`.

An enemy with a body made of many sculpted pieces: `tools/bodies/` makes the meshes, and `tools/bodies/first_draft.js` writes a first
draft of the scene, the moves and the animations from numbers. It never changes a file that is there. See [tools/README.md](../tools/README.md).

To put enemies in a level: the EnemyGroup and Encounter parts, [level_parts.md](level_parts.md).

## The enemies there are

`fighter NAME` in the console (the `` ` `` key) brings one in front of you. The first word is also the name of its scene in
`scenes/enemies/` and of its folder in `resources/enemies/`. Its arena in `scenes/enemies/arenas/` is NAME_arena, but for these: the Vow's two share `vow_arena`,
the dummies have `test_arena` and `gunner_arena`, and a hatchling and the moving dummy have none.

| Name | In the game | Copy from it when you want |
|---|---|---|
| `hasp` | Hasp | circling, a leap at you, a knock-down on one body part, legs that plant their feet |
| `winch` | Winch | a flyer, a cord to another enemy, dying only to one kind of hit |
| `beast` | Rawhide | a leap that comes late |
| `headsman` | Headsman | slow, heavy swings, high and low |
| `reunion` | Family Reunion | a charge that ends in a wall |
| `undertaker` | Undertaker | going under the floor |
| `hide` | Hide | sneaking up behind you, stopping when you look |
| `choir` | Choir | flyers that take turns, a shot that can burst in its own hands |
| `witness` | Witness | a searchlight, a beam |
| `deepmouth` | Deepmouth | shots that hatch into small enemies (`hatchling`), a skirt of many legs |
| `knock` | Knock | attacks out of a wall, a floor or a ceiling |
| `blade` | The Blade, boss | everything about parrying, phases, a body that parries you: [bosses.md](bosses.md) |
| `bride`, `groom` | The Vow, boss | two fighters in one boss: [bosses.md](bosses.md) |
| `test_dummy`, `gunner_dummy` | for testing | every part of the kit; every shot and pattern |
| `moving_dummy` | for testing | attacks without stopping, walking and flying in one enemy |

## How a fight goes

    it notices you -> walks to its distance -> picks a move
      -> WIND-UP  tell(): its pose, its sound, its warning
      -> BLOW     strike_on(): its hit shape hurts now, it stops turning
      -> maybe the next one: chain()
      -> OPENING  recover(): your turn
      -> a short rest, and it picks again
    meanwhile: its reflexes answer what you do, its phases change the rules at set marks of its health

`Fighter.situation` is one word for what it's busy with: idle, fight, move, flinch, broken, held, home, dead (`Fighter.SITUATIONS` says what each
means). It only picks a move in "fight".

## What an enemy is made of

**A scene.** Its root is a `Fighter` (scripts/enemies/fighter/fighter.gd). Its parts are children, found by their name:

| Child | What it does | Without it |
|---|---|---|
| `Shape` | the CollisionShape3D of its body | it doesn't work |
| `Body` | what you see | it doesn't work |
| `Moves` | an AnimationPlayer, one animation for each move, same name as the move's id | it can't attack |
| `Mover` | how it gets around ([below](#getting-around)) | it stands where it is |
| `HealthComponent` | its health | one is made |
| `Feel` | its hit-stop, flinches, flash and death (`FighterFeel`) | none of that |
| `Reflexes` | what it answers when it sees you do something | it only attacks |
| `Posture` | a bar your parries fill until it breaks | it never breaks |
| `Tether` | a cord to another enemy | no cord |
| `Gaze` | a searchlight for eyes, and a beam (scenes/enemies/special/gaze.tscn) | it just sees |
| `Doorway` | it is a door in a wall | it isn't |

And found by their type, whatever they're called: `HitShape` (where its moves hit), `BodyPart` (a head, a weak spot, armour), `StateLight` (a
light that says calm, warning, open or dead by itself), `BladeTrail` (what a swung blade leaves in the air), `LegSkirt` (many legs that
step), `InnerBurst` (what bursts in it when you hurt it in its wind-up), `HatchedInside` (its own shot, sent back, hatches in it),
`EnemySceneCheck` (the yellow triangle).

**A FighterDef** (`resources/enemies/NAME/NAME.tres`): who it is. Its tier (NORMAL, STRONG, MINI_BOSS, BOSS), health, senses, how it moves, its
moves, how many attack together, its phases, its codex page. All enemies of a kind share this one file. A boss or a mini-boss gets the
big health bar, the countdown and the clock; a normal enemy gets a small bar over its head.

**Its moves**: a `MoveDef` file each, with its hits (`HitDef`) and shots (`VolleyDef`) in it.

**Its rig**, for a body too complicated to animate node by node: a script on `Body` (scripts/enemies/bodies/) that turns a few numbers into a
pose. The animations key those numbers. `BladeRig`, for example, takes where the blade points and hangs the body behind it.

**Fought with friends** (the endless mode online): a part (a mover and a rig too) that decides something by itself needs `tells()` and `shows()`, and
one that touches the player by itself has to ask first: [scripts/net/README.md](../scripts/net/README.md), "Waves you fight together", has an
example. The `endlessfriends` test checks every kind in the waves.
Without them nothing breaks, and playing alone nothing changes. It only matters for an enemy in `resources/endless/waves.tres`, played online:

- Right in every game all the same: where it is, its moves, its shots, its health and its death.
- Wrong: what the part decided. Its script runs in each game by itself, and the enemy only thinks in one of them. So everyone sees their own
  version of it, in another place, or none. You may walk round something that isn't there for your friend.
- Wrong: a hit the part gives by itself, past the moves (`take_hit()`). It can hurt you though the enemy is after your friend. Blows and shots
  that are in a move's own lists never do.
- The test sees a wrong hit. It doesn't see a wrong drawing: look at that in two windows.

**The scripts.** scripts/enemies/ has a [README](../scripts/enemies/README.md) with every folder and who calls whom.

## Moves

A move is a `MoveDef` file and an animation of the same name. **The animation does the timing.** It calls the fighter on a method track (the
track's node is the Fighter, the root):

| Call | What happens |
|---|---|
| `tell()` | the wind-up starts: its sound, its warning. Every move needs one |
| `strike_on("Shape")`, `strike_off("Shape")` | that hit shape hurts from here to there |
| `shoot(0)` | fires volley 0 of the move's `volleys`. `shoot(0, "Muzzle")`: from that node |
| `stab(0)` | floor stab 0 of the move's `stabs` |
| `step(4, 0)`, `step_aside(6)`, `stop()` | it moves with the swing: m/s ahead and sideways, until stop |
| `leap(0.6, 3)` | a leap to the move's `spot` in the arena, in that many seconds, that high |
| `leap_at_you(0.6, 1.2)` | the same, at you |
| `plant()` | from here on it strikes the spot it meant to, wherever you go |
| `guard_up()`, `guard_down()` | its guard |
| `chain()` | another move may follow here |
| `take_off()`, `land()` | it leaves the ground, or comes down again (only one with a `WalkFlyMover`). Such a move is no attack: no hits, no shots |
| `recover()` | your opening starts. Every move needs one |

Two keys at exactly the same time on one track: Godot keeps only the second. Put them a hair apart.

**When it's picked.** `MovePicker` takes the moves that are allowed now and picks one at random, by their weights. Allowed means: your distance and
angle (`min_range`, `max_range`, `max_angle`), the phase, its cooldown, whether it sees you, how high or low you are (`max_rise`, `max_drop`), whether it has floor
all the way (`needs_way`), whether you look away (`only_unseen`), whether there's a free spot of the arena for it (`spot`). `weight` 0 = never picked:
only an answer or a follow-up.

**Follow-ups.** `followups` can start at the move's chain(), with `followup_chance`. `after_miss`: another try after a miss, `after_miss_times` in a row at
most. `FighterDef.longest_string` ends a string after that many attacks.

**How long you have to read it.** The wind-up ends where the animation steps in, leaps, strikes or shoots (`MoveTimeline.winds_until`). `MoveDef.windup`
stretches only the wind-up. `FighterDef.attack_speed` is all its attacks, start to end. `pause_after` stretches the end. The Lab says over a move
how many seconds that comes to. In code, always ask `Fighter.seconds_of`, never the animation's own length.

**How much it turns.** `track_tell` and `track_strike`: how well it follows you in the wind-up and in the blow. `FighterDef.turn_ease` gives every turn weight;
without it a body twitches when you dash past. `keeps_coming` and `comes_to`: it walks at you while it winds up.

**Attacking without stopping** (`legs`, on foot or in the air). *Stands*: only the animation's own steps, and `keeps_coming`, as every enemy does today. *Goes on*: it comes, keeps
its distance and circles you as between its attacks. *Round you*: it circles you, at `comes_to` metres. *Past you*: it runs by your side (`passes_at`) and on
(`runs_on`), and its first blow falls as it comes by. For that one it runs first with nothing on: the wind-up, with its sound and its warning, begins only
once it's just long enough, so you always get all of it. `legs_speed`: how fast, times how fast it goes anyway. `stops_after`: it stands still in your opening.
How it's done: `FighterLegs`.

**Leaps.** `leap_at_you` aims at where you're heading (`leap_lead`, up to `leap_far`), then can't turn. A wall stops it. A miss skids on (`leap_skid`), a hit bounces
off (`leap_bounce`). Indoors it lowers its arc under the ceiling.

**How it gets opened.** `knock_down`: enough damage to one of its body parts during the move drops it (how much: that
part's `knock_at`). `parry_down`: your perfect guard does. `wall_crash`: running into a wall does. `caught`: you looked at it. The four
numbers are the seconds it's down. `after_down` in its `FighterDef` is the move it gets up with.

## Hits

A move's `hits` are `HitDef`s: which hit shape, and what it does to you: damage, tags, conditions, push, lift, pull, and what you can't do against it
(can't dodge, can't block, can't parry). Shots, floor stabs and burning lines have the same block ([hits.md](hits.md)). `again_after`: a hit that stays on
hits again that often.

A perfect dodge and a perfect guard always work, unless the hit's own flags say otherwise.

**The shared language.** Enemies never know your weapons by name, and weapons never know enemies by name. They talk in three ways:

- **`HitInfo`**, the hit itself, in both directions: how much, tags, flags, where from, who dealt it. `Combat.strike` makes one for every hit of
  yours and gives it to `Fighter.receive_hit`; an enemy's move gives one to `Player.receive_hit`.
- **Tags**: what a hit is. `melee`, `bullet`, `precise`, `explosive`, `fire`, `parry`, `slam`, `hook`. Weak spots, armour and breakable parts answer tags.
- **Threats**: what you're doing, read by `ThreatReader` (scripts/combat/threat_reader.gd): aiming, charging, shooting, closing in, swinging, dashing,
  slamming, hooking, healing, landing and so on. Its header explains each.

So a new weapon works on every enemy, and a new enemy with every weapon.

## Shots, floor blades and burning lines

- **Shots**: a move's `volleys`. A `VolleyDef` is the pattern (how many, how spread, aimed how), a `ShotDef` is one projectile. All of it:
  [projectiles.md](projectiles.md). Try one: `scenes/enemies/gunner_dummy.tscn` fires every kind.
- **A swing whose cut flies off the blade**: a move without `hits`, whose animation calls both `strike_on` and `shoot`. The blade gives the sound and
  the trail; only the shot hurts.
- **Floor blades** (`StabDef`, the move's `stabs`): the floor fills with red light, then blades come up out of it. The light stands as high as they'll reach.
- **Burning lines** (`SlitDef`, in a shot's `slit`; files in resources/enemies/slits/): a flying cut that misses you cuts the floor and the wall it ends on.
  The line burns for `warn` seconds, then blades come up through all of it at once. Then it's only a scar. An enemy cuts one line at a time.
- **Shapes drawn in the air** (a ShotDef with `long`, `shape` and `draws`): it hangs there, being drawn, for `draws` seconds before it flies.
- **Shots that hatch** (`ShotDef.hatches`): an enemy comes out of where it lands. `Brood` keeps who came out of whom.
- **Shots you can shoot down**: `ShotDef.shoot_size` over 0.

## What the colour of an attack means

The same for every enemy and every boss. Never make another sign for one of them.

- **Red = you can only dodge it.**
- **A white glint = parry now.** Before it, a thin line of light fills the edge of what will hit you, and is full as it glints.
- **Light blue = a boss lies open.** Its whole body is lit for as long as it's open.

Nobody picks these by hand. The hit's flags decide: can't block or can't parry = red. The enemy's body and weapon burn red from tell() until the blow is
over (`FighterFeel.danger`), a shot you can't send back is always red (`Shot.shown_color`), a `StateLight` turns red by itself. The glint and the
line of light are `FighterParryWindow` and `EdgeLight`. A weapon with `Root` and `Tip` markers gets the line along them.

So for a new enemy: don't make a warning light, or a shot you can parry, red. The test `attackcolors` checks every one of them.

The colours are in one file: `resources/ui/attack_colors.tres` (`AttackColors`). Lab > Enemies > Attack warnings.

## The ring: what you can't see

One ring round the crosshair (`ThreatRing`). Read it as if you saw yourself from above: up = in front of you, down = behind you,
however far up or down you look.

- **Purple = the boss is there.** Wider and thicker the closer it is, the whole circle when it's right over or under you, gone while you see it.
- **Light blue = the boss, and it lies open.**
- **White or red = an attack from where you don't look**, by the same rule as above. The boss's own mark turns that colour. Other enemies get one only while
  they attack, the nearest three. Shots that are about to reach you too.
- In third person you see more, but your guard still only covers your front: an attack from beside or behind him gets its mark although you see it.
- What comes from the same side is one mark, in the most urgent colour. A second mark is for another side.

Every enemy and boss gets this by itself. If a boss has something special to say, it says it with its body. Lab > Enemies > Attack warnings.

## Hurting it

**Where your hits land.** Normally on its standing shape (`Shape`), so give limbs that stick out of it a `BodyPart`: a part can be shot by itself. With
`FighterDef.hits_on_parts` on, only its body parts count, wherever they are as it moves (the bosses have this).
What your shots hit on a body part (`PartBox`) moves along only while somebody looks for it: code that sends its own ray on `Layers.PARTS` calls
`PartBox.asked()` right before it, or it finds nothing with the sword in hand.

**Body parts** (`BodyPart`, a node on the body): `kind` says plain, weak or armour. `damage_mult` and `tag_mults` change what a hit does there. A part can
break (`breakable`), take moves away with it (`removes_moves`), drop the enemy (`drops_it`) and grow back (`grows_back`).

**Only the right answer hurts it** (settings of its `FighterDef`, off unless set). The bosses have the first two:

- `unearned_damage`: what your hits do while it isn't open. 1 = all of it, 0.33 = a scratch. `scratches_dont_heal`: they give you no health back.
- `opens_for`: your parry opens it for that long: a perfect guard, a punch, or its own shot sent back in time. A dodge never opens it. While it's open
  your hits do their normal damage.
- `deep_cut`, `deep_cut_heals`: the first cut into the opening does at least that much, gives that much health back, and ends the opening. 0 = off.
  Only the Vow's two have it.
- A perfect guard always hits back like one of your slashes, on every enemy. That's the sword's own setting (`perfect_blow_slash` and
  `perfect_shot_slash` in `BladeStats`), not the enemy's.

**Its guard**: after `guards_after` hits it didn't earn you, its guard comes up. `guard_move` is the move that calls guard_up() and guard_down(). It
stops blades, fists and shots from the front, not blasts, slams or hits from behind. `guard_answer` is its swing back, which you can parry.
`guard_sends` is what your shots come back as. `parries_hook`: it knocks your grappling hook away, unless it's open.

**One kind of death**: `dies_to` (tags) ends it at once, and `dies_to_heal` gives you health for it (Winch).

**Posture** (the `Posture` node): a bar that breaks it open. Only the test dummy and the gunner dummy have one.

**Conditions** (burning, frozen and so on) work on all of them: [conditions.md](conditions.md). `condition_resist` in its `FighterDef` makes one weaker.

**Rip it out**: health you tear out of it: `rip_supply` and `rip_most`, [rip_it_out.md](rip_it_out.md).

## Getting around

The `Mover` child decides. All of them are in scripts/enemies/movers/:

| Mover | What it does |
|---|---|
| `WalkMover` | walks, with the level's navigation, round corners and up ramps |
| `TallMover` | walks, one much taller than the others: round what hangs too low for it (`needs_room`), a little off the walls (`keeps_off`) |
| `HopMover` | only gets around in hops: a moment on the floor, then a jump the way it wants to go, a little to one side, then the other. How far one goes: Walk Speed and the two times. Attacks start from the floor. `gathers()` tells its rig how soon it goes up |
| `FlyMover` | flies at a height over where it heads; `berth` keeps it off the walls. Knocked down, it falls |
| `WalkFlyMover` | walks and flies. Its child `Air`, a `FlyMover`, says how it flies |
| `BurrowMover` | goes under the floor. There, only slams and blasts reach it |
| `DoorMover` | doesn't walk. It stands in the wall, floor or ceiling next to where you'll be |
| `Mover` | stands still |

**Walking and flying in one enemy** (`WalkFlyMover`): it starts on the ground. A move whose animation calls `take_off()` takes it up, one that calls `land()` brings it
down; give both `weight`, and it goes up and down by itself. `only_from` says which moves it does on the ground and which in the air, `only_after` how long
it has been there first. Its animation "RESET" is how it stands, "fly" how it hangs in the air. Knocked down up there it falls, and gets up on
its feet; with nobody to fight it lands.

What it wants is in its `FighterDef`, in the groups Moving and Your speed: `keep_distance`, `circle_speed` (goes round you between attacks), `stays_behind`, `cuts_off`,
`jumps_floors` (leaps up to your floor), `hide_out_of_reach` (you're where it can't hit you, so it waits where you can't see it).

- **Walls and holes**: `FighterFloors` keeps walkers from stepping, leaping or dodging off an edge they can't come back from.
- **Low edges**: every walker steps up onto what's no higher than 0.35 m (the side of a ramp's low end) without slowing down (`FighterFloors.step_up`).
- **Something in the way that the navigation doesn't know** (a crate, a gate that came down): who runs into it sees how wide it is and goes round it, or by quite
  another way (the ramp on the other side), by a copy of the navigation that's cut along it (`NavPath.stuck`, `LevelNav.map_without`, `NavCut`). It forgets it once it's
  gone, or 5 seconds after it needed to know. No other way: it goes on trying the one it has.
- **Air paths**: `AirPath` finds the way round floors for what flies. In a very big level (VERTIGO) it flies straight.
- **Patrols**: draw a Path3D under an EnemyGroup, or set `round_path` on the Fighter.
- **Far away** (`FighterDef.sleep_beyond`, `dozing_beyond`) it sleeps or thinks slowly. Past `give_up_range` from its home it walks back.
- A level says how wide and tall its walkers are: `nav_radius` and `nav_height` on its `Level` node.
- **Pushes**: a hit's push, lift and pull move it, less the heavier it is (`weight`). Something else can take hold of it too: `tow`, `drag` and
  `slide` in `FighterPush`, `Fighter.grabbed`.

## Many fighters

`Fighters` (scripts/enemies/fighter/fighters.gd) is the one list of every enemy alive, with signals as they come, go and die. Everything that watches
enemies asks it. Nobody searches the scene tree.

- **Attack tickets**: only so many attack you at once. There's a number of tickets round you, and each attack takes some: its `attack_cost`, most
  2, a few 1 or 3. With 0 it never waits (the bosses and Winch). One alone may always attack. How many tickets there are: Lab > Enemies > All enemies, or
  `at_once` on an `Encounter` or a `FightArena` if that is more. The ones that wait stand further back.
- **Shooters** are counted apart: a move that only shoots waits for the other shooters, never for the ones up close, and they don't wait for it.
  Each counts as one. How many: Lab > Enemies > All enemies > Max Shooters At Once. `take_turns` still goes for its kind (the Choir shoots one at a time).
- **Turns**: `take_turns` lets only that many of one kind wind up at once. One that runs at you and on past you asks twice, as it sets off and as it winds up, and the second time is mostly told no, right in front of you: count the others from the moment they set off (`HeadlessChickenMover.allows`).
- **Packs**: one that sees you calls the others near it (`joins_pack`).
- Between their attacks normal enemies think ten times a second, not every tick. Turning, reflexes and attacks don't wait for it. Bosses think
  every tick.

## Answering you

Everything here is off unless its files say so.

- **Reflexes** (the `Reflexes` node, a list of `ReflexDef`): when it sees a threat it answers with a move. It needs `read_time` to see it, does it
  by `chance`, and can't do it all the time (`budget`). With `waits_turn` the answer is an attack and plays by its attacks' rules: range, sight, cooldown, tickets.
- **Habits** (`Habits`): how you have been fighting: close or far, blade or guns, moving or standing, parrying or dodging. A move with a `habit` is
  picked `habit_mult` as often while you do that. A phase or the def switches it on: `answers_habits`.
- **Your last dodge** (`LastDodge`, `FighterAnswers`): a move with `answers` = "dash", "jump" or "slide" is its answer to that one. `answer_chance` keeps
  you from being sure. `times_to_landing`: the blow falls as you land. It only knows what it saw you do, never your keys. Every answer needs a way out.
- **Your dash side**: dash to the same side too often (`dash_habit_after`) and a move with `at_your_dash` sends a second cut to where that dash would end.
- **Your speed** (`Foresight`): works out where you'll be, along the curve you're on, once a tick for all of them. `keeps_up`: it goes faster when you do.
  `gets_ahead`: it goes to where you'll come by. `aims_ahead`: it picks and aims attacks for when they land.

## Phases

`FighterDef.phases` is a list of `PhaseDef` files, one for each phase after the first. `at_health` says where it starts (0.5 = half its health). A phase can add and
take away moves, change its speed, start with a set move, change the music, and call events in the arena.

The owner's rule: a later phase is the same boss with the same behaviour. Only how often it uses its moves may change. So the bosses' phase files hold
little more than their mark, how they begin (`last_act`, `sheds`) and a `rally`: [bosses.md](bosses.md).

## Arenas

A fight's place is a scene with a `FightArena` at its root (`scenes/enemies/arenas/`). Rooms that several arenas use are in `scenes/enemies/rooms/`: the Pit is
the test room of all the normal enemies, so a change there changes it for all of them. A material on a room's rock is baked into a mesh: after
changing its blocks, press Bake on the `Whole` ([level_pieces.md](level_pieces.md)).

- **Who fights**: `fighters`, the enemies' scenes. They come in at the SPAWN spots, in order. `waves` = 1, 3: first one, then three. Won at the last one.
- **Spots** (`ArenaSpot`): START (you), SPAWN, PERCH (somewhere up it can leap to), HOOK, COVER, DROP, ORB. A move asks for a kind with `spot`.
- **Pieces** (`ArenaPiece`): cover that breaks, a floor that goes.
- **Events**: an AnimationPlayer called `Events`. Each animation is an event with that name. A phase or a broken piece calls it.
- **Places** (`places`): rooms the fight moves on to in later phases. Slot 1 is phase 2's.
- `hunts_after`: after that many seconds they know where you are. -1 = only once they see or hear you.
- No boss in it (`FightArena.has_boss`) means no countdown and no clock.
- Waves without an end, in a hall that changes: [endless_mode.md](endless_mode.md).
- A sign before an enemy is there (`EnemyArrival`): only the endless mode uses it so far, any fight can.

What starts it: a `ModeInfo` file in `resources/modes/`, listed in `mode_list.tres`. `Run` (scripts/game/run.gd) builds its scene. Dying, trying again and the records
are the arena's: `FightArena.retry`, `FightRecords`.

## Feel and dying

`FighterFeel` (the `Feel` node) is how it feels to fight: hit-stop on both sides, the flash, twitches, `poise` and flinches, its entrance, its death. Its `kill` is a
`KillLook` file, one for each enemy.

- Killed by a blade, a body falls in two along the cut (`BodyCutter`). Killed by a fist, it flies off whole (`ThrownBody`). Nothing to set. The body has to be
  made of simple closed shapes. Lab > Hits & kills > When you kill.
- **A body that stays**, to go on hitting (`DeadBody`): give its `KillLook` file a `body` (`DeadBodyLook`). Rawhide and everybody drawn as a comic have one. It goes limp, every hit of yours throws
  blood and takes something off it, then it's opened up, and the last hit bursts it. Its other ways of dying are then not used (but for the cut and the throw of the blow that killed it). Lab > Enemies > its
  name > How it dies > Dead body; what all of them share (how many at once, how long blood stays): Lab > Hits & kills > When you kill.
  - Every `BodyPart` with a mesh becomes a piece with that part's shape; what has none (a hand, a jaw) rides on the piece it hangs from. No parts: it falls as one piece.
  - `opened`: the part's name and the mesh that takes its place once it's opened up (`tools/bodies/beast_open.js` makes Rawhide's). `guts_from`: the part they hang out of. `leaves_out`: what goes out with it (lit eyes).
  - Torn ends, holes, guts and lumps (`assets/models/gore/`) wear its own material, so something that isn't meat needs its own there. What it bleeds is the same as alive: the **Color** in its **Wounds** (`WoundLook`).
  - What can hit one: `DeadBodies` (`shot`, `in_reach`, `slammed`, `blasted`). A new weapon calls one of these after it's done with the living; whatever explodes and hurts calls `blasted`
    (`Fx.explosion` is only the look).
  - Its blood is `Fx.bleed`: any enemy can bleed with it. It stays where it lands, and goes along with a floor that moves.
  - `bounce`: it hops on where it lands, each time a bit lower. What flaps bounces badly: the fewer pieces the better (`JackRig` makes him one before he's cut).
  - Many dead at once are made a few frames after each other (`FighterDeath.BODIES_A_FRAME`), so a blast into a crowd doesn't hang the picture.
  - Test: `--only=deadbody,deadweapons,deadsettings,deadagain,deadafter,deadbounce`. What it costs: `tests/perf/dead_bodies.gd`.
- **It isn't done yet** (`AfterDeath`, a node of that name under the fighter; its body has to be one that stays): dead, it still does something for a moment before it lies there. It runs on (`runs`),
  a part of it comes off first (`loses`: the head), or it does an animation where it is. After which death: your blade, a shot, its own shot sent back. It counts as dead from your hit on and hurts nobody;
  any hit of yours on it ends it. Its rig and its AnimationPlayer go on working meanwhile (its rig mustn't stop at `died`), the dead body's pieces follow them.
  `AfterDeath.of(fighter).left()` tells the rig how many seconds it still goes on: for knees that go soft, kicks that get slower.
- Sounds: a `SoundDef` on the move (`tell`, `swing`) or on `Feel`. The first enemy of a kind gets its sounds built ahead (`Sfx.warm`), its shots' and its parts' too, so they don't stutter. Anything else with a `SoundDef` of its own (a level piece) calls `Sfx.warm(sound)` in its `_ready`.
- Music: `music` on its `FighterDef`, or on a phase.

## Tuning and trying it

- **The Lab**, Enemies > its name. It is made from the enemy's files and scene (`LabEnemyTabs`), so a new move, phase or body part shows up by itself. `lab_name` on a
  move is what it's called there. The numbers you save there win over the ones in the file: [lab.md](lab.md).
- **All enemies at once**: Lab > Enemies > All enemies (their damage, how many attack together, how fast their shots fly).
- **The console** ([lab.md](lab.md) says how to open it):
  `fighter hasp`, `fighter move leap`, `fighter ai off`, `fighter phase 2`, `fighter clear`, `arena hasp_arena`, `arena phase 2` (every try starts there), `arena clear`.
- **See the hit shapes**: Lab > Testing > Show hitboxes and other debug lines.
- **F6** on an enemy, a room or an arena starts the game there. F6 on a later phase's room starts in that phase.

## When something is wrong

| You see | Look at |
|---|---|
| a yellow triangle on `Check` | what it says; the same words come as errors when the enemy first appears in the game |
| it stands there and does nothing | its moves' ranges and `situations`; the level's navigation; `fighter ai on` |
| a move never comes | its `weight`, `cooldown`, `max_range`, the phase; try it with `fighter move ID` |
| its blow goes through you | the name in `strike_on("...")` and the `HitShape`'s name; `shape` in its `HitDef` |
| your shots go through its arm | the arm needs a `BodyPart` |
| a number you change in the Inspector does nothing | the Lab has a saved value for it: `where SETTING` in the console says so |
| a number comes out as another one in a new kind of file | never give an inherited exported number another default in `_init`: Godot leaves it out of the file |
