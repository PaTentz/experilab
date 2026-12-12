# Weapons

Every weapon you carry is files, edited in the Inspector. Nothing else in the game names a
weapon: the HUD, the wheel, the pause menu, the Lab, the codex, sounds, bosses and the
consultant all read these files.

## The files (resources/weapons/)

| File | What it is |
|------|------------|
| `NAME_def.tres` (WeaponDef) | what the weapon is: its id, name, kind (gun or blade), its model, shot looks and sounds, what its hits are (hit tags, posture), its codex text |
| `NAME.tres` (WeaponStats, guns only) | how it shoots: damage, fire rate, spread, recoil, magazine and reload, charge, pierce, crosshair style, aim, whether you carry it (`in_loadout`) |
| `scenes/weapons/models/NAME_hands.tscn` (guns) | its model: points forward (-Z), a "Muzzle" marker where shots leave, a "Grip" part where the hand holds it |

## A new gun

1. Copy a gun's two files (e.g. `rifle_def.tres` and `rifle.tres`), rename them, and point the
   new WeaponDef's `stats` at the new WeaponStats.
2. Give it a new `id` (never reuse one) and a `title`; set `lab_section` (its Lab section's
   name) and `lab_tab`.
3. Make its model (copy a `*_hands.tscn`) and set `hands_model`.
4. Add the WeaponDef to `Weapons.LIST` (scripts/weapons/weapons.gd), and its id to
   `Weapons.ORDER` for its number key (left out: it goes last).
5. Tune it in the Lab (its own section) and save the numbers into its WeaponStats.

Its crosshair follows its live spread in the style its WeaponStats picks (cross, circle, dot).
A charging gun (`charge_time` above 0) shows the charge ring on every style and plays its
WeaponDef's `charge_sound` / `charge_full_sound`. A bolt-action gun shows the bolt ring.

## What its hits are

`hit_tags` say what its hits ARE ("bullet", "precise", "beam", "explosive"...), never which
weapon it is. Enemies built on the fight kit answer those words (a weak spot that takes double
from "precise"), so a new weapon works on every enemy from day one. `posture_mult` says how
hard it staggers.

## The codex

`full_name` ("assault rifle") is its name in the codex and the key list. `codex` is what the
codex says: a gun's line goes on the Guns page (only guns you carry from the start), a blade
gets a page of its own. `{key}` becomes its number key; `{do}`, `{tell}`, `{bad}` ... `{end}`
colour words like the rest of the codex.

## Not files yet

- A second blade: the Sword (p.sword) is one node, so a second blade would share it; its
  crosshair (the reach arcs) is the Sword's.
