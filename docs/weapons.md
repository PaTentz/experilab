# Weapons

How the weapons work, how to change one and how to make a new one. Every weapon is a folder of files in `resources/weapons/`, edited in the Inspector or in the Lab
(F1 > Weapons). Nothing else in the game names a weapon: the HUD, the weapon wheel, the codex, the sounds and the enemies all ask its files.

What the owner decided and said about weapons: [design/weapons_redesign.md](design/weapons_redesign.md), [design/weapon_looks.md](design/weapon_looks.md). How this
grew: [history/weapons_history.md](history/weapons_history.md).

- [The weapons there are](#the-weapons-there-are), [The files](#the-files)
- [A new gun](#a-new-gun), [A new swung weapon](#a-new-swung-weapon)
- [Actions](#actions): what each mouse button does, second shots
- [What its hits are](#what-its-hits-are): tags, conditions, extra effects, more damage at speed
- [Arcing shots](#arcing-shots-and-things-that-come-back), [Swung weapons](#swung-weapons), [Heat](#heat)
- [The holder](#the-holder-arsenal), [Handlers](#handlers-who-works-a-weapon), [Weapon events](#weapon-events), [The model in your hands](#the-model-in-your-hands)
- [Two weapons at once](#two-weapons-at-once), [What two weapons do together](#what-two-weapons-do-together)
- [Carrying](#carrying-what-you-have-and-how-you-switch), [Ammo](#ammo)
- [The test range](#the-test-range) and the other ways to try a weapon

## The weapons there are

For now the sword is the main weapon, and fights are tuned for it. **Only the sword and the pistol are switched on** in MAIN, the tuning a fresh copy of the project starts
with. The others work but are off: no key brings them up. Turn one on: Lab > Weapons > Which weapons exist.

| Weapon | Folder | Left mouse | Right mouse | What it's for |
|---|---|---|---|---|
| Sword | `sword` | slash; in a dash, a slide, a fall or on the hook, another cut | guard; raised just in time it's a perfect guard | everything |
| Pistol (the hand cannon) | `pistol` | one shot a click | hold and let go: a charged beam through several enemies. Or a tossed bullet | the simple gun |
| Assault rifle | `rifle` | automatic; it heats up | Burn Out: pours its heat out in one burst. Or a grenade | interrupts (builds Rattled) |
| Shotgun | `shotgun` | a blast that also pops enemy shots in front of you | Kickback: a blast that throws you | clearing shots, moving |
| Sniper | `sniper` | one precise shot, then the bolt | aim down the scope, the only gun that does | weak spots, enemies that are open |
| Rail | `rail` | hold, let go | | one shot; charged all the way it goes through enemies |
| Fire bow | `fire_bow` | hold to draw, let go | | fire on what it hits and on the floor |
| Boomerang | `boomerang` | throw; it comes back | calls it back | hitting a line twice |
| Hammer, plasma whip, bomb launcher, chainsaw | `hammer` ... | they work | | nobody is working on them for now |

Off = no key, no place on the wheel, no page in the codex. A gun's and a swung weapon's switch is `in_loadout` in its stats file.

The number keys go to the weapons that are on, 1 to 9 without a gap, in the order of `key_order` in `resources/weapons/roster.tres`. One past the ninth has no key: it
comes up from the wheel.

## The files

| File | What it says |
|---|---|
| `resources/weapons/NAME/NAME_weapon.tres` (`WeaponDef`) | what it is: id, name, which handler works it (`kind`), its actions, model, sounds, crosshair, what its hits are, its codex text |
| `NAME_stats.tres` | its numbers. A gun: `WeaponStats`. The sword: `BladeStats`. A swung weapon: `MeleeStats` |
| `NAME_streak.tres` (`StreakDef`, guns) | how its shot looks: the bullet, the flash, the trail, where it lands |
| `NAME_action.tres` (`WeaponAction`) | what one mouse button does. The ones several weapons use are in `resources/weapons/shared/` |
| `NAME_shot.tres` (`ShotDef`) | what it throws, if it throws something ([projectiles.md](projectiles.md)) |
| `NAME_swing.tres` (`SwingDef`) | one swing of a swung weapon |
| `resources/weapons/sword/sword_poses.tres` | how the sword is held and where its cuts go |
| `scenes/weapons/models/NAME_hands.tscn` | its model |
| `resources/fx/hits/NAME.tres` | the sparks off what it hits |
| `resources/weapons/roster.tres` (`WeaponRoster`) | the list of all weapons, the order of their keys, the one in your hands at the start |

You play with your own copy of the numbers (`WeaponInstance`). The Lab changes the copy, and its saved values win over the file.

## A new gun

1. Make a folder in `resources/weapons/`. Copy a gun's `_weapon`, `_stats` and `_streak` files into it (the rifle's, for example), rename them, and point the new
   `WeaponDef`'s `stats` and `streak` at your copies.
2. Give it a new `id` (never reuse one), a `title`, a `lab_section` and a `lab_tab`.
3. Its model: copy a `scenes/weapons/models/*_hands.tscn`, change it, set it as `hands_model`. It points forward (-Z). `Muzzle` is where shots leave.
   For how a friend online holds it: the markers `FriendHand` and `FriendHandLeft` in it (x = the thumb's side, y = toward the wrist) are where his hands close, `carry` in
   the `WeaponDef` is how he carries that kind of weapon (`resources/player/carry/`: two_hands, one_hand, long_sight, bow, blade, swung; with one_hand Keres lets it hang by her side till she shoots: `hangs` and the numbers under it), `friend_scale` how big it is in his hands.
4. Add the `WeaponDef` at the **end** of `weapons` in `resources/weapons/roster.tres` (its place there is its number in saves), and into `key_order` where you want its key.
5. Its hit sparks: copy a file in `resources/fx/hits/`, set it as `hit_sparks`, and add a line for it to `EffectBook.HITS` (scripts/fx/effect_book.gd), named "LAB SECTION hit sparks".
6. A place in the Lab: a line in `LabLayout.TABS` (scripts/lab/lab_layout.gd), and its switch in "Which weapons exist" there.
7. A time to kill for the test: `tests/data/weapon_ttk.tres`.
8. `bash tests/run_smoke.sh --only=weaponlist` names whatever is still missing.

Its actions come with the copy. One shot per click: use the pistol's `tap_shoot_action.tres` and the "tap" tag. A gun that charges: the rail's `charged_shot_action.tres` and a
`charge_time`. A gun that throws: an action with the Projectile delivery and a `shot`.

## A new swung weapon

Files and a scene, no code:

1. Copy the hammer's folder. Its `WeaponDef` has the kind Swung and its `melee` numbers.
2. For each swing a `SwingDef`: its hits, its sound, `then` (the swing a click plays right after it).
3. Its model scene is a `SwungModel` with an AnimationPlayer called `Moves`: one animation per swing, named like the swing's `id`. The animation calls `tell()`, `strike_on("Shape")`,
   `strike_off("Shape")`, `step(forward, side)`, `chain()` and `recover()`, as an enemy's does ([boss_kit.md](boss_kit.md#moves)).
4. The hit shapes are `HitShape`s in that scene. The scene sits at your camera: 2 m ahead in it is 2 m ahead of you.
5. Steps 2 and 4 to 8 of a new gun.

## Actions

A weapon is a list of `actions`. Each is a file (`WeaponAction`):

| Setting | What it says |
|---|---|
| `id` | its name in events and recordings: `fire`, `aim`, `slash`, `guard` |
| `word` | its word on the key list |
| `button` | left or right mouse |
| `trigger` | Press (once a click), Hold repeats, Charge (hold, let go), Hold (on while held) |
| `delivery` | Hitscan, Swing, Projectile, Stance (aim, guard), Recall (calls back what it threw) |
| `cost` | None or Magazine |

A new trigger, delivery or cost goes at the **end** of its list in the script: the files store the number.

**Two uses for right mouse.** A gun's file can list more than one. `right_mouse` in its `WeaponStats` picks which one is on (Lab: the gun's section, Right Mouse); the others are kept.
`WeaponDef.second_now` is the one place that decides. Aiming is only for guns with a scope (`WeaponStats.can_aim`), and its number comes after the gun's own abilities.
The Lab shows only the picked one's settings (`GunLab`).

**A second shot** is a gun's other action: it has its own damage, rounds and rest (`second_damage`, `second_rounds`, `second_rest`), never waits for the last normal shot, and cuts a reload short.
`Gun.try_second` fires it. A thin ring round the crosshair fills while it rests.

- The shotgun's Kickback throws you `kick_push` m/s away from your aim. For `kick_hold` seconds your keys can turn that throw but not brake it.
- The pistol's charged shot goes through `charged_pierce` enemies after the first. Let go too early and nothing fires.
- The pistol's toss throws one unfired bullet up (`TossDef`). Hit it in the air with anything and it flies at the enemy nearest your crosshair.
- The rifle's grenade can be shot in the air.

## What its hits are

- **Tags** (`hit_tags`): words for what the hit is, "bullet", "precise", "explosive". Enemies answer those, never the weapon's name. `tags` are words for the weapon itself, "automatic",
  "scoped". Every word is in one list, `resources/tags.tres`; a test fails on one that isn't there. Add a new word there first.
- **Conditions** (`builds`): how much of a condition each hit builds up ([conditions.md](conditions.md)).
- **Extra effects** (`effects`): `WeaponEffect` files that say "do this, when that": double damage in the air, a critical on an enemy that's open. The when is a `StateCheck` about you
  ([your_state.md](your_state.md)). `on` says which kinds of hit count (`resources/hit_kinds/`): none ticked = the weapon's own. The sniper has two.
- **Interrupting, pushing, clearing shots**: `builds` with Rattled, `clear_shots_range` in `WeaponStats`, `push` on a swing's hits.
- **More damage at speed**: one rule for every weapon, `Momentum` (scripts/weapons/momentum.gd). Running or slower is normal damage; x2, x3 and x4 each have a speed, and it climbs evenly
  between them. Only the sword does less when you stand still. Lab > Weapons > All weapons: more damage when you move fast.

Every hit of yours, whatever it came from, goes through `Combat.strike`.

## Arcing shots and things that come back

An action with the Projectile delivery fires its `shot` file as yours instead of a ray. So a bow or a launcher is a gun: it has the magazine, the charge, the ring round the crosshair and
the Lab section for free. The shot's damage goes by the gun's.

- A bow's draw sets the speed too, from `charge_min_speed` up.
- **Your own blasts** never hurt you (`self_damage` 0) and throw you (`self_push`): a blast at your feet is a jump.
- **The landing ring** (`LandingMarker`) shows where an arc comes down. Lab > Weapons > Landing ring (bow and bombs).
- **Coming back** (the boomerang): `returns_after` on the shot file turns it round. While it's out you can't throw again. Its right mouse action has the Recall delivery.
- Yours hit like a bullet: heads and weak spots count, it carries the weapon's tags, conditions and effects, and what you were doing when it left. The kill belongs to the weapon that threw it.

## Swung weapons

The hammer, the plasma whip and the chainsaw. The `Swinger` works all of them from their files. The sword is not one: it has its own code.

- An action with the Press trigger plays its `swings` in turn; click in time for the next one (`combo_window`). With the Charge trigger it winds up and swings harder the longer you held it.
  With Hold it keeps going, and hits again every `repeat_every` seconds.
- A hit's push, lift and pull are in the `SwingDef`'s hits ([hits.md](hits.md)). Something too heavy to pull takes you to it instead (`pull_you_speed`).

## Heat

- **The rifle**: every bullet heats it (`heat_shots` = how many fill it). Full, it stops for `overheat_stop` seconds. Burn Out fires by itself, faster, for as long as the heat it had. The gun, and an
  arc under the crosshair, show it: `GunHeat`, `WeaponStats` (Heat, Burn Out).
- **The chainsaw**: `heat_per_s` while it runs. Full, it stops until it's cold.

Heat belongs to the weapon, so it cools in the holster too.

## The holder (Arsenal)

`player.arsenal` (scripts/weapons/arsenal.gd) has your weapons and works none of them: which one is in your hands, switching (`switch_to`, `set_weapon`, `swap_time`), one
`WeaponInstance` each with its magazine, cooldowns and heat. It tells the handlers when your hands change. `arsenal.held_stats()` is null when you don't hold a gun: outside the Gun, ask that, never `gun.stats`.

## Handlers: who works a weapon

A handler is a node on you that does the using. `kind` in the `WeaponDef` says which one:

| Handler | Works | Where |
|---|---|---|
| `Gun` | everything that shoots or throws | scripts/weapons/gun/, one file per job: bullets, spread, heat, magazine, view, sounds |
| `Sword` | the sword | scripts/weapons/sword/: `SwordSwing` (a slash), `SwordGuard`, `SwordHits`, `SwordPath` (where the blade goes), `SwordView` (what you see) |
| `Swinger` | swung weapons | scripts/weapons/swung/ |

All three extend `WeaponHandler` (scripts/weapons/weapon_handler.gd). Its methods are the questions the rest of the game asks: what the HUD shows (`readout`, `draw_crosshair`), how it changes your view and
speed (`fov_mult`, `look_mult`, `move_mult`), what happens when it's put away. The player and the HUD never ask "is it the sword?".

`player.buttons` (`WeaponButtons`) gives the mouse buttons only to the handler of what you hold.

A new weapon in one of these families is only files. A new family is a new handler and a new `kind`.

## Two weapons at once

Lab > Weapons > All weapons: switching and carrying > **Hold Two Weapons** (`Arsenal.two_weapons`; off = one, as always). A blade and a gun are held together, one in each hand; any other weapon you take
out is held alone, and plays with its usual keys. From behind (F5) Keres has both in her hands too, each in the hand you have it in.

| Key | Action in the input map | With two weapons |
|---|---|---|
| Left click | `fire` | the weapon in your left hand |
| Right click | `aim` | the weapon in your right hand |
| F, both side mouse buttons | `guard` | guard and parry, whichever hand the blade is in |
| R | `second_ability` | the gun's second use (with magazines on, R reloads as well) |
| B | `swap_hands` | the two change hands |
| Middle mouse, held | `weapon_radial_two` | the weapon wheel (B is taken) |

- `player.hands()` = who works what you hold, one or two handlers. `arsenal.slot` is still the one of them the rest of the game calls "the weapon in your hands"; ask `in_hands(slot)`, `slot_of(handler)`,
  `hand_of(handler)` when it matters which one. `Arsenal._with` says which weapons go together.
- `WeaponButtons.button_of(action, hand)` is the one place that says which button an action is on.
- A weapon is made for the right hand. In the left one it is drawn in a mirror: a handler turns what it works out itself with `sided()` / `sided_turn()`, your left arm is the right one with its shapes
  turned round (`MirroredMesh`).
- Two guns or two blades at once: not yet. Each kind has one handler (`Gun`, `Sword`), so that needs a second one of it.
- No punch while both hands are full.
- From behind all of her is made for the blade in her right hand (`ThirdPersonFigure`, `KeresFigure`). With it in her left one her whole node is turned over (`WholeBody.mirrored`, `turn_round`), and
  what you see of her is turned back: her armour, hair and hands stay on their own sides. So in there "right" is the blade's hand and hand 1 is the gun's. What comes from outside (a wall, a hit, the way
  she turns) goes in through `sided()`. What she remembers from one picture to the next has to be in `_other_way_round()`, or it jumps when the weapons change hands.
- With both she runs the way she goes, like with the sword alone, and turns to the crosshair to shoot. A shot doesn't stop a slash or her guard. The gun is up before the bullet leaves
  (`Gun.fires`, `ThirdPersonBody._on_fires`). At the hook she reaches out with the gun in her hand: no launcher, the chain comes from her wrist. She drinks
  with that hand: the gun is away till she has drunk.

## What two weapons do together

Always a file of its own in `scripts/weapons/together/`, and a node on the player: it listens to both weapons (their signals, `player.arsenal`'s events), and neither weapon knows of it. So a new one never
touches the weapons, and one that isn't fun is thrown away by deleting its file and its node. It says when it happened with a named moment of its own (`player.did`), which the style meter can listen to.

- **The cut bullet** (`CutBullet`, Lab > Weapons > Two weapons: the cut bullet): shoot, and cut while the shot's line hangs in the air. Both halves fly where you look, each as strong as the shot
  (`GunShot.half`). A half's hit carries the cut's plane, so who it kills falls apart the way your blade went. It isn't the blade touching him, though (`BladeCut.by_bullet`): it wounds like a bullet,
  puts no blood on your sword and doesn't cut the Tapeworm through. The style meter names it when a half hits (CUT BULLET).

## Weapon events

Every weapon tells the same things on `player.arsenal`, with its `WeaponDef` and the action's id:

| Signal | When |
|---|---|
| `used` | a shot left, a swing began |
| `charging`, `released` | a held action began to charge, was let go |
| `landed` | one of its hits landed |
| `blocked` | it stopped a hit on you |

Any hit of yours, from a weapon or not, also comes through `player.hit_confirmed`. Named moments ("perfect_reload") come through `player.did`. Listen to these, not to one weapon.

## The model in your hands

Everything in your hands is drawn in front of the world, so a wall doesn't swallow it (`WeaponModel.mark_view`). A shader of ours on a weapon needs two lines for that:
`instance uniform float in_front : instance_index(4) = 1.0;` and, in vertex(), `Z_CLIP_SCALE = in_front;`. A test names the part that lacks them.

Your hand holds a weapon where its scene has a `HandHold` called `Hand`; a weapon without one keeps its own grey grip hand. How every gun moves with you is `HeldMotion`.

## Carrying: what you have and how you switch

`Loadout` (scripts/weapons/loadout.gd), Lab > Weapons > All weapons: switching and carrying. How the final game does this isn't decided, so each choice is a switch:

- **Carry**: everything there is, or a loadout of a few slots that you fill on the pause menu's LOADOUT page.
- **Switching**: number keys, mouse wheel, or a ring of weapons (hold B; the middle mouse button with two weapons).
- **Changing the loadout**: anywhere, outside fights, or only at a loadout rack (`scenes/level_kit/gameplay/loadout_rack.tscn`). After a death L opens the page.

## Ammo

`Ammo` (scripts/weapons/ammo.gd), Lab > Weapons > All guns: ammo. **Endless Ammo** is on: no magazines, no reloading, nothing on screen counts bullets. Off, the choices are: magazines only, a reserve for each
gun, or one shared pool, with pickups from kills (`scenes/level_kit/gameplay/ammo_pickup.tscn`) and a slow refill. A gun has a magazine if its action's cost says so (`Gun.has_magazine`).

## The test range

- **The weapon range**: Lab > Testing > Where you start, "Weapon range", or `mode range` in the console. Targets from 10 to 200 m, a group, a heavy one and a light one, two in water. Over each: the last hit, its tags, damage per second.
  The target is a level part (`scenes/level_kit/gameplay/range_target.tscn`), so you can put one in any level.
- **Any shot file**: Lab > Testing > Fire any shot file. While it's on, right mouse fires the file you pick there. It's off again at the next start.
- **`--only=weaponlist`** checks that every weapon's files are whole. `--only=ttk_a,ttk_b,ttk_c` fires each one and checks how long it takes to kill (`tests/data/weapon_ttk.tres`).
