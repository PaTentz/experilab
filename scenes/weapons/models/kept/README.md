# Kept weapon models

Older looks of weapons that were remade. The game uses none of them; they are here so any of them can go back in.
The models in use are one folder up.

| Scene | What it is | Its meshes, and what makes them |
|---|---|---|
| `pistol_hands_bone.tscn` | the hand cannon, half bone | assets/models/kept/hand_cannon_bone, tools/bodies/hand_cannon_bone.js |
| `rifle_hands_ribs.tscn` | the assault rifle with ribs and lamps | assets/models/kept/rifle_ribs, tools/bodies/rifle.js |
| `rifle_hands_blocks.tscn` | the first assault rifle, orange blocks | plain blocks, in the scene |
| `sword_plain.tscn` | the first sword, a plain glowing blade | plain blocks, in the scene |

## Putting one back

- **A gun:** open its file (resources/weapons/pistol/pistol_weapon.tres, resources/weapons/rifle/rifle_weapon.tres) and drag
  the scene into **Hands Model**.
- **The sword:** drag the scene into **Model** (group Look) of resources/weapons/sword/sword_stats.tres, and set **Slow Edge
  Color** back to cyan (0.3, 0.95, 1).
