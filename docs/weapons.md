# Weapons

Every weapon you carry is files, edited in the Inspector. Nothing else in the game names a
weapon: the HUD, the wheel, the pause menu, the Lab, the codex, sounds, bosses and the
consultant all read these files.

## The files (resources/weapons/)

| File | What it is |
|------|------------|
| `NAME/NAME_weapon.tres` (WeaponDef) | what the weapon is: its id, name, kind (which handler works it: gun or blade), how it's used, its crosshair and aim help, its model, shot looks and sounds, what its hits are (hit tags, posture, condition build-up, effects), its codex text |
| `NAME/NAME_stats.tres` (WeaponStats, guns only) | how it shoots: damage, fire rate, spread, recoil, magazine and reload, charge, pierce, crosshair style, aim, how it kicks in your hands (`kick_*`: back, up, side, return, bounce, while aiming; since 2026-12-17, each gun its own, set to what `shot_weight` gave it before), whether you carry it (`in_loadout`) |
| `sword/sword_stats.tres` (BladeStats, blades only) | how it cuts: damage and combo, lunge, guard and guard meter, its moves (dash cut, plunge, slide sweep, grapple strike, each on/off with its numbers), cuts, look, feel and sway, whether you carry it (`enabled`). On the WeaponDef as `blade`; the Sword works the blade in your hands with your copy of it (the Lab's "Sword" section edits that copy) |
| `scripts/weapons/momentum.gd` (no file per weapon) | speed into damage, the same for every weapon (2026-12-22): x1 running, x2 at 25, x3 at 60, x4 off. Only the sword does less standing still (its own setting, half). Lab > Weapons > All weapons: more damage when you move fast |
| `NAME/NAME_streak.tres` (StreakDef, guns) | how its shot looks (Lab: its "shots"): the bullet (colour, width, length, speed, Softness, Middle Color, Front and Back Width for a taper, Back Fade, Glow), the flash at its tip (colour, size, Flash Length and Width, Time, Randomness, Spikes and Spike Count, Softness, Middle Color, Light and Light Reach), the trail (length, width, opacity, its own colour, Trail Stays and Trail Fade Time: it hangs where the shot went) and where it lands. Each gun its own since 2026-12-17 |
| `scenes/weapons/models/NAME_hands.tscn` (guns) | its model: points forward (-Z), a "Muzzle" marker where shots leave, a "Grip" part where the hand holds it |

## A new gun

1. Make a folder for it in resources/weapons, copy a gun's three files into it (e.g. `rifle_weapon.tres`,
   `rifle_stats.tres` and `rifle_streak.tres`), rename them, and point the new WeaponDef's `stats` and
   `streak` at your copies.
2. Give it a new `id` (never reuse one) and a `title`; set `lab_section` (its Lab section's
   name) and `lab_tab`.
3. Make its model (copy a `*_hands.tscn`) and set `hands_model`.
4. Add the WeaponDef at the END of `weapons` in the roster (resources/weapons/roster.tres, in the
   Inspector), and into its `key_order` where its number key should be (left out: it goes last).
   The roster also says the weapon in your hands when the game starts (`start_weapon`: the sword for now, 2026-12-18; was the hand cannon; after that, what you hold comes with you through every door, 2026-12-19: `Arsenal.left_with`), what a new player carries (`default_loadout`) and where weapons sit on
   the wheel before it's arranged (`default_wheel`: 8 places, up first, then clockwise).
5. Give it hit sparks of its own (`hit_sparks`: copy one in resources/fx/hits) and a line with them in `Fx.HITS`
   (scripts/autoload/fx.gd), named "<its lab_section> hit sparks". Then a place for its sections in the Lab:
   `LabLayout.TABS` (scripts/lab/lab_layout.gd). The weapon check (`--only=weaponlist`) names whatever is missing.
6. Tune it in the Lab (its own section) and save the numbers into its WeaponStats.

Its actions come with the copy (`actions`: shoot on left mouse, aim on right). A semi-auto gun
(one shot per click, the pistol): give it the tap_shoot action (Press trigger) and the "tap" tag
(the weapon check holds a ranged weapon's tags to how its left mouse fires: "tap" = Press,
"charge" = Charge). Add its id and a time-to-kill range to tests/data/weapon_ttk.tres. A charging gun:
the charged_shot action (Charge trigger) and a `charge_time`.

Its crosshair follows its live spread in the style its WeaponStats picks (cross, circle, dot, small cross).
A charging gun (Charge trigger, `charge_time` above 0) shows the charge ring on every style and plays its
WeaponDef's `charge_sound` / `charge_full_sound`. A bolt-action gun shows the bolt ring.

## What its hits are

`hit_tags` say what its hits ARE ("bullet", "precise", "beam", "explosive"...), never which
weapon it is. Enemies built on the fight kit answer those words (a weak spot that takes double
from "precise"), so a new weapon works on every enemy from day one. `posture_mult` says how
hard it staggers.

Every tag, on hits (weapons, shots, swings, effects, reactions, weak spots, posture) and on
weapons, comes from **one known list**, resources/tags.tres (TagBook), each with what it means
in plain words. A new tag goes there first; a test reads every file and fails on one that isn't
listed (a typo would quietly match nothing).

## The codex

`full_name` ("assault rifle") is its name in the codex and the key list. `codex` is what the
codex says: a gun's line goes on the Guns page (only guns you carry from the start), a blade
gets a page of its own. `{key}` becomes its number key; `{do}`, `{tell}`, `{bad}` ... `{end}`
colour words like the rest of the codex.

## In front of the world
Everything in your hands is drawn in front of the world, so a wall or an enemy you stand against doesn't swallow it (the user, 2026-12-19: "i feel like my player has no
VOLUME", then "Fix it"). `WeaponModel.mark_view()` does it for every part. A plain material needs nothing. A shader of our own needs `instance uniform float in_front : instance_index(4) = 1.0;` (the same index everywhere: a part with two materials reads only the first one's)
and `Z_CLIP_SCALE = in_front;` in its vertex(); a test names the part that lacks it. Lab > Weapons > All weapons: how they look in your hands > Weapon In Front.

## Handlers: who works a weapon

A weapon's `kind` says which **handler** works it. A handler is a node on you that does the
using: the **Gun** (every gun, from its WeaponStats; its magazines and reloads), the
**Sword** (its own code; its model is scenes/weapons/models/sword.tscn, the same for friends,
and every hold, cut arc and guard pose is data in resources/weapons/sword/sword_poses.tres) and the **Swinger** (the hammer, the whip: swings from files and
animations, "Swung weapons" below). All extend `WeaponHandler` (scripts/weapons/weapon_handler.gd):

