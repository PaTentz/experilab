# The player

Everything about you is in one scene, `scenes/player/player.tscn`: open it and click through the nodes, each says what it is (hover it in the Scene dock, or
Inspector > Editor Description). This page is the same on one sheet, plus what happens in which order and how to add something.

## Changing numbers

**A number saved in the Lab (F1, in the game) wins over the one in the Inspector.** Every setting (`@export`) of these nodes is in the Lab, with the same
explanation. A setting nobody touched in the Lab uses the Inspector's number, and that one is only the script's own unless somebody changed it in the scene. So
tune in the Lab, while you play.

## What you are made of

| Node | What it does | Script | In the Lab |
|---|---|---|---|
| **Player** | runs, jumps, steers in the air, gets hit, dies, comes back | `player/player.gd` | Movement > Running, Jumping, Steering and floating in the air, Your height; Health & style > Your health; Camera & controls > Mouse |
| CollisionShape3D | your body for walls, floors and hits | | |
| **Head** | your eyes: how high they are, how they rock | `player/player_head.gd` | Movement > Your height |
| Head/**CameraRig** | the camera: wider at speed, leaning, shakes, dips | `player/camera_rig.gd` | Camera & controls |
| .../**Gun**, **Sword**, **Swinger** | each works one family of weapons | `weapons/gun/gun.gd`, `weapons/sword/sword.gd`, `weapons/swung/swinger.gd` | Weapons |
| TestLauncher | testing: fire any shot file as yours | `lab/test_launcher.gd` | Testing > Fire any shot file |
| Body | your arms | `player/body/player_body.gd` | Camera & controls > Your body |
| SlideSparks, LandDust | sparks under a slide, dust at a hard landing | | |
| Interactor | using things (E) | `player/interactor.gd` | Camera & controls > Using things (E) |
| **Arsenal** | holds your weapons: which is in your hands, switching | `weapons/arsenal.gd` | Weapons > All weapons: switching and carrying |
| LandingMarker | the ring where an arrow or a bomb will land | `weapons/landing_marker.gd` | Weapons > Landing ring (bow and bombs) |
| ThreatReader | tells enemies which of your attacks points at them | `combat/threat_reader.gd` | Enemies > Reading your attacks |
| Items / HealFlask | what you throw (G) and use (X) | `items/items.gd`, one file per item | Health & style > Heal flask |
| Loadout | which weapons you carry, and how you pick one | `weapons/loadout.gd` | Weapons > All weapons: switching and carrying |
| Ammo | ammo beyond the magazine | `weapons/ammo.gd` | Weapons > All guns: ammo |
| MoveFeel (/ Wind) | how your moves feel: shakes, view kicks, wind. Never how you move | `player/move_feel.gd` | Movement > Screen shake and view kick from moves; Sound > Wind |
| FightFeel | how hitting, killing, parrying and getting hit feel. Never damage | `player/fight_feel.gd` | Hits & kills |
| Momentum | more damage when you're fast | `weapons/momentum.gd` | Weapons > All weapons: more damage when you move fast |
| **Healing** | every way health comes back | `player/healing.gd` | Health & style > Healing by fighting |
| StyleMeter | names what you do, counts points, gives the rank | `style/style_meter.gd` | Health & style > Style meter: points and ranks |
| Rip | tearing health out of enemies | `rip/rip.gd` | Health & style > Rip it out (health from enemies) |
| Conditions | what is on you: burning, wet, poisoned (enemies have the same) | `conditions/conditions.gd` | Status effects |
| **Abilities** | your moves, below | `abilities/abilities.gd` | |
| State | what you're doing right now, for whoever asks ([your_state.md](your_state.md)) | `player/player_state.gd` | Testing > Limits for standing still, fast and falling |

(Scripts are in `scripts/`.) The nodes with a job but no body of their own are `PlayerPart`s: the Player calls `setup()` on each, from the top one down, once all of them
are there. In `_ready` the others can't be asked yet.

### Your moves

Each is an `Ability` (`scripts/abilities/ability.gd`: every question a move can answer). **Their order in the scene is a rule of the game**: where two answer the same
moment, the upper one goes first. `abilities.gd` says at its top which pairs matter, and what ends a move.

| Move | What it is | Lab: Movement > |
|---|---|---|
| Slam | the slide key held in the air: straight down. Let go and you fall normally (Hold To Slam) | Slam |
| Dash | the dash and the perfect dodge | Dash |
| Mantle | climbing a ledge | Climbing ledges |
| Slide | slide and crouch | Slide and crouch |
| Wallrun | running on walls, kicking off them | Wall-run |
| AirJump | leave the ground without jumping: that jump is still yours | Jumping |
| DoubleJump | one more jump in the air | Jumping |
| Swim | deep water, and wading | Swimming |
| Fist | the punch and its parry | (Weapons > Punch and parry) |
| Grapple | the hook. `grapple.gd` throws it and lets go, `grapple_aim.gd` finds what it catches, `rope_pull.gd` moves you on the rope, `hook_gear.gd` is the chain and claw you see, `hook_rope.gd` the plain rope instead | Grapple hook |

## One step (60 times a second)

`Player._physics_process`, in this order:

1. `State.begin`: the clock what-just-happened is timed with.
2. `Player._step`:
   1. Staggered, hands off (the 3-2-1) or crawling: you only slide to a stop, fall or drag yourself, and the rest is skipped.
   2. Timers, then every move's `tick` (recharging). If you just landed: the landing.
   3. A ledge climb going on runs the whole step itself.
   4. The slam may start, then a ledge climb; then sprinting is decided; then the dash, or a jump off the rope.
   5. Your speed along the ground: from the move that drives you (a dash, swimming, the hook), else from running, sliding, steering in the air. A jump is answered
      in here: off the ground first, then by the moves.
   6. You move (`move_and_slide`), and what that did is noted (a wall that stopped you, falling out of the world).
3. `State.update`: what is true now. Your weapons come after the Player in the tree, so they read the step you just took.
4. The moves' `after_step`: the punch sweeps, then the hook reads its key, flies, catches and holds from where you ended up.

Every drawn frame: the head, then the moves' looks (`frame`), then the camera follows.

## A hit on you

Everything that hurts you calls `Player.receive_hit(HitInfo)` ([hits.md](hits.md)). It asks, in this order: can't you be hurt at all? does a move make it miss (the dash)? does
your fist parry it? what do your guards leave of it (the sword)? what do your conditions make of it? Then it takes the health, shoves you, and sends `hurt`. Every
heal goes through `Healing.give`.

## Adding something

- **A move**: the steps are at the top of `scripts/abilities/abilities.gd`.
- **An item**: a script that extends `Item`, its node under Items, its line in `Items.KINDS` (both at the end).
- **A weapon**: only files, if its family exists. A new family is a new `WeaponHandler` under CameraRig ([weapons.md](weapons.md)).
- **A part with its own settings**: a script that extends `PlayerPart` (its `lab_section` and `lab_tab` in `_init`), its node in the scene right under the Player (set its
  `Player` in the Inspector), a typed variable on Player. What needs the other parts starts in its `setup()`: the Player calls it by itself. The section shows up in the Lab by itself; `scripts/lab/lab_layout.gd` says where.
- **A moment others should hear of** (a perfect reload, a parry): `player.did.emit(&"its_name")` where it happens. Your state, the style meter, the HUD and the view
  listen to that. Its words are in `StateCheck.MOMENTS`.

Checks: `abilities`, `movefix`, `movetrace` (how you move, to the last digit, against a recording), `grapple`, `hookaim`, `hookenemy`, `basics_moves`, `movefeel`, `state`.
