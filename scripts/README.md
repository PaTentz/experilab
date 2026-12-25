# The code

One file, one job. Every script starts with a few lines that say what it is for; Godot shows the same words when you press F1 in the editor and search its
`class_name`. The same folder names are used in `scenes/` and `resources/`, so what belongs together is easy to find.

| Folder | What is in it | Start reading |
|---|---|---|
| [autoload/](autoload/README.md) | what is always there, whatever place is loaded: `Fx`, `Lab`, `Sfx`... | its README |
| [game/](game/README.md) | starting the game, the list of places, a fight's state, saving | `run.gd` |
| [player/](player/README.md) | you: running, health, camera, your state | `player.gd` |
| [abilities/](abilities/README.md) | your moves: dash, slide, wall run, slam, hook, punch... | `abilities.gd` |
| [weapons/](weapons/README.md) | what you hold: guns, the sword, swung weapons | `arsenal.gd` |
| [combat/](combat/README.md) | what a hit is, and how it lands | `combat.gd` |
| [enemies/](enemies/README.md) | every enemy and boss, and their arenas | `fighter/fighter.gd` |
| [projectiles/](projectiles/README.md) | everything that flies, theirs and yours | `shot.gd` |
| [levels/](levels/README.md) | level pieces, parts, zones, hazards, liquids | `level.gd` |
| [fx/](fx/README.md) | sparks, explosions, how things die, freezes | `fx.gd` in autoload/ |
| [lab/](lab/README.md) | the tuning menu (F1) and the console | `lab.gd` in autoload/ |
| [ui/](ui/README.md) | the HUD and the menus | `hud.gd`, `screens.gd` |
| [npc/](npc/README.md) | the Consultant and the leprechauns | `consultant/consultant.gd` |
| `conditions/` | burning, wet, frozen..., on you and on enemies: [docs/conditions.md](../docs/conditions.md) | `conditions.gd` |
| `rip/` | health torn out of enemies: [docs/rip_it_out.md](../docs/rip_it_out.md) | `rip.gd` |
| `style/` | the style meter: [docs/style_meter.md](../docs/style_meter.md) | `style_meter.gd` |
| `items/` | what is on your belts (the heal flask) | `items.gd`, `item.gd` |
| `settings/` | the pause menu's settings: [docs/settings.md](../docs/settings.md) | `setting_defs.gd` |
| `audio/` | what a sound is made of (`Sfx` plays them) | `bank_sound.gd` |
| `skies/` | a place's sky and light (`Skies` puts them up) | `sky_look.gd` |
| `comic/` | the drawn comic, the look of the whole game: [docs/comic_look.md](../docs/comic_look.md) | `comic_look.gd` |
| `pixels/` | the pixel look, and the blood that stays on who you hurt: [docs/pixel_look.md](../docs/pixel_look.md) | `pixel_look.gd` |
| `arcade/` | the machines whose screen runs a whole game, and the coins they bet | `arcade_cabinet.gd` |
| [net/](net/README.md) | playing online; parked | its README |

## How the big parts meet

A shot of yours, from the click to the sparks:

1. The `WeaponHandler` that works what you hold (`Gun`) reads the click from `Player.buttons`.
2. The gun makes a `GunShot`, its bullets find what they meet, and hand a `Strike` to `Combat.strike`.
3. `Combat` adds the weapon's effects and turns it into a `HitInfo`. The enemy takes it in `Fighter.receive_hit` and answers with a `HitResult`.
4. The gun hears what came of it and says so in its signals (`Arsenal.landed` for whoever doesn't care which weapon it was). The HUD, the sounds and the recorder listen.
5. The enemy tells `FightFeel` how big the hit was: the freeze, the shake. `Fx` draws it all.

An enemy's hit goes the other way in the same words: a move's `HitDef` or a `Shot` becomes a `HitInfo` for `Player.receive_hit`.

## Rules

The word in brackets is the test section that finds a slip: `bash tests/run_smoke.sh --only=stale`. A rule without one is only kept by you.

- **What is a choice or a number goes in a file or an `@export`, not in the code.** Every `@export` shows up in the Lab, with its `##` line as the explanation.
  So write one, in plain words: what it does, and what more or less of it feels like. (`codex` finds one without it, `secondshot` a name that is too long or unclear.)
- **A setting has one place in the Lab** (`scripts/lab/lab_layout.gd`), where a player would look for it. (`sound_lab`)
- **Setting names are saved.** Renaming an `@export`, or a script's `lab_section`, needs a line in `scripts/lab/tuning_migrations.gd`. (`stale` finds a saved number that reaches nothing.)
- **The ids of places are saved**: never change one or use an old one again. (`modes`)
- **An empty exported list is `PackedStringArray()`**, never `[]`: with `[]` the Godot editor wipes what is saved in it. (`compile`)
- **Read files with `BackgroundReader`, never `load()`**: `here()` to have it now, `ask()` to have it later. Two threads reading at once can freeze the game. (`names`)
- **No function or constant that nothing uses.** (`compile`)
- **Material files live under `assets/materials/`.** (`compile`)
- **A path in the code or in a comment has to exist, and a group has to be listed** in Project Settings > Globals > Groups. (`paths`)
- **The colours of attacks are in one file**, `resources/ui/attack_colors.tres`, for every enemy. (`attackcolors`)
- **A name that starts with `_` is only for its own script.**
- **Ask by class, not by weapon or enemy.** "Does it have this?", never "is it the sword?".
- **`Players.local()` or `Players.nearest()`** for the player. Not the group.
- **Saving a file goes through `SafeFile`**, so a crash in the middle loses nothing.
- **The game's speed is set by `Fx` only** (`Fx.hitstop`, `Fx.slowmo`), and the mouse and pausing by `Screens.settle()`.
- **A script that starts the game passes `-- --lab-defaults`**, or it saves over the tuning in `lab/active.json`.