- `works(def)`: does it work this weapon? `carries(def, slot)`: is it in your loadout?
- `in_hand()`: is what's in your hands one of its weapons?
- `current_spread()`: the crosshair's size right now. `lab_target(def)`: what the Lab tunes.
- `readout(def, hud)`: what the HUD's weapon part shows (bottom left): a big number (ammo,
  the sword's "x1.4"), small text after it, a thin bar with ticks, a zone and a marker, a line
  in place of the name ("reload: R in the gold"), a word after it ("perfect"). The HUD draws it
  the same way for every handler, so a new family gets its readout by filling this in.
- round the crosshair it draws its own (the HUD calls it on whoever is held, and names no
  weapon): `draw_crosshair(hud, c, outline)` for its own crosshair (its file's crosshair "Its
  own"; true = it drew one), `draw_over_crosshair` (the gun's charge and bolt arcs),
  `draw_meter` (the gun's reload ring and low-ammo count, the sword's guard meter; the hook
  draws its ring the same way). `speed_tint()`: the speed lines' colour (the sword: white to gold with its speed damage),
  `reloads()`: R reloads it, `count()`: its count (ammo), for the panel's show-on-change.
- `fov_mult()`, `look_mult()`, `move_mult()`, `scoped()`: what it does to your view, turning and
  speed right now (aiming down sights, a raised guard). The player multiplies every handler's
  answer (`player.aim_fov_mult()`, `look_scale()`, `max_ground_speed()`, `scoped()`), so one
  being put away mid-aim fades out smoothly.
- `tell_used`, `tell_charging`, `tell_released`, `tell_landed`, `tell_blocked`: it tells the
  holder's weapon events (below) what its weapons did. `reach_of(def)`: how far its close hits
  reach (enemies see a swing coming from there).
- the holder tells it: `putting_away(slot)` (a switch away started: stop a charge, a reload),
  `kept(slot)` (called off half-way), `hands_changed(old, now)` (your hands changed).
- its own sounds: it connects its signals to `Sfx.play` itself (the gun: GunSounds); Sfx names
  no weapon.
- online: `net_event.emit(kind, args)` for what friends should see, `event_id` (stable, sent),
  `show_remote(kind, args, r, at)` to play it on a friend's copy. Net binds every one the same
  way (`player.event_sources()`: the handlers). The gun's shots alone go their own way (one
  message a shot, every pellet in it). The fist and the hook are moves (Ability, in
  scripts/abilities/ with the dash and the slam): they go online, count and draw the same way
  as every move (Ability.net_event, bind_telemetry, draw_meter).
