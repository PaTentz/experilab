# Your weapons

A weapon is files in `resources/weapons/NAME/`, a model in `scenes/weapons/models/`, and no code. The code here works a *family* of weapons. The guide, with a new gun
step by step: [docs/weapons.md](../../docs/weapons.md).

| File | Its job |
|---|---|
| `arsenal.gd` | **start here**: holds your weapons, says which is in your hands, switches, tells everyone what they do (`used`, `landed`...) |
| `weapon_handler.gd` | what works a family; `gun/`, `sword/` and `swung/` have one each |
| `weapon_def.gd`, `weapon_action.gd`, `weapon_effect.gd` | the files of a weapon: what it is, what its buttons do, what its hits do extra |
| `weapon_instance.gd` | one weapon as you have it: your copy of its numbers, its magazine, its heat |
| `weapons.gd`, `weapon_roster.gd` | the list of all of them: `resources/weapons/roster.tres` |
| `loadout.gd`, `ammo.gd` | which ones you carry and the keys that pick one; ammo |
| `weapon_buttons.gd` | your buttons, handed only to the handler that works what you hold |
| `momentum.gd`, `speed_curves.gd` | more damage at speed, and the curves round the crosshair that show it |
| `held_motion.gd` | how anything in your hands sways, steps and jolts |
| `landing_marker.gd` | the ring where a bomb or an arrow will land |

| Folder | |
|---|---|
| `gun/` | `gun.gd` works everything that shoots or throws. Each other file is one part of that: magazine, heat, spread, bullets, throws, feel, view, HUD, sounds |
| `sword/` | `sword.gd` works the blade. `sword_swing.gd` is one slash, `sword_hits.gd` what it cuts, `sword_guard.gd` the guard, `sword_path.gd` where the blade goes, `sword_view.gd` what you see |
| `swung/` | `swinger.gd` works weapons whose swings are files with an animation, like an enemy's moves |
| `models/` | the scripts on the models: a bow's string, the pistol's cells |

**A hit**: whatever hits hands a `Strike` to `Combat.strike` ([scripts/combat](../combat/README.md)).
