# Hits: what one does when it lands

Everything that hits, yours or an enemy's, describes its hit with the same block of settings: `HitPayload` (scripts/combat/hit_payload.gd).

| What has it | The file |
|---|---|
| an enemy's swing | `HitDef`, in a move's `hits` |
| a swung weapon's swing | `HitDef`, in a `SwingDef`'s hits |
| a projectile, an enemy's or yours | `ShotDef` |
| blades out of the floor, a burning line | `StabDef`, `SlitDef` |

Your guns, the sword and your fist don't use it: their numbers are in their own files, and they hit through `Combat.strike`.

## What's in it

| Setting | What it does |
|---|---|
| `damage` | health it takes |
| `tags` | what the hit is: "melee", "fire", "explosive". Whatever reacts to a hit reads these. The known words: `resources/tags.tres` |
| `flags` | what you can't do against it: dodge, block, parry. They also decide its colour ([boss_kit.md](boss_kit.md#what-the-colour-of-an-attack-means)) |
| `builds` | conditions it builds up ([conditions.md](conditions.md)) |
| `push`, `lift`, `pull` | shoves, throws up, drags toward where it came from, m/s |

When it lands it becomes a `HitInfo` (scripts/combat/hit_info.gd), the one object that travels both ways: into `Player.receive_hit` and into `Fighter.receive_hit`. What's left of it after dodge, guard and
armour comes back as a `HitResult`.

## Hits that move you or them

Push, lift and pull only work when the hit really hurt.

- **You**: added to your speed.
- **An enemy** (`FighterPush`): it slides on top of its own movement and fades by itself. A wall stops it. The heavier it is (`weight` in its `FighterDef`), the less. Too heavy, it doesn't move at all, and the hit says so.
- A pull never brings anything past whoever pulled.
- A blast doesn't shove enemies; a direct hit does, along its flight.

All of it at once: Lab > Enemies > All enemies (how far hits move enemies, how fast a shove stops, what's too heavy).

Test: `--only=hits`.