- named moments: `player.did.emit(&"perfect_reload")` and the like. Your state (`mark`), the
  style meter (the book's moves with that `event`), the HUD's flashes and the view's jolts
  listen to `player.did`, never to one weapon.

`player.handlers` lists them; `player.handler_of(def)` and `player.held_handler()` find them.
**A new family of weapons** (a bow that fires projectiles, a hammer swung by animation, a
whip that reaches and pulls) is a new handler plus a new `kind`; **a new weapon in a family**
is only files: the Swinger works any swung weapon from its files.

## The holder (Arsenal)

`player.arsenal` (scripts/weapons/arsenal.gd) holds your weapons; it works none of them:

- one `WeaponInstance` per weapon in the list (`instance(slot)`, `held()`): its file, its slot,
  your own copy of its numbers (`stats`, guns: the Lab edits the copy, later upgrades and mods
  will; the weapon's file stays as it is for friends, the codex and the next start), and what
  stays with it when you put it away (its magazine, cooldown, a background reload).
- which one is in your hands (`weapon`, `def()`, `coming()` mid-switch, `bare()`), what you
  carry (`loadout()`, from the Loadout's choices; `weapons_on()`), a weapon's number key (`key_of`; the
  other way round: `player.loadout.weapon_on_key`).
- switching: `switch_to(slot)` (the one in your hands goes down, the next comes up half-way;
  `swap_time`, 0.15 s, Lab > Weapons > Weapon Switch Time; a click made during it fires the one coming up, however early), `set_weapon(slot)` at once, `swap_pose()` (how far
  down every weapon's view is: the gun's and the sword's drop the same), signal `swapped(slot)`.
- it tells every handler when your hands change (above), so the Gun keeps each gun's magazine
  and `gun.stats` follows (holding a non-gun, the Gun keeps the last gun's numbers, put away;
  `arsenal.held_stats()` is null then: everyone outside asks that, never `gun.stats`).

## The test range

A place to try every weapon: Lab > PLAY > "Weapon range", or the console word `range`
(scenes/levels/weapon_range.tscn, mode 14). Targets at 10, 25, 50, 100, 150 and 200 m; a group of
four close together (spread, piercing, blasts); a heavy one hits can't move and a light one they
throw far; two standing in water (wet, shocks that spread).

Each target is a level part, **Range target** (scenes/level_kit/gameplay/range_target.tscn): a test dummy that
never fights back and never goes down. Over its head: the last hit (damage, CRIT, its hit tags,
how far it was moved or "too heavy to move"), its damage per second, how long your hits took to
deal 100 (a player's health) and the conditions on it (or how full their meters are). Quiet for
3 s, it starts over and steps back to its spot. In the Inspector: `title`, `weight`,
`tier` (how tough against build-ups: Normal by default, so a launch or a shock shows; a Boss
target needs 2.5 times as much), `kill_health` (the "takes out" amount), `rest_after`, `dps_window`, `readout`. Drop more into
any level the same way.

## The weapon check

A test (`--only=weaponlist`) fails until a weapon file is whole: its own id and a title, an
action on left mouse (one per button), a category, weapon tags and hit tags from the known
list, a reach, codex text (the codex adds a grey line of its parts: category, tags, what each
button does), a Lab section, a readout the HUD can show (a magazine cost needs a magazine), a
model in your hands (guns) and one friends see, and time-to-kill targets
(tests/data/weapon_ttk.tres) if you carry it at the start.

## Actions

A weapon is a list of actions (`WeaponDef.actions`, each a `WeaponAction` file; the ones several weapons use in
resources/weapons/shared/: shoot and aim; one weapon's own in its folder, NAME_action.tres):

| field | what |
|---|---|
| `id` | stable name; the weapon events say it (`&"fire"`, `&"aim"`, `&"slash"`, `&"guard"`) |
| `word` | its word on the key list ("shoot", "aim", "slash", "guard") |
| `button` | left mouse (Primary) or right mouse (Second); one action per button, except that aiming can share right mouse with a second use ("Second shots") |
| `trigger` | Press (once per click), Hold repeats (held, again as soon as it can), Charge (hold, let go), Hold (on while held: aim, guard; a swing kept going: the chainsaw) |
| `delivery` | Hitscan, Swing, Projectile, Stance (it changes you: aim, guard), Recall (calls back what it threw: the boomerang) |
| `cost` | None, Magazine (size and reload: its gun numbers; the Lab can turn the magazine off) |

A handler asks about its own action (`player.buttons.held(self, &"fire")`), and the file says
which button that is. The Gun fires by its shot's trigger (`charges()`, Press = one shot per
click) and spends a magazine by its cost (`has_magazine()`: R reloads, ammo pickups, the HUD's
reload ring and hint). Enemies read a hitscan delivery as a shot down your aim. The sword keeps
its own code behind slash and guard (its moves, dash cut, sweep, plunge, come out as their own
action ids in the events). Each new trigger, delivery and cost comes with the first weapon
that needs it (added at the END of its list: files store the number); hits still come from the
weapon (its gun numbers, `hit_tags`) until a weapon has two different hits (the hammer).

## Second shots (right mouse)

How the guns are used since 2026-12-15 (docs/design/weapons_redesign.md). Three switches in Lab >
Loadout, "On the move":
- `steady_on_the_move` (on): running, jumping and swinging add no spread.
- `aim_needs_scope` (on): only guns with a scope (`ads_scope`) aim. `WeaponStats.can_aim()` is the one
  place that decides; a gun that lost its aim keeps the steadier recoil aiming gave it.
- `shots_push_you` (off): the shotgun's old blast jump and air kick on left mouse.

`WeaponDef.second_now(stats)` says what right mouse does now: of the second actions that are allowed, the one
`WeaponStats.right_mouse` picks (from 0, in the file's order; Lab: the gun's section, "Right Mouse"). The others are kept for
its variants later (the user, 2026-12-17: "each gun have a special ability at right click and each weapon will get some
weapon variants (like ultrakill. not complete copy, but inspired)"). A gun's file lists aim first, so turning aiming back on
gives it the button.

- **The hand cannon's charged shot** (pistol/charged_pierce_action.tres, Charge trigger; right_mouse 0, the toss is 1). The user:
  "the hand cannons right click (special ability) will be a charged shot", "check how ultrakill does it" (its Piercer: hold
  0.5 s, a beam that hits 3 times, letting go early cancels, 2.5 s rest, the revolver works meanwhile). Ours: hold right mouse
  `charged_time`, let go at full charge: a beam through `charged_pierce` enemies after the first, each hit `charged_damage`
  times a shot (head hits double as usual); sooner, nothing fires. Rests `charged_rest`; left mouse works meanwhile
  (`Gun.tick_second_charge`). Charging: the cells, the fire and the screen swell, the prongs creep open, the HUD's charge
  arc fills; the beam is thicker (its streak `by_charge`).
- **The AR's heat and Burn Out** (WeaponStats "Heat" and "Burn Out"; rifle/burn_out_action.tres; right_mouse 0, the grenade is 1).
  The user: "the AR should overheat gradually, until 50 bullets (the until 50 bullets is for me to try it. there should be
  relevant setting). so we need some kind of indicators for overheating and cooling down", then ULTRAKILL's Overheat
  nailgun as the model. Every bullet adds 1/`heat_shots`; the 50th overheats it: it can't fire for `overheat_stop` and is
  cold after. `heat_cools_after` seconds after your last bullet it cools, `heat_cool_time` from full to cold. Kept per
  weapon (WeaponInstance), cooling in the holster. Right mouse, **Burn Out**: it fires by itself, `burn_rate` times as fast,
  each bullet `burn_damage` and `burn_builds` Burning, for `burn_time` times its heat, and is cold after. Shown on the gun
  (the pipes red to nearly white, the engine's cells, the screen counting the bullets left), and in an arc under the
  crosshair (Lab > HUD & screen > Heat arc). Taken from ULTRAKILL: build heat, spend it in a faster burst, its length set by
  the heat. Ours: no heatsinks or slower firing; it overheats and stops instead; the bullets burn.

A second action with the Hitscan delivery is a **second shot**: `Gun.try_second()`. It fires
`second_rounds` rounds at once at `second_damage` each, throws you `kick_push` m/s away from your aim, and has
its own rest (`second_rest`), kept per weapon. For `kick_hold` seconds your keys can turn the throw but not
brake it (`Player.keep_thrown`), or holding forward would cancel it. It never waits for the last normal shot and cuts a reload
short. The shotgun's **Kickback** (shotgun/kickback_action.tres) is the first; the rifle's **grenade** (rifle/grenade_action.tres) throws a shot file instead (Projectile delivery), and `shoot_size` on that file lets you shoot it in the air. The
pistol's **toss** (pistol/toss_action.tres) throws one unfired bullet up (a TossDef: pistol/tossed_bullet_shot.tres). It harms nobody;
hit it in the air with anything (a bullet, an arrow, a blast, the sword, a swung weapon, your fist: Shot.shootable_on
and Shot.ignite_where) and its `ignites` file flies from there: first through every other
tossed bullet in the air, the nearest each time (`chain_range`; `chain_damage` more for each), then at the enemy nearest your
crosshair, on its weak spot (`Combat.weak_spot`: the body part that takes the most from it, so a new weak part is found by itself). A second shot's
action can still `builds` conditions on what it hits. While a second shot rests
(`second_rest`) a thin ring round the crosshair fills up. Its events say `&"kickback"`,
recordings count `second_<id>` and write `second` and `aimed` in each "gun" line.

## Weapon events (on the holder)

Whatever the weapon, it tells the same events on `player.arsenal`, with which of its actions
(`&"fire"`, `&"slash"`, `&"guard"`, a sword move like `&"plunge"`):

| event | when | who listens |
|---|---|---|
| `used(def, action)` | an action started: a shot left, a swing began | enemies reading you (a close weapon: a strike within its reach; a hitscan gun: a shot down your aim), your state (`swung` / `fired`), recordings (`used_<id>`) |
| `charging(def, action)` | a held action began charging (the rail) | |
| `released(def, action)` | a held action was let go: fired, or dropped | |
| `landed(def, action, result)` | one of its hits landed (a projectile's too, later); `result.weapon` says which | recordings (`landed_`, `dmg_`, `kills_<id>`) |
| `blocked(def, action, perfect)` | it stopped a hit on you: a guard, a deflected shot | your state (guarded, perfect guard) |

Every hit of yours, whatever landed it (a gun, the sword, a punch, a slam, a projectile), also
comes once through `player.hit_confirmed`: the hit marker, its sound, healing on hits, your
state's "hit", the hook made ready by a kill. A weapon's own sounds and looks (the rail's
hum, the sword's clang, a reload's steps) stay on its handler's own signals.

## The questions every weapon answers

Nothing asks "is it the blade?" any more. The HUD, the hands view, friends online, kill
credit, enemies reading you, the codex and the Consultant ask the weapon:

| Setting | What it says |
|---------|--------------|
| `category` | Ranged or Melee: its one main category (enemies read a melee weapon as "sword out", credit says melee; the codex shows it) |
| `tags` | what the WEAPON is, from the known list (resources/tags.tres): "automatic", "spread", "precise", "scoped", "charge", "power", "blade", "launcher" |
| `reach` | how far it reaches in metres (0: its handler says: a gun its max range; a blade's BladeStats reach starts from it) |
| `actions` | what it does, one action per button (see "Actions"): its words on the key list, its trigger, delivery and cost |
| `crosshair` | its crosshair style; -1 = from its gun stats (guns), 3 = its own (the sword: its small cross or dot, and its curves if switched on), 4 = the small cross |
| `aim_assist` | aim help with a controller; -1 = from its gun stats |
| `friend_hold` | how a friend online holds it (a gun, the blade) |
| `codex_own_page` | its own codex page (the sword) instead of a line on the Guns page |

## Buttons

`player.buttons` (WeaponButtons) hands fire, right mouse and reload to the handler working
what you hold, and only to it: the gun never fires with the sword out, the sword never swings
with a gun out. They are read live, the same frame as before, so nothing feels different.
While the Lab's test launcher is on, it takes right mouse.

## What a hit does on top: build-up and effects

- `builds`: condition build-up on every hit ("burning 10"); kit enemies fill their meters
  from it (docs/conditions.md).
- `effects`: **WeaponEffect** files (scripts/weapons/weapon_effect.gd), each "do this, when
  that": a `when` (a StateCheck file about you: in the air, sliding, just after a perfect
  dodge; empty = always), which kinds of hit (`on`: HitKind files in resources/hit_kinds/, shots, cuts and punches,
  hook punches, slams, parried shots; a new kind is a new file), and what it does: `damage_mult`, `posture_mult`, `add_tags`, `builds`, `crit`. It
  says itself in plain words (`describe()`: "x2 damage, counts as fire - while in the air").
  Applied where all your hits go (Combat.strike), so damage counts on every target; tags,
  conditions and criticals on kit enemies. For a projectile, "when" is what you were doing
  when it left you: all of you back then (flags, speed, health, moments, conditions; a frozen
  copy, PlayerState.frozen()). The base four have none yet (their jobs are phase 5).
- **Which hits:** none ticked = the weapon's own hits (a gun's shots, the sword's cuts). A
  punch, hook punch, slam or parried shot while it's in your hands keeps its own tags and
  credit; the weapon adds only the effects that tick that kind ("slams": x3 on slams).
- **Seen:** the codex lists each weapon's effects in their plain words; recordings count each
  effect that changed a hit (`effect_<title>`).

## Your projectiles

A shot file (resources/enemies/shots/, the same files enemies fire) fired by you
(`Shot.fire_yours`) is **yours**:
- it hits like a gun's ray: heads and weak spots count (`head_mult`), it flies through you and
  friends, walls stop it;
- it carries its weapon's tags, build-up and effects plus the shot's own (a fire flask
  counts as fire), and your state from when you fired it;
- the hitmarker, your "hit" moment, kill credit ("killed with") and recordings go to the
  weapon that fired it, even if you've switched since;
- what it splits into is yours too; what it leaves (fire on the floor) never hurts you;
- enemies see it coming before it lands (the threat reader's SHOT, as for a gun shot at them);
- friends online see it fly (a copy that hurts nobody: your game does the hitting).

## Arcing shots: the fire bow and the bomb launcher

A gun whose shot action has the Projectile delivery fires that action's **shot file**
(`WeaponAction.shot`, a ShotDef like any enemy's; `shot_speed` scales its speed) as yours,
instead of a ray. So a bow or a launcher is a Gun: it gets the magazine, reload, ammo pickups,
aim, the charge trigger, the HUD ring and the Lab section for free. (The plan said a separate
launcher handler, 14b 6; the Gun already did everything else, so it only learned to fire a
file.) The shot's damage scales to the gun's damage (the Lab's damage knob works); a charge
gun's draw also sets the speed, from `charge_min_speed` (a tap) to full.

| Weapon | Key | What it does |
|---|---|---|
| Fire bow | 7 | hold to draw, let go to loose (Charge trigger). The arrow (`fire_bow/fire_arrow_shot.tres`) sets what it hits burning, blasts small and leaves fire on the floor for 4 s. A tap lobs it short and weak. Replaces the old G explosive (user 2026-12-10); G is free |
| Bomb launcher | 8 | one click, one bomb (Press trigger). The bomb (`bomb_launcher/bomb_shot.tres`) hops off walls and floors up to 3 times, losing speed each hop (`bounce_keep`), and blows after 2.5 s or on an enemy |

**Your own blasts** (14b 12): they never hurt you (`self_damage` 0 on both files) and throw you
(`self_push`, `self_push_up`): a blast at your feet is a blast jump. Player.own_blast does it
for any shot file of yours; `player.own_blasted` tells listeners (the leprechauns' line).
**Warnings:** enemies see your falling shot coming (LOB) and a shot about to blow (BLAST, its
last 0.6 s), as they saw the old explosive.

**Landing marker** (14b 11; Lab, Weapons tab, "Landing marker"): with a gun whose shot falls in
your hands, a faint ring sits where the arc lands (it steps the flight ahead, `look_ahead`
seconds). Drawing a bow, it walks out with the draw. Off with a gun whose shot doesn't drop.

Numbers are first guesses (time to kill a 100-health target: bow ~12.7 s, bomb ~15.8 s at 24 m/s; the bomb now flies 30 m/s so it reaches ~45 m before hopping, inside
the weapon check's ranges). Sounds reuse "throw", "shot" and "blast".

## Swung weapons: the hammer and the plasma whip

A weapon of kind **Swung** is worked by the **Swinger** (scripts/weapons/swung/swinger.gd), the shared
swing handler (14b 7): a new swung weapon is only files and a scene, no code. Its swings are
built the way an enemy's moves are (MoveDef + its animation):

- **What a swing hits** is a swing file (`SwingDef`, `NAME_swing.tres` beside its weapon): its hits (each a
  HitDef: the hit shape it uses, damage, tags, build-up, push / lift / pull), its sound, a short
  freeze when it lands, and `then` (the swing a click plays right after it).
- **How it plays** is the animation of the same name in the weapon's model scene (a
  `SwungModel`: scenes/weapons/models/hammer_hands.tscn, plasma_whip_hands.tscn), on its
  "Moves" AnimationPlayer. Its method track calls `tell()`, `strike_on("Shape")`,
  `strike_off("Shape")`, `step(forward, side)` (a lunge), `chain()` (from here the next click
  goes straight on) and `recover()`. The hit shapes are HitShapes (Area3D) in the scene, by
  name; yours sits at your camera, so a shape 2 m ahead of the scene's origin hits 2 m ahead
  of you. A hit lands once on each thing each time its shape goes live. Edit timing and reach
  in the editor's animation panel.
- **Which swings a button plays** is its action (`WeaponAction.swings`, delivery Swing):
  a Press trigger plays them in turn (a combo: clicked again in time, the next one; after
  `combo_window` it starts over); a Charge trigger winds up while held (the scene's "charge"
  animation) and swings the first one on release, harder the longer it was held.
- **Its numbers** are a `MeleeStats` file, the weapon's Lab section: damage and speed
  multipliers, the combo window, charge time and the damage of a quick tap, how fast you move
  while swinging and charging, how a too-heavy pull takes you to it, how heavy it feels.

| Weapon | Key | What it does |
|---|---|---|
| Hammer | 9 | click: side, back, overhead (heavy hits, posture x2; the overhead also "slam"). Hold right mouse to wind up, let go: an uppercut that **launches** (full charge builds Launched 100; tougher enemies need more, bosses resist). A click right after the uppercut is the overhead (its `then`): on something in the air it **spikes** (the Spike reaction). You move at 60% while swinging, 50% winding up |
| Plasma whip | none (the weapon wheel or the mouse wheel) | click: a lash reaching 8 m that builds **Shocked** (34 a lash: three or four in a row jolt a normal enemy; through water it chains, the Chain shock reaction). Right mouse: a pull (16) that drags what it catches to you, stopping in front of you; too heavy to move, it **pulls you** to it instead (`pull_you_speed`) |

Friends online: each swing goes out as a "move" event (slot, swing id); their copy of you
plays the same animation on the same model in its hand (`RemotePlayer.play_move`). The hits
are dealt by your game only. New hit tag "shock", new weapon tags "blunt", "reach", "pull".

**Number keys past 9** (14b 13): keys 1-9 follow the weapon order; a 10th weapon has no number
key and comes up from the weapon wheel or the mouse wheel (its codex text says "weapon wheel").
A loadout (Carry: Loadout) puts any weapon on its slots' keys.

Numbers are first guesses (time to kill the reference enemy: hammer ~10.7 s, whip ~17.2 s).
Sounds reuse "swing" and "swing_big".

## Held swings and heat: the chainsaw

An action with the **Hold** trigger and the Swing delivery runs its first swing for as long as
the button is held (`Swinger._tick_hold`): its animation loops (set the animation to loop in
the editor), its shape stays on, and a swing with `repeat_every` (SwingDef) hits the same thing
again every that many seconds while its shape stays on. Let go and it stops; the model goes
back to its rest pose (the scene's "RESET" animation: `SwungModel.rest()`, also used when a
swing is cut short).

**Heat** is the cost: MeleeStats "Heat" (`heat_per_s` while it runs, `cool_per_s` when it
isn't, held or not). A swing can cost heat in one go (`SwingDef.heat`). Full, it overheats: it
stops, and nothing that heats it plays until it has cooled right down. The HUD's bar under the
crosshair shows "heat" (orange), "overheated" (red) while it's locked (`Swinger.readout`).
While a held swing runs, other presses wait (no rip while cutting).

| Weapon | Key | What it does |
|---|---|---|
| Chainsaw | none (the wheel) | hold left mouse to cut: a 2 m bar that hits 10 times a second (8 each) and builds **Rattled** (7 a hit: about 3 s of grinding cuts a normal enemy's wind-up; the interrupt job, like the rifle). Right mouse rips: one hit of 30, Rattled 40, a third of its heat at once. 5 s of cutting overheats it; it cools in 2 s. You move at 70% while it runs |

Friends: the cut goes out as a "move" (it loops on their copy), letting go as a "move" with no
swing (back to rest); a wind-up as "charge" (the hammer's, too: their copy shows it, their arm
doesn't swing). New hit tag "saw", weapon tags "hold", "heat". The model's hit shape and its bar
mesh share a name ("Bar"): `SwungModel.shape()` only takes hit shapes.

## Thrown and back: the boomerang

ShotDef "Coming back": `returns_after` seconds out (slowing by `out_slow` toward the far end),
it stops and flies straight back to who threw it along the way it came, speeding up again
(`return_speed`, over `return_ramp` seconds). Straight back matters: a wide turn (the first
build) swung 5 m to the side and missed everything on the way back. A wall or floor on the way
out turns it back early; back at them it is **caught** (ends quietly: no blast, no split). `pierce`: it flies on through what it
hits, each thing once on the way out and once on the way back. `spin` turns its look flat as it
flies. Any shot file can use these (an enemy's too: it comes back to the enemy).

The boomerang is a Gun firing that file (Projectile delivery, Press trigger, cost None: no
magazine). While it's out the gun can't throw again (`Gun.thrown_out()`; a click waits in the
fire buffer); its model's "Thrown" node hides (`WeaponModel.show_thrown`, the same on a
friend's copy) and comes back when it's caught. Right mouse is a new delivery, **Recall**
(`boomerang/boomerang_recall_action.tres`): it turns round now (`Gun.recall()`). Friends: their throw comes
as their "your_shot" (it flies back to their figure), their call-back as "recall".

| Weapon | Key | What it does |
|---|---|---|
| Boomerang | none (the wheel) | click to throw: ~15 m out and back, 26 a hit, through everything in a line (once out, once back: the group on the range takes it twice each). Right mouse calls it back early |

New weapon tags "returns", "pierce"; hit tag "boomerang". Numbers are first guesses (time to
kill the reference enemy: chainsaw ~16.3 s, boomerang ~27.7 s from 10 m: one target at a time
is its weak case). Sounds reuse "swing", "swing_big" and "throw".

## The Lab's test launcher

Lab, Testing tab, **Test launcher**: turn it on and right mouse fires any shot file as yours
(pick it in `shot`; speed, damage and head bonus are knobs; `home_on_aim` lets homing shots
home on what you aim at). Its switch isn't saved: every start has it off, so right mouse
is always your weapon's when the game opens (any Lab knob can do this: `lab_not_saved()`). It's for trying projectile ideas before they're weapons; it isn't
a weapon you carry (`test_launcher/test_launcher_weapon.tres`, not in the weapon roster).

## Jobs: what each weapon is for (phase 5)

Each gun has a job, built from shared parts (files and Lab knobs), so new weapons can share
them:

| Weapon | Job | How (where to tune it) |
|---|---|---|
| Assault rifle | **interrupt** | its hits build **Rattled** (`rifle/rifle_weapon.tres` builds, 9 a hit; `rattled.tres`). Full, it cuts the wind-up it's in, or the next one within 3 s. A control condition: each one in a row needs a longer stream, bosses longest |
| Shotgun | **clear shots** | each blast pops enemy shots in front (WeaponStats "Clear Shots": `clear_shots_range` 7 m, `clear_shots_cone` 30°). Not shots that can't be blocked, not behind walls. Moment `cleared_shots` |
| Sniper | **weak spots, openings** | effect files on it: `sniper/sniper_weak_spot_effect.tres` (x1.5 on a weak spot), `sniper/sniper_opening_effect.tres` (x2 + critical + "OPENING" on an enemy that's broken, recovering, flinching or held) |
| Sword | break posture, defense, mobility | unchanged |
| Pistol | none: the simple gun (key 2, right after the sword) | left: one shot per click (the Press trigger, `pistol/tap_shoot_action.tres`), up to 4 a second; accurate from the first shot, light, quick reload, head hits x2 (`pistol/pistol_stats.tres`). Built only from files: the first proof that a new gun needs no code |
| Hammer | **break posture, launch + spike** | heavy hits (posture x2), the charged uppercut launches, the overhead right after spikes (`resources/weapons/hammer/hammer_*_swing.tres`) |
| Plasma whip | **reach, pull, shock** | 8 m lashes build Shocked (chains in water); its pull brings enemies in or takes you to heavy ones (`plasma_whip/whip_*_swing.tres`, `plasma_whip/plasma_whip_stats.tres` pull_you_speed) |
| Chainsaw | **interrupt** (up close) | held, it grinds Rattled in fast (7 a hit, 10 a second); the rip adds 40 at once (`chainsaw/chainsaw_*_swing.tres`); heat limits it (`chainsaw/chainsaw_stats.tres`) |
| Boomerang | **hits two** (a line) | through everything in a line, out and back (`boomerang/boomerang_shot.tres` pierce, returns_after) |

Effects can ask about the target: `target` (a weak spot, an opening) and `target_has` (a
condition on it); `word` shows at the hit. A kit fighter answers `target_facts(at)`.
**Cue:** every condition building up on an enemy shows a small ring right of its health bar.
Recordings count `shots_cleared`, `windup_cuts`, `enemy_<condition id>` and `effect_<title>`.

## Carrying: what you carry, switching, ammo (phase 6)

**Which weapons exist** (the user, 2026-12-19: "for every weapon i need an on off switch in the settings, for whether it "exists" in the game or
not"): Lab > Weapons > Which weapons exist, one switch each (a gun's and a swung weapon's `in_loadout`, a blade's `enabled`). Off: no number key and no
gap, not on the wheel, in the ring, on the LOADOUT page or in the guide; its settings stay in the Lab. All off: empty hands, the punch works. A
new weapon needs its line in that list (`LabLayout.TABS`; a test says so).

**Endless Ammo** (since 2026-12-16, on from the start, being tried: Lab > Weapons > All guns: ammo): no magazines, no reloading, nothing on screen counts bullets; the perfect reload and its damage boost go with it. The pistol's screen shows its pulse instead of the rounds. Off: everything below. `Ammo.endless`, `Ammo.limited()`, `Gun.has_magazine()`.

The game flow isn't decided yet, so every choice here is a Lab switch: play and the
recordings show what works. Keyboard and mouse only for now (the controller is unchanged).

**Lab "Carrying"** (Weapons tab, `scripts/weapons/loadout.gd`, `player.loadout`):

| Knob | Options |
|---|---|
| `carry` | **everything** (every weapon that exists, on the keys in the roster's order: 1 sword, 2 pistol, 3 rifle...; one that doesn't leaves no gap) / **a loadout** (keys 1, 2, 3... are its slots) |
| `slot_count` | 1-8 slots (default 4). A slot can be empty; all empty = only your punch |
| `number_keys`, `scroll_cycles` | the number keys / the mouse wheel switch |
| `radial` | hold **B** (or the mouse's back side button): your weapons in a ring, move the mouse to one, let go. `radial_pick_px`, `radial_time_scale` |
| `items` | **cycle in fights** (T, Z, as before) / **set in your loadout** (one throwable, one consumable) |
| `change_where` | anywhere / outside fights (no fight on, no enemy after you) / only at a **loadout rack** |
| `change_on_retry` | a fight's death screen: **L** opens the LOADOUT page before you try again |

You set the slots and items on the pause menu's **LOADOUT** page (carrying everything, it
shows the controller wheel's arrangement as before). They're kept between sessions
(`Settings.keep`). A **loadout rack** (`scenes/level_kit/gameplay/loadout_rack.tscn`, one in VERTIGO by the
spawn) opens the page with E. No "last weapon" button (the user's call).

**Lab "Ammo"** (`scripts/weapons/ammo.gd`, `player.ammo`), counted in magazines, so any
weapon with a magazine can use it:

| Knob | Options |
|---|---|
| `mode` | **magazines only** (as before) / **own reserve per weapon** (`reserve_mags`) / **one shared pool** (`pool_mags`; a sniper magazine costs the same share as a rifle one) |
| `kills_drop`, `drop_share`, `drop_life` | kit enemies you kill drop an **ammo pickup** (`scenes/level_kit/gameplay/ammo_pickup.tscn`, also placeable, comes back after `respawn`); it tops up the emptiest gun first |
| `trickle` | a slow refill per second |

Out of ammo: a reload doesn't start, a dry click, the HUD says "no ammo"; the HUD's small
number is what's left to reload with ("7 / 120"). Background reloads (hot swap) draw from it
too. A respawn (and so a retry) fills everything.

**Recordings:** `switch_key`, `switch_scroll`, `switch_radial`, `ammo_dry_<weapon>`,
`ammo_pickups`, and a `loadout` event on every change.

## The pistol's look: a hand cannon (2026-12-16)

The user: "i want it to look and feel more like a hand cannon gun", "i was talking more about how it looks", "bigger and more sci-fi? and
nightmarish?", then "more sci-fi/technological but keep the previous version somewhere". **Only its looks: damage, fire rate, rounds and reload are as they were.**
- **In the game:** scenes/weapons/models/pistol_hands.tscn (made by tools/bodies/hand_cannon.js). Three split rails round a fire, prongs that
  snap open, twelve cells: one goes dark with every shot. The screen on its back shows your rounds (scripts/weapons/models/hand_cannon_model.gd).
- **Kept, the half-bone one:** scenes/weapons/models/kept/pistol_hands_bone.tscn (its own meshes; made by hand_cannon_bone.js). To use it: put it
  in resources/weapons/pistol/pistol_weapon.tres, "hands model".
- It throws out no casings (a setting of every weapon: "drops casing"). Its bullets and flash are ember orange.

## The AR's look (2026-12-16)

The user: "We need to remake how the AR looks", then "do they feel like they are from the same "universe"?" (they half did), and yes to ribs and fire, "just a tad
bigger". **The guns share one body:** the hand cannon has the spine, the AR the ribs, the shotgun could get the jaw when it is remade (Claude's idea). Same blue-black
metal, same pale plates (machined, not bone), same fire. The AR nearly goes out at rest, where the pistol always burns.

- **Remade (2026-12-17), the hand cannon's long sibling:** the user: "i dont like the front side of the AR that it is like a spear", then "re-imagine and then remake the AR, so that it looks like its from the same \"universe\" as the hand cannon". scenes/weapons/models/rifle_hands.tscn (meshes: tools/bodies/ar.js, assets/models/ar/): a cage of four split rails, one size to the muzzle, round a twisting fire; coils between them go red hot while you fire; the hand cannon's pale bladed plates down its back; four prongs at the muzzle flick with every bullet; twelve glass cells in a ring on its back, facing you, fill as it heats; hoses round the hand into the wrist. Then "still the hand cannon appears bigger and looks like it's more powerful than the AR": 1.36 times as big (was 1.1), the cage shorter (its fat middle comes into view), the fire smoulders at rest (calm_embers 0.4, was 0.12), the rod out of its back short; the grenade tube, the block, the piston and the shell as before. Same script, same numbers.
- **Remade again (2026-12-17), a war engine you hold:** the user: "still the AR, doensnt look as chubby and badass as the hand cannon", and on the cells on its back "with the AR you are constantly moving forward and shooting and the back of the gun hides a lot". On top of the receiver an engine: four glass cells in a V (the hand cannon's cells, the fire inside) with brass collars, each with a pale head that pumps when a bullet leaves, in turn (RifleModel, `pump`, `pump_time`; a Burn Out blurs them). Four exhaust pipes curl back along its sides and go red, orange, nearly white with its heat. A little screen at the engine's back, facing you, like the hand cannon's: the bullets left before it overheats (0 while it's overheated). The coils are brass now, the plates over the cage only; the ring of cells on its back and the rod out of it are gone.
- **Pistons (2026-12-17):** the user: "the 4 cilinders on top of the AR instead of only their caps going up and down, the whole cylinder could go inside the weapon 😉 so they would feel like pistons". Each cylinder (glass, bands, collar, head) is one part, Cyl1 to Cyl4; with every bullet one plunges 0.04 m into its socket in the block and comes back up in 0.15 s (RifleModel `pump`, `pump_time`).
- **Kept, the ribbed one:** scenes/weapons/models/kept/rifle_hands_ribs.tscn (meshes: tools/bodies/rifle.js). To use it: resources/weapons/rifle/rifle_weapon.tres, "hands model". Blue-black armour open at the sides, four pale ribs a side round the
  opening: the block slams back with every bullet inside them, embers behind it that burn up as you fire. Thirteen cooling plates round the barrel go red hot while you fire and cool when you stop; twelve
  lamps on its back fill with the heat. Only a look, it never stops shooting. The lights on the tube underneath: the next grenade is ready.
  Its numbers (how fast it heats, cools) are on the scene's top node (scripts/weapons/models/rifle_model.gd).
- 1.1 times as big as first made (`BIG` in rifle.js). Orange flash and tracers (resources/weapons/rifle/rifle_streak.tres). It throws out its own shell: any
  weapon's scene can have one ("casing" on its top node; empty = the plain block).
- **Kept, the orange blocks:** scenes/weapons/models/kept/rifle_hands_blocks.tscn.

## The sword's look (2026-12-18)

The user: "can we also remake the sword?", "first of all the looks", then yes to Claude's idea ("lets try that and we ll see"). **Only its looks: damage, cuts and moves are as they were.**
- **In the game:** scenes/weapons/models/sword.tscn (meshes: tools/bodies/sword.js, assets/models/sword/). From the guns' forge: a long straight blade of their blue-black metal, one edge, split down its length round the same fire; pale plates with little blades down its spine; a heavy guard with five glass cells on each face; a wrapped grip and a pommel with a pale cap.
- **The fire shows how hard you'll hit:** it smoulders while you're slow (Sword > Look: Fire At Rest) and burns up to full at dash speed, flaring at top speed and on a hit; it lights the metal round it (Fire Light On Metal). The guard's cells go dark as the guard meter empties. The edge and the trail glow in embers now (Slow Edge Color: was cyan).
- **Kept, the plain one:** scenes/weapons/models/kept/sword_plain.tscn. To use it: Sword > Look in Godot (resources/weapons/sword/sword_stats.tres), Model, and set Slow Edge Color back to cyan (0.3, 0.95, 1).
- **Tuning its hold and poses (2026-12-18, the user: "i wanna be able to tweak everything important about the sword, like the slices animations, the way you wield the swod if its backwards"):** Sword > In your hands: Hand Grip (how your hand holds it: reverse or normal; 2026-12-19), Flip The Sword (was called Reverse Grip: it turns the sword, not the hand), Grip Tilt, View Right / Down / Forward / Roll / Size, on top of every pose. The poses themselves stay in resources/weapons/sword/sword_poses.tres (x/y/z rows in the Lab were tried and taken out: the user, "its too much"). The sword keeps drawing while the Lab pauses the game, so changes show at once. Not in the Lab yet: the per-cut lists (cut sides, starts, view kicks, guard poses).
- **Cut lines (2026-12-18, the user: the slices "go zig-zag", "i need ways to tweak how to slices work and look"):** Swing Style lines, now the default: each cut one clean arc round the fist, in one plane, edge first all the way, passing over the crosshair along its angle. Knobs in Weapons > Sword > Cuts: Cut 1 / Cut 2 / Finisher Angle (now -180 to 180: past 90 the cut runs the other way), Cut Arc, Finisher Arc, Cut Height, and new Cut Time, Speed Curve, Cut Distance, Hand Move, Follow Through. Snap and classic stay to pick (with Hand Path, Hand Sweep, Tip Lead, Whip, Cross Lead, Hand Travel, Coil). The zig-zag was the through path's handle and tip going different ways, the whip lag, and the trip to the start drawing a trail the wrong way (lines: none).
- **Clock lines (2026-12-18, the user: "if i change some settings the slices of the sword go WHEREVER... imagine the screen is crossed by 12 lines all of them meeting at the center of the screen. our normal slices should always follow these lines"):** with Swing Style lines, the two combo slashes, the finisher and a flick-steered slash follow a line on the screen through the crosshair, picked as a clock face: First / Second Slash Line, Finisher Line (from 2½ to 8½, from 8 to 2, from 12 to 6 by default; 24 starts, half hours written ½). The tip runs exactly on that line, edge first; In your hands moves only the handle during those slashes (Grip Tilt / Lean, View Roll and the sway fade out while it cuts; Blade Turn stays). A flick snaps to the nearest half hour. The moves (slide sweep, dash cut, hook strike) keep their own arcs, with Cut Distance and Slash Height. The angle sliders stay for snap and classic.
- **The dash slash (2026-12-18, the user: "can we add a "better" "animation" for when you dash and slice? a more fitting one?", "maybe sometimes slow-mo amplifies the AWESOMENESS OF the game", then "alright i trust you" to Claude's idea):** the dash is the cut. The blade comes out in front, flat, low and thin under the crosshair, and sweeps across for the whole dash; each body is cut as you reach it and none stops you (before: a freeze per body, up to half a second in all); then a flick throws the blood off, with one short freeze. Three or more in the way: time drops to 20% just before the first, the dead stand cut with a burning line in them, and after the last one time snaps back and they all come apart at once (never a boss). Damage, reach and the dash are as they were. Lab > Weapons > Sword > Special cuts (dash, plunge, slide, hook): Dash Slash Style (the old one is "held back till the dash ends"), Dash Slash Freeze, Dash Slash Blood, Dash Slash Slow Motion, Enemies For Slow Motion, Dash Slash Game Speed, Longest Slow Motion, Come Apart All At Once. Dash Back On Kill (off, the user: "make the switch but keep it off for now, i will try it some other time"): a dash slash that kills gives that dash back, one however many it kills. The way it moves: `dash_...` in resources/weapons/sword/sword_poses.tres. For other moves: `Fx.hold_slow()` / `end_slow()`, `Fx.no_freeze`, `BladeCut.together`.
- **Clear freezes (2026-12-18, the user: "i want the freezes to be for a player like a means of "timing" you know?", "hitstop, freezes and slowmos would help players understand when something happens", on heavy hits on you: "freeze for an instant but keep it short"):** a freeze marks the moment something happened, and what shakes in it says what. You cut it: 0.05 s, it shakes. You killed it: 0.1 s, it shakes harder, lit up, the cut burning across it, and falls apart as time comes back (one freeze for all one slash kills). You parried: 0.16 s, as before. You got hit for 10 or more: 0.05 s, your view shakes and it doesn't (an enemy's shots too). Smaller hits on you: none. Always as long, however fast you go. The combo's last hit counts as a cut or a kill. The slash's trail gets out of the way while it's frozen. Not changed: the dash slash, slow motion, a boss dying. Lab > Weapons > Sword > Freezes when you cut and kill (Clear Freezes off = as before); Lab > Hits & kills > When you get hit (Same Freeze Every Time off = as before). The guns and the punch: only if they like it.

## The parry (talk, 2026-12-17)
**User:** "lets talk about parry. i hardly used it because it doesnt feel satisfying man... i dont know... i dont even rememeber i have it. it doesnt feel really vital to the gameplay"
**What the code and recordings say:** the moment is there (a 0.16 s freeze, white flash, view kick, sparks, the air cracking like glass). What's weak is the reward and the chances: 10 health times your rank, while you're at full health 73-82% of the time; a perfect dodge pays more (dash back, slow motion, LAST SECOND x2) and needs no facing; nothing shows which attacks can be parried, and the top killers come from behind (Hide) and below (Undertaker). 1 parry in the whole Throat run.
**Claude's proposal (nothing agreed):** a parry fills the gun in your hand (the AR's heat gone, the hand cannon's charged shot ready at once), plus a flash on every attack you can parry.
**User:** "Not that" (a parry filling your gun). Asked which part isn't satisfying (the moment, what it does for you, knowing when): "1, 2, 3 ALL of them".
**Claude's next proposal (nothing agreed):** Bloodborne's parry: a parry (the punch, or a hand cannon shot into the attack's flash) doesn't kill, it opens the enemy; punch it while it's open and your hand rips into it: a visceral, gory finish that tears out a lot of health for you (the rip shards) and style. Every attack you can parry flashes. It never stops you or takes your speed.
**User:** "Yes, go deeper". **The deeper version (Claude, nothing agreed):**
- **The flash:** a glint on the limb that will hit, exactly while a parry works (its last 0.2 s), so the flash is the timing.
- **Two ways to parry:** the punch as now, or a hand cannon shot (the charged one too) that hits it during the glint, from any distance. The shot still does its damage: small ones die as now, the rest open.
- **Open:** a parry never kills; it staggers it for its move's `parry_down` (1.2 to 3.2 s, already in every parryable move).
- **The rip:** punch an open enemy (or hook-punch it from up to 42 m) and your hand goes in and tears something out: its heart, its core (it doesn't explode, the body drops). Its whole rip supply flies to you as shards, big style, its own freeze. You keep moving at full speed.
- **Signature line:** glint, shoot it from far, hook in, rip.
- **Sample first:** flash, punch parry opens, the rip, on the Headsman and Hasp; then the hand cannon parry; then every enemy and their own rips.
**User:** "Yes, build the sample". **Built (2026-12-17), the punch part; the hand cannon parry and each enemy's own rip are next:**
- **Glint:** every enemy blow you can parry glints on the limb that will hit, Parry Time (0.2 s) before it reaches you (a leap: when it reaches you, not when it lands). A punch from then on parries it, even one that reaches it before its blow is out.
- **Opens:** a parried blow still does its damage but never kills: the enemy is down for its move's time (1.2 to 3.2 s), thrown back by Parry Knockback.
- **Rip:** punch (or hook-punch) it while it's down: it dies where it stands, everything it held flies to you as health (40 at most today, times your rank), RIPPED (100 style), the game freezes 0.14 s, blood bursts toward you, your fist comes back out holding what it tore out. You never stop.
- All in Lab > Weapons > Punch and parry > Melee: Parry Opens Instead Of Kills, Parry Glint (color, size), and the Rip group (Rip, Rip Damage 99, Rip Freeze, Rip Shake, Rip Hand Time, Rip Blood, Rip Torn Out, Torn Out Color).
